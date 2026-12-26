#!/bin/sh
# boot.sh holds Bootstrap's look (docs/style-plan.md, steps 1 and 4 for
# the card) with test/boot/Boot.form, a form of Style = Bootstrap:
#   lines      Boot prints Boot.expect on the desktop, in a page and on the
#              Windows M9_WINVM names: the cards' headers, the style and
#              the variants read back, and the clicks on its buttons
#   cards      in a picture of each, the cards are Bootstrap 5.3's: a
#              corner pixel shows the body (the corner is round), the
#              edges the border, the header its ground and its line, the
#              card without a header the body under its top edge, and
#              the window around them Bootstrap's body
#   buttons    in both pictures the primary button's ground, the outlined
#              one's border and inside are Bootstrap's (the desktop draws
#              them); the keyboard presses them: Enter the default, Escape
#              the cancel, Space the one Tab reached
#   dark       the same steps on a dark desktop (GTK_THEME) and a dark page:
#              the same lines, and nine points of each picture dark
#              Bootstrap's: the body, a card, the header, a button, the
#              track, an alert, the navbar, a field's border
#   bootstrap  the page against Bootstrap's own, light and dark: every
#              variant in its states, the card, a field (test/bootcss.mjs,
#              Bootstrap's CSS from tools/bootstrap.sh)
# The colours are Bootstrap 5.3's, their translucent ones flattened over
# its body (#fff): border rgba(0,0,0,.175) = 210 210 211, the header's
# ground rgba(33,37,41,.03) = 248 248 249, primary #0d6efd.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
W=$(mktemp -d)
fail () { echo "boot: FAIL: $1"; [ ! -f "${2:-}" ] || head -30 "$2"; exit 1; }
sh m9form.sh test/boot/Boot.form > "$W/gen" 2>&1 || fail "m9form on Boot.form" "$W/gen"
[ ! -s "$W/gen" ] || fail "test/boot: what m9form writes is not what is committed" "$W/gen"
( cd "$W" && "$M9C" --make -o pixels "$HERE/test/boot/Pixels.m9" ) > "$W/px.log" 2>&1 || fail "building Pixels" "$W/px.log"
sh build-native.sh test/boot/Boot.form > "$W/b1" 2>&1 & A=$!
sh build-web.sh test/boot/Boot.form > "$W/b2" 2>&1 & B=$!
wait $A || fail "building Boot for the desktop" "$W/b1"
wait $B || fail "building Boot for the web" "$W/b2"
sh test/native.sh build/native/Boot test/boot/Boot.steps "$W/native.png" > "$W/native" 2> "$W/nerr" || fail "Boot on the desktop" "$W/nerr"
node test/browser.mjs build/web/Boot test/boot/Boot.steps "$W/web.png" > "$W/web" 2> "$W/werr" || fail "Boot in the browser" "$W/werr"
for side in native web; do diff test/boot/Boot.expect "$W/$side" > "$W/d" || fail "Boot, $side: not what Boot.expect says" "$W/d"; done
said="$(wc -l < test/boot/Boot.expect) lines on the desktop and in a page"

