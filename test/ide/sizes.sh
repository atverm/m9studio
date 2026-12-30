#!/bin/sh
# sizes.sh NAME SIZE ... waits up to three seconds for Ide.project, in the
# folder it runs in, to have each pane's size line with SIZE, give or take
# two pixels (a splitter dragged moves by what the mouse moved); else it
# prints the size lines there are and fails
for i in 1 2 3 4 5 6 7 8 9 10; do
  awk -v want="$*" 'BEGIN { n = split(want, a, " "); for (i = 1; i < n; i += 2) w[a[i]] = a[i + 1] }
    $1 == "size" && ($2 in w) { d = $3 - w[$2]; if (d < 0) d = -d; if (d <= 2) ok[$2] = 1 }
    END { for (k in w) if (!(k in ok)) exit 1 }' Ide.project && exit 0
  sleep 0.3
done
echo "sizes: wanted $*; the project has:"; grep '^  size ' Ide.project; exit 1
