#!/bin/sh
# dock.sh holds Gui.Reparent and a window's place (test/dock/Dock.m9): a
# panel on the right of the main window, a memo filling it, moved into a
# window of its own, where the layout puts it at that window's right and
# the desktop has it in that window, and back; the other window put at a
# place and a size, which it reports.  The docking of the IDE's layouts
# (docs/release-plan.md 2b) stands on these.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
W=$(mktemp -d)
sh build-native.sh test/dock/Dock.m9 > "$W/build" 2>&1 || { echo "dock: FAIL: building"; tail -5 "$W/build"; exit 1; }
sh test/native.sh "$HERE/build/native/Dock" test/dock/Dock.steps > "$W/out" 2> "$W/err" ||
  { echo "dock: FAIL"; grep '^native: FAIL' "$W/err"; cat "$W/out"; exit 1; }
echo "dock: a panel moved into a window of its own and back, laid out there and in it on the desktop; the window put where it was asked"
