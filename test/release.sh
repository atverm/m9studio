#!/bin/sh
# release.sh [DIR] holds a release that tools/release.sh made, in DIR or
# build/release/VERSION:
#   sums       every file is what SHA256SUMS says, and one octet changed
#              in a copy is found (the control)
#   glibc      no ELF file of a Linux archive asks for a glibc newer than
#              2.34, and a planted one asking for 2.43 is refused (the control)
#   built      the source tarball and this system's libraries, unpacked
#              alone, build the Draw test with no Free Pascal at all (FPC
#              names `false'), and it prints test/Draw.expect -- on Linux
#              on a virtual display; on a Mac it is built and not run
#   windows    the same for Windows under Wine, where MinGW and Wine are;
#              RELEASE_WINE=no builds it only (GitHub's Wine drags otherwise)
#   ide        this system's ready-built Studio, unpacked alone: the IDE,
#              ClaudeTools and m9form there and newer than their sources
#              (ide.sh does not build them again), and every library they
#              name found; on Linux the IDE, on a virtual display with no
#              Free Pascal, opens examples/Mean.form, checks and builds it
#   apps       this system's examples, unpacked alone: each program there
#              with every library it names found; on Linux Mean, GuiMean
#              and Notes, played with test/NAME.steps, print test/NAME.expect
#   web        the pages, unpacked alone: Mean, GuiMean and Notes in
#              Chromium print the same (where node and Playwright are), and
#              CurveServer of the apps serves Curve's page and refuses a
#              request without its token
# On a Mac the programs are not started: their windows would take the
# screen.  Windows' are held on win11 by test/winready.sh.  RELEASE_READY=no
# holds none of them, and says so.
# What a release brings is what an installed Studio has: this is install
# step 3 of docs/install-plan.md without the downloads.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
VERSION=$(cat VERSION)
R=$(realpath "${1:-build/release/$VERSION}")
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fail () { echo "release: FAIL: $1"; [ ! -f "${2:-}" ] || tail -20 "$2"; exit 1; }
sums () { if command -v sha256sum > /dev/null; then sha256sum -c --quiet SHA256SUMS; else shasum -a 256 -c --quiet SHA256SUMS; fi; }

# ---- sums ----
[ -f "$R/SHA256SUMS" ] || fail "no SHA256SUMS in $R"
( cd "$R" && sums ) > "$W/sums" 2>&1 || fail "a file is not what SHA256SUMS says" "$W/sums"
n=$(wc -l < "$R/SHA256SUMS" | tr -d ' ')
cp -R "$R" "$W/bad"
f=$(awk 'NR == 1 { print $2 }' "$R/SHA256SUMS")
printf 'x' | dd of="$W/bad/$f" bs=1 seek=100 conv=notrunc 2> /dev/null
! ( cd "$W/bad" && sums ) > /dev/null 2>&1 || fail "one octet changed in $f is not found"

