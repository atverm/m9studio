#!/bin/sh
# install.sh [DIR] holds install.sh, the small script, to a release that
# tools/release.sh made, in DIR or build/release/VERSION (SHA256SUMS, this
# system's installer and ready-built Studio), served by a web server of
# this run's own on 127.0.0.1.  SetupCmd itself is held by test/setup.sh;
# this holds what the script adds, each in a home of its own:
#   installed  from the web server, the defaults: the script picks this
#              system's installer from SHA256SUMS, holds it to its SHA-256,
#              unpacks it (on a Mac mounts its disk image) and runs its
#              SetupCmd: installed.txt in the data folder, the command m9ide
#              in ~/.local/bin, the map files, and Mean built from the
#              projects folder with no Free Pascal; a Studio of the earlier scripts in
#              ~/.m9studio is named and left as it is; the uninstaller then
#              takes back all but the projects and the data folder
#   options    from a folder, every option given to SetupCmd: --install,
#              --data, --projects, --bin, --designer, --no-desktop,
#              --no-menu; the Studio, the list, the projects, m9ide and
#              m9studio where they were named, nothing on the desktop
#   refused    a release whose installer has one octet changed: refused,
#              and nothing is written in the home (the control)
#   no m9c     the installer's refusal comes through, nothing is written
#   usage      an option the script does not know: refused, with the usage
# It needs python3 for the web server.
set -e
# On a Mac the apps go in /Applications: the tests keep them in their own home
M9SETUP_APPS='~/Applications'; export M9SETUP_APPS
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
M9C=$(realpath "$M9C"); export M9C
VERSION=$(cat VERSION)
R=$(realpath "${1:-build/release/$VERSION}")
P=$(platform)
W=$(mktemp -d); SP=
trap '[ -z "$SP" ] || kill $SP 2> /dev/null || :; rm -rf "$W"' EXIT
fail () { echo "install: FAIL: $1"; [ ! -f "${2:-}" ] || tail -20 "$2"; exit 1; }
case $P in windows-*) echo "install: skipped: on Windows, test/installwin.sh"; exit 77 ;; esac
case $P in macos-*) K=$R/m9studio-setup-$P-$VERSION.dmg ;; *) K=$R/m9studio-setup-$P-$VERSION.tar.gz ;; esac
[ -f "$K" ] || fail "no installer for $P in $R (tools/release.sh setup sums)"
command -v python3 > /dev/null || { echo "install: skipped, no python3 for the web server"; exit 77; }

# the release, and a copy with one octet changed in this system's installer
mkdir "$W/good" "$W/bad"
cp "$R"/* "$W/good/"; cp "$R"/* "$W/bad/"
printf 'x' | dd of="$W/bad/$(basename "$K")" bs=1 seek=1000 conv=notrunc 2> /dev/null
python3 -I -u -m http.server 0 --bind 127.0.0.1 --directory "$W" > "$W/server" 2>&1 & SP=$!
i=0; until PORT=$(sed -n 's/.*port \([0-9]*\).*/\1/p' "$W/server" | head -1) && [ -n "$PORT" ]; do
  i=$((i+1)); [ $i -lt 100 ] || fail "the web server did not start" "$W/server"; sleep 0.1
done
U=http://127.0.0.1:$PORT

snap () { ( cd "$1" && find . -print | sort ) > "$2"; }
case $P in
macos-*) inst () { echo "$1/Library/M9Studio"; }; data () { echo "$1/Library/Application Support/M9Studio"; } ;;
*) inst () { echo "$1/.local/share/m9studio"; }; data () { echo "$1/.config/m9studio"; } ;;
esac
plain () { (export HOME=$1; shift; unset XDG_DATA_HOME XDG_CONFIG_HOME; "$@"); }

