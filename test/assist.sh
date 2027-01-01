#!/bin/sh
# assist.sh holds the Assistant (ide/Assist.m9) on a recorded session
# (test/ide/claude.py), as stage5 does: its account, Log in, the skills,
# and Claude asking before its edit (the Agent SDK's can_use_tool), Allow
# letting it write and Deny leaving the file as it was; and the IDE's own
# tools (ide/ClaudeTools.m9, an MCP server), errors and check, used
# without asking; the line that says what Claude is doing, its text as it
# is written, each tool's outcome, and Stop.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
W=$(mktemp -d)
sh build-native.sh ide/Ide.project > "$W/build" 2>&1 || { echo "assist: FAIL: building the IDE"; tail -5 "$W/build"; exit 1; }
sh build-native.sh ide/ClaudeTools.m9 > "$W/tools" 2>&1 || { echo "assist: FAIL: building ClaudeTools"; tail -5 "$W/tools"; exit 1; }
# m9c a second slow, so that an answer to Claude's check given before the
# check is done comes before the IDE says it checked
printf '#!/bin/sh\nsleep 1\nexec "%s" "$@"\n' "$(realpath "$M9C")" > "$W/m9c"; chmod +x "$W/m9c"
M9C=$W/m9c M9IDE_LOGIN_START=out sh test/ide.sh test/ide/assist.steps > "$W/out" 2>&1 || { echo "assist: FAIL"; cat "$W/out"; exit 1; }
# a project whose .claude/ keeps a conversation: it goes on with it
M9IDE_PREP="mkdir -p .claude && echo recorded-0042 > .claude/m9studio-session && printf '> an earlier question\\n* an earlier answer' > .claude/m9studio-talk.txt" \
  sh test/ide.sh test/ide/resume.steps > "$W/resume" 2>&1 || { echo "assist: FAIL: the last conversation"; cat "$W/resume"; exit 1; }
echo "assist: logged in by Log in, the skills put in, Claude's edit asked first: allowed and written, denied and not; the IDE's own tools: errors, check before and after a break, a form read and edited (asked first); what Claude does said above the question (thinking, writing, the tool, waiting for an Allow, done with its tools counted), its text shown as it is written, each tool's outcome, a slow tool stopped by Stop and the next question answered, a failed tool's error shown; Allow all: a waiting request allowed when ticked, the next allowed as it comes, asked again once cleared; a project opened again goes on with its last conversation (shown, resumed, kept)"
