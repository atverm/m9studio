#!/bin/sh
# setup.sh [DIR] holds examples/Setup without its window (SetupCmd and
# UninstallCmd, docs/installer-plan.md, stage 2) to a release that
# tools/release.sh made, in DIR or build/release/VERSION, each install in a
# home of its own whose every file and folder is listed, with its sum,
# before:
#   installed  from a web server, the folders their defaults: every entry
#              of installed.txt is there, m9studio.conf names the data and
#              projects folders, the examples are the Studio's; on Linux
#              the menu entry and the desktop's launcher are valid and
#              start the IDE, which says it read those folders; on a Mac
#              M9 Studio.app is valid and the Desktop links to it
#   again      a second install over the first is refused, nothing changed
#   removed    a file put in the installation folder: the uninstaller keeps
#              it and names it, exits 3, takes back the installer's list
#              and receipts, and the home is as it was but for the projects
#              folder, the data folder and that file
#   commands   m9ide in ~/.local/bin, listed, and on Linux the IDE it starts
#              read m9studio.conf; with --bin and --designer, m9studio and
#              m9serve built and listed, m9ide and m9studio in that folder,
#              and m9studio runs the designer's script
#   reinstall  installed again after that, with m9c off PATH in a folder a
#              package puts it in (M9SETUP_SEARCH): found, and in the
#              launcher's PATH
#   all        the folders given, from a folder, no icons, the list
#              rewritten as installers wrote it until 2026-12-31 (DC1 for
#              the tab), and --remove-data: the home is as it was but for the projects
#              (the data folder was there before: it stays, emptied)
#   refused    a ready-built Studio with one octet changed: refused, and
#              nothing at all is written (the control)
#   no m9c     refused, and nothing is written
#   no icon    on a Mac, a release whose Studio has no icon installs, and
#              says so
# It needs python3 for the web server and the comparison.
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
fail () { echo "setup: FAIL: $1"; [ ! -f "${2:-}" ] || tail -20 "$2"; exit 1; }
case $P in windows-*) echo "setup: skipped: on Windows, test/setupwin.sh"; exit 77 ;; esac
A=$(ls "$R"/m9studio-ide-$P-*.tar.gz 2> /dev/null | head -1)
[ -n "$A" ] || fail "no ready-built Studio for $P in $R"
command -v python3 > /dev/null || { echo "setup: skipped, no python3"; exit 77; }

# ---- the two programs: from the release's installer, as a user has them
# (tools/release.sh setup), else built here
mkdir "$W/bin"
if [ -f "$R/m9studio-setup-$P-$VERSION.tar.gz" ]; then
  tar -C "$W" -xzf "$R/m9studio-setup-$P-$VERSION.tar.gz"; cp -R "$W/m9studio-setup-$VERSION/." "$W/bin/"; from="the release's installer"
elif [ -f "$R/m9studio-setup-$P-$VERSION.dmg" ]; then
  mkdir "$W/dmg"; hdiutil attach -quiet -nobrowse -readonly -mountpoint "$W/dmg" "$R/m9studio-setup-$P-$VERSION.dmg" || fail "the installer's disk image does not open"
  cp -R "$W/dmg/M9 Studio Setup.app/Contents/MacOS/." "$W/bin/"; hdiutil detach -quiet "$W/dmg" || :; from="the release's installer"
else
  for p in SetupCmd UninstallCmd; do
    ( cd "$W/bin" && "$M9C" --make -I "$HERE/examples/Setup" -o $p "$HERE/examples/Setup/$p.m9" ) > "$W/$p.make" 2>&1 ||
      fail "building $p" "$W/$p.make"
  done
  from="built here"
fi

# ---- the release, and a copy with one octet changed in the ready Studio
mkdir "$W/good" "$W/bad"
cp "$R"/* "$W/good/"; cp "$R"/* "$W/bad/"
printf 'x' | dd of="$W/bad/$(basename "$A")" bs=1 seek=100 conv=notrunc 2> /dev/null
python3 -I -u -m http.server 0 --bind 127.0.0.1 --directory "$W" > "$W/server" 2>&1 & SP=$!
trap 'kill $SP 2> /dev/null || :' EXIT          # W stays, in mktemp's folder
i=0; until PORT=$(sed -n 's/.*port \([0-9]*\).*/\1/p' "$W/server" | head -1) && [ -n "$PORT" ]; do
  i=$((i+1)); [ $i -lt 100 ] || fail "the web server did not start" "$W/server"; sleep 0.1
