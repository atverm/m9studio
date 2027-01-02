#!/bin/sh
# sabotage.sh breaks a copy of the tree once for each line of
# test/files/sabotage.txt and requires the files test (stage5's
# test/ide/files.steps) red on each, with the text the line names in
# what the failed run shows.  An argument runs only the lines whose
# name holds it.
cd "$(dirname "$0")/../.."
n=0; red=0
while IFS='~' read -r what says file old new; do
  case $what in '#'*|'') continue ;; esac
  case $what in *"${1:-}"*) ;; *) continue ;; esac
  n=$((n+1)); C=$(mktemp -d)
  tar cf - --exclude=./build --exclude=./out --exclude=./.git . | (cd "$C" && tar xf -)
  # the copy uses this tree's Lazarus and GUI libraries, which no line
  # breaks, rather than build them again
  mkdir -p "$C/build/native"
  [ -d build/lazarus ] && ln -s "$(pwd)/build/lazarus" "$C/build/lazarus"
  # a line that breaks the native library has it built again
  case $file in native/*) ;; *) for l in build/native/libm9gui.* build/native/libm9code.*; do [ -f "$l" ] && cp -p "$l" "$C/build/native/"; done ;; esac
  python3 -I - "$C/$file" "$old" "$new" <<'PY' || { echo "sabotage: '$what': its text is not there once"; rm -rf "$C"; exit 1; }
import sys
p, old, new = (a.replace("\\n", "\n") for a in sys.argv[1:4])   # \n in a line is a line end
s = open(p, encoding="utf-8").read()
if s.count(old) != 1: sys.exit(1)
open(p, "w", encoding="utf-8").write(s.replace(old, new))
PY
  if (cd "$C" && sh build-native.sh ide/Ide.project > build.out 2>&1 && M9IDE_OPEN=test/ide/Probe.m9 PATIENCE=100 sh test/ide.sh test/ide/files.steps) > "$C/run.out" 2>&1; then echo "sabotage: GREEN, not caught: $what"
  elif grep -q -F -- "$says" "$C/run.out"; then red=$((red+1)); echo "sabotage: red: $what"
  else echo "sabotage: red for another reason: $what"; grep -E 'FAIL|never said|ended before' "$C/run.out" | head -4; fi
  rm -rf "$C"
done < test/files/sabotage.txt
echo "sabotage: $n sabotages, $red red for the right reason"
[ "$red" = "$n" ]
