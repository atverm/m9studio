#!/bin/sh
# curvetail.sh [sabotage] tests that CurveTail downloads only what is new,
# and that the products are then the very ones a full download gives.
#
#   reference  m9curve's own modules, unchanged, reading the whole store
#              (CurveTailTest full); every product is compared byte for
#              byte
#   store      test/curvetail/store.py, on this machine, as the store was on
#              one day and is four days later: new hours, a last hour that
#              was corrected, hours that came late, a silent station whose
#              gap another fills, hours the flags refuse, hours without a
#              value, which the query service leaves out
#   log        what was asked of the store says what was downloaded
#   control    a reference with one digit changed must be told apart
#
# With `sabotage` it breaks a copy of examples/Curve/CurveTail.m9 in one way at a time,
# five side by side, and each must turn the test red with its message.
# Nothing here reads the real store or the user's cache.  NOAA's lines are
# no part of it: with sandbox-exec nothing but this machine is reached.
set -e
HERE=$(cd "$(dirname "$0")/curvetail" && pwd)
CURVE=$(cd "$HERE/../../examples/Curve" && pwd)
. "$HERE/../../m9env.sh"
TOP=$(mktemp -d); TOP=$(cd "$TOP" && pwd -P)
SERVER=
trap '[ -z "$SERVER" ] || kill "$SERVER" 2>/dev/null; rm -rf "$TOP"' EXIT
trap 'exit 1' INT TERM

if command -v sandbox-exec >/dev/null 2>&1; then
  near() { sandbox-exec -p '(version 1)(allow default)(deny network*)(allow network* (remote ip "localhost:*"))' "$@"; }
else near() { "$@"; }; fi

# try SRC T: build the test on the modules in SRC and run it in the folder
# T; 0 when green.  Runs in a subshell of its own.
try() (
  SRC=$1; T=$2; bad=0; n=0; SERVER=
  trap '[ -z "$SERVER" ] || kill "$SERVER" 2>/dev/null' EXIT
  (cd "$SRC" && "$M9C" --make -o "$T/test" CurveTailTest.m9) >"$T/build" 2>&1 ||
    { cat "$T/build"; echo "FAILED: the test does not build"; exit 1; }
  python3 -I "$HERE/store.py" "$T/port" "$T/log" & SERVER=$!
  i=0; until [ -s "$T/port" ]; do i=$((i + 1)); [ $i -lt 100 ] || { echo "FAILED: no server"; exit 1; }; sleep 0.1; done
  U=http://127.0.0.1:$(cat "$T/port")

  ok() { n=$((n + 1)); [ "$1" = "$2" ] || { echo "FAILED: $3: got $1, want $2"; bad=1; }; }
  day() { curl -s -m 5 "$U/set/$1" >/dev/null; }
  tail_() { : >"$T/log"; near "$T/test" tail "$U/store" "$U/query" "$T/new" co2 >"$T/out" 2>"$T/err" || :
            ok "$(grep -c FAILED "$T/err" || :)" 0 "$1: failures"; grep FAILED "$T/err" || :; }
  reference() { near "$T/test" full "$U/store" - "$T/ref.$1" co2 >"$T/ref.out" 2>&1 || { cat "$T/ref.out"; bad=1; }; }
  same() { # the products of the reference $1, and no others, byte for byte
    diff -r -x store -x obspack.zattrs -x '*_global.csv' -x '*_mlo.csv' "$T/ref.$1" "$T/new" >"$T/diff" 2>&1 && d=same || d=other
    ok "$d" same "$2: the products of a full download"; }
  values() { grep -cE '/store/[A-Z0-9]+/co2/0$' "$T/log" || :; }

  day one; reference one; tail_ 'the first time'; same one 'the first time'
  ok "$(values)" 6 'the first time: stations downloaded'
  ok "$(ls "$T/ref.one/co2_hourly" | wc -l | tr -d ' ')" 4 'stations in the reference'
  cite() { python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["gas_dois"]["co2"])' "$T/new/obspack.zattrs" 2>/dev/null || echo none; }
  ok "$(cite)" https://doi.org/10.18160/TEST-CO21 'the first time: how the data are cited, kept'

  day two; reference two; tail_ 'four days later'; same two 'four days later'
  cmp -s "$T/ref.one/co2_hourly/BBB100.bin" "$T/ref.two/co2_hourly/BBB100.bin" && d=same || d=other
  ok "$d" other 'the two days differ'
  ok "$(grep -E '/co2/0$' "$T/log" | sed 's|.*/store/\([A-Z0-9]*\)/.*|\1|' | sort -u | tr '\n' ' ')" 'CCC50 ' \
     'four days later: downloaded whole, the station with late hours alone'
  ok "$(grep -c '/query' "$T/log" || :)" 1 'four days later: one question for the new hours'
  ok "$(grep -c zmetadata "$T/log" || :)" 0 'four days later: the metadata is not downloaded again'

  ok "$(grep -cE '/time_co2/0$' "$T/log" || :)" 3 'four days later: times read, of BBB100 with its empty hours, and twice of CCC50'

  tail_ 'nothing new'; same two 'nothing new'
  ok "$(values)" 0 'nothing new: stations downloaded'
  ok "$(awk '{s += $1} END {print (s < 400000) ? "little" : s}' "$T/log")" little 'nothing new: bytes downloaded'

  : >"$T/new/store/BBB100/co2.partial"
  tail_ 'a half written station'; same two 'a half written station'
  ok "$(values)" 1 'a half written station: stations downloaded'

  day cut; tail_ 'an answer cut short'; same two 'an answer cut short'
  ok "$(values)" 6 'an answer cut short: stations downloaded'
  day uncut

  day release; reference release; tail_ 'a new release'; same release 'a new release'
  ok "$(values)" 6 'a new release: stations downloaded'
  ok "$(grep -c zmetadata "$T/log" || :)" 1 'a new release: the metadata downloaded'
  ok "$(cite)" https://doi.org/10.18160/TEST-CO22 "a new release: its citation kept"

  : >"$T/new/store/lock"
  tail_ 'another Curve updating'
  ok "$(wc -l <"$T/log" | tr -d ' ')" 0 'another Curve updating: nothing asked'
  rm "$T/new/store/lock"

  # the control: one digit of the reference changed is told apart
  sed '$s/[0-9]$/x/' "$T/ref.release/co2_monthly.csv" >"$T/c" && mv "$T/c" "$T/ref.release/co2_monthly.csv"
  diff -r -x store -x obspack.zattrs -x '*_global.csv' -x '*_mlo.csv' "$T/ref.release" "$T/new" >/dev/null 2>&1 && d=blind || d=told
  ok "$d" told 'the control'

  [ $bad = 0 ] && echo "PASS ($n checks) -- CurveTail" || { echo "FAILED of $n -- CurveTail"; exit 1; }
)

