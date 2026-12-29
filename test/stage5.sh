#!/bin/sh
# stage5 holds the claims for the IDE (stage 1 of docs/ide-plan.md).
#
#   editor     the page's editor is the tutorial's, byte for byte (m9c's
#              tools/edit/cell.js, when that is here)
#   bytes      m9form writes the committed bytes of ide/
#   tools      a CodeEdit, a tool bar, a status bar, keys, controls that come
#              and go, a window that asks, a program beside: test/Tools.m9
#              says the same on the desktop, on Windows (M9_WINVM) and in Chromium,
#              which cannot start a program
#   draw       a form is drawn on a Surface with the mouse and the keys, and
#              no control on it acts: test/Draw.m9 says the same on all three
#   small      a program without a CodeEdit does not carry the editor
#   edit       the IDE on a copy of its own source: a mistake is found and
#              gone to, unsaved texts are checked together, find, replace
#              and undo, the copy is built anew and run, what others change
#              on the disk is taken in and never written over unasked
#   page       a new project, run in a page and stopped; a new module
#   design     a form of the IDE's own drawn in it: palette, inspector, tray,
#              a handler made, F12, undo, the text; saved, and the IDE built
#   assist     Claude Code beside the IDE, a recorded session standing for
#              it (test/ide/claude.py): not logged in, logged in by the
#              Log in button; the skills put in .claude/skills, a user's own
#              left; the question, the answer, the tool and the file it
#              changed, which the IDE takes in
#   dock       Mean.form in the IDE: a click where its docked field is
#              drawn picks that field (test/ide/dock.steps)
#   insight    test/ide/Probe.m9 in the IDE: the tip of a word and of a
#              module under the mouse, a call's parameters with the one
#              being written in bold, a replacement by a regular
#              expression, saved (test/ide/insight.steps)
#   search     the IDE's find and replace held to Python's re
#              (test/search.sh)
#   mapform    a map's settings from a right click in the drawing,
#              written into the form by OK (test/ide/mapform.steps)
#   files      the files' popup menus: Rename from the tree and from a
#              tab (a module's heading and END renamed too), Close; an
#              error copied from the errors (test/ide/files.steps)
#   data       a form with data in the IDE: a field chosen from its query's
#              columns, the data shown in the drawing, a mistake in a
#              query's SQL told in the database's words
#
# SHOTS=DIR keeps pictures.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
M9C=$(realpath "$M9C"); export M9C
[ -z "${SHOTS:-}" ] || { mkdir -p "$SHOTS"; SHOTS=$(realpath "$SHOTS"); }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fail () { echo "stage5: FAIL: $1"; [ ! -f "${2:-}" ] || cat "$2"; exit 1; }
shot () { [ -z "${SHOTS:-}" ] || echo "$SHOTS/$1.png"; }

T=$(dirname "$M9LIBRARY")/tools/edit/cell.js; same="; the tutorial's is not here"
if [ -f "$T" ]; then cmp "$T" web/cell.js || fail "web/cell.js is not $T"; same=", the tutorial's own"; fi

sh m9form.sh ide/Ide.project > "$W/gen" 2>&1 || fail "m9form on Ide.project" "$W/gen"
[ ! -s "$W/gen" ] || fail "ide/: what m9form writes is not what is committed" "$W/gen"

# the libraries first: the builds beside each other share them
sh build-native.sh ide/Ide.project > "$W/bi" 2>&1 || fail "building the IDE" "$W/bi"
sh build-native.sh ide/ClaudeTools.m9 > "$W/bc" 2>&1 || fail "building ClaudeTools" "$W/bc"
sh build-native.sh examples/Mean.form > "$W/bm" 2>&1 || fail "building Mean" "$W/bm"
! ldd build/native/Mean | grep -q m9code && ldd build/native/Ide | grep -q m9code || fail "which library a program has"
sh build-native.sh test/Tools.m9 > "$W/bt" 2>&1 || fail "building Tools for the desktop" "$W/bt"
sh build-native.sh test/Draw.m9 > "$W/bd" 2>&1 || fail "building Draw for the desktop" "$W/bd"
# Windows: on the one M9_WINVM names (test/winvm.sh), else under Wine
WINE=yes; command -v x86_64-w64-mingw32-gcc > /dev/null && [ -d "${FPCSRC:-/usr/share/fpcsrc/$(fpc -iV)}/rtl/win64" ] || WINE=
if [ -n "${M9_WINVM:-}" ]; then ON="on $M9_WINVM"; else ON="under Wine"
  { command -v wine64 > /dev/null || [ -x /usr/lib/wine/wine64 ]; } || WINE=
  [ "${M9_WINE:-yes}" != no ] || WINE=
