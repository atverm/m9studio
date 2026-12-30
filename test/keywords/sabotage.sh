#!/bin/sh
# sabotage.sh breaks a copy of ide/Keywords.m9 once for each line of
# test/keywords/sabotage.txt and requires test/keywords.sh red on each,
# with a failure of the kind the line names.
cd "$(dirname "$0")/../.."
n=0; red=0
while IFS='~' read -r what kind old new; do
  case $what in '#'*|'') continue ;; esac
  n=$((n+1)); C=$(mktemp -d)
  cp -R ide test m9env.sh "$C/"
  python3 -I - "$C/ide/Keywords.m9" "$old" "$new" <<'PY' || { echo "sabotage: '$what': its text is not there once"; rm -rf "$C"; exit 1; }
import sys
p, old, new = sys.argv[1:4]
s = open(p, encoding="utf-8").read()
if s.count(old) != 1: sys.exit(1)
open(p, "w", encoding="utf-8").write(s.replace(old, new))
PY
  if sh "$C/test/keywords.sh" > "$C/out" 2>&1; then echo "sabotage: GREEN, not caught: $what"
  elif grep -q "FAIL ($kind)" "$C/out"; then red=$((red+1)); echo "sabotage: red: $what: $(grep -m1 "FAIL ($kind)" "$C/out")"
  else echo "sabotage: red for another reason: $what"; tail -3 "$C/out"; fi
  rm -rf "$C"
done < test/keywords/sabotage.txt
echo "sabotage: $n sabotages, $red red for the right reason"
[ "$red" = "$n" ]
