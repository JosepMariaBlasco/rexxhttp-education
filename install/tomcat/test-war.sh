#!/bin/sh
# install/tomcat/test-war.sh URL -- checks rexxhttp-education.war, deployed in
# a running Tomcat, at URL (e.g. http://127.0.0.1:8080/rexxhttp-education/).
#
# The same checks as the installers' tests where they apply (the home page,
# the source viewer and its highlighting, the examples, readme.md, the book,
# what must not be served), and the adapter's own: WEB-INF is not served,
# GET arguments reach a rexxlet, a duplicated one gives 400, a cookie goes
# out. It is what the "Tomcat" workflow runs. Every failed check is
# reported; the exit code is the number of failures.

url=${1:?usage: test-war.sh URL}
case "$url" in */) ;; *) url="$url/" ;; esac
failures=0

check() {   # check "what" status ["detail"]
  if [ "$2" -eq 0 ]; then
    echo "ok    $1"
  else
    failures=$((failures + 1))
    echo "FAIL  $1"
    [ -n "${3:-}" ] && echo "$3"
    if [ -n "${GITHUB_ACTIONS:-}" ]; then
      message=$(printf '%s\n%s' "$1" "${3:-}" | sed -e 's/%/%25/g' | awk '{printf "%s%%0A", $0}')
      echo "::error title=Tomcat::$message"
    fi
  fi
}

page()    { curl -s --max-time 30 --noproxy localhost,127.0.0.1 "$1" 2>/dev/null; }
status()  { curl -s -o /dev/null -w '%{http_code}' --max-time 30 --noproxy localhost,127.0.0.1 "$1" 2>/dev/null; }
headers() { curl -s -D - -o /dev/null --max-time 30 --noproxy localhost,127.0.0.1 "$1" 2>/dev/null; }

home=$(page "$url")
echo "$home" | grep -q RexxHTTP
check "the home page answers and mentions RexxHTTP ($url)" $? "It answered: $(echo "$home" | head -c 400)"

source=$(page "${url}home-page.rex")
echo "$source" | grep -q 'home-page\.rex'
check "the source viewer shows home-page.rex" $? "It answered: $(echo "$source" | head -c 400)"
echo "$source" | grep -q 'rx-[a-z]'
check "and highlights it with the Rexx Parser" $? "The page begins: $(echo "$source" | head -c 600)"

[ "$(status "${url}examples/")" = 200 ];         check "the examples index answers (200)" $?
[ "$(status "${url}readme.md")" = 200 ];         check "readme.md is served (200)" $?
[ "$(status "${url}book/index.html")" = 200 ];   check "the book is there, in HTML (200)" $?
[ "$(status "${url}install/install.rex")" = 404 ]; check "install/ is not in the .war (404)" $?
[ "$(status "${url}tomcat/readme.md")" = 404 ];  check "tomcat/ is not in the .war (404)" $?
[ "$(status "${url}WEB-INF/web.xml")" = 404 ];   check "WEB-INF is not served (404)" $?
[ "$(status "${url}WEB-INF/rexxhttp/RexxHTTP.rex")" = 404 ]; check "nor the processor in it (404)" $?

plain=$(page "${url}examples/hello-world-plain/")
[ "$(echo "$plain" | tr -d '\r')" = "Hello, world!" ]
check "a rexxlet runs (hello-world-plain)" $? "It answered: $(echo "$plain" | head -c 300)"

form=$(page "${url}examples/simple-form-html/?name=Tomcat")
echo "$form" | grep -q 'Hello, Tomcat!'
check "GET arguments reach a rexxlet (simple-form-html)" $? "It answered: $(echo "$form" | head -c 400)"

[ "$(status "${url}examples/simple-form-html/?name=a&NAME=b")" = 400 ]
check "a duplicated argument gives 400" $?

cookie=$(headers "${url}examples/simple-cookie-html/?name=Tomcat")
echo "$cookie" | grep -qi '^Set-Cookie: *name=Tomcat'
check "a cookie goes out (simple-cookie-html)" $? "The headers: $cookie"

echo
if [ "$failures" -eq 0 ]; then echo "All checks passed."; else echo "$failures check(s) failed."; fi
exit "$failures"
