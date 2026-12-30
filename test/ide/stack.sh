#!/bin/sh
# stack.sh TOP NAME... BOTTOM: the windows of the display with these
# titles are stacked so, TOP above each NAME and each above BOTTOM
# (xwininfo lists the root's windows from the top down)
xwininfo -root -children | grep -o '"[^"]*"' | tr -d '"' > /tmp/stack.$$
at () { grep -nxF -- "$1" /tmp/stack.$$ | head -1 | cut -d: -f1; }
top=$(at "$1"); shift
for n in "$@"; do bottom=$n; done
last=$(at "$bottom"); ok=yes
[ -n "$top" ] && [ -n "$last" ] || ok=
for n in "$@"; do
  i=$(at "$n")
  [ -n "$i" ] && [ "$i" -gt "$top" ] || ok=
  [ "$n" = "$bottom" ] || [ "$i" -lt "$last" ] || ok=
done
rm -f /tmp/stack.$$
[ -n "$ok" ]
