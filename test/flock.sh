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
# goes on ticking.  The same steps then drive the page in Chromium (the
# program as WebAssembly) and the cross build on the Windows M9_WINVM
# names: each must say every line the steps wait for, in their order (the
# driver fails otherwise), and go on ticking.  The lines between may differ:
# how many ticks pass between two steps depends on the machine, and a page's
# Home and End step through the values between.  Linux only, for its display.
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
# the lines the steps wait for, said in their order
waits=$(grep -c '^until flock: ' test/flock/flock.steps)
ran () {      # ran OUT WHO: OUT holds every line the steps wait for, in order, and a tick
  awk 'BEGIN { i = 0 } NR == FNR { if (sub (/^until /, "")) w[n++] = $0; next } i < n && $0 == w[i] { i++ } END { exit (i < n) ? 1 : 0 }' \
    test/flock/flock.steps "$1" || fail "$2 did not say every line the steps wait for" "$1"
  grep -q '^flock: tick [0-9]*: ' "$1" || fail "$2 did not go on ticking" "$1"
}
ran "$W/run" "the window"
also=
# ---- the page, in Chromium
if command -v node > /dev/null && [ -n "${PLAYWRIGHT:-}" ]; then
  sh build-web.sh examples/Flock/Flock.form > "$W/web.build" 2>&1 || fail "building Flock's page" "$W/web.build"
  node test/browser.mjs build/web/Flock test/flock/flock.steps > "$W/page" 2> "$W/page.err" || { cat "$W/page" >> "$W/page.err"; fail "the page" "$W/page.err"; }
  ran "$W/page" "the page"
  also="$also; the page in Chromium said the $waits lines the steps wait for"
else also="$also; the page skipped: no node or PLAYWRIGHT"; fi
# ---- Windows, the cross build (test/winrun.sh)
if [ -n "${M9_WINVM:-}" ] && command -v x86_64-w64-mingw32-gcc > /dev/null; then
  sh build-windows.sh examples/Flock/Flock.form > "$W/win.build" 2>&1 || fail "building Flock for Windows" "$W/win.build"
  sh test/winrun.sh Flock test/flock/flock.steps > "$W/win" 2> "$W/win.err" || { cat "$W/win" >> "$W/win.err"; fail "Flock on $M9_WINVM" "$W/win.err"; }
  ran "$W/win" "Flock on Windows"
  also="$also; Windows ($M9_WINVM) said them too"
else also="$also; Windows skipped: no M9_WINVM or no MinGW"; fi
echo "flock: BirdsTest 29 checks (Steer as m9's Flock.Steer on 3000 birds, a control told apart, the sky, hawks alone, the pack on its ring and catching only in a dive, a bird a hawk a dive); the window: 3000 birds and 3 hawks, the pack's ring, strike and rest, hawks 12, birds 100, neighbours 16, Defaults, Trails, Start again, Pause$also"
