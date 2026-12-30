#!/bin/sh
# chartedit.sh holds a chart's settings window (src/ChartEditor.m9): a
# right click on test/chartedit's chart opens it with the chart's spec;
# the bottom axis' range fixed where Plot has it (its bounds written from
# PlotSpec.Chosen) draws the very same figure, and taken back;
# the title changed, the first series black (from the system's colour
# picker) with markers, the second dashed
# and moved up, the left axis from 420 to 430, and OK, the chart's spec is
# that and its figure shows it (test/chartedit/ChartEdit.steps); changed
# again, a series added, and Cancel, the spec is what it was; the bottom
# axis given two minor ticks and its minor grid, and the figure has it;
# the trend moved to the right axis, and the figure has a right axis; in
# the Data tab a value of the program's data refused, a series added,
# given a value and a title, and the spec has them; that series placed by
# its unit (ppm, on no axis yet), and the figure has an outer left axis;
# the title made italic, the legend bold, the left axis' title italic and
# its labels bold and italic, and the spec and those texts have it.  The program
# prints the spec and what its figure shows on Report.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
W=$(mktemp -d)
sh build-native.sh test/chartedit/ChartEdit.form > "$W/build" 2>&1 || { echo "chartedit: FAIL: building"; tail -5 "$W/build"; exit 1; }
sh test/native.sh "$HERE/build/native/ChartEdit" test/chartedit/ChartEdit.steps > "$W/out" 2> "$W/err" ||
  { echo "chartedit: FAIL"; grep -E '^(native: FAIL|spec |figure |ChartEditor:)' "$W/err"; exit 1; }
echo "chartedit: a right click opened the chart's settings; OK kept 6 changes in the spec and the figure, Cancel took 2 back, the minor grid drawn, a line on the right axis, a series added in the Data tab, one placed by its unit, four fonts' styles in the spec and the figure, a series removed whose values the chart keeps; drawn by PlotSpec, stairs too; the range fixed at the bounds Plot chose draws the same figure"
