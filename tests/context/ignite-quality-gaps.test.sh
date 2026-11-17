#!/usr/bin/env bash
# Tests for the wiring that has /sparkle:ignite track the quality checks a project could have but
# has not set up: context/ignite/quality-topology.md § Build the proposal sorts what fits into ready, needs setup
# and cannot check yet, asks about each needs-setup line, and writes one roadmap item,
# .sparkle/roadmap/quality-gaps.md, in the shape of profile-gaps.md. The sorting is the script's
# (tests/scripts/quality-topology-check.test.sh); the flow is prose, so these cases read it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
QT="$REPO_ROOT/context/ignite/quality-topology.md"
FLOW="$REPO_ROOT/context/ignite/ignite-flow.md"
REFRESH="$REPO_ROOT/context/ignite/refresh.md"

section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1 } on'
}

STATUS=0

t "the sorted-checks step names the three buckets, and counts what cannot be checked instead of listing it"
  OUTPUT=$(section "$QT" '^## Build the proposal' '^## Ask, then write')
  expect_out '- **Ready**:'
  expect_out '- **Needs setup**:'
  expect_out '- **Cannot check yet**:'
  expect_out 'It is one comment line'
  expect_out 'with a count. Do not list them'

t "the sorted-checks step says a covered dimension stays in its bucket, and a scheduled entry is always advise"
  OUTPUT=$(section "$QT" '^## Build the proposal' '^## Ask, then write')
  expect_out 'dimension stays in its bucket'
  expect_out 'A scheduled entry is always `advise`, even with `--mode enforce`'

t "the setup questions ask about every needs-setup line, not only stated targets, and Skip leads to the tracked item"
  OUTPUT=$(section "$QT" '^## Build the proposal' '^## Ask, then write')
  expect_out 'Ask about every one of those lines, not only the ones a stated target names'
  expect_out '- `Add it`: only for a need that is not typed'
  expect_out '- `Skip`: the dimension stays off, and the tracked-gaps step tracks it'
  expect_out 'Nobody to ask (a non-interactive run): skip every one.'

t "the tracked-gaps step writes quality-gaps.md in profile-gaps.md's shape: proposed, no tasks graph, one bullet per dimension"
  OUTPUT=$(section "$QT" '^4[.] [*][*]Track what is not set up' '^## Ask, then write')
  expect_out '`.sparkle/roadmap/quality-gaps.md`'
  expect_out 'in the shape of `profile-gaps.md`'
  expect_out 'no `tasks:`'
  expect_out 'status: proposed'
  expect_out '- `<dimension id>` — needs <X>; would catch: <the line'"'"'s would-catch text>'

t "the tracked-gaps step closes a bullet when a re-run gets the thing, or on a dismissed: line, and removes the empty file"
  OUTPUT=$(section "$QT" '^4[.] [*][*]Track what is not set up' '^## Ask, then write')
  expect_out 'the bullet goes'
  expect_out 'a line `dismissed: <reason>` under it'
  expect_out 'does not ask about that dimension again'
  expect_out 'The file goes (`git rm`) when no bullet is left'

t "the init summary, file list and PR body carry quality-gaps.md"
  OUTPUT=$(tr -d '\r' < "$FLOW")
  expect_out '`.sparkle/roadmap/quality-gaps.md` - Only when a quality check that fits the project needs something first'
  expect_out '- .sparkle/roadmap/quality-gaps.md  (only when a quality check needs something first and was not set up)'
  expect_out 'roadmap/quality-gaps.md - Quality checks that need something first, one bullet each'
  expect_out 'add a `📌 **Deferred**` beat naming `.sparkle/roadmap/quality-gaps.md`'

t "a re-run keeps the item up to date"
  OUTPUT=$(tr -d '\r' < "$REFRESH")
  expect_out '`.sparkle/roadmap/quality-gaps.md` up to date'
