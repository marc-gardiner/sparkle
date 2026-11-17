#!/usr/bin/env bash
# Tests for the wiring that has /sparkle:ignite draw the first sparkle profile beside what the
# project already covers outside Sparkle (ROADMAP.md Phase 87, Wave 3c, the baseline;
# docs/quality-programme-design.md § The baseline).
#
# The flow is prose, so these cases read it: context/ignite/quality-topology.md § What there is to propose reads the
# probe's QUALITY section and says a config file never counts as a reading; § Build the proposal passes the
# covered lines to the proposal with --covered; § Show the first picture shows the profile, puts the covered list
# beside it, and copies the list into quality.md's Notes only on a yes. The scripts themselves
# are tested in tests/templates/sparkle-probe.test.sh and
# tests/scripts/quality-topology-check.test.sh.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
QT="$REPO_ROOT/context/ignite/quality-topology.md"
FLOW="$REPO_ROOT/context/ignite/ignite-flow.md"

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up
# to, not including, the next line matching stop (to the end when stop never matches).
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1 } on'
}

STATUS=0

t "the covered list reads the probe's QUALITY section, without running the probe again"
  OUTPUT=$(section "$QT" '^[*][*]d[.] What the project already covers' '^## Build the proposal')
  expect_out "from the probe's \`QUALITY ===\` section"
  expect_out 'do not run it again'
  expect_out '`surface: api <path>` line is an OpenAPI'
  expect_out 'document, and joins (a) as the `api` surface; it covers nothing'

t "the covered list: a config file never counts as a reading, makes no spoke met, writes no evidence, changes no mode"
  expect_out '**A config file never counts as a reading.**'
  expect_out 'it never makes a spoke met, never writes an evidence line, and never changes a mode on'

t "the proposal passes the covered lines to the proposal, which keeps a covered dimension in its bucket"
  OUTPUT=$(section "$QT" '^## Build the proposal' '^## Ask, then write')
  expect_out 'quality-topology-check.sh --propose <surface>[,<surface>...] --covered "<id>=<path>[,<id>=<path>...]"'
  expect_out 'A covered'
  expect_out 'dimension stays in its bucket'
  expect_out 'names the config file beside it as a hint'
  expect_no_out 'A covered dimension is never proposed'
  expect_out '`covered outside Sparkle by <path>`'

t "the covered list: a config file removes nothing from the proposal"
  OUTPUT=$(section "$QT" '^[*][*]d[.] What the project already covers' '^## Build the proposal')
  expect_out 'It also removes nothing from the proposal'
  expect_no_out 'only stops the proposal offering a dimension'

t "the first picture runs last, every time, and shows the profile as it prints it"
  OUTPUT=$(section "$QT" '^## Show the first picture' '^zzzz-never')
  expect_out 'This runs last, every time this file runs'
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-profile.sh --ref <metadata_branch>'
  expect_out 'do not summarise or recompute it'

t "the first picture puts the covered list beside the profile, never in it"
  expect_out 'Covered outside Sparkle (config files, not readings):'
  expect_out '**A config file never counts as a reading**'
  expect_out 'It makes no spoke met, writes no evidence line,'
  expect_out 'and changes no mode.'

t "the first picture asks once, and copies the list into Notes only on yes"
  expect_out "Copy this list into .sparkle/quality.md's Notes? [y/N]"
  expect_out '- **N** → write nothing; the list is shown, not kept.'
  expect_out 'Under `## Notes`, one `### <dimension-id>` heading per covered dimension'

t "the first picture's yes writes nothing under dimensions:, and checks the file"
  expect_out 'Nothing goes under `dimensions:`: a note changes no mode.'
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-topology-check.sh .sparkle/quality.md'

t "the first picture asks nothing when the probe found nothing covered"
  expect_out 'show the
profile alone, ask nothing'

t "ignite-flow points at the picture, and says a config file is never a reading"
  OUTPUT=$(section "$FLOW" '^### Quality Topology' '^### Optional E2E Setup')
  expect_out '(`scripts/quality-profile.sh`)'
  expect_out 'a config file is'
  expect_out 'never a reading'

t "ignite-flow's discovery lists the probe's QUALITY section"
  OUTPUT=$(tr -d '\r' < "$FLOW")
  expect_out '(`QUALITY ===`, read by `§ Quality Topology`)'
