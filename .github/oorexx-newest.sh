#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# .github/oorexx-newest.sh SUFFIX -- the newest build of ooRexx 5.3.0 that
# SourceForge has for one platform, the one a student would download today.
#
#   SUFFIX  what follows the revision in the file's name:
#           ubuntu2404.x86_64.deb, macos.arm64.x86_64.dmg, windows.x86_64.exe...
#
# Prints the revision. Under GitHub Actions it also sets OOREXX_REV and
# OOREXX_URL for the steps that follow, and names the revision in the run's
# summary.
#
# Nothing is pinned (the family's rule since 7 Dec 2026, while ooRexx 5.3.0
# is in alpha): SourceForge keeps only its newest builds, so a pinned
# revision breaks as soon as its files are deleted. The installers are
# tested with what a student installs, SourceForge's packages, not with a
# build from SVN. The minimum the installers ask for is a separate thing:
# RexxVersionOK, in install/InstallHelpers.cls.
# -----------------------------------------------------------------------------
set -euo pipefail

SUFFIX=${1:?usage: oorexx-newest.sh SUFFIX}
FILES=https://sourceforge.net/projects/oorexx/files/oorexx/5.3.0beta

page=""
for n in 1 2 3 4 5; do
  page=$(curl -sSfL --max-time 60 "$FILES/") && break
  echo "attempt $n to read $FILES failed; trying again in $((n * 10)) s" >&2
  sleep $((n * 10)); page=""
done
[ -n "$page" ] || { echo "cannot read $FILES" >&2; exit 1; }

# Dots in the suffix are literal.
re="oorexx-5\.3\.0-([0-9]+)\.${SUFFIX//./\\.}"
rev=$(printf '%s' "$page" | grep -oE "$re" | sed -E "s/$re/\1/" | sort -n | tail -1)
[ -n "$rev" ] || { echo "no build for $SUFFIX in $FILES" >&2; exit 1; }

url="$FILES/oorexx-5.3.0-$rev.$SUFFIX/download"
if [ -n "${GITHUB_ENV:-}" ]; then
  { echo "OOREXX_REV=$rev"; echo "OOREXX_URL=$url"; } >> "$GITHUB_ENV"
  [ -z "${GITHUB_STEP_SUMMARY:-}" ] ||
    echo "ooRexx: SourceForge's newest build for $SUFFIX, **r$rev**" >> "$GITHUB_STEP_SUMMARY"
  echo "::notice title=ooRexx::SourceForge's newest build for $SUFFIX: r$rev"
fi
echo "$rev"
