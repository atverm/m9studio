#!/bin/sh
# flock.sh holds the Flock example (examples/Flock).  BirdsTest holds the
# sky: Birds.Steer against m9's own Flock.Steer (test/flock/Flock.m9, see
# its ORIGIN.md) bit for bit on 3000 made-up birds, with a control that
# must be told apart; no bird lost or outside the sky; the same ticks
# every time; hawks alone that catch; a pack that rings, strikes only
# from its ring, catches only in a dive, and rests.  Then the window, on
# a virtual display (test/flock/flock.steps): it begins with 3000 birds
# and 3 hawks, the pack's box makes them ring the flock, strike and fly
# off; the bars set the hawks (12), the birds (100) and the neighbours
# (16); Defaults, Trails, Start again and Pause each do theirs; and it
# goes on ticking.  Linux only, for its display.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
fail () { echo "flock: FAIL: $1"; [ ! -f "${2:-}" ] || { grep -E 'FAIL|never said|ended before' "$2" || tail -5 "$2"; }; exit 1; }
W=$(mktemp -d)
# test/flock first: its Flock is m9's module, examples/Flock's the window's program
(cd "$W" && "$M9C" -I "$OLDPWD/test/flock" -I "$OLDPWD/examples/Flock" --make -o birdstest "$OLDPWD/test/flock/BirdsTest.m9") > "$W/bt.build" 2>&1 ||
  fail "BirdsTest does not build" "$W/bt.build"
"$W/birdstest" > "$W/bt" 2>&1 || fail "the sky (BirdsTest)" "$W/bt"
grep -q '^PASS (29 checks) -- Birds' "$W/bt" || fail "BirdsTest did not make its 29 checks" "$W/bt"
cp examples/Flock/Flock.m9 examples/Flock/FlockUi.m9 "$W/"
sh build-native.sh examples/Flock/Flock.form > "$W/build" 2>&1 || fail "building Flock" "$W/build"
# the program and Ui kept beside the form are what m9form writes from it
cmp -s "$W/Flock.m9" examples/Flock/Flock.m9 && cmp -s "$W/FlockUi.m9" examples/Flock/FlockUi.m9 ||
  fail "Flock.m9 or FlockUi.m9 is not what m9form writes from Flock.form"
sh test/native.sh build/native/Flock test/flock/flock.steps ${1:-} > "$W/run" 2> "$W/err" || { cat "$W/run" >> "$W/err"; fail "the window" "$W/err"; }
grep -q '^flock: tick 150: ' "$W/run" || fail "the window did not go on ticking" "$W/run"
echo "flock: BirdsTest 29 checks (Steer as m9's Flock.Steer on 3000 birds, a control told apart, the sky, hawks alone, the pack on its ring and catching only in a dive, a bird a hawk a dive); the window: 3000 birds and 3 hawks, the pack's ring, strike and rest, hawks 12, birds 100, neighbours 16, Defaults, Trails, Start again, Pause"
