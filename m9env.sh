# Sourced by the build scripts.  It finds the M9 compiler and sets
#   M9C          the compiler ($M9C, else m9c on PATH)
#   M9RUNTIME    its runtime sources
#   M9LIBRARY    its standard library
#   J            how many compilers to run at once
# A checkout of m9c works (out/m9c), and so does an installed one.
# In build-console.sh it is read once for many builds: what does not
# depend on the program is done the first time only.
if [ -z "${M9ENV_ONCE:-}" ]; then
M9C=${M9C:-$(command -v m9c || true)}
# a bare name, as M9C=m9c, is the one PATH finds
case $M9C in */*|'') ;; *) M9C=$(command -v "$M9C" || echo "$M9C") ;; esac
[ -n "$M9C" ] || { echo "m9c is not on PATH, and M9C does not name one"; exit 1; }
M9BIN=$(cd "$(dirname "$(realpath "$M9C")")" && pwd)
if [ -z "${M9RUNTIME:-}" ]; then
  for d in "$M9BIN/../runtime" "$M9BIN/../share/m9/runtime" "$M9BIN/runtime"; do
    [ -f "$d/m9rt.c" ] && { M9RUNTIME=$(cd "$d" && pwd); break; }
  done
fi
if [ -z "${M9LIBRARY:-}" ]; then
  for d in "$M9BIN/../corpus" "$M9BIN/../lib/m9" "$M9BIN/lib/m9"; do
    [ -f "$d/Io.m9" ] && { M9LIBRARY=$(cd "$d" && pwd); break; }
  done
fi
[ -f "${M9RUNTIME:-}/m9rt.c" ] || { echo "no runtime sources: set M9RUNTIME"; exit 1; }
# m9's Windows package carries its gcc beside m9c.exe's bin (ucrt64\bin)
for _u in "$M9BIN/ucrt64/bin" "$M9BIN/../ucrt64/bin"; do
  [ ! -d "$_u" ] || case ":$PATH:" in *":$_u:"*) ;; *) PATH=$_u:$PATH; export PATH ;; esac
done
# the standard library is the list's first folder: a script run from one
# that has sourced this sees the list with M9PATH in it already
[ -f "${M9LIBRARY%%:*}/Io.m9" ] || { echo "no standard library: set M9LIBRARY"; exit 1; }
# M9PATH names more folders of modules, separated as $PATH is: a program's
# own that are not beside it.
if [ -n "${M9PATH:-}" ]; then
  case ":$M9LIBRARY:" in *":$M9PATH:"*) ;; *) M9LIBRARY=$M9LIBRARY:$M9PATH ;; esac
fi
M9ENV_ONCE=1
fi
# _dirof PATH sets _D to dirname's answer, without a program started or a
# subshell for it: on Windows each costs a tenth of a second in Git Bash
_dirof () { case $1 in */*) _D=${1%/*} ;; *) _D=. ;; esac; }
# _sub SCRIPT ARG... runs another of the build scripts: read into a
# subshell in build-console.sh, a shell of its own elsewhere
_sub () {
  if [ -n "${M9STUDIO_CONSOLE:-}" ]; then ( _s=$1; shift; . "./$_s" )
  else sh "$@"; fi
}
# m9.path beside the program (SRC) names more folders of its modules, one a
# line, relative to it; # begins a comment
_dirof "${SRC:-.}"
if [ -n "${SRC:-}" ] && [ -f "$_D/m9.path" ]; then
  _pd=$_D
  while IFS= read -r _l || [ -n "$_l" ]; do
    _l=${_l%%#*}; _l=$(echo "$_l" | sed 's/[[:space:]]*$//; s/^[[:space:]]*//')
    [ -n "$_l" ] || continue
    case $_l in /*) ;; *) _l=$_pd/$_l ;; esac
    [ -d "$_l" ] && _l=$(cd "$_l" && pwd)
    case ":$M9LIBRARY:" in *":$_l:"*) ;; *) M9LIBRARY=$M9LIBRARY:$_l ;; esac
  done < "$_pd/m9.path"
fi
export M9RUNTIME M9LIBRARY
# pictures SRC DIR copies the pictures the program's forms name to DIR.
# The current folder has a NAME.h for each of its modules.
pictures () {
  _dirof "$1"; _d=$_D; _fs=
  for _h in ./*.h; do
    _h=${_h#./}; _f=$_d/${_h%.h}.m9; [ ! -f "$_f" ] || _fs="$_fs $_f"
  done
  [ -n "$_fs" ] || return 0
  # each picture once (one program: on Windows each costs much); one that
  # is there already and not older is not copied again
  # shellcheck disable=SC2086 (the paths have no blanks: m9 names)
  _ps=$(awk -v q="'" '{ i = index($0, "Gui.Prop.Picture, " q); if (i) { r = substr($0, i + 19); j = index(r, q)
          if (j) { r = substr(r, 1, j - 1); if (!(r in s)) { s[r] = 1; print r } } } }' $_fs)
  for _f in $_ps; do
    if [ ! -f "$_d/$_f" ]; then echo "there is no picture $_f beside $1"
    elif [ ! -f "$2/$_f" ] || [ "$_d/$_f" -nt "$2/$_f" ]; then cp "$_d/$_f" "$2/"; fi
  done
}

# mapfiles SRC DIR copies to DIR/map/ the viewer kit's files that the
# program's maps ask for (src/MapChart.m9), from build/mapdata, which
# tools/mapdata.sh fills.  A map whose user may open its settings (the
# default; not UserEdit = FALSE) can ask for any of them there, so it
# takes them all.  A map without that takes what its form says: the Blue
# Marble for Backdrop = BlueMarble, its finer JPEG for BlueMarbleFine,
# the 1:10m lines for Detail = Finest, the 1:50m ones for Detail = Fine,
# Borders or Lakes (and as Finest's fallback).  It says what it cannot
# find; the map then draws without it.  The current folder has a NAME.h
# for each of the program's modules.
mapfiles () {
  [ -f ./MapChart.h ] || return 0
  _dirof "$1"; _d=$_D; _want=
  for _h in ./*Ui.h; do
    _h=${_h#./}; _f=$_d/${_h%Ui.h}.form; [ -f "$_f" ] || continue
    if grep -q '^ *MapChart ' "$_f" && ! grep -q 'UserEdit = FALSE' "$_f"; then
      _want="$_want bluemarble.png mid.jpg lines10.csv.gz lines.txt"
    fi
    ! grep -q 'Backdrop = BlueMarble$' "$_f" || _want="$_want bluemarble.png"
    ! grep -q 'Backdrop = BlueMarbleFine' "$_f" || _want="$_want mid.jpg"
    ! grep -q 'Detail = Finest' "$_f" || _want="$_want lines10.csv.gz lines.txt"
    ! grep -Eq 'Detail = Fine$|Borders = TRUE|Lakes = TRUE' "$_f" || _want="$_want lines.txt"
  done
  [ -n "$_want" ] || return 0
  mkdir -p "$2/map"
  for _m in $(echo "$_want" | tr ' ' '\n' | sort -u); do
    if [ -f "$HERE/build/mapdata/$_m" ]; then cp "$HERE/build/mapdata/$_m" "$2/map/"
    else echo "the map's $_m is not in build/mapdata: tools/mapdata.sh fetches it"; fi
  done
}

# library SRC sets GUI to the desktop library the program needs: m9code when
# a module of its own has a CodeEdit, and m9gui, which has none.  The current
# folder has a NAME.h for each module.
library () {
  GUI=m9gui; _dirof "$1"; _d=$_D; _fs=
  for _h in ./*.h; do
    _h=${_h#./}; _f=$_d/${_h%.h}.m9; [ ! -f "$_f" ] || _fs="$_fs $_f"
  done
  # shellcheck disable=SC2086 (the paths have no blanks: m9 names)
  [ -z "$_fs" ] || ! grep -q 'Kind\.CodeEdit' $_fs || GUI=m9code
}


J=$(nproc 2>/dev/null || echo 2); if [ "$J" -gt 4 ]; then J=4; fi

# closure SRC writes the program SRC and all it imports as C in the current
# folder.  --make leaves one NAME.h for each module of the closure, which is
# the list; its objects, for this machine, are not wanted.
# FIRST names a folder of modules that come before src/: web/m9, whose
# DataSqlite and DataPg ask the server, for a page.  PAGE names one that
# comes before the program's own folder: its page/, the modules a page
# carries in the place of the program's (examples/Curve: CurveAsk).
closure () {
  "$M9C" ${PAGE:+-I "$PAGE"} ${FIRST:+-I "$FIRST"} -I "$HERE/src" --make --dev -c "$1"
  rm -f ./*.o ./*.c
  _d=$(dirname "$1")
  for h in ./*.h; do
    n=$(basename "$h" .h)
    if [ -n "${PAGE:-}" ] && [ -f "$PAGE/$n.m9" ]; then f=$PAGE/$n.m9
    elif [ -f "$_d/$n.m9" ]; then f=$_d/$n.m9
    elif [ -n "${FIRST:-}" ] && [ -f "$FIRST/$n.m9" ]; then f=$FIRST/$n.m9
    elif [ -f "$HERE/src/$n.m9" ]; then f=$HERE/src/$n.m9
    else for l in $(echo "$M9LIBRARY" | tr ':' ' '); do f=$l/$n.m9; [ ! -f "$f" ] || break; done; fi
    "$M9C" ${PAGE:+-I "$PAGE"} ${FIRST:+-I "$FIRST"} -I "$HERE/src" --out-dir . "$f"
  done
}

# links SRC sets LINKS to what the modules of the closure link beside the
# runtime, as m9c's own link does: each foreign unit's LINK clause (a
# shim .c beside the runtime, a -word as it is, -l:libNAME.so.N as
# -lNAME on macOS, any other word -lNAME), the runtime's shims for
# sockets, TLS and numbers when the closure opens a socket or formats,
# and OpenSSL for the TLS shim.  The current folder has a NAME.h for
# each module; a module is looked for beside SRC, in src/ and on
# $M9LIBRARY (separated as $PATH is).
links () {
  LINKS=; _seen=" "
  _word () {
    case $_seen in *" $1 "*) return ;; esac; _seen="$_seen$1 "
    case $1 in
      *.c) LINKS="$LINKS $M9RUNTIME/$1" ;;
      -l:lib*.so*) if [ "$(uname)" = Darwin ]; then _n=${1#-l:lib}; LINKS="$LINKS -l${_n%%.so*}"; else LINKS="$LINKS $1"; fi ;;
      -*) LINKS="$LINKS $1" ;;
      *) LINKS="$LINKS -l$1" ;;
    esac
  }
  _net=
  for _h in ./*.h; do
    _n=$(basename "$_h" .h); _f=
    for _d in "$(dirname "$1")" "$HERE/src" $(echo "$M9LIBRARY" | tr ':' ' '); do
      [ -f "$_d/$_n.m9" ] && { _f=$_d/$_n.m9; break; }
    done
    [ -n "$_f" ] || continue
    case $_n in Tcp|Http) _net=1 ;; esac
    # a unit's heading only, at the start of its line: a string or a
    # comment that quotes one (ide/Keywords.m9 does) links nothing
    for _w in $(sed -n 's/^[A-Z ]*DEFINITION MODULE FOR "C" [A-Za-z0-9_]* *LINK \(.*\);.*$/\1/p' "$_f" | tr -d '",'); do _word "$_w"; done
  done
  if [ -n "$_net" ]; then
    _word tcpshim.c
    [ ! -f "$M9RUNTIME/tlsshim.c" ] || { _word tlsshim.c; _word -lssl; _word -lcrypto; }
  fi
  [ ! -f "$M9RUNTIME/fmtshim.c" ] || [ ! -f ./Fmt.h ] || _word fmtshim.c
  if [ "$(uname)" = Darwin ] && [ -n "$LINKS" ] && command -v brew > /dev/null; then
    for _b in openssl@3 c-blosc zstd libpq; do
      _p=$(brew --prefix "$_b" 2>/dev/null) && [ -d "$_p/lib" ] && LINKS="-L$_p/lib -I$_p/include $LINKS"   # the shims are compiled here too
    done
  fi
  return 0
}

# platform says which system this is, as a release names its libraries:
# linux-x86_64, linux-arm64, macos-arm64, macos-x86_64.  A tree that came
# from a release has the desktop library built in lib/PLATFORM/, and the
# builds take it from there instead of building it with Free Pascal,
# unless M9STUDIO_FROM_SOURCE is set.  FPC names Free Pascal (fpc).
_platform () {
  case $(uname -s) in Darwin) _o=macos ;; Linux) _o=linux ;; MINGW*|MSYS*|CYGWIN*) _o=windows ;; *) _o=$(uname -s | tr A-Z a-z) ;; esac
  case $(uname -m) in x86_64|amd64) _m=x86_64 ;; arm64|aarch64) _m=arm64 ;; *) _m=$(uname -m) ;; esac
  echo "$_o-$_m"
}
# asked once: uname costs as much as dirname on Windows
M9STUDIO_PLATFORM=${M9STUDIO_PLATFORM:-$(_platform)}
platform () { echo "$M9STUDIO_PLATFORM"; }
FPC=${FPC:-fpc}
