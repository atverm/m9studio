#!/bin/sh
# saveproject.sh holds File, Save project as (Work.SaveProjectAs): the IDE
# opened on one form, Mean.form, floated, a window moved, is refused the
# name Mean.project (the program would be Mean.m9, the form's), and saves
# it as MeanApp.project beside the form.  The file names the form and has the
# layout, the moved window's place in it; the project is that file from
# then on, so that Save all keeps the layout there.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
W=$(mktemp -d)
sh build-native.sh ide/Ide.project > "$W/build" 2>&1 || { echo "saveproject: FAIL: building the IDE"; tail -5 "$W/build"; exit 1; }
M9IDE_OPEN=examples/Mean.form sh test/ide.sh test/ide/saveproject.steps > "$W/run" 2>&1 ||
  { echo "saveproject: FAIL"; grep -v 'GLib\|Gtk-CRITICAL\|libEGL\|gtk_widget\|^$\|X server' "$W/run" | grep -B2 -A8 'FAIL\|saveproject:' | head -24; exit 1; }
echo "saveproject: Mean.form refused the name Mean.project, saved as MeanApp.project, with the form and the floating layout; Save all keeps the layout there after"
