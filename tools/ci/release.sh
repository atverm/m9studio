#!/bin/sh
# ci/release.sh makes a release of M9 Studio on our own machines, as m9's
# releases are made (docs/install-plan.md, step 1), not on GitHub's:
#
#   the Mac      the source tarball of HEAD, and the macOS libraries
#                (tools/release.sh source lib), with the m9c M9C names
#   arm64vm      the Linux arm64 libraries and the Windows ones (cross),
#                built from the same commit (git archive), with its m9c
#   the sums     SHA256SUMS of them all, in build/release/VERSION
#   the gates    test/release.sh and test/install.sh on the Mac and on
#                arm64vm, against the files made here
#
# Linux x86_64 is not made: there is no such machine here.  Nothing is
# published: tools/ci/publish.sh puts a release on GitHub, when asked.
# The tree must be clean: the files are HEAD's.  M9C names an m9c whose
# library has Sqlite (0.33, or develop's until it is out).
set -e
cd "$(dirname "$0")/../.."; HERE=$(pwd)
VM=${M9_CI_VM:-arm64vm}
V=$(cat VERSION); C=$(git rev-parse --short HEAD)
R=$HERE/build/release/$V
say () { echo "ci: $*"; }
fail () { echo "ci: FAIL: $1"; [ ! -f "${2:-}" ] || tail -20 "$2"; exit 1; }
git diff --quiet HEAD -- . ':!build' || fail "the tree has changes not committed: a release is of HEAD"
L=$(mktemp -d)
# only what this run makes: an earlier release folder is moved aside, never deleted
if [ -e "$R" ]; then n=1; while [ -e "$R.old$n" ]; do n=$((n+1)); done; mv "$R" "$R.old$n"; say "the earlier build/release/$V is now $V.old$n"; fi

# ---- the Mac
say "the Mac: the source tarball of $C and the macOS libraries"
sh tools/release.sh source lib > "$L/mac" 2>&1 || fail "the Mac's part" "$L/mac"

# ---- arm64vm: the same commit, its own folder
say "$VM: the Linux arm64 and Windows libraries of $C"
ssh "$VM" "sudo -n date -u -s '$(date -u '+%Y-%m-%d %H:%M:%S')'" > /dev/null 2>&1 || :     # its clock drifts
D=w/ci/m9studio-$C
git archive --format=tar HEAD | ssh "$VM" "mkdir -p $D && tar -C $D -xf -" || fail "copying $C to $VM"
ssh "$VM" "cd $D && M9C=\$HOME/w/m9c/out/m9c LAZARUS=\$HOME/w/m9studio/build/lazarus sh tools/release.sh lib windows" > "$L/vm" 2>&1 ||
  fail "$VM's part" "$L/vm"
for p in linux-arm64 windows-x86_64; do
  scp -q "$VM:$D/build/release/$V/m9studio-lib-$p-$V.tar.gz" "$R/" || fail "bringing the $p libraries from $VM"
done
sh tools/release.sh sums > "$L/sums" 2>&1 || fail "the sums" "$L/sums"
say "build/release/$V: $(ls "$R" | tr '\n' ' ')"

# ---- the gates, on both machines, against these files
say "the gates: test/release.sh and test/install.sh, here and on $VM"
sh test/release.sh "$R" > "$L/rel" 2>&1 || fail "test/release.sh on the Mac" "$L/rel"
sh test/install.sh "$R" > "$L/inst" 2>&1 || fail "test/install.sh on the Mac" "$L/inst"
ssh "$VM" "mkdir -p $D/build/release/$V" && scp -q "$R"/* "$VM:$D/build/release/$V/" || fail "the files to $VM"
ssh "$VM" "cd $D && export M9C=\$HOME/w/m9c/out/m9c LAZARUS=\$HOME/w/m9studio/build/lazarus && sh test/release.sh build/release/$V && sh test/install.sh build/release/$V" > "$L/vmgates" 2>&1 ||
  fail "the gates on $VM" "$L/vmgates"
grep -h "release:\|^install:" "$L/rel" "$L/inst" | sed 's/^/ci:   mac /'
grep -h "release:\|^install:" "$L/vmgates" | sed "s/^/ci:   $VM /"
say "ok: M9 Studio $V of $C in build/release/$V, not published"
