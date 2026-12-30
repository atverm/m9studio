#!/bin/sh
# raise.sh holds the floating layout's windows coming to the front as one
# (Gui.Together, Panes): another program's window over them all, the
# inspector made the active one brings the main window, the editor, the
# assistant and the messages in front of it too, and stays in front of
# them itself; none takes the keyboard from it, and the IDE ends when it
# is closed.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
command -v xmessage > /dev/null && command -v xwininfo > /dev/null || { echo "raise: skipped: no xmessage or xwininfo here"; exit 77; }
W=$(mktemp -d)
sh build-native.sh ide/Ide.project > "$W/build" 2>&1 || { echo "raise: FAIL: building the IDE"; tail -5 "$W/build"; exit 1; }
sh test/ide.sh test/ide/raise.steps > "$W/run" 2>&1 ||
  { echo "raise: FAIL"; grep -v 'GLib\|Gtk-CRITICAL\|libEGL\|gtk_widget\|^$\|X server' "$W/run" | grep -B1 -A8 'FAIL\|raise:' | head -20; exit 1; }
echo "raise: under another program's window, the inspector made active brought the IDE's four other windows in front of it, itself on top; docked again after"
