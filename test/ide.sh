#!/bin/sh
# ide.sh STEPS [SHOT] drives the IDE on a copy of its own source, and prints
# what it says of itself.  The steps' `shell' runs in the copy.
set -e
STEPS=$(realpath "$1"); SHOT=${2:-}
cd "$(dirname "$0")/.."; HERE=$(pwd)
NAME=$(basename "$STEPS" .steps); W=$HERE/build/ide/$NAME
rm -rf "$W"; mkdir -p "$W/cache"
cp ide/*.m9 ide/*.form ide/*.project "$STEPS" "$W/"
printf '#!/bin/sh\nexec "%s/build/native/Ide" "%s/Ide.project"\n' "$HERE" "$W" > "$W/start"; chmod +x "$W/start"
M9IDE_TALK=1 XDG_CACHE_HOME=$W/cache M9STUDIO_BROWSER=none; export M9IDE_TALK XDG_CACHE_HOME M9STUDIO_BROWSER
# a recorded session stands for Claude Code (test/ide/claude.py)
M9IDE_CLAUDE=${M9IDE_CLAUDE:-$HERE/test/ide/claude}; export M9IDE_CLAUDE
sh test/native.sh "$W/start" "$W/$NAME.steps" $SHOT > "$W/said" 2> "$W/err" || { cat "$W/said" "$W/err"; exit 1; }
[ -z "$(ls "$W/cache/m9studio")" ] || { echo "ide.sh: FAIL: the texts not saved are still there"; exit 1; }
# where the copy is, and the pages' sizes, are no matter
sed "s|$W/||g; s/([0-9]* bytes/(N bytes/" "$W/said"
