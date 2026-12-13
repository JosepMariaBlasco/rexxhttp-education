#!/bin/sh
# install.command - Install RexxHTTP for Education on macOS
# =========================================================
#
# This file is part of the RexxHTTP for Education package
# [See https://rexx.epbcn.com/rexxhttp-education/]
#
# Copyright (c) 2006-2026 Josep Maria Blasco <josep.maria.blasco@epbcn.com>
#
# License: Apache License 2.0 (https://www.apache.org/licenses/LICENSE-2.0)
#
# The installer of RexxHTTP for Education is a Rexx program, install.rex, so
# it cannot say anything on a Mac where ooRexx is missing, or is there but
# cannot be found. This script can: it checks what install.rex needs
# (Homebrew, ooRexx 5.3.0 r13934 or later), says exactly what is missing and
# how to get it, puts right what it can with your permission, and then runs
# install.rex and opens the site in the browser.
#
# Double-click it in the Finder (macOS may ask you to confirm that you want
# to open it), or run it from the Terminal:
#
#   sh install/macos/install.command [--yes] [--port N] [--mod-orx] [--no-open]
#
#   --yes      Answer "yes" to every question, those of install.rex included.
#   --port N   Have Apache listen on port N instead of 8080.
#   --mod-orx  Serve RexxHTTP through mod_orx (beta), built on this Mac.
#   --no-open  Do not open the site in the browser at the end.
#   --help     Show this.
#
# It ends with 0 when RexxHTTP for Education is installed and its site
# answers; with 10 when this is not macOS, 11 when Homebrew is missing, 12
# when ooRexx is missing, 13 when ooRexx is too old, 14 when ooRexx is there
# but does not run; otherwise, with what install.rex ended with.

OOREXX_NEEDS="5.3.0 r13934"
OOREXX_URL="https://sourceforge.net/projects/oorexx/files/oorexx/5.3.0beta/"
HOMEBREW_URL="https://brew.sh/"

yes=0
open_site=1
port=8080
rexx_options=""
while [ $# -gt 0 ]; do
  case "$1" in
    --yes)     yes=1; rexx_options="$rexx_options --yes" ;;
    --no-open) open_site=0 ;;
    --mod-orx) rexx_options="$rexx_options --mod-orx" ;;
    --port)    [ $# -ge 2 ] || { echo "Missing value for --port."; exit 1; }
               port=$2; rexx_options="$rexx_options --port $2"; shift ;;
    --help)    sed -n '2,/^$/p' "$0" | sed -e 's/^# \{0,1\}//'; exit 0 ;;
    *)         echo "Invalid argument '$1'. Try --help."; exit 1 ;;
  esac
  shift
done

# ask "question": 0 for yes. Enter means yes; --yes answers for you.
ask() {
  [ "$yes" -eq 1 ] && return 0
  printf '%s (Y/n) ' "$1"
  read -r answer || return 1
  case "$answer" in ""|[Yy]*) return 0 ;; *) return 1 ;; esac
}

say() { printf '%s\n' "$@"; }

# The install directory is the parent of the directory this script is in.
here=$(cd "$(dirname "$0")" && pwd)
install_dir=$(dirname "$here")

say "" "RexxHTTP for Education: checking this Mac" \
       "=========================================" ""

if [ "$(uname -s)" != Darwin ]; then
  say "This script is for macOS. On Linux, go to the install directory and run" \
      "'rexx install'; on Windows, use rexxhttp-education-setup.exe."
  exit 10
fi

#-------------------------------------------------------------------------------
# Homebrew
#-------------------------------------------------------------------------------

brew_note=""
if ! command -v brew >/dev/null 2>&1; then
  # Installed, but not on the PATH of this shell? Its two homes: Apple
  # silicon, Intel.
  for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$candidate" ]; then
      eval "$("$candidate" shellenv)"
      brew_note=$candidate
      break
    fi
  done
fi
if ! command -v brew >/dev/null 2>&1; then
  say "Homebrew: NOT FOUND." "" \
      "RexxHTTP for Education uses Homebrew to install the Apache web server." \
      "To get Homebrew, open $HOMEBREW_URL" \
      "copy the command that the page shows, paste it into the Terminal and" \
      "follow what it says (at the end it tells you two commands to run, so" \
      "that the Terminal finds Homebrew: run them). Then run this installer" \
      "again." ""
  [ "$open_site" -eq 1 ] && ask "Open $HOMEBREW_URL in your browser now?" && open "$HOMEBREW_URL"
  exit 11
fi
say "Homebrew: found, at $(brew --prefix)."
if [ -n "$brew_note" ]; then
  say "  (The Terminal does not find it by itself: it is not on your PATH." \
      "  Homebrew's installer told you how to add it; you will need that to" \
      "  uninstall later. For this installation it does not matter.)"
