#!/usr/bin/env bash
# Tests for the TDD agent's user journey rule (ROADMAP.md Phase 69, Track C fix):
#
#   A task that keeps spec does not always have a user journey document: journey design is an
#   optional part of /sparkle:spec's options stage. The agent's STOP for a missing journey
#   document applies only when the task file names one that is not on disk. A task file that names
#   none is tested against its own acceptance criteria, and the build goes on.
#
# The rule is prose, so these cases read agents/build-tdd-agent.md. Each is paired with a row in
# tests/mutants/build-tdd-journey.tsv that puts the old unconditional STOP back.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
TDD="$REPO_ROOT/agents/build-tdd-agent.md"

# flat <file> -- the file as one line: carriage returns off, runs of whitespace as one space.
flat() { tr -d '\r' < "$1" | tr '\n' ' ' | tr -s ' \t' ' '; }

t "the missing-journey STOP is conditional on the task file naming a journey document"
  OUTPUT=$(flat "$TDD")
  expect_out 'Only when the task file names a user journey document and that file is not on disk, STOP and report:'
  expect_no_out 'If no user journey document exists for a spec task, STOP'

t "a task file that names no journey document is tested against its own acceptance criteria, and the build goes on"
  OUTPUT=$(flat "$TDD")
  expect_out 'ELSE (the task file names no journey document): → Test the acceptance criteria in the task file'
  expect_out 'and go on. This is not an error.'
  expect_out 'A task file that names none is not this case.'

t "the dispatch input says the journey path is passed only when the task file names one"
  OUTPUT=$(flat "$TDD")
  expect_out '**User Journey Document** path (only when the task file names one)'

t "the stale term 'spec task' is gone from the journey section"
  OUTPUT=$(flat "$TDD")
  expect_no_out 'for a spec task'
  expect_no_out 'MANDATORY for spec tasks'
  expect_no_out 'No user journey document found for spec task.'
