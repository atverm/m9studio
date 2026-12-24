#!/bin/sh
# names.sh: the kinds, properties and events are written down four times,
# in M9 (Gui, and the kinds in Catalog too), Pascal and JavaScript, and
# travel between them as numbers.  Here they are held to each other.
set -e
cd "$(dirname "$0")/.."
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
fail () { echo "names: FAIL: $1"; [ ! -f "${2:-}" ] || cat "$2"; exit 1; }
# list FILE START PREFIX: the words from the first parenthesis after START to the next closing one
list () {
  awk -v s="$2" 'index ($0, s) { on = 1; sub (/^[^(]*\(/, "") }
                 on { print; if (/\)/) exit }' "$1" |
    sed 's/).*//' | tr -cs 'A-Za-z0-9' '\n' | grep . | sed "s/^$3//"
}
for l in Kind Prop Event; do
  case $l in Kind) p=TKind j=Kinds ;; Prop) p=TProp j=Props ;; Event) p=TNews j=Events ;; esac
  x=$(echo "$l" | cut -c1 | tr KPE kpe)
  list src/Gui.m9 "  $l = (" '' > "$W/gui"
  [ "$(wc -l < "$W/gui")" -ge 15 ] || fail "$l is not found in src/Gui.m9" "$W/gui"
  list native/m9gui.lpr "$p = (" "$x" > "$W/lpr"; list web/gui.js "const $j = (" '' > "$W/js"
  diff "$W/gui" "$W/lpr" > "$W/d" || fail "$l: src/Gui.m9 and native/m9gui.lpr differ" "$W/d"
  diff "$W/gui" "$W/js" > "$W/d" || fail "$l: src/Gui.m9 and web/gui.js differ" "$W/d"
  if [ $l = Kind ]; then
    list src/Catalog.m9 '  Class = (' '' > "$W/cat"
    diff "$W/gui" "$W/cat" > "$W/d" || fail "$l: src/Gui.m9 and src/Catalog.m9 differ" "$W/d"
  fi
  n="$n $(wc -l < "$W/gui") $l"
done
echo "names: the same everywhere:$n"