# ---- glibc ----
# no program or library of a Linux archive asks for a glibc newer than
# 2.34 (Rocky Linux 9's, which tools/linux/release.sh builds on): the
# release runs on Debian 12, Ubuntu 22.04, RHEL 9 and later.  The names
# are read from the ELF files' strings, GLIBC_2.N each ended by a zero
# octet.  The control: a planted ELF file asking for 2.43 is refused.
GLIBC_MAX=2.34
glibc () {       # glibc ARCHIVE...: each ELF file's highest, the files over the ceiling
  python3 -I - "$GLIBC_MAX" "$@" << 'PY'
import re, sys, tarfile
top = tuple(int(x) for x in sys.argv[1].split("."))
bad = 0
for a in sys.argv[2:]:
    elves = 0; most = (0, 0)
    t = tarfile.open(a)
    for m in t.getmembers():
        if not m.isfile(): continue
        b = t.extractfile(m).read()
        if b[:4] != b"\x7fELF": continue
        elves += 1
        vs = [tuple(int(x) for x in v.split(b".")) for v in re.findall(rb"GLIBC_(2\.[0-9]+(?:\.[0-9]+)?)\x00", b)]
        if not vs: continue
        v = max(vs); most = max(most, v)
        if v > top: print("%s: %s asks for glibc %s" % (a.rsplit("/", 1)[-1], m.name, ".".join(map(str, v)))); bad += 1
    if elves == 0: print("%s: no ELF file in it" % a.rsplit("/", 1)[-1]); bad += 1
    print("%s: %d ELF files, glibc %s at most" % (a.rsplit("/", 1)[-1], elves, ".".join(map(str, most))))
sys.exit(1 if bad else 0)
PY
}
mkdir "$W/elf"; printf '\177ELF....GLIBC_2.17\000GLIBC_2.43\000' > "$W/elf/planted"
tar -C "$W/elf" -czf "$W/elf.tar.gz" planted
! glibc "$W/elf.tar.gz" > "$W/g" 2>&1 || fail "the glibc check passed a file asking for 2.43" "$W/g"
grep -q 'planted asks for glibc 2.43' "$W/g" || fail "the glibc check did not name the planted file" "$W/g"
set -- "$R"/m9studio-lib-linux-*.tar.gz "$R"/m9studio-ide-linux-*.tar.gz "$R"/m9studio-apps-linux-*.tar.gz "$R"/m9studio-setup-linux-*.tar.gz
L=; for a in "$@"; do [ ! -f "$a" ] || L="$L $a"; done
if [ -n "$L" ]; then
  # shellcheck disable=SC2086 (release file names have no blanks)
  glibc $L > "$W/g" 2>&1 || fail "a Linux file asks for a glibc newer than $GLIBC_MAX" "$W/g"
  glibcsaid="; no Linux file asks for glibc over $GLIBC_MAX ($(echo $L | wc -w | tr -d ' ') archives, $(awk '/ELF files/ { s += $2 } END { print s }' "$W/g") ELF files)"
fi

# ---- built from the release alone ----
P=$(platform)
[ -f "$R/m9studio-$VERSION.tar.gz" ] || fail "no source tarball"
[ -f "$R/m9studio-lib-$P-$VERSION.tar.gz" ] || fail "no libraries for $P"
tar -C "$W" -xzf "$R/m9studio-$VERSION.tar.gz"
T=$W/m9studio-$VERSION
# the map files are in it, as tools/mapdata.pin names them, and no ._ files
cmp -s "$T/build/mapdata/mapdata.pin" tools/mapdata.pin || fail "the source tarball has not the map files of tools/mapdata.pin"
for m in bluemarble.png lines.txt lines10.csv.gz mid.jpg; do [ -s "$T/build/mapdata/$m" ] || fail "the source tarball has no build/mapdata/$m"; done
# no macOS metadata in any tar.gz: no ._ files, no extended attributes
# (python reads the entries raw; the Mac's tar hides them)
python3 -I -c '
import sys, tarfile
for f in sys.argv[1:]:
    with tarfile.open(f) as t:
        for m in t.getmembers():
            if m.name.rsplit("/", 1)[-1].startswith("._") or any(k.startswith(("LIBARCHIVE.", "SCHILY.xattr")) for k in m.pax_headers):
                sys.exit("%s: macOS metadata: %s" % (f.rsplit("/", 1)[-1], m.name))
' "$R"/*.tar.gz > "$W/meta" 2>&1 || fail "an archive has macOS metadata" "$W/meta"
tar -C "$T" -xzf "$R/m9studio-lib-$P-$VERSION.tar.gz"
( cd "$T" && FPC=false sh build-native.sh test/Draw.m9 ) > "$W/b" 2>&1 || fail "Draw does not build from the release" "$W/b"
said="$n files as SHA256SUMS says, a changed one found${glibcsaid:-}; the map files in the source; Draw built for $P without Free Pascal"
case $P in
linux-*)
  ( cd "$T" && sh test/native.sh build/native/Draw test/Draw.steps ) > "$W/out" 2> "$W/err" || fail "Draw" "$W/err"
  grep -v '^build' "$W/out" | diff "$T/test/Draw.expect" - > "$W/d" || fail "Draw: not what Draw.expect says" "$W/d"
  said="$said, and it ran as Draw.expect says" ;;