check () {       # check PICTURE SCALE SIDE: the points, their colours
  side=$3
  "$W/pixels" "$1" "$2" 12 12  180 12  12 100  180 26  180 43  300 60  12 174  180 174  180 180  6 6  180 168 > "$W/px.$side" 2>&1 ||
    fail "reading the picture of the $side" "$W/px.$side"
  n=0
  while read -r r g b; do
    n=$((n+1))
    case $n in
    1|7) want="255 255 255"; tol=3;  what="a card's corner, round: the body" ;;
    2|3|8) want="210 210 211"; tol=12; what="a card's edge: the border" ;;
    4) want="248 248 249"; tol=3;  what="the header's ground" ;;
    5) want="210 210 211"; tol=12; what="the header's line" ;;
    6|9) want="255 255 255"; tol=3;  what="a card's inside: the body" ;;
    10|11) want="255 255 255"; tol=3; what="the window around the cards: Bootstrap's body" ;;
    esac
    set -- $want
    for got in "$r:$1" "$g:$2" "$b:$3"; do
      d=$(( ${got%%:*} - ${got##*:} )); [ $d -ge 0 ] || d=$(( -d ))
      [ $d -le $tol ] || fail "the $side, point $n, $what: $r $g $b where $want is wanted (within $tol)" "$W/px.$side"
    done
  done < "$W/px.$side"
  [ $n -eq 11 ] || fail "the $side: $n points read" "$W/px.$side"
}
check "$W/native.png" 1 desktop
check "$W/web.png" 2 page
# the buttons, drawn on the desktop: Save filled primary, Undo outlined secondary
buttons () {     # buttons PICTURE SCALE SIDE
  "$W/pixels" "$1" "$2" 28 120  152 116  120 124  300 326  20 326  100 240  200 350  200 342  16 394  340 420  88 392  158 388  21 131  124 74  14 461  142 466  222 466 > "$W/btn.$3" 2>&1 || fail "reading the $3's buttons" "$W/btn.$3"
  n=0
  while read -r r g b; do
    n=$((n+1))
    case $n in
    1) want="13 110 253"; what="the primary button's ground" ;;
    2) want="108 117 125"; what="the outlined secondary button's border" ;;
    3) want="255 255 255"; what="the outlined button's inside: the body" ;;
    4) want="233 236 239"; what="the progress bar's track" ;;
    5) want="13 110 253"; what="the progress bar's bar" ;;
    6) want="222 226 230"; what="the active tab's border, above" ;;
    7) want="209 231 221"; what="the success alert's ground" ;;
    8) want="163 207 187"; what="the success alert's border" ;;
    9) want="13 110 253"; what="the primary badge's ground" ;;
    10) want="248 249 250"; what="the navbar's ground" ;;
    11) want="25 135 84"; what="the small success button's ground" ;;
    12) want="220 53 69"; what="the large danger button's ground" ;;
    13) want="152 194 254"; what="the focus ring outside the primary button Tab reached: its colour at .5" ;;
    14) want="222 226 230"; what="the field's border at rest" ;;
    15) want="13 110 253"; what="the ticked check box" ;;
    16) want="13 110 253"; what="the chosen radio button, beside its dot" ;;
    17) want="255 255 255"; what="the other radio button, off: the body" ;;
    esac
    set -- $want
    for got in "$r:$1" "$g:$2" "$b:$3"; do
      d=$(( ${got%%:*} - ${got##*:} )); [ $d -ge 0 ] || d=$(( -d ))
      [ $d -le 3 ] || fail "the $side's buttons, $what: $r $g $b where $want is wanted (within 3)" "$W/btn.$side"
    done
  done < "$W/btn.$side"
  [ $n -eq 17 ] || fail "the $side's buttons: $n points read"
}
side=desktop; buttons "$W/native.png" 1 desktop
side=page; buttons "$W/web.png" 2 page
# the alert closed: its place is the body again, in the second pictures
for pic in "$W/native2.png:1:desktop" "$W/web2.png:2:page"; do
  "$W/pixels" "${pic%%:*}" "$(echo "$pic" | cut -d: -f2)" 200 350 > "$W/gone" 2>&1 || fail "reading the second picture of the ${pic##*:}" "$W/gone"
  [ "$(cat "$W/gone")" = "255 255 255" ] || fail "the ${pic##*:}: the closed alert is still seen ($(cat "$W/gone"))"
done
said="$said; the cards' corners, edges and header and the buttons Bootstrap's in both pictures"

# dark: the same steps with the desktop's GTK theme dark and the page's
# scheme dark, the same lines, and Bootstrap 5.3's dark colours in both
# pictures (translucent ones flattened over its dark body #212529)
GTK_THEME=Adwaita:dark sh test/native.sh build/native/Boot test/boot/Boot.steps "$W/dnative.png" > "$W/dn" 2> "$W/dnerr" || fail "Boot on the dark desktop" "$W/dnerr"
M9_DARK=1 node test/browser.mjs build/web/Boot test/boot/Boot.steps "$W/dweb.png" > "$W/dw" 2> "$W/dwerr" || fail "Boot in the dark page" "$W/dwerr"
for side in dn dw; do diff test/boot/Boot.expect "$W/$side" > "$W/d" || fail "Boot, $side (dark): not what Boot.expect says" "$W/d"; done
dark () {        # dark PICTURE SCALE SIDE
  "$W/pixels" "$1" "$2" 6 6  12 12  180 12  180 26  28 120  300 326  200 350  340 420  124 74 > "$W/dk.$3" 2>&1 || fail "reading the dark $3" "$W/dk.$3"
  n=0
  while read -r r g b; do
    n=$((n+1))
    case $n in
    1|2) want="33 37 41"; what="the body (and a card's round corner)" ;;
    3) want="66 70 73"; what="a card's edge" ;;
    4) want="39 43 47"; what="the header's ground" ;;
    5) want="13 110 253"; what="the primary button" ;;
    6) want="52 58 64"; what="the progress bar's track" ;;
    7) want="5 27 17"; what="the success alert's ground" ;;
    8) want="43 48 53"; what="the navbar's ground" ;;
    9) want="73 80 87"; what="the field's border" ;;
    esac
    set -- $want
    for got in "$r:$1" "$g:$2" "$b:$3"; do
      d=$(( ${got%%:*} - ${got##*:} )); [ $d -ge 0 ] || d=$(( -d ))
      [ $d -le 3 ] || fail "the dark $side, $what: $r $g $b where $want is wanted (within 3)" "$W/dk.$side"
    done
  done < "$W/dk.$side"
  [ $n -eq 9 ] || fail "the dark $side: $n points read"
}
side=desktop; dark "$W/dnative.png" 1 desktop
side=page; dark "$W/dweb.png" 2 page
said="$said; dark, the same lines and Bootstrap's dark colours in both pictures"

# Bootstrap itself, the oracle: its own page and ours in Chromium, light and dark
rc=0; sh tools/bootstrap.sh > "$W/bs" 2>&1 || rc=$?
if [ $rc -eq 77 ]; then said="$said; Bootstrap's own page skipped (no npm to fetch it)"
else
  [ $rc -eq 0 ] || fail "fetching Bootstrap's CSS" "$W/bs"
  node test/bootcss.mjs build/web/Boot build/bootstrap/bootstrap.min.css > "$W/css" 2>&1 || fail "the page against Bootstrap's own" "$W/css"
  said="$said; $(tail -1 "$W/css" | sed 's/^bootcss: //')"
fi

if [ -n "${M9_WINVM:-}" ] && command -v x86_64-w64-mingw32-gcc > /dev/null; then
  sh build-windows.sh test/boot/Boot.form > "$W/bw" 2>&1 || fail "building Boot for Windows" "$W/bw"
  sh test/winrun.sh Boot test/boot/Boot.steps > "$W/win" 2> "$W/werr2" || fail "Boot on $M9_WINVM" "$W/werr2"
  diff test/boot/Boot.expect "$W/win" > "$W/d" || fail "Boot on Windows: not what Boot.expect says" "$W/d"
  said="$said; the same lines on $M9_WINVM"
fi
echo "boot: $said"
echo "boot: ok"
