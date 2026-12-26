#!/bin/sh
# stage4 holds the claims for programs of several forms.
#
#   text       adding and removing a form leaves the rest of a project's
#              text alone, and a wrong project is refused at its place
#   bytes      m9form writes the committed bytes, and changes nothing when
#              one of its files was not generated
#   windows    windows asked for before Run and in a Show event, one modal
#              over another, a result taken back, calls refused: the same
#              lines on the desktop, in Chromium and on Windows (M9_WINVM) or under Wine
#   example    so for examples/Notes.project
#   designer   forms of one project edited side by side, saved at once, one
#              added, run and removed, and a project that was not there
#              (test/project.mjs)
#
# SHOTS=DIR keeps pictures.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
M9C=$(realpath "$M9C"); export M9C
[ -z "${SHOTS:-}" ] || { mkdir -p "$SHOTS"; SHOTS=$(realpath "$SHOTS"); export SHOTS; }
W=$(mktemp -d); S1=; S2=
trap 'for p in $S1 $S2; do kill $p 2>/dev/null || :; done; wait; rm -rf "$W"' EXIT
fail () { echo "stage4: FAIL: $1"; [ ! -f "${2:-}" ] || cat "$2"; exit 1; }
port () { node -e "s=require('net').createServer().listen(0,'127.0.0.1',()=>{console.log(s.address().port);s.close()})"; }

sh m9form.sh examples/Notes.project > "$W/gen" 2>&1 || fail "m9form on Notes.project" "$W/gen"
[ ! -s "$W/gen" ] || fail "examples/: what m9form writes is not what is committed" "$W/gen"
FORM=$HERE/build/tools/m9form

# the library first: the builds beside each other share it
sh build-native.sh examples/Notes.project > "$W/bn" 2>&1 || fail "building Notes for the desktop" "$W/bn"
sh build-native.sh test/Windows.m9 > "$W/bw" 2>&1 || fail "building Windows for the desktop" "$W/bw"
# Windows: on the one M9_WINVM names (test/winvm.sh), else under Wine
WINE=yes; command -v x86_64-w64-mingw32-gcc > /dev/null && [ -d "${FPCSRC:-/usr/share/fpcsrc/$(fpc -iV)}/rtl/win64" ] || WINE=
if [ -n "${M9_WINVM:-}" ]; then ON="on $M9_WINVM"; else ON="under Wine"
  { command -v wine64 > /dev/null || [ -x /usr/lib/wine/wine64 ]; } || WINE=
  [ "${M9_WINE:-yes}" != no ] || WINE=
fi

# side NAME SOURCE WHERE builds and plays one program
side () {
  shot=${SHOTS:+$SHOTS/$1-$3.png}
  case $3 in
  native) sh test/native.sh "build/native/$1" "test/$1.steps" $shot ;;
  web) sh build-web.sh "$2" > "$W/$1.b" 2>&1 || { cat "$W/$1.b"; return 1; }
       node test/browser.mjs "build/web/$1" "test/$1.steps" $shot ;;
  windows) sh build-windows.sh "$2" > "$W/$1.bw" 2>&1 || { cat "$W/$1.bw"; return 1; }
       sh test/winrun.sh "$1" "test/$1.steps" $shot ;;
  esac > "$W/$1.$3" 2> "$W/$1.$3.err" && diff "test/$1.expect" "$W/$1.$3" > "$W/$1.$3.diff"
}
side Notes examples/Notes.project native & A=$!
side Windows test/Windows.m9 native & B=$!
( side Notes examples/Notes.project web && side Windows test/Windows.m9 web ) & C=$!
D=; [ -z "$WINE" ] || { ( side Notes examples/Notes.project windows && side Windows test/Windows.m9 windows ) & D=$!; }

# ---- designer ----
# started LOG: waits until a designer answers, and sets U to its address
started () {
  i=0
  until U=$(grep -s -o 'http://.*' "$1") && curl -s -o /dev/null "$U"; do
    i=$((i+1)); [ $i -lt 600 ] || fail "the designer does not start" "$1"; sleep 0.1
  done
}
mkdir "$W/notes" "$W/new"; cp examples/*.* "$W/notes"; export M9STUDIO_BROWSER=none
sh m9studio.sh "$W/notes/Notes.project" "$(port)" > "$W/s1" 2>&1 & S1=$!
started "$W/s1"; U1=$U
sh m9studio.sh "$W/new/New.project" "$(port)" > "$W/s2" 2>&1 & S2=$!
started "$W/s2"
node test/project.mjs "$U1" "$W/notes" "$U" "$W/new" > "$W/project" 2>&1 & E=$!

# ---- text ----
mkdir "$W/t"
( cd "$W/t" && "$M9C" -I "$HERE/src" --make --dev -o t "$HERE/test/ProjectTest.m9" ) > "$W/tl" 2>&1 || fail "building ProjectTest" "$W/tl"
"$W/t/t" > "$W/tl" 2>&1 || fail "adding and removing a form" "$W/tl"
n=0
while IFS='|' read -r want text; do
  printf '%s\n' "$text" > "$W/P.project"; rc=0
  "$FORM" "$W/P.project" > "$W/got" 2>&1 || rc=$?
  [ $rc = 1 ] && [ "$(cat "$W/got")" = "$W/P.project:$want" ] || fail "wanted $want" "$W/got"
  n=$((n+1))
done < test/projects/mistakes.txt

# ---- bytes ----
P=$W/bytes; mkdir "$P"; cp examples/Notes.project examples/Main.form examples/Note.form examples/Find.form examples/About.form "$P"
echo 'MODULE FindUi ; END FindUi.' > "$P/FindUi.m9"; ls "$P" > "$W/l1"
rc=0; "$FORM" "$P/Notes.project" > "$W/o" 2>&1 || rc=$?; ls "$P" > "$W/l2"
[ $rc = 2 ] && cmp "$W/l1" "$W/l2" || fail "a file that was not generated: something was written" "$W/o"
rm "$P/FindUi.m9"; sed -i 's/Button NextButton/Buton NextButton/' "$P/Find.form"; ls "$P" > "$W/l1"
rc=0; "$FORM" "$P/Notes.project" > "$W/o" 2>&1 || rc=$?; ls "$P" > "$W/l2"
[ $rc = 1 ] && grep -q "Find.form:[0-9]*:[0-9]*: " "$W/o" && cmp "$W/l1" "$W/l2" || fail "a mistake in one form: something was written" "$W/o"

wait $A || fail "Notes on the desktop" "$W/Notes.native.err"
wait $B || fail "Windows on the desktop" "$W/Windows.native.err"
wait $C || { cat "$W"/*.web.diff; fail "in the browser" "$W/Notes.web.err"; }
wait $E || fail "the designer" "$W/project"
if [ -n "$D" ]; then wait $D || { cat "$W"/*.windows.diff; fail "$ON" "$W/Notes.windows.err"; }; where=", and $ON"; else where="; no Windows here"; fi
cat "$W/project"
echo "stage4: $n mistakes in a project; four forms and $(wc -l < test/Windows.expect) lines of windows on both sides$where, as expected"
