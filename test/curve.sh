#!/bin/sh
# curve.sh holds the Curve example (docs/demo-plan.md) to m9curve's
# references: what the Python app's rules give for m9curve's fixture
# (gate/golden/view, written by m9curve's gate/view_ref.py).
#
#   stats      the three summary numbers for each request of
#              stats.tsv, as a string, through examples/Curve/Load
#   tables     every number the figure draws, for each request of
#              tables.txt, byte for byte
#   about      the About tab's text equals what Python's own HTML parser
#              reads from the panel of m9curve's page (test/curve/about.py)
#   control    a reference with one number changed must be told apart,
#              on every run, or the comparison is blind
#   window     Curve.form, driven by test/curve/Curve.steps, prints
#              test/curve/Curve.expect, and for each request it shows
#              the very summary and figure CurveLines gives for it, and
#              m9curve's own figure with the data's source under its
#              title (CurveLines picture: test/curvespec.sh holds it to
#              View.Figure, drawn by m9c's Plot.Chart), by its SHA-256
#              (demo-plan gate 3)
#   windows    the same steps on Windows print the same lines: the cross
#              build run on the machine M9_WINVM names
#   page       the same steps in Chromium print the same lines, the
#              numbers coming from the program's server (CurveServer,
#              through m9serve.sh); the page carries none of m9curve's
#              modules; the server refuses a request without the
#              session's token and one from another page, and answers
#              what Load.Answer answers in CurveLines
#   edge       the page in Microsoft Edge on that Windows prints the same
#              lines, from CurveServer.exe running there (test/winpage.sh)
#
# m9curve's modules are in examples/Curve, and its fixture and goldens in
# test/curve, copied at one commit (examples/Curve/ORIGIN.md): no
# checkout of m9curve is needed.  The fixture's day is m9curve's gate's:
# 2025-06-15.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
fail () { echo "curve: FAIL: $1"; [ ! -f "${2:-}" ] || head -30 "$2"; exit 1; }
FIX=$HERE/test/curve/fixture; GOLD=$HERE/test/curve/golden/view; WEB=$HERE/examples/Curve/web; TODAY=2025-06-15
W=$HERE/build/curve/run; mkdir -p "$W"
( cd "$W" && "$M9C" --make -I "$HERE/examples/Curve" -I "$HERE/src" -o CurveLines "$HERE/examples/Curve/CurveLines.m9" ) \
  > "$W/build.log" 2>&1 || fail "building CurveLines" "$W/build.log"
lines () { "$W/CurveLines" "$FIX" "$TODAY" "$@"; }
sha () { if command -v sha256sum > /dev/null; then sha256sum | cut -d' ' -f1; else shasum -a 256 | cut -d' ' -f1; fi; }

n=0
while IFS="$(printf '\t')" read -r q want; do
  got=$(lines stats "$q") || fail "stats $q: CurveLines failed"
  [ "$got" = "$want" ] || { printf 'want %s\ngot  %s\n' "$want" "$got" > "$W/stats.diff"; fail "stats $q" "$W/stats.diff"; }
  n=$((n + 1))
done < "$GOLD/stats.tsv"
[ "$n" -ge 5 ] || fail "only $n stats cases ran"
echo "curve: $n requests' summary numbers equal the Python app's rules"

t=0; rows=0
while IFS="$(printf '\t')" read -r name q; do
  lines table "$q" > "$W/$name" || fail "table $q: CurveLines failed"
  cmp -s "$W/$name" "$GOLD/$name" || { diff "$GOLD/$name" "$W/$name" > "$W/table.diff" || :; fail "$name ($q)" "$W/table.diff"; }
  rows=$((rows + $(wc -l < "$W/$name")))
  t=$((t + 1))
done < "$GOLD/tables.txt"
[ "$t" -ge 4 ] || fail "only $t tables ran"
echo "curve: $t tables, $rows lines, byte for byte"

lines about "$WEB/index.html" > "$W/about.m9" || fail "CurveLines about"
python3 -I test/curve/about.py "$WEB/index.html" > "$W/about.py" || fail "test/curve/about.py"
cmp -s "$W/about.py" "$W/about.m9" || { diff "$W/about.py" "$W/about.m9" > "$W/about.diff" || :; fail "the About text" "$W/about.diff"; }
grep -q '“' "$W/about.m9" || fail "the About text has no “: the entities were not exercised"
echo "curve: the About text, $(grep -c . "$W/about.m9") paragraphs, as Python's HTML parser reads them"

# the control: the first stats reference with its median one hundredth up
want=$(head -1 "$GOLD/stats.tsv" | cut -f2); q=$(head -1 "$GOLD/stats.tsv" | cut -f1)
moved=$(echo "$want" | sed 's/"median":"419.42/"median":"419.43/')
[ "$moved" != "$want" ] || fail "the control changed nothing"
[ "$(lines stats "$q")" != "$moved" ] || fail "the control, a median moved, was not told apart: the comparison is blind"
echo "curve: the control (a median moved by 0.01) told apart"

