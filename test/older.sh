#!/bin/sh
# older.sh holds what the IDE says of an m9c older than itself (Work.Needs):
#   older    with a library that has no PlotSpec (a copy of m9c's, that
#            one module left out), it says so at once, with the library
#            and what to do
#   control  with m9c's own library it says nothing of the kind
# M9C names the m9c, as for ide.sh.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
M9C=$(realpath "$M9C"); export M9C
fail () { echo "older: FAIL: $1"; [ ! -f "${2:-}" ] || grep -v 'GLib\|Gtk-CRITICAL\|libEGL\|gtk_widget\|^$' "$2" | tail -15; exit 1; }
W=$(mktemp -d)
LIB=${M9LIBRARY%%:*}
mkdir "$W/lib"; (cd "$LIB" && tar cf - --exclude=./PlotSpec.m9 .) | tar -C "$W/lib" -xf -
[ ! -f "$W/lib/PlotSpec.m9" ] && [ -f "$W/lib/Io.m9" ] || fail "the older library was not made"
sh build-native.sh ide/Ide.project > "$W/build" 2>&1 || fail "building the IDE" "$W/build"
said="$M9C is older than this M9 Studio: its library ($W/lib) has no PlotSpec, which came with m9 0.34.  Set M9C to an m9c that has it."
printf 'until %s\nuntil checked Ide.project\n' "$said" > "$W/older.steps"
M9LIBRARY=$W/lib sh test/ide.sh "$W/older.steps" > "$W/one" 2>&1 || fail "the IDE with an older library did not say it is older" "$W/one"
printf 'until checked Ide.project\n' > "$W/control.steps"
sh test/ide.sh "$W/control.steps" > "$W/two" 2>&1 || fail "the IDE with m9c's library" "$W/two"
! grep -q 'is older than this M9 Studio' "$W/two" || fail "the IDE with m9c's own library said it is older" "$W/two"
echo "older: an m9c whose library has no PlotSpec is named at once, with its library and what to do; with m9c's own library nothing is said"
