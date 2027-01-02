#!/bin/sh
# wizard.sh [DIR] holds examples/Setup's windows (docs/installer-plan.md,
# stage 3) on a virtual display, against a release that tools/release.sh
# made, in DIR or build/release/VERSION.  Setup, SetupCmd, UninstallCmd and
# Uninstall are built here and laid out as the release gives them (Setup
# with SetupCmd and UninstallCmd beside it, Uninstall in uninstall/), each
# run in a home of its own, listed before:
#   wizard     Next through the pages, the folders as they come, the
#              designer ticked, Install,
#              Next, "Open M9 Studio now" unticked, Finish: installed.txt
#              is the one SetupCmd writes with the same choices, in another
#              home, line for line (the home's name aside), and no IDE was
#              started
#   remover    Uninstall in INSTALL/uninstall: it says what it will take
#              away, Uninstall, Close: the home is as it was but for the
#              projects and the data folder
#   cancel     Cancel on the first page: nothing is written
#   open       the wizard again, in a home of its own, "Open M9 Studio now"
#              left ticked: the launcher it starts is given the Flock
#              example (examples/Flock/FlockForm.m9) of the projects
#              folder, and the installed launcher hands its arguments to
#              the IDE.  The launcher is swapped for one that writes them
#              down, so that no IDE outlives the display.
# Linux only: on a Mac the windows would take the screen, and Windows has
# its own drive (test/wizardwin.sh).
set -e
# On a Mac the apps go in /Applications: the tests keep them in their own home
M9SETUP_APPS='~/Applications'; export M9SETUP_APPS
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
M9C=$(realpath "$M9C"); export M9C
VERSION=$(cat VERSION)
R=$(realpath "${1:-build/release/$VERSION}")
P=$(platform)
W=$(mktemp -d)
fail () { echo "wizard: FAIL: $1"; [ ! -f "${2:-}" ] || grep -v 'GLib\|Gtk-CRITICAL\|libEGL\|gtk_widget\|^$' "$2" | tail -20; exit 1; }
case $P in linux-*) ;; *) echo "wizard: skipped: the windows are driven on Linux"; exit 77 ;; esac
ls "$R"/m9studio-ide-$P-*.tar.gz > /dev/null 2>&1 || fail "no ready-built Studio for $P in $R"

# ---- the release's installer (tools/release.sh setup), else built here
# and laid out as the release gives them
L=$W/setup
if [ -f "$R/m9studio-setup-$P-$VERSION.tar.gz" ]; then
  tar -C "$W" -xzf "$R/m9studio-setup-$P-$VERSION.tar.gz"; mv "$W/m9studio-setup-$VERSION" "$L"; from="the release's installer"
else
  mkdir -p "$L/uninstall"
  for p in Setup Uninstall; do
    sh build-native.sh examples/Setup/$p.project > "$W/$p.make" 2>&1 || fail "building $p" "$W/$p.make"
  done
  cp build/native/Setup build/native/libm9gui.so "$L/"
  cp build/native/Uninstall build/native/libm9gui.so "$L/uninstall/"
  for p in SetupCmd UninstallCmd; do
    ( cd "$L" && "$M9C" --make -I "$HERE/examples/Setup" -o $p "$HERE/examples/Setup/$p.m9" ) > "$W/$p.make" 2>&1 || fail "building $p" "$W/$p.make"
  done
  from="built here"
fi

snap () { ( cd "$1" && find . -print | sort | while IFS= read -r f; do
  if [ -L "$f" ]; then printf '%s\t-> %s\n' "$f" "$(readlink "$f")"; elif [ -f "$f" ]; then printf '%s\t%s\n' "$f" "$(cksum < "$f")"; else printf '%s/\n' "$f"; fi
done ) > "$2"; }
drive () {       # drive HOME STEPS PROGRAM ARGS...: the program on the display, in that home
  _h=$1; _s=$2; shift 2
  printf '#!/bin/sh\nexec' > "$W/start"; for a in "$@"; do printf " '%s'" "$a" >> "$W/start"; done; echo >> "$W/start"; chmod +x "$W/start"
  ( export HOME=$_h; unset XDG_DATA_HOME XDG_CONFIG_HOME; sh test/native.sh "$W/start" "$_s" ${SHOTS:+"$SHOTS/$(basename "$_s" .steps).png"} )
}

