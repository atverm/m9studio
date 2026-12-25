# Sourced by the build scripts.  It finds the M9 compiler and sets
#   M9C          the compiler ($M9C, else m9c on PATH)
#   M9RUNTIME    its runtime sources
#   M9LIBRARY    its standard library
#   J            how many compilers to run at once
# A checkout of m9c works (out/m9c), and so does an installed one.
M9C=${M9C:-$(command -v m9c || true)}
[ -n "$M9C" ] || { echo "m9c is not on PATH, and M9C does not name one"; exit 1; }
M9BIN=$(cd "$(dirname "$(realpath "$M9C")")" && pwd)
if [ -z "${M9RUNTIME:-}" ]; then
  for d in "$M9BIN/../runtime" "$M9BIN/../share/m9/runtime"; do
    [ -f "$d/m9rt.c" ] && { M9RUNTIME=$(cd "$d" && pwd); break; }
  done
fi
if [ -z "${M9LIBRARY:-}" ]; then
  for d in "$M9BIN/../corpus" "$M9BIN/../lib/m9"; do
    [ -f "$d/Io.m9" ] && { M9LIBRARY=$(cd "$d" && pwd); break; }
  done
fi
[ -f "${M9RUNTIME:-}/m9rt.c" ] || { echo "no runtime sources: set M9RUNTIME"; exit 1; }
[ -f "${M9LIBRARY:-}/Io.m9" ] || { echo "no standard library: set M9LIBRARY"; exit 1; }
export M9RUNTIME M9LIBRARY
# pictures SRC DIR copies the pictures the program's forms name to DIR.
# The current folder has a NAME.h for each of its modules.
pictures () {
  _d=$(dirname "$1")
  for _h in ./*.h; do
    _f=$_d/$(basename "$_h" .h).m9; [ ! -f "$_f" ] || sed -n "s/.*Gui\.Prop\.Picture, '\([^']*\)') ;.*/\1/p" "$_f"
  done | sort -u | while read -r _f; do
    if [ -f "$_d/$_f" ]; then cp "$_d/$_f" "$2/"; else echo "there is no picture $_f beside $1"; fi
  done
}

# library SRC sets GUI to the desktop library the program needs: m9code when
# a module of its own has a CodeEdit, and m9gui, which has none.  The current
# folder has a NAME.h for each module.
library () {
  GUI=m9gui
  for _h in ./*.h; do
    _f=$(dirname "$1")/$(basename "$_h" .h).m9
    if [ -f "$_f" ] && grep -q 'Kind\.CodeEdit' "$_f"; then GUI=m9code; fi
  done
}

J=$(nproc 2>/dev/null || echo 2); if [ "$J" -gt 4 ]; then J=4; fi

# closure SRC writes the program SRC and all it imports as C in the current
# folder.  --make leaves one NAME.h for each module of the closure, which is
# the list; its objects, for this machine, are not wanted.
# FIRST names a folder of modules that come before src/: web/m9, whose
# DataSqlite and DataPg ask the server, for a page.
closure () {
  "$M9C" ${FIRST:+-I "$FIRST"} -I "$HERE/src" --make --dev -c "$1"
  rm -f ./*.o ./*.c
  _d=$(dirname "$1")
  for h in ./*.h; do
    n=$(basename "$h" .h)
    if [ -f "$_d/$n.m9" ]; then f=$_d/$n.m9
    elif [ -n "${FIRST:-}" ] && [ -f "$FIRST/$n.m9" ]; then f=$FIRST/$n.m9
    elif [ -f "$HERE/src/$n.m9" ]; then f=$HERE/src/$n.m9
    else f=$M9LIBRARY/$n.m9; fi
    "$M9C" ${FIRST:+-I "$FIRST"} -I "$HERE/src" --out-dir . "$f"
  done
}

# links sets LINKS to what the modules of the closure link beside the
# runtime, as their foreign units' LINK clauses name it: the database
# drivers.  The current folder has a NAME.h for each module.  (m9c's own
# link would read the clauses; the builds here link by hand.)
links () {
  LINKS=
  [ ! -f ./Sqlite.h ] || LINKS="$LINKS $M9RUNTIME/sqliteshim.c -lsqlite3"
  if [ -f ./Pg.h ]; then
    case $(uname) in
      Darwin) LINKS="$LINKS $M9RUNTIME/pgshim.c -L/opt/homebrew/opt/libpq/lib -lpq" ;;
      *) LINKS="$LINKS $M9RUNTIME/pgshim.c -l:libpq.so.5" ;;       # the library psql has; no -dev needed
    esac
  fi
}

# platform says which system this is, as a release names its libraries:
# linux-x86_64, linux-arm64, macos-arm64, macos-x86_64.  A tree that came
# from a release has the desktop library built in lib/PLATFORM/, and the
# builds take it from there instead of building it with Free Pascal,
# unless M9STUDIO_FROM_SOURCE is set.  FPC names Free Pascal (fpc).
platform () {
  case $(uname -s) in Darwin) _o=macos ;; Linux) _o=linux ;; *) _o=$(uname -s | tr A-Z a-z) ;; esac
  case $(uname -m) in x86_64|amd64) _m=x86_64 ;; arm64|aarch64) _m=arm64 ;; *) _m=$(uname -m) ;; esac
  echo "$_o-$_m"
}
FPC=${FPC:-fpc}
