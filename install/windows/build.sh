#!/bin/sh
# Build the Windows installer of RexxHTTP for Education.
#
#   install/windows/build.sh [OUTPUT-DIRECTORY]
#
# It runs on Linux (and anywhere else with a POSIX shell): it needs makensis
# (NSIS 3; the "nsis" package on Debian and Ubuntu), curl, tar and sha256sum.
# The result is OUTPUT-DIRECTORY/rexxhttp-education-setup.exe; the default
# output directory is build/, at the root of the package.
#
# The installer carries two things: this package, as it is in the working
# tree, and the Apache named in apache.pin, which is downloaded here and
# checked against its SHA-256.
#
# With MODORX_BIN set to a directory that holds mod_orx's Windows binaries
# (mod_orx.so and oorexx-host.exe, built by mod_orx/build.cmd against that
# same Apache: the "Windows installer" workflow does it), it carries them too,
# in install/windows/mod_orx, and the wizard offers to serve RexxHTTP through
# mod_orx. Without it, the installer is built without that option.

set -eu

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
out=${1:-$root/build}
mkdir -p "$out"
out=$(cd "$out" && pwd)

. "$here/apache.pin"

# 1. Apache: download once, check always.
zip="$out/$(basename "$APACHE_ZIP_URL")"
if [ ! -f "$zip" ]; then
  echo "Downloading $APACHE_ZIP_URL"
  curl -sSfL --retry 3 -A "Mozilla/5.0 (Windows NT 10.0; Win64; x64)" \
       -o "$zip.part" "$APACHE_ZIP_URL"
  mv "$zip.part" "$zip"
fi
echo "$APACHE_ZIP_SHA256  $zip" | sha256sum -c -

# 2. The package: the files git knows about (so nothing built, cached or
#    ignored gets in), or the whole tree when this is not a git clone. The
#    repository's own machinery (.github) is not part of the package.
pkg="$out/pkg"
rm -rf "$pkg"
mkdir -p "$pkg"
if git -C "$root" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  (cd "$root" && git ls-files -z --cached --others --exclude-standard) |
    (cd "$root" && tar --null -T - -cf - --ignore-failed-read 2>/dev/null) |
    tar -xf - -C "$pkg"
  version=$(git -C "$root" log -1 --format=%cd --date=format:%Y.%m.%d)
else
  (cd "$root" && tar -cf - --exclude=./build .) | tar -xf - -C "$pkg"
  version=$(date +%Y.%m.%d)
fi
rm -rf "$pkg/.github" "$pkg/build"
# 2b. mod_orx's binaries, when given.
modorx=""
if [ -n "${MODORX_BIN:-}" ]; then
  for f in mod_orx.so oorexx-host.exe; do
    [ -f "$MODORX_BIN/$f" ] || { echo "MODORX_BIN: $MODORX_BIN/$f not found" >&2; exit 1; }
  done
  mkdir -p "$pkg/install/windows/mod_orx"
  cp "$MODORX_BIN/mod_orx.so" "$MODORX_BIN/oorexx-host.exe" "$pkg/install/windows/mod_orx/"
  modorx="-DMODORX=1"
  echo "With mod_orx's binaries, from $MODORX_BIN"
fi
version=${VERSION:-$version}
# Windows wants four numbers in a file's version: YYYY.MM.DD gets a 0 as its
# fourth, and YYYY.MM.DD.N (a second release on the same day) already has it.
case "$version" in
  *.*.*.*) fileversion=$version ;;
  *)       fileversion=$version.0 ;;
esac

# 3. The installer.
makensis -V2 \
  "-DPKGDIR=$pkg" \
  "-DAPACHE_ZIP=$zip" \
  "-DAPACHE_VERSION=$APACHE_VERSION" \
  "-DVERSION=$version" \
  "-DFILEVERSION=$fileversion" \
  "-DOUTFILE=$out/rexxhttp-education-setup.exe" \
  $modorx \
  "$here/rexxhttp-education.nsi"

ls -l "$out/rexxhttp-education-setup.exe"
