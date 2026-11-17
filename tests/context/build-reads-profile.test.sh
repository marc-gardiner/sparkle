#!/usr/bin/env bash
# Tests for the build and verify readers of .sparkle/profile.md (ROADMAP.md Phase 69, Track C):
#
#   - build's SYSTEM PATTERNS block (P3) is the output of
#     `profile-check.sh --print principles,testing,layout --ref <metadata_branch>`, a script copy
#     rather than a model trim
#   - the verifier step, the verifier agent and /sparkle:verify read the commands from profile.md § Commands and the
#     failing tests already known from § Known Failures
#   - the standards check writes a deferred security upgrade into a `proposed` roadmap item, not into a prose file
#   - build's Sparkle-files update edits only a profile section whose state is `value`
#
# The flow is prose, so these cases read the files that carry each rule. Each is paired with a row in
# tests/mutants/build-reads-profile.tsv that takes the rule out.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
BUILD="$REPO_ROOT/commands/build.md"
S7="$REPO_ROOT/context/build-steps/integration-verification.md"
S8A="$REPO_ROOT/context/build-steps/standards-check.md"
VERIFIER="$REPO_ROOT/agents/build-verifier-agent.md"
S10="$REPO_ROOT/context/build-steps/update-sparkle-files.md"
LOADING="$REPO_ROOT/context/batched-context-loading.md"
ENTRY="$REPO_ROOT/context/verify/entry-point.md"

# flat <file> -- the file as one line: carriage returns off, runs of whitespace as one space.
flat() { tr -d '\r' < "$1" | tr '\n' ' ' | tr -s ' \t' ' '; }

t "build's SYSTEM PATTERNS block is the output of profile-check.sh --print, read from the metadata branch"
  OUTPUT=$(flat "$BUILD")
  expect_out '### SYSTEM PATTERNS (P3)'
  expect_out 'scripts/profile-check.sh --print principles,testing,layout --ref <metadata_branch>'
  expect_out 'The script copies the three sections verbatim, so you do not trim or reword them.'

t "the injection table names the same script call as P3's source"
  OUTPUT=$(flat "$LOADING")
  expect_out 'scripts/profile-check.sh --print principles,testing,layout --ref <metadata_branch>'

t "the verifier takes its commands from profile.md § Commands and its known failures from § Known Failures"
  OUTPUT=$(flat "$S7")
  expect_out 'Take the command from `.sparkle/profile.md` § Commands § Test'
  expect_out 'Take the command from `.sparkle/profile.md` § Commands § Build'
  expect_out 'Take the command from `.sparkle/profile.md` § Commands § Lint'
  expect_out '`.sparkle/profile.md` § Known Failures lists tests that already fail on the target branch.'

t "the verifier reads § Known Failures and its commands from profile.md"
  OUTPUT=$(flat "$VERIFIER")
  expect_out 'Read `.sparkle/profile.md` § Known Failures in the worktree'
  expect_out '(from `profile.md` § Commands § Test)'

t "/sparkle:verify reads § Known Failures from profile.md, and the entry point § Commands § Run"
  OUTPUT=$(flat "$REPO_ROOT/commands/verify.md")
  expect_out 'A failing test listed in `.sparkle/profile.md` § Known Failures does not count'
  OUTPUT=$(flat "$ENTRY")
  expect_out '2. `.sparkle/profile.md` § Commands → `### Run`.'

t "the entry point takes the task's own Invocation Method first, and the profile's Run second (RUN-LOG item 28)"
  OUTPUT=$(flat "$ENTRY")
  expect_out "1. The task's own \`### Invocation Method\` in its \`## Specification\`"
  expect_out 'Use the first one found. Print which source it came from.'

t "the standards check writes a deferred security upgrade as a proposed roadmap item"
  OUTPUT=$(flat "$S8A")
  expect_out 'add it to the one roadmap item `.sparkle/roadmap/security-debt.md` (`status: proposed`)'
  expect_out 'route this write to `metadata_branch` (via `sparkle/admin`)'
  expect_out 'write no `tasks:` graph'
  expect_no_out 'append to `.sparkle/product.md`'

t "the Sparkle-files update edits a profile section only when it is a value section"
  OUTPUT=$(flat "$S10")
  expect_out 'Only a section whose state in `## Sources` is `value`'
  expect_out 'A `derived` section'
  expect_out 'so never edit it'
