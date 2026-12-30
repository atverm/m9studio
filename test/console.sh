#!/bin/sh
# console.sh holds build-console.sh, the IDE's builder that stays for the
# next build (Work.Make): one shell for many builds, which matters on
# Windows, where each shell started costs much.
#   script   fed four lines at once: Notes.project builds (built 0); a
#            program with a mistake does not, and says where before its
#            own last line (built, not 0); Notes.project builds again in
#            the same console after that; a line that is no build is
#            refused (built 2).  Each build ends with that line.
#   ide      the IDE builds through it twice in one run
#            (test/ide/edit.steps): built Ide, then not built, with the
#            mistake in its list
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
fail () { echo "console: FAIL: $1"; [ ! -f "${2:-}" ] || tail -20 "$2"; exit 1; }
W=$(mktemp -d); T=$(printf '\t')
mkdir "$W/bad"; printf 'MODULE Bad ;\nBEGIN\n  oops\nEND Bad.\n' > "$W/bad/Bad.m9"
{ printf 'build-native.sh%s%s%s%s\n' "$T" "$W/out" "$T" "$HERE/examples/Notes.project"
  printf 'build-native.sh%s%s%s%s\n' "$T" "$W/out" "$T" "$W/bad/Bad.m9"
  printf 'build-native.sh%s%s%s%s\n' "$T" "$W/out" "$T" "$HERE/examples/Notes.project"
  printf 'what now\n'; } | sh build-console.sh > "$W/said" 2>&1 || fail "the console itself ended with $?" "$W/said"
ends=$(grep '^m9studio: built ' "$W/said" | sed 's/^m9studio: built //' | tr '\n' ' ')
case $ends in
"0 "[1-9]*" 0 2 ") ;;
*) fail "the console's builds ended so: '$ends'" "$W/said" ;;
esac
[ -f "$W/out/native/Notes" ] || [ -f "$W/out/native/Notes.exe" ] || fail "the console built no Notes in $W/out/native" "$W/said"
mistake=$(grep -n 'Bad.m9:[0-9]*:[0-9]*: ' "$W/said" | head -1 | cut -d: -f1)
second=$(grep -n '^m9studio: built ' "$W/said" | sed -n 2p | cut -d: -f1)
[ -n "$mistake" ] && [ "$mistake" -lt "$second" ] || fail "the mistake in Bad.m9 not said before its build's end" "$W/said"
said="fed: Notes built, Bad not ($(echo "$ends" | cut -d' ' -f2)) and said where, Notes again, a line that is no build refused"
sh build-native.sh ide/Ide.project > "$W/build" 2>&1 || fail "building the IDE" "$W/build"
sh test/ide.sh test/ide/edit.steps > "$W/ide" 2>&1 ||
  { grep 'FAIL' "$W/ide" | head -3; fail "the IDE's builds (edit.steps)"; }
echo "console: $said; the IDE built twice through it in one run, built then not built"
