#!/bin/sh
# ci/release.sh makes a release of M9 Studio on our own machines, as m9's
# releases are made (docs/install-plan.md, step 1), not on GitHub's:
#
#   the Mac      the source tarball of HEAD, and the macOS libraries,
#                ready-built Studio, examples and installer (tools/release.sh
#                source lib ide apps setup), with the m9c M9C names
#   arm64vm      the same for Linux arm64, built in Rocky Linux 9 for
#                glibc 2.34 (tools/linux/release.sh, Docker); cross, for
#                Windows, and the pages (web), with its own m9c
#                (M9_CI_VM_M9C, else the m9c installed there); all from
#                the same commit (git archive)
#   zoefii_home  the same for Linux x86_64 (lib ide apps setup), in Rocky
#                Linux 9 too (M9_CI_X86 names another x86_64 host with
#                Docker; M9_CI_X86_M9C its m9c for the gates)
#   the sums     SHA256SUMS of them all, in build/release/VERSION
#   the gates    test/release.sh and test/install.sh on the Mac, on
#                arm64vm and on the x86_64 host, against the files made here,
#                and test/winready.sh from arm64vm on win11 (M9_CI_WIN, by
#                default alex@192.168.64.6; M9_CI_WIN=no skips it, and says so)
# The map files (build/mapdata, tools/mapdata.sh) go from here to both hosts.
#
# Nothing is
# published: tools/ci/publish.sh puts a release on GitHub, when asked.
# The tree must be clean: the files are HEAD's.  M9C names the Mac's m9c,
# 0.34.0 or later, as install.sh asks of a user's.
set -e
cd "$(dirname "$0")/../.."; HERE=$(pwd)
VM=${M9_CI_VM:-arm64vm}
X86=${M9_CI_X86:-zoefii_home}
VMC=${M9_CI_VM_M9C:-m9c}; XC=${M9_CI_X86_M9C:-m9c}
WIN=${M9_CI_WIN:-alex@192.168.64.6}
# the gates' scratch on arm64vm: on disk, as its /tmp is small and in memory
VMTMP=${M9_CI_VM_TMP:-\$HOME/w/tmp-ci}
V=$(cat VERSION); C=$(git rev-parse --short HEAD)
R=$HERE/build/release/$V
say () { echo "ci: $*"; }
fail () { echo "ci: FAIL: $1"; [ ! -f "${2:-}" ] || tail -20 "$2"; exit 1; }
git diff --quiet HEAD -- . ':!build' || fail "the tree has changes not committed: a release is of HEAD"
[ -f build/mapdata/mapdata.pin ] || fail "no build/mapdata: tools/mapdata.sh fills it"
L=$(mktemp -d)
# only what this run makes: an earlier release folder is moved aside, never deleted
if [ -e "$R" ]; then n=1; while [ -e "$R.old$n" ]; do n=$((n+1)); done; mv "$R" "$R.old$n"; say "the earlier build/release/$V is now $V.old$n"; fi

# ---- the Mac
say "the Mac: the source tarball of $C, and the macOS libraries, Studio and examples"
sh tools/release.sh source lib ide apps setup > "$L/mac" 2>&1 || fail "the Mac's part" "$L/mac"

# ---- arm64vm: the same commit, its own folder
say "$VM: the Linux arm64 and Windows libraries, Studios and examples of $C, and the pages"
ssh "$VM" "sudo -n date -u -s '$(date -u '+%Y-%m-%d %H:%M:%S')'" > /dev/null 2>&1 || :     # its clock drifts
D=w/ci/m9studio-$C
git archive --format=tar HEAD | ssh "$VM" "mkdir -p $D && tar -C $D -xf -" || fail "copying $C to $VM"
COPYFILE_DISABLE=1 tar --no-xattrs -C build -cf - mapdata | ssh "$VM" "mkdir -p $D/build && tar -C $D/build -xf -" || fail "copying the map files to $VM"
# the Linux parts in Rocky Linux 9 (tools/linux/release.sh), for glibc 2.34;
# Windows' and the pages on the host, where MinGW and emscripten are
ssh "$VM" "cd $D && mkdir -p $VMTMP && TMPDIR=$VMTMP sh tools/linux/release.sh lib ide apps setup && M9C=$VMC LAZARUS=\$HOME/w/m9studio/build/lazarus sh tools/release.sh windows winide winapps web winsetup" > "$L/vm" 2>&1 ||
  fail "$VM's part" "$L/vm"
