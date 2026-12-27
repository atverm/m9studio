#!/bin/sh
# numbers.sh holds that a program with a window writes and reads numbers
# with a point under a desktop whose LC_NUMERIC uses a comma (sv_SE, de_DE,
# nl_NL, whichever is there): loading the LCL and starting GTK set the C
# locale from the desktop's, and the library sets LC_NUMERIC back to C.
# Skipped where no such locale is installed, or there is no Xvfb.
set -e
cd "$(dirname "$0")/.."
. ./m9env.sh
L=$(locale -a 2>/dev/null | grep -i -m1 -E '^(sv_SE|de_DE|nl_NL)\.utf-?8$' || true)
[ -n "$L" ] || { echo "numbers: skipped, no comma locale here"; exit 0; }
command -v xvfb-run > /dev/null || { echo "numbers: skipped, no xvfb-run"; exit 0; }
sh build-native.sh test/numbers/Numbers.m9 > build/numbers.log 2>&1 || { echo "numbers: FAIL: building"; tail -5 build/numbers.log; exit 1; }
got=$(LC_NUMERIC=$L LANG=$L timeout 60 xvfb-run -a "$(pwd)/build/native/Numbers" 2> /dev/null)
want=$(printf 'before 46.5475 0.25\nafter 46.5475 0.25\nread 46.5475')
[ "$got" = "$want" ] || { echo "numbers: FAIL: under LC_NUMERIC=$L"; echo "$got"; exit 1; }
echo "numbers: points before and after the window, under LC_NUMERIC=$L"
