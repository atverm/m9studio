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
# It needs m9c with the runtime's WebAssembly branch (m9wasm.h), gcc,
# clang, lld and wasi-libc.  On Debian and Ubuntu: clang lld wasi-libc
# libclang-rt-dev-wasm32.  WASM_CC names another clang, and may carry a
# --sysroot.
set -e
[ $# -eq 1 ] || { echo "usage: build-web.sh PROG.m9 | PROG.form | PROG.project"; exit 2; }
SRC=$(realpath "$1")
cd "$(dirname "$0")"; HERE=$(pwd)
. ./m9env.sh
case $SRC in *.form|*.project) sh m9form.sh "$SRC"; SRC=${SRC%.*}.m9 ;; esac
NAME=$(basename "$SRC" .m9)
[ -f "$M9RUNTIME/m9wasm.h" ] || { echo "build-web.sh: this m9c's runtime has no m9wasm.h: a newer m9c is needed"; exit 1; }

TO=${M9STUDIO_OUT:-$HERE/build}; OUT=$TO/web/$NAME; W=$TO/web.d/$NAME
rm -rf "$W"; mkdir -p "$OUT" "$W"; cd "$W"

FIRST=$HERE/web/m9 closure "$SRC"
cp "$M9RUNTIME/m9rt.c" "$HERE/web/gui_web.c" .
# the statements of the forms with data, beside the folder, for m9serve
: > "$TO/web/$NAME.data"
for h in ./*Ui.h; do
  [ -f "$h" ] || continue
  d=$(dirname "$SRC")/$(basename "$h" Ui.h).data
  [ ! -f "$d" ] || cat "$d" >> "$TO/web/$NAME.data"
done
[ -s "$TO/web/$NAME.data" ] || rm -f "$TO/web/$NAME.data"

CC="${WASM_CC:-clang} --target=wasm32-wasi"
export CC M9RUNTIME
ls ./*.c | xargs -P "$J" -I{} sh -c '$CC -std=gnu11 -O2 -w -ffunction-sections -iquote "$M9RUNTIME" -iquote . -c "$1"' sh {}
$CC -mexec-model=reactor ./*.o -lwasi-emulated-signal -lwasi-emulated-process-clocks \
    -lwasi-emulated-mman -lm -Wl,--gc-sections -Wl,-s -o "$OUT/$NAME.wasm"
cp "$HERE/web/gui.js" "$HERE/web/gui.css" "$HERE/web/cell.js" "$OUT/"
sed "s/@NAME@/$NAME/g" "$HERE/web/page.html" > "$OUT/index.html"
pictures "$SRC" "$OUT"
echo "build-web.sh: built $OUT ($(wc -c < "$OUT/$NAME.wasm") bytes of WebAssembly)"