for f in lib-linux-arm64 lib-windows-x86_64 ide-linux-arm64 apps-linux-arm64 web setup-linux-arm64; do
  scp -q "$VM:$D/build/release/$V/m9studio-$f-$V.tar.gz" "$R/" || fail "bringing m9studio-$f from $VM"
done
for f in ide-windows-x86_64 apps-windows-x86_64; do
  scp -q "$VM:$D/build/release/$V/m9studio-$f-$V.zip" "$R/" || fail "bringing m9studio-$f from $VM"
done
scp -q "$VM:$D/build/release/$V/m9studio-setup-windows-x86_64-$V.exe" "$R/" || fail "bringing m9studio-setup-windows-x86_64 from $VM"
say "$X86: the Linux x86_64 libraries, Studio and examples of $C"
X=w/m9ci/m9studio-$C
git archive --format=tar HEAD | ssh "$X86" "mkdir -p $X && tar -C $X -xf -" || fail "copying $C to $X86"
COPYFILE_DISABLE=1 tar --no-xattrs -C build -cf - mapdata | ssh "$X86" "mkdir -p $X/build && tar -C $X/build -xf -" || fail "copying the map files to $X86"
ssh "$X86" "cd $X && sh tools/linux/release.sh lib ide apps setup" > "$L/x86" 2>&1 ||
  fail "$X86's part" "$L/x86"
for f in lib ide apps setup; do
  scp -q "$X86:$X/build/release/$V/m9studio-$f-linux-x86_64-$V.tar.gz" "$R/" || fail "bringing m9studio-$f-linux-x86_64 from $X86"
done
sh tools/release.sh sums > "$L/sums" 2>&1 || fail "the sums" "$L/sums"
say "build/release/$V: $(ls "$R" | tr '\n' ' ')"

# ---- the gates, on both machines, against these files
say "the gates: test/release.sh and test/install.sh, here and on $VM"
sh test/release.sh "$R" > "$L/rel" 2>&1 || fail "test/release.sh on the Mac" "$L/rel"
sh test/install.sh "$R" > "$L/inst" 2>&1 || fail "test/install.sh on the Mac" "$L/inst"
ssh "$VM" "mkdir -p $D/build/release/$V" && scp -q "$R"/* "$VM:$D/build/release/$V/" || fail "the files to $VM"
ssh "$VM" "mkdir -p $VMTMP && cd $D && export TMPDIR=$VMTMP M9C=$VMC LAZARUS=\$HOME/w/m9studio/build/lazarus PLAYWRIGHT=\${PLAYWRIGHT:-/opt/pw/node_modules/playwright} && sh test/release.sh build/release/$V && sh test/install.sh build/release/$V" > "$L/vmgates" 2>&1 ||
  fail "the gates on $VM" "$L/vmgates"
ssh "$X86" "mkdir -p $X/build/release/$V" && scp -q "$R"/* "$X86:$X/build/release/$V/" || fail "the files to $X86"
# Windows is tried on win11 (test/winrun.sh), never under the Wine a host may have
ssh "$X86" "cd $X && export M9C=$XC LAZARUS=\$HOME/w/m9ci/m9studio/build/lazarus RELEASE_WINE=no && sh test/release.sh build/release/$V && sh test/install.sh build/release/$V" > "$L/x86gates" 2>&1 ||
  fail "the gates on $X86" "$L/x86gates"
if [ "$WIN" = no ]; then say "win11 not tried (M9_CI_WIN=no)"; echo "winready: not run" > "$L/win"
else
  ssh "$VM" "mkdir -p $VMTMP && cd $D && export TMPDIR=$VMTMP M9C=$VMC LAZARUS=\$HOME/w/m9studio/build/lazarus M9_WINVM=$WIN && sh test/winready.sh build/release/$V" > "$L/win" 2>&1 ||
    fail "the ready-built files on $WIN" "$L/win"
fi
grep -h "^release\|^install:" "$L/rel" "$L/inst" | sed 's/^/ci:   mac /'
grep -h "^release\|^install:" "$L/vmgates" | sed "s/^/ci:   $VM /"
grep -h "^release\|^install:" "$L/x86gates" | sed "s/^/ci:   $X86 /"
grep -h "^winready:" "$L/win" | sed "s/^/ci:   $VM /"
say "ok: M9 Studio $V of $C in build/release/$V, not published"
