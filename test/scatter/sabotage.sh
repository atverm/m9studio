#!/bin/sh
# sabotage.sh breaks a copy of m9's PlotSpec.m9, which draws the scatter
# and Taylor charts, once for each line of test/scatter/sabotage.txt and
# requires test/scatter.sh red on each, with the failure the line names (a
# text the gate prints).  The copy goes into the copied src, which the
# gate's build searches (-I src) before the standard library.
cd "$(dirname "$0")/../.."
. ./m9env.sh
LIB=${M9LIBRARY%%:*}
[ -f "$LIB/PlotSpec.m9" ] || { echo "sabotage: no PlotSpec.m9 in $LIB"; exit 1; }
n=0; red=0
while IFS='~' read -r what says old new; do
  case $what in '#'*|'') continue ;; esac
  case $what in *"${1:-}"*) ;; *) continue ;; esac
  n=$((n+1)); C=$(mktemp -d)
  cp -R src test m9env.sh "$C/"
  cp "$LIB/PlotSpec.m9" "$C/src/"
  python3 -I - "$C/src/PlotSpec.m9" "$old" "$new" <<'PY' || { echo "sabotage: '$what': its text is not there once"; rm -rf "$C"; exit 1; }
import sys
p, old, new = (a.replace("\\n", "\n") for a in sys.argv[1:4])   # \n in a line is a line end
s = open(p, encoding="utf-8").read()
if s.count(old) != 1: sys.exit(1)
open(p, "w", encoding="utf-8").write(s.replace(old, new))
PY
  if sh "$C/test/scatter.sh" > "$C/out" 2>&1; then echo "sabotage: GREEN, not caught: $what"
  elif grep -q -F -- "$says" "$C/out"; then red=$((red+1)); echo "sabotage: red: $what: $(grep -m1 -F -- "$says" "$C/out" | sed 's/^ *//')"
  else echo "sabotage: red for another reason: $what"; tail -4 "$C/out"; fi
  rm -rf "$C"
done < test/scatter/sabotage.txt
echo "sabotage: $n sabotages, $red red for the right reason"
[ "$red" = "$n" ]
