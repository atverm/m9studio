#!/bin/sh
# ide.sh [NAME.project | NAME.form | NAME.m9]... opens the IDE, building it
# first when its source is newer.  The first is the project it builds and
# runs; the others are only opened.  ide/ is its source, a project like
# any other.
set -e
N=$#
while [ $N -gt 0 ]; do set -- "$@" "$(realpath "$1")"; shift; N=$((N-1)); done
cd "$(dirname "$0")"; HERE=$(pwd)
. ./m9env.sh
M9C=$(realpath "$M9C"); export M9C
BIN=$HERE/build/native/Ide
if [ ! -x "$BIN" ] || [ -n "$(find ide src native/m9gui.lpr native/m9first.pas -newer "$BIN" -not -path '*/build/*' -type f)" ]; then
  echo "ide.sh: building the IDE"
  sh build-native.sh ide/Ide.project
  sh build-native.sh ide/ClaudeTools.m9
fi
exec "$BIN" "$@"
