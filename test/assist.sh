#!/bin/sh
# assist.sh holds the Assistant (ide/Assist.m9) on a recorded session
# (test/ide/claude.py), as stage5 does: its account, Log in, the skills,
# and Claude asking before its edit (the Agent SDK's can_use_tool), Allow
# letting it write and Deny leaving the file as it was.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
W=$(mktemp -d)
sh build-native.sh ide/Ide.project > "$W/build" 2>&1 || { echo "assist: FAIL: building the IDE"; tail -5 "$W/build"; exit 1; }
M9IDE_LOGIN_START=out sh test/ide.sh test/ide/assist.steps > "$W/out" 2>&1 || { echo "assist: FAIL"; cat "$W/out"; exit 1; }
echo "assist: logged in by Log in, the skills put in, Claude's edit asked first: allowed and written, denied and not"
