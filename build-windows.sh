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
# a path that is whole already is taken as it is: no program started for
# it (on Windows each costs much; build-console.sh reads this in a subshell)
case $1 in /*|[A-Za-z]:/*) SRC=$1 ;; *) SRC=$(realpath "$1") ;; esac
case $0 in */*) cd "${0%/*}" ;; esac; HERE=$PWD
. ./m9env.sh
case $SRC in *.form|*.project) _sub m9form.sh "$SRC"; SRC=${SRC%.*}.m9 ;; esac
NAME=${SRC##*/}; NAME=${NAME%.m9}
# from Linux, MinGW's cross gcc; on Windows (Git Bash), the gcc of m9's
# package, which m9env.sh put on PATH, and no windres: no manifest then
W64=x86_64-w64-mingw32; CC64=$W64-gcc; RC64=$W64-windres
# no timestamp in the .exe: the same objects make the same program
STATIC="-static -Wl,--no-insert-timestamp"; LIBS="-lpthread -lbcrypt -lws2_32 -lpsapi"; WINDOWS=-mwindows; CDEF=
# on Windows the same flags: m9's gcc has gdi32, comdlg32, psapi, a static
# libpthread and assert.h since 0.33.0
case $M9STUDIO_PLATFORM in windows-*) CC64=gcc; RC64=windres ;; esac
command -v $CC64 > /dev/null || { echo "build-windows.sh: no $CC64"; exit 1; }

TO=${M9STUDIO_OUT:-$HERE/build}; OUT=$TO/windows/$NAME; W=$TO/windows.d/$NAME
case $M9STUDIO_PLATFORM in
windows-*)
  # On Windows the objects of the last build stay in W, and m9c --make
  # rebuilds only the modules that changed and those downstream: a Build
  # after an edit of one form takes 2 s, not 30.  They are -O0 (--dev), as
  # m9c has it for the edit loop; a cross build from Linux is -O2.  Another
  # m9c starts from nothing: one at another path, or one newer than the
  # objects (m9c.txt names the one that made them).  No program is started
  # to find out: each costs a tenth of a second or more here.
  [ -d "$W" ] && [ -d "$OUT" ] || mkdir -p "$OUT" "$W"
  cd "$W"
  _was=; [ ! -f m9c.txt ] || read -r _was < m9c.txt || :
  if [ "$_was" != "$M9C" ] || [ "$M9C" -nt m9c.txt ]; then
    rm -f ./*.o ./*.h ./*.c; echo "$M9C" > m9c.txt
  fi
  "$M9C" -I "$HERE/src" --make --dev -c "$SRC"
  # The program's modules are its header and those it includes, all the
  # way down (a header includes every module its module imports).  A
  # module no longer among them goes, with its object.
  GONE=$(awk -v root="$NAME" '
    FNR == 1 { m = FILENAME; sub(/^\.\//, "", m); sub(/\.h$/, "", m); has[m] = 1 }
    /^#include "/ { i = $2; gsub(/"/, "", i); sub(/\.h$/, "", i); dep[m] = dep[m] " " i }
    END { n = 1; todo[1] = root; seen[root] = 1
          while (n > 0) { x = todo[n--]; k = split(dep[x], d, " ")
            for (j = 1; j <= k; j++) if ((d[j] in has) && !(d[j] in seen)) { seen[d[j]] = 1; todo[++n] = d[j] } }
          for (m in has) if (!(m in seen)) print m }' ./*.h)
  for g in $GONE; do rm -f "$g.h" "$g.o"; done ;;
*)
  rm -rf "$W"; mkdir -p "$OUT" "$W"; cd "$W"
  closure "$SRC" ;;
esac
library "$SRC"
CONSOLE=; [ -f ./Gui.h ] || CONSOLE=yes
cd "$HERE"

LIB=$HERE/build/windows.d/lib
if [ -z "$CONSOLE" ]; then                   # a window: its library
PRE=$HERE/lib/windows-x86_64/$GUI.dll       # what a release brought
if [ -z "${M9STUDIO_FROM_SOURCE:-}" ] && [ -f "$PRE" ]; then
  [ -f "$LIB/$GUI.dll" ] && [ ! "$PRE" -nt "$LIB/$GUI.dll" ] || { mkdir -p "$LIB"; cp "$PRE" "$LIB/$GUI.dll"; }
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
# put FILE ... . copies the C the program needs beside its modules, only
# when it is not there or newer than the copy: an object kept from the
# last build is then not older than its C, and is not compiled again
WANT=" "
put () {
  for f; do
    [ "$f" != . ] || continue
    b=${f##*/}; WANT="$WANT$b "
    [ -f "$b" ] && [ ! "$f" -nt "$b" ] || cp "$f" "$b"
  done
}
put "$M9RUNTIME/m9rt.c" .
[ -n "$CONSOLE" ] || put "$HERE/native/m9gui_win64.c" .
# the runtime's number formatting, as m9env.sh's links adds it: Fmt and Plot
# (which Map, under Gui's MapChart, imports) call it
[ ! -f "$M9RUNTIME/fmtshim.c" ] || { [ ! -f ./Fmt.h ] && [ ! -f ./Plot.h ]; } || put "$M9RUNTIME/fmtshim.c" .
# sockets for a program that names Tcp or Http (Zip does, under MapChart):
# the runtime's, with its TLS, on the OpenSSL of m9's Windows package
# (tools/m9win.sh), which verifies servers with Windows' own certificates.
# Blosc for one that names ZarrStore: its DLL, and those it loads, go
# beside the program.  M9WIN_NONE=1 builds without them, as before:
# https and Blosc chunks are refused (native/notls_win64.c, noblosc_win64.c)
MW=$HERE/build/m9win; EXTRA=; DLLS=
if [ -f ./Tcp.h ] || [ -f ./Http.h ] || [ -f ./ZarrStore.h ]; then
  [ -n "${M9WIN_NONE:-}" ] || sh "$HERE/tools/m9win.sh" || exit 1
