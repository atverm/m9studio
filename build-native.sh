#!/bin/sh
# build-native.sh PROG.m9 builds a desktop program: build/native/PROG,
# and libm9gui.so beside it, which it finds there; libm9code.so for a program
# with a CodeEdit.
#
# PROG.form is a form file, and PROG.project names several: m9form writes
# their program first, beside it.
# M9STUDIO_OUT names another folder than build/.
# M9STUDIO_DEBUG=1 builds for a debugger: m9c -g (m9 0.34.1 or later gives
# each statement its own line), the runtime with -g and M9_DEBUG (where
# m9_raised is), the link with -g.  The IDE's Debug builds so, in a
# folder of its own.
# It needs m9c, gcc, Free Pascal and the LCL for GTK 3, which no
# distribution has: tools/lcl.sh builds it in build/lazarus, from Lazarus
# 4.8 (Debian and Ubuntu: fp-compiler fp-units-misc libgtk-3-dev git).
# LAZARUS names another Lazarus, and WIDGETSET another widget set than
# gtk3 (gtk2: Ubuntu's lcl-gtk2, /usr/lib/lazarus/VERSION).  A release's
# lib/PLATFORM/ makes all of this unneeded.
# For Windows there is build-windows.sh.  On macOS, LAZARUS names a
# Lazarus with the LCL compiled for cocoa, and CC Homebrew's gcc;
# .github/workflows/macos.yml makes both, on Apple silicon.
set -e
[ $# -eq 1 ] || { echo "usage: build-native.sh PROG.m9 | PROG.form | PROG.project"; exit 2; }
# a path that is whole already is taken as it is: no program started for
# it (on Windows each costs much; build-console.sh reads this in a subshell)
case $1 in /*|[A-Za-z]:/*) SRC=$1 ;; *) SRC=$(realpath "$1") ;; esac
case $0 in */*) cd "${0%/*}" ;; esac; HERE=$PWD
. ./m9env.sh
case $SRC in *.form|*.project) _sub m9form.sh "$SRC"; SRC=${SRC%.*}.m9 ;; esac
NAME=${SRC##*/}; NAME=${NAME%.m9}

# on Windows (Git Bash) a native program is what build-windows.sh makes:
# it goes to build/native, as here, with its library beside it (copied
# when it is newer than the one there)
case $M9STUDIO_PLATFORM in windows-*)
  _sub build-windows.sh "$SRC"
  TO=${M9STUDIO_OUT:-$HERE/build}; [ -d "$TO/native" ] || mkdir -p "$TO/native"
  # -R: a program with a map has its map/ folder there too (Curve)
  cp -R -u "$TO/windows/$NAME/"* "$TO/native/"
  echo "build-native.sh: built $TO/native/$NAME.exe"
  exit 0 ;;
esac

SO=so; WIDGETS=gtk3; RPATH='-Wl,-rpath,$ORIGIN'; NAMED=
if [ "$(uname)" = Darwin ]; then
  SO=dylib; WIDGETS=cocoa; RPATH=-Wl,-rpath,@executable_path; NAMED="-k-install_name -k@rpath/lib@GUI@.dylib -k-framework -kUserNotifications -XR$(xcrun --show-sdk-path)"
  LAZARUS=${LAZARUS:-$(ls -d /Applications/Lazarus /Library/Lazarus 2>/dev/null | tail -1)}
fi
CC=${CC:-gcc}
LIB=$HERE/build/native; OUT=${M9STUDIO_OUT:-$HERE/build}/native; mkdir -p "$LIB" "$OUT/$NAME.d"

G=; RTG=-O2
[ -z "${M9STUDIO_DEBUG:-}" ] || { G=-g; RTG="-O0 -g -DM9_DEBUG"; }
cd "$OUT/$NAME.d"
# shellcheck disable=SC2086
"$M9C" -I "$HERE/src" --make --dev $G -c "$SRC"
library "$SRC"
links "$SRC"
cd "$HERE"

