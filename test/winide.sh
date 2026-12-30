#!/bin/sh
# winide.sh [RELEASE] holds the native IDE on Windows, on the machine
# M9_WINVM names, as a user there has it: Git for Windows' sh, and m9's
# Windows package (M9_WIN_M9C names its m9c.exe; C:/m9/m9-0.34.0-
# windows-x86_64/bin/m9c.exe by default), with no MSYS2 and no Free Pascal.
#   built      the tree of this commit, with the release's Windows
#              libraries (RELEASE, or build/release/VERSION), builds the
#              IDE there with build-native.sh in Git Bash, m9's gcc
#   ide        the IDE on examples/Mean.form opens and checks it, builds it
#              (Build), runs it (Run) and stops it (Stop), the tool bar's
#              buttons, and says so: test/winide/build.expect.  F9 and
#              Ctrl+F2, sent by windrive, have not been heard since
#              2026-12-29: not known yet whether the IDE or the drive
# M9_WINIDE_READY names the release's ready-built Studio for Windows
# (m9studio-ide-windows-x86_64-VERSION.zip): that is driven as it is, not
# built (its m9ide.cmd is not run: windrive starts Ide.exe itself).
# Run from arm64vm, as test/winvm.sh is.  It deletes nothing there: each
# run writes its result beside a run id.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
HOST=${M9_WINVM:?names the Windows machine, an ssh host}
WM9C=${M9_WIN_M9C:-C:/m9/m9-0.34.0-windows-x86_64/bin/m9c.exe}
V=$(cat VERSION); R=${1:-build/release/$V}
fail () { echo "winide: FAIL: $1"; [ ! -f "${2:-}" ] || head -20 "$2"; exit 1; }
READY=${M9_WINIDE_READY:-}
[ -n "$READY" ] || [ -f "$R/m9studio-lib-windows-x86_64-$V.tar.gz" ] || fail "no Windows libraries in $R"
on () { ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST" "$@"; }
W=$(mktemp -d); ID=$$-$(date +%s)
C=C:/m9try/winide-$ID; CB=$(echo "$C" | sed 's|^C:|/c|')
# the tree and the libraries, as one tar
if [ -n "$READY" ]; then
  mkdir "$W/z"; unzip -q "$READY" -d "$W/z" || fail "unzipping $READY"
  mv "$W"/z/m9studio-* "$W/t" || fail "$READY holds no m9studio-VERSION"
  [ -f "$W/t/build/native/Ide.exe" ] && [ -f "$W/t/m9ide.cmd" ] || fail "$READY has no build/native/Ide.exe or m9ide.cmd"
else
  mkdir "$W/t"; git archive HEAD | tar -C "$W/t" -xf - 2>/dev/null || tar -cf - --exclude=./build . | tar -C "$W/t" -xf -
  tar -C "$W/t" -xzf "$R/m9studio-lib-windows-x86_64-$V.tar.gz"
fi
tar -C "$W/t" -czf "$W/tree.tgz" .
on "New-Item -ItemType Directory -Force '$C' | Out-Null" || fail "$HOST does not answer"
scp -q -o BatchMode=yes "$W/tree.tgz" "$HOST:$C/tree.tgz" || fail "copying the tree to $HOST"
if [ -n "$READY" ]; then
  # unpacked as it is
  printf 'cd %s && tar -xzf tree.tgz 2>/dev/null; echo "rc=$?"\n' "$CB" > "$W/build.sh"
  scp -q -o BatchMode=yes "$W/build.sh" "$HOST:$C/build.sh"
  rc=$(on "& 'C:/Program Files/Git/bin/bash.exe' $CB/build.sh" | tr -d '\r')
  [ "$rc" = rc=0 ] || fail "unpacking the ready-built Studio on $HOST"
  said="the ready-built IDE unpacked on $HOST, not built"
else
  printf 'cd %s && tar -xzf tree.tgz 2>/dev/null && M9C=%s sh build-native.sh ide/Ide.project > ide-build.log 2>&1; echo "rc=$?"\n' "$CB" "$(echo "$WM9C" | sed 's|^C:|/c|')" > "$W/build.sh"
  scp -q -o BatchMode=yes "$W/build.sh" "$HOST:$C/build.sh"
  rc=$(on "& 'C:/Program Files/Git/bin/bash.exe' $CB/build.sh" | tr -d '\r')
  [ "$rc" = rc=0 ] || { on "Get-Content '$C/ide-build.log' -Tail 15" > "$W/log" 2>&1; fail "the IDE did not build on $HOST" "$W/log"; }
  said="the IDE built on $HOST in Git Bash with m9's gcc"
fi
# the IDE, driven in the user's session (a scheduled task, as winvm.sh)
cp test/winide/build.steps "$W/steps.txt"
printf '%s\r\n' "$C/examples/Mean.form" > "$W/args.txt"
D=build/winvm/windrive.exe
[ -f "$D" ] && [ "$D" -nt test/windrive.c ] || { mkdir -p build/winvm; x86_64-w64-mingw32-gcc -O1 -w test/windrive.c -static -lgdi32 -o "$D"; }
WC=$(echo "$C" | tr / '\\')
# Claude Code stands in by test/winide/claude.cmd, never logged in, so that
# what the IDE says of its account is the same whatever win11 has installed
printf '@echo off\r\nset "M9IDE_TALK=1"\r\nset "M9C=%s"\r\nset "M9IDE_CLAUDE=%s\\claude.cmd"\r\ncd /d %s\r\nwindrive.exe %s\\build\\native\\Ide.exe %s\\steps.txt %s\\shot > out.txt 2> err.txt\r\necho %s %%ERRORLEVEL%% > rc.txt\r\n' \
  "$WM9C" "$WC" "$WC" "$WC" "$WC" "$WC" "$ID" > "$W/run.cmd"
for f in "$W/steps.txt" "$W/args.txt" "$W/run.cmd" "$D" test/winide/claude.cmd; do scp -q -o BatchMode=yes "$f" "$HOST:$C/" || fail "copying $(basename "$f")"; done
on "schtasks /Create /TN m9try-winide /TR '$WC\\run.cmd' /SC ONCE /ST 23:59 /IT /F | Out-Null; schtasks /Run /TN m9try-winide | Out-Null" || fail "starting the IDE on $HOST"
got=
for i in $(seq 1 150); do
  got=$(on "Get-Content -ErrorAction Ignore '$C/rc.txt'" | tr -d '\r ')
  case $got in "$ID"*) break ;; esac; sleep 2
done
case $got in "$ID"*) ;; *) fail "the IDE's run on $HOST did not end in five minutes" ;; esac
scp -q -o BatchMode=yes "$HOST:$C/out.txt" "$W/out.txt"; scp -q -o BatchMode=yes "$HOST:$C/err.txt" "$W/err.txt"
tr -d '\r' < "$W/out.txt" | grep -v '^build-' > "$W/said"
if [ "$got" != "${ID}0" ]; then
  # windrive's picture of the screen when a step failed
  mkdir -p build/winvm; scp -q -o BatchMode=yes "$HOST:$C/shot-failed.bmp" build/winvm/winide-failed.bmp 2> /dev/null &&
    echo "winide: the screen then: build/winvm/winide-failed.bmp"
  fail "the IDE's steps on $HOST" "$W/err.txt"
fi
diff test/winide/build.expect "$W/said" > "$W/d" || fail "the IDE on $HOST: not what test/winide/build.expect says" "$W/d"
echo "winide: $said; it opened, checked, built, ran and stopped Mean, $(wc -l < "$W/said") lines as expected"