esac

# ---- Windows ----
if [ -f "$R/m9studio-lib-windows-x86_64-$VERSION.tar.gz" ] && command -v x86_64-w64-mingw32-gcc > /dev/null &&
   { command -v wine64 > /dev/null || [ -x /usr/lib/wine/wine64 ]; }; then
  tar -C "$T" -xzf "$R/m9studio-lib-windows-x86_64-$VERSION.tar.gz"
  ( cd "$T" && FPC=false sh build-windows.sh test/Draw.m9 ) > "$W/bw" 2>&1 || fail "Draw for Windows does not build from the release" "$W/bw"
  if [ "${RELEASE_WINE:-}" = no ]; then
    said="$said; for Windows built, not run"         # Windows itself runs it: windows.yml
  else
    ( cd "$T" && sh test/native.sh build/windows/Draw/Draw.exe test/Draw.steps ) > "$W/outw" 2> "$W/errw" || fail "Draw under Wine" "$W/errw"
    grep -v '^build' "$W/outw" | diff "$T/test/Draw.expect" - > "$W/d" || fail "Draw under Wine: not what Draw.expect says" "$W/d"
    said="$said; for Windows the same, under Wine"
  fi
  WINEPREFIX=$T/build/wine wineserver -k 2> /dev/null || :      # so that its folder can go
fi
# ---- ready built ----
# GitHub's workflow (release.yml) makes none: RELEASE_READY=no says so
if [ "${RELEASE_READY:-}" = no ]; then echo "release $VERSION: $said; the ready-built files not held (RELEASE_READY=no)"; exit 0; fi
# found PROG...: every library each program names is there (ldd, otool)
found () {
  for _p in "$@"; do
    case $P in
    macos-*) for _l in $(otool -L "$_p" | awk 'NR > 1 { print $1 }'); do
               case $_l in @rpath/*|@executable_path/*) _l=$(dirname "$_p")/${_l#*/} ;; esac
               [ -e "$_l" ] || [ "${_l#/usr/lib/}" != "$_l" ] || [ "${_l#/System/}" != "$_l" ] || { echo "$_p: $_l is not there"; return 1; }
             done ;;
    *) ! ldd "$_p" | grep 'not found' | sed "s|^|$_p: |" | grep . || return 1 ;;
    esac
  done
}
I=$R/m9studio-ide-$P-$VERSION.tar.gz
[ -f "$I" ] || fail "no ready-built Studio for $P"
mkdir "$W/ide"; tar -C "$W/ide" -xzf "$I"; S=$W/ide/m9studio-$VERSION
for f in build/native/Ide build/native/ClaudeTools build/tools/m9form; do [ -x "$S/$f" ] || fail "the ready-built Studio has no $f"; done
[ -n "$(ls "$S/lib/$P" 2> /dev/null)" ] || fail "the ready-built Studio has no lib/$P"
newer=$(cd "$S" && find ide src native/m9gui.lpr native/m9first.pas -newer build/native/Ide -not -path '*/build/*' -type f)
[ -z "$newer" ] || fail "ide.sh would build the IDE again: newer than it, $(echo $newer | cut -c1-200)"
found "$S/build/native/Ide" "$S/build/native/ClaudeTools" "$S/build/tools/m9form" > "$W/f" 2>&1 || fail "a library of the ready-built Studio is missing" "$W/f"
said="$said; the ready-built Studio holds the IDE, ClaudeTools and m9form, newer than their sources, their libraries found"
case $P in
linux-*)
  mkdir "$W/mean"; cp examples/Mean.form examples/MeanForm.m9 examples/Sample.m9 "$W/mean/"
  printf 'until checked Mean.form\nuntil built Mean\n' > "$W/mean/ide.steps"
  printf '#!/bin/sh\nexec "%s/build/native/Ide" "%s/Mean.form"\n' "$S" "$W/mean" > "$W/mean/start"; chmod +x "$W/mean/start"
  ( cd "$W/mean" && FPC=false M9IDE_TALK=1 M9IDE_MAKE=build M9IDE_CLAUDE=$HERE/test/ide/claude M9STUDIO_BROWSER=none XDG_CACHE_HOME=$W/mean/cache \
      sh "$HERE/test/native.sh" "$W/mean/start" "$W/mean/ide.steps" ) > "$W/ide.out" 2> "$W/ide.err" || fail "the ready-built IDE on Mean.form" "$W/ide.err"
  grep -qx 'built Mean' "$W/ide.out" || fail "the ready-built IDE did not say: built Mean" "$W/ide.out"
  [ -x "$W/mean/build/native/Mean" ] || fail "the ready-built IDE said it built Mean, and there is no build/native/Mean"
  said="$said; it opened, checked and built Mean with no Free Pascal" ;;
