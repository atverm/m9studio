#!/bin/sh
# linux/release.sh WHAT... runs tools/release.sh WHAT... in the image of
# tools/linux/Containerfile, Rocky Linux 9: the Linux parts of a release
# (lib ide apps setup) built against glibc 2.34, so that they run on any
# Linux from 2021 on.  The files go to build/release/VERSION, as
# tools/release.sh's do.  It needs Docker; the image is built the first
# time and again when the Containerfile, tools/lcl.sh or the LCL's diff
# change (its tag is their sum).  M9STUDIO_IMAGE names another image.
set -e
cd "$(dirname "$0")/../.."; HERE=$(pwd)
[ $# -gt 0 ] || { echo "usage: linux/release.sh lib | ide | apps | setup ..."; exit 2; }
say () { echo "linux: $*"; }
if [ -z "${M9STUDIO_IMAGE:-}" ]; then
  K=$(cat tools/linux/Containerfile tools/lcl.sh native/lcl/gtk3.diff | sha256sum | cut -c1-12)
  M9STUDIO_IMAGE=m9studio-build:rocky9-$K
  if ! docker image inspect "$M9STUDIO_IMAGE" > /dev/null 2>&1; then
    C=$(mktemp -d)
    cp tools/linux/Containerfile tools/lcl.sh native/lcl/gtk3.diff "$C/"
    say "building the image $M9STUDIO_IMAGE"
    docker build -q -t "$M9STUDIO_IMAGE" -f "$C/Containerfile" "$C" > "$C/log" 2>&1 || { tail -30 "$C/log"; say "FAIL: the image"; exit 1; }
    rm -rf "$C"
  fi
fi
# as this user, so that what it writes is ours; its scratch on the tree's
# disk (TMPDIR, else build/tmp), not in the container
T=${TMPDIR:-$HERE/build/tmp}; mkdir -p "$T"
say "tools/release.sh $* in $M9STUDIO_IMAGE"
exec docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp/home -e TMPDIR=/scratch \
  -v "$HERE:$HERE" -v "$T:/scratch" -w "$HERE" "$M9STUDIO_IMAGE" \
  sh -c 'mkdir -p "$HOME" && unset M9C && sh tools/release.sh "$@"' release "$@"
