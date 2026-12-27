#!/bin/sh
# search.sh holds src/Search.m9, the IDE's find and replace, to Python's re:
# test/search/oracle.py writes the cases and Python's answers, written ones
# and random ones of a fixed seed (plain, extended and regular expression;
# case, whole word, . and line ends; next, previous, replace, replace all
# and in a part); SearchRun answers the same with Search; compare.py holds
# them equal by parsed value.  M9C names m9c.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
W=$(mktemp -d)
python3 -I test/search/oracle.py "$W"
( cd "$W" && "$M9C" -I "$HERE/src" --make -o SearchRun "$HERE/test/search/SearchRun.m9" > build.log 2>&1 ) ||
  { echo "search: FAIL: SearchRun did not build"; tail -20 "$W/build.log"; exit 1; }
"$W/SearchRun" "$W/cases.jsonl" > "$W/got.jsonl" || { echo "search: FAIL: SearchRun stopped"; exit 1; }
python3 -I test/search/compare.py "$W/expected.jsonl" "$W/got.jsonl" "$W/cases.jsonl"