esac

A=$R/m9studio-apps-$P-$VERSION.tar.gz
[ -f "$A" ] || fail "no examples built for $P"
mkdir "$W/apps"; tar -C "$W/apps" -xzf "$A"; E=$W/apps/m9studio-apps-$VERSION
for n in Notes Mean GuiMean Grid Curve Flock CurveServer; do [ -x "$E/$n/$n" ] || fail "the examples for $P have no $n/$n"; done
found "$E"/*/* > "$W/f" 2>&1 || fail "a library of the examples is missing" "$W/f"
said="$said; the examples Notes, Mean, GuiMean, Grid, Curve, Flock and CurveServer there, their libraries found"
case $P in
linux-*)
  for n in Mean GuiMean Notes; do
    sh test/native.sh "$E/$n/$n" "test/$n.steps" > "$W/$n.out" 2> "$W/$n.err" || fail "the example $n" "$W/$n.err"
    diff "test/$n.expect" "$W/$n.out" > "$W/d" || fail "the example $n: not what test/$n.expect says" "$W/d"
  done
  said="$said; Mean, GuiMean and Notes played as their .expect says" ;;
esac

B=$R/m9studio-web-$VERSION.tar.gz
[ -f "$B" ] || fail "no pages"
mkdir "$W/web"; tar -C "$W/web" -xzf "$B"; G=$W/web/m9studio-web-$VERSION
for n in Notes Mean GuiMean Curve Flock; do [ -f "$G/$n/index.html" ] && [ -f "$G/$n/$n.wasm" ] || fail "the pages have no $n"; done
said="$said; the pages Notes, Mean, GuiMean, Curve and Flock there"
if command -v node > /dev/null && [ -n "${PLAYWRIGHT:-}" ]; then
  for n in Mean GuiMean Notes; do
    node test/browser.mjs "$G/$n" "test/$n.steps" > "$W/$n.web" 2> "$W/$n.werr" || fail "the page $n" "$W/$n.werr"
    diff "test/$n.expect" "$W/$n.web" > "$W/d" || fail "the page $n: not what test/$n.expect says" "$W/d"
  done
  said="$said, Mean, GuiMean and Notes in Chromium as their .expect says"
fi
case $P in
linux-*)
  ( cd "$W" && M9SERVE_TOKEN=$(od -An -N24 -tx1 /dev/urandom | tr -d ' \n') exec "$E/CurveServer/CurveServer" "$G/Curve" ) > "$W/serve" 2>&1 & SP=$!
  i=0; until URL=$(sed -n 2p "$W/serve") && [ -n "$URL" ]; do
    i=$((i+1)); [ $i -lt 300 ] || { kill $SP; fail "CurveServer does not start" "$W/serve"; }; sleep 0.1
  done
  O=${URL%/#*}
  code=$(curl -s -o "$W/page" -w '%{http_code}' "$O/") || :
  ask=$(curl -s -o /dev/null -w '%{http_code}' -X POST --data-binary '{}' "$O/curve/ask") || :
  kill $SP 2> /dev/null || :
  [ "$code" = 200 ] && grep -q 'Curve.wasm\|gui.js' "$W/page" || fail "CurveServer did not serve Curve's page ($code)" "$W/page"
  [ "$ask" = 403 ] || fail "CurveServer answered a request without its token ($ask)"
  said="$said; CurveServer served Curve's page and refused a request without its token" ;;
esac
# ---- the installer (examples/Setup) ----
case $P in
macos-*)
  K=$R/m9studio-setup-$P-$VERSION.dmg
  [ -f "$K" ] || fail "no installer for $P"
  mkdir "$W/dmg"; hdiutil attach -quiet -nobrowse -readonly -mountpoint "$W/dmg" "$K" || fail "the installer's disk image does not open"
  S="$W/dmg/M9 Studio Setup.app/Contents/MacOS"; ok=yes
  for f in Setup SetupCmd UninstallCmd uninstall/Uninstall; do [ -x "$S/$f" ] || ok="no $f"; done
  plutil -lint "$W/dmg/M9 Studio Setup.app/Contents/Info.plist" > "$W/f" 2>&1 || ok="its Info.plist"
  [ "$ok" != yes ] || found "$S/Setup" "$S/uninstall/Uninstall" > "$W/f" 2>&1 || ok="a library"
  hdiutil detach -quiet "$W/dmg" || :
  [ "$ok" = yes ] || fail "the installer's M9 Studio Setup.app: $ok" "$W/f" ;;
*)
  K=$R/m9studio-setup-$P-$VERSION.tar.gz
  [ -f "$K" ] || fail "no installer for $P"
  mkdir "$W/setup"; tar -C "$W/setup" -xzf "$K"; S=$W/setup/m9studio-setup-$VERSION
  for f in Setup SetupCmd UninstallCmd uninstall/Uninstall; do [ -x "$S/$f" ] || fail "the installer for $P has no $f"; done
  found "$S/Setup" "$S/uninstall/Uninstall" > "$W/f" 2>&1 || fail "a library of the installer is missing" "$W/f" ;;
esac
said="$said; the installer: Setup, SetupCmd, UninstallCmd and the uninstaller's window, their libraries found"
X=$R/m9studio-setup-windows-x86_64-$VERSION.exe
if [ -f "$X" ]; then
  # the starter, then the installer's folder as a tar.gz, then M9SETUP1
  # and its length (examples/Setup/Unwrap.m9), read here as python reads it
  python3 -I - "$X" "$VERSION" << 'PY' > "$W/x" 2>&1 || fail "the installer for Windows is not as Unwrap reads it" "$W/x"
import io, sys, tarfile
b = open(sys.argv[1], "rb").read(); v = sys.argv[2]
assert b[:2] == b"MZ", "the starter is no Windows program"
# it opens no console: its PE header says the windows subsystem (2), not
# the console's (3) (build-windows.sh, M9WIN_WINDOWED=yes)
pe = int.from_bytes(b[0x3C:0x40], "little")
assert b[pe:pe + 4] == b"PE\0\0", "no PE header"
sub = int.from_bytes(b[pe + 24 + 68:pe + 24 + 70], "little")
assert sub == 2, "the starter opens a console (subsystem %d)" % sub
assert b[-24:-16] == b"M9SETUP1", "no trailer"
n = int(b[-16:]); assert 0 < n < len(b) - 24, "its length is wrong"
names = set(tarfile.open(fileobj=io.BytesIO(b[-24 - n:-24])).getnames())
for f in ["Setup.exe", "SetupCmd.exe", "UninstallCmd.exe", "uninstall/Uninstall.exe"]:
    assert "m9studio-setup-%s/%s" % (v, f) in names, "no " + f
PY
  said="$said; the installer for Windows, one file: the starter (no console), the folder with the four programs, its trailer"
fi
echo "release $VERSION: $said"
