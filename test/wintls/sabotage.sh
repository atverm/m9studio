#!/bin/sh
# sabotage.sh breaks a copy of build-windows.sh once for each line of
# test/wintls/sabotage.txt and requires test/wintls.sh red on each, with
# the failure the line names (a text the gate prints).
cd "$(dirname "$0")/../.."
n=0; red=0
while IFS='~' read -r what says old new; do
  case $what in '#'*|'') continue ;; esac
  n=$((n+1)); C=$(mktemp -d)
  cp -R build-windows.sh m9env.sh m9form.sh native src test tools "$C/"
  mkdir -p "$C/build"; cp -R build/m9win "$C/build/"
  python3 -I - "$C/build-windows.sh" "$old" "$new" <<'PY' || { echo "sabotage: '$what': its text is not there once"; rm -rf "$C"; exit 1; }
import sys
p, old, new = sys.argv[1:4]
s = open(p, encoding="utf-8").read()
if s.count(old) != 1: sys.exit(1)
open(p, "w", encoding="utf-8").write(s.replace(old, new))
PY
  if sh "$C/test/wintls.sh" > "$C/out" 2>&1; then echo "sabotage: GREEN, not caught: $what"
  elif grep -q -F -- "$says" "$C/out"; then red=$((red+1)); echo "sabotage: red: $what: $(grep -m1 -F -- "$says" "$C/out" | sed 's/^ *//')"
  else echo "sabotage: red for another reason: $what"; tail -4 "$C/out"; fi
  rm -rf "$C"
done < test/wintls/sabotage.txt
echo "sabotage: $n sabotages, $red red"
[ "$red" = "$n" ]
