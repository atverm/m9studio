#!/bin/sh
# stage5 holds the claims for the IDE (stage 1 of docs/ide-plan.md).
#
#   editor     the page's editor is the tutorial's, byte for byte (m9c's
#              tools/edit/cell.js, when that is here)
#   bytes      m9form writes the committed bytes of ide/
#   tools      a CodeEdit, a tool bar, a status bar, keys, controls that come
#              and go, a window that asks, a program beside: test/Tools.m9
#              says the same on the desktop, under Wine and in Chromium,
#              which cannot start a program
#   small      a program without a CodeEdit does not carry the editor
#   edit       the IDE on a copy of its own source: a mistake is found and
#              gone to, unsaved texts are checked together, find, replace
#              and undo, the copy is built anew and run, what others change
#              on the disk is taken in and never written over unasked
#   page       a new project, run in a page and stopped; a new module
#
# SHOTS=DIR keeps pictures.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
M9C=$(realpath "$M9C"); export M9C
[ -z "${SHOTS:-}" ] || { mkdir -p "$SHOTS"; SHOTS=$(realpath "$SHOTS"); }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fail () { echo "stage5: FAIL: $1"; [ ! -f "${2:-}" ] || cat "$2"; exit 1; }
shot () { [ -z "${SHOTS:-}" ] || echo "$SHOTS/$1.png"; }

T=$(dirname "$M9LIBRARY")/tools/edit/cell.js; same="; the tutorial's is not here"
if [ -f "$T" ]; then cmp "$T" web/cell.js || fail "web/cell.js is not $T"; same=", the tutorial's own"; fi

sh m9form.sh ide/Ide.project > "$W/gen" 2>&1 || fail "m9form on Ide.project" "$W/gen"
[ ! -s "$W/gen" ] || fail "ide/: what m9form writes is not what is committed" "$W/gen"

# the libraries first: the builds beside each other share them
sh build-native.sh ide/Ide.project > "$W/bi" 2>&1 || fail "building the IDE" "$W/bi"
sh build-native.sh examples/Mean.form > "$W/bm" 2>&1 || fail "building Mean" "$W/bm"
! ldd build/native/Mean | grep -q m9code && ldd build/native/Ide | grep -q m9code || fail "which library a program has"
sh build-native.sh test/Tools.m9 > "$W/bt" 2>&1 || fail "building Tools for the desktop" "$W/bt"
WINE=yes; command -v x86_64-w64-mingw32-gcc > /dev/null && { command -v wine64 > /dev/null || [ -x /usr/lib/wine/wine64 ]; } &&
  [ -d "${FPCSRC:-/usr/share/fpcsrc/$(fpc -iV)}/rtl/win64" ] || WINE=

sed -e '/^it wrote/d; /^and answered/d; /^the end/d; s/^the folder lfm/refused: a page has no folders to choose from/' test/Tools.expect > "$W/page.expect"
( sh test/native.sh build/native/Tools test/Tools.steps $(shot tools-native) > "$W/tn" 2> "$W/tn.err" && diff test/Tools.expect "$W/tn" ) > "$W/tn.d" & A=$!
( sh build-web.sh test/Tools.m9 && node test/browser.mjs build/web/Tools test/Tools.steps $(shot tools-web) > "$W/tw" && diff "$W/page.expect" "$W/tw" ) > "$W/tw.d" 2>&1 & B=$!
C=; [ -z "$WINE" ] || { ( sh build-windows.sh test/Tools.m9 && sh test/native.sh build/windows/Tools/Tools.exe test/Tools.steps $(shot tools-windows) > "$W/tx" && diff test/Tools.expect "$W/tx" ) > "$W/tx.d" 2>&1 & C=$!; }
wait $A || { cat "$W/tn.d"; fail "Tools on the desktop" "$W/tn.err"; }
wait $B || fail "Tools in the browser" "$W/tw.d"
if [ -n "$C" ]; then wait $C || fail "Tools under Wine" "$W/tx.d"; where=", under Wine"; else where=", Wine is not here"; fi

sh test/ide.sh test/ide/edit.steps $(shot ide-edit) > "$W/ie" 2>&1 & A=$!
sh test/ide.sh test/ide/page.steps $(shot ide-page) > "$W/ip" 2>&1 & B=$!
wait $A || fail "the IDE on its own source" "$W/ie"
wait $B || fail "the IDE and a new project" "$W/ip"
# LineForm used what only Work's unsaved text had
! grep '^error LineForm.*Extra' "$W/ie" || fail "a text that was not saved is not seen by another"
echo "stage5: $(wc -l < test/Tools.expect) lines of new controls on the desktop, in the browser$where; the editor in web/$same; the IDE edited, checked, built and ran itself, and made a new page"
