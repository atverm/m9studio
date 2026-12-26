#!/bin/sh
# stage1 holds the claims for forms as files.
#
#   layout     Layout puts every control where the LCL put it
#              (test/lcl/layout.txt, recorded by test/lcl/record.sh), and
#              MapDraw fits its window and finds its markers as worked
#              out by hand (test/MapDrawTest.m9)
#   bytes      m9form writes the committed bytes, touches nothing the
#              second time, never changes the user's module, and never
#              overwrites a file it did not write
#   mistakes   a form that is wrong is refused at its line and column
#   compiler   the four ways a form and its code can disagree are each
#              refused by m9c, with the name
#   both       Mean.form, resized twice, prints the same bytes on the
#              desktop and in Chromium
#
# SHOTS=DIR keeps pictures of the window.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fail () { echo "stage1: FAIL: $1"; [ ! -f "${2:-}" ] || cat "$2"; exit 1; }

# ---- layout, beside the two builds of Mean ----
layout () {
  mkdir -p "$W/lay"; cd "$W/lay"
  "$M9C" -I "$HERE/src" --make --dev -o t "$HERE/test/LayoutTest.m9" > log 2>&1 || { cat log; return 1; }
  ./t "$HERE/test/lcl/layout.txt"
  # the map's fit and hit test, against numbers worked out by hand
  "$M9C" -I "$HERE/src" --make --dev -o m "$HERE/test/MapDrawTest.m9" > log 2>&1 || { cat log; return 1; }
  ./m
}
( layout ) > "$W/layout" 2>&1 & L=$!
sh m9form.sh examples/Mean.form > "$W/gen" 2>&1 || fail "m9form on Mean.form" "$W/gen"
[ ! -s "$W/gen" ] || fail "examples/: what m9form writes is not what is committed" "$W/gen"
FORM=$HERE/build/tools/m9form
sh build-native.sh examples/Mean.form > "$W/b1" 2>&1 & A=$!
sh build-web.sh examples/Mean.form > "$W/b2" 2>&1 & B=$!

# ---- bytes ----
D=$W/bytes; mkdir "$D"
cp examples/Mean.form test/forms/Every.form "$D"
"$FORM" "$D/Mean.form" > "$W/o1"; "$FORM" "$D/Every.form" >> "$W/o1"
[ "$(wc -l < "$W/o1")" = 6 ] || fail "a first run writes three files for each form" "$W/o1"
for f in examples/MeanUi.m9 examples/Mean.m9 test/forms/EveryUi.m9 test/forms/Every.m9 test/forms/EveryForm.m9; do
  cmp "$f" "$D/$(basename "$f")" || fail "$f is not what m9form writes"
done
echo '(* mine *)' >> "$D/MeanForm.m9"; cp "$D/MeanForm.m9" "$W/mine"
"$FORM" "$D/Mean.form" > "$W/o2"
[ ! -s "$W/o2" ] || fail "a second run wrote something" "$W/o2"
sed -i "s/Caption = 'Clear'/Caption = 'Empty'/" "$D/Mean.form"; "$FORM" "$D/Mean.form" > "$W/o2"
[ "$(cat "$W/o2")" = "m9form: wrote $D/MeanUi.m9" ] || fail "a new caption changes MeanUi.m9 alone" "$W/o2"
cmp "$W/mine" "$D/MeanForm.m9" || fail "m9form changed the user's module"
echo 'MODULE Every ; END Every.' > "$D/Every.m9"; cp "$D/Every.m9" "$W/theirs"
rc=0; "$FORM" "$D/Every.form" > "$W/o3" 2>&1 || rc=$?
[ $rc = 2 ] && cmp "$W/theirs" "$D/Every.m9" || fail "a program m9form did not write was not kept" "$W/o3"

# ---- mistakes in a form ----
n=0
while IFS='|' read -r want text; do
  printf '%s\n' "$text" > "$W/F.form"; rc=0
  "$FORM" "$W/F.form" > "$W/got" 2>&1 || rc=$?
  [ $rc = 1 ] && [ "$(cat "$W/got")" = "$W/F.form:$want" ] || fail "wanted $want" "$W/got"
  n=$((n+1))
done < test/forms/mistakes.txt
[ ! -e "$W/F.m9" ] || fail "a wrong form still wrote a program"

# ---- the compiler holds form and code together ----
# refused WHAT CHANGE PATTERN: a copy of the example, changed by the shell
# commands CHANGE, must be refused in Mean.m9 with PATTERN.
refused () {
  T=$(mktemp -d "$W/r.XXXXXX"); cp examples/*.m9 examples/*.form "$T"
  ( cd "$T" && eval "$2" ) > "$T/log" 2>&1 || fail "$1: the change was not made" "$T/log"
  ! diff -rq examples "$T" > /dev/null || fail "$1: nothing was changed"
  if ( cd "$T" && "$M9C" -I "$HERE/src" -I "$T" --make --dev -c Mean.m9 ) > "$T/log" 2>&1; then fail "$1: compiled"; fi
  grep "Mean.m9:[0-9]*:[0-9]*:.*$3" "$T/log" > /dev/null || fail "$1: not refused as it should be" "$T/log"
}
refused "a handler misspelled" \
  'sed -i "s/OnClose = MeanClose/OnClose = MeanClosed/" Mean.form && "$FORM" Mean.form' \
  "unknown procedure: .*MeanClosed" > "$W/r1" 2>&1 & R1=$!
refused "a handler with other parameters" \
  'sed -i "s/SampleChange (VAR f: Form ; sender: MeanUi.Control)/SampleChange (VAR f: Form ; sender: I64)/" MeanForm.m9' \
  "SampleChange: cannot pass" > "$W/r2" 2>&1 & R2=$!
refused "a control without its arm" \
  'sed -i "/| ClearButton : MeanForm.ButtonClick/d" Mean.m9' \
  "not total (missing ClearButton)" > "$W/r3" 2>&1 & R3=$!
refused "a new control and a stale program" \
  'cp Mean.m9 old && sed -i "s/  Label Answer/  Button NewButton end  Label Answer/" Mean.form && "$FORM" Mean.form && mv old Mean.m9' \
  "not total (missing NewButton)" > "$W/r4" 2>&1 & R4=$!

for k in 1 2 3 4; do eval "wait \$R$k" || fail "form and code" "$W/r$k"; done

# every property compiles
mkdir "$W/every"; cp test/forms/*.m9 "$W/every"
( cd "$W/every" && "$M9C" -I "$HERE/src" -I . --make --dev -c Every.m9 ) > "$W/ev" 2>&1 || fail "Every.form's program does not compile" "$W/ev"

wait $L || fail "layout" "$W/layout"

# ---- both ----
wait $A || fail "building Mean for the desktop" "$W/b1"
wait $B || fail "building Mean for the web" "$W/b2"
n1=; w1=
if [ -n "${SHOTS:-}" ]; then mkdir -p "$SHOTS"; n1=$SHOTS/Mean-native.png; w1=$SHOTS/Mean-web.png; fi
sh test/native.sh build/native/Mean test/Mean.steps $n1 > "$W/native" 2> "$W/nerr" & A=$!
node test/browser.mjs build/web/Mean test/Mean.steps $w1 > "$W/web" 2> "$W/werr" & B=$!
wait $A || fail "Mean on the desktop" "$W/nerr"
wait $B || fail "Mean in the browser" "$W/werr"
for side in native web; do diff test/Mean.expect "$W/$side" || fail "Mean, $side: not what Mean.expect says"; done

cat "$W/layout"
echo "stage1: the bytes, $n mistakes in a form, 4 between form and code, and Mean on both sides, as expected"
