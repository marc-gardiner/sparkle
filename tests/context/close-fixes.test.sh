#!/usr/bin/env bash
# Close's own text (RUN-LOG items 29, 32 and the B6-7 question): the task header has no
# Latest Commit field, the stash gate reads only this branch's stashes, and the one question
# close asks is word for word.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CLOSE="$REPO_ROOT/commands/close.md"
ORPHANS="$REPO_ROOT/context/close/orphaned-files-cleanup.md"
LEARNING="$REPO_ROOT/context/learning.md"

# flat <file> -- the file as one line: carriage returns off, runs of whitespace as one space.
flat() { tr -d '\r' < "$1" | tr '\n' ' ' | tr -s ' \t' ' '; }

t "close reads the branch tip, not a Latest Commit field no step writes (item 29)"
  OUTPUT=$(flat "$CLOSE")
  expect_out 'The commit to close is the tip of the task branch (`git rev-parse <branch>`)'
  expect_no_out 'Latest Commit'
  expect_no_out 'ERROR: No git commit found'

t "the orphaned-files gate lists only stashes made on the task branch (item 32)"
  OUTPUT=$(flat "$ORPHANS")
  expect_no_out '=== STASHED CHANGES === git stash list'
  expect_out 'git stash list | grep -F -e ": WIP on ${BRANCH}:" -e ": On ${BRANCH}:"'
  expect_out 'STASHES=$(git stash list | grep -F -e ": WIP on ${BRANCH}:" -e ": On ${BRANCH}:")'

# The two lines the gate runs, taken from the file and run in a repo with a stash on the task's
# branch and one on another branch.
t "the gate's stash filter keeps this branch's stash and drops another branch's"
  R=$(mk_repo); git -C "$R" checkout -q -b fix/mine
  printf 'a\n' > "$R/a.txt"; git -C "$R" add a.txt; git -C "$R" stash push -q -m "mine"
  git -C "$R" checkout -q -b research/other
  printf 'b\n' > "$R/b.txt"; git -C "$R" add b.txt; git -C "$R" stash push -q -m "theirs"
  git -C "$R" checkout -q fix/mine
  SNIP=$(tr -d '\r' < "$ORPHANS" | awk '/^BRANCH=\$\(git rev-parse/ { p = 1 } p { print } p && /grep -F/ { exit }')
  OUTPUT=$(cd "$R" && eval "$SNIP" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out "On fix/mine: mine"
  expect_no_out "theirs"

t "the stash filter twin: a stash on a branch whose name only starts the same is not this branch's"
  R=$(mk_repo); git -C "$R" checkout -q -b fix/mine-too
  printf 'a\n' > "$R/a.txt"; git -C "$R" add a.txt; git -C "$R" stash push -q -m "longer"
  git -C "$R" checkout -q -b fix/mine
  SNIP=$(tr -d '\r' < "$ORPHANS" | awk '/^BRANCH=\$\(git rev-parse/ { p = 1 } p { print } p && /grep -F/ { exit }')
  OUTPUT=$(cd "$R" && eval "$SNIP" 2>&1)
  STATUS=$?
  expect_no_out "longer"

t "close asks one question about Sparkle, in the words B6-7 fixed, and keeps the answer unedited"
  OUTPUT=$(flat "$LEARNING")
  expect_out '> Anything Sparkle got wrong on this task?'
  expect_out "in the person's own words and unedited"
