#!/bin/sh
# mapback.sh holds which picture a map draws under it (src/MapChart.m9):
# test/mapback's map starts on the finer Blue Marble and warps it; its
# Coarse button asks for the coarse one, which is warped then, though the
# finer one is read and the view is the same; Fine asks for the finer one
# again (test/mapback/MapBack.steps).  M9MAP_TALK has the map say which
# picture it warps.  Exit status 77 without the kit's pictures in
# build/mapdata (tools/mapdata.sh).
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
for f in bluemarble.png mid.jpg; do
  [ -f build/mapdata/$f ] || { echo "mapback: skipped: no build/mapdata/$f (tools/mapdata.sh)"; exit 77; }
done
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
M9STUDIO_OUT=$W sh build-native.sh test/mapback/MapBack.form > "$W/build" 2>&1 || { echo "mapback: FAIL: building"; tail -5 "$W/build"; exit 1; }
( export M9MAP_TALK=1; sh test/native.sh "$W/native/MapBack" test/mapback/MapBack.steps ) > "$W/out" 2> "$W/err" ||
  { echo "mapback: FAIL: the map did not warp the picture asked for"; grep -v -i 'gtk' "$W/err" | head -5; cat "$W/out"; exit 1; }
echo "mapback: the map warped the finer Blue Marble, the coarse one when its button asked for it, and the finer one again"
