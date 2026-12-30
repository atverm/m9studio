#!/bin/sh
# sabotage.sh breaks a copy of the tree once for each line of
# test/curvespec/sabotage.txt and requires test/curvespec.sh red on each, with
# the failure the line names: a text the gate prints, for most the
# request whose figure must differ.
cd "$(dirname "$0")/../.."
n=0; red=0
while IFS='~' read -r what says file old new; do
  case $what in '#'*|'') continue ;; esac
  n=$((n+1)); C=$(mktemp -d)
  cp -R src test examples m9env.sh "$C/"
  python3 -I - "$C/$file" "$old" "$new" <<'PY' || { echo "sabotage: '$what': its text is not there once"; rm -rf "$C"; exit 1; }
import sys
p, old, new = (a.replace("\\n", "\n") for a in sys.argv[1:4])   # \n in a line is a line end
s = open(p, encoding="utf-8").read()
if s.count(old) != 1: sys.exit(1)
open(p, "w", encoding="utf-8").write(s.replace(old, new))
PY
  if sh "$C/test/curvespec.sh" > "$C/out" 2>&1; then echo "sabotage: GREEN, not caught: $what"
  elif grep -q -F -- "$says" "$C/out"; then red=$((red+1)); echo "sabotage: red: $what: $(grep -m1 -F -- "$says" "$C/out" | sed 's/^ *//')"
  else echo "sabotage: red for another reason: $what"; tail -4 "$C/out"; fi
  rm -rf "$C"
done < test/curvespec/sabotage.txt
echo "sabotage: $n sabotages, $red red for the right reason"
[ "$red" = "$n" ]
