#!/bin/sh
# macide.sh holds the native IDE on a Mac: opened on examples/Mean.form
# with M9IDE_MAKE=build it builds it, which needs the IDE's environment
# (M9C, PATH) in the build it starts.  A library on macOS had none: the
# build said "m9c is not on PATH, and M9C does not name one" (2026-12-27).
# M9C names the m9c, as for ide.sh.  It stops the IDE and what it ran.
# The window opens on this Mac's own desktop and takes the keyboard: run
# it when nobody types, or what is typed goes to it.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
[ "$(uname -s)" = Darwin ] || { echo "macide: for macOS"; exit 2; }
: "${M9C:?names the m9c}"
W=$(mktemp -d); cp examples/Mean.form examples/MeanForm.m9 examples/Sample.m9 "$W/"
M9IDE_TALK=1 M9IDE_MAKE=build sh ide.sh "$W/Mean.form" > "$W/said" 2> "$W/err" & P=$!
for i in $(seq 1 120); do grep -q -E '^built Mean|^not built' "$W/said" && break; sleep 1; done
sleep 1
for p in $(pgrep -f "$W/build/native/Mean") $(pgrep -P $P) $P; do kill "$p" 2> /dev/null || :; done
wait $P 2> /dev/null || :
grep -q '^built Mean' "$W/said" || { echo "macide: FAIL: the IDE did not build Mean"; grep -v '^$' "$W/said" | tail -5; exit 1; }
echo "macide: the IDE on the Mac opened, checked and built Mean"
