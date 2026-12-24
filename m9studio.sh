#!/bin/sh
# m9studio.sh NAME.form|NAME.project [PORT] opens the form designer on a
# form, or on a program of several, in your web browser.  One that does not
# exist is a new one.  Ctrl-C ends it.
#
# It serves this machine only (127.0.0.1), and answers only the page that
# has this session's token.  It runs your program with your rights, as
# you would yourself.  M9STUDIO_BROWSER names a browser to start; `none'
# starts none.
set -e
[ $# -ge 1 ] && [ $# -le 2 ] || { echo "usage: m9studio.sh NAME.form|NAME.project [PORT]"; exit 2; }
case $1 in *.form) EXT=form ;; *.project) EXT=project ;; *) echo "m9studio.sh: $1 is not a .form or .project file"; exit 2 ;; esac
[ -d "$(dirname "$1")" ] || { echo "m9studio.sh: there is no folder $(dirname "$1")"; exit 2; }
NAME=$(basename "$1" ".$EXT")
case $NAME in [!A-Za-z]*|*[!A-Za-z0-9]*) echo "m9studio.sh: a name is letters and digits, beginning with a letter: $NAME"; exit 2 ;; esac
FORM=$(cd "$(dirname "$1")" && pwd)/$NAME.$EXT; PORT=${2:-8900}
cd "$(dirname "$0")"; HERE=$(pwd)
. ./m9env.sh
M9C=$(realpath "$M9C"); export M9C

BIN=$HERE/build/tools/m9studio
if [ ! -x "$BIN" ] || [ -n "$(find tools/m9studio.m9 src -newer "$BIN" -name '*.m9')" ]; then
  echo "m9studio.sh: building the designer"
  mkdir -p build/tools/m9studio.d
  ( cd build/tools/m9studio.d
    "$M9C" -I "$HERE/src" --make --dev -o m9studio "$HERE/tools/m9studio.m9" > log 2>&1 || { cat log; exit 1; }
    mv m9studio "$BIN" )
fi

M9STUDIO_TOKEN=$(od -An -N24 -tx1 /dev/urandom | tr -d ' \n'); export M9STUDIO_TOKEN
URL=http://127.0.0.1:$PORT/#$M9STUDIO_TOKEN
echo "m9studio.sh: $FORM"
echo "m9studio.sh: $URL"
B=${M9STUDIO_BROWSER:-$(command -v xdg-open || command -v open || echo none)}
if [ "$B" != none ]; then
  # through a file only you can read: a command line, others can see
  T=$HERE/build/tools/open.html
  ( umask 077; rm -f "$T"; printf '<meta http-equiv="refresh" content="0; url=%s">\n' "$URL" > "$T" )
  ( sleep 0.5; "$B" "$T" > /dev/null 2>&1 ) &
fi
exec "$BIN" "$HERE" "$FORM" "$PORT"
