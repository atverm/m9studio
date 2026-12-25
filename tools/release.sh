#!/bin/sh
# release.sh WHAT... makes the files of a release of M9 Studio in
# build/release/VERSION/, VERSION being the file VERSION's:
#   source    m9studio-VERSION.tar.gz, the sources of HEAD (git archive)
#   lib       m9studio-lib-PLATFORM-VERSION.tar.gz, the desktop libraries
#             of this system built with Free Pascal: lib/PLATFORM/libm9gui
#             and, where SynEdit is, libm9code
#   windows   m9studio-lib-windows-x86_64-VERSION.tar.gz, the same for
#             Windows, built on Linux with MinGW (as build-windows.sh does)
#   sums      SHA256SUMS of all the files there
# A tree with lib/PLATFORM/ in it builds programs without Free Pascal
# (build-native.sh, build-windows.sh); install.sh puts it there.
# test/release.sh holds what this makes.  .github/workflows/release.yml
# runs it on each system.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
VERSION=$(cat VERSION)
R=$HERE/build/release/$VERSION
mkdir -p "$R"
say () { echo "release: $*"; }

# a tar.gz with the same bytes for the same files, where GNU tar is
pack () {        # pack ARCHIVE DIR PATH...
  _a=$1; _d=$2; shift 2
  if tar --version 2> /dev/null | grep -q GNU; then
    tar -C "$_d" --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -cf - "$@" | gzip -n > "$_a"
  else
    tar -C "$_d" -cf - "$@" | gzip -n > "$_a"
  fi
}

libs () {        # libs PLATFORM BUILD-SCRIPT DIR NAME...
  _p=$1; _b=$2; _from=$3; shift 3
  T=$(mktemp -d)
  mkdir -p "$T/lib/$_p"
  M9STUDIO_FROM_SOURCE=1 M9STUDIO_OUT=$T/out sh "$_b" test/Draw.m9 > "$T/log" 2>&1 || { tail -20 "$T/log"; exit 1; }
  if M9STUDIO_FROM_SOURCE=1 M9STUDIO_OUT=$T/out sh "$_b" test/Tools.m9 > "$T/log2" 2>&1; then :
  else say "no code editor for $_p: $(grep -m1 -i 'synedit\|fail' "$T/log2")"; fi
  for n in "$@"; do
    f=$(ls "$_from"/$n 2> /dev/null | head -1)
    [ -z "$f" ] || cp "$f" "$T/lib/$_p/"
  done
  [ -n "$(ls "$T/lib/$_p")" ] || { say "FAIL: no library was built for $_p"; exit 1; }
  pack "$R/m9studio-lib-$_p-$VERSION.tar.gz" "$T" "lib/$_p"
  say "lib/$_p: $(ls "$T/lib/$_p" | tr '\n' ' ')"
  rm -rf "$T"
}

for what in "$@"; do
  case $what in
  source)
    [ -z "$(git status --porcelain -- . ':!build' 2> /dev/null)" ] || say "the tree has changes that are not committed: the tarball is HEAD's"
    git archive --format=tar --prefix="m9studio-$VERSION/" HEAD | gzip -n > "$R/m9studio-$VERSION.tar.gz"
    say "m9studio-$VERSION.tar.gz of $(git rev-parse --short HEAD)" ;;
  lib)
    P=$(platform)
    case $P in macos-*) SO=dylib ;; *) SO=so ;; esac
    libs "$P" build-native.sh "$HERE/build/native" "libm9gui.$SO" "libm9code.$SO" ;;
  windows)
    libs windows-x86_64 build-windows.sh "$HERE/build/windows.d/lib" m9gui.dll m9code.dll ;;
  sums)
    cd "$R"
    if command -v sha256sum > /dev/null; then sha256sum m9studio-*.tar.gz > SHA256SUMS
    else shasum -a 256 m9studio-*.tar.gz > SHA256SUMS; fi
    say "SHA256SUMS of $(wc -l < SHA256SUMS | tr -d ' ') files" ;;
  *) echo "usage: release.sh source | lib | windows | sums ..."; exit 2 ;;
  esac
done
