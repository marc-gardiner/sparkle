#!/usr/bin/env bash
# Tests that /sparkle:ignite keeps one flow (ROADMAP.md Phase 108): no `e2e` or `ux` subcommand,
# no mode list in the argument hint, no dispatch row, no pointer at the E2E sub-flow files, and a
# plain usage error (then STOP) for any argument at all. /sparkle:verify asks its own setup
# questions on its first browser walk, so ignite has nothing to say about them.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CMD="$REPO_ROOT/commands/ignite.md"
FLOW="$REPO_ROOT/context/ignite/ignite-flow.md"

STATUS=0

t "the command has no argument-hint mode list"
  OUTPUT=$(tr -d '\r' < "$CMD")
  expect_no_out '[e2e|ux]'
  expect_no_out 'argument-hint'

t "the command has no dispatch row, subcommand usage line or phase-gate row for e2e or ux"
  expect_no_out '| `e2e` |'
  expect_no_out '| `ux` |'
  expect_no_out '/sparkle:ignite e2e'
  expect_no_out '/sparkle:ignite ux'
  expect_no_out 'setup hub'

t "the command points at neither moved sub-flow file"
  expect_no_out 'e2e-init.md'
  expect_no_out 'ux-ingest.md'
  OUTPUT=$(tr -d '\r' < "$FLOW")
  expect_no_out 'e2e-init.md'
  expect_no_out 'ux-ingest.md'
  expect_no_out '/sparkle:ignite e2e'
  expect_no_out '/sparkle:ignite ux'

t "any argument gets the usage summary and a STOP, with no redirect"
  OUTPUT=$(tr -d '\r' < "$CMD")
  expect_out 'holds anything else'
  expect_out 'display the usage below and STOP'
  expect_out '/sparkle:ignite takes no arguments.'
  expect_no_out 'moved to'

t "the usage check comes before the preflight"
  a=$(tr -d '\r' < "$CMD" | grep -n 'display the usage below and STOP' | head -1 | cut -d: -f1)
  b=$(tr -d '\r' < "$CMD" | grep -n 'run the preflight per' | head -1 | cut -d: -f1)
  [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ] && _ok || _no "usage ($a) must come before the preflight ($b)"

t "the final summary tells the user nothing to run before verify"
  OUTPUT=$(tr -d '\r' < "$CMD")
  expect_no_out 'Before your first'
  expect_no_out '| Set up browser E2E |'

