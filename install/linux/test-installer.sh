#!/bin/sh
# Install RexxHTTP for Education on Linux (Debian, Ubuntu) with install.rex,
# check that the site works, uninstall it, and check that nothing is left.
#
#   install/linux/test-installer.sh [PORT [keep-apache]]
#
# With a PORT, Apache is installed on that port instead of 80. With
# keep-apache after it, the uninstall is the one that removes RexxHTTP and
# leaves Apache (uninstall --keep-apache), and the checks are that Apache is
# still there, back on port 80; it is then purged.
#
# Run it from the root of the package, on a machine that can be spared: it
# installs and purges apache2, with sudo. ooRexx must be there, and Apache
# must not. It is what the "Linux installer" workflow runs. Every failed check is
# reported, and the script ends with the number of failures as its exit
# code. On GitHub Actions the failures are also written as annotations.

port=${1:-}
keep=${2:-}
failures=0
log=${TMPDIR:-/tmp}/rexxhttp-education-install.log
unlog=${TMPDIR:-/tmp}/rexxhttp-education-uninstall.log

check() {   # check "what" status ["detail"]
  if [ "$2" -eq 0 ]; then
    echo "ok    $1"
  else
    failures=$((failures + 1))
    echo "FAIL  $1"
    [ -n "${3:-}" ] && echo "$3"
    if [ -n "${GITHUB_ACTIONS:-}" ]; then
      message=$(printf '%s\n%s' "$1" "${3:-}" | sed -e 's/%/%25/g' | awk '{printf "%s%%0A", $0}')
      echo "::error title=Linux installer::$message"
    fi
  fi
}

page()   { curl -s --max-time 30 --noproxy localhost "$1" 2>/dev/null; }
status() { curl -s -o /dev/null -w '%{http_code}' --max-time 30 --noproxy localhost "$1" 2>/dev/null; }
tailof() { if sudo test -f "$1"; then sudo tail -n "${2:-40}" "$1"; else echo "($1 does not exist)"; fi; }

root=/var/www/html
errorlog=/var/log/apache2/error.log
mgmt=/usr/local/share/rexxhttp
default=80

echo "=== Installing"
if [ -n "$port" ]; then
  (cd install && rexx install.rex --yes --port "$port") > "$log" 2>&1
else
  (cd install && rexx install.rex --yes) > "$log" 2>&1
fi
rc=$?
echo "--- install.rex said:"; cat "$log"; echo "---"
check "install.rex ends with 0 (it ended with $rc)" "$rc" "$(tailof "$log" 60)"

url="http://localhost:${port:-$default}/"

home=$(page "$url")
echo "$home" | grep -q RexxHTTP
check "the home page answers and mentions RexxHTTP ($url)" $? "$(tailof "$errorlog" 30)"

source=$(page "${url}home-page.rex")
echo "$source" | grep -q 'home-page\.rex'
check "the source viewer shows home-page.rex" $? "$(tailof "$errorlog" 30)"
echo "$source" | grep -q 'rx-[a-z]'
check "and highlights it with the Rexx Parser" $? "The page begins: $(echo "$source" | head -c 600)"

[ "$(status "${url}examples/")" = 200 ];        check "the examples index answers (200)" $?
[ "$(status "${url}readme.md")" = 200 ];        check "readme.md is served (200)" $?
[ "$(status "${url}book/index.html")" = 200 ];  check "the book is there, in HTML (200)" $?
[ "$(status "${url}install/install.rex")" = 404 ]; check "install/ is not served (404)" $?
[ "$(status "${url}tomcat/readme.md")" = 404 ];   check "tomcat/ is not served (404)" $?
[ ! -e "$root/.git" ];                          check "the document root has no .git" $?
[ ! -e "$root/.github" ];                       check "the document root has no .github" $?

