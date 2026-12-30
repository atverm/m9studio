#!/bin/sh
# install.sh installs M9 Studio from a release (docs/install-plan.md, 1):
#
#   curl -fsSL https://raw.githubusercontent.com/atverm/m9studio/main/install.sh | sh
#
# It says each step before it takes it:
#   1. m9c: the one M9C names, else m9c on PATH, at least M9C_NEEDS.  When
#      there is none it says how to install it and stops.
#   2. the release's files: SHA256SUMS first, then the source tarball and
#      this system's desktop libraries, each held to the SHA-256 it
#      states.  One that differs is refused, and nothing is installed.
#   3. the sources into PREFIX/VERSION and the libraries into its lib/
#      (with --from-source the libraries are built here instead, which
#      needs Free Pascal and Lazarus); PREFIX/current points to it, and
#      PREFIX/VERSION/release keeps the files as fetched.  It deletes
#      nothing: a refused download stays in a folder of mktemp's.
#   4. the Studio compiles its own tools with m9c (the designer, m9form,
#      m9serve), builds the Draw test as a trial, and builds the native
#      IDE (ide.sh) from the release's libraries.
#   5. the commands m9ide (the IDE) and m9studio (the designer in a
#      browser) in BIN, each with the m9c it was installed with (asked
#      first; --yes says yes).
#   6. the IDE, started where there is a desktop: on a Mac, and on Linux
#      when DISPLAY or WAYLAND_DISPLAY says there is one.
#
# Options: --from-source, --prefix DIR (~/.m9studio), --bin DIR
# (~/.local/bin), --yes, --force (a version that is there already is
# moved aside, never deleted), --no-start (the IDE is built, not started).  M9STUDIO_FROM names where the release's
# files are, an address or a folder; else the latest release on GitHub.
set -e
M9C_NEEDS=0.34.0
FROM=${M9STUDIO_FROM:-https://github.com/atverm/m9studio/releases/latest/download}
PREFIX=$HOME/.m9studio; BIN=$HOME/.local/bin; SOURCE=; YES=; FORCE=; START=yes
while [ $# -gt 0 ]; do
  case $1 in
  --from-source) SOURCE=yes ;;
  --prefix) PREFIX=$2; shift ;;
  --bin) BIN=$2; shift ;;
  --yes) YES=yes ;;
  --force) FORCE=yes ;;
  --no-start) START= ;;
  *) echo "usage: install.sh [--from-source] [--prefix DIR] [--bin DIR] [--yes] [--force] [--no-start]"; exit 2 ;;
  esac
  shift
done
say () { echo "install: $*"; }
die () { echo "install: $*" >&2; exit 1; }
step () { echo; echo "install: -- $*"; }

case $(uname -s) in Darwin) OS=macos ;; Linux) OS=linux ;; *) die "this script is for Linux and macOS; on Windows, install.ps1" ;; esac
case $(uname -m) in x86_64|amd64) ARCH=x86_64 ;; arm64|aarch64) ARCH=arm64 ;; *) ARCH=$(uname -m) ;; esac
P=$OS-$ARCH

# ---- 1. m9c
step "1. m9c, at least $M9C_NEEDS"
M9C=${M9C:-$(command -v m9c || true)}
if [ -z "$M9C" ] || ! "$M9C" --version > /dev/null 2>&1; then
  say "there is no m9c: M9C names none, and none is on PATH.  Install it first:"
  case $OS in
  macos) say "  the Homebrew formula of m9c's release, or"
         say "  its source tarball and ./build.sh, which needs gcc only" ;;
  linux) say "  the package of m9c's release for your distribution (deb, rpm), or"
         say "  its source tarball and ./build.sh, which needs gcc only" ;;
  esac
  die "then run this again (or name it: M9C=/path/to/m9c)"
