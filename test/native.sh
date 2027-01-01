#!/bin/sh
# native.sh PROG STEPS [SHOT] runs a desktop program on a virtual display
# of its own, feeds it STEPS with a mouse and a keyboard, closes its
# window, and prints what the program printed.  Its stderr goes to
# stderr.  browser.mjs reads the same STEPS:
#   click X Y    in the window's inside     type TEXT
#   rclick X Y   with the right button      drag X Y X2 Y2
#   wheel X Y N  the wheel turned N times there, away from the user (N < 0: towards)
#   sclick X Y   with Shift held             move X Y     the mouse there, no button
#   dblclick X Y twice
#   key NAME     Tab, space, End, Control+Q all          select all
#   choose FILE  in the dialog for opening: a file beside STEPS
#   save FILE    in the one for saving: in a folder of this run's own,
#                and what it holds is printed at the end
#   saveto FILE  in the one for saving: beside STEPS, in the copy
#   savehere NAME in the one for saving: only a name, so the file goes in
#                the folder the dialog opened in
#   resize W H   make the window's inside this large
#   moveto X Y   put the window at X Y on the screen
#   lines N      wait until the program has printed N lines
#   until TEXT   wait until it has printed this line, since the last `until'
#   none PATTERN fail if a line it has printed so far matches (grep -E)
#   select X Y N the N-th choice, from 0, of the combo or list at X Y (page)
#   shell WORDS  a command, in the folder STEPS stands in (desktop)
#   desktop STEP, page STEP, linux STEP, windows STEP   only there
#   offset X Y   where the window's inside begins (desktop: a menu is above it)
#   window TITLE from here on, what is in this window, once it is seen;
#                without a title, the main one
#   gone         wait until that window is not seen, and go to the main one
#   close        close it as a user does
#   shot         a picture, when SHOT names one
#   clip FILE    the text of FILE, beside the steps, on the clipboard, as if copied (Linux)
#                in another program
set -e
PROG=$(realpath "$1"); STEPS=$(realpath "$2"); SHOT=${3:-}
HERE=$(cd "$(dirname "$0")" && pwd)
W=$(mktemp -d); XP=; PP=; CP=
trap '[ -z "$PP" ] || kill $PP 2>/dev/null || :; [ -z "$CP" ] || kill $CP 2>/dev/null || :; [ -z "$XP" ] || { kill $XP 2>/dev/null; wait $XP 2>/dev/null; } || :; rm -rf "$W"' EXIT
fail () { echo "native: FAIL: $1" >&2; cat "$W/out" "$W/err" >&2; server >&2; exit 1; }
# what the X server was doing, for a failure: a window that could not be
# opened was seen in full rounds now and then (2026-12-26), never alone
server () {
  [ -n "$XP" ] || return 0
  if kill -0 "$XP" 2> /dev/null; then s=alive; else s=gone; fi
  if xdotool getdisplaygeometry > /dev/null 2>&1; then a=answers; else a="does not answer"; fi
  echo "native: the X server $XP on ${DISPLAY:-no display} is $s, and $DISPLAY $a; its messages:"
  tail -5 "$W/xvfb.log" 2> /dev/null || :
}

gcc "$HERE/closewin.c" -lX11 -o "$W/closewin"
gcc "$HERE/setclip.c" -lX11 -o "$W/setclip"
gcc "$HERE/fkey.c" -lX11 -lXtst -o "$W/fkey"
# Two servers that start together can both take the same display, so they
# start one after another, and one has started when it answers.
exec 9> "${TMPDIR:-/tmp}/m9studio-xvfb.lock"; flock 9
# -noreset: by default a server starts again when its last client leaves,
# and the check below is a client that leaves before the program comes
Xvfb -displayfd 3 -screen 0 800x600x24 -nolisten tcp -noreset 3>"$W/display" 9>&- 2>"$W/xvfb.log" & XP=$!
i=0
# The number is whole once its line has ended: ":1" read from a ":12" that
# is still being written names another test's server, or none.
until [ "$(wc -l < "$W/display")" -ge 1 ] && DISPLAY=:$(head -1 "$W/display") xdotool getdisplaygeometry > /dev/null 2>&1; do
  i=$((i+1)); [ $i -lt 100 ] || fail "no Xvfb"; sleep 0.1
done
DISPLAY=:$(head -1 "$W/display"); export DISPLAY
# the server that answered lives (this Xvfb writes no lock file to check
# which server it was)
kill -0 "$XP" 2> /dev/null || fail "the X server ended as it started"
exec 9>&-
unset WAYLAND_DISPLAY; export GDK_BACKEND=x11     # GTK 3 tries Wayland first, even unnamed: a desktop session would get the window
# One font on every machine: the places in the steps are measured with
# DejaVu Sans (Ubuntu 24.04's sans), and Noto Sans moves them.  The
# system's own fontconfig stays; DejaVu comes first where it is there.
cat > "$W/fonts.conf" <<'FC'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
  <alias binding="strong"><family>sans-serif</family><prefer><family>DejaVu Sans</family></prefer></alias>
  <alias binding="strong"><family>Sans</family><prefer><family>DejaVu Sans</family></prefer></alias>
  <alias binding="strong"><family>monospace</family><prefer><family>DejaVu Sans Mono</family></prefer></alias>
