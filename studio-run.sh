#!/bin/sh
# studio-run.sh native|web|stop DIR FILE builds and runs DIR/FILE, a .form
# or a .project, for the designer, beside it: the answer comes at once, and DIR/build/ says
# how it goes.
#   run.state   building, running, ready (the page is built), failed,
#               done N (the program ended with status N), stopped
#   run.log     what the build, or the program, has written
#   run.url     a page with a server of its own (NAME.server beside it,
#               build-web.sh): the address of that server, which serves the
#               page and answers it; the state is then `serving' until stop
# One runs at a time: starting stops the one before.
set -e
WHAT=$1; DIR=$(cd "$2" && pwd); FILE=$3; NAME=${FILE%.*}   # absolute: the builds change folders
B=$DIR/build
HERE=$(cd "$(dirname "$0")" && pwd)
say () { echo "$1" > "$B/run.new"; mv "$B/run.new" "$B/run.state"; }

case $WHAT in
native|web)
  sh "$0" stop "$DIR" "$FILE"
  mkdir -p "$B"; : > "$B/run.log"; : > "$B/run.url"; say building
  # a group of its own, so that stop reaches all of it; macOS has no
  # setsid, and Perl's POSIX::setsid does the same there
  if command -v setsid > /dev/null; then
    setsid sh "$0" "go-$WHAT" "$DIR" "$FILE" > /dev/null 2>&1 < /dev/null &
  else
    perl -MPOSIX -e 'POSIX::setsid (); exec @ARGV' sh "$0" "go-$WHAT" "$DIR" "$FILE" > /dev/null 2>&1 < /dev/null &
  fi
  echo $! > "$B/run.pid" ;;
stop)
  [ -f "$B/run.pid" ] || exit 0
  case $(cat "$B/run.state") in
  building|running|serving)
    kill -- "-$(cat "$B/run.pid")" 2> /dev/null || :
    say stopped ;;
  esac
  rm -f "$B/run.pid" ;;
go-*)
  T=${WHAT#go-}
  if ! M9STUDIO_OUT=$B sh "$HERE/build-$T.sh" "${DIR%/}/$FILE" > "$B/run.log" 2>&1; then say failed; exit 0; fi
  if [ "$T" = web ]; then
    if [ ! -x "$B/web/$NAME.server" ]; then say ready; exit 0; fi
    # the program's own server, in the form's folder as the desktop program
    # runs there, with a token of its own: the page's address carries it
    cd "$DIR"
    M9SERVE_TOKEN=$(od -An -N24 -tx1 /dev/urandom | tr -d ' \n') M9STUDIO_BROWSER=none \
      sh "$HERE/m9serve.sh" "$B/web/$NAME" > "$B/serve.log" 2>&1 &
    u=; i=0
    while [ -z "$u" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i+1)); u=$(sed -n 2p "$B/serve.log"); done
    if [ -z "$u" ]; then cat "$B/serve.log" >> "$B/run.log"; say failed; exit 0; fi
    echo "$u" > "$B/run.url"
    echo "the page's own server: ${u%%#*}" >> "$B/run.log"
    say serving; wait; exit 0
  fi
  say running; rc=0
  # a line at a time, so that it is seen when it is written
  L=; if command -v stdbuf > /dev/null; then L="stdbuf -oL"; fi
  cd "$DIR"; $L "$B/native/$NAME" > "$B/run.log" 2>&1 || rc=$?
  say "done $rc" ;;
*) echo "usage: studio-run.sh native|web|stop DIR FILE" >&2; exit 2 ;;
esac
