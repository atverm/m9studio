#!/bin/sh
# fetch.sh [DIR]: m9curve's files that curve.pin names, at its commit,
# into DIR (default build/curve/m9curve), with the renames it lists
# made in the copy.  The source is a checkout of m9curve: $M9CURVE,
# else ../../m9curve beside the m9 folder; without one it exits 77.  A
# DIR that holds the same pin already is left as it is.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
OUT=${1:-$ROOT/build/curve/m9curve}
PIN=$HERE/curve.pin
if [ -f "$OUT/curve.pin" ] && cmp -s "$PIN" "$OUT/curve.pin"; then exit 0; fi
SRC=${M9CURVE:-$ROOT/../../m9curve}
[ -d "$SRC/.git" ] || [ -f "$SRC/.git" ] ||
  { echo "fetch.sh: no checkout of m9curve at $SRC (set M9CURVE)"; exit 77; }
C=$(sed -n 's/^m9curve //p' "$PIN")
FILES=$(grep -v '^#' "$PIN" | grep -v '^m9curve \|^rename ')
mkdir -p "$OUT.new"
# shellcheck disable=SC2086
git -C "$SRC" archive "$C" $FILES | tar -C "$OUT.new" -xf -
# rename OLD NEW: the module OLD is NEW in the copy, its file and every
# word OLD in the modules (IMPORT OLD, OLD.Name, MODULE OLD, END OLD)
sed -n 's/^rename //p' "$PIN" | while read -r old new; do
  for f in "$OUT.new"/src/*.m9; do
    perl -pe "s/\\b$old\\b/$new/g" "$f" > "$f.r" && mv "$f.r" "$f"
  done
  mv "$OUT.new/src/$old.m9" "$OUT.new/src/$new.m9"
done
cp "$PIN" "$OUT.new/curve.pin"
[ ! -d "$OUT" ] || mv "$OUT" "$OUT.old.$$"
mv "$OUT.new" "$OUT"
echo "fetch.sh: m9curve at ${C%"${C#???????}"} in $OUT"
