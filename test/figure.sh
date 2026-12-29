#!/bin/sh
# figure.sh holds src/Figure.m9, a chart's figure spec, to Python's json
# and to what Figure.Draw says it draws until m9's PlotSpec does:
# test/figure/ops.txt's operations done by Figure (FigureOps) and by
# ops.py, the spec compared after each by value and member order; then
# figures on a time axis (lines, bars) and one on a number axis, read
# by draw.py.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
W=$(mktemp -d)
# who drew a figure (FigureOps writes it beside the SVG): PlotSpec where
# it draws the spec, Figure where PlotSpec refuses it (Figure.Picture)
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
"$W/ops" test/figure/draw.txt "$W/time.svg" "$W/time-draw.svg" > /dev/null || { echo "figure: FAIL: FigureOps drawing draw.txt"; exit 1; }
python3 -I test/figure/draw.py test/figure/draw.txt "$W/time.svg" time
python3 -I test/figure/draw.py test/figure/draw.txt "$W/time-draw.svg" time
by time PlotSpec
"$W/ops" test/figure/extras.txt "$W/extras.svg" "$W/extras-draw.svg" > /dev/null || { echo "figure: FAIL: FigureOps drawing extras.txt"; exit 1; }
python3 -I test/figure/draw.py test/figure/extras.txt "$W/extras.svg" time
by extras 'Figure: Series[0].Stairs'
"$W/ops" test/figure/bars.txt "$W/bars.svg" "$W/bars-draw.svg" > /dev/null || { echo "figure: FAIL: FigureOps drawing bars.txt"; exit 1; }
python3 -I test/figure/draw.py test/figure/bars.txt "$W/bars.svg" time
by bars 'Figure: Series[0].Kind'
for f in frame frame2 frame3 axes axes2 axes3 axes4 axes5; do
  "$W/ops" test/figure/$f.txt "$W/$f.svg" "$W/$f-draw.svg" > /dev/null || { echo "figure: FAIL: FigureOps drawing $f.txt"; exit 1; }
  python3 -I test/figure/draw.py test/figure/$f.txt "$W/$f.svg" time
  python3 -I test/figure/draw.py test/figure/$f.txt "$W/$f-draw.svg" time
  by $f PlotSpec
done
"$W/ops" test/figure/numbers.txt "$W/numbers.svg" > /dev/null || { echo "figure: FAIL: FigureOps drawing numbers.txt"; exit 1; }
python3 -I test/figure/draw.py test/figure/numbers.txt "$W/numbers.svg" numbers
by numbers 'Figure: BottomAxis.DateTime'
echo "figure: $plot figures drawn by PlotSpec.Render; stairs, bars and a number axis by Figure.Draw, which PlotSpec refuses yet"