# ---- the window: needs what native.sh needs (Xvfb, xdotool) and the
# desktop library; without them this part is skipped, and says so
if ! command -v Xvfb > /dev/null || ! command -v xdotool > /dev/null; then
  echo "curve: the window skipped: no Xvfb or xdotool here"; echo "curve: ok"; exit 0
fi
# the map's picture and finer lines, from the viewer kit when there is one
# (build/mapdata stays as it is when it holds the pin); without them the
# map draws without them, and the steps are the same
sh tools/mapdata.sh > "$W/mapdata.log" 2>&1 || echo "curve: no map files fetched: $(tail -1 "$W/mapdata.log")"
sh build-native.sh examples/Curve/Curve.form > "$W/native.log" 2>&1 || fail "building Curve" "$W/native.log"
printf '#!/bin/sh\nexec "%s/build/native/Curve" "%s" %s "%s"\n' "$HERE" "$FIX" "$TODAY" "$WEB" > "$W/start"; chmod +x "$W/start"
cp test/curve/Curve.steps "$W/"
sh test/native.sh "$W/start" "$W/Curve.steps" ${SHOT:-} > "$W/window.out" 2> "$W/window.err" || fail "driving the window" "$W/window.err"
diff test/curve/Curve.expect "$W/window.out" > "$W/window.diff" || fail "the window did not print test/curve/Curve.expect" "$W/window.diff"
# each request the window showed: what follows its query line, up to the
# next, is CurveLines' stats and figure for that request
b=0
grep -n '^query ' "$W/window.out" | while IFS=: read -r at line; do
  q=${line#query }
  # and the figure it was given is m9curve's own for the request, at the
  # window's size: its spec and values (CurveSpec) draw View.Figure's
  # document without its stylesheet (test/curvespec.sh), here with the
  # data's source under the title, by its SHA-256
  { lines stats "$q"; lines figure "$q"; echo "figure $(lines picture "$q&w=540&h=380" | sha)"; } > "$W/want.$at"
  tail -n +$((at + 1)) "$W/window.out" | awk '/^(query|stations|map) /{exit} {print}' > "$W/got.$at"
  cmp -s "$W/want.$at" "$W/got.$at" || { diff "$W/want.$at" "$W/got.$at" > "$W/block.diff" || :; fail "the window showed other numbers than CurveLines for $q" "$W/block.diff"; }
done
b=$(grep -c '^query ' "$W/window.out")
echo "curve: the window printed Curve.expect; its $b requests show CurveLines' summary and figure, and m9curve's own figure (View.Figure) with the data's source under its title, by its SHA-256"
# the chart's settings changed by its user (test/curve/edits.steps): a title
# kept across requests, the dates and the band set from the settings, the
# hourly points asked for
cp test/curve/edits.steps "$W/"
sh test/native.sh "$W/start" "$W/edits.steps" > "$W/edits.out" 2> "$W/edits.err" || fail "the chart's settings changed by its user" "$W/edits.err"
echo "curve: the chart's settings changed by its user: a title kept over $(grep -c '^kept ' "$W/edits.out") requests, the dates and the band set from them, the hourly points asked for"

# ---- the page: needs build-web.sh's compilers and Playwright; without
# them this part is skipped, and says so
if [ ! -f "$M9RUNTIME/m9wasm.h" ] || ! command -v node > /dev/null || ! command -v curl > /dev/null \
   || ! node -e "require('${PLAYWRIGHT:-playwright}')" > /dev/null 2>&1; then
  echo "curve: the page skipped: no WebAssembly runtime, node, curl or Playwright here"; echo "curve: ok"; exit 0
fi
sh build-web.sh examples/Curve/Curve.form > "$W/web.log" 2>&1 || fail "building the page" "$W/web.log"
[ -x build/web/Curve.server ] || fail "build-web.sh built no Curve.server"
for m in Load View Product Obs; do
  [ ! -f "build/web.d/Curve/$m.h" ] || fail "the page carries $m: page/CurveAsk.m9 was not taken"
done
T=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
( cd "$W" && CURVE_DATA=$FIX CURVE_TODAY=$TODAY CURVE_WEB=$WEB M9SERVE_TOKEN=$T M9STUDIO_BROWSER=none \
    exec sh "$HERE/m9serve.sh" "$HERE/build/web/Curve" ) > "$W/serve" 2>&1 & SP=$!
trap 'kill $SP 2>/dev/null || :' EXIT
i=0; until URL=$(sed -n 2p "$W/serve") && [ -n "$URL" ]; do
  i=$((i+1)); [ $i -lt 300 ] || fail "the server does not start" "$W/serve"; sleep 0.1
done
O=${URL%/#*}; REQ='{"gas":"co2","query":"gas=co2&stations=CBW207&start=2020-01-01&end=2025-06-16&band=cyan&lo=40&hi=80","offer":true}'
code=$(curl -s -o "$W/r1" -w '%{http_code}' -X POST --data-binary "$REQ" "$O/curve/ask")
[ "$code" = 403 ] || fail "a request without the token was answered ($code)" "$W/r1"
code=$(curl -s -o "$W/r2" -w '%{http_code}' -X POST -H "X-M9-Token: $T" -H 'Origin: http://example.org' --data-binary "$REQ" "$O/curve/ask")
[ "$code" = 403 ] || fail "a request from another page was answered ($code)" "$W/r2"
code=$(curl -s -o "$W/r3" -w '%{http_code}' -X POST -H "X-M9-Token: $T" --data-binary "$REQ" "$O/curve/ask")
[ "$code" = 200 ] || fail "the page's request was not answered ($code)" "$W/r3"
( cd "$HERE/examples/Curve" && "$W/CurveLines" "$FIX" "$TODAY" answer "$REQ" ) > "$W/r3.want" || fail "CurveLines answer"
printf '\n' >> "$W/r3"
cmp -s "$W/r3.want" "$W/r3" || fail "the server answered otherwise than Load.Answer in CurveLines" "$W/r3"
grep -q '"stations":\[\["' "$W/r3" && grep -q '"stats":' "$W/r3" || fail "the reply has no stations or no figure" "$W/r3"
R4='{"gas":"co2","query":"gas=co2&stations=&start=2020-01-01&end=2025-06-16&band=cyan&lo=50&hi=90","w":540,"h":380}'
curl -s -o "$W/r4" -H "X-M9-Token: $T" -X POST --data-binary "$R4" "$O/curve/ask"
grep -q '"spec":"{' "$W/r4" && grep -q '"data":\[{"name":"inner"' "$W/r4" && grep -q '"sha":"' "$W/r4" ||
  fail "the reply has no figure spec, values and SHA-256" "$W/r4"
node test/browser.mjs "$URL" "$W/Curve.steps" ${SHOT:+${SHOT%.png}-page.png} > "$W/page.out" 2> "$W/page.err" || fail "driving the page" "$W/page.err"
diff test/curve/Curve.expect "$W/page.out" > "$W/page.diff" || fail "the page did not print test/curve/Curve.expect" "$W/page.diff"
echo "curve: the page printed Curve.expect, $(wc -l < "$W/page.out") lines, from CurveServer; it refused 2 requests and carries none of m9curve's modules"

# ---- Windows: the cross build on the Windows M9_WINVM names (test/winvm.sh),
# with the fixture beside it and its arguments in args.txt (test/windrive.c)
if [ -z "${M9_WINVM:-}" ] || ! command -v x86_64-w64-mingw32-gcc > /dev/null; then
  echo "curve: Windows skipped: no M9_WINVM or no MinGW here"; echo "curve: ok"; exit 0
fi
sh build-windows.sh examples/Curve/Curve.form > "$W/windows.log" 2>&1 || fail "building Curve for Windows" "$W/windows.log"
B=build/windows/Curve; mkdir -p "$B/data" "$B/web"
cp -R "$FIX/." "$B/data/"; cp "$WEB/index.html" "$B/web/"
echo "data $TODAY web" > "$B/args.txt"
sh test/winrun.sh Curve "$W/Curve.steps" > "$W/windows.out" 2> "$W/windows.err" || fail "driving Curve on $M9_WINVM" "$W/windows.err"
diff test/curve/Curve.expect "$W/windows.out" > "$W/windows.diff" || fail "Curve on Windows did not print test/curve/Curve.expect" "$W/windows.diff"
echo "curve: Windows printed Curve.expect, $(wc -l < "$W/windows.out") lines, on $M9_WINVM"
# the page in Edge there, from CurveServer built for Windows (test/winpage.sh)
sh build-windows.sh examples/Curve/CurveServer.m9 > "$W/winserver.log" 2>&1 || fail "building CurveServer for Windows" "$W/winserver.log"
E=build/winvm/CurvePage; mkdir -p "$E/page" "$E/data" "$E/web"
cp build/windows/CurveServer/*.exe build/windows/CurveServer/*.dll "$E/"; cp -R build/web/Curve/. "$E/page/"
cp -R "$FIX/." "$E/data/"; cp "$WEB/index.html" "$E/web/"
sh test/winpage.sh "$E" CurveServer.exe "$W/Curve.steps" CURVE_DATA=data CURVE_WEB=web CURVE_TODAY=$TODAY \
  > "$W/edge.out" 2> "$W/edge.err" || fail "driving the page in Edge on $M9_WINVM" "$W/edge.err"
diff test/curve/Curve.expect "$W/edge.out" > "$W/edge.diff" || fail "the page in Edge did not print test/curve/Curve.expect" "$W/edge.diff"
echo "curve: the page in Edge $(sed -n 's/.*, Edge //p' "$W/edge.err") on $M9_WINVM printed Curve.expect, $(wc -l < "$W/edge.out") lines, from CurveServer.exe"
echo "curve: ok"