</fontconfig>
FC
FONTCONFIG_FILE=$W/fonts.conf; export FONTCONFIG_FILE

case $PROG in
*.exe) # under Wine, whose folder is made once
  export WINEPREFIX="${WINEPREFIX:-$PWD/build/wine}" WINEDEBUG=-all WINEDLLOVERRIDES='mscoree=;mshtml='
  mkdir -p "$WINEPREFIX" "/run/user/$(id -u)" 2>/dev/null || :     # Ubuntu's 9.0 aborts without the last
  WINE=$(command -v wine64 || echo /usr/lib/wine/wine64)
  [ -f "$WINEPREFIX/system.reg" ] || "$WINE" wineboot -i > "$W/err" 2>&1 || fail "wineboot"
  (cd "$(dirname "$PROG")" && exec "$WINE" "$(basename "$PROG")") > "$W/out" 2>"$W/err" & PP=$! ;;
*) "$PROG" > "$W/out" 2>"$W/err" & PP=$! ;;
esac
# seek SECONDS NAME [head] answers the window seen by that name, the last of
# them, or with `head' the first.
# xdotool ends with an error when a window goes while it walks through
# them all, as Wine's do, so it is asked again and again.
seek () {
  _n=$(($1 * 10))
  until _w=$(xdotool search --onlyvisible --name "$2" 2>/dev/null | ${3:-tail} -1); [ -n "$_w" ]; do
    _n=$((_n-1)); [ $_n -gt 0 ] || return 0; sleep 0.1
  done
  echo "$_w"
}
# GTK 3 can show a window and put another in its place a moment later: the
# main window is the one found twice in a row, a fifth of a second apart,
# that still answers.  (A step on a window that went ends the run with an
# X error and no word of why.)
WIN=$(seek 40 '^M9' head); i=0
while [ -n "$WIN" ] && [ $i -lt 20 ]; do
  sleep 0.2; AGAIN=$(seek 10 '^M9' head)
  [ "$AGAIN" != "$WIN" ] || ! xwininfo -id "$WIN" > /dev/null 2>&1 || break
  WIN=$AGAIN; i=$((i+1))
done
[ -n "$WIN" ] || fail "no window"
MAIN=$WIN
xdotool windowfocus --sync "$WIN" 2>/dev/null || :

