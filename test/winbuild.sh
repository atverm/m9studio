#!/bin/sh
# winbuild.sh holds build-windows.sh on Windows itself, as the IDE's Build
# runs it there: Git Bash and m9's Windows package (M9_WIN_M9C names its
# m9c.exe, C:/m9/m9-0.34.0-windows-x86_64/bin/m9c.exe by default), on the
# machine M9_WINVM names.  There the objects of a build stay for the next,
# and m9c --make compiles only what changed (test/winbuild/run.sh):
#   again      nothing changed: Notes.o compiled (m9c always compiles the
#              module it is given), the same Notes.exe
#   touched    NoteForm.m9 changed: NoteForm.o and Notes.o compiled, and
#              Notes.exe is byte for byte the one built from nothing
#   stamp      another m9c: every object compiled again
#   console    build-console.sh, as the IDE has it, builds Notes.project
#              twice and says so each time
#   alone      Two.m9 no longer imports Gone: Gone's object, Hash's and
#              SHA-256's C are not in the program, which says what
#              TwoAlone.m9 says; Two.exe with Gone printed the SHA-256 of
#              'abc' that sha256sum gives here
# The window library comes from a cross build here (build/windows.d/lib,
# made by build-windows.sh when it is not there).  Without M9_WINVM it
# exits 77.  It deletes nothing there: each run has its own folder.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
fail () { echo "winbuild: FAIL: $1"; [ ! -f "${2:-}" ] || head -20 "$2"; exit 1; }
[ -n "${M9_WINVM:-}" ] || { echo "winbuild: skipped: no M9_WINVM"; exit 77; }
HOST=$M9_WINVM
WM9C=${M9_WIN_M9C:-C:/m9/m9-0.34.0-windows-x86_64/bin/m9c.exe}
on () { ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST" "$@"; }
W=$(mktemp -d); ID=$$-$(date +%s)
C=C:/m9try/winbuild-$ID; CB=$(echo "$C" | sed 's|^C:|/c|')
DLL=build/windows.d/lib/m9gui.dll
[ -f "$DLL" ] || sh build-windows.sh examples/Notes.m9 > "$W/dll.log" 2>&1 || fail "the window library for Windows" "$W/dll.log"
# the tree as it is here, with the window library where a release puts it
mkdir "$W/t"
tar -cf - --exclude=./build --exclude=./out --exclude=./.git . | tar -C "$W/t" -xf -
mkdir -p "$W/t/lib/windows-x86_64"; cp "$DLL" "$W/t/lib/windows-x86_64/"
tar -C "$W/t" -czf "$W/tree.tgz" .
printf 'cd %s && tar -xzf tree.tgz 2>/dev/null && bash test/winbuild/run.sh %s\n' "$CB" "$(echo "$WM9C" | sed 's|^C:|/c|')" > "$W/go.sh"
on "New-Item -ItemType Directory -Force '$C' | Out-Null" || fail "$HOST does not answer"
for f in "$W/tree.tgz" "$W/go.sh"; do scp -q -o BatchMode=yes "$f" "$HOST:$C/" || fail "copying $(basename "$f") to $HOST"; done
on "& 'C:/Program Files/Git/bin/bash.exe' $CB/go.sh" | tr -d '\r' > "$W/said" || :
cat "$W/said"
grep -q 'winbuild: FAIL' "$W/said" && exit 1
SUM=$(printf abc | sha256sum | cut -c1-64)
grep -qx "two: two and gone: $SUM" "$W/said" || fail "Two.exe with Gone did not print the SHA-256 of 'abc'" "$W/said"
grep -qx 'alone: two alone, and nothing of Gone or Hash left' "$W/said" || fail "Two.exe without Gone" "$W/said"
for s in first again touched stamp console; do grep -q "^$s: " "$W/said" || fail "no line '$s' from $HOST" "$W/said"; done
echo "winbuild: on $HOST in Git Bash, objects kept: $(sed -n 's/^touched: .*, in \(.*\) s$/\1/p' "$W/said") s after one form changed, $(sed -n 's/^first: .*, in \(.*\) s$/\1/p' "$W/said") s from nothing; through the IDE's console $(sed -n 's/^console: .* changed in \(.*\) s$/\1/p' "$W/said") s; the same Notes.exe either way, another m9c compiles all, a module dropped leaves nothing behind"
