#!/bin/sh
# debugide.sh holds the IDE's Debug (ide/Debug.m9, docs/debug-plan.md,
# stage 3) to the real debugger, on test/debug/Sample.m9 opened alone:
# F5 sets a breakpoint (its line shaded), the Debug key builds with -g and
# runs it in the debugger; it stops there, the Stack page has M9's names,
# the Variables page the parameters and the module's variables by M9's
# names and none of the runtime's; a call chosen on the Stack page shows
# its line; a record opens with a double click; F5 clears the breakpoint
# and the debugger is told (the second call comes to it by a step, not
# by the breakpoint); F8, Shift+F8 and F7 step over, out and into; F9
# runs it to its end, its output on the Output page, exit code 0.  At the
# last stop a hover shows n's value, a click on the tip sets it (5), F2
# sets Sample.k (7), and the output says so; Help shows the keys.  On
# test/debug/Slices.m9 a hover on an RO slice lists its elements, and F2
# refuses to change it.  Linux and gdb only (on a Mac the window would
# take the screen); it needs m9c 0.34.1 or later (test/debug.sh says
# why), with its debugger scripts.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
# a failed run: its own FAIL lines first, as GTK writes much after them
fail () { echo "debugide: FAIL: $1"; [ ! -f "${2:-}" ] || { grep -E 'FAIL|never said|ended before' "$2" || :; tail -5 "$2"; }; exit 1; }
command -v gdb > /dev/null || fail "no gdb here"
V=$("$M9C" --version | awk '{print $2}')
python3 -I -c 'import sys; v = [int (x) for x in sys.argv[1].split ("-")[0].split (".")]; sys.exit (v < [0, 34, 1])' "$V" ||
  fail "m9c $V is older than 0.34.1, whose -g gives each statement one C line"
"$M9C" --debug-scripts > /dev/null 2>&1 ||
  fail "m9c $V has no debugger scripts (m9c --debug-scripts): a slice would show its C fields"
W=$(mktemp -d)
sh build-native.sh ide/Ide.project > "$W/build" 2>&1 || fail "building the IDE" "$W/build"
M9IDE_OPEN=test/debug/Sample.m9 sh test/ide.sh test/ide/debug.steps > "$W/out" 2>&1 || fail "the debugger in the IDE" "$W/out"
M9IDE_OPEN=test/debug/Slices.m9 sh test/ide.sh test/ide/slices.steps > "$W/slices" 2>&1 || fail "a slice in the debugger" "$W/slices"
echo "debugide: gdb, m9c $V: a breakpoint set and shaded, the stop, the Stack and the Variables in M9's names and none of the runtime's, a module's variables in its group (closed and opened), a call chosen, a record opened and closed, the breakpoint cleared and the debugger told, step over, out and into, a value shown by a hover (a module's by its own name too), changed by a click on the tip and by F2, the program's output with the values changed, the debugging keys under Help; a slice's elements in its tip, and F2 refused on an RO parameter"