OX=0; OY=0; MX=0; MY=0; SEEN=0
to () { xdotool mousemove --window "$WIN" $(($1 + OX)) $(($2 + OY)); }
# As long as a finger takes.  With no time between, the first click in a
# memo reached the LCL release first, and it then kept the mouse: 16 of 16
# next clicks were lost, and none of 16 with 40 ms.
press () { xdotool mousedown $1; sleep 0.04; xdotool mouseup $1; }
# a file dialog; in GTK's, Ctrl+L asks for the whole name
dialog () {
  D=$(seek 10 "$1"); [ -n "$D" ] || fail "no dialog $1"
  sleep 0.3; xdotool windowfocus --sync "$D" 2>/dev/null || :
  file=$2
  case $PROG in
  *.exe) xdotool key ctrl+a; file=Z:$(echo "$2" | tr / '\\') ;;
  *) if [ -n "${3:-}" ]; then xdotool key ctrl+a; else xdotool key ctrl+l; sleep 0.3; fi ;;
  esac
  xdotool type --delay 40 -- "$file"; sleep 0.3; xdotool key Return; sleep 0.3
  # GTK 3 choosing a folder goes into it on Return and stays open: the
  # second Return is its button, which takes the folder it is in.
  if xdotool search --onlyvisible --name "$1" 2>/dev/null | grep -qx "$D"; then
    xdotool key Return; sleep 0.3
  fi
  xdotool windowfocus --sync "$WIN" 2>/dev/null || :
}
while read -r step arg; do
  case $step in
  page) continue ;;
  desktop) step=${arg%% *}; arg=${arg#* } ;;
  linux) case $PROG in *.exe) continue ;; esac; step=${arg%% *}; arg=${arg#* } ;;
  windows) case $PROG in *.exe) ;; *) continue ;; esac; step=${arg%% *}; arg=${arg#* } ;;
  esac
  case $step in
  window) if [ -z "$arg" ]; then WIN=$MAIN; OX=$MX; OY=$MY; else
            OX=0; OY=0
            WIN=$(seek 10 "^$arg\$")
            [ -n "$WIN" ] || fail "no window $arg"
          fi
          sleep 0.3; xdotool windowfocus --sync "$WIN" 2>/dev/null || : ;;
  gone)   i=0
          while xwininfo -id "$WIN" 2>/dev/null | grep -q IsViewable; do
            i=$((i+1)); [ $i -lt 100 ] || fail "a window is still seen"; sleep 0.05
          done
          WIN=$MAIN; OX=$MX; OY=$MY; sleep 0.2; xdotool windowfocus --sync "$WIN" 2>/dev/null || : ;;
  close)  "$W/closewin" "$WIN" ||
            fail "window $WIN cannot be closed; there are: $(for x in $(xdotool search --name '.' 2>/dev/null); do echo "$x $(xdotool getwindowname "$x" 2>/dev/null),"; done | tr '\n' ' ')" ;;
  offset) OX=${arg% *}; OY=${arg#* }; [ "$WIN" != "$MAIN" ] || { MX=$OX; MY=$OY; } ;;
  click) to $arg; press 1 ;;
  move)  to $arg; sleep 0.2 ;;
  sclick) to $arg; xdotool keydown shift; press 1; xdotool keyup shift ;;
  dblclick) to $arg; press 1; sleep 0.05; press 1; sleep 0.2 ;;
  rclick) to $arg; press 3; sleep 0.2 ;;
  wheel) set -- $arg; to $1 $2; b=4; n=$3; [ "$n" -ge 0 ] || { b=5; n=$((-n)); }
         while [ "$n" -gt 0 ]; do xdotool click $b; sleep 0.15; n=$((n-1)); done ;;
  drag)  set -- $arg; to $1 $2; xdotool mousedown 1; sleep 0.05
         to $(( ($1+$3)/2 )) $(( ($2+$4)/2 )); sleep 0.1; to $3 $4; sleep 0.1; xdotool mouseup 1; sleep 0.1 ;;
  wait)  sleep "$arg" ;;
  choose) dialog 'Open|Select Folder' "$(dirname "$STEPS")/$arg" ;;
  save)  mkdir -p "$W/save"; dialog 'Save' "$W/save/$arg" all ;;
  saveto) dialog 'Save' "$(dirname "$STEPS")/$arg" all ;;     # beside the steps, in the copy
  savehere) dialog 'Save' "$arg" all ;;                        # where the dialog opened
  type)  xdotool type --delay 40 -- "$arg" ;;
  key)   # an F key by fkey: xdotool can hold Alt for one
         f=$arg; m=; case $f in Control+*) m=ctrl; f=${f#Control+} ;; esac; case $f in Shift+*) m="$m shift"; f=${f#Shift+} ;; esac
         case $f in F[1-9]|F1[0-2]) "$W/fkey" "${f#F}" $m; continue ;; esac
         xdotool key "$(echo "$arg" | sed 's/Control/ctrl/; s/Arrow//; s/Enter/Return/; s/Backspace/BackSpace/')" ;;
  all)   xdotool key ctrl+a ;;
  resize) xdotool windowsize --sync "$WIN" $arg; sleep 0.3 ;;   # no window manager: it is the inside
  moveto) xdotool windowmove --sync "$WIN" $arg; sleep 0.3 ;;   # the window's place on the screen
  lines) i=0
         while [ "$(wc -l < "$W/out")" -lt "$arg" ]; do
           i=$((i+1)); [ $i -lt 100 ] || fail "no line $arg"; sleep 0.05
         done ;;
  until) i=0
         while at=$(tail -n +$((SEEN+1)) "$W/out" | grep -nxF -- "$arg" | head -1 | cut -d: -f1); [ -z "$at" ]; do
           i=$((i+1)); [ $i -lt "${PATIENCE:-900}" ] || fail "it never said: $arg"; sleep 0.1
           # a program that says it and ends at once (a window's Cancel) is
           # read once more before it is held to have ended without it
           kill -0 $PP 2>/dev/null || tail -n +$((SEEN+1)) "$W/out" | grep -qxF -- "$arg" || fail "it ended before it said: $arg"
         done
         SEEN=$((SEEN+at)) ;;
  none)  ! grep -q -E -- "$arg" "$W/out" || fail "it said what it must not: $arg" ;;
  shell) (cd "$(dirname "$STEPS")" && sh -c "$arg") || fail "$arg" ;;
  clip)  [ -z "$CP" ] || kill $CP 2>/dev/null || :
         "$W/setclip" "$(dirname "$STEPS")/$arg" & CP=$!; sleep 0.3 ;;
  shot)  [ -z "$SHOT" ] || { sleep 0.3; import -window "$WIN" "$SHOT"; SHOT=${SHOT%.png}2.png; } ;;
  *)     fail "no such step: $step" ;;
  esac
done < "$STEPS"

# steps that end the program may be ending it now, so its window may be gone
[ ! -d "/proc/$PP" ] || "$W/closewin" "$MAIN" 2>/dev/null || :
i=0; while kill -0 $PP 2>/dev/null; do i=$((i+1)); [ $i -lt 100 ] || fail "closing the window did not end the program"; sleep 0.05; done
for f in "$W"/save/*; do [ ! -f "$f" ] || printf 'file %s: %s\n' "${f##*/}" "$(cat "$f")" >> "$W/out"; done
rc=0; wait $PP || rc=$?; PP=
[ $rc -eq 0 ] || fail "exit status $rc"
cat "$W/err" >&2; tr -d '\r' < "$W/out"
