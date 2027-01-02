#!/bin/sh
# curvefetch.sh [sabotage] tests when Curve reads its data again
# (CurveFetchTest.m9).  It works in a temporary folder and without a
# network; the user's own cache is not touched.  With `sabotage` it breaks
# a copy of examples/Curve/CurveFetch.m9 in one way at a time, and each must turn the
# test red with the message named for it; four run at a time, each in a
# folder of its own.
# It exits 0 or 1, and 77 where it has no way to cut the network off.
set -e
HERE=$(cd "$(dirname "$0")/curvefetch" && pwd)
CURVE=$(cd "$HERE/../../examples/Curve" && pwd)
. "$HERE/../../m9env.sh"
T=$(mktemp -d)
T=$(cd "$T" && pwd -P)
trap 'rm -rf "$T"' EXIT

if command -v sandbox-exec >/dev/null 2>&1; then
  offline() { sandbox-exec -p '(version 1)(allow default)(deny network*)' "$@"; }
elif unshare -rn true 2>/dev/null; then
  offline() { unshare -rn "$@"; }
# Ubuntu 26.04 refuses unshare -rn to a user; bwrap may still do it
elif bwrap --dev-bind / / --unshare-net true 2>/dev/null; then
  offline() { bwrap --dev-bind / / --unshare-net "$@"; }
else
  echo "curvefetch.sh: neither sandbox-exec, unshare nor bwrap to cut the network off"; exit 77
fi

# ago HOURS: that time as touch -t takes it (BSD date, else GNU's)
ago() { date -v-"$1"H +%Y%m%d%H%M.%S 2>/dev/null || date -d "$1 hours ago" +%Y%m%d%H%M.%S; }

# folder DIR CO2 CH4 N2O: the three tables, so many hours old (- for none)
folder() {
  mkdir -p "$1"
  for p in "co2 $2" "ch4 $3" "n2o $4"; do
    [ "${p#* }" = - ] || touch -t "$(ago "${p#* }")" "$1/${p% *}_monthly.csv"
  done
}

# try SRC: build the test on the modules in SRC and run it; 0 when green
try() {
  rm -rf "$T/root"
  folder "$T/root/fresh" 1 1 1
  folder "$T/root/old" 25 25 25
  folder "$T/root/co2old" 25 1 1
  folder "$T/root/ch4old" 1 25 1
  folder "$T/root/n2oold" 1 1 25
  folder "$T/root/missing" 1 1 -
  folder "$T/root/cache/m9studio/curve" 25 25 25
  (cd "$1" && "$M9C" --make -o "$T/test" CurveFetchTest.m9) >"$T/build" 2>&1 ||
    { cat "$T/build"; echo "FAILED: the test does not build"; return 1; }
  r=0
  (unset CURVE_DATA; XDG_CACHE_HOME="$T/root/cache"; export XDG_CACHE_HOME
   offline "$T/test" "$T/root") >"$T/out" 2>"$T/err" || r=1
  cat "$T/out"
  # one start for the old cache asked for twice, one for the later try
  n=$(grep -c '^Curve: reading the ICOS' "$T/err" || true)
  [ "$n" = 2 ] || { echo "FAILED: 2 updates were to start, $n did"; r=1; }
  [ $r = 0 ] || sed 's/^/  stderr: /' "$T/err"
  return $r
}

copy() { rm -rf "$T/src"; mkdir "$T/src"; cp "$CURVE"/*.m9 "$HERE"/*.m9 "$T/src/"; }

copy
if [ "${1:-}" != sabotage ]; then try "$T/src"; exit; fi

all=0
TOP=$T
# broken WHAT OLD NEW MESSAGE: started here, its verdict in TOP/N.verdict
broken() {
  all=$((all + 1))
  one "$all" "$@" >"$TOP/$all.verdict" 2>&1 &
  [ $((all % 4)) != 0 ] || wait
}
one() (
  trap - EXIT
  T=$TOP/$1; shift
  mkdir "$T"
  copy
  python3 -I - "$T/src/CurveFetch.m9" "$2" "$3" <<'E' || exit 1
import sys
p, old, new = sys.argv[1:]
s = open(p, encoding='utf-8').read()
if s.count(old) != 1: sys.exit('stale sabotage, found %d times: %s' % (s.count(old), old))
open(p, 'w', encoding='utf-8').write(s.replace(old, new))
E
  if try "$T/src" >"$T/log" 2>&1; then echo "GREEN, a check is missing: $1"
  elif grep -qF "$4" "$T/log"; then echo "red: $1"
  else echo "RED FOR ANOTHER REASON: $1"; cat "$T/log"; fi
)
broken 'age is not looked at (as it was before)' 'now - wrote > MaxAge' 'FALSE' '25 hours old is due'
broken 'the limit is off by one second' 'now - wrote > MaxAge' 'now - wrote >= MaxAge' 'a day old to the second is kept'
broken 'n2o is not looked at' "TooOld (dir, 'n2o', now)" 'FALSE' 'n2o alone old is due'
broken 'a missing table is not due' 'IF wrote < 0 THEN RETURN TRUE END' 'IF wrote < 0 THEN RETURN FALSE END' 'n2o missing is due'
broken 'any folder is filled' 'Text.Eq (dir, Cache ()) AND ' '' 'a folder that is not the cache is left alone'
broken 'two updates at once' 'IF d.running THEN RETURN FALSE END ;' '' '2 updates were to start'
broken 'no wait after a failure' 'now - d.at < RetryAfter' 'FALSE' 'a minute after a failure it waits'
broken 'never tried again' 'now - d.at < RetryAfter' 'TRUE' 'an hour after a failure it tries again'
wait
cat "$TOP"/*.verdict
red=$(cat "$TOP"/*.verdict | grep -c '^red: ' || true)
echo "$all sabotages, $red red"
[ "$all" = "$red" ]
