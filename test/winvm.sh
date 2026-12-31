#!/bin/sh
# winvm.sh DIR PROG STEPS [SHOT] runs a Windows program on a real Windows,
# the machine M9_WINVM names (an ssh host), as native.sh runs one here: it
# copies DIR there with STEPS and windrive.exe, starts test/windrive.c in
# the session of the user who is logged on (a program started by ssh has
# no desktop to draw on), and prints what the program printed; the status
# is windrive's.  SHOT names a picture to bring back (a .bmp beside it).
#
# Each DIR goes to C:\m9try\NAME on the other side and is written over by
# the next run of the same name; a run knows its own end by an id.
set -e
DIR=$1; PROG=$2; STEPS=$3; SHOT=${4:-}
HOST=${M9_WINVM:?names the Windows machine, an ssh host}
NAME=$(basename "$DIR"); ID=$$-$(date +%s)
R='C:\m9try\'$NAME
cd "$(dirname "$0")/.."
fail () { echo "winvm: FAIL: $1" >&2; exit 1; }
# PROG is in DIR, or a program there already, named whole (C:/...): one that
# must run where it is installed
case $PROG in [A-Za-z]:*) ;; *) [ -f "$DIR/$PROG" ] || fail "no $DIR/$PROG" ;; esac
[ -f "$DIR/windrive.exe" ] || fail "no windrive.exe in $DIR (x86_64-w64-mingw32-gcc test/windrive.c -lgdi32)"
on () { ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST" "$@"; }

on "New-Item -ItemType Directory -Force '$R' | Out-Null" > /dev/null || fail "$HOST does not answer"
cp "$STEPS" "$DIR/steps.txt"
scp -q -o BatchMode=yes -r "$DIR/." "$HOST:C:/m9try/$NAME/" || fail "copying $DIR to $HOST"
shot=; [ -z "$SHOT" ] || shot=" shot"
# env.txt in DIR, NAME=VALUE a line, is the program's environment too
SETS=; [ ! -f "$DIR/env.txt" ] || SETS=$(awk '{ printf "set \"%s\"\r\n", $0 }' "$DIR/env.txt")
printf '@echo off\r\n%s\ncd /d %s\r\nwindrive.exe %s steps.txt%s > out.txt 2> err.txt\r\necho %s %%ERRORLEVEL%% > rc.txt\r\n' "$SETS" \
  "$R" "$PROG" "$shot" "$ID" > "$DIR/run.cmd"
scp -q -o BatchMode=yes "$DIR/run.cmd" "$HOST:C:/m9try/$NAME/run.cmd"
on "schtasks /Create /TN m9try-$NAME /TR '$R\\run.cmd' /SC ONCE /ST 23:59 /IT /F | Out-Null; schtasks /Run /TN m9try-$NAME | Out-Null" ||
  fail "starting $PROG on $HOST"
# wait for this run's end: up to five minutes
rc=$(on "for (\$i = 0; \$i -lt 1500; \$i++) { \$r = Get-Content -ErrorAction Ignore '$R\\rc.txt'; if (\$r -and \$r.StartsWith('$ID ')) { \$r.Split(' ')[1]; break }; Start-Sleep -Milliseconds 200 }" | tr -d '\r ')
[ -n "$rc" ] || fail "$PROG on $HOST did not end in five minutes"
# the bytes as they are (PowerShell would read them in the ANSI code page)
for f in out err; do
  scp -q -o BatchMode=yes "$HOST:C:/m9try/$NAME/$f.txt" "$DIR/$f.got" || : > "$DIR/$f.got"
done
tr -d '\r' < "$DIR/out.got"; tr -d '\r' < "$DIR/err.got" >&2
if [ -n "$SHOT" ]; then
  for b in shot shot2 shot-failed; do
    scp -q -o BatchMode=yes "$HOST:C:/m9try/$NAME/$b.bmp" "${SHOT%.*}${b#shot}.bmp" 2> /dev/null || :
  done
fi
exit "$rc"