fi
HAS=$("$M9C" --version | sed -n 's/^m9c \([0-9][0-9.]*\).*/\1/p' | head -1)
older () {       # older A B: version A comes before B
  [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -t. -k1,1n -k2,2n -k3,3n | head -1)" = "$1" ]
}
[ -n "$HAS" ] || die "$M9C does not say its version"
! older "$HAS" "$M9C_NEEDS" || die "$M9C is m9c $HAS; the Studio needs $M9C_NEEDS or later"
# its library must hold what the Studio imports: Sqlite came after 0.32.0,
# PlotSpec's error bars and fonts in 0.34.0
L=${M9LIBRARY:-}; L=${L%%:*}
if [ -z "$L" ]; then
  _b=$(cd "$(dirname "$("$M9C" --version > /dev/null && command -v "$M9C")")" && pwd -P)
  for _d in "$_b/../corpus" "$_b/../lib/m9" "$_b/../share/m9/lib"; do [ -f "$_d/Io.m9" ] && { L=$_d; break; }; done
fi
[ -n "$L" ] || die "m9c's library is not beside $M9C: name it, M9LIBRARY=/path/to/lib/m9"
for _m in Sqlite HttpServer Tcp Json Png PlotSpec; do
  [ -f "$L/$_m.m9" ] || die "m9c $HAS has no module $_m in its library ($L): the Studio needs an m9c that has (0.34 or later)"
done
say "$M9C, m9c $HAS, its library in $L"

# ---- 2. the release's files
step "2. the release's files, from $FROM"
T=$(mktemp -d)                   # the downloads; they go with the version, as its receipt
get () {         # get NAME: from FROM into T
  case $FROM in
  http://*|https://*)
    if command -v curl > /dev/null; then curl -fsSL -o "$T/$1" "$FROM/$1"
    elif command -v wget > /dev/null; then wget -q -O "$T/$1" "$FROM/$1"
    else die "neither curl nor wget is here"; fi ;;
  *) cp "$FROM/$1" "$T/$1" ;;
  esac || die "$1 cannot be fetched from $FROM"
}
sha () { if command -v sha256sum > /dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }
held () {        # held NAME: its SHA-256 is the one SHA256SUMS states
  _w=$(awk -v f="$1" '$2 == f || $2 == "*" f { print $1 }' "$T/SHA256SUMS")
  [ -n "$_w" ] || die "SHA256SUMS states nothing for $1: nothing was installed"
  [ "$(sha "$T/$1")" = "$_w" ] || die "$1 is not what SHA256SUMS states: refused, and nothing was installed"
  say "$1: SHA-256 as stated"
}
get SHA256SUMS
VERSION=$(sed -n 's/.* \**m9studio-\([0-9][0-9.]*\)\.tar\.gz$/\1/p' "$T/SHA256SUMS" | head -1)
[ -n "$VERSION" ] || die "SHA256SUMS names no source tarball"
say "M9 Studio $VERSION"
SRC=m9studio-$VERSION.tar.gz; LIB=m9studio-lib-$P-$VERSION.tar.gz
get "$SRC"; held "$SRC"
if [ -z "$SOURCE" ]; then
  awk '{ print $2 }' "$T/SHA256SUMS" | grep -qx "\**$LIB" ||
    die "the release has no desktop libraries for $P: --from-source builds them here (Free Pascal and Lazarus)"
  get "$LIB"; held "$LIB"
fi

# ---- 3. into PREFIX/VERSION
D=$PREFIX/$VERSION
step "3. into $D"
mkdir -p "$PREFIX"
if [ -e "$D" ]; then
  [ -n "$FORCE" ] || die "$D is there already: --force moves it aside and installs again"
  n=1; while [ -e "$D.old$n" ]; do n=$((n+1)); done
  mv "$D" "$D.old$n"; say "the one that was there is now $D.old$n"
fi
tar -C "$T" -xzf "$T/$SRC"
[ -f "$T/m9studio-$VERSION/m9env.sh" ] || die "$SRC holds no Studio"
if [ -z "$SOURCE" ]; then
  tar -C "$T/m9studio-$VERSION" -xzf "$T/$LIB"
  say "the desktop libraries: $(ls "$T/m9studio-$VERSION/lib/$P" | tr '\n' ' ')"
