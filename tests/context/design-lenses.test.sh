#!/usr/bin/env bash
# Tests for the options stage running its design work in the /sparkle:spec session, and for the
# context level of /sparkle:c4 written by the c4 session. The wiring is prose, so these cases read
# it: each design type in the taxonomy points at a lens file that exists, design-options.md loads
# each lens by path and dispatches nothing, every lens ends in a decision, and the folded agents
# (four design agents, c4-context-agent) are gone with nothing still dispatching them.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OPTIONS="$REPO_ROOT/context/spec/design-options.md"
LENSES="$REPO_ROOT/context/spec/design-lenses"
TAXONOMY="$REPO_ROOT/context/canonical-taxonomy.md"
C4="$REPO_ROOT/commands/c4.md"
CONTEXT_STEP="$REPO_ROOT/context/c4-steps/context-level.md"

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up
# to, not including, the next line matching stop. Carriage returns are taken off.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1; print; next } on'
}

# flat -- stdin with line breaks turned into spaces, so a sentence wrapped across lines reads as one.
flat() { tr '\n' ' ' | tr -s ' '; }

STATUS=0
# shellcheck disable=SC2016  # the literal ${CLAUDE_PLUGIN_ROOT} the prose names
ROOT='${CLAUDE_PLUGIN_ROOT}'

# ---------------------------------------------------------------------------
# Design types point at lens files that exist
# ---------------------------------------------------------------------------

for pair in "Architecture:architecture" "User Journey:user-journey" "UI/UX:uiux" "Algorithm:algorithm"; do
  type=${pair%%:*}
  lens=${pair##*:}

  t "the taxonomy maps design type $type to its lens file"
    OUTPUT=$(section "$TAXONOMY" '^## `taxonomy://DESIGN_TYPE`' '^---$' | flat)
    expect_out "$type → context/spec/design-lenses/$lens.md"

  t "the lens file for $type exists"
    if [ -s "$LENSES/$lens.md" ]; then _ok; else _no "context/spec/design-lenses/$lens.md is missing or empty"; fi

  t "design-options.md loads the $type lens by path"
    OUTPUT=$(flat < "$OPTIONS")
    expect_out "$ROOT/context/spec/design-lenses/$lens.md"

  t "the $type lens ends in a decision the output check looks for"
    OUTPUT=$(cat "$LENSES/$lens.md" 2>/dev/null)
    expect_out '**Chosen**: Option [N] - [Name]'
    expect_out '**Status**: DECIDED'
done

# ---------------------------------------------------------------------------
# The stage runs in the session: no dispatch
# ---------------------------------------------------------------------------

t "design-options.md dispatches no agent"
  OUTPUT=$(cat "$OPTIONS")
  expect_no_out 'subagent_type'
  expect_no_out 'Task tool call'

t "design-options.md says the spec session does the work"
  OUTPUT=$(flat < "$OPTIONS")
  expect_out 'The `/sparkle:spec` session does the design work itself'

t "design-options.md reads a lens only for a pending type"
  OUTPUT=$(flat < "$OPTIONS")
  expect_out 'Read a lens only for a type the task file lists as pending'

# ---------------------------------------------------------------------------
# The folded agents are gone
# ---------------------------------------------------------------------------

for name in design-architecture-agent design-uiux-agent design-algorithm-agent design-user-journey-agent c4-context-agent; do
  t "no agent file named $name"
    if [ ! -e "$REPO_ROOT/agents/$name.md" ]; then _ok
    else _no "agents/$name.md still exists: its work is done in the calling session now"; fi

  t "nothing dispatches $name"
    OUTPUT=$(grep -rl "sparkle:$name" "$REPO_ROOT/commands" "$REPO_ROOT/agents" "$REPO_ROOT/context" 2>/dev/null)
    if [ -z "$OUTPUT" ]; then _ok; else _no "still dispatches sparkle:$name" "$OUTPUT"; fi
done

# ---------------------------------------------------------------------------
# /sparkle:c4 writes the context level itself
# ---------------------------------------------------------------------------

t "c4's Context Level reads the context step file and dispatches no agent"
  OUTPUT=$(section "$C4" '^### Context Level' '^### Pointer Line' | flat)
  expect_out "$ROOT/context/c4-steps/context-level.md"
  expect_no_out 'subagent_type'

t "c4's Context Level keeps its skip rule on the profile hash"
  OUTPUT=$(section "$C4" '^### Context Level' '^### Pointer Line' | flat)
  expect_out '`profile.md` content hash unchanged from manifest tracked-inputs'

t "the context step still runs the approval gate on c4-context.md"
  OUTPUT=$(flat < "$CONTEXT_STEP")
  expect_out 'No removals and no material alterations'
  expect_out '`--reject-all`'
  expect_out 'c4-context.md.pending-approval.md'

t "the context step keeps the no-tech rule"
  OUTPUT=$(flat < "$CONTEXT_STEP")
  expect_out '**No tech.**'

t "the context step reads no source code"
  OUTPUT=$(flat < "$CONTEXT_STEP")
  expect_out 'Source code is not read here'
