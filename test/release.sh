#!/bin/sh
# release.sh [DIR] holds a release that tools/release.sh made, in DIR or
# build/release/VERSION:
#   sums       every file is what SHA256SUMS says, and one octet changed
#              in a copy is found (the control)
#   built      the source tarball and this system's libraries, unpacked
#              alone, build the Draw test with no Free Pascal at all (FPC
#              names `false'), and it prints test/Draw.expect -- on Linux
#              on a virtual display; on a Mac it is built and not run
#   windows    the same for Windows under Wine, where MinGW and Wine are;
#              RELEASE_WINE=no builds it only (GitHub's Wine drags otherwise)
# What a release brings is what an installed Studio has: this is install
# step 3 of docs/install-plan.md without the downloads.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
VERSION=$(cat VERSION)
R=$(realpath "${1:-build/release/$VERSION}")
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fail () { echo "release: FAIL: $1"; [ ! -f "${2:-}" ] || tail -20 "$2"; exit 1; }
sums () { if command -v sha256sum > /dev/null; then sha256sum -c --quiet SHA256SUMS; else shasum -a 256 -c --quiet SHA256SUMS; fi; }

# ---- sums ----
[ -f "$R/SHA256SUMS" ] || fail "no SHA256SUMS in $R"
( cd "$R" && sums ) > "$W/sums" 2>&1 || fail "a file is not what SHA256SUMS says" "$W/sums"
n=$(wc -l < "$R/SHA256SUMS" | tr -d ' ')
cp -R "$R" "$W/bad"
f=$(awk 'NR == 1 { print $2 }' "$R/SHA256SUMS")
printf 'x' | dd of="$W/bad/$f" bs=1 seek=100 conv=notrunc 2> /dev/null
! ( cd "$W/bad" && sums ) > /dev/null 2>&1 || fail "one octet changed in $f is not found"

# ---- built from the release alone ----
P=$(platform)
[ -f "$R/m9studio-$VERSION.tar.gz" ] || fail "no source tarball"
[ -f "$R/m9studio-lib-$P-$VERSION.tar.gz" ] || fail "no libraries for $P"
tar -C "$W" -xzf "$R/m9studio-$VERSION.tar.gz"
T=$W/m9studio-$VERSION
tar -C "$T" -xzf "$R/m9studio-lib-$P-$VERSION.tar.gz"
( cd "$T" && FPC=false sh build-native.sh test/Draw.m9 ) > "$W/b" 2>&1 || fail "Draw does not build from the release" "$W/b"
said="$n files as SHA256SUMS says, a changed one found; Draw built for $P without Free Pascal"
case $P in
linux-*)
  ( cd "$T" && sh test/native.sh build/native/Draw test/Draw.steps ) > "$W/out" 2> "$W/err" || fail "Draw" "$W/err"
  grep -v '^build' "$W/out" | diff "$T/test/Draw.expect" - > "$W/d" || fail "Draw: not what Draw.expect says" "$W/d"
  said="$said, and it ran as Draw.expect says" ;;
esac

# ---- Windows ----
if [ -f "$R/m9studio-lib-windows-x86_64-$VERSION.tar.gz" ] && command -v x86_64-w64-mingw32-gcc > /dev/null &&
   { command -v wine64 > /dev/null || [ -x /usr/lib/wine/wine64 ]; }; then
  tar -C "$T" -xzf "$R/m9studio-lib-windows-x86_64-$VERSION.tar.gz"
  ( cd "$T" && FPC=false sh build-windows.sh test/Draw.m9 ) > "$W/bw" 2>&1 || fail "Draw for Windows does not build from the release" "$W/bw"
  if [ "${RELEASE_WINE:-}" = no ]; then
    said="$said; for Windows built, not run"         # Windows itself runs it: windows.yml
  else
    ( cd "$T" && sh test/native.sh build/windows/Draw/Draw.exe test/Draw.steps ) > "$W/outw" 2> "$W/errw" || fail "Draw under Wine" "$W/errw"
    grep -v '^build' "$W/outw" | diff "$T/test/Draw.expect" - > "$W/d" || fail "Draw under Wine: not what Draw.expect says" "$W/d"
    said="$said; for Windows the same, under Wine"
  fi
  WINEPREFIX=$T/build/wine wineserver -k 2> /dev/null || :      # so that its folder can go
fi
echo "release $VERSION: $said"
