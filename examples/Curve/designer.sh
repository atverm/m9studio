#!/bin/sh
# designer.sh [PORT] opens the Curve demo in the Studio's designer, ready
# for Run.  Its modules are all beside the form (m9curve's, copied:
# ORIGIN.md), and its data is read from the ICOS ObsPack zarr store the
# first time it is asked for, and when it is over a day old (CurveFetch).  The map's picture and finer
# lines come from the viewer kit when there is a checkout of it
# (tools/mapdata.sh); without one the map draws without them.
#
# M9C names m9c; else the one in m9c/ inside this Studio, else m9c on PATH.
#
# The page: a Run of the page builds it, and its numbers come from its own
# server: sh m9serve.sh build/web/Curve here (examples/Curve/CurveServer.m9).
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
if [ -z "${M9C:-}" ] && [ -x "$ROOT/m9c/out/m9c" ]; then M9C=$ROOT/m9c/out/m9c; export M9C; fi
sh "$ROOT/tools/mapdata.sh" || echo "designer.sh: the map draws without its picture and finer lines"
exec sh "$ROOT/m9studio.sh" "$HERE/Curve.form" "$@"
