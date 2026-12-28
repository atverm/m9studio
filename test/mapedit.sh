#!/bin/sh
# mapedit.sh holds a map's settings window (src/MapEditor.m9): a right
# click on test/mapedit's map opens it with what the map has; borders and
# lakes ticked, East and the graticule raised by one, the grid's colours
# coolwarm, centred on 0, in ppm, and OK, the map has them
# (test/mapedit/MapEdit.steps); changed again (a log scale too) and
# Cancel, the map has what it had.  The program prints the map's settings on Report.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
W=$(mktemp -d)
sh build-native.sh test/mapedit/MapEdit.form > "$W/build" 2>&1 || { echo "mapedit: FAIL: building"; tail -5 "$W/build"; exit 1; }
sh test/native.sh "$HERE/build/native/MapEdit" test/mapedit/MapEdit.steps > "$W/out" 2> "$W/err" ||
  { echo "mapedit: FAIL"; grep -v -i 'gtk' "$W/err" | head -5; cat "$W/out"; exit 1; }
echo "mapedit: a right click opened the map's settings; OK kept 7 changes, Cancel took 3 back"
