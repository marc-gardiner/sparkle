#!/usr/bin/env bash
# Tests for the prose wiring of two ignite offers: the Story Complete spec gate (universe_path)
# and the profile's Known Failures list, read by the build verifier. The flow is prose, so
# these cases read the files for the lines each behaviour rests on.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
FLOW="$REPO_ROOT/context/ignite/ignite-flow.md"
VERIFIER="$REPO_ROOT/agents/build-verifier-agent.md"
STEP7="$REPO_ROOT/context/build-steps/integration-verification.md"
TEMPLATE="$REPO_ROOT/templates/profile-template.md"

STATUS=0

t "ignite offers the spec gate: finds the folder, lists universes, confirms with --presence"
  OUTPUT=$(tr -d '\r' < "$FLOW")
  expect_out 'nsm-context root'
  expect_out '.story-complete.toml'
  expect_out 'list them and ask which one to gate on, or none'
  expect_out 'scripts/spec-gate.sh --presence'
  expect_out 'write nothing and add one line to'

t "ignite sets the known-failures row from what happened, in every case"
  expect_out 'Set the `known-failures` row in `## Sources` from what happened, in every case'
  expect_out '`none`; Source `no Full Suite to run at ignite`'

t "ignite offers a known-failure row for a test that fails on the target branch too"
  expect_out 'run that test alone on the target branch'
  expect_out 'ask whether to add a row to the profile'\''s `## Known Failures` table'

t "the profile template has the Known Failures section"
  OUTPUT=$(tr -d '\r' < "$TEMPLATE")
  expect_out '## Known Failures'
  expect_out '| Test | What fails | Since | Why known |'

t "the verifier reads the list and reports known and now-passing tests separately"
  OUTPUT=$(tr -d '\r' < "$VERIFIER")
  expect_out '§ Known Failures'
  expect_out 'known_failures:'
  expect_out 'A listed id that ran and passed goes under `known_now_passing:`.'
  expect_out 'any failing test not listed is a failure as before'

t "the verifier keeps the gate honest: a listed failure does not block, an unlisted one does"
  OUTPUT=$(tr -d '\r' < "$STEP7")
  expect_out 'does not count against `verdict`'
  expect_out 'A failing test that is not listed is a failure'
  expect_out 'A `known_now_passing:` entry means the row is stale'
