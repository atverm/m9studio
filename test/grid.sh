#!/bin/sh
# grid.sh holds the Grid example's reader (examples/Grid/GridData.m9) to
# Python's zarr: June 2020 of the public socat-gridded.zarr's
# fco2_ave_unwtd, its shape, the cells with a value and each value
# (test/grid/GridCheck.m9, test/grid/grid.py).  It needs the network and a
# Python with zarr (HEATPY names it, else python3); exit status 77 without.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
PY=${HEATPY:-python3}
"$PY" -I -c 'import zarr, numpy' 2> /dev/null || { echo "grid: skipped: no zarr in $PY (set HEATPY)"; exit 77; }
W=$(mktemp -d)
cp test/grid/GridCheck.m9 "$W/"
(cd "$W" && "$M9C" -I "$OLDPWD/examples/Grid" -I "$OLDPWD/src" --make -o check GridCheck.m9 > build.log 2>&1) ||
  { echo "grid: FAIL: building GridCheck"; tail -5 "$W/build.log"; exit 1; }
"$W/check" > "$W/out" || { echo "grid: FAIL: GridCheck"; exit 1; }
"$PY" -I test/grid/grid.py "$W/out"
