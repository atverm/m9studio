#!/bin/sh
# win64 builds the form with one of every control for Windows and runs it
# with the same mouse, keyboard and expected lines as the other sides: on
# the Windows that M9_WINVM names (an ssh host; test/winvm.sh), else under
# Wine.  Wine is not Windows: it is the same calls, answered by another
# program.  Exit status 77 when something it needs is not there.
#
# SHOTS=DIR keeps pictures.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fail () { echo "win64: FAIL: $1"; [ ! -f "${2:-}" ] || head -40 "$2"; exit 1; }
[ -d "${FPCSRC:-/usr/share/fpcsrc/$(fpc -iV)}/rtl/win64" ] || { echo "win64: skipped: no Free Pascal sources"; exit 77; }
command -v x86_64-w64-mingw32-gcc > /dev/null || { echo "win64: skipped: no MinGW"; exit 77; }
if [ -n "${M9_WINVM:-}" ]; then where="on $M9_WINVM"; else
  command -v wine64 > /dev/null || [ -x /usr/lib/wine/wine64 ] || { echo "win64: skipped: no Wine, and M9_WINVM names no Windows"; exit 77; }
  # M9_WINE=no: Windows is checked on a real one (M9_WINVM), not under Wine
  [ "${M9_WINE:-yes}" != no ] || { echo "win64: skipped: M9_WINE=no, and M9_WINVM names no Windows"; exit 77; }
  where="under Wine"
fi

sh build-windows.sh test/all/All.form > "$W/b" 2>&1 || fail "building All" "$W/b"
w=; if [ -n "${SHOTS:-}" ]; then mkdir -p "$SHOTS"; w=$SHOTS/All-windows.png; fi
sh test/winrun.sh All test/all/All.steps $w > "$W/out" 2> "$W/err" || fail "All $where" "$W/err"
diff test/all/All.expect "$W/out" > "$W/diff" || fail "All $where: not what All.expect says" "$W/diff"

L=build/windows.d/lib; mkdir -p build/windows/registers; cp $L/m9gui.dll build/windows/registers/
x86_64-w64-mingw32-gcc -O1 -w test/win64.c native/m9gui_win64.c $L/m9gui.dll -static -o build/windows/registers/registers.exe
: > "$W/none"
if [ -n "${M9_WINVM:-}" ]; then
  scp -q -o BatchMode=yes build/windows/registers/registers.exe "$M9_WINVM:C:/m9try/All/registers.exe" &&
    ssh -o BatchMode=yes "$M9_WINVM" 'C:\m9try\All\registers.exe' 2>&1 | tr -d '\r' > "$W/regs" || :
else
  sh test/native.sh build/windows/registers/registers.exe "$W/none" > "$W/regs" 2>&1 || :
fi
grep -q '^kept' "$W/regs" || fail "a call into the library loses registers" "$W/regs"
echo "win64: every control $where, $(wc -l < test/all/All.expect) lines, as expected; the library keeps the registers"
