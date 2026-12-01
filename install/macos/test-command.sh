#!/bin/sh
# Check install.command, the script that looks at a Mac before installing.
#
#   install/macos/test-command.sh missing   ooRexx is nowhere: it must say so
#   install/macos/test-command.sh install   ooRexx is in /Applications, not on
#                                           the PATH, and in quarantine: it
#                                           must put that right and install
#
# Run it from the root of the package, on a machine that can be spared. It
# is what the "macOS installer" workflow runs. The exit code is the number
# of failed checks; on GitHub Actions they are also written as annotations.

mode=${1:?missing or install}
failures=0
log=${TMPDIR:-/tmp}/rexxhttp-education-command.log

check() {   # check "what" status ["detail"]
  if [ "$2" -eq 0 ]; then
    echo "ok    $1"
  else
    failures=$((failures + 1))
    echo "FAIL  $1"
    [ -n "${3:-}" ] && echo "$3"
    if [ -n "${GITHUB_ACTIONS:-}" ]; then
      message=$(printf '%s\n%s' "$1" "${3:-}" | sed -e 's/%/%25/g' | awk '{printf "%s%%0A", $0}')
      echo "::error title=install.command ($mode)::$message"
    fi
  fi
}

case "$mode" in
missing)
  ! command -v rexx >/dev/null 2>&1 && [ ! -e /Applications/oorexx5 ]
  check "this machine has no ooRexx (what this case needs)" $?
  sh install/macos/install.command --yes --no-open > "$log" 2>&1
  rc=$?
  echo "--- install.command said:"; cat "$log"; echo "---"
  [ "$rc" -eq 12 ];                      check "it ends with 12 (it ended with $rc)" $?
  grep -q 'ooRexx: NOT FOUND' "$log";    check "it says that ooRexx was not found" $?
  grep -q '\.dmg' "$log";                check "and which file to download" $?
  grep -q 'Homebrew: found' "$log";      check "it found Homebrew" $?
  ! brew list httpd >/dev/null 2>&1;     check "it installed nothing" $?
  ;;

install)
  home=/Applications/oorexx5
  prefix=$(brew --prefix)
  [ -x "$home/bin/rexx" ] && ! command -v rexx >/dev/null 2>&1
  check "ooRexx is in $home and not on the PATH (what this case needs)" $?
  # As a browser leaves what it downloads.
  xattr -w -r com.apple.quarantine "0083;$(printf '%x' "$(date +%s)");Safari;" "$home"
  xattr -r "$home" | grep -q com.apple.quarantine
  check "ooRexx is in quarantine (what this case needs)" $?
  [ -f "$HOME/.zshrc" ] && cp "$HOME/.zshrc" "$HOME/.zshrc.before-test"

  SHELL=/bin/zsh sh install/macos/install.command --yes --no-open > "$log" 2>&1
  rc=$?
  echo "--- install.command said:"; cat "$log"; echo "---"
  [ "$rc" -eq 0 ];                       check "it ends with 0 (it ended with $rc)" $? "$(tail -40 "$log")"
  ! xattr -r "$home" | grep -q com.apple.quarantine
  check "the quarantine mark is gone" $?
  grep -q -i "export PATH=$home/bin:" "$HOME/.zshrc" 2>/dev/null
  check "~/.zshrc puts ooRexx on the PATH" $? "$(cat "$HOME/.zshrc" 2>&1 | tail -5)"
  curl -s --max-time 30 --noproxy localhost http://localhost:8080/ | grep -q RexxHTTP
  check "the site answers" $? "$(tail -20 "$prefix/var/log/httpd/error_log" 2>&1)"

  # A second run must not add the line again (and stops: Apache is there).
  SHELL=/bin/zsh sh install/macos/install.command --yes --no-open > "$log.2" 2>&1
  [ "$(grep -c -i "export PATH=$home/bin:" "$HOME/.zshrc")" -eq 1 ]
  check "a second run does not add the line to ~/.zshrc again" $? "$(cat "$log.2")"

  (cd "$prefix/share/rexxhttp" && "$home/bin/rexx" uninstall.rex --yes) > "$log.un" 2>&1
  rc=$?
  [ "$rc" -eq 0 ];                       check "uninstalling ends with 0 (it ended with $rc)" $? "$(tail -30 "$log.un")"
  ! brew list httpd >/dev/null 2>&1;     check "Homebrew's httpd is gone" $?

  if [ -f "$HOME/.zshrc.before-test" ]; then mv "$HOME/.zshrc.before-test" "$HOME/.zshrc"; else rm -f "$HOME/.zshrc"; fi
  ;;

*)
  echo "Usage: $0 missing|install"; exit 1 ;;
esac

echo
if [ "$failures" -eq 0 ]; then
  echo "=== All checks passed ($mode)."
  [ -n "${GITHUB_ACTIONS:-}" ] && echo "::notice title=install.command ($mode)::All checks passed"
else
  echo "=== $failures check(s) failed ($mode)."
fi
exit "$failures"
