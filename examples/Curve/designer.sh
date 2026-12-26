#!/bin/sh
# designer.sh [PORT] opens the Curve demo in the Studio's designer, ready
# for Run: m9curve's modules taken at curve.pin's commit (fetch.sh) and on
# M9PATH, the map's files fetched (tools/mapdata.sh), and m9curve's own
# data/ and web/ linked beside the form, which the program reads where it
# runs: its product files, and the page with the About text.
#
# M9CURVE names m9curve's checkout; else it is looked for beside the m9
# folder, beside this Studio, and in ~/code.  M9C names m9c; else the one
# in m9c/ inside this Studio, else m9c on PATH.
#
# The page: a Run of the page builds it, and its numbers come from its own
# server: sh m9serve.sh build/web/Curve here, with CURVE_DATA and CURVE_WEB
# naming m9curve's data/ and web/ (examples/Curve/CurveServer.m9).
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
if [ -z "${M9CURVE:-}" ]; then
  for d in "$ROOT/../../m9curve" "$ROOT/../m9curve" "$HOME/code/m9curve"; do
    if [ -d "$d/.git" ] || [ -f "$d/.git" ]; then M9CURVE=$(cd "$d" && pwd); break; fi
  done
fi
[ -n "${M9CURVE:-}" ] || { echo "designer.sh: no checkout of m9curve: set M9CURVE"; exit 1; }
export M9CURVE
if [ -z "${M9C:-}" ] && [ -x "$ROOT/m9c/out/m9c" ]; then M9C=$ROOT/m9c/out/m9c; export M9C; fi
sh "$HERE/fetch.sh"
M9KIT=${M9KIT:-$M9CURVE/kit} sh "$ROOT/tools/mapdata.sh" || echo "designer.sh: the map draws without its picture and finer lines"
for d in data web; do
  [ -e "$HERE/$d" ] || ln -s "$M9CURVE/$d" "$HERE/$d"
done
M9PATH=$ROOT/build/curve/m9curve/src
export M9PATH
exec sh "$ROOT/m9studio.sh" "$HERE/Curve.form" "$@"