# ---- installed: the defaults, from the web server
H=$W/home1; mkdir -p "$H/Desktop" "$H/Documents" "$H/.config" "$H/.local/share" "$H/.m9studio/0.2.0"
echo old > "$H/.m9studio/0.2.0/mark"; snap "$H" "$W/before1"
plain "$H" env M9STUDIO_FROM="$U/good" sh install.sh > "$W/log1" 2>&1 || fail "install.sh with the defaults" "$W/log1"
grep -q "install: $(basename "$K"): SHA-256 as stated" "$W/log1" || fail "the script did not hold the installer to its SHA-256" "$W/log1"
grep -q "setup: M9 Studio $VERSION is installed" "$W/log1" || fail "the installer's SetupCmd did not install" "$W/log1"
[ -f "$(data "$H")/installed.txt" ] || fail "no installed.txt in the data folder" "$W/log1"
[ -x "$H/.local/bin/m9ide" ] || fail "no command m9ide in ~/.local/bin" "$W/log1"
grep -q "an M9 Studio of the earlier install scripts is in $H/.m9studio" "$W/log1" || fail "the Studio in ~/.m9studio was not named" "$W/log1"
[ "$(cat "$H/.m9studio/0.2.0/mark")" = old ] || fail "the Studio in ~/.m9studio was changed" "$W/log1"
# the installed Studio: the map files Curve's builds copy, and an example
# built from the projects folder with no Free Pascal
cmp -s "$(inst "$H")/$VERSION/build/mapdata/mapdata.pin" tools/mapdata.pin || fail "the installed Studio has not the map files of tools/mapdata.pin" "$W/log1"
( cd "$(inst "$H")/$VERSION" && FPC=false M9STUDIO_OUT=$W/mean sh build-native.sh "$H/Documents/M9Studio/examples/Mean.form" ) > "$W/mean.log" 2>&1 ||
  fail "Mean does not build from the projects folder with the installed Studio" "$W/mean.log"
# on a Mac the uninstaller's app is in the installation folder, not among the apps
case $P in macos-*)
  I=$(inst "$H")
  [ ! -e "$H/Applications/Uninstall M9 Studio.app" ] && plutil -lint "$I/Uninstall M9 Studio.app/Contents/Info.plist" > "$W/pl" 2>&1 &&
    grep -q "$I/uninstall/Uninstall" "$I/Uninstall M9 Studio.app/Contents/MacOS/uninstall" ||
    fail "Uninstall M9 Studio.app is not in the installation folder alone, starting the uninstaller" "$W/pl"
  said1=", the uninstaller's app in the installation folder, not among the apps" ;;
esac
set +e; plain "$H" "$(inst "$H")/UninstallCmd" > "$W/un1" 2>&1; rc=$?; set -e
[ $rc = 0 ] || fail "the uninstall after install.sh exited $rc" "$W/un1"
snap "$H" "$W/after1"
# masked, as test/setup.sh masks them: the desktop's own, never the
# installer's (GNOME's file attributes, which gio's trust sets; GTK's input
# method; caches)
python3 -I - "$W/before1" "$W/after1" "./Documents/M9Studio" "./$(data "$H" | sed "s|^$H/||")" ./.local/share/gvfs-metadata ./.config/ibus ./.cache << 'PY' > "$W/s1" || fail "after the uninstall the home is not as it was" "$W/s1"
import sys
b = set(open(sys.argv[1]).read().splitlines()); a = set(open(sys.argv[2]).read().splitlines()); keep = sys.argv[3:]
def allowed(p): return any(p == k or p.startswith(k + "/") or k.startswith(p + "/") for k in keep)
gone = sorted(b - a); left = sorted(l for l in a - b if not allowed(l))
for l in gone[:10]: print("gone:", l)
for l in left[:10]: print("left:", l)
sys.exit(1 if gone or left else 0)
PY
said="from a web server: this system's installer held to its SHA-256 and run, installed.txt and m9ide there, the map files, Mean built from the projects with no Free Pascal${said1:-}, ~/.m9studio named and left as it was, the uninstall left the home as it was but for the projects and the data folder (masked: ~/.local/share/gvfs-metadata, ~/.config/ibus, ~/.cache)"

