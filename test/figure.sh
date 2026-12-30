#!/bin/sh
# figure.sh holds src/Figure.m9, a chart's figure spec, to Python's json
# and its figures, m9's PlotSpec.Render's (Figure.Picture), to the spec:
# test/figure/ops.txt's operations done by Figure (FigureOps) and by
# ops.py, the spec compared after each by value and member order; then
# figures on a time axis (lines, extras, bars, the frame, the axes) and
# on a number axis, read by draw.py; the bars again with their values and
# error bars given by the program, which must draw the same bytes; and a
# spec PlotSpec refuses, whose figure says why.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
W=$(mktemp -d)
# who drew a figure (FigureOps writes it beside the SVG): PlotSpec, or
# 'refused: ' and why
plot=0
by () {
  got=$(cat "$W/$1.svg.by")
  case $got in "$2"*) ;; *) echo "figure: FAIL: $1 drawn by $got, not $2"; exit 1 ;; esac
  [ "$2" != PlotSpec ] || plot=$((plot+1))
}
cp test/figure/FigureOps.m9 "$W/"
(cd "$W" && "$M9C" -I "$OLDPWD/src" --make -o ops FigureOps.m9 > build.log 2>&1) ||
  { echo "figure: FAIL: building FigureOps"; tail -5 "$W/build.log"; exit 1; }
"$W/ops" test/figure/ops.txt > "$W/ops.out" || { echo "figure: FAIL: FigureOps on ops.txt"; exit 1; }
python3 -I test/figure/ops.py test/figure/ops.txt "$W/ops.out"
for f in draw extras frame frame2 frame3 axes axes2 axes3 axes4 axes5; do
  "$W/ops" test/figure/$f.txt "$W/$f.svg" > /dev/null || { echo "figure: FAIL: FigureOps drawing $f.txt"; exit 1; }
  by $f PlotSpec
  python3 -I test/figure/draw.py test/figure/$f.txt "$W/$f.svg" time
done
"$W/ops" test/figure/bars.txt "$W/bars.svg" "$W/bars-given.svg" > /dev/null || { echo "figure: FAIL: FigureOps drawing bars.txt"; exit 1; }
by bars PlotSpec
python3 -I test/figure/draw.py test/figure/bars.txt "$W/bars.svg" time
cmp -s "$W/bars.svg" "$W/bars-given.svg" || { echo "figure: FAIL: bars: the program's values and error bars not drawn as the spec's (or values for a name no series has refused)"; exit 1; }
"$W/ops" test/figure/numbers.txt "$W/numbers.svg" > /dev/null || { echo "figure: FAIL: FigureOps drawing numbers.txt"; exit 1; }
by numbers PlotSpec
python3 -I test/figure/draw.py test/figure/numbers.txt "$W/numbers.svg" numbers
"$W/ops" test/figure/refused.txt "$W/refused.svg" > /dev/null || { echo "figure: FAIL: FigureOps drawing refused.txt"; exit 1; }
by refused 'refused: Title.Te<x&t: unknown name'
python3 -I -c 'import sys, xml.dom.minidom as m; d = m.parse(sys.argv[1]); t = "".join(n.data for e in d.getElementsByTagName("text") for n in e.childNodes); sys.exit(0 if t == "the figure spec: Title.Te<x&t: unknown name" else 3)' "$W/refused.svg" 2> /dev/null ||
  { r=$?; [ $r = 3 ] && echo "figure: FAIL: refused: the figure does not say why" || echo "figure: FAIL: refused: not XML"; exit 1; }
echo "figure: $plot figures drawn by PlotSpec.Render and held to the spec, the program's error bars as the spec's; a refused spec drawn as its reason"
