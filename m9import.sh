#!/bin/sh
# m9import.sh NAME.lfm [DIR] makes an M9 project of a Lazarus form, in DIR
# or in this folder.  tools/m9import.m9 says what it writes, and builds
# it first when its source is newer.
set -e
[ $# -ge 1 ] && [ $# -le 2 ] || { echo "usage: m9import.sh NAME.lfm [DIR]"; exit 2; }
LFM=$(realpath "$1"); mkdir -p "${2:-.}"; DIR=$(realpath "${2:-.}")
cd "$(dirname "$0")"; HERE=$(pwd)
BIN=$HERE/build/tools/m9import
if [ ! -x "$BIN" ] || [ -n "$(find tools/m9import.m9 src/*.m9 -newer "$BIN")" ]; then
  . ./m9env.sh
  mkdir -p build/tools/m9import.d; cd build/tools/m9import.d
  "$M9C" -I "$HERE/src" --make --dev -o m9import "$HERE/tools/m9import.m9" > log 2>&1 || { cat log; exit 1; }
  mv m9import "$BIN"
fi
exec "$BIN" "$LFM" "$DIR"
