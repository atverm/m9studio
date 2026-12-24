#!/bin/sh
# stage0 holds the claim the design stands on: one M9 source is a desktop
# program and a web page, and the two answer the same.
#
# Each program is built both ways and fed the same mouse and keyboard
# steps, in a window on a virtual display and in Chromium.  What it
# prints must be its .expect file, byte for byte, both times.
#   GuiMean   the example
#   Hard      a failing handler, text, storage and errors
# Then the desktop program without a display must say so and exit.
#
# SHOTS=DIR keeps a picture of each window.
set -e
cd "$(dirname "$0")/.."
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fail () { echo "stage0: FAIL: $1"; [ ! -f "${2:-}" ] || cat "$2"; exit 1; }

sh build-native.sh examples/GuiMean.m9 > "$W/b1" 2>&1 & A=$!
sh build-web.sh examples/GuiMean.m9 > "$W/b2" 2>&1 & B=$!
sh build-web.sh test/Hard.m9 > "$W/b3" 2>&1 & C=$!
wait $A || fail "building GuiMean for the desktop" "$W/b1"
sh build-native.sh test/Hard.m9 > "$W/b4" 2>&1 || fail "building Hard for the desktop" "$W/b4"
wait $B || fail "building GuiMean for the web" "$W/b2"
wait $C || fail "building Hard for the web" "$W/b3"

for p in GuiMean Hard; do
  n=; w=
  if [ -n "${SHOTS:-}" ]; then mkdir -p "$SHOTS"; n=$SHOTS/$p-native.png; w=$SHOTS/$p-web.png; fi
  sh test/native.sh build/native/$p test/$p.steps $n > "$W/$p.native" 2> "$W/$p.nerr" & A=$!
  node test/browser.mjs build/web/$p test/$p.steps $w > "$W/$p.web" 2> "$W/$p.werr" & B=$!
  wait $A || fail "$p on the desktop" "$W/$p.nerr"
  wait $B || fail "$p in the browser" "$W/$p.werr"
  for side in native web; do
    diff "test/$p.expect" "$W/$p.$side" || fail "$p, $side: not what $p.expect says"
  done
done
# the failing handler was reported, twice, on both sides
for e in nerr werr; do
  [ "$(grep -c 'a handler failed: IndexError' "$W/Hard.$e")" = 2 ] || fail "Hard: the failed handler was not reported" "$W/Hard.$e"
done

rc=0; env -u DISPLAY -u WAYLAND_DISPLAY timeout 20 build/native/Hard > "$W/nod" 2>&1 || rc=$?
[ $rc -eq 3 ] || fail "without a display: exit $rc, not 3" "$W/nod"
grep -q 'hard: no window could be opened' "$W/nod" || fail "without a display: no reason given" "$W/nod"

echo "stage0: GuiMean and Hard answer the same on the desktop and in Chromium, and as expected"
