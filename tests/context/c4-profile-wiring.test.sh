#!/usr/bin/env bash
# Tests for /sparkle:c4 reading the one project profile and keeping a pointer line (ROADMAP.md
# Phase 69, Track D2). The wiring is prose, so these cases read it: c4 hashes profile.md, reads
# profile sections at the context step and pastes them into the container dispatch, writes one pointer line under
# `## Architecture` itself, and no agent is left to annotate architecture.md or technology.md.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
C4="$REPO_ROOT/commands/c4.md"
CONTAINER_STEP="$REPO_ROOT/context/c4-steps/container.md"
CONTEXT_STEP="$REPO_ROOT/context/c4-steps/context-level.md"
EXTERNAL="$REPO_ROOT/context/c4-external-integrations.md"

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up
# to, not including, the next line matching stop. Carriage returns are taken off.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1; print; next } on'
}

# flat -- stdin with line breaks turned into spaces, so a sentence wrapped across lines reads as one.
flat() { tr '\n' ' ' | tr -s ' '; }

STATUS=0

t "the Pointer Line writes the pointer line under the profile's Architecture section"
  OUTPUT=$(section "$C4" '^### Pointer Line' '^### Update Manifest' | flat)
  expect_out '`Generated C4 docs: .sparkle/c4/c4-index.md`'
  expect_out '`.sparkle/profile.md` has a `## Architecture` section'

t "the Pointer Line dispatches no agent and writes nothing when the profile has no Architecture section"
  OUTPUT=$(section "$C4" '^### Pointer Line' '^### Update Manifest' | flat)
  expect_out 'No agent.'
  expect_out 'write nothing'
  expect_no_out 'subagent_type'

t "no agent file is left to annotate architecture.md or technology.md"
  if [ ! -e "$REPO_ROOT/agents/c4-annotator-agent.md" ]; then _ok
  else _no "agents/c4-annotator-agent.md still exists"; fi
  OUTPUT=$(grep -rl 'c4-annotator' "$REPO_ROOT/commands" "$REPO_ROOT/agents" "$REPO_ROOT/context" "$REPO_ROOT/templates" 2>/dev/null)
  if [ -z "$OUTPUT" ]; then _ok; else _no "still names the retired annotator" "$OUTPUT"; fi

t "the manifest's tracked inputs are profile.md and the IaC files"
  OUTPUT=$(section "$C4" '^- Tracked Inputs:' '^$' | flat)
  expect_out 'hashes of `profile.md` and each IaC file'

t "the context step is skipped only while profile.md's hash is unchanged"
  OUTPUT=$(section "$C4" '^### Context Level' '^### Pointer Line' | flat)
  expect_out '`profile.md` content hash unchanged from manifest tracked-inputs'

t "the context step reads profile sections with profile-check --print"
  OUTPUT=$(flat < "$CONTEXT_STEP")
  expect_out 'scripts/profile-check.sh --print purpose,personas,external-systems,architecture,stack,layout'

t "the container dispatch pastes profile sections with profile-check --print"
  OUTPUT=$(flat < "$CONTAINER_STEP")
  expect_out 'scripts/profile-check.sh --print architecture,layout,commands,personas,external-systems,stack'

t "external-integration discovery starts from the profile's External systems section"
  OUTPUT=$(flat < "$EXTERNAL")
  expect_out '### 1. `.sparkle/profile.md` § External systems'
