#!/bin/sh
# mapdata.sh [DIR]: the viewer kit's map files that tools/mapdata.pin
# names, at its commit, into DIR (default build/mapdata), each by its
# own name: bluemarble.png, lines.txt, lines10.csv.gz, mid.jpg.  The source is a
# checkout of the kit: $M9KIT, else ../m9viewerkit beside the m9 folder,
# else the kit inside ../m9curve; without one it exits 77.  A DIR that
# holds the same pin already is left as it is.  build-native.sh and
# build-web.sh copy what a program's maps ask for from DIR, beside it.
set -e
HERE=$(cd "$(dirname "$0")/.." && pwd)
OUT=${1:-$HERE/build/mapdata}
PIN=$HERE/tools/mapdata.pin
if [ -f "$OUT/mapdata.pin" ] && cmp -s "$PIN" "$OUT/mapdata.pin"; then exit 0; fi
SRC=${M9KIT:-}
if [ -z "$SRC" ]; then
  for d in "$HERE/../../m9viewerkit" "$HERE/../../m9curve/kit"; do
    if [ -d "$d/.git" ] || [ -f "$d/.git" ]; then SRC=$d; break; fi
  done
fi
[ -n "$SRC" ] || { echo "mapdata.sh: no checkout of the viewer kit (set M9KIT)"; exit 77; }
C=$(sed -n 's/^kit //p' "$PIN")
FILES=$(grep -v '^#' "$PIN" | grep -v '^kit ')
mkdir -p "$OUT.new/x"
# shellcheck disable=SC2086
git -C "$SRC" archive "$C" $FILES | tar -C "$OUT.new/x" -xf -
for f in $FILES; do mv "$OUT.new/x/$f" "$OUT.new/"; done
rmdir "$OUT.new/x/assets/map/hires" "$OUT.new/x/assets/map" "$OUT.new/x/assets" "$OUT.new/x"
cp "$PIN" "$OUT.new/mapdata.pin"
[ ! -d "$OUT" ] || mv "$OUT" "$OUT.old.$$"
mv "$OUT.new" "$OUT"
echo "mapdata.sh: $(ls "$OUT" | grep -v pin | tr '\n' ' ')from the kit at $(echo "$C" | cut -c1-7)"
