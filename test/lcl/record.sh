#!/bin/sh
# record.sh writes layout.txt afresh from the LCL installed here.  The
# gate does not run it: it reads the recorded answer.
set -e
cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
LAZARUS=${LAZARUS:-$(ls -d /usr/lib/lazarus/[0-9]* | tail -1)}; WS=${WIDGETSET:-gtk2}
CPU=$(fpc -iTP)-$(fpc -iTO)
fpc -l- -v0we -dLCL "-dLCL$WS" "-Fu$LAZARUS/lcl/units/$CPU" "-Fu$LAZARUS/lcl/units/$CPU/$WS" \
    "-Fu$LAZARUS/components/lazutils/lib/$CPU" "-Fu$LAZARUS/packager/units/$CPU" \
    "-FU$W" "-o$W/oracle" oracle.lpr > "$W/log" 2>&1 || { cat "$W/log"; exit 1; }
xvfb-run -a "$W/oracle" > "$W/layout.txt" 2> "$W/err" || { cat "$W/err"; exit 1; }
tail -1 "$W/layout.txt" | grep -q '^left' "$W/layout.txt" || { echo "record.sh: the recording is not complete, layout.txt is kept" >&2; exit 1; }
! grep -qvE '^(form|c|t|at|r|left)( +-?[0-9]+)+$' "$W/layout.txt" || { echo "record.sh: a line that is not numbers, layout.txt is kept" >&2; exit 1; }
mv "$W/layout.txt" layout.txt
echo "record.sh: $(grep -c '^form' layout.txt) forms, $(grep -c '^r' layout.txt) places, $(tail -1 layout.txt | cut -d' ' -f2) the LCL cannot lay out"