fi

sed -e '/^it wrote/d; /^and answered/d; /^the end/d; s/^the folder lfm/refused: a page has no folders to choose from/' test/Tools.expect > "$W/Tools.page"
cp test/Draw.expect "$W/Draw.page"
# desktop NAME, page NAME, wine NAME: a program, its steps, and what it says
desktop () { sh test/native.sh build/native/$1 test/$1.steps $(shot $1-native) > "$W/$1.n" && diff test/$1.expect "$W/$1.n"; }
page () { sh build-web.sh test/$1.m9 && node test/browser.mjs build/web/$1 test/$1.steps $(shot $1-web) > "$W/$1.w" && diff "$W/$1.page" "$W/$1.w"; }
wine () { sh build-windows.sh test/$1.m9 && sh test/winrun.sh $1 test/$1.steps $(shot $1-windows) > "$W/$1.x" && diff test/$1.expect "$W/$1.x"; }
for p in Tools Draw; do
  ( desktop $p ) > "$W/$p.nd" 2>&1 & eval "n$p=$!"
  ( page $p ) > "$W/$p.wd" 2>&1 & eval "w$p=$!"
done
# one after the other: both builds write the same Windows library
[ -z "$WINE" ] || { ( wine Tools && wine Draw ) > "$W/xd" 2>&1 & X=$!; }
for p in Tools Draw; do
  eval "wait \$n$p" || fail "$p on the desktop" "$W/$p.nd"
  eval "wait \$w$p" || fail "$p in the browser" "$W/$p.wd"
done
if [ -n "$WINE" ]; then wait $X || fail "Tools or Draw $ON" "$W/xd"; where=", $ON"; else where=", no Windows here"; fi

sh test/ide.sh test/ide/edit.steps $(shot ide-edit) > "$W/ie" 2>&1 & A=$!
sh test/ide.sh test/ide/page.steps $(shot ide-page) > "$W/ip" 2>&1 & B=$!
sh test/ide.sh test/ide/design.steps $(shot ide-design) > "$W/id" 2>&1 & C=$!
sh test/ide.sh test/ide/data.steps $(shot ide-data) > "$W/idd" 2>&1 & D=$!
M9IDE_LOGIN_START=out sh test/ide.sh test/ide/assist.steps $(shot ide-assist) > "$W/ias" 2>&1 & E=$!
M9IDE_OPEN=examples/Mean.form sh test/ide.sh test/ide/dock.steps > "$W/ik" 2>&1 & F=$!
M9IDE_OPEN=test/ide/Probe.m9 sh test/ide.sh test/ide/insight.steps > "$W/ii" 2>&1 & G=$!
sh test/search.sh > "$W/is" 2>&1 & H=$!
M9IDE_OPEN=test/ide/Probe.m9 sh test/ide.sh test/ide/files.steps > "$W/if" 2>&1 & J=$!
M9IDE_OPEN=test/mapedit/MapEdit.form sh test/ide.sh test/ide/mapform.steps > "$W/im" 2>&1 & K=$!
wait $A || fail "the IDE on its own source" "$W/ie"
wait $B || fail "the IDE and a new project" "$W/ip"
wait $C || fail "a form of the IDE drawn in it" "$W/id"
wait $D || fail "a form with data drawn in the IDE" "$W/idd"
wait $E || fail "the assistant" "$W/ias"
wait $F || fail "a docked control where the designer draws it" "$W/ik"
wait $G || fail "the tips of words and calls" "$W/ii"
wait $H || fail "find and replace against Python's re" "$W/is"
wait $J || fail "the files' popup menus" "$W/if"
wait $K || fail "a map's settings in the drawing" "$W/im"
# the layouts, after the others: it starts the IDE twice on one project
sh test/layout.sh > "$W/il" 2>&1 || fail "the IDE's layouts, docked and floating" "$W/il"
sh test/git.sh > "$W/ig" 2>&1 || fail "what the IDE shows of git" "$W/ig"
# LineForm used what only Work's unsaved text had
! grep '^error LineForm.*Extra' "$W/ie" || fail "a text that was not saved is not seen by another"
echo "stage5: $(wc -l < test/Tools.expect) lines of new controls and $(wc -l < test/Draw.expect) of drawing on the desktop, in the browser$where; the editor in web/$same; the IDE edited, checked, built and ran itself, drew one of its forms and one with data, asked the assistant, floated and docked its windows, showed git's states, and made a new page"
