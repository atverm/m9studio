#!/bin/sh
# curve.sh holds the Curve example (docs/demo-plan.md) to m9curve's
# references: what the Python app's rules give for m9curve's fixture
# (gate/golden/view, written by m9curve's gate/view_ref.py).
#
#   stats      the three summary numbers for each request of
#              stats.tsv, as a string, through examples/Curve/Load
#   tables     every number the figure draws, for each request of
#              tables.txt, byte for byte
#   about      the About tab's text equals what Python's own HTML parser
#              reads from the panel of m9curve's page (test/curve/about.py)
#   control    a reference with one number changed must be told apart,
#              on every run, or the comparison is blind
#   window     Curve.form, driven by test/curve/Curve.steps, prints
#              test/curve/Curve.expect, and for each request it shows
#              the very summary and figure CurveLines gives for it
#
# m9curve's files come from examples/Curve/fetch.sh, at curve.pin's
# commit; without a checkout of m9curve the gate exits 77 (skipped).
# The fixture's day is m9curve's gate's: 2025-06-15.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
fail () { echo "curve: FAIL: $1"; [ ! -f "${2:-}" ] || head -30 "$2"; exit 1; }
r=0; sh examples/Curve/fetch.sh || r=$?
[ $r != 77 ] || { echo "curve: skipped, no checkout of m9curve"; exit 77; }
[ $r = 0 ] || fail "fetching m9curve's files"
D=$HERE/build/curve/m9curve; FIX=$D/gate/fixture; GOLD=$D/gate/golden/view; TODAY=2025-06-15
W=$HERE/build/curve/run; mkdir -p "$W"
( cd "$W" && "$M9C" --make -I "$HERE/examples/Curve" -I "$D/src" -o CurveLines "$HERE/examples/Curve/CurveLines.m9" ) \
  > "$W/build.log" 2>&1 || fail "building CurveLines" "$W/build.log"
lines () { "$W/CurveLines" "$FIX" "$TODAY" "$@"; }

n=0
while IFS="$(printf '\t')" read -r q want; do
  got=$(lines stats "$q") || fail "stats $q: CurveLines failed"
  [ "$got" = "$want" ] || { printf 'want %s\ngot  %s\n' "$want" "$got" > "$W/stats.diff"; fail "stats $q" "$W/stats.diff"; }
  n=$((n + 1))
done < "$GOLD/stats.tsv"
[ "$n" -ge 5 ] || fail "only $n stats cases ran"
echo "curve: $n requests' summary numbers equal the Python app's rules"

t=0; rows=0
while IFS="$(printf '\t')" read -r name q; do
  lines table "$q" > "$W/$name" || fail "table $q: CurveLines failed"
  cmp -s "$W/$name" "$GOLD/$name" || { diff "$GOLD/$name" "$W/$name" > "$W/table.diff" || :; fail "$name ($q)" "$W/table.diff"; }
  rows=$((rows + $(wc -l < "$W/$name")))
  t=$((t + 1))
done < "$GOLD/tables.txt"
[ "$t" -ge 4 ] || fail "only $t tables ran"
echo "curve: $t tables, $rows lines, byte for byte"

lines about "$D/web/index.html" > "$W/about.m9" || fail "CurveLines about"
python3 -I test/curve/about.py "$D/web/index.html" > "$W/about.py" || fail "test/curve/about.py"
cmp -s "$W/about.py" "$W/about.m9" || { diff "$W/about.py" "$W/about.m9" > "$W/about.diff" || :; fail "the About text" "$W/about.diff"; }
grep -q '“' "$W/about.m9" || fail "the About text has no “: the entities were not exercised"
echo "curve: the About text, $(grep -c . "$W/about.m9") paragraphs, as Python's HTML parser reads them"

# the control: the first stats reference with its median one hundredth up
want=$(head -1 "$GOLD/stats.tsv" | cut -f2); q=$(head -1 "$GOLD/stats.tsv" | cut -f1)
moved=$(echo "$want" | sed 's/"median":"419.42/"median":"419.43/')
[ "$moved" != "$want" ] || fail "the control changed nothing"
[ "$(lines stats "$q")" != "$moved" ] || fail "the control, a median moved, was not told apart: the comparison is blind"
echo "curve: the control (a median moved by 0.01) told apart"

# ---- the window: needs what native.sh needs (Xvfb, xdotool) and the
# desktop library; without them this part is skipped, and says so
if ! command -v Xvfb > /dev/null || ! command -v xdotool > /dev/null; then
  echo "curve: the window skipped: no Xvfb or xdotool here"; echo "curve: ok"; exit 0
fi
M9PATH=$D/src sh build-native.sh examples/Curve/Curve.form > "$W/native.log" 2>&1 || fail "building Curve" "$W/native.log"
printf '#!/bin/sh\nexec "%s/build/native/Curve" "%s" %s "%s"\n' "$HERE" "$FIX" "$TODAY" "$D/web" > "$W/start"; chmod +x "$W/start"
cp test/curve/Curve.steps "$W/"
sh test/native.sh "$W/start" "$W/Curve.steps" ${SHOT:-} > "$W/window.out" 2> "$W/window.err" || fail "driving the window" "$W/window.err"
diff test/curve/Curve.expect "$W/window.out" > "$W/window.diff" || fail "the window did not print test/curve/Curve.expect" "$W/window.diff"
# each request the window showed: what follows its query line, up to the
# next, is CurveLines' stats and figure for that request
b=0
grep -n '^query ' "$W/window.out" | while IFS=: read -r at line; do
  q=${line#query }
  { lines stats "$q"; lines figure "$q"; } > "$W/want.$at"
  tail -n +$((at + 1)) "$W/window.out" | awk '/^(query|stations) /{exit} {print}' > "$W/got.$at"
  cmp -s "$W/want.$at" "$W/got.$at" || { diff "$W/want.$at" "$W/got.$at" > "$W/block.diff" || :; fail "the window showed other numbers than CurveLines for $q" "$W/block.diff"; }
done
b=$(grep -c '^query ' "$W/window.out")
echo "curve: the window printed Curve.expect; its $b requests show CurveLines' summary and figure"
echo "curve: ok"
