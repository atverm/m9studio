#!/bin/sh
# build-windows.sh PROG.m9 | PROG.form | PROG.project builds a program for 64-bit Windows,
# on Linux: build/windows/PROG/PROG.exe, with m9gui.dll and its pictures
# beside it, or m9code.dll for a program with a CodeEdit.  The folder is all there is to give to somebody.
# A program without Gui (a server: examples/Curve/CurveServer.m9) is built
# for the console, with no library beside it.
#
# M9STUDIO_OUT names another folder than build/.
# It needs m9c, MinGW's gcc, Free Pascal, and the sources of Free Pascal
# and of the LCL, for no distribution has their units for Windows.  On
# Debian and Ubuntu: gcc-mingw-w64-x86-64 fp-compiler fpc-source lcl-units
# lazarus-src.  FPCSRC and LAZARUS say where the sources are when they are
# not in /usr/share/fpcsrc/VERSION and /usr/lib/lazarus/VERSION.
set -e
[ $# -eq 1 ] || { echo "usage: build-windows.sh PROG.m9 | PROG.form | PROG.project"; exit 2; }
SRC=$(realpath "$1")
cd "$(dirname "$0")"; HERE=$(pwd)
. ./m9env.sh
case $SRC in *.form|*.project) sh m9form.sh "$SRC"; SRC=${SRC%.*}.m9 ;; esac
NAME=$(basename "$SRC" .m9)
# from Linux, MinGW's cross gcc; on Windows (Git Bash), the gcc of m9's
# package, which m9env.sh put on PATH, and no windres: no manifest then
W64=x86_64-w64-mingw32; CC64=$W64-gcc; RC64=$W64-windres
STATIC="-static"; LIBS="-lpthread -lbcrypt -lws2_32 -lpsapi"; WINDOWS=-mwindows; CDEF=; NATIVE=
# m9's gcc subset has no libgdi32, libcomdlg32, libpsapi or static libpthread
# (2026-12-27): its window subsystem by name, the pthread DLL beside the
# program, and psapi's call in kernel32 (PSAPI_VERSION=2)
case $(platform) in windows-*)
  CC64=gcc; RC64=windres; NATIVE=yes
  STATIC="-static-libgcc"; LIBS="-lpthread -lbcrypt -lws2_32"; WINDOWS="-Wl,--subsystem,windows"
  CDEF="-DNDEBUG -idirafter $HERE/native/winsub" ;;    # the headers the subset lacks, after its own
esac
command -v $CC64 > /dev/null || { echo "build-windows.sh: no $CC64"; exit 1; }

TO=${M9STUDIO_OUT:-$HERE/build}; OUT=$TO/windows/$NAME; W=$TO/windows.d/$NAME
rm -rf "$W"; mkdir -p "$OUT" "$W"; cd "$W"
closure "$SRC"
library "$SRC"
CONSOLE=; [ -f ./Gui.h ] || CONSOLE=yes
cd "$HERE"

LIB=$HERE/build/windows.d/lib
if [ -z "$CONSOLE" ]; then                   # a window: its library
PRE=$HERE/lib/windows-x86_64/$GUI.dll       # what a release brought
if [ -z "${M9STUDIO_FROM_SOURCE:-}" ] && [ -f "$PRE" ]; then
  mkdir -p "$LIB"; cmp -s "$PRE" "$LIB/$GUI.dll" || cp "$PRE" "$LIB/$GUI.dll"
