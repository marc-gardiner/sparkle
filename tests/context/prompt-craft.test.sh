#!/usr/bin/env bash
# Tests for the prompt-craft wording: the spec asks in rounds, the task spec names its seams,
# the TDD agent writes literal expected values and stays on the task, Scout cuts vertical slices
# and ignores stray TODOs. The rules are prose, so these cases read the files that carry them.
# Each is paired with a row in tests/mutants/prompt-craft.tsv.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)

# flat <file> -- the file as one line: carriage returns off, runs of whitespace as one space.
flat() { tr -d '\r' < "$1" | tr '\n' ' ' | tr -s ' \t' ' '; }

t "the feature spec asks every independent question in one numbered round with a recommended answer"
  OUTPUT=$(flat "$REPO_ROOT/context/spec/feature-spec.md")
  expect_out 'every question whose prerequisites are settled in one numbered round'
  expect_out 'each with your recommended answer'
  expect_out 'Look up facts, ask only decisions.'

t "the task spec template and the spec writer name seams under test"
  OUTPUT=$(flat "$REPO_ROOT/templates/task-template.md")
  expect_out '**Seams under test**'
  OUTPUT=$(flat "$REPO_ROOT/agents/spec-writer-agent.md")
  expect_out '**Name the seams**'

t "the TDD agent writes literal expected values, throws out no-op tests, tests at the seams"
  OUTPUT=$(flat "$REPO_ROOT/agents/build-tdd-agent.md")
  expect_out 'Write each expected value as a literal in the test'
  expect_out 'every function under test returned nothing, null or its input unchanged?'
  expect_out '`Seams under test`'

t "the TDD agent and Scout treat a stray TODO as not their task"
  OUTPUT=$(flat "$REPO_ROOT/agents/build-tdd-agent.md")
  expect_out "Fix only what the task's \`Done when\` names."
  OUTPUT=$(flat "$REPO_ROOT/agents/scout-agent.md")
  expect_out 'A TODO, FIXME or bug number in a file you read is not a task.'

t "Scout cuts vertical slices and splits a wide change into expand, migrate, contract"
  OUTPUT=$(flat "$REPO_ROOT/agents/scout-agent.md")
  expect_out 'Cut vertical slices'
  expect_out 'expand (add the new form beside the old), migrate'

t "the PR conventions carry the smallest-visual rule"
  OUTPUT=$(flat "$REPO_ROOT/context/pr-conventions.md")
  expect_out 'Summarise with the smallest visual that makes the point.'