# the library: the one a release brought, or built when it is older than its source
PRE=$HERE/lib/$M9STUDIO_PLATFORM/lib$GUI.$SO
if [ -z "${M9STUDIO_FROM_SOURCE:-}" ] && [ -f "$PRE" ]; then
  mkdir -p "$LIB"; cmp -s "$PRE" "$LIB/lib$GUI.$SO" || cp "$PRE" "$LIB/lib$GUI.$SO"
elif [ ! -f "$LIB/lib$GUI.$SO" ] || [ native/m9gui.lpr -nt "$LIB/lib$GUI.$SO" ]; then
  WIDGETSET=${WIDGETSET:-$WIDGETS}
  if [ -z "${LAZARUS:-}" ]; then
    if [ -d "$HERE/build/lazarus/lcl" ] || [ "$WIDGETSET" != gtk2 ]; then LAZARUS=$HERE/build/lazarus
    else LAZARUS=$(ls -d /usr/lib/lazarus/[0-9]* 2>/dev/null | tail -1); fi
  fi
  CPU=$($FPC -iTP)-$($FPC -iTO)
  [ -d "$LAZARUS/lcl/units/$CPU/$WIDGETSET" ] ||
    { echo "build-native.sh: no LCL units for $WIDGETSET in '$LAZARUS': sh tools/lcl.sh makes them, or set LAZARUS"; exit 1; }
  mkdir -p "$LIB/$GUI.d"
  set --
  # what Free Pascal 3.2.2 writes for Cocoa, Apple's linker of 2026 refuses
  [ "$WIDGETSET" != cocoa ] || set -- "-FD$HERE/native/macos"
  if [ $GUI = m9code ]; then
    [ -d "$LAZARUS/components/synedit/units/$CPU/$WIDGETSET" ] ||
      { echo "build-native.sh: no SynEdit units for $WIDGETSET in '$LAZARUS'"; exit 1; }
    set -- "$@" -dCODEEDIT "-Fu$LAZARUS/components/synedit/units/$CPU/$WIDGETSET"
    [ ! -d "$LAZARUS/components/lazedit/lib/$CPU" ] || set -- "$@" "-Fu$LAZARUS/components/lazedit/lib/$CPU"    # Lazarus 4
  fi
  $FPC -l- -v0we $(echo "$NAMED" | sed "s/@GUI@/$GUI/") "$@" -Cg -O2 -XX -Xs -dLCL "-dLCL$WIDGETSET" \
      "-Fu$LAZARUS/lcl/units/$CPU" "-Fu$LAZARUS/lcl/units/$CPU/$WIDGETSET" \
      "-Fu$LAZARUS/components/lazutils/lib/$CPU" "-Fu$LAZARUS/packager/units/$CPU" \
      "-FU$LIB/$GUI.d" "-o$LIB/lib$GUI.$SO" native/m9gui.lpr > "$LIB/$GUI.d/log" 2>&1 ||
    { cat "$LIB/$GUI.d/log"; echo "build-native.sh: FAIL building lib$GUI.$SO"; exit 1; }
fi

# by its name, so that a program that has the old one open keeps it
cmp -s "$LIB/lib$GUI.$SO" "$OUT/lib$GUI.$SO" ||
  { cp "$LIB/lib$GUI.$SO" "$OUT/new.$$"; mv "$OUT/new.$$" "$OUT/lib$GUI.$SO"; }

cd "$OUT/$NAME.d"
# shellcheck disable=SC2086
[ m9rt.o -nt "$M9RUNTIME/m9rt.c" ] || "$CC" $RTG -w -c "$M9RUNTIME/m9rt.c" -iquote "$M9RUNTIME" -o m9rt.o
# shellcheck disable=SC2086
"$CC" $G ./*.o $LINKS -iquote "$M9RUNTIME" -L"$OUT" -l$GUI -lpthread -lm "$RPATH" -o "$OUT/$NAME"
pictures "$SRC" "$OUT"
mapfiles "$SRC" "$OUT"
echo "build-native.sh: built $OUT/$NAME"
