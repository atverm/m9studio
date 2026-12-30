#!/bin/sh
# m9form.sh NAME.form|NAME.project runs m9form, building it first when its source is
# newer.  tools/m9form.m9 says what it writes.
set -e
[ $# -eq 1 ] || { echo "usage: m9form.sh NAME.form | NAME.project"; exit 2; }
# a path that is whole already is taken as it is: no program started for
# it (on Windows each costs much; build-console.sh reads this in a subshell)
case $1 in /*|[A-Za-z]:/*) FORM=$1 ;; *) FORM=$(realpath "$1") ;; esac
case $0 in */*) cd "${0%/*}" ;; esac; HERE=$PWD
BIN=$HERE/build/tools/m9form
_old=; [ -x "$BIN" ] || [ -x "$BIN.exe" ] || _old=yes
for _f in tools/m9form.m9 src/Forms.m9 src/Layout.m9 src/Catalog.m9 src/Project.m9; do
  [ -n "$_old" ] || [ ! "$_f" -nt "$BIN" ] || _old=yes
done
if [ -n "$_old" ]; then
  . ./m9env.sh
  # a folder of this run's own: two builds at once (stage3 builds a form
  # for the desktop and the page together) each make it, and the last mv wins
  D=build/tools/m9form.d.$$; mkdir -p "$D"; cd "$D"
  "$M9C" -I "$HERE/src" --make --dev -o m9form "$HERE/tools/m9form.m9" > log 2>&1 || { cat log; exit 1; }
  mv -f m9form "$BIN"; cd "$HERE"; rm -rf "$D"
fi
exec "$BIN" "$FORM"
