#!/usr/bin/env bash
# Tests that the prompt files Sparkle ships stay plain: no capitalised emphasis
# (scripts/prompt-emphasis-lint.sh) and no roadmap phase or wave references
# (scripts/history-ref-guard.sh). Each check is run over the real folders below.
# Paired with rows in tests/mutants/prompt-hygiene.tsv.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)

# The folders the sweep has reached. Add a folder here once its files pass both checks; the
# scripts' own default is every folder (commands agents context templates).
SWEPT_DIRS="commands agents context templates"

t "the swept prompt folders have no shouting: capitalised MUST, NEVER, MANDATORY and the rest"
  # shellcheck disable=SC2086
  run_cmd bash "$REPO_ROOT/scripts/prompt-emphasis-lint.sh" --repo "$REPO_ROOT" $SWEPT_DIRS
  expect_exit 0
  expect_out "prompt-emphasis-lint: 0 finding(s)"

t "the swept prompt folders name no roadmap phase or wave"
  # shellcheck disable=SC2086
  run_cmd bash "$REPO_ROOT/scripts/history-ref-guard.sh" --repo "$REPO_ROOT" $SWEPT_DIRS
  expect_exit 0
  expect_out "history-ref-guard: 0 reference(s)"

# A `git show <ref>:<path>` written into a prompt file opens a file the shell may leave empty when
# the read fails, and Git Bash rewrites a slashed ref before the colon. scripts/show-at.sh is the
# one safe read.
t "no prompt file reads a file with git show <ref>:<path>: scripts/show-at.sh does"
  OUTPUT=$(grep -rnE 'git show [^[:space:]]+:[^[:space:]]' "$REPO_ROOT/commands" "$REPO_ROOT/agents" "$REPO_ROOT/context" --include='*.md'); STATUS=0
  expect_no_out "git show"

# One footer: a command's last line is `Next likely:`. These four phrases were the footers that
# drifted from it; a line that starts with one of them is a second footer form.
t "no prompt file ends a display with Recommended next step:, Next steps:, Next step: or Next:"
  OUTPUT=$(grep -rnE '^[[:space:]]*(→[[:space:]]*)?(Recommended next step|Next steps?|Next):' "$REPO_ROOT/commands" "$REPO_ROOT/agents" "$REPO_ROOT/context" "$REPO_ROOT/templates" --include='*.md'); STATUS=0
  expect_no_out ":"   # a hit is "file:line:text", so any output at all fails
