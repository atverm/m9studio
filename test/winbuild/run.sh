#!/bin/bash
# run.sh M9C runs in Git Bash on Windows, in a copy of the tree, for
# test/winbuild.sh: it builds examples/Notes.m9 with build-windows.sh and
# m9's gcc four times, and Two.m9 of this folder twice, and prints what it
# found, "winbuild: FAIL: ..." at the first thing wrong.
set -u
export M9C=$1
fail () { echo "winbuild: FAIL: $1"; [ ! -f "${2:-}" ] || tail -15 "$2"; exit 1; }
b () { sh build-windows.sh "$1" > b.log 2>&1 || fail "building $1" b.log; }
# the objects in folder $1 written after file $2, by name
since () { find "$1" -name '*.o' -newer "$2" | sed 's|.*/||' | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//'; }
mark () { touch "$1"; sleep 1; }
ms () { date +%s%3N; }
secs () { awk -v a="$1" -v b="$2" 'BEGIN { printf "%.1f", (b - a) / 1000 }'; }

W=build/windows.d/Notes; E=build/windows/Notes/Notes.exe
t0=$(ms); b examples/Notes.m9; t1=$(ms)
cp "$E" fresh.exe; N=$(ls $W/*.o | wc -l | tr -d ' ')
echo "first: Notes from nothing, $N objects, in $(secs "$t0" "$t1") s"

mark m1; t0=$(ms); b examples/Notes.m9; t1=$(ms)
# m9c compiles the module it is given every time: Notes.o, only
got=$(since $W m1); [ "$got" = Notes.o ] || fail "nothing changed, and compiled more than Notes.o: $got"
cmp -s fresh.exe "$E" || fail "nothing changed, and another Notes.exe"
echo "again: nothing changed, Notes.o compiled, the same Notes.exe, in $(secs "$t0" "$t1") s"

mark m2; touch examples/NoteForm.m9; t0=$(ms); b examples/Notes.m9; t1=$(ms)
got=$(since $W m2); [ "$got" = "NoteForm.o Notes.o" ] || fail "NoteForm.m9 changed, and compiled: $got"
cmp -s fresh.exe "$E" || fail "NoteForm.m9 changed, and another Notes.exe than from nothing"
echo "touched: NoteForm.m9 changed, NoteForm.o and Notes.o compiled, the same Notes.exe, in $(secs "$t0" "$t1") s"

echo 'm9c 0.0.0 (another)' > $W/m9c.txt
mark m3; b examples/Notes.m9
got=$(since $W m3 | wc -w | tr -d ' '); [ "$got" = "$N" ] || fail "another m9c, and only $got of $N objects compiled again"
cmp -s fresh.exe "$E" || fail "another m9c, and another Notes.exe"
echo "stamp: another m9c, all $N objects compiled again, the same Notes.exe"

mkdir -p two; cp test/winbuild/Two.m9 test/winbuild/Gone.m9 two/
b two/Two.m9; ./build/windows/Two/Two.exe | tr -d '\r' > two1.txt || fail "Two.exe with Gone"
cp test/winbuild/TwoAlone.m9 two/Two.m9
b two/Two.m9; ./build/windows/Two/Two.exe | tr -d '\r' > two2.txt || fail "Two.exe without Gone"
for f in Gone.o Gone.h Hash.o Hash.h sha256shim.c sha256shim.o; do
  [ ! -f build/windows.d/Two/$f ] || fail "Gone left: $f kept"
done
echo "two: $(cat two1.txt)"
echo "alone: $(cat two2.txt), and nothing of Gone or Hash left"

# the IDE's way: one build-console.sh that stays, fed a line for each
# build of Notes.project, the second after NoteForm.m9 changed
coproc CON { sh build-console.sh 2>&1; }
feed () {
  printf 'build-native.sh\t%s\t%s\n' "$PWD/build-ide" "$PWD/examples/Notes.project" >&"${CON[1]}"
  while IFS= read -r l <&"${CON[0]}"; do
    l=${l%$'\r'}; echo "$l" >> console.log
    case $l in "m9studio: built "*) echo "${l#m9studio: built }"; return ;; esac
  done
  echo "ended"
}
t0=$(ms); rc=$(feed); t1=$(ms)
[ "$rc" = 0 ] || fail "the console's first build of Notes.project: $rc" console.log
[ -f build-ide/native/Notes.exe ] || fail "the console built no build-ide/native/Notes.exe" console.log
first=$(secs "$t0" "$t1")
touch examples/NoteForm.m9
t0=$(ms); rc=$(feed); t1=$(ms)
[ "$rc" = 0 ] || fail "the console's second build of Notes.project: $rc" console.log
cmp -s build-ide/native/Notes.exe build-ide/windows/Notes/Notes.exe || fail "the console's Notes.exe not in build-ide/native"
echo "console: Notes.project built in $first s, and again after NoteForm.m9 changed in $(secs "$t0" "$t1") s"
exec {CON[1]}>&-
