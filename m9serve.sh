#!/bin/sh
# m9serve.sh DIR shows the page in DIR, which build-web.sh made, in your web
# browser: a file: address will not do, for a page may not load
# WebAssembly from one.  It serves this machine only.  Ctrl-C ends it.
# M9STUDIO_BROWSER names a browser to start; `none' starts none.
# A page with data controls asks m9serve for its rows: DIR.data, beside the
# folder, says which statements, and the session's token is made here.  It
# needs SQLite's library and libpq to be built.
# A program with a server half of its own has DIR.server beside the folder
# (build-web.sh): that is run in m9serve's place, with the same arguments.
set -e
[ $# -eq 1 ] && [ -f "$1/index.html" ] || { echo "usage: m9serve.sh DIR, a folder that build-web.sh made"; exit 2; }
DIR=$(realpath "$1")
WAS=$(pwd)                         # where SQLite's files are, as for a program on the desktop
cd "$(dirname "$0")"; HERE=$(pwd)
BIN=$HERE/build/tools/m9serve
if [ -x "$DIR.server" ]; then BIN=$DIR.server
elif [ ! -x "$BIN" ] || [ -n "$(find tools/m9serve.m9 src/Serve.m9 src/DataCore.m9 src/DataSqlite.m9 src/DataPg.m9 -newer "$BIN")" ]; then
  . ./m9env.sh
  mkdir -p build/tools/m9serve.d; cd build/tools/m9serve.d
  "$M9C" -I "$HERE/src" --make --dev -o m9serve "$HERE/tools/m9serve.m9" > log 2>&1 || { cat log; exit 1; }
  mv m9serve "$BIN"
fi
[ -n "${M9SERVE_TOKEN:-}" ] || M9SERVE_TOKEN=$(od -An -N24 -tx1 /dev/urandom | tr -d ' \n')
export M9SERVE_TOKEN
B=${M9STUDIO_BROWSER:-$(command -v xdg-open || command -v open || echo none)}
cd "$WAS"
if [ "$B" = none ]; then exec "$BIN" "$DIR"; fi
exec "$BIN" "$DIR" "$B"
