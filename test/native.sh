#!/bin/sh
# native.sh PROG STEPS [SHOT] runs a desktop program on a virtual display
# of its own, feeds it STEPS with a mouse and a keyboard, closes its
# window, and prints what the program printed.  Its stderr goes to
# stderr.  browser.mjs reads the same STEPS:
#   click X Y    in the window's inside     type TEXT
#   key NAME     Tab, space, End            all          select all
#   lines N      wait until the program has printed N lines
#   shot         a picture, when SHOT names one
set -e
PROG=$(realpath "$1"); STEPS=$(realpath "$2"); SHOT=${3:-}
HERE=$(cd "$(dirname "$0")" && pwd)
W=$(mktemp -d); XP=; PP=
trap '[ -z "$PP" ] || kill $PP 2>/dev/null || :; [ -z "$XP" ] || kill $XP 2>/dev/null || :; rm -rf "$W"' EXIT
fail () { echo "native: FAIL: $1" >&2; cat "$W/out" "$W/err" >&2; exit 1; }

gcc "$HERE/closewin.c" -lX11 -o "$W/closewin"
Xvfb -displayfd 3 -screen 0 800x600x24 -nolisten tcp 3>"$W/display" 2>/dev/null & XP=$!
i=0; while [ ! -s "$W/display" ]; do i=$((i+1)); [ $i -lt 100 ] || fail "no Xvfb"; sleep 0.1; done
DISPLAY=:$(cat "$W/display"); export DISPLAY; unset WAYLAND_DISPLAY

"$PROG" > "$W/out" 2>"$W/err" & PP=$!
WIN=$(timeout 15 xdotool search --sync --onlyvisible --name '^M9' | head -1) || :
[ -n "$WIN" ] || fail "no window"
xdotool windowfocus --sync "$WIN" 2>/dev/null || :

while read -r step arg; do
  case $step in
  click) xdotool mousemove --window "$WIN" $arg click 1 ;;
  type)  xdotool type --delay 5 -- "$arg" ;;
  key)   xdotool key "$arg" ;;
  all)   xdotool key ctrl+a ;;
  lines) i=0
         while [ "$(wc -l < "$W/out")" -lt "$arg" ]; do
           i=$((i+1)); [ $i -lt 100 ] || fail "no line $arg"; sleep 0.05
         done ;;
  shot)  [ -z "$SHOT" ] || { sleep 0.3; import -window "$WIN" "$SHOT"; } ;;
  *)     fail "no such step: $step" ;;
  esac
done < "$STEPS"

"$W/closewin" "$WIN"
i=0; while kill -0 $PP 2>/dev/null; do i=$((i+1)); [ $i -lt 100 ] || fail "closing the window did not end the program"; sleep 0.05; done
rc=0; wait $PP || rc=$?; PP=
[ $rc -eq 0 ] || fail "exit status $rc"
cat "$W/err" >&2; cat "$W/out"