if [ "${1:-}" != sabotage ]; then
  mkdir "$TOP/src" "$TOP/run"; cp "$CURVE"/*.m9 "$HERE"/*.m9 "$TOP/src/"
  try "$TOP/src" "$TOP/run"; exit
fi

all=0
# broken WHAT OLD NEW MESSAGE
broken() {
  all=$((all + 1))
  one "$all" "$@" >"$TOP/$all.verdict" 2>&1 &
  [ $((all % 5)) != 0 ] || wait
}
one() (
  trap - EXIT
  W=$TOP/$1; shift
  mkdir -p "$W/src" "$W/run"; cp "$CURVE"/*.m9 "$HERE"/*.m9 "$W/src/"
  python3 -I - "$W/src/CurveTail.m9" "$2" "$3" <<'E' || exit 1
import sys
p, old, new = sys.argv[1:]
s = open(p, encoding='utf-8').read()
if s.count(old) != 1: sys.exit('stale sabotage, found %d times: %s' % (s.count(old), old))
open(p, 'w', encoding='utf-8').write(s.replace(old, new))
E
  if try "$W/src" "$W/run" >"$W/out" 2>&1; then echo "GREEN, a check is missing: $1"
  elif grep -qF "FAILED: $4" "$W/out"; then echo "red: $1"
  else echo "RED FOR ANOTHER REASON: $1"; cat "$W/out"; fi
)
broken 'everything is downloaded every time' 'known := tail.whole' 'known := FALSE' 'nothing new: stations downloaded'
broken 'the overlap is not replaced' '>= tail.cut DO k := k - 1' '>= tail.cut + 999999999 DO k := k - 1' 'four days later: '
broken 'no overlap' 'Io.ParseI64 (Line (state, 1)) - Overlap' 'Io.ParseI64 (Line (state, 1)) - 1' 'four days later: '
broken 'late hours are not noticed' 'LEN (h.q) # Extent (client, storeUrl, id, gas)' 'FALSE' 'four days later: the products'
broken 'late hours are taken for empty ones' 'ELSIF s < cut THEN RETURN FALSE' 'ELSIF s < 0 THEN RETURN FALSE' 'four days later: the products'
broken 'empty hours cost a whole download' 'AND NOT Emptied (scratch, storeUrl, id, gas, tail.cut, h)' '' 'four days later: downloaded whole'
broken 'the flags are lost' "out.q[k] := Text.BAt (tail.flag[i], 0)" 'out.q[k] := 85' 'four days later: the products'
broken 'a release is not noticed' 'known := Text.Eq (Line (state, 0), release)' "known := NOT Text.Eq (Line (state, 0), '')" 'a new release: the products'
broken 'a half written station is used' "Io.Exists (at + gas + '.partial') OR " '' 'a half written station: stations'
broken 'an answer cut short is believed' "Text.Eq (Http.Header (headers, 'x-data-truncated'), '')" 'TRUE' 'an answer cut short: '
broken 'two updates of one folder' 'Io.Exists (lock) AND' 'FALSE AND' 'another Curve updating: nothing asked'
broken 'the citation not kept' "Io.WriteFile (dir + '/' + Attrs, text) ;" '' 'the first time: how the data are cited'
broken 'the station list keeps the old count' 'SetExtent (pool, catalog, ids[i], gas, n)' '' 'four days later: the products'
wait
cat "$TOP"/*.verdict
red=$(cat "$TOP"/*.verdict | grep -c '^red: ' || true)
echo "$all sabotages, $red red"
[ "$all" = "$red" ]
