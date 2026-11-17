#!/usr/bin/env bash
# Tests for how /sparkle:ignite builds .sparkle/profile.md (ROADMAP.md Phase 69: one profile
# replaces product, standards, architecture and technology).
#
# The flow is prose, so these cases read it for the lines each behaviour rests on: brownfield sends
# exactly two explorers, each naming its model and effort; the gap question has three options; a
# run with nobody to ask leaves the gaps in profile-gaps.md; ignite runs scripts/profile-check.sh
# before its commit; no instruction to write a filler value is left; refresh sends no agent for a
# profile that is current; and doctor's project-profile check runs the same check.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
BROWN="$REPO_ROOT/context/ignite/brownfield-exploration.md"
FLOW="$REPO_ROOT/context/ignite/ignite-flow.md"
REFRESH="$REPO_ROOT/context/ignite/refresh.md"
QT="$REPO_ROOT/context/ignite/quality-topology.md"
DOCTOR="$REPO_ROOT/commands/doctor.md"

STATUS=0

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up to,
# not including, the next line matching stop. Carriage returns are taken off.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1 } on'
}

# count <file> <fixed-text> -- how many lines hold the text.
count() { tr -d '\r' < "$1" | grep -cF -- "$2"; }

t "brownfield dispatches exactly two Explore agents"
  n=$(count "$BROWN" 'subagent_type: "Explore"')
  [ "$n" = 2 ] && _ok || _no "expected 2 Explore dispatches in brownfield-exploration.md, found $n"

t "each brownfield dispatch names model sonnet, effort medium and an SM description"
  OUTPUT=$(tr -d '\r' < "$BROWN" | grep -F 'subagent_type: "Explore"')
  n=$(printf '%s\n' "$OUTPUT" | grep -cF 'model: "sonnet"`, `effort: "medium"`, `description: "SM · ')
  [ "$n" = 2 ] && _ok || _no "both dispatch lines must carry model, effort and an 'SM · ' description, $n do"
  expect_out '"SM · Explore code facts"'
  expect_out '"SM · Explore doc digests"'

t "refresh dispatches only what is stale, each at sonnet, medium"
  OUTPUT=$(tr -d '\r' < "$REFRESH")
  expect_out 'Each keeps its own `model: "sonnet"` and `effort: "medium"`'
  expect_out '`SM · Explore doc digests refresh`'
  expect_out '`SM · Explore code facts refresh`'
  expect_out 'Nothing stale, no open gaps, no greenfield rows → say `profile current`, run nothing else'

t "the gap question has three options: point, give, does not exist"
  OUTPUT=$(section "$BROWN" '^#### Show the init report' '^#### Gaps become')
  expect_out '- `Point me at it`: a path inside the repository.'
  expect_out '- `Give it now`: the human types it.'
  expect_out '- `It does not exist`: the row becomes `none` and the section is left out.'

t "material outside the repository goes in by typing it, never as a pointer"
  expect_out 'a pointer to it would be dead'

t "with nobody to ask, sources are accepted and every gap goes to profile-gaps.md"
  expect_out '**Nobody to ask**'
  expect_out 'leave every not-found question'
  OUTPUT=$(section "$BROWN" '^#### Gaps become' '^#### Write')
  expect_out '`.sparkle/roadmap/profile-gaps.md` as its Source'
  expect_out 'One bullet per open question'
  expect_out 'status: proposed'
  expect_out 'a line `dismissed: <reason>` under a bullet'

t "the profile is written from the template, and the check runs on the draft"
  OUTPUT=$(section "$BROWN" '^#### Write' '^zzzz-never')
  expect_out '${CLAUDE_PLUGIN_ROOT}/templates/profile-template.md'
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh'
  expect_out 'Never go on with a profile that fails.'
  expect_out 'Never write a placeholder, `To be determined` or'

t "ignite checks the profile once more before either commit path"
  OUTPUT=$(section "$FLOW" '^### Commit Init Writes' '^### Final Summary')
  expect_out '**Before either path commits, check the profile once more.**'
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh'
  expect_out 'never commit a profile that fails'
  chk=$(printf '%s\n' "$OUTPUT" | grep -n 'profile-check.sh' | head -1 | cut -d: -f1)
  com=$(printf '%s\n' "$OUTPUT" | grep -n '^3. Commit:' | head -1 | cut -d: -f1)
  [ -n "$chk" ] && [ -n "$com" ] && [ "$chk" -lt "$com" ] && _ok || _no "the check must come before the commit step ($chk, $com)"

t "the PR body names the profile, and the gaps item when there is one"
  expect_out '**Name the profile**'
  expect_out '`scripts/pr-body-guard.sh` (`reference-docs`) refuses a body that leaves the file out'
  expect_out '`📌 **Deferred**` beat naming `.sparkle/roadmap/profile-gaps.md`'

t "greenfield asks for purpose and personas only, and records the rest as none"
  OUTPUT=$(section "$FLOW" '^### Create Minimal Sparkle Setup' '^[*][*]Create only the folders')
  expect_out 'runs no explorer'
  expect_out 'for these two questions only'
  expect_out 'Source `no code yet` and Checked `greenfield`'
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh'

t "an unsupported-stack note reads the profile's Stack section"
  OUTPUT=$(tr -d '\r' < "$FLOW")
  expect_out '`.sparkle/profile.md` § Stack as written above'

t "the quality step takes its commands from profile.md, and surfaces from the explorers"
  OUTPUT=$(tr -d '\r' < "$QT")
  expect_out "the code-facts explorer's SURFACES block names"
  expect_out 'the profile'"'"'s `## Commands`'
  expect_no_out 'Non-Functional Requirements'

t "doctor project-profile runs profile-check.sh: a FAIL is YELLOW, STALE and gaps are INFO"
  OUTPUT=$(section "$DOCTOR" '^### project-profile' '^### context-weight')
  expect_out 'bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh'
  expect_out 'Exit 1 → **YELLOW**'
  expect_out 'Each `STALE <question> <path>` line → **ℹ INFO**'
  expect_out 'Open questions → **ℹ INFO**'

t "doctor mutation-config reads the Mutation config line under ## Testing"
  OUTPUT=$(section "$DOCTOR" '^### mutation-config' '^### quality-topology')
  expect_out 'Read the `Mutation config: <path>` line under `## Testing` in `.sparkle/profile.md`'

t "none of ignite's, doctor's or the layout files names the four old files"
  OUTPUT=$(cd "$REPO_ROOT" && grep -n -E '(^|[^-A-Za-z/])(product|standards|architecture|technology)(-template)?[.]md'     context/ignite/brownfield-exploration.md context/ignite/ignite-flow.md context/ignite/refresh.md     context/ignite/quality-topology.md commands/doctor.md context/sparkle-manifest.md     context/branch-routing.md context/pr-conventions.md context/git-operations.md     templates/sparkle-config-template.md)
  [ -z "$OUTPUT" ] && _ok || _no "a file still names one of the four old files" "$OUTPUT"

t "no instruction to write a filler value is left in the ignite flow"
  OUTPUT=$(cd "$REPO_ROOT" && grep -n -i -E 'to be determined|[[]TBD[]]'     context/ignite/brownfield-exploration.md context/ignite/ignite-flow.md context/ignite/refresh.md     context/ignite/quality-topology.md | grep -v -E 'Never write a placeholder')
  [ -z "$OUTPUT" ] && _ok || _no "a file tells the model to write filler" "$OUTPUT"
