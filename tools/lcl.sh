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
# Our changes to the LCL for WIDGETSET (native/lcl/WIDGETSET.diff): what
# Lazarus 4.8 does not do yet for us (keys, combos, sizes; the diff says
# why at each place).  Put in once; a tree that has them is left as it is.
D=$HERE/native/lcl/$W.diff
if [ -f "$D" ]; then
  if git -C "$L" apply --check "$D" 2> /dev/null; then git -C "$L" apply "$D"; echo "lcl: $W.diff put in"
  elif git -C "$L" apply --check -R "$D" 2> /dev/null; then echo "lcl: $W.diff is in"
  else echo "lcl: FAIL: $W.diff fits neither way in $L"; exit 1; fi
fi
log=$L/build-$W.log; : > "$log"
# For Cocoa, Free Pascal assembles through native/macos/clang, which names
# the Objective-C method lists so that Apple's linker of 2026 takes them, as
# build-native.sh does for the library: units built without it do not link.
OPT=; [ "$W" != cocoa ] || OPT="-FD$HERE/native/macos"
step () { echo "lcl: $*"; make "$@" PP="$PP" OPT="$OPT" >> "$log" 2>&1 || { tail -30 "$log"; echo "lcl: FAIL: $log"; exit 1; }; }
for d in packager/registration components/lazutils components/freetype components/lazedit; do step -C "$L/$d"; done
step -C "$L/lcl" lclbase intf LCL_PLATFORM="$W"
step -C "$L/components/synedit" LCL_PLATFORM="$W"
echo "lcl: Lazarus $TAG for $W in $L"
