#!/bin/sh
# winrun.sh NAME STEPS [SHOT] runs build/windows/NAME/NAME.exe with STEPS
# and prints what it says: on the Windows that M9_WINVM names
# (test/winvm.sh, with test/windrive.c), else under Wine (test/native.sh).
# What the steps choose from their own folder (in.txt, lfm/) goes along.
set -e
NAME=$1; STEPS=$2; SHOT=${3:-}
cd "$(dirname "$0")/.."
B=build/windows/$NAME
[ -f "$B/$NAME.exe" ] || { echo "winrun: no $B/$NAME.exe" >&2; exit 1; }
if [ -z "${M9_WINVM:-}" ]; then
  exec sh test/native.sh "$B/$NAME.exe" "$STEPS" $SHOT
fi
T=build/winvm/$NAME; mkdir -p "$T"
cp -R "$B/." "$T/"
D=build/winvm/windrive.exe
[ -f "$D" ] && [ "$D" -nt test/windrive.c ] ||
  x86_64-w64-mingw32-gcc -O1 -w test/windrive.c -static -lgdi32 -o "$D"
cp "$D" "$T/"
S=$(dirname "$STEPS")
for f in $(awk '$1 == "choose" || ($1 ~ /^(desktop|windows)$/ && $2 == "choose") { print $NF }' "$STEPS"); do
  [ ! -e "$S/$f" ] || cp -R "$S/$f" "$T/"
done
exec sh test/winvm.sh "$T" "$NAME.exe" "$STEPS" $SHOT
