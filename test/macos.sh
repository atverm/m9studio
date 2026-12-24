#!/bin/sh
# macos builds the form with one of every control on a Mac and holds what it
# prints by itself to test/all/All.expect: every property set and read back,
# and the timer.  Then it clicks the button Go and types in Field, and says
# whether the program heard: it does not fail on that, for macOS lets a
# program use the mouse only where somebody has allowed it.
#
# .github/workflows/macos.yml runs it.  SHOTS=DIR keeps a picture and the
# output.
set -e
cd "$(dirname "$0")/.."
[ "$(uname)" = Darwin ] || { echo "macos: skipped: this is no Mac"; exit 77; }
SHOTS=${SHOTS:-build/shots}; mkdir -p "$SHOTS"; O=$SHOTS/output.txt
PP=; trap '[ -z "$PP" ] || kill $PP 2>/dev/null || :' EXIT
fail () { echo "macos: FAIL: $1"; [ ! -f "$O" ] || tail -20 "$O"; [ ! -f "$SHOTS/errors.txt" ] || tail -20 "$SHOTS/errors.txt"; exit 1; }

sh build-native.sh test/all/All.form
clang -w test/macmouse.c -framework ApplicationServices -o build/macmouse
build/native/All > "$O" 2> "$SHOTS/errors.txt" & PP=$!
i=0
until grep -q '^three ticks' "$O"; do
  i=$((i+1)); [ $i -lt 100 ] || break
  kill -0 $PP 2>/dev/null || { PP=; fail "the program ended"; }
  sleep 0.2
done
screencapture -x "$SHOTS/screen.png" || echo "macos: no picture"
# where the focus is at the start is the window manager's affair
sed '/^three ticks/,$d' test/all/All.expect | grep -v '^enter Field' > "$SHOTS/wanted.txt"
sed '/^three ticks/,$d' "$O" | grep -v '^enter Field' > "$SHOTS/got.txt"
rc=0; diff "$SHOTS/wanted.txt" "$SHOTS/got.txt" || rc=1
grep -q '^three ticks' "$O" || { echo "the timer was not heard"; rc=1; }

build/macmouse $PP 82 45 620 480 abc || echo "macos: the mouse could not be used"
sleep 1
build/macmouse $PP 200 45 620 480 "" || :
sleep 1; screencapture -x "$SHOTS/after.png" || :
echo "after typing and a click:"; sed '1,/^three ticks/d' "$O" | head -20
# small, in the log, for who cannot fetch the artifact
if [ -n "${CI:-}" ] && [ -f "$SHOTS/after.png" ]; then
  sips -s format jpeg -s formatOptions 60 -Z 1100 "$SHOTS/after.png" --out "$SHOTS/small.jpg" > /dev/null
  echo "picture:"; base64 -b 200 -i "$SHOTS/small.jpg"; echo "end of picture"
fi
[ $rc -eq 0 ] || fail "not what All.expect says"
echo "macos: $(wc -l < "$SHOTS/wanted.txt" | tr -d ' ') lines, as expected"
