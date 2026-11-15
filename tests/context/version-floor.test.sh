#!/usr/bin/env bash
# The format floor in context/preflight.md: the major below which a project's .sparkle/ files are
# too old to run. It has to be a whole number, and it cannot sit above the plugin's own major, or
# every project would stop. Each case is paired with a row in tests/mutants/output-cleanup-v.tsv.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
PREFLIGHT="$REPO_ROOT/context/preflight.md"

floor=$(tr -d '\r' < "$PREFLIGHT" | sed -n 's/^The format floor is \([^:]*\):.*/\1/p')
plugin_major=$(tr -d '\r' < "$REPO_ROOT/.claude-plugin/plugin.json" | sed -n 's/.*"version": *"\([0-9]*\)\..*/\1/p')

t "the format floor is a whole number"
  if [[ "$floor" =~ ^[0-9]+$ ]]; then STATUS=0; else STATUS=1; fi; OUTPUT="floor=[$floor]"
  expect_exit 0

t "the format floor is at or below the plugin's major"
  if [[ "$floor" =~ ^[0-9]+$ && "$plugin_major" =~ ^[0-9]+$ && "$floor" -le "$plugin_major" ]]; then STATUS=0; else STATUS=1; fi
  OUTPUT="floor=[$floor] plugin major=[$plugin_major]"
  expect_exit 0

t "the stop bullet compares the project's major with the floor"
  OUTPUT=$(grep -c "major version is below the format floor" "$PREFLIGHT")
  expect_out '1'

t "a command started by /sparkle:go counts as the same invocation for the context line"
  OUTPUT=$(grep -c 'started by `/sparkle:go` counts as the same invocation' "$PREFLIGHT")
  expect_out '1'
