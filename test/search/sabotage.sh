#!/bin/sh
# sabotage.sh breaks a copy of src/Search.m9 once for each line of
# test/search/sabotage.txt and requires test/search.sh red on each.
cd "$(dirname "$0")/../.."; HERE=$(pwd)
n=0; red=0
while IFS='~' read -r what old new; do
  case $what in '#'*|'') continue ;; esac
  n=$((n+1)); C=$(mktemp -d)
  cp -R src test m9env.sh "$C/"
  python3 -I - "$C/src/Search.m9" "$old" "$new" <<'PY' || { echo "sabotage: '$what': its text is not there once"; rm -rf "$C"; exit 1; }
import sys
p, old, new = sys.argv[1], sys.argv[2].replace("\\n", "\n"), sys.argv[3].replace("\\n", "\n")
s = open(p, encoding="utf-8").read()
if s.count(old) != 1: sys.exit(1)
open(p, "w", encoding="utf-8").write(s.replace(old, new))
PY
  if sh "$C/test/search.sh" > "$C/out" 2>&1; then echo "sabotage: GREEN, not caught: $what"
  elif grep -q "answers differ from Python's" "$C/out"; then red=$((red+1)); echo "sabotage: red: $what ($(grep -o '[0-9]* of [0-9]* answers differ' "$C/out"))"
  else echo "sabotage: red for another reason: $what"; tail -3 "$C/out"; fi
  rm -rf "$C"
done < test/search/sabotage.txt
echo "sabotage: $n sabotages, $red red for the right reason"
[ "$red" = "$n" ]
