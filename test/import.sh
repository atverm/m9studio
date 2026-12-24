#!/bin/sh
# import holds src/Lfm.m9 and src/FromLfm.m9 to the .lfm files of Lazarus
# itself (LAZARUS, or /usr/lib/lazarus): each is imported, held to its
# source by test/lfmcount.py, and the three modules that come out are checked
# by m9c, each by itself, for m9c looks no further than the definitions of
# what a module imports.  That takes three minutes on four processors.  Then test/lfm: a form with one of each difficulty is held to
# test/lfm/expect, and runs on both sides.
#
# FEW=N takes only every Nth of Lazarus' files, for a quick look.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fail () { echo "import: FAIL: $1"; [ ! -f "${2:-}" ] || head -40 "$2"; exit 1; }

# ---- the fixture ----
sh m9import.sh test/lfm/station.lfm "$W/st" > "$W/log" 2>&1 || fail "test/lfm/station.lfm" "$W/log"
for f in StationForm.form StationForm.import.txt StationFormForm.m9; do
  diff "test/lfm/expect/$f" "$W/st/$f" > "$W/diff" || fail "station.lfm: $f is not test/lfm/expect/$f" "$W/diff"
done
[ "$(sha256sum < "$W/st/StationFormLogo.png")" = "$(sha256sum < test/lfm/expect/StationFormLogo.png)" ] || fail "station.lfm: its picture"
if sh m9import.sh test/lfm/station.lfm "$W/st" > "$W/log" 2>&1; then fail "a second import wrote over the first"; fi
diff -r test/lfm/expect "$W/st" | grep -v '^Only in' > "$W/diff" && fail "a refused import changed something" "$W/diff"
for l in 7 12; do
  head -$l test/lfm/station.lfm > "$W/cut.lfm"
  if sh m9import.sh "$W/cut.lfm" "$W/cut" > "$W/log" 2>&1; then fail "a file cut off at line $l imports"; fi
  grep -q "cut.lfm:[0-9]*: " "$W/log" || fail "a file cut off at line $l: no line in the message" "$W/log"
done

# a tool bar of tool buttons is one, and one with something else is a Panel
sh m9import.sh test/lfm/tools/tools.lfm "$W/tl" > "$W/log" 2>&1 || fail "test/lfm/tools/tools.lfm" "$W/log"
for f in ToolsForm.form ToolsForm.import.txt; do
  diff "test/lfm/tools/$f" "$W/tl/$f" > "$W/diff" || fail "tools.lfm: $f is not test/lfm/tools/$f" "$W/diff"
done

cp -r "$W/st" "$W/stw"
sh build-native.sh "$W/st/StationForm.form" > "$W/b1" 2>&1 & A=$!
sh build-web.sh "$W/stw/StationForm.form" > "$W/b2" 2>&1 & B=$!
wait $A || fail "building the imported form for the desktop" "$W/b1"
wait $B || fail "building the imported form for the web" "$W/b2"
n1=; w1=
if [ -n "${SHOTS:-}" ]; then mkdir -p "$SHOTS"; n1=$SHOTS/Station-native.png; w1=$SHOTS/Station-web.png; fi
sh test/native.sh build/native/StationForm test/lfm/station.steps $n1 > "$W/r1" 2>&1 & A=$!
node test/browser.mjs build/web/StationForm test/lfm/station.steps $w1 > "$W/r2" 2>&1 & B=$!
wait $A || fail "the imported form on the desktop" "$W/r1"
wait $B || fail "the imported form in the browser" "$W/r2"

# ---- Lazarus' own ----
# a file that is there twice under two names is taken once
find "${LAZARUS:-/usr/lib/lazarus}/" -name '*.lfm' -type f | sort | tr '\n' '\0' | xargs -0 sha256sum |
  awk '!($1 in seen) {seen[$1]; print substr($0, 67)}' | awk -v n="${FEW:-1}" 'NR % n == 0 {print ++k "\t" $0}' > "$W/all"
[ -s "$W/all" ] || fail "no .lfm files: set LAZARUS"
cat > "$W/one" <<'X'
n=$1; f=$2; mkdir -p "$W/i/$n"
"$HERE/build/tools/m9import" "$f" "$W/i/$n" > "$W/i/$n/out" 2>&1 || { echo "$f"; cat "$W/i/$n/out"; exit; }
cd "$W/i/$n"; p=$(ls *.form); p=${p%.form}
for m in "$p" "${p}Ui" "${p}Form"; do
  "$M9C" -I "$HERE/src" -I . --check "$m.m9" > check 2>&1 || { echo "$f: $m.m9 does not compile"; head -5 check; }
done
X
export W HERE M9C
tr '\t\n' '\0\0' < "$W/all" | xargs -0 -n 2 -P "$(nproc)" sh "$W/one" > "$W/bad" 2>&1
[ ! -s "$W/bad" ] || fail "Lazarus' own forms" "$W/bad"
awk -F'\t' -v w="$W" '{print $2 "\t" w "/i/" $1}' "$W/all" > "$W/pairs"
python3 test/lfmcount.py --list "$W/pairs" > "$W/count" || fail "the count" "$W/count"
echo "import: $(sed 's/^lfmcount: //' "$W/count"); all compile; the fixture runs on both sides"