# ---- wizard
# a home as a desktop has it: GTK makes .config and .local/share when a
# window opens, and SetupCmd's home is to be the same
H=$W/home1; mkdir -p "$H/Desktop" "$H/Documents" "$H/.config" "$H/.local/share"; snap "$H" "$W/before1"
cat > "$W/wizard.steps" << 'EOF'
until wizard: page Welcome
click 441 383
until wizard: page Folders
click 441 383
until wizard: page What else
click 30 128
click 441 383
until wizard: page Installing
until wizard: SetupCmd ended with 0
click 441 383
until wizard: page Done
click 30 146
shot
click 441 383
EOF
drive "$H" "$W/wizard.steps" "$L/Setup" --from "$R" > "$W/wizard.out" 2> "$W/wizard.err" || fail "the wizard" "$W/wizard.err"
! grep -q 'wizard: M9 Studio started' "$W/wizard.out" || fail "the IDE was started, with Open M9 Studio now unticked" "$W/wizard.out"
I=$H/.local/share/m9studio; DATA=$H/.config/m9studio; PROJ=$H/Documents/M9Studio
[ -f "$DATA/installed.txt" ] || fail "the wizard installed nothing: no $DATA/installed.txt" "$W/wizard.out"
# the designer box ticked: the designer built, and the command m9studio
[ -x "$I/current/build/tools/m9studio" ] && [ -x "$H/.local/bin/m9studio" ] ||
  fail "the designer box ticked, and no designer or no command m9studio" "$W/wizard.out"
# the same choices, without the window, in another home
H2=$W/home2; mkdir -p "$H2/Desktop" "$H2/Documents" "$H2/.config" "$H2/.local/share"
( export HOME=$H2; unset XDG_DATA_HOME XDG_CONFIG_HOME; "$L/SetupCmd" --from "$R" --install "$H2/.local/share/m9studio" --data "$H2/.config/m9studio" --projects "$H2/Documents/M9Studio" --m9c "$M9C" --designer ) > "$W/cmd.out" 2>&1 ||
  fail "SetupCmd with the wizard's choices" "$W/cmd.out"
sed "s|$H|HOME|g" "$DATA/installed.txt" > "$W/list1"; sed "s|$H2|HOME|g" "$H2/.config/m9studio/installed.txt" > "$W/list2"
diff "$W/list1" "$W/list2" > "$W/lists" || fail "the wizard's install is not the one SetupCmd makes with the same choices" "$W/lists"
said="the wizard, Next through its pages, the designer ticked: installed.txt is SetupCmd's with the same choices, $(wc -l < "$W/list1") lines, and no IDE started"

# ---- remover
cat > "$W/remover.steps" << 'EOF'
until remover: ready
click 441 383
until remover: UninstallCmd ended with 0
shot
click 541 383
EOF
drive "$H" "$W/remover.steps" "$I/uninstall/Uninstall" > "$W/remover.out" 2> "$W/remover.err" || fail "the uninstaller's window" "$W/remover.err"
[ -f "$PROJ/examples/Mean.form" ] || fail "the uninstaller removed the projects" "$W/remover.out"
[ -d "$DATA" ] || fail "the uninstaller's window removed the data folder, which it was not asked to" "$W/remover.out"
[ ! -e "$DATA/installed.txt" ] || fail "the uninstaller's window left the installer's list: installing again is refused" "$W/remover.out"
snap "$H" "$W/after1"
python3 -I - "$W/before1" "$W/after1" "$H" "$PROJ" "$DATA" << 'PY' > "$W/same" || fail "after the uninstaller's window the home is not as it was" "$W/same"
import sys
before, after, home, keep = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
keep = ["." + k[len(home):] for k in keep]
def path(line): return line.split("\t")[0].rstrip("/")
# the desktop's own, never the installer's: GTK's input method, GNOME's
# file attributes (gio sets the launcher's trust), caches
masked = ["./.config/ibus", "./.local/share/gvfs-metadata", "./.cache"]
def allowed(p): return any(p == k or p.startswith(k + "/") or k.startswith(p + "/") for k in keep + masked)
b = set(open(before).read().splitlines()); a = set(open(after).read().splitlines())
gone = sorted(b - a); new = sorted(l for l in a - b if not allowed(path(l)))
for l in gone[:10]: print("gone or changed:", l)
for l in new[:10]: print("left:", l)
sys.exit(1 if gone or new else 0)
PY
said="$said; the uninstaller's window, from INSTALL/uninstall, left the home as it was but for the projects and the data folder"

