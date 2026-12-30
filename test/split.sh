#!/bin/sh
# split.sh holds the splitters of the IDE's docked layout (Main.form,
# Panes): each pane is made wider or higher by its splitter, the
# inspector's too, and its list of parts; Save all keeps the sizes in the
# project.  After floating and docking again each splitter is beside its
# pane again (Panes.Order) and still sizes it.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
W=$(mktemp -d)
sh build-native.sh ide/Ide.project > "$W/build" 2>&1 || { echo "split: FAIL: building the IDE"; tail -5 "$W/build"; exit 1; }
sh test/ide.sh test/ide/split.steps > "$W/run" 2>&1 ||
  { echo "split: FAIL: the panes"; grep -v 'GLib\|Gtk-CRITICAL\|libEGL\|gtk_widget\|^$\|X server' "$W/run" | grep -A6 'FAIL\|sizes:' | head -20; exit 1; }
echo "split: five splitters dragged in the docked layout and the inspector's between names and values, the sizes kept by Save all; after floating and docking again two dragged again and kept"