done
U=http://127.0.0.1:$PORT

# every file, folder and link under a home, a file with its sum after a tab
snap () { ( cd "$1" && find . -print | sort | while IFS= read -r f; do
  if [ -L "$f" ]; then printf '%s\t-> %s\n' "$f" "$(readlink "$f")"; elif [ -f "$f" ]; then printf '%s\t%s\n' "$f" "$(cksum < "$f")"; else printf '%s/\n' "$f"; fi
done ) > "$2"; }
# the home after is the home before, but for what lies under the folders
# named, and the folders above them
same () {        # same BEFORE AFTER HOME FOLDER...
  python3 -I - "$@" << 'PY'
import sys
before, after, home, keep = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
keep = ["." + k[len(home):] for k in keep]
def path(line): return line.split("\t")[0].rstrip("/")     # a name may hold blanks
# the desktop's own, never the installer's: GTK's input method, GNOME's
# file attributes (gio sets the launcher's trust), caches
masked = ["./.config/ibus", "./.local/share/gvfs-metadata", "./.cache"]
def allowed(p): return any(p == k or p.startswith(k + "/") or k.startswith(p + "/") for k in keep + masked)
b = set(open(before).read().splitlines()); a = set(open(after).read().splitlines())
gone = sorted(b - a); new = sorted(l for l in a - b if not allowed(path(l)))
if gone or new:
    for l in gone[:10]: print("gone or changed:", l)
    for l in new[:10]: print("left:", l)
    sys.exit(1)
PY
}
plain () { (export HOME=$1; shift; unset XDG_DATA_HOME XDG_CONFIG_HOME; "$@"); }

# ---- installed: the defaults, from the web server
H=$W/home1; mkdir -p "$H/Desktop" "$H/Documents"; snap "$H" "$W/before1"
plain "$H" "$W/bin/SetupCmd" --from "$U/good" > "$W/log1" 2>&1 || fail "SetupCmd" "$W/log1"
case $P in
macos-*) I=$H/Library/M9Studio; DATA="$H/Library/Application Support/M9Studio" ;;
*) I=$H/.local/share/m9studio; DATA=$H/.config/m9studio ;;
esac
PROJ=$H/Documents/M9Studio; LIST=$DATA/installed.txt
[ -f "$LIST" ] || fail "no $LIST" "$W/log1"
n=0; nf=0; nd=0; while IFS="$(printf '\t')" read -r kind path; do
  case $kind in file) [ -f "$path" ] || [ -L "$path" ] || fail "installed.txt names $path, which is not there"; nf=$((nf+1)) ;;
  folder) [ -d "$path" ] || fail "installed.txt names the folder $path, which is not there"; nd=$((nd+1)) ;; esac
  n=$((n+1))
done < "$LIST"
# the control: lines that are not a kind, a tab and a path check nothing
[ $nf -gt 0 ] && [ $nd -gt 0 ] || fail "the check of installed.txt saw $nf files and $nd folders: its lines are not a kind, a tab and a path" "$LIST"
grep -qx "data=$DATA" "$I/m9studio.conf" && grep -qx "projects=$PROJ" "$I/m9studio.conf" || fail "m9studio.conf does not name the folders" "$I/m9studio.conf"
diff -r "$I/$VERSION/examples" "$PROJ/examples" > "$W/xd" || fail "the examples in $PROJ are not the Studio's" "$W/xd"
# the command m9ide, in ~/.local/bin, listed, naming the installed IDE
grep -qx "file	$H/.local/bin/m9ide" "$LIST" && [ -x "$H/.local/bin/m9ide" ] || fail "no command m9ide in ~/.local/bin, listed" "$W/log1"
grep -q "/current/build/native/Ide" "$H/.local/bin/m9ide" || fail "m9ide does not start the installed IDE" "$H/.local/bin/m9ide"
said="from a web server, with the defaults: $n entries in installed.txt, each there ($nf files, $nd folders checked); m9studio.conf names the data and projects folders; the examples copied; the command m9ide"
case $P in
linux-*)
  for f in "$H/.local/share/applications/m9studio.desktop" "$H/Desktop/m9studio.desktop"; do
    [ -f "$f" ] || fail "no $f" "$W/log1"
    if command -v desktop-file-validate > /dev/null; then desktop-file-validate "$f" > "$W/dv" 2>&1 || fail "$f is not valid" "$W/dv"; fi
    grep -qx "Exec=\"$I/launch.sh\"" "$f" || fail "$f does not start launch.sh" "$f"
    file "$(sed -n 's/^Icon=//p' "$f")" | grep -q 'PNG image' || fail "$f: its icon is no PNG" "$f"
  done
  printf 'until folders: data %s, projects %s\n' "$DATA" "$PROJ" > "$W/ide.steps"
  ( export HOME=$H M9IDE_TALK=1; unset M9C M9LIBRARY M9RUNTIME M9STUDIO_CONF; sh test/native.sh "$I/launch.sh" "$W/ide.steps" ) > "$W/ide.out" 2> "$W/ide.err" ||
    fail "the IDE, started from the desktop's launcher, did not say it read m9studio.conf" "$W/ide.err"
  ( export HOME=$H M9IDE_TALK=1; unset M9C M9LIBRARY M9RUNTIME M9STUDIO_CONF; sh test/native.sh "$H/.local/bin/m9ide" "$W/ide.steps" ) > "$W/m9ide.out" 2> "$W/m9ide.err" ||
    fail "the IDE, started with the command m9ide, did not say it read m9studio.conf" "$W/m9ide.err"
  said="$said; the menu entry and the desktop's launcher valid, and the IDE they and m9ide start read m9studio.conf" ;;
