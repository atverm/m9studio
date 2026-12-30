#!/bin/sh
# events.sh holds the inspector's Events page: each event's "..." button
# stands after the editor of its handler's name, not over the event's
# name.  In About.form, OkButton chosen, a click where OnClick's button
# belongs makes OkButtonClick in AboutForm.m9.  Put at the left, the
# button is not there, and the click lands in the editor.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
W=$(mktemp -d)
sh build-native.sh ide/Ide.project > "$W/build" 2>&1 || { echo "events: FAIL: building the IDE"; tail -5 "$W/build"; exit 1; }
sh test/ide.sh test/ide/events.steps > "$W/run" 2>&1 ||
  { echo "events: FAIL: the Events page's button"; grep -v 'GLib\|Gtk-CRITICAL\|libEGL\|gtk_widget\|^$\|X server\|XSERV' "$W/run" | grep -A4 'FAIL\|never' | head -12; exit 1; }
echo "events: OnClick's button after its editor, clicked there, made OkButtonClick in AboutForm.m9"
