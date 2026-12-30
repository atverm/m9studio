#!/bin/sh
# markdown.sh holds src/Markdown.m9 to markdown-it-py's CommonMark parse:
# each sample of test/markdown/samples, shown by Markdown.Show (through
# test/markdown/MdShow.m9) and by test/markdown/oracle.py from
# markdown-it's tokens, by the same contract (Markdown's definition), must
# be the same lines and spans byte for byte.  A control: a sample with
# a line changed must differ.  Without markdown-it-py it exits 77.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
python3 -I -c 'import markdown_it' 2> /dev/null || { echo "markdown: skipped: no markdown-it-py in python3"; exit 77; }
fail () { echo "markdown: FAIL: $1"; [ ! -f "${2:-}" ] || head -30 "$2"; exit 1; }
W=$(mktemp -d)
( cd "$W" && "$M9C" -I "$HERE/src" --make -o MdShow "$HERE/test/markdown/MdShow.m9" ) > "$W/build" 2>&1 || fail "building MdShow" "$W/build"
n=0; lines=0; spans=0; inks=" "
for f in test/markdown/samples/*.md; do
  "$W/MdShow" "$f" > "$W/m9" 2>&1 || fail "MdShow on $f" "$W/m9"
  python3 -I test/markdown/oracle.py "$f" > "$W/py" 2>&1 || fail "the oracle on $f" "$W/py"
  diff "$W/py" "$W/m9" > "$W/d" || { echo "markdown: $f differs (< oracle, > Markdown.m9):"; cat "$W/d"; fail "$(basename "$f") is not shown as markdown-it reads it"; }
  n=$((n+1)); l=$(grep -c '^|' "$W/m9" || :); lines=$((lines + l))
  k=$(sed -n '/^spans:$/,$p' "$W/m9" | grep -c ' ' || :); spans=$((spans + k))
  for k in $(sed -n '/^spans:$/,$p' "$W/m9" | awk 'NF == 4 { print $4 }' | sort -u); do case $inks in *" $k "*) ;; *) inks="$inks$k " ;; esac; done
done
# the control: the comparison sees a change
sed '1s/one/One!/' test/markdown/samples/05-lists.md > "$W/control.md"
"$W/MdShow" "$W/control.md" > "$W/m9" 2>&1
python3 -I test/markdown/oracle.py test/markdown/samples/05-lists.md > "$W/py"
! diff -q "$W/py" "$W/m9" > /dev/null || fail "the control: a changed sample was not seen as changed"
echo "markdown: $n samples, $lines lines and $spans spans as markdown-it-py $(python3 -I -c 'import markdown_it; print(markdown_it.__version__)') reads them, byte for byte; inks seen:$inks"
