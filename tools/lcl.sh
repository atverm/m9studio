#!/bin/sh
# lcl.sh [WIDGETSET] builds the part of Lazarus the desktop library needs,
# in build/lazarus: the LCL for WIDGETSET (gtk3 on Linux, cocoa on macOS,
# by default), and SynEdit, the code editor, for it.  build-native.sh takes
# that Lazarus when LAZARUS names none.  No distribution has the LCL for
# GTK 3, so on Linux this is how there is one; a release brings the
# library built, and a user needs none of this (docs/install-plan.md).
# It needs Free Pascal, git, and on Linux GTK 3's headers (libgtk-3-dev).
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
TAG=lazarus_4_8
case $(uname -s) in Darwin) W=${1:-cocoa} ;; *) W=${1:-gtk3} ;; esac
L=$HERE/build/lazarus
FPC=${FPC:-fpc}
PP=$(command -v "$FPC")
mkdir -p build
[ -d "$L/lcl" ] || git clone -q --depth 1 -b "$TAG" https://gitlab.com/freepascal.org/lazarus/lazarus.git "$L"
log=$L/build-$W.log; : > "$log"
step () { echo "lcl: $*"; make "$@" PP="$PP" >> "$log" 2>&1 || { tail -30 "$log"; echo "lcl: FAIL: $log"; exit 1; }; }
for d in packager/registration components/lazutils components/freetype components/lazedit; do step -C "$L/$d"; done
step -C "$L/lcl" lclbase intf LCL_PLATFORM="$W"
step -C "$L/components/synedit" LCL_PLATFORM="$W"
echo "lcl: Lazarus $TAG for $W in $L"
