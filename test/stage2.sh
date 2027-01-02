#!/bin/sh
# stage2 holds the claims for the designer.
#
#   edits      what each edit does to a form's text, and that a handler is
#              added to a module without changing another byte of it
#              (test/DesignerTest.m9)
#   door       the designer answers this machine only, and only a page
#              that has the session's token and comes from it
#   files      a form that is opened and saved is not changed; a program
#              that was not generated is not written over
#   palette    one of every control is put in a form with the mouse, set in
#              the inspector, and runs in the browser as it was drawn
#              (test/palette.mjs)
#   studio     a form is drawn, a handler written, and both run in the
#              browser and on the desktop (test/studio.mjs)
#
# SHOTS=DIR keeps pictures.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh; M9C=$(realpath "$M9C"); export M9C
[ -z "${SHOTS:-}" ] || { mkdir -p "$SHOTS"; SHOTS=$(realpath "$SHOTS"); export SHOTS; }
W=$(mktemp -d); XP=; SP=; TP=; RP=
trap 'for p in $SP $TP $RP $XP; do kill $p 2>/dev/null || :; done; wait; rm -rf "$W"' EXIT
fail () { echo "stage2: FAIL: $1"; [ ! -f "${2:-}" ] || cat "$2"; exit 1; }
port () { node -e "s=require('net').createServer().listen(0,'127.0.0.1',()=>{console.log(s.address().port);s.close()})"; }

edits () {
  mkdir "$W/ed"; cd "$W/ed"
  "$M9C" -I "$HERE/src" --make --dev -o t "$HERE/test/DesignerTest.m9" > log 2>&1 || { cat log; return 1; }
  ./t "$HERE/test/forms/Every.form" "$HERE/examples/MeanForm.m9"
}
( edits ) > "$W/edits" 2>&1 & E=$!
gcc test/closewin.c -lX11 -o "$W/closewin"

# ---- two designers: one on a new form, one on a copy of Mean ----
exec 9> "${TMPDIR:-/tmp}/m9studio-xvfb.lock"; flock 9
Xvfb -displayfd 3 -screen 0 800x600x24 -nolisten tcp -noreset 3>"$W/display" 9>&- 2>"$W/xvfb.log" & XP=$!   # as native.sh
i=0
until [ -s "$W/display" ] && xdotool getdisplaygeometry > /dev/null 2>&1; do
  i=$((i+1)); [ $i -lt 100 ] || fail "no Xvfb"; sleep 0.1
  DISPLAY=:$(cat "$W/display"); export DISPLAY
done
exec 9>&-
unset WAYLAND_DISPLAY; export GDK_BACKEND=x11     # GTK 3 tries Wayland first, even unnamed: a desktop session would get the window
mkdir "$W/new" "$W/mean" "$W/all"; cp test/all/check.png "$W/all"; cp examples/*.* "$W/mean"
export M9STUDIO_BROWSER=none
# started LOG: waits until a designer answers, and sets U to its address
started () {
  i=0
  until U=$(grep -o 'http://.*' "$1") && curl -s -o /dev/null "$U"; do
    i=$((i+1)); [ $i -lt 600 ] || fail "the designer does not start" "$1"; sleep 0.1
  done
}
P1=$(port); sh m9studio.sh "$W/new/Greet.form" "$P1" > "$W/s1" 2>&1 & SP=$!
started "$W/s1"; U1=$U
P2=$(port); sh m9studio.sh "$W/mean/Mean.form" "$P2" > "$W/s2" 2>&1 & TP=$!
started "$W/s2"; U2=$U
P3=$(port); sh m9studio.sh "$W/all/Many.form" "$P3" > "$W/s3" 2>&1 & RP=$!
started "$W/s3"; U3=$U

node test/studio.mjs "$U1" "$W/new" "$W/closewin" > "$W/studio" 2>&1 & N=$!
node test/palette.mjs "$U3" "$W/all" > "$W/palette" 2>&1 & Q=$!

# ---- the door ----
A=http://127.0.0.1:$P2; T=${U2#*#}
code () { curl -s -o "$W/body" -w '%{http_code}' "$@"; }
[ ${#T} = 48 ] && [ "$T" != "${U1#*#}" ] || fail "every session has a token of its own"
for p in open forms edit copy handler lex save run status; do
  [ "$(code -X POST -d '{}' "$A/api/$p")" = 403 ] || fail "/api/$p answers without the token" "$W/body"
  [ "$(code -X POST -d '{}' -H "X-M9-Token: ${T%?}" "$A/api/$p")" = 403 ] || fail "/api/$p answers part of the token" "$W/body"
  [ "$(code -X POST -d '{}' -H "X-M9-Token: $T" -H "Origin: http://127.0.0.1:$P1" "$A/api/$p")" = 403 ] || fail "/api/$p answers another page" "$W/body"
done
[ "$(code -X POST -d '{}' -H "X-M9-Token: $T" -H "Origin: $A" "$A/api/open")" = 200 ] || fail "the page itself is answered" "$W/body"
for f in / /studio/studio.js /gui/gui.js; do
  [ "$(code "$A$f")" = 200 ] || fail "$f is not served"
  ! grep -q "$T" "$W/body" || fail "$f gives the token away"
done
[ "$(code --path-as-is "$A/web/../../MeanForm.m9")" != 200 ] || fail "a file outside is served"
awk -v p="$(printf '%04X' "$P2")" '$4 == "0A" { split ($2, a, ":"); if (a[2] == p) print a[1] }' $(ls /proc/net/tcp /proc/net/tcp6 2> /dev/null) > "$W/ears"
[ "$(cat "$W/ears")" = 0100007F ] || fail "it listens elsewhere than on 127.0.0.1" "$W/ears"

# ---- files ----
# saved FIELDS...: opens, then saves what was opened
saved () {
  node -e '
    const [a, t] = process.argv.slice (1), h = { "X-M9-Token": t }
    const ask = (w, b) => fetch (a + "/api/" + w, { method: "POST", headers: h, body: JSON.stringify (b) }).then ((r) => r.json ())
    ask ("open", {}).then ((o) => ask ("save", { form: o.form, code: o.diskCode, diskForm: o.diskForm, diskCode: o.diskCode }))
      .then ((r) => console.log (JSON.stringify (r)))' "$A" "$T"
}
[ "$(saved)" = '{"saved":true,"verdict":""}' ] || fail "Mean.form is opened and saved"
# the files at the top of examples, which were copied: not its folders (Curve, Grid, Flock, Setup, ...)
X=; for d in examples/*/; do X="$X -x $(basename "$d")"; done
# shellcheck disable=SC2086 (folder names without blanks)
diff -r $X examples "$W/mean" > "$W/d" || fail "and nothing has changed" "$W/d"
echo 'MODULE Mean ; END Mean.' > "$W/mean/Mean.m9"
saved | grep -q 'was not generated' || fail "a program that is not ours is refused"
[ "$(cat "$W/mean/Mean.m9")" = 'MODULE Mean ; END Mean.' ] || fail "a program that is not ours is kept"

