#!/bin/sh
# Install RexxHTTP for Education on macOS with install.rex, check that the
# site works, uninstall it, and check that nothing is left.
#
#   install/macos/test-installer.sh [PORT] [keep-apache] [mod-orx]
#
# With a PORT, Apache is installed on that port instead of 8080. With
# keep-apache, the uninstall is the one that removes RexxHTTP and leaves
# Apache (uninstall --keep-apache), and the checks are that Apache is still
# there, back on port 8080; it is then removed with Homebrew. With mod-orx,
# the install is made with --mod-orx, and the checks include that RexxHTTP
# is served by mod_orx and that the uninstall removes it.
#
# Run it from the root of the package, on a machine that can be spared: it
# installs and removes Homebrew's httpd. ooRexx and Homebrew must be there.
# It is what the "macOS installer" workflow runs. Every failed check is
# reported, and the script ends with the number of failures as its exit
# code. On GitHub Actions the failures are also written as annotations.

port=""; keep=""; modorx=""
for a in "$@"; do
  case "$a" in
    keep-apache) keep=keep-apache ;;
    mod-orx)     modorx=mod-orx ;;
    *[!0-9]*|"") echo "unknown argument: $a" >&2; exit 2 ;;
    *)           port=$a ;;
  esac
done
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
      echo "::error title=macOS installer::$message"
    fi
  fi
}

page()   { curl -s --max-time 30 --noproxy localhost "$1" 2>/dev/null; }
status() { curl -s -o /dev/null -w '%{http_code}' --max-time 30 --noproxy localhost "$1" 2>/dev/null; }
tailof() { if [ -f "$1" ]; then tail -n "${2:-40}" "$1"; else echo "($1 does not exist)"; fi; }

prefix=$(brew --prefix)
root=$prefix/var/www
errorlog=$prefix/var/log/httpd/error_log
mgmt=$prefix/share/rexxhttp
modorxdir=$prefix/lib/rexxhttp-mod_orx

echo "=== Installing (Homebrew prefix: $prefix)"
options="--yes"
[ -n "$port" ] && options="$options --port $port"
[ -n "$modorx" ] && options="$options --mod-orx"
(cd install && rexx install.rex $options) > "$log" 2>&1
rc=$?
echo "--- install.rex said:"; cat "$log"; echo "---"
check "install.rex ends with 0 (it ended with $rc)" "$rc" "$(tailof "$log" 60)"

url="http://localhost:${port:-8080}/"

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
[ "$(status "${url}mod_orx/README.md")" = 404 ];  check "mod_orx/ is not served (404)" $?
[ ! -e "$root/.git" ];                          check "the document root has no .git" $?
[ ! -e "$root/.github" ];                       check "the document root has no .github" $?

# A rexxlet of the user's own, as the book says: a file in the document root.
mkdir -p "$root/hello" && echo 'Say "Hello, world!"' > "$root/hello/index.rxl"
[ "$(page "${url}hello/")" = "Hello, world!" ]
check "a rexxlet of one's own answers" $? "It answered: $(page "${url}hello/" | head -c 300)"

[ -f "$mgmt/uninstall.rex" ]
check "the uninstaller is in $mgmt" $? "$(ls -la "$mgmt" 2>&1)"

# A rexxlet that says which process ran it. As a CGI, every request is a new
# process; under mod_orx, a small pool of host processes serves them all.
echo 'Say SysQueryProcess("PID")' > "$root/hello/pid.rxl"
answers=$(for i in 1 2 3 4 5 6 7 8 9 10 11 12; do page "${url}hello/pid.rxl"; echo; done)
[ "$(echo "$answers" | grep -c -E '^[0-9]+$')" -eq 12 ]
check "a rexxlet answers 12 times with its process id" $? "The first answers: $(echo "$answers" | head -5)"
pids=$(echo "$answers" | grep -E '^[0-9]+$' | sort -u | grep -c .)
if [ -n "$modorx" ]; then
  pgrep -x oorexx-host >/dev/null
  check "mod_orx's host is running" $? "$(tailof "$errorlog" 20)"
  "$prefix/bin/apachectl" -M 2>/dev/null | grep -q orx_module
  check "Apache has loaded mod_orx" $? "$("$prefix/bin/apachectl" -M 2>&1 | tail -20)"
  [ "$pids" -le 8 ]
  check "rexxlets run in mod_orx's pool (12 requests, $pids processes)" $?
else
  [ "$pids" -eq 12 ]
  check "rexxlets run as CGIs (12 requests, $pids processes)" $?
fi
rm -f "$root/hello/pid.rxl"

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
  brew list httpd >/dev/null 2>&1;       check "Homebrew's httpd is still installed" $?
  grep -q '^Listen 8080' "$prefix/etc/httpd/httpd.conf"
  check "Apache is back on port 8080" $? "$(grep -n '^Listen' "$prefix/etc/httpd/httpd.conf")"
  ! grep -qi rexxhttp "$prefix/etc/httpd/httpd.conf"
  check "httpd.conf no longer mentions RexxHTTP" $? "$(grep -n -i rexxhttp "$prefix/etc/httpd/httpd.conf")"
  # Apache was restarted: give it up to half a minute to answer.
  n=0
  while [ "$(status http://localhost:8080/)" != 200 ] && [ "$n" -lt 30 ]; do sleep 1; n=$((n + 1)); done
  echo "    (Apache answered after $n second(s))"
  [ "$(status http://localhost:8080/)" = 200 ]
  check "Apache still answers, on port 8080 (200)" $? "It answered $(status http://localhost:8080/). $(tailof "$errorlog" 10)"
  [ "$(status "http://localhost:8080/hello/")" != 200 ] || [ "$(page http://localhost:8080/hello/)" != "Hello, world!" ]
  check "and no longer runs rexxlets" $?
  brew services stop httpd >/dev/null 2>&1
  brew uninstall httpd >/dev/null 2>&1
fi

[ -z "$(page "$url")" ];                 check "the site no longer answers" $?
! brew list httpd >/dev/null 2>&1;       check "Homebrew's httpd is gone" $?
[ ! -e "$mgmt" ];                        check "$mgmt is gone" $? "$(ls -la "$mgmt" 2>&1)"
[ ! -e "$root/home-page.rex" ];          check "the planted files are gone" $? "$(ls "$root" 2>&1 | head -20)"
[ -f "$root/hello/index.rxl" ];          check "the user's own rexxlet is still there" $?
[ ! -e "$prefix/etc/httpd/extra/rexxhttp.conf" ]; check "the configuration fragment is gone" $?
if [ -n "$modorx" ]; then
  [ ! -e "$modorxdir" ];                 check "mod_orx's module and host are gone ($modorxdir)" $? "$(ls -la "$modorxdir" 2>&1)"
  ! pgrep -x oorexx-host >/dev/null;     check "no oorexx-host is left running" $? "$(ps -ax -o pid,command | grep '[o]orexx-host')"
fi
rm -rf "$root/hello"

echo
if [ "$failures" -eq 0 ]; then
  echo "=== All checks passed."
  [ -n "${GITHUB_ACTIONS:-}" ] && echo "::notice title=macOS installer::All checks passed, at $url"
else
  echo "=== $failures check(s) failed."
fi
exit "$failures"
