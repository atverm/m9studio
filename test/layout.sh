#!/bin/sh
# layout.sh holds the IDE's layouts (ide/Panes.m9, docs/release-plan.md
# 2b) over two runs: the first floats it (each part a window of its own),
# moves the inspector's window, and closes, which writes the layout into
# the project; the project then says so.  The second starts on that
# project: floating again, the inspector where it was left; docked by
# the menu's key pressed in a floating window, after Save all has
# written the places as the windows really are (the main menu's short cuts
# work from every window), as it was.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
W=$(mktemp -d)
sh build-native.sh ide/Ide.project > "$W/build" 2>&1 || { echo "layout: FAIL: building the IDE"; tail -5 "$W/build"; exit 1; }
sh test/ide.sh test/ide/layout1.steps > "$W/one" 2>&1 || { echo "layout: FAIL: the first run"; cat "$W/one"; exit 1; }
P=build/ide/layout1/Ide.project
grep -q '^  layout Floating$' "$P" || { echo "layout: FAIL: no layout Floating in the project"; cat "$P"; exit 1; }
grep -q '^  place Inspector 420 180 ' "$P" || { echo "layout: FAIL: the inspector's place is not kept"; cat "$P"; exit 1; }
grep -q '^  place Main 60 380 ' "$P" || { echo "layout: FAIL: the main window's place is not kept"; cat "$P"; exit 1; }
grep -q '^  place Editor ' "$P" || { echo "layout: FAIL: a window's place is not kept"; cat "$P"; exit 1; }
cp "$P" "$W/Ide.project"
# the second run's Save all writes the places again, as the windows are:
# the main window where the first run left it, not centred again when
# shown, and the inspector where the second run moved it
M9IDE_PREP="cp '$W/Ide.project' Ide.project && { grep -E '^  place Main ' Ide.project; echo '  place Inspector 300 150 280 600'; } > expected" sh test/ide.sh test/ide/layout2.steps > "$W/two" 2>&1 ||
  { echo "layout: FAIL: the second run"; cat "$W/two"; exit 1; }
echo "layout: floated, two windows moved, kept in the project ($(grep -c '^  place ' "$P") places), put back there in the next run and written again there by Save all; docked again"
