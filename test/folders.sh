#!/bin/sh
# folders.sh holds the IDE to m9studio.conf, the file the installer
# writes (docs/installer-plan.md, stage 1), on a virtual display:
#   data      with a conf naming a data folder, the IDE's choices are read
#             from there (an ide.conf saying Classic: the colours are
#             Classic), and its session folder (made when a module is
#             checked) is there, not in the cache
#   projects  New's dialog opens in the projects folder the conf names: a
#             name typed with no folder is made there
#   control   without the conf, the same ide.conf in that data folder is
#             not read, and the session folder is in the cache, as before
# M9C names the m9c, as for ide.sh.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
M9C=$(realpath "$M9C"); export M9C
fail () { echo "folders: FAIL: $1"; [ ! -f "${2:-}" ] || grep -v 'GLib\|Gtk-CRITICAL\|libEGL\|gtk_widget\|^$' "$2" | tail -15; exit 1; }
T=$(mktemp -d)
mkdir "$T/data" "$T/projects"
echo 'scheme=Classic' > "$T/data/ide.conf"
printf 'data = %s/data/\nprojects=%s/projects\n' "$T" "$T" > "$T/m9studio.conf"
sh build-native.sh ide/Ide.project > "$T/build" 2>&1 || fail "building the IDE" "$T/build"

# ---- with the conf
C=$HERE/build/ide/folderson/cache
cat > "$T/folderson.steps" << EOF
until checked Ide.project
key Control+n
desktop savehere Probe.m9
until open Probe.m9
until checked Probe.m9
shell ls "$T/data" > "$T/seen-data"; ls "$C/m9studio" > "$T/seen-cache" 2>&1 || :
EOF
M9STUDIO_CONF=$T/m9studio.conf sh test/ide.sh "$T/folderson.steps" > "$T/on" 2>&1 || fail "the IDE with m9studio.conf" "$T/on"
grep -qx "folders: data $T/data, projects $T/projects" "$T/on" || fail "the IDE did not read the folders of m9studio.conf" "$T/on"
grep -qx 'colours Classic' "$T/on" || fail "the IDE did not read its choices from the data folder" "$T/on"
grep -q '^ide-[0-9]*$' "$T/seen-data" || fail "no session folder in the data folder" "$T/seen-data"
! grep -q '^ide-' "$T/seen-cache" || fail "a session folder in the cache, with a data folder named" "$T/seen-cache"
[ -f "$T/projects/Probe.m9" ] || fail "New's dialog did not open in the projects folder: no $T/projects/Probe.m9" "$T/on"
said="with m9studio.conf: the choices read from its data folder, the session folder there and not in the cache, New in its projects folder"

# ---- without it
C=$HERE/build/ide/foldersoff/cache
cat > "$T/foldersoff.steps" << EOF
offset 0 27
resize 780 560
until checked Ide.project
dblclick 60 257
until checked LineForm.m9
shell ls "$C/m9studio" > "$T/seen-cache2" 2>&1 || :
EOF
( unset M9STUDIO_CONF; sh test/ide.sh "$T/foldersoff.steps" ) > "$T/off" 2>&1 || fail "the IDE without m9studio.conf" "$T/off"
! grep -q '^folders: data /' "$T/off" || fail "the IDE without a conf named a data folder" "$T/off"
! grep -qx 'colours Classic' "$T/off" || fail "the IDE without a conf read the data folder's choices" "$T/off"
grep -q '^ide-[0-9]*$' "$T/seen-cache2" || fail "without a conf, no session folder in the cache" "$T/seen-cache2"
echo "folders: $said; without it, as before: the cache, and that data folder not read"