# ---- cancel
H=$W/home3; mkdir -p "$H/Desktop" "$H/Documents" "$H/.config" "$H/.local/share"; snap "$H" "$W/before3"
printf 'until wizard: page Welcome\nclick 541 383\nuntil wizard: cancelled, nothing changed\n' > "$W/cancel.steps"
drive "$H" "$W/cancel.steps" "$L/Setup" --from "$R" > "$W/cancel.out" 2> "$W/cancel.err" || fail "Cancel" "$W/cancel.err"
snap "$H" "$W/after3"
desk () { grep -v -e '^\./\.config/ibus' -e '^\./\.local/share/gvfs-metadata' -e '^\./\.cache' "$1"; }    # the desktop's own, masked
desk "$W/before3" > "$W/b3"; desk "$W/after3" > "$W/a3"
diff "$W/b3" "$W/a3" > "$W/d3" || fail "Cancel wrote something" "$W/d3"
said="$said; Cancel on the first page wrote nothing (masked: ~/.config/ibus, ~/.local/share/gvfs-metadata, ~/.cache, the desktop's own)"

# ---- open
H=$W/home4; mkdir -p "$H/Desktop" "$H/Documents" "$H/.config" "$H/.local/share"
printf '#!/bin/sh\nprintf "%%s\\n" "$@" > "$HOME/launched"\n' > "$W/launch.sh"
cat > "$W/open.steps" << 'EOF'
until wizard: page Welcome
click 441 383
until wizard: page Folders
click 441 383
until wizard: page What else
click 441 383
until wizard: page Installing
until wizard: SetupCmd ended with 0
click 441 383
until wizard: page Done
shell grep -qF "/build/native/Ide' \"\$@\"" "$HOME/.local/share/m9studio/launch.sh" || { echo "the launcher does not hand its arguments to the IDE"; exit 1; }
shell cp launch.sh "$HOME/.local/share/m9studio/launch.sh"
click 441 383
EOF
drive "$H" "$W/open.steps" "$L/Setup" --from "$R" > "$W/open.out" 2> "$W/open.err" || fail "the wizard, Open M9 Studio now ticked" "$W/open.err"
first=$H/Documents/M9Studio/examples/Flock/FlockForm.m9
grep -qxF "wizard: M9 Studio started on $first" "$W/open.out" || fail "the IDE was not started on the Flock example" "$W/open.out"
[ -f "$first" ] || fail "the Flock example is not among the examples installed: $first" "$W/open.out"
i=0; until [ -f "$H/launched" ] || [ $i = 50 ]; do sleep 0.1; i=$((i + 1)); done
[ "$(cat "$H/launched" 2> /dev/null)" = "$first" ] || { echo "launched: $(cat "$H/launched" 2> /dev/null)" >> "$W/open.out"; fail "the launcher was not given the Flock example alone" "$W/open.out"; }

echo "wizard: the programs $from; $said; Open M9 Studio now ticked: the launcher given $(echo "$first" | sed "s|$H/||"), and it hands it to the IDE"