wait $E || fail "edits" "$W/edits"
wait $N || fail "the designer" "$W/studio"
wait $Q || fail "the palette" "$W/palette"
sh m9form.sh "$W/all/Many.form" > "$W/gen"; [ ! -s "$W/gen" ] || fail "m9form writes other bytes than the designer" "$W/gen"
# the project is an ordinary one: m9form has nothing to change in it
sh m9form.sh "$W/new/Greet.form" > "$W/gen"; [ ! -s "$W/gen" ] || fail "m9form writes other bytes than the designer" "$W/gen"
[ -z "$(ls "$W/new" | grep -v -e '^Greet.*m9$' -e '^Greet.form$' -e '^build$')" ] || fail "other files were left there"

cat "$W/edits"
sh test/numbers.sh > "$W/numbers" 2>&1 || fail "numbers under a comma locale" "$W/numbers"
sh test/keywords.sh > "$W/keywords" 2>&1 || fail "the IDE's keyword help against the language report" "$W/keywords"
sh test/figure.sh > "$W/figure" 2>&1 || fail "a chart's figure spec against Python's json, and its figure" "$W/figure"
sh test/curvespec.sh > "$W/curvespec" 2>&1 || fail "Curve's figure from its spec against Curve's own" "$W/curvespec"
sh test/curvetail.sh > "$W/curvetail" 2>&1 || fail "Curve's new hours against a full download by m9curve's modules" "$W/curvetail"
rc=0; sh test/curvefetch.sh > "$W/curvefetch" 2>&1 || rc=$?
[ $rc = 0 ] || [ $rc = 77 ] || fail "when Curve reads its data again" "$W/curvefetch"
sh test/chartdata.sh > "$W/chartdata" 2>&1 || fail "the chart editor's table of values against chartdata.py" "$W/chartdata"
rc=0; sh test/globe.sh > "$W/globe" 2>&1 || rc=$?
[ $rc = 0 ] || [ $rc = 77 ] || fail "the map's globe against PROJ" "$W/globe"
rc=0; sh test/heat.sh > "$W/heat" 2>&1 || rc=$?
[ $rc = 0 ] || [ $rc = 77 ] || fail "the map's colour layer against PROJ, numpy and matplotlib" "$W/heat"
rc=0; sh test/grid.sh > "$W/grid" 2>&1 || rc=$?
[ $rc = 0 ] || [ $rc = 77 ] || fail "the Grid example's reader against Python's zarr" "$W/grid"
rc=0; sh test/scatter.sh > "$W/scatter" 2>&1 || rc=$?
[ $rc = 0 ] || [ $rc = 77 ] || fail "a figure's regressions and Taylor diagram against scipy and numpy" "$W/scatter"
echo "stage2: the door, the files, and a form drawn, one of every control, run on both sides and edited by hand; $(tail -1 "$W/numbers" | sed 's/^numbers: //'); $(tail -1 "$W/keywords" | sed 's/^keywords: //'); $(head -1 "$W/figure" | sed 's/^figure: //'); $(tail -1 "$W/curvespec" | sed 's/^curvespec: //'); $(tail -1 "$W/curvetail"); $(tail -1 "$W/curvefetch"); $(tail -1 "$W/chartdata" | sed 's/^chartdata: //'); $(tail -1 "$W/globe" | sed 's/^globe: //'); $(tail -1 "$W/heat" | sed 's/^heat: //'); $(tail -1 "$W/grid" | sed 's/^grid: //'); $(tail -1 "$W/scatter" | sed 's/^scatter: //'), as expected"
