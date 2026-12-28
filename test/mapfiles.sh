#!/bin/sh
# mapfiles.sh holds which of the map kit's files a program takes along
# (m9env.sh, mapfiles): a map whose user may open its settings takes all
# four (test/mapedit/MapEdit.form, which asks for none itself); one with
# UserEdit = FALSE only what its form asks for (test/mapfiles/Fixed.form:
# the 1:50m lines).  Each is built into a folder of its own.  Exit
# status 77 without the kit in build/mapdata (tools/mapdata.sh).
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
for f in bluemarble.png mid.jpg lines10.csv.gz lines.txt; do
  [ -f build/mapdata/$f ] || { echo "mapfiles: skipped: no build/mapdata/$f (tools/mapdata.sh)"; exit 77; }
done
W=$(mktemp -d)
M9STUDIO_OUT=$W/a sh build-native.sh test/mapedit/MapEdit.form > "$W/a.log" 2>&1 || { echo "mapfiles: FAIL: building MapEdit"; tail -5 "$W/a.log"; exit 1; }
M9STUDIO_OUT=$W/b sh build-native.sh test/mapfiles/Fixed.form > "$W/b.log" 2>&1 || { echo "mapfiles: FAIL: building Fixed"; tail -5 "$W/b.log"; exit 1; }
a=$(ls "$W/a/native/map" 2>/dev/null | tr '\n' ' ')
b=$(ls "$W/b/native/map" 2>/dev/null | tr '\n' ' ')
[ "$a" = "bluemarble.png lines.txt lines10.csv.gz mid.jpg " ] || { echo "mapfiles: FAIL: a map with its settings took: $a"; exit 1; }
[ "$b" = "lines.txt " ] || { echo "mapfiles: FAIL: a map without its settings took: $b"; exit 1; }
echo "mapfiles: a map with its settings took the kit's 4 files, one without them only the 1 its form asks for"
