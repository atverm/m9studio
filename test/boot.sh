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
#   variant    in the page the primary button is Bootstrap's primary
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
"$W/pixels" "$W/web.png" 2 28 120 > "$W/px.button" 2>&1 || fail "reading the page's button" "$W/px.button"
read -r r g b < "$W/px.button"
[ $((r < 30 && g > 95 && g < 125 && b > 235)) = 1 ] || fail "the page's primary button: $r $g $b where 13 110 253 is wanted"
said="$said; the cards' corners, edges and header Bootstrap's in both pictures, the primary button in the page"

if [ -n "${M9_WINVM:-}" ] && command -v x86_64-w64-mingw32-gcc > /dev/null; then
  sh build-windows.sh test/boot/Boot.form > "$W/bw" 2>&1 || fail "building Boot for Windows" "$W/bw"
  sh test/winrun.sh Boot test/boot/Boot.steps > "$W/win" 2> "$W/werr2" || fail "Boot on $M9_WINVM" "$W/werr2"
  diff test/boot/Boot.expect "$W/win" > "$W/d" || fail "Boot on Windows: not what Boot.expect says" "$W/d"
  said="$said; the same lines on $M9_WINVM"
fi
echo "boot: $said"
echo "boot: ok"