# ---- options, from a folder
H=$W/home2; mkdir -p "$H/Desktop" "$H/Documents"
plain "$H" env M9STUDIO_FROM="$W/good" sh install.sh --install "$H/a/inst" --data "$H/b/data" --projects "$H/c/proj" \
  --bin "$H/d/bin" --designer --no-desktop --no-menu > "$W/log2" 2>&1 || fail "install.sh with every option" "$W/log2"
[ -d "$H/a/inst/$VERSION" ] && [ -f "$H/b/data/installed.txt" ] && [ -f "$H/c/proj/examples/Mean.form" ] ||
  fail "--install, --data or --projects not given to SetupCmd" "$W/log2"
[ -x "$H/d/bin/m9ide" ] && [ -x "$H/d/bin/m9studio" ] && [ -x "$H/a/inst/$VERSION/build/tools/m9serve" ] || fail "--bin or --designer not given to SetupCmd" "$W/log2"
[ -z "$(ls "$H/Desktop")" ] && [ ! -e "$H/.local/share/applications/m9studio.desktop" ] && [ ! -e "$H/Applications/M9 Studio.app" ] ||
  fail "--no-desktop or --no-menu not given to SetupCmd" "$W/log2"
said="$said; from a folder, every option given to SetupCmd: the folders, --bin, --designer, --no-desktop, --no-menu"

# ---- refused
H=$W/home3; mkdir -p "$H/Desktop" "$H/Documents"; snap "$H" "$W/before3"
if plain "$H" env M9STUDIO_FROM="$U/bad" sh install.sh > "$W/log3" 2>&1; then fail "a changed installer was run" "$W/log3"; fi
grep -q "is not what SHA256SUMS states: refused" "$W/log3" || fail "the changed installer was not refused for its SHA-256" "$W/log3"
snap "$H" "$W/after3"; diff "$W/before3" "$W/after3" > "$W/d3" || fail "a refused install wrote something" "$W/d3"

# ---- no m9c: the installer's refusal comes through
# PATH with a folder that holds an m9c put by a copy of it without m9c
# (links to the rest: /usr/bin may hold one); nothing in the folders
# packages use
H=$W/home4; mkdir -p "$H/Desktop" "$H/Documents" "$W/nobin"; snap "$H" "$W/before4"
k=0; NOM9=
for d in $(echo "$PATH" | tr ':' ' '); do
  if [ -e "$d/m9c" ]; then
    k=$((k+1)); mkdir "$W/shadow$k"
    for f in "$d"/*; do [ "${f##*/}" = m9c ] || ln -s "$f" "$W/shadow$k/" 2> /dev/null || :; done
    NOM9="$NOM9$W/shadow$k:"
  else NOM9="$NOM9$d:"; fi
done
if ( export HOME=$H PATH=${NOM9%:} M9SETUP_SEARCH=$W/nobin M9STUDIO_FROM="$W/good"; unset M9C; sh install.sh ) > "$W/log4" 2>&1; then fail "it installed with no m9c" "$W/log4"; fi
grep -q "setup: there is no m9c" "$W/log4" || fail "with no m9c the installer's reason did not come through" "$W/log4"
snap "$H" "$W/after4"; diff "$W/before4" "$W/after4" > "$W/d4" || fail "with no m9c something was written" "$W/d4"

# ---- usage
mkdir "$W/none"
if M9STUDIO_FROM=$W/none sh install.sh --prefix /x > "$W/log5" 2>&1; then fail "an option the script does not know was taken" "$W/log5"; fi
grep -q "usage: install.sh" "$W/log5" || fail "an unknown option did not show the usage" "$W/log5"

echo "install: $said; a changed installer refused and with no m9c refused, nothing written; an unknown option refused"