macos-*)
  APP="$H/Applications/M9 Studio.app"
  plutil -lint "$APP/Contents/Info.plist" > "$W/pl" 2>&1 || fail "the Info.plist of M9 Studio.app" "$W/pl"
  grep -q "$I/launch.sh" "$APP/Contents/MacOS/m9studio" || fail "M9 Studio.app does not start launch.sh"
  file "$APP/Contents/Resources/m9studio.icns" | grep -q icon || fail "M9 Studio.app has no icon"
  [ "$(readlink "$H/Desktop/M9 Studio")" = "$APP" ] || fail "the Desktop has no link to M9 Studio.app"
  [ "$(plutil -extract LSRequiresNativeExecution raw "$APP/Contents/Info.plist" 2> /dev/null)" = true ] ||
    fail "M9 Studio.app does not ask for native code" "$APP/Contents/Info.plist"
  # A script app may start under Rosetta, and then the compiler runs as
  # Intel code and stops.  The launcher, started as Intel code with the IDE
  # replaced by a call of cc, must reach cc as native code.
  if [ "$(uname -m)" = arm64 ] && arch -x86_64 /usr/bin/true 2> /dev/null; then
    sed "s|^exec '.*/Ide' \"\$@\"\$|exec /bin/sh -c 'cc --version'|" "$I/launch.sh" > "$W/launch-cc.sh"
    grep -q "^exec /bin/sh -c 'cc --version'" "$W/launch-cc.sh" || fail "the launcher's last line is not the IDE's" "$I/launch.sh"
    ( export HOME=$H; arch -x86_64 /bin/sh "$W/launch-cc.sh" ) > "$W/rosetta" 2>&1 ||
      fail "the launcher started under Rosetta runs the compiler as Intel code" "$W/rosetta"
    # control: the same without the launcher's first lines stops in xcrun
    ( export HOME=$H; arch -x86_64 /bin/sh -c 'cc --version' ) > "$W/rosetta0" 2>&1 &&
      fail "control: cc under Rosetta did not stop, so the check above is blind" "$W/rosetta0"
    said="$said; the launcher under Rosetta reached cc natively (the control without it stopped)"
  fi
  said="$said; M9 Studio.app valid, with its icon, the Desktop linked to it (not started: it would take the screen)" ;;
esac

# ---- again
snap "$H" "$W/mid1"
if plain "$H" "$W/bin/SetupCmd" --from "$U/good" > "$W/log1b" 2>&1; then fail "a second install over the first was not refused" "$W/log1b"; fi
grep -q "an installation is there already" "$W/log1b" || fail "the second install did not say why it was refused" "$W/log1b"
snap "$H" "$W/mid1b"; diff "$W/mid1" "$W/mid1b" > "$W/d1b" || fail "the refused second install changed the home" "$W/d1b"
said="$said; a second install refused, nothing changed"