fi
if [ -f ./Tcp.h ] || [ -f ./Http.h ]; then
  put "$M9RUNTIME/tcpshim.c" .
  if [ -n "${M9WIN_NONE:-}" ]; then put "$HERE/native/notls_win64.c" .
  else put "$M9RUNTIME/tlsshim.c" . ; EXTRA="$MW/lib/libssl.a $MW/lib/libcrypto.a -lcrypt32 -luser32 -ladvapi32"; fi
fi
if [ -f ./ZarrStore.h ]; then
  if [ -n "${M9WIN_NONE:-}" ]; then put "$HERE/native/noblosc_win64.c" .
  else EXTRA="$EXTRA $MW/lib/libblosc.dll.a"; DLLS=$MW/bin; fi
fi
[ -n "${M9WIN_NONE:-}" ] || CDEF="$CDEF -I$MW/include"
# SHA-256 (Hash): the runtime's shim has a portable loop for Windows
[ ! -f ./Hash.h ] || put "$M9RUNTIME/sha256shim.c" .
# SQLite: its amalgamation compiled in, with the runtime's shim (tools/sqlite.sh)
if [ -f ./Sqlite.h ]; then
  sh "$HERE/tools/sqlite.sh" || exit 1
  put "$M9RUNTIME/sqliteshim.c" "$HERE/build/sqlite/sqlite3.c" "$HERE/build/sqlite/sqlite3.h" .
fi
# no libpq on Windows: a connection is refused, and says why (native/nopq_win64.c)
[ ! -f ./Pg.h ] || put "$HERE/native/nopq_win64.c" .
# on Windows, C the program no longer needs goes, with its object (the
# modules' own C is not there: m9c --make removed it)
case $M9STUDIO_PLATFORM in windows-*)
  for c in ./*.c; do case $WANT in *" ${c#./} "*) ;; *) rm -f "$c" "${c%.c}.o" ;; esac; done ;;
esac
# the C whose object is not there or older: all of it after a cross
# build's empty folder
export M9RUNTIME CC64 CDEF
_cs=; for c in ./*.c; do [ "${c%.c}.o" -nt "$c" ] || _cs="$_cs $c"; done
[ -z "$_cs" ] || printf '%s\n' $_cs |
  xargs -P "$J" -I{} sh -c '$CC64 -std=gnu11 -O2 -w $CDEF -iquote "$M9RUNTIME" -iquote . -c "$1"' sh {}
if [ -n "$CONSOLE" ]; then
  rm -f manifest.o
  # M9WIN_WINDOWED=yes: a program with no window of its own that is started
  # from the desktop, which is not to open a console (the installer's
  # starter, examples/Setup/Unwrap.m9)
  $CC64 ./*.o $EXTRA $STATIC $LIBS -s ${M9WIN_WINDOWED:+$WINDOWS} -o "$OUT/$NAME.exe"
else
  if command -v $RC64 > /dev/null; then
    echo "1 24 \"$HERE/native/m9gui.manifest\"" > manifest.rc
    $RC64 manifest.rc -o manifest.o
  fi
  $CC64 ./*.o "$LIB/$GUI.dll" $EXTRA $STATIC $LIBS -s $WINDOWS -o "$OUT/$NAME.exe"
  [ -f "$OUT/$GUI.dll" ] && [ ! "$LIB/$GUI.dll" -nt "$OUT/$GUI.dll" ] || cp "$LIB/$GUI.dll" "$OUT/"
fi
[ -z "$DLLS" ] || cp "$DLLS"/*.dll "$OUT/"
pictures "$SRC" "$OUT"
mapfiles "$SRC" "$OUT"
echo "build-windows.sh: built $OUT/$NAME.exe"