elif [ ! -f "$LIB/$GUI.dll" ] || [ native/m9gui.lpr -nt "$LIB/$GUI.dll" ]; then
  FPCSRC=${FPCSRC:-/usr/share/fpcsrc/$($FPC -iV)}
  LAZARUS=${LAZARUS:-$(ls -d /usr/lib/lazarus/[0-9]* 2>/dev/null | tail -1)}
  R=$FPCSRC/rtl; P=$FPCSRC/packages
  [ -f "$R/win64/system.pp" ] || { echo "build-windows.sh: no Free Pascal sources in '$FPCSRC': set FPCSRC"; exit 1; }
  [ -d "$LAZARUS/lcl/interfaces/win32" ] || { echo "build-windows.sh: no LCL sources in '$LAZARUS': set LAZARUS"; exit 1; }
  mkdir -p "$LIB/rtl" "$LIB/lcl"
  pascal () { $FPC -n -Twin64 -Px86_64 -O2 -v0we -XP$W64- "$@" >> "$LIB/log" 2>&1 ||
              { grep -i 'error\|fatal' "$LIB/log" | head -5; echo "build-windows.sh: FAIL: $LIB/log"; exit 1; }; }
  : > "$LIB/log"

  # Free Pascal's run-time library, when it is not there from last time
  if [ ! -f "$LIB/rtl/buildrtl.ppu" ]; then
    set --
    for d in win inc x86_64 win64 objpas objpas/sysutils objpas/classes win/wininc; do set -- "$@" "-Fi$R/$d"; done
    for d in win win64 inc objpas x86_64 charmaps; do set -- "$@" "-Fu$R/$d"; done
    pascal "$@" "-FU$LIB/rtl" -Us -Sg "$R/win64/system.pp"
    for u in inc/uuchar objpas/objpas win64/sysinit inc/fpintres inc/strings win64/buildrtl; do
      pascal "$@" "-FU$LIB/rtl" "$R/$u.pp"
    done
  fi

  # the packages, the LCL and our library, from their sources
  set -- "-Fu$LIB/rtl"
  for d in rtl-objpas/src/inc rtl-objpas/src/win rtl-objpas/src/common rtl-extra/src/inc rtl-extra/src/win \
           rtl-unicode/src/inc rtl-generics/src rtl-generics/src/inc winunits-base/src winunits-jedi/src fcl-base/src \
           fcl-base/src/win fcl-image/src fcl-xml/src fcl-process/src fcl-process/src/win fcl-process/src/winall \
           fcl-json/src fcl-registry/src fcl-res/src paszlib/src pasjpeg/src hash/src regexpr/src chm/src; do
    [ ! -d "$P/$d" ] || set -- "$@" "-Fu$P/$d" "-Fi$P/$d"
  done
  for d in lcl lcl/interfaces/win32 lcl/widgetset lcl/forms components/lazutils components/freetype components/synedit; do
    set -- "$@" "-Fu$LAZARUS/$d"
  done
  for d in lcl/include lcl/interfaces/win32 components/lazutils components/synedit; do set -- "$@" "-Fi$LAZARUS/$d"; done
  [ $GUI = m9gui ] || set -- "$@" -dCODEEDIT
  pascal "$@" -Mobjfpc -Schgi -Cg -XX -Xs -dLCL -dLCLwin32 "-FU$LIB/lcl" "-o$LIB/$GUI.dll" native/m9gui.lpr
fi

fi
cd "$W"
cp "$M9RUNTIME/m9rt.c" .
[ -n "$CONSOLE" ] || cp "$HERE/native/m9gui_win64.c" .
# the runtime's number formatting, as m9env.sh's links adds it: Fmt and Plot
# (which Map, under Gui's MapChart, imports) call it
[ ! -f "$M9RUNTIME/fmtshim.c" ] || { [ ! -f ./Fmt.h ] && [ ! -f ./Plot.h ]; } || cp "$M9RUNTIME/fmtshim.c" .
# sockets for a program that names Tcp or Http (Zip does, under MapChart):
# the runtime's, which Windows has, and no TLS (native/notls_win64.c)
if [ -f ./Tcp.h ] || [ -f ./Http.h ]; then cp "$M9RUNTIME/tcpshim.c" "$HERE/native/notls_win64.c" . ; fi
# no Blosc on Windows: ZarrStore refuses a chunk packed with it (native/noblosc_win64.c)
[ ! -f ./ZarrStore.h ] || cp "$HERE/native/noblosc_win64.c" .
# SHA-256 (Hash): the runtime's shim has a portable loop for Windows
[ ! -f ./Hash.h ] || cp "$M9RUNTIME/sha256shim.c" .
# SQLite: its amalgamation compiled in, with the runtime's shim (tools/sqlite.sh)
if [ -f ./Sqlite.h ]; then
  sh "$HERE/tools/sqlite.sh" || exit 1
  cp "$M9RUNTIME/sqliteshim.c" "$HERE/build/sqlite/sqlite3.c" "$HERE/build/sqlite/sqlite3.h" .
fi
# no libpq on Windows: a connection is refused, and says why (native/nopq_win64.c)
[ ! -f ./Pg.h ] || cp "$HERE/native/nopq_win64.c" .
export M9RUNTIME CC64 CDEF
ls ./*.c | xargs -P "$J" -I{} sh -c '$CC64 -std=gnu11 -O2 -w $CDEF -iquote "$M9RUNTIME" -iquote . -c "$1"' sh {}
if [ -n "$CONSOLE" ]; then
  $CC64 ./*.o $STATIC $LIBS -s -o "$OUT/$NAME.exe"
else
  if command -v $RC64 > /dev/null; then
    echo "1 24 \"$HERE/native/m9gui.manifest\"" > manifest.rc
    $RC64 manifest.rc -o manifest.o
  fi
  $CC64 ./*.o "$LIB/$GUI.dll" $STATIC $LIBS -s $WINDOWS -o "$OUT/$NAME.exe"
  cp "$LIB/$GUI.dll" "$OUT/"
fi
[ -z "$NATIVE" ] || cp "$(dirname "$(command -v $CC64)")/libwinpthread-1.dll" "$OUT/" 2>/dev/null || :
pictures "$SRC" "$OUT"
mapfiles "$SRC" "$OUT"
echo "build-windows.sh: built $OUT/$NAME.exe"