# ---- removed, the data folder kept
echo mine > "$I/mine.txt"
set +e; plain "$H" "$I/UninstallCmd" > "$W/un1" 2>&1; rc=$?; set -e
[ $rc = 3 ] || fail "the uninstaller, with a file of the user's in the installation folder, exited $rc, not 3" "$W/un1"
grep -q "kept $I: the installer did not put there mine.txt" "$W/un1" || fail "the uninstaller did not name the file it kept" "$W/un1"
[ -d "$DATA" ] || fail "the uninstaller removed the data folder, which it was not asked to" "$W/un1"
[ ! -e "$LIST" ] && [ ! -e "$DATA/release" ] || fail "the uninstaller left the installer's list or receipts in the data folder: installing again is refused" "$W/un1"
[ -f "$PROJ/examples/Mean.form" ] || fail "the uninstaller removed the projects folder" "$W/un1"
snap "$H" "$W/after1"
same "$W/before1" "$W/after1" "$H" "$PROJ" "$DATA" "$I/mine.txt" > "$W/s1" || fail "after the uninstall the home is not as it was" "$W/s1"
said="$said; the uninstaller kept and named a file of the user's, took back the installer's list and receipts, and left the home as it was but for the projects, the data folder and that file"

# ---- again, after the uninstall, with m9c off PATH: found in a folder a
# package puts it in (M9SETUP_SEARCH stands for Homebrew's, /usr/bin and
# the others), as a program started from the desktop finds it; the
# launcher's PATH holds that folder.  PATH has only the tools SetupCmd runs.
mkdir -p "$W/m9bin" "$W/tools"; ln -s "$M9C" "$W/m9bin/m9c"
for t in chmod gio; do c=$(command -v $t) && ln -s "$c" "$W/tools/$t" || :; done
( export HOME=$H PATH=$W/tools M9SETUP_SEARCH=$W/m9bin; unset M9C XDG_DATA_HOME XDG_CONFIG_HOME; "$W/bin/SetupCmd" --from "$U/good" ) > "$W/log1c" 2>&1 ||
  fail "installing again after the uninstall, m9c off PATH" "$W/log1c"
grep -q "m9c [0-9.]*: $W/m9bin/m9c" "$W/log1c" || fail "SetupCmd did not find m9c in the folder a package puts it in" "$W/log1c"
grep -q "^PATH='.*$W/m9bin" "$I/launch.sh" || fail "the launcher's PATH has not m9c's folder" "$I/launch.sh"
set +e; plain "$H" "$I/UninstallCmd" > "$W/un1c" 2>&1; rc=$?; set -e
[ $rc = 0 ] || [ $rc = 3 ] || fail "the second uninstall exited $rc" "$W/un1c"
said="$said; installed again after it, m9c found off PATH in a package's folder and put in the launcher's PATH"

# ---- all: the folders given, from a folder, no icons, the data removed;
# the data folder there before, so the list is all that says to remove it
H=$W/home2; mkdir -p "$H/Desktop" "$H/Documents" "$H/b/data"; snap "$H" "$W/before2"
plain "$H" "$W/bin/SetupCmd" --from "$W/good" --install "$H/a/inst" --data "$H/b/data" --projects "$H/c/proj" --no-desktop --no-menu \
  --bin "$H/d/bin" --designer > "$W/log2" 2>&1 || fail "SetupCmd with the folders given" "$W/log2"
[ -z "$(ls "$H/Desktop")" ] || fail "--no-desktop put something on the desktop" "$W/log2"
# --designer: m9studio and m9serve built with m9c, listed; the command m9studio runs the designer's script
for t in m9studio m9serve; do
  grep -qx "file	$H/a/inst/$VERSION/build/tools/$t" "$H/b/data/installed.txt" && [ -x "$H/a/inst/$VERSION/build/tools/$t" ] ||
    fail "--designer: no $t built and listed" "$W/log2"
done
[ -x "$H/d/bin/m9ide" ] && [ -x "$H/d/bin/m9studio" ] || fail "--bin: no m9ide and m9studio in it" "$W/log2"
set +e; plain "$H" "$H/d/bin/m9studio" > "$W/m9studio.out" 2>&1; rc=$?; set -e
[ $rc = 2 ] && grep -q "usage: m9studio.sh" "$W/m9studio.out" || fail "the command m9studio does not run the designer's script" "$W/m9studio.out"
# the list as installers wrote it until 2026-12-31, DC1 for the tab: the
# uninstaller reads it all the same (Record.Sep)
tr '\t' '\021' < "$H/b/data/installed.txt" > "$W/old.txt" && cp "$W/old.txt" "$H/b/data/installed.txt"
plain "$H" "$H/a/inst/UninstallCmd" --remove-data > "$W/un2" 2>&1 || fail "the uninstaller with --remove-data" "$W/un2"
[ -f "$H/c/proj/examples/Mean.form" ] || fail "the uninstaller with --remove-data removed the projects folder" "$W/un2"
[ -d "$H/b/data" ] || fail "--remove-data removed a data folder that was there before" "$W/un2"
[ -z "$(ls "$H/b/data")" ] || fail "--remove-data left the data folder's files" "$W/un2"
snap "$H" "$W/after2"
same "$W/before2" "$W/after2" "$H" "$H/c/proj" > "$W/s2" || fail "after the uninstall with --remove-data the home is not as it was" "$W/s2"
said="$said; with the folders given, from a folder, --bin and --designer (m9studio and m9serve built, the command m9studio), its list in the old form: --remove-data left the home as it was but for the projects"

