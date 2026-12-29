#!/bin/sh
# git.sh holds what the IDE shows of the user's own git (ide/Git.m9,
# docs/release-plan.md 2c): on a repository the test makes in the IDE's
# copy, with a bare remote beside it, a file changed, one staged new and
# one not in git, the branch one commit ahead; then a commit made outside
# the IDE (as a terminal or Claude would), which it shows within its look
# at the disk.  Then a folder that is no repository: nothing of git.
set -e
cd "$(dirname "$0")/.."; HERE=$(pwd)
. ./m9env.sh
W=$(mktemp -d)
sh build-native.sh ide/Ide.project > "$W/build" 2>&1 || { echo "git: FAIL: building the IDE"; tail -5 "$W/build"; exit 1; }
PREP='git init -q -b main && git config user.email test@example.org && git config user.name Test &&
  git add -A && git commit -qm one && R=$(mktemp -d)/remote.git && git init -q --bare "$R" &&
  git remote add origin "$R" && git push -q -u origin main 2>/dev/null &&
  echo "(* more *)" >> LineForm.m9 && git commit -qam two &&
  echo "(* changed *)" >> AboutForm.m9 &&
  printf "MODULE Extra ;\nEND Extra.\n" > Extra.m9 &&
  printf "MODULE Staged ;\nEND Staged.\n" > Staged.m9 && git add Staged.m9'
M9IDE_PREP=$PREP sh test/ide.sh test/ide/git.steps > "$W/one" 2>&1 || { echo "git: FAIL: on a repository"; cat "$W/one"; exit 1; }
GIT_CEILING_DIRECTORIES=$HERE/build/ide sh test/ide.sh test/ide/git2.steps > "$W/two" 2>&1 || { echo "git: FAIL: on no repository"; cat "$W/two"; exit 1; }
! grep -q '^git: [a-z]' "$W/two" || { echo "git: FAIL: git shown for a folder that is no repository"; grep '^git:' "$W/two"; exit 1; }
echo "git: the branch, 1 ahead, a file changed, one new, one not in git; a commit made elsewhere seen (2 ahead); nothing for a folder that is no repository"
