#!/bin/sh
# curve.sh holds the curve demo's numbers (docs/demo-plan.md, gate 1) to
# the demo's oracle: for each case of the demo's gate/cases.txt,
# examples/Curve/CurveLines prints a station's daily and monthly means
# and NOAA's curve, and test/curve/close.py compares them with what the
# demo's gate/ref.py wrote (numpy, pandas, NOAA's ccg_filter), within
# the demo's tolerance 0.001.  The store is the demo's fixture.
#
#   control    a reference with one day cut out must be told apart,
#              on every run, or the comparison is blind
#
# The demo's files come from examples/Curve/fetch.sh, at demo.pin's
# commits; without a checkout of the demo the gate exits 77 (skipped).
# Needs m9c and python3.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
fail () { echo "curve: FAIL: $1"; [ ! -f "${2:-}" ] || head -30 "$2"; exit 1; }
r=0; sh examples/Curve/fetch.sh || r=$?
[ $r != 77 ] || { echo "curve: skipped, no checkout of the demo"; exit 77; }
[ $r = 0 ] || fail "fetching the demo's files"
D=$HERE/build/curve/demo; W=$HERE/build/curve/run; mkdir -p "$W"
( cd "$W" && "$M9C" --make -I "$HERE/examples/Curve" -I "$D/src" -o CurveLines "$HERE/examples/Curve/CurveLines.m9" ) \
  > "$W/build.log" 2>&1 || fail "building CurveLines" "$W/build.log"

n=0
while read -r station good; do
  case $station in ''|'#'*) continue ;; esac
  out=$W/${station}_$good
  "$W/CurveLines" "$D/gate/fixture/store.zarr" "$station" "$good" > "$out.lines" 2> "$out.err" ||
    fail "$station $good: CurveLines failed" "$out.err"
  python3 -I test/curve/close.py "$D/gate/golden/ref/${station}_$good.json" "$out.lines" 0.001 > "$out.close" ||
    fail "$station $good: not the demo's numbers" "$out.close"
  echo "curve: $station good=$good: $(tail -1 "$out.close")"
  n=$((n + 1))
done < "$D/gate/cases.txt"
[ "$n" -ge 6 ] || fail "only $n cases ran"

# the control: SYNA100 with its 100th day cut out of the lines
sed '/^daily /{x;s/^/x/;/^x\{100\}$/{x;d;};x;}' "$W/SYNA100_1.lines" > "$W/control.lines"
! cmp -s "$W/control.lines" "$W/SYNA100_1.lines" || fail "the control cut nothing"
if python3 -I test/curve/close.py "$D/gate/golden/ref/SYNA100_1.json" "$W/control.lines" > "$W/control.close"; then
  fail "the control, a day cut out, was not told apart: the comparison is blind"
fi
echo "curve: the control (a day cut out) told apart: $(tail -1 "$W/control.close")"
echo "curve: ok, $n cases"