# ---- no icon (macOS, where the installer copies it into M9 Studio.app):
# a release whose Studio has no ide/icon/m9studio.icns installs all the
# same, and says so
case $P in
macos-*)
  mkdir "$W/noicon"
  python3 -I - "$A" "$W/noicon/$(basename "$A")" << 'PY' || fail "a copy of the Studio without its icon"
import sys, tarfile
with tarfile.open(sys.argv[1]) as a, tarfile.open(sys.argv[2], "w:gz") as b:
    for m in a.getmembers():
        if m.name.endswith("/ide/icon/m9studio.icns"): continue
        b.addfile(m, a.extractfile(m) if m.isfile() else None)
PY
  ( cd "$W/noicon" && shasum -a 256 m9studio-* > SHA256SUMS )
  H=$W/home5; mkdir -p "$H/Desktop" "$H/Documents"
  # and an Applications folder the user may not write: the apps go in ~/Applications
  mkdir "$W/sysapps"; chmod 555 "$W/sysapps"
  ( export M9SETUP_APPS=$W/sysapps; plain "$H" "$W/bin/SetupCmd" --from "$W/noicon" ) > "$W/log5" 2>&1 || fail "a release without the icon was not installed" "$W/log5"
  grep -q "this release has no icon" "$W/log5" || fail "the install without the icon did not say so" "$W/log5"
  [ -f "$H/Applications/M9 Studio.app/Contents/MacOS/m9studio" ] || fail "without the icon there is no M9 Studio.app" "$W/log5"
  [ -z "$(ls "$W/sysapps")" ] && grep -q "is not yours to write: the apps go in your own Applications folder" "$W/log5" ||
    fail "with an Applications folder it may not write, the apps did not go in ~/Applications, saying so" "$W/log5"
  plain "$H" "$H/Library/M9Studio/UninstallCmd" > "$W/un5" 2>&1 || fail "the uninstall of the install without the icon" "$W/un5"
  said="$said; a release without the icon installed, M9 Studio.app without it, in ~/Applications as the Applications folder given was not writable" ;;
esac

# ---- refused
H=$W/home3; mkdir -p "$H/Desktop" "$H/Documents"; snap "$H" "$W/before3"
if plain "$H" "$W/bin/SetupCmd" --from "$U/bad" > "$W/log3" 2>&1; then fail "a changed ready-built Studio was installed" "$W/log3"; fi
grep -q "is not what SHA256SUMS states: refused" "$W/log3" || fail "the changed Studio was not refused for its SHA-256" "$W/log3"
snap "$H" "$W/after3"; diff "$W/before3" "$W/after3" > "$W/d3" || fail "a refused install wrote something" "$W/d3"

# ---- no m9c
H=$W/home4; mkdir -p "$H/Desktop" "$H/Documents" "$W/nobin"; snap "$H" "$W/before4"
if ( export HOME=$H PATH=$W/nobin M9SETUP_SEARCH=$W/nobin; unset M9C; "$W/bin/SetupCmd" --from "$W/good" ) > "$W/log4" 2>&1; then fail "it installed with no m9c" "$W/log4"; fi
grep -q "there is no m9c" "$W/log4" || fail "with no m9c it did not say so" "$W/log4"
case $P in macos-*) grep -q "brew tap atverm/m9 && brew install m9" "$W/log4" || fail "with no m9c on a Mac it did not say how Homebrew installs it" "$W/log4" ;; esac
snap "$H" "$W/after4"; diff "$W/before4" "$W/after4" > "$W/d4" || fail "with no m9c something was written" "$W/d4"

echo "setup: SetupCmd and UninstallCmd $from; $said; a changed Studio refused and with no m9c refused, nothing written (masked: ~/.config/ibus, ~/.local/share/gvfs-metadata, ~/.cache, the desktop's own)"