fi
mv "$T/m9studio-$VERSION" "$D"
mkdir "$D/release"; mv "$T"/SHA256SUMS "$T"/m9studio-*.tar.gz "$D/release/"
say "the release's files, as fetched: $D/release"
ln -sfn "$VERSION" "$PREFIX/current"
say "$PREFIX/current is $VERSION"

# ---- 4. the Studio compiles itself
step "4. the Studio's tools, with m9c"
export M9C
cd "$D"
. ./m9env.sh
if [ -n "$SOURCE" ]; then
  say "the desktop libraries, with Free Pascal"
  M9STUDIO_FROM_SOURCE=1 sh build-native.sh test/Draw.m9 > build-libs.log 2>&1 || die "the libraries could not be built: $D/build-libs.log"
fi
mkdir -p build/tools
for t in m9studio m9form m9serve; do
  mkdir -p "build/tools/$t.d"
  ( cd "build/tools/$t.d" && "$M9C" -I "$D/src" --make --dev -o "$t" "$D/tools/$t.m9" > log 2>&1 ) ||
    die "$t did not build: $D/build/tools/$t.d/log"
  mv "build/tools/$t.d/$t" "build/tools/$t"
  say "$t"
done
FPC=false sh build-native.sh test/Draw.m9 > build-draw.log 2>&1 || die "the Draw test did not build: $D/build-draw.log"
say "the Draw test builds: $D/build/native/Draw"
FPC=false sh build-native.sh ide/Ide.project > build-ide.log 2>&1 || die "the IDE did not build: $D/build-ide.log"
say "the IDE builds: $D/build/native/Ide"

# ---- 5. the commands
step "5. the commands m9ide and m9studio in $BIN"
M9C=$(cd "$(dirname "$M9C")" && pwd -P)/$(basename "$M9C")
if [ -z "$YES" ]; then
  if [ -r /dev/tty ] && printf 'install: put m9ide and m9studio in %s? [y/N] ' "$BIN" > /dev/tty && read -r a < /dev/tty; then :
  else a=; fi
  case $a in y|Y|yes) YES=yes ;; esac
fi
if [ -n "$YES" ]; then
  mkdir -p "$BIN"
  for c in m9ide:ide.sh m9studio:m9studio.sh; do
    printf '#!/bin/sh\n# M9 Studio, as install.sh put it here, with the m9c it was installed with\nM9C=${M9C:-%s}; export M9C\nexec sh "%s/current/%s" "$@"\n' \
      "$M9C" "$PREFIX" "${c#*:}" > "$BIN/${c%%:*}"
    chmod +x "$BIN/${c%%:*}"
    say "$BIN/${c%%:*}"
  done
  case ":$PATH:" in *":$BIN:"*) ;; *) say "$BIN is not on your PATH: add it, or run $BIN/m9ide" ;; esac
  IDE="$BIN/m9ide"
else
  say "none; the IDE is $PREFIX/current/ide.sh, with M9C=$M9C"
  IDE="$PREFIX/current/ide.sh"
fi

# ---- 6. the IDE
step "6. the IDE"
desk=
[ "$OS" = macos ] && desk=yes
[ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] || desk=yes
if [ -n "$START" ] && [ -n "$desk" ]; then
  ( cd "$HOME" && M9C=$M9C nohup sh "$IDE" > "$PREFIX/ide.log" 2>&1 & echo $! > "$PREFIX/ide.pid" )
  say "started (its output in $PREFIX/ide.log)"
elif [ -z "$START" ]; then
  say "not started (--no-start): $IDE starts it"
else
  say "no desktop here: $IDE starts it where there is one"
fi
echo
say "M9 Studio $VERSION is installed: m9ide opens the IDE, m9studio NAME.form the designer in a browser"
