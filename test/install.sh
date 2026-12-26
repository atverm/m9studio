#!/bin/sh
# install.sh [DIR] holds install.sh to a release that tools/release.sh
# made, in DIR or build/release/VERSION, served by a web server of this
# run's own on 127.0.0.1 (docs/install-plan.md, the gate Install):
#   installed  install.sh, in a home of its own, puts the Studio in
#              PREFIX/VERSION with this system's libraries, points
#              PREFIX/current to it, builds the designer, m9form and
#              m9serve, and writes the command m9studio
#   draw       the installed Studio builds the Draw test with no Free
#              Pascal (FPC names `false'), and on Linux it prints
#              test/Draw.expect on a virtual display
#   ide        the native IDE is built, the command m9ide is there, and on
#              Linux it starts the IDE, whose window is seen (the
#              installer itself is run with --no-start)
#   refused    a release whose library tarball has one octet changed
#              is refused, and nothing is installed (the control)
#   no m9c     with no m9c it says how to install one, and installs nothing
# It needs python3 for the web server.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
VERSION=$(cat VERSION)
R=$(realpath "${1:-build/release/$VERSION}")
P=$(platform)
W=$(mktemp -d)
fail () { echo "install: FAIL: $1"; [ ! -f "${2:-}" ] || tail -20 "$2"; exit 1; }
[ -f "$R/m9studio-lib-$P-$VERSION.tar.gz" ] || fail "no libraries for $P in $R (tools/release.sh source lib sums)"
command -v python3 > /dev/null || { echo "install: skipped, no python3 for the web server"; exit 77; }

# the release, and a copy with one octet changed in this system's libraries
mkdir "$W/good" "$W/bad"
cp "$R"/* "$W/good/"; cp "$R"/* "$W/bad/"
printf 'x' | dd of="$W/bad/m9studio-lib-$P-$VERSION.tar.gz" bs=1 seek=100 conv=notrunc 2> /dev/null
python3 -I -u -m http.server 0 --bind 127.0.0.1 --directory "$W" > "$W/server" 2>&1 & SP=$!
trap 'kill $SP 2> /dev/null || :' EXIT          # W stays, in mktemp's folder
i=0; until PORT=$(sed -n 's/.*port \([0-9]*\).*/\1/p' "$W/server" | head -1) && [ -n "$PORT" ]; do
  i=$((i+1)); [ $i -lt 100 ] || fail "the web server did not start" "$W/server"; sleep 0.1
done
U=http://127.0.0.1:$PORT

# ---- installed
H=$W/home; mkdir "$H"
( HOME=$H M9STUDIO_FROM=$U/good sh install.sh --yes --no-start ) > "$W/log" 2>&1 || fail "install.sh" "$W/log"
D=$H/.m9studio/$VERSION
[ "$(readlink "$H/.m9studio/current")" = "$VERSION" ] || fail "~/.m9studio/current does not point to $VERSION" "$W/log"
[ -n "$(ls "$D/lib/$P" 2> /dev/null)" ] || fail "no libraries in $D/lib/$P" "$W/log"
for t in m9studio m9form m9serve; do [ -x "$D/build/tools/$t" ] || fail "no $t built" "$W/log"; done
[ -x "$H/.local/bin/m9studio" ] || fail "no command m9studio" "$W/log"
[ -x "$D/build/native/Ide" ] || fail "no IDE built" "$W/log"
[ -x "$H/.local/bin/m9ide" ] && grep -q "ide.sh" "$H/.local/bin/m9ide" || fail "no command m9ide" "$W/log"
# the receipt: the files as fetched, each the one SHA256SUMS states
for f in "m9studio-$VERSION.tar.gz" "m9studio-lib-$P-$VERSION.tar.gz"; do
  [ -f "$D/release/$f" ] || fail "the receipt has no $f" "$W/log"
  got=$(if command -v sha256sum > /dev/null; then sha256sum "$D/release/$f"; else shasum -a 256 "$D/release/$f"; fi | cut -d' ' -f1)
  grep -q "^$got  $f\$" "$D/release/SHA256SUMS" || fail "$f in the receipt is not what SHA256SUMS states" "$W/log"
done
grep -q "SHA-256 as stated" "$W/log" || fail "install.sh did not say it checked the files" "$W/log"
said="installed $VERSION for $P from a web server, its files as SHA256SUMS states; the designer, m9form, m9serve and the command built"

# ---- draw
( cd "$D" && FPC=false sh build-native.sh test/Draw.m9 ) > "$W/b" 2>&1 || fail "Draw does not build in the installed Studio" "$W/b"
case $P in
linux-*)
  ( cd "$D" && sh test/native.sh build/native/Draw test/Draw.steps ) > "$W/out" 2> "$W/err" || fail "Draw" "$W/err"
  grep -v '^build' "$W/out" | diff "$D/test/Draw.expect" - > "$W/d" || fail "Draw: not what Draw.expect says" "$W/d"
  said="$said; Draw built there without Free Pascal and ran as Draw.expect says"
  # the IDE, as the installer starts it: the command m9ide, its window seen
  printf 'wait 1\n' > "$W/ide.steps"
  ( HOME=$H; unset M9C M9LIBRARY M9RUNTIME; sh test/native.sh "$H/.local/bin/m9ide" "$W/ide.steps" ) > "$W/ide.out" 2> "$W/ide.err" ||
    fail "the installed IDE, started by m9ide, shows no window" "$W/ide.err"
  said="$said; m9ide started the IDE and its window was seen" ;;
*) said="$said; Draw built there without Free Pascal" ;;
esac

# ---- refused
H2=$W/home2; mkdir "$H2"
if ( HOME=$H2 M9STUDIO_FROM=$U/bad sh install.sh --yes --no-start ) > "$W/log2" 2>&1; then fail "a changed library tarball was installed" "$W/log2"; fi
grep -q "is not what SHA256SUMS states: refused" "$W/log2" || fail "the changed tarball was not refused for its SHA-256" "$W/log2"
[ ! -e "$H2/.m9studio/$VERSION" ] && [ ! -e "$H2/.m9studio/current" ] && [ ! -e "$H2/.local/bin/m9studio" ] ||
  fail "something was installed from a refused release" "$W/log2"

# ---- no m9c
H3=$W/home3; mkdir "$H3" "$W/nobin"
for t in sh sed awk cat mkdir mktemp uname sort head cut grep tar gzip curl wget; do
  f=$(command -v $t || true); [ -z "$f" ] || ln -s "$f" "$W/nobin/$t"
done
if ( HOME=$H3 PATH=$W/nobin M9C= M9STUDIO_FROM=$U/good sh install.sh --yes --no-start ) > "$W/log3" 2>&1; then fail "it installed with no m9c" "$W/log3"; fi
grep -q "there is no m9c" "$W/log3" || fail "with no m9c it did not say so" "$W/log3"
[ ! -e "$H3/.m9studio" ] || fail "something was installed with no m9c" "$W/log3"

echo "install: $said; a changed library tarball refused, nothing installed; with no m9c it said how, nothing installed"
echo "install: ok"
