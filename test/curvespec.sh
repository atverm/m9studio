#!/bin/sh
# curvespec.sh holds Curve's figure as a figure spec (examples/Curve/
# CurveSpec.m9) to Curve's own figure: for each request of
# test/curvespec/requests.txt, on test/curve's fixture, m9's PlotSpec.Render
# of the spec and its values (Figure.Picture, which must not be refused)
# must be the very bytes View.Figure draws through
# Plot.Chart (m9curve's code, which test/curve.sh holds to m9curve's
# references).  The requests cover both gases, every band, the references,
# one to four stations, hourly points (with hours and without), a fixed
# value axis, line widths and sizes from 320 by 240 to 2400 by 1600.
# The figure the window and the page draw also names the data's source
# under the title (CurveSpec.Credited): ICOS RI and CC BY 4.0 on the
# fixture, which has no store attributes; and on a copy of it with the
# store's (test/curvespec/obspack.zattrs, as zarr.icos-cp.eu gave them on
# 2027-01-02), the gas's own DOI, shorter where the figure is narrow.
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
n=$(grep -c '^same' "$W/res"); b=$(awk '/^same/ {s += $2} END {print s}' "$W/res")
[ "$n" -ge 15 ] || { echo "curvespec: FAIL: only $n requests ran"; exit 1; }
# count TEXT FILE: how many requests were drawn with that line under the title
count () { grep -cxF "credit $1" "$2" || :; }
want () {     # want COUNT TEXT FILE
  [ "$(count "$2" "$3")" = "$1" ] || { echo "curvespec: FAIL: $1 figures were to name their source as: $2"; grep '^credit\|^no credit' "$3"; exit 1; }
}
want 14 'Data: ICOS RI atmosphere stations (ICOS ObsPack), CC BY 4.0' "$W/res"
want 1 'Data: ICOS RI, CC BY 4.0' "$W/res"
# the store's attributes beside the products: the gas's own DOI
mkdir "$W/cited" "$W/out2"; cp -R test/curve/fixture/. "$W/cited/"; cp test/curvespec/obspack.zattrs "$W/cited/"
if ! "$W/check" "$W/cited" 2025-06-15 test/curvespec/requests.txt "$W/out2" > "$W/res2" 2> "$W/err2"; then
  echo "curvespec: FAIL: with the store's attributes"; grep -v '^same\|^credit' "$W/res2" | cut -c1-200; cat "$W/err2"; exit 1
fi
want 12 'Data: ICOS RI, ICOS ObsPack, CC BY 4.0, https://doi.org/10.18160/4V8K-7AJP' "$W/res2"
want 1 'Data: ICOS RI, ICOS ObsPack, CC BY 4.0, https://doi.org/10.18160/RH9Z-T7KW' "$W/res2"
want 1 'Data: ICOS RI, CC BY 4.0, doi:10.18160/4V8K-7AJP' "$W/res2"
want 1 'Data: ICOS RI, CC BY 4.0' "$W/res2"
echo "curvespec: $n requests, $b bytes of figure: Curve's figure from its spec, by PlotSpec.Render, is the very figure Curve draws; each names ICOS RI, CC BY 4.0 and, with the store's attributes, the gas's DOI under its title"