# A rexxlet of the user's own, as the book says: a file in the document root.
# (The document root belongs to root, as the book says: sudo.)
sudo mkdir -p "$root/hello" && echo 'Say "Hello, world!"' | sudo tee "$root/hello/index.rxl" >/dev/null
[ "$(page "${url}hello/")" = "Hello, world!" ]
check "a rexxlet of one's own answers" $? "It answered: $(page "${url}hello/" | head -c 300)"

[ -f "$mgmt/uninstall.rex" ]
check "the uninstaller is in $mgmt" $? "$(ls -la "$mgmt" 2>&1)"

echo "--- Apache's error log:"; tailof "$errorlog" 30; echo "---"

echo "=== Uninstalling"
[ "$keep" = keep-apache ] && options="--yes --keep-apache" || options="--yes"
if [ -f "$mgmt/uninstall.rex" ]; then
  (cd "$mgmt" && rexx uninstall.rex $options) > "$unlog" 2>&1
else
  (cd install && rexx uninstall.rex $options) > "$unlog" 2>&1
fi
rc=$?
echo "--- uninstall.rex said:"; cat "$unlog"; echo "---"
check "uninstall.rex ends with 0 (it ended with $rc)" "$rc" "$(tailof "$unlog" 40)"

if [ "$keep" = keep-apache ]; then
  dpkg -s apache2 >/dev/null 2>&1;       check "apache2 is still installed" $?
  grep -q '^Listen 80$' /etc/apache2/ports.conf
  check "Apache is back on port 80" $? "$(grep -n '^ *Listen' /etc/apache2/ports.conf)"
  [ ! -e /etc/apache2/conf-enabled/rexxhttp.conf ] && [ ! -e /etc/apache2/conf-available/rexxhttp.conf ]
  check "Apache's configuration no longer has RexxHTTP's" $? "$(ls /etc/apache2/conf-enabled /etc/apache2/conf-available 2>&1)"
  # Apache was reloaded: give it up to half a minute to answer.
  n=0
  while [ "$(status http://localhost:80/)" = 000 ] && [ "$n" -lt 30 ]; do sleep 1; n=$((n + 1)); done
  echo "    (Apache answered $(status http://localhost:80/) after $n second(s))"
  [ "$(status http://localhost:80/)" != 000 ]
  check "Apache still answers, on port 80" $? "$(tailof "$errorlog" 10)"
  [ "$(page http://localhost:80/hello/index.rxl)" != "Hello, world!" ]
  check "and no longer runs rexxlets" $? "It answered: $(page http://localhost:80/hello/index.rxl | head -c 200)"
  sudo systemctl stop apache2 2>/dev/null || sudo apachectl stop 2>/dev/null
  sudo apt-get purge -y -qq 'apache2*' >/dev/null 2>&1
  sudo apt-get autoremove -y -qq >/dev/null 2>&1
fi

[ -z "$(page "$url")" ];                 check "the site no longer answers" $?
! dpkg -s apache2 >/dev/null 2>&1;       check "apache2 is gone" $?
[ ! -e "$mgmt" ];                        check "$mgmt is gone" $? "$(ls -la "$mgmt" 2>&1)"
[ ! -e "$root/home-page.rex" ];          check "the planted files are gone" $? "$(ls "$root" 2>&1 | head -20)"
[ -f "$root/hello/index.rxl" ];          check "the user's own rexxlet is still there" $? "$(ls -la "$root" 2>&1 | head)"
[ ! -e /etc/apache2/conf-available/rexxhttp.conf ]; check "the configuration fragment is gone" $?
[ ! -e /usr/lib/cgi-bin/RexxHTTP.rex ];  check "the processor is gone from cgi-bin" $? "$(ls -la /usr/lib/cgi-bin 2>&1)"
sudo rm -rf "$root/hello"

echo
if [ "$failures" -eq 0 ]; then
  echo "=== All checks passed."
  [ -n "${GITHUB_ACTIONS:-}" ] && echo "::notice title=Linux installer::All checks passed, at $url"
else
  echo "=== $failures check(s) failed."
fi
exit "$failures"
