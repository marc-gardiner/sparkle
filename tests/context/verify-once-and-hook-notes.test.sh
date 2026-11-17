#!/usr/bin/env bash
# Tests for two small prompt fixes:
#   - verify runs each case once, with stdout, stderr and the exit code written apart;
#   - the build steps say what a hook records instead of sending the session to read it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)

# flat <file> -- the file with carriage returns taken off and line breaks turned into spaces.
flat() { tr -d '\r' < "$REPO_ROOT/$1" | tr '\n' ' ' | tr -s ' '; }

t "verify runs a command once with stdout, stderr and the exit code apart"
  OUTPUT=$(flat context/verify/entry-point.md)
  expect_out 'run it once, with stdout, stderr and the exit code written apart in that one call'
  expect_out "<command> >\"\$out\" 2>\"\$err\"; echo \"exit=\$?\""
  expect_out 'Do this once per bad-input case too.'

t "build steps say what the hook records instead of pointing at its source"
  OUTPUT=$(flat context/build-steps/tdd.md)
  expect_out 'there is nothing for you to read or call'
  expect_no_out 'hooks/test-run-record.sh'
  OUTPUT=$(flat context/build-steps/git-completion.md)
  expect_out 'you need not read it'
  expect_no_out 'hooks/test-run-record.sh'
  OUTPUT=$(flat context/affected-test-selection.md)
  expect_no_out 'hooks/test-run-record.sh'
