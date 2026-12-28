#!/bin/sh
# heat.sh holds the map's colour layer of a grid (src/MapDraw.m9, Heat,
# Ends) to PROJ, numpy and matplotlib: a 5-degree field of known shape
# drawn in four views (the world in Natural Earth, Europe in plate carree,
# the globe over the Atlantic, the Pacific across the date line) with four
# scales (percentiles, fixed and symmetric, logarithmic; viridis and
# coolwarm; opacities from 0.5 to 1), the scale's ends and every 7th pixel
# worked out by test/heat/heat.py.  It needs PROJ (proj, invproj) and a
# Python with numpy, matplotlib and cmocean: HEATPY names it, else python3; exit
# status 77 without them.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
PY=${HEATPY:-python3}
command -v proj > /dev/null && command -v invproj > /dev/null || { echo "heat: skipped: no PROJ (proj, invproj) here"; exit 77; }
"$PY" -I -c 'import numpy, matplotlib, cmocean' 2> /dev/null || { echo "heat: skipped: no numpy, matplotlib and cmocean in $PY (set HEATPY)"; exit 77; }
W=$(mktemp -d)
cp test/heat/HeatCheck.m9 "$W/"
(cd "$W" && "$M9C" -I "$OLDPWD/src" --make -o check HeatCheck.m9 > build.log 2>&1) ||
  { echo "heat: FAIL: building HeatCheck"; tail -5 "$W/build.log"; exit 1; }
"$W/check" > "$W/out" || { echo "heat: FAIL: HeatCheck"; exit 1; }
"$PY" -I test/heat/heat.py "$W/out"