fi

#-------------------------------------------------------------------------------
# ooRexx
#-------------------------------------------------------------------------------

rexx=$(command -v rexx 2>/dev/null)
rexx_on_path=1
if [ -z "$rexx" ]; then
  rexx_on_path=0
  # ooRexx for macOS is a folder that is dragged to Applications.
  # (oorexx5 is the folder's name; ooRexx5 is how its read-me writes it.)
  for candidate in /Applications/oorexx5 /Applications/ooRexx5 \
                   "$HOME/Applications/oorexx5" "$HOME/Applications/ooRexx5"; do
    if [ -x "$candidate/bin/rexx" ]; then
      rexx=$candidate/bin/rexx
      break
    fi
  done
fi
if [ -z "$rexx" ]; then
  say "ooRexx: NOT FOUND." "" \
      "RexxHTTP for Education needs ooRexx $OOREXX_NEEDS or later. To get it:" \
      "  1. Open $OOREXX_URL" \
      "     and download the file whose name ends in .macos.arm64.x86_64.dmg" \
      "     (take the newest one)." \
      "  2. Open the downloaded file, and drag the oorexx5 folder onto the" \
      "     Applications folder shown beside it." \
      "  3. Run this installer again: it will find ooRexx there and do the rest." ""
  [ "$open_site" -eq 1 ] && ask "Open that page in your browser now?" && open "$OOREXX_URL"
  exit 12
fi
rexx_bin=$(dirname "$rexx")
rexx_home=$(dirname "$rexx_bin")
say "ooRexx: found, at $rexx_home."

# A folder that came from a downloaded disk image carries macOS's quarantine
# mark, and macOS then refuses to run what is inside it.
if xattr -r "$rexx_home" 2>/dev/null | grep -q com.apple.quarantine; then
  say "  macOS has marked it as downloaded from the Internet (\"quarantine\")," \
      "  and will not run it until the mark is removed. ooRexx's own read-me" \
      "  says to remove it, with this command:" \
      "    xattr -dr com.apple.quarantine $rexx_home"
  if ask "  Run that command now?"; then
    xattr -dr com.apple.quarantine "$rexx_home" 2>/dev/null ||
      say "  It could not be removed. Run the command yourself, with sudo in front."
  fi
fi

if ! "$rexx" -v >/dev/null 2>&1; then
  say "" "ooRexx is there, but it does not run:" ""
  "$rexx" -v 2>&1 | head -5
  say "" "If macOS says that it cannot be opened, remove the quarantine mark:" \
      "  xattr -dr com.apple.quarantine $rexx_home" \
      "and run this installer again."
  exit 14
fi

# Recent enough? The rule is the installers' own (check-rexx.rex).
found=$(cd "$install_dir" && "$rexx" check-rexx.rex 2>&1)
if [ $? -ne 0 ]; then
  say "  It is too old: this is ooRexx $(printf '%s' "$found" | head -1), and" \
      "  RexxHTTP for Education needs $OOREXX_NEEDS or later. Get a newer one at" \
      "    $OOREXX_URL" \
      "  (the file whose name ends in .macos.arm64.x86_64.dmg), replace the" \
      "  folder $rexx_home with the new one, and run this installer again."
  exit 13
fi
say "  It is ooRexx $found."

if [ "$rexx_on_path" -eq 0 ]; then
  PATH=$rexx_bin:$PATH
  export PATH
  case "${SHELL:-/bin/zsh}" in
    */bash) profile=$HOME/.bash_profile ;;
    *)      profile=$HOME/.zshrc ;;
  esac
  say "  The Terminal does not find it by itself: its folder is not on your" \
      "  PATH. This installation does not need that, but you do, to run Rexx" \
      "  programs and to uninstall later. ooRexx's read-me says to add this" \
      "  line to $profile:" \
      "    export PATH=$rexx_bin:\$PATH"
  if grep -q "$rexx_bin" "$profile" 2>/dev/null; then
    say "  (It is already there: open a new Terminal window to use it.)"
  elif ask "  Add it now?"; then
    {
      echo ""
      echo "# ooRexx (added by the installer of RexxHTTP for Education)"
      echo "export PATH=$rexx_bin:\$PATH"
    } >> "$profile" &&
      say "  Added. It takes effect in the Terminal windows you open from now on."
  fi
fi

#-------------------------------------------------------------------------------
# The installation itself
#-------------------------------------------------------------------------------

say "" "Everything that the installer needs is here. Starting it." ""

cd "$install_dir" || exit 1
# $rexx_options is a list of words: no quotes.
# shellcheck disable=SC2086
"$rexx" install.rex $rexx_options
rc=$?

if [ "$rc" -eq 0 ] && [ "$open_site" -eq 1 ]; then
  open "http://localhost:$port/"
fi
exit "$rc"
