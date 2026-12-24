#!/bin/sh
# m9form.sh NAME.form|NAME.project runs m9form, building it first when its source is
# newer.  tools/m9form.m9 says what it writes.
set -e
[ $# -eq 1 ] || { echo "usage: m9form.sh NAME.form | NAME.project"; exit 2; }
FORM=$(realpath "$1")
cd "$(dirname "$0")"; HERE=$(pwd)
BIN=$HERE/build/tools/m9form
if [ ! -x "$BIN" ] || [ -n "$(find tools/m9form.m9 src/Forms.m9 src/Layout.m9 src/Catalog.m9 src/Project.m9 -newer "$BIN")" ]; then
  . ./m9env.sh
  mkdir -p build/tools/m9form.d; cd build/tools/m9form.d
  "$M9C" -I "$HERE/src" --make --dev -o m9form "$HERE/tools/m9form.m9" > log 2>&1 || { cat log; exit 1; }
  mv m9form "$BIN"
fi
exec "$BIN" "$FORM"
