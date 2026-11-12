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
