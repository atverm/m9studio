#!/bin/sh
# stage3 holds the claims for the full control set and the import.
#
#   names      kinds, properties and events are the same list in M9,
#              Pascal and JavaScript (test/names.sh)
#   controls   a form with one of every control reads back what is set,
#              and hears the mouse and the keyboard, with the same bytes
#              on the desktop and in Chromium (test/all); seven are in
#              stage5's test/Tools.m9 and test/Draw.m9
#   import     every .lfm file of Lazarus itself imports, and each of its
#              properties is in the form or in the report (test/import.sh)
#   data       a master and its detail in SQLite, read, changed, written and
#              refused, the file held to Python's reading; the same in a
#              page through m9serve, and in PostgreSQL (test/data.sh)
#   Windows    the same form, steps and lines on Windows (test/win64.sh):
#              the one M9_WINVM names, else under Wine, when MinGW and Free Pascal's sources are here
#
# macOS has a test of its own, test/macos.sh.  SHOTS=DIR keeps pictures.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fail () { echo "stage3: FAIL: $1"; [ ! -f "${2:-}" ] || cat "$2"; exit 1; }

sh test/names.sh > "$W/names" || fail "the names" "$W/names"

sh test/import.sh > "$W/import" 2>&1 & I=$!

# ---- controls ----
sh m9form.sh test/all/All.form > "$W/gen" 2>&1 || fail "m9form on All.form" "$W/gen"
[ ! -s "$W/gen" ] || fail "test/all: what m9form writes is not what is committed" "$W/gen"
for c in $(sed -n '/^  Class = (/,/)/p' src/Catalog.m9 | sed 's/.*(//; s/).*//' | tr -d ' \n' | tr ',' ' '); do
  # the bars, the code editor and the like have a program of their own, in stage5
  [ "$c" = Window ] || grep -q "^ *$c " test/all/All.form test/data/Notes.form test/boot/Boot.form || grep -q "Gui\.Kind\.$c," test/Tools.m9 test/Draw.m9 ||
    fail "neither All.form, Notes.form, Tools.m9 nor Draw.m9 has a $c"
done
sh build-native.sh test/all/All.form > "$W/b1" 2>&1 & A=$!
sh build-web.sh test/all/All.form > "$W/b2" 2>&1 & B=$!
wait $A || fail "building All for the desktop" "$W/b1"
wait $B || fail "building All for the web" "$W/b2"
n1=; w1=
if [ -n "${SHOTS:-}" ]; then mkdir -p "$SHOTS"; n1=$SHOTS/All-native.png; w1=$SHOTS/All-web.png; fi
sh test/native.sh build/native/All test/all/All.steps $n1 > "$W/native" 2> "$W/nerr" & A=$!
node test/browser.mjs build/web/All test/all/All.steps $w1 > "$W/web" 2> "$W/werr" & B=$!
wait $A || fail "All on the desktop" "$W/nerr"
wait $B || fail "All in the browser" "$W/werr"
for side in native web; do diff test/all/All.expect "$W/$side" || fail "All, $side: not what All.expect says"; done

rc=0; sh test/boot.sh > "$W/boot" 2>&1 || rc=$?
[ $rc -eq 0 ] || fail "Bootstrap's look" "$W/boot"
cat "$W/boot"
sh test/mapedit.sh > "$W/mapedit" 2>&1 || fail "a map's settings window" "$W/mapedit"
cat "$W/mapedit"
rc=0; sh test/mapfiles.sh > "$W/mapfiles" 2>&1 || rc=$?
[ $rc -eq 0 ] || [ $rc -eq 77 ] || fail "the map kit's files a program takes" "$W/mapfiles"
cat "$W/mapfiles"
rc=0; sh test/mapback.sh > "$W/mapback" 2>&1 || rc=$?
[ $rc -eq 0 ] || [ $rc -eq 77 ] || fail "the picture a map draws under it" "$W/mapback"
cat "$W/mapback"
sh test/chartedit.sh > "$W/chartedit" 2>&1 || fail "a chart's settings window" "$W/chartedit"
cat "$W/chartedit"
sh test/dock.sh > "$W/dock" 2>&1 || fail "a control moved to another window, and a window's place" "$W/dock"
cat "$W/dock"
rc=0; sh test/wintls.sh > "$W/wintls" 2>&1 || rc=$?
[ $rc -eq 0 ] || [ $rc -eq 77 ] || fail "https and Blosc on Windows" "$W/wintls"
cat "$W/wintls"

sh m9form.sh test/data/Notes.form > "$W/gen" 2>&1 || fail "m9form on Notes.form" "$W/gen"
[ ! -s "$W/gen" ] || fail "test/data: what m9form writes is not what is committed" "$W/gen"
rc=0; sh test/data.sh > "$W/data" 2>&1 || rc=$?
[ $rc -eq 0 ] || [ $rc -eq 77 ] || fail "data" "$W/data"
cat "$W/data"

rc=0; sh test/win64.sh > "$W/win" 2>&1 || rc=$?
[ $rc -eq 0 ] || [ $rc -eq 77 ] || fail "Windows" "$W/win"
cat "$W/win"

wait $I || fail "the import" "$W/import"
cat "$W/import"

echo "stage3: $(sed 's/^names: //' "$W/names"); every control on both sides, $(wc -l < test/all/All.expect) lines, as expected"
