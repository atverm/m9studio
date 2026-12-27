#!/bin/sh
# globe.sh holds the map's globe (src/MapDraw.m9, Orthographic) to PROJ's
# orthographic projection: for three views (Europe; across the date line;
# the pole, zoomed), where a grid of places is drawn and whether it is
# seen, and the place under a grid of pixels (test/globe/globe.py, by
# PROJ's proj and invproj).  Exit status 77 without PROJ.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
command -v proj > /dev/null && command -v invproj > /dev/null || { echo "globe: skipped: no PROJ (proj, invproj) here"; exit 77; }
W=$(mktemp -d)
cp test/globe/GlobeCheck.m9 "$W/"
(cd "$W" && "$M9C" -I "$OLDPWD/src" --make -o check GlobeCheck.m9 > build.log 2>&1) ||
  { echo "globe: FAIL: building GlobeCheck"; tail -5 "$W/build.log"; exit 1; }
"$W/check" > "$W/out" || { echo "globe: FAIL: GlobeCheck"; exit 1; }
python3 -I test/globe/globe.py "$W/out"
