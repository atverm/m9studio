#!/bin/sh
# winready.sh [RELEASE] holds the release's ready-built files for Windows
# on the Windows M9_WINVM names (test/winvm.sh), as a user there has them:
#   apps   m9studio-apps-windows-x86_64-VERSION.zip, unzipped alone: Mean,
#          GuiMean and Notes, played with test/NAME.steps, print
#          test/NAME.expect; Grid, Curve and CurveServer are there
#   ide    m9studio-ide-windows-x86_64-VERSION.zip, unzipped and not built:
#          the IDE opens, checks, builds, runs and stops Mean
#          (test/winide.sh with M9_WINIDE_READY)
# RELEASE is build/release/VERSION by default.  Run from arm64vm.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
: "${M9_WINVM:?names the Windows machine, an ssh host}"
V=$(cat VERSION); R=$(realpath "${1:-build/release/$V}")
fail () { echo "winready: FAIL: $1"; [ ! -f "${2:-}" ] || tail -20 "$2"; exit 1; }
W=$(mktemp -d)
A=$R/m9studio-apps-windows-x86_64-$V.zip; I=$R/m9studio-ide-windows-x86_64-$V.zip
[ -f "$A" ] || fail "no examples for Windows in $R"
[ -f "$I" ] || fail "no ready-built Studio for Windows in $R"

# ---- apps ----
unzip -q "$A" -d "$W/a" || fail "unzipping $A"
E=$W/a/m9studio-apps-$V
for n in Notes Mean GuiMean Grid Curve CurveServer; do [ -f "$E/$n/$n.exe" ] || fail "the examples for Windows have no $n/$n.exe"; done
D=build/winvm/windrive.exe
[ -f "$D" ] && [ "$D" -nt test/windrive.c ] || { mkdir -p build/winvm; x86_64-w64-mingw32-gcc -O1 -w test/windrive.c -static -lgdi32 -o "$D"; }
for n in Mean GuiMean Notes; do
  # winvm.sh copies the folder to C:\m9try\NAME and never empties it: a
  # name of this run's own, or a DLL an earlier run left there is found
  T=$W/ready$n$$; cp -R "$E/$n" "$T"; cp "$D" "$T/"
  sh test/winvm.sh "$T" "$n.exe" "test/$n.steps" > "$W/$n.out" 2> "$W/$n.err" || fail "the example $n on $M9_WINVM" "$W/$n.err"
  diff "test/$n.expect" "$W/$n.out" > "$W/d" || fail "the example $n on $M9_WINVM: not what test/$n.expect says" "$W/d"
done
said="the examples there; Mean, GuiMean and Notes played on $M9_WINVM as their .expect says"

# ---- ide ----
M9_WINIDE_READY=$I sh test/winide.sh "$R" > "$W/ide" 2>&1 || fail "the ready-built IDE" "$W/ide"
said="$said; $(sed -n 's/^winide: //p' "$W/ide")"
echo "winready: $said"
