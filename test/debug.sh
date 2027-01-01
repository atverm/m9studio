#!/bin/sh
# debug.sh [ADAPTER] holds this system's debugger to what the IDE's Debug
# needs (docs/debug-plan.md, stage 1): test/debug/Sample.m9 built with
# m9c --make --dev -g, then driven over DAP by test/debug/dapgate.py,
# which checks a breakpoint, the stack, the locals, step over, out and
# into, and the end.  ADAPTER is the debugger: gdb on Linux, lldb-dap on
# macOS (xcrun -f lldb-dap); on Windows there is none yet.  A Mac asks
# once for the Developer Tools permission (or DevToolsSecurity -enable).
# It needs m9c 0.34.1 or later: before it, -g spread a statement over
# several C lines under one #line, and the stack and the steps were a
# line or more off.  With an older m9c it says so.  It needs python3.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
M9C=$(realpath "$M9C")
V=$("$M9C" --version | awk '{print $2}')
old=$(python3 -I -c 'import sys; v = [int (x) for x in sys.argv[1].split ("-")[0].split (".")]; print ("yes" if v < [0, 34, 1] else "")' "$V" 2> /dev/null || echo yes)
fail () { echo "debug: FAIL: $1"; [ ! -f "${2:-}" ] || tail -20 "$2"; exit 1; }
case $(uname -s) in
Darwin) A=${1:-$(xcrun -f lldb-dap 2> /dev/null || :)} ;;
Linux)  A=${1:-$(command -v gdb || :)} ;;
*)      A=${1:-} ;;
esac
[ -n "$A" ] && [ -x "$A" ] || fail "no debugger here (gdb on Linux, lldb-dap on macOS)"
W=$(mktemp -d)
cp test/debug/Sample.m9 "$W/"
( cd "$W" && "$M9C" --make --dev -g -o sample Sample.m9 ) > "$W/build" 2>&1 || fail "building the sample" "$W/build"
[ "$("$W/sample")" = "k 42 j 84" ] || fail "the sample does not say k 42 j 84"
DAPLOG=$W/dap.log python3 -I test/debug/dapgate.py "$A" "$W/sample" "$W/Sample.m9" > "$W/gate" 2>&1 ||
  { cat "$W/gate"; echo "debug: the DAP exchange is in $W/dap.log"
    [ -z "$old" ] || echo "debug: FAIL: m9c $V is older than 0.34.1, whose -g gives each statement one C line: the lines are off with it"
    exit 1; }
cat "$W/gate"
echo "debug: $(basename "$A") on $(uname -s), m9c $V: a breakpoint, the stack, the locals, step over, out and into, the end, in M9's lines"
