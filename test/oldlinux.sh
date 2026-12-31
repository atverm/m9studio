#!/bin/sh
# oldlinux.sh [DIR] holds a release, in DIR or build/release/VERSION, on
# the oldest Linux systems it is for: test/release.sh and test/setup.sh run
# unchanged in a container of each of $OLDLINUX (by default Rocky Linux 9,
# Debian 12 and Ubuntu 22.04: glibc 2.34, 2.36 and 2.35), with only what a
# user there installs: GTK 3 (on Debian and Ubuntu with
# libharfbuzz-gobject0, which libm9gui names and libgtk-3-0 does not
# bring), libpq, SQLite, OpenSSL, c-blosc (Curve and
# Grid) and gcc from the system, and m9 0.34.0 (and for test/native.sh Xvfb, xdotool and the X
# headers its helpers are built with) -- the m9c of the release's build image
# (tools/linux/Containerfile), which runs on all of them.  So the
# ready-built IDE opens, checks and builds Mean there, the examples play
# as their .expect says, and the installer installs, starts the IDE,
# refuses and uninstalls as setup.sh holds.  It needs Docker and the
# release's Linux files of this machine's processor.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
VERSION=$(cat VERSION)
R=$(realpath "${1:-build/release/$VERSION}")
OLDLINUX=${OLDLINUX:-rockylinux:9 debian:12 ubuntu:22.04}
fail () { echo "oldlinux: FAIL: $1"; [ ! -f "${2:-}" ] || tail -30 "$2"; exit 1; }
T=${TMPDIR:-$HERE/build/tmp}; mkdir -p "$T"; W=$(mktemp -d "$T/oldlinux.XXXXXX")
trap 'rm -rf "$W"' EXIT

# m9 out of the build image, as its build left it (out/m9c, the runtime,
# the library), into a folder the containers see
K=$(cat tools/linux/Containerfile tools/lcl.sh native/lcl/gtk3.diff | sha256sum | cut -c1-12)
B=${M9STUDIO_IMAGE:-m9studio-build:rocky9-$K}
docker image inspect "$B" > /dev/null 2>&1 || fail "no build image $B: tools/linux/release.sh makes it"
docker run --rm "$B" sh -c 'cd /opt && tar -cf - m9-*' | tar -C "$W" -xf - || fail "m9 out of $B"
M9=$(cd "$W"/m9-* && pwd)

said=
for D in $OLDLINUX; do
  case $D in
  rockylinux:*|almalinux:*)
    I="RUN dnf -y install epel-release && dnf -y install xorg-x11-server-Xvfb xdotool gtk3 libpq sqlite-libs openssl python3 gcc make procps-ng findutils file diffutils which dejavu-sans-fonts libX11-devel libXtst-devel blosc libzstd && dnf clean all" ;;
  *)
    I="RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends xvfb xdotool libgtk-3-0 libharfbuzz-gobject0 libpq5 libsqlite3-0 libssl3 python3 gcc libc6-dev make procps file curl ca-certificates fonts-dejavu-core libx11-dev libxtst-dev libblosc1 libzstd1 && rm -rf /var/lib/apt/lists/*" ;;
  esac
  G=m9studio-oldlinux:$(echo "$D" | tr ':/' '--')
  printf 'FROM %s\n%s\n' "$D" "$I" | docker build -q -t "$G" - > "$W/build.log" 2>&1 || fail "the image of $D" "$W/build.log"
  glibc=$(docker run --rm "$G" sh -c 'ldd --version | head -1' | grep -o '[0-9.]*$')
  # as this user, the tree and the release seen where they are here
  docker run --rm -u "$(id -u):$(id -g)" -e HOME=/scratch/home -e TMPDIR=/scratch \
    -e M9C="$M9/out/m9c" -e LANG=C.UTF-8 -v "$HERE:$HERE" -v "$R:$R" -v "$M9:$M9" -v "$W:/scratch" -w "$HERE" "$G" \
    sh -c 'mkdir -p "$HOME" && sh test/release.sh "$1" && sh test/setup.sh "$1"' oldlinux "$R" > "$W/run.log" 2>&1 ||
    fail "$D (glibc $glibc)" "$W/run.log"
  grep -q '^release .*: ' "$W/run.log" || fail "$D: test/release.sh did not say what it held" "$W/run.log"
  echo "oldlinux: $D, glibc $glibc:"; grep -v '^oldlinux' "$W/run.log" | tail -4 | sed 's/^/  /'
  said="$said $D ($glibc)"
done
echo "oldlinux: test/release.sh and test/setup.sh green on$said"
