#!/bin/sh
# fetch.sh refreshes the copy of m9curve's parts that the Curve demo
# carries (ORIGIN.md), for a maintainer: it takes the files curve.pin
# names, at its commit, out of a checkout of m9curve and puts them where
# ORIGIN.md says, src/ beside the form, web/index.html into web/, the
# gate's fixture and goldens into test/curve.  Neither the demo nor
# test/curve.sh needs it: the copy is in the repository.
#
# The checkout is $M9CURVE, else one beside the m9 folder, beside this
# Studio or in ~/code; without one it exits 77.  Change curve.pin's commit
# first to take a newer m9curve, then run test/curve.sh.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
PIN=$HERE/curve.pin
SRC=${M9CURVE:-}
if [ -z "$SRC" ]; then
  for d in "$ROOT/../../m9curve" "$ROOT/../m9curve" "$HOME/code/m9curve"; do
    if [ -d "$d/.git" ] || [ -f "$d/.git" ]; then SRC=$d; break; fi
  done
fi
[ -n "$SRC" ] && { [ -d "$SRC/.git" ] || [ -f "$SRC/.git" ]; } ||
  { echo "fetch.sh: no checkout of m9curve beside the m9 folder, beside this Studio or in ~/code (set M9CURVE)"; exit 77; }
C=$(sed -n 's/^m9curve //p' "$PIN")
FILES=$(grep -v '^#' "$PIN" | grep -v '^m9curve ')
T=$(mktemp -d)
# shellcheck disable=SC2086
git -C "$SRC" archive "$C" $FILES | tar -C "$T" -xf -
for f in "$T"/src/*.m9; do cp "$f" "$HERE/"; done
mkdir -p "$HERE/web" "$ROOT/test/curve/fixture" "$ROOT/test/curve/golden"
cp "$T/web/index.html" "$HERE/web/"
cp -R "$T/gate/fixture/." "$ROOT/test/curve/fixture/"
cp -R "$T/gate/golden/view" "$ROOT/test/curve/golden/"
echo "fetch.sh: m9curve at $(echo "$C" | cut -c1-7) copied; now: git diff, ORIGIN.md's commit, test/curve.sh"
