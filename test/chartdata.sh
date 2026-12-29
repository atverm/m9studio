#!/bin/sh
# chartdata.sh holds src/ChartData.m9, the chart editor's table of a
# figure spec's values, to chartdata.py, which does the same operations
# (test/chartdata/ops.txt) by the rules ChartData's definition states, in
# Python: after each, the table's titles, its read-only columns, every
# row the editor shows, and the spec by value.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
W=$(mktemp -d)
cp test/chartdata/DataOps.m9 "$W/"
(cd "$W" && "$M9C" -I "$OLDPWD/src" --make -o ops DataOps.m9 > build.log 2>&1) ||
  { echo "chartdata: FAIL: building DataOps"; tail -5 "$W/build.log"; exit 1; }
"$W/ops" test/chartdata/ops.txt > "$W/ops.out" || { echo "chartdata: FAIL: DataOps on ops.txt"; tail -3 "$W/ops.out"; exit 1; }
python3 -I test/chartdata/chartdata.py test/chartdata/ops.txt "$W/ops.out"
