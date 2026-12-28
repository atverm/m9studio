#!/bin/sh
# scatter.sh holds a figure's regressions (src/Figure.m9: Scatter, and a
# series' Regression) to scipy: test/figure/scatter.txt, two series paired
# by month, means over each, joined, drawn one against the other with
# their least-squares line; test/figure/numbers.txt, a line's own fit;
# test/figure/taylor.txt, three models against observations, each placed
# by its ratio of standard deviations and its correlation.
# test/figure/scatter.py works out the pairs and the fits and reads the
# figure's dots and legend.  It needs a Python with numpy and scipy
# (SCIPY names it, else python3); exit status 77 without.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
PY=${SCIPY:-python3}
"$PY" -I -c 'import numpy, scipy' 2> /dev/null || { echo "scatter: skipped: no numpy and scipy in $PY (set SCIPY)"; exit 77; }
W=$(mktemp -d)
cp test/figure/FigureOps.m9 "$W/"
(cd "$W" && "$M9C" -I "$OLDPWD/src" --make -o ops FigureOps.m9 > build.log 2>&1) ||
  { echo "scatter: FAIL: building FigureOps"; tail -5 "$W/build.log"; exit 1; }
cp test/figure/TaylorFrame.m9 "$W/"
(cd "$W" && "$M9C" --make -o frame TaylorFrame.m9 > frame.log 2>&1) ||
  { echo "scatter: FAIL: building TaylorFrame"; tail -5 "$W/frame.log"; exit 1; }
"$W/frame" > "$W/frame.txt"
for f in scatter numbers taylor; do
  "$W/ops" test/figure/$f.txt "$W/$f.svg" > /dev/null || { echo "scatter: FAIL: FigureOps drawing $f.txt"; exit 1; }
  "$PY" -I test/figure/scatter.py test/figure/$f.txt "$W/$f.svg" "$W/frame.txt"
done
