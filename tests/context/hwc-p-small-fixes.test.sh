#!/usr/bin/env bash
# Tests for the Hello World cost run's small fixes (task P):
#   - `.claude-logs/` (the verifier agent's saved output) is ignored beside `.sparkle/.test-logs/`:
#     ignite adds it, doctor C2 checks it, the Hello World fixture ignores it (checked by git
#     itself), and build's Step 11 says it needs no action;
#   - verify runs each case once, with stdout, stderr and the exit code written apart;
#   - the build steps say what a hook records instead of sending the session to read it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)

# flat <file> -- the file with carriage returns taken off and line breaks turned into spaces.
flat() { tr -d '\r' < "$REPO_ROOT/$1" | tr '\n' ' ' | tr -s ' '; }

t "ignite adds .claude-logs/ to the .gitignore it writes"
  OUTPUT=$(flat context/ignite/ignite-flow.md)
  expect_out '`.claude-logs/` holds the full output the verifier agent saves'
  expect_out 'create it with the three lines'

t "doctor C2 checks .claude-logs/ and names the fix"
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

t "step 11 says .claude-logs/ needs no action"
  OUTPUT=$(flat context/build-steps/step11-git-completion.md)
  expect_out '`.claude-logs/` (the verifier agent'"'"'s saved command output) is gitignored and needs no action'

t "verify runs a command once with stdout, stderr and the exit code apart"
  OUTPUT=$(flat context/verify/entry-point.md)
  expect_out 'run it once, with stdout, stderr and the exit code written apart in that one call'
  expect_out "<command> >\"\$out\" 2>\"\$err\"; echo \"exit=\$?\""
  expect_out 'Do this once per bad-input case too.'

t "build steps say what the hook records instead of pointing at its source"
  OUTPUT=$(flat context/build-steps/step3-tdd.md)
  expect_out 'there is nothing for you to read or call'
  expect_no_out 'hooks/test-run-record.sh'
  OUTPUT=$(flat context/build-steps/step11-git-completion.md)
  expect_out 'you need not read it'
  expect_no_out 'hooks/test-run-record.sh'
  OUTPUT=$(flat context/affected-test-selection.md)
  expect_no_out 'hooks/test-run-record.sh'
