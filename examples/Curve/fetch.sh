#!/bin/sh
# fetch.sh [DIR]: the demo's files that demo.pin names, at its commits,
# into DIR (default build/curve/demo).  The source is a checkout of the
# demo: $M9DEMO, else ../demo beside this repository; without one it
# exits 77.  A DIR that holds the same pin already is left as it is.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
OUT=${1:-$ROOT/build/curve/demo}
PIN=$HERE/demo.pin
if [ -f "$OUT/demo.pin" ] && cmp -s "$PIN" "$OUT/demo.pin"; then exit 0; fi
DEMO=${M9DEMO:-$ROOT/../demo}
[ -d "$DEMO/.git" ] || [ -f "$DEMO/.git" ] ||
  { echo "fetch.sh: no checkout of the demo at $DEMO (set M9DEMO)"; exit 77; }
DC=$(sed -n 's/^demo //p' "$PIN"); KC=$(sed -n 's/^kit //p' "$PIN")
FILES=$(grep -v '^#' "$PIN" | grep -v '^demo \|^kit ' | grep -v '^kit:')
KFILES=$(sed -n 's/^kit://p' "$PIN")
mkdir -p "$OUT.new"
# shellcheck disable=SC2086
git -C "$DEMO" archive "$DC" $FILES | tar -C "$OUT.new" -xf -
# shellcheck disable=SC2086
git -C "$DEMO/kit" archive "$KC" $KFILES | tar -C "$OUT.new" -xf -
cp "$PIN" "$OUT.new/demo.pin"
[ ! -d "$OUT" ] || mv "$OUT" "$OUT.old.$$"
mv "$OUT.new" "$OUT"
echo "fetch.sh: the demo at ${DC%"${DC#???????}"}, the kit at ${KC%"${KC#???????}"}, in $OUT"
