#!/bin/sh
# curvespec.sh holds Curve's figure as a figure spec (examples/Curve/
# CurveSpec.m9) to Curve's own figure: for each request of
# test/curvespec/requests.txt, on test/curve's fixture, m9's PlotSpec.Render
# of the spec and its values (Figure.Picture, which must not fall back to
# Figure.Draw) must be the very bytes View.Figure draws through
# Plot.Chart (m9curve's code, which test/curve.sh holds to m9curve's
# references).  The requests cover both gases, every band, the references,
# one to four stations, hourly points (with hours and without), a fixed
# value axis, line widths and sizes from 320 by 240 to 2400 by 1600.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
W=$(mktemp -d)
cp test/curvespec/CurveSpecCheck.m9 "$W/"
(cd "$W" && "$M9C" -I "$HERE/examples/Curve" -I "$HERE/src" --make -o check CurveSpecCheck.m9 > build.log 2>&1) ||
  { echo "curvespec: FAIL: building the check"; tail -5 "$W/build.log"; exit 1; }
mkdir -p "$W/out"
if ! "$W/check" "$HERE/test/curve/fixture" 2025-06-15 test/curvespec/requests.txt "$W/out" > "$W/res" 2> "$W/err"; then
  echo "curvespec: FAIL"; grep -v '^same' "$W/res" | cut -c1-200; cat "$W/err"; exit 1
fi
n=$(grep -c '^same' "$W/res"); b=$(awk '{s += $2} END {print s}' "$W/res")
[ "$n" -ge 14 ] || { echo "curvespec: FAIL: only $n requests ran"; exit 1; }
echo "curvespec: $n requests, $b bytes of figure: Curve's figure from its spec, by PlotSpec.Render and by Figure.Draw, is the very figure Curve draws"
