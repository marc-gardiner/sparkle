#!/usr/bin/env bash
# Tests that `.claude-logs/` (the verifier agent's saved output) is ignored beside `.sparkle/.test-logs/`:
# ignite adds it, doctor's `gitignore-entries` check names it, the Hello World fixture ignores it
# (checked by git itself), and build's phase commit says it needs no action.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)

# flat <file> -- the file with carriage returns taken off and line breaks turned into spaces.
flat() { tr -d '\r' < "$REPO_ROOT/$1" | tr '\n' ' ' | tr -s ' '; }

t "ignite adds .claude-logs/ to the .gitignore it writes"
  OUTPUT=$(flat context/ignite/ignite-flow.md)
  expect_out '`.claude-logs/` holds the full output the verifier agent saves'
  expect_out 'create it with the three lines'

t "doctor's gitignore-entries check names .claude-logs/ and the fix"
  OUTPUT=$(flat commands/doctor.md)
  expect_out "grep -E '(^|/)\\.claude-logs' .gitignore"
  expect_out "\`'.claude-logs/'\`"

t "git ignores .claude-logs/ in the Hello World fixture"
  D=$(mktemp -d)
  cp "$REPO_ROOT/benchmark/fixtures/hello-world/.gitignore" "$D/.gitignore"
  git -C "$D" init -q
  mkdir "$D/.claude-logs"
  : > "$D/.claude-logs/ci.log"
  STATUS=0
  OUTPUT=$(git -C "$D" check-ignore .claude-logs/ci.log 2>&1) || STATUS=$?
  expect_exit 0

t "the phase commit says .claude-logs/ needs no action"
  OUTPUT=$(flat context/build-steps/git-completion.md)
  expect_out '`.claude-logs/` (the verifier agent'"'"'s saved command output) is gitignored and needs no action'
