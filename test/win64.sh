#!/bin/sh
# win64 builds the form with one of every control for Windows and runs it
# under Wine, with the same mouse, keyboard and expected lines as the other
# sides.  Wine is not Windows: it is the same calls, answered by another
# program; .github/workflows/windows.yml asks Windows itself.  Exit status 77 when something it needs is not there.
#
# SHOTS=DIR keeps pictures.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fail () { echo "win64: FAIL: $1"; [ ! -f "${2:-}" ] || head -40 "$2"; exit 1; }
[ -d "${FPCSRC:-/usr/share/fpcsrc/$(fpc -iV)}/rtl/win64" ] || { echo "win64: skipped: no Free Pascal sources"; exit 77; }
command -v x86_64-w64-mingw32-gcc > /dev/null || { echo "win64: skipped: no MinGW"; exit 77; }
command -v wine64 > /dev/null || [ -x /usr/lib/wine/wine64 ] || { echo "win64: skipped: no Wine"; exit 77; }
# M9_WINE=no: Windows is checked on a real one (a VM), not under Wine
[ "${M9_WINE:-yes}" != no ] || { echo "win64: skipped: M9_WINE=no"; exit 77; }

sh build-windows.sh test/all/All.form > "$W/b" 2>&1 || fail "building All" "$W/b"
w=; if [ -n "${SHOTS:-}" ]; then mkdir -p "$SHOTS"; w=$SHOTS/All-windows.png; fi
sh test/native.sh build/windows/All/All.exe test/all/All.steps $w > "$W/out" 2> "$W/err" || fail "All under Wine" "$W/err"
diff test/all/All.expect "$W/out" > "$W/diff" || fail "All under Wine: not what All.expect says" "$W/diff"

L=build/windows.d/lib; mkdir -p build/windows/registers; cp $L/m9gui.dll build/windows/registers/
x86_64-w64-mingw32-gcc -O1 -w test/win64.c native/m9gui_win64.c $L/m9gui.dll -static -o build/windows/registers/registers.exe
: > "$W/none"
sh test/native.sh build/windows/registers/registers.exe "$W/none" > "$W/regs" 2>&1 || :
grep -q '^kept' "$W/regs" || fail "a call into the library loses registers" "$W/regs"
echo "win64: every control under Wine, $(wc -l < test/all/All.expect) lines, as expected; the library keeps the registers"
