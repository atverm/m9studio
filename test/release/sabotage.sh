#!/bin/sh
# sabotage.sh RELEASE breaks a copy of the tree once for each line of
# test/release/sabotage.txt, makes the parts the line names again in the
# copy (tools/release.sh; lib, ide, apps and setup in Rocky Linux 9 with
# tools/linux/release.sh), beside RELEASE's other files, and requires the
# gate it names red: test/release.sh, test/install.sh, test/winready.sh
# (M9_WINVM), test/installwin.sh (M9_WINVM, and M9_WIN_ZIP naming m9's
# Windows zip with its .receipt beside it), test/wizardwin.sh (M9_WINVM),
# or test/oldlinux.sh (Docker; OLDLINUX names the systems).
# The text the line names must be in what the failed run shows.  RELEASE
# is a folder tools/release.sh made from this commit.  A second argument
# runs only the lines whose name holds it.  Run on Linux (arm64vm).
cd "$(dirname "$0")/../.."
R=$(realpath "${1:?names a release folder}"); V=$(cat VERSION)
n=0; red=0
while IFS='~' read -r what says file old new parts gate; do
  case $what in '#'*|'') continue ;; esac
  case $what in *"${2:-}"*) ;; *) continue ;; esac
  n=$((n+1)); C=$(mktemp -d)
  tar cf - --exclude=./build --exclude=./out --exclude=./.git . | (cd "$C" && tar xf -)
  mkdir -p "$C/build/release/$V"
  [ -d build/lazarus ] && ln -s "$(pwd)/build/lazarus" "$C/build/lazarus"
  cp -R build/mapdata "$C/build/"
  cp "$R"/* "$C/build/release/$V/"
  python3 -I - "$C/$file" "$old" "$new" <<'PY' || { echo "sabotage: '$what': its text is not there once"; rm -rf "$C"; exit 1; }
import sys
p, old, new = (a.replace("\\n", "\n") for a in sys.argv[1:4])   # \n in a line is a line end
s = open(p, encoding="utf-8").read()
if s.count(old) != 1: sys.exit(1)
open(p, "w", encoding="utf-8").write(s.replace(old, new))
PY
  # the ready Studio is HEAD's (git archive): the copy commits its plant
  ( cd "$C" && git init -q && git add -A && git -c user.name=sabotage -c user.email=sabotage@localhost commit -qm plant ) > /dev/null 2>&1
  # the Linux parts in Rocky Linux 9, as ci/release.sh makes them; the others here
  lx=; hx=; for p in $parts; do case $p in lib|ide|apps|setup) lx="$lx $p" ;; *) hx="$hx $p" ;; esac; done
  if ! ( cd "$C" && { [ -z "$lx" ] || sh tools/linux/release.sh $lx; } && sh tools/release.sh $hx sums ) > "$C/make.out" 2>&1 < /dev/null; then
    echo "sabotage: red for another reason (the parts were not made): $what"; tail -4 "$C/make.out"; rm -rf "$C"; continue
  fi
  case $gate in
  winready) G="sh $C/test/winready.sh $C/build/release/$V" ;;
  install) G="sh $C/test/install.sh $C/build/release/$V" ;;
  installwin) G="sh $C/test/installwin.sh $C/build/release/$V ${M9_WIN_ZIP:?names the m9 Windows zip}" ;;
  wizardwin) G="sh $C/test/wizardwin.sh $C/build/release/$V" ;;
  oldlinux) G="sh $C/test/oldlinux.sh $C/build/release/$V" ;;
  *) G="sh $C/test/release.sh $C/build/release/$V" ;;
  esac
  # from /dev/null: an ssh in the gate would read the lines of the list
  if $G > "$C/run.out" 2>&1 < /dev/null; then echo "sabotage: GREEN, not caught: $what"
  elif grep -q -F -- "$says" "$C/run.out"; then red=$((red+1)); echo "sabotage: red: $what"
  else echo "sabotage: red for another reason: $what"; { grep 'FAIL' "$C/run.out" || tail -4 "$C/run.out"; } | head -8; fi
  rm -rf "$C"
done < test/release/sabotage.txt
echo "sabotage: $n sabotages, $red red for the right reason"
[ "$red" = "$n" ]
