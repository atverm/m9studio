#!/bin/sh
# ide.sh STEPS [SHOT] drives the IDE on a copy of its own source, and prints
# what it says of itself.  The steps' `shell' runs in the copy.
# M9IDE_OPEN=examples/X.form opens that form instead (copied with the
# X*.m9 beside it), as `Ide X.form' does; or one module, X.m9.
set -e
STEPS=$(realpath "$1"); SHOT=${2:-}
cd "$(dirname "$0")/.."; HERE=$(pwd)
NAME=$(basename "$STEPS" .steps); W=$HERE/build/ide/$NAME
rm -rf "$W"; mkdir -p "$W/cache"
cp ide/*.m9 ide/*.form ide/*.project "$STEPS" "$W/"
# M9IDE_PREP runs in the copy before the IDE starts (test/layout.sh: the
# project as a first run left it)
[ -z "${M9IDE_PREP:-}" ] || (cd "$W" && sh -c "$M9IDE_PREP")
OPEN=Ide.project
if [ -n "${M9IDE_OPEN:-}" ]; then
  OPEN=$(basename "$M9IDE_OPEN"); cp "$M9IDE_OPEN" "$W/"
  case $OPEN in *.form) cp "$(dirname "$M9IDE_OPEN")/${OPEN%.form}"*.m9 "$W/" ;; esac
fi
printf '#!/bin/sh\nexec "%s/build/native/Ide" "%s/%s"\n' "$HERE" "$W" "$OPEN" > "$W/start"; chmod +x "$W/start"
M9IDE_TALK=1 XDG_CACHE_HOME=$W/cache M9STUDIO_BROWSER=none; export M9IDE_TALK XDG_CACHE_HOME M9STUDIO_BROWSER
# a recorded session stands for Claude Code (test/ide/claude.py)
M9IDE_CLAUDE=${M9IDE_CLAUDE:-$HERE/test/ide/claude}; export M9IDE_CLAUDE
# a terminal that runs claude's login (Assist.Login): here, the login itself
M9IDE_TERMINAL=$HERE/test/ide/terminal; export M9IDE_TERMINAL
# whether the stand-in starts logged in: M9IDE_LOGIN_START=out starts it not
M9IDE_LOGIN=$W/claude-login; export M9IDE_LOGIN
echo "${M9IDE_LOGIN_START:-in}" > "$M9IDE_LOGIN"
sh test/native.sh "$W/start" "$W/$NAME.steps" $SHOT > "$W/said" 2> "$W/err" || { cat "$W/said" "$W/err"; exit 1; }
[ -z "$(ls "$W/cache/m9studio")" ] || { echo "ide.sh: FAIL: the texts not saved are still there"; exit 1; }
# where the copy is, and the pages' sizes, are no matter
sed "s|$W/||g; s/([0-9]* bytes/(N bytes/" "$W/said"
