#!/bin/sh
# build-web.sh PROG.m9 builds a web page: the folder build/web/PROG,
# plain files for any web server (a file: address will not do, since a
# page may not load WebAssembly from one).
#
# PROG.form is a form file, and PROG.project names several: m9form writes
# their program first, beside it.
# M9STUDIO_OUT names another folder than build/.
# A program with data controls asks m9serve for its rows: build/web/PROG.data,
# beside the folder, holds the statements of its forms (docs/data-plan.md).
# A program may have a server half of its own: PROGServer.m9 beside it, a
# main module over Serve (src/Serve.m9).  It is built for this machine as
# build/web/PROG.server, beside the folder, and m9serve.sh runs it in
# m9serve's place.  The modules in page/ beside the program come before
# its own: what the page carries in their place (examples/Curve).
# It needs m9c with the runtime's WebAssembly branch (m9wasm.h), gcc,
# clang, lld and wasi-libc.  On Debian and Ubuntu: clang lld wasi-libc
# libclang-rt-dev-wasm32.  On macOS: brew install wasi-libc wasi-runtimes
# lld, which it finds.  WASM_CC names another clang, and may carry a
# --sysroot; WASM_TARGET another target than wasm32-wasi.
set -e
[ $# -eq 1 ] || { echo "usage: build-web.sh PROG.m9 | PROG.form | PROG.project"; exit 2; }
# a path that is whole already is taken as it is (build-console.sh reads
# this in a subshell)
case $1 in /*|[A-Za-z]:/*) SRC=$1 ;; *) SRC=$(realpath "$1") ;; esac
case $0 in */*) cd "${0%/*}" ;; esac; HERE=$PWD
. ./m9env.sh
case $SRC in *.form|*.project) _sub m9form.sh "$SRC"; SRC=${SRC%.*}.m9 ;; esac
NAME=${SRC##*/}; NAME=${NAME%.m9}
[ -f "$M9RUNTIME/m9wasm.h" ] || { echo "build-web.sh: this m9c's runtime has no m9wasm.h: a newer m9c is needed"; exit 1; }

TO=${M9STUDIO_OUT:-$HERE/build}; OUT=$TO/web/$NAME; W=$TO/web.d/$NAME
rm -rf "$W"; mkdir -p "$OUT" "$W"; cd "$W"

PAGE=; [ ! -d "$(dirname "$SRC")/page" ] || PAGE=$(dirname "$SRC")/page
FIRST=$HERE/web/m9 PAGE=$PAGE closure "$SRC"
cp "$M9RUNTIME/m9rt.c" "$HERE/web/gui_web.c" .
# Plot's %g formatter (its FOR "C" unit cfmt), which a native link takes
# from the runtime by itself: a form with a PlotChart draws by Plot
! grep -q 'fmt_g' ./*.c || cp "$M9RUNTIME/fmtshim.c" .
# the statements of the forms with data, beside the folder, for m9serve
: > "$TO/web/$NAME.data"
for h in ./*Ui.h; do
  [ -f "$h" ] || continue
  d=$(dirname "$SRC")/$(basename "$h" Ui.h).data
  [ ! -f "$d" ] || cat "$d" >> "$TO/web/$NAME.data"
done
[ -s "$TO/web/$NAME.data" ] || rm -f "$TO/web/$NAME.data"

# On a Mac, Homebrew's clang, lld and WASI sysroot (brew install wasi-libc
# wasi-runtimes lld), whose target is named wasm32-wasip1; Apple's clang
# has no WASI libc.  WASM_CC and WASM_TARGET name others anywhere.
if [ -z "${WASM_CC:-}" ] && [ "$(uname)" = Darwin ] && command -v brew > /dev/null; then
  _l=$(brew --prefix llvm 2>/dev/null); _w=$(brew --prefix wasi-libc 2>/dev/null); _d=$(brew --prefix lld 2>/dev/null)
  if [ -x "$_l/bin/clang" ] && [ -d "$_w/share/wasi-sysroot" ] && [ -x "$_d/bin/wasm-ld" ]; then
    WASM_CC="$_l/bin/clang --sysroot=$_w/share/wasi-sysroot"; WASM_TARGET=${WASM_TARGET:-wasm32-wasip1}
    PATH=$_d/bin:$PATH; export PATH
  fi
fi
CC="${WASM_CC:-clang} --target=${WASM_TARGET:-wasm32-wasi}"
export CC M9RUNTIME
ls ./*.c | xargs -P "$J" -I{} sh -c '$CC -std=gnu11 -O2 -w -ffunction-sections -iquote "$M9RUNTIME" -iquote . -c "$1"' sh {}
$CC -mexec-model=reactor ./*.o -lwasi-emulated-signal -lwasi-emulated-process-clocks \
    -lwasi-emulated-mman -lm -Wl,--gc-sections -Wl,-s -o "$OUT/$NAME.wasm"
cp "$HERE/web/gui.js" "$HERE/web/gui.css" "$HERE/web/cell.js" "$OUT/"
sed "s/@NAME@/$NAME/g" "$HERE/web/page.html" > "$OUT/index.html"
pictures "$SRC" "$OUT"
mapfiles "$SRC" "$OUT"
# the program's own server, for this machine
SERVER=$(dirname "$SRC")/${NAME}Server.m9
if [ -f "$SERVER" ]; then
  mkdir -p "$W/server"; ( cd "$W/server" && unset CC && "$M9C" -I "$HERE/src" --make --dev -o server "$SERVER" ) > "$W/server.log" 2>&1 \
    || { cat "$W/server.log"; echo "build-web.sh: ${NAME}Server.m9 could not be built"; exit 1; }
  mv "$W/server/server" "$TO/web/$NAME.server"
elif [ -e "$TO/web/$NAME.server" ]; then mv "$TO/web/$NAME.server" "$TO/web/$NAME.server.old"; fi
echo "build-web.sh: built $OUT ($(wc -c < "$OUT/$NAME.wasm" | tr -d " ") bytes of WebAssembly)"
