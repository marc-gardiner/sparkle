#!/usr/bin/env bash
# Tests for /sparkle:spec as the one front door for shaping work (ROADMAP.md Phase 109).
#
# Brainstorm, research and design folded into spec as stages. The wiring is prose, so these
# cases read it: commands/spec.md routes an idea, a question or a task slug, loads each stage's
# file at the step that needs it, dispatches the spec writer, runs the preflight itself (the stage
# files do not), and no command file is left behind for the three folded commands.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SPEC="$REPO_ROOT/commands/spec.md"
FEATURE="$REPO_ROOT/context/spec/feature-spec.md"
STAGE_DIR="$REPO_ROOT/context/spec"

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up
# to, not including, the next line matching stop (to the end when stop never matches). Carriage
# returns are taken off, so a CRLF checkout reads the same.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1; print; next } on'
}

# flat -- stdin with line breaks turned into spaces, so a sentence wrapped across lines reads
# as one.
flat() { tr '\n' ' ' | tr -s ' '; }

STATUS=0
# shellcheck disable=SC2016  # the literal ${CLAUDE_PLUGIN_ROOT} the prose names
ROOT='${CLAUDE_PLUGIN_ROOT}'

# ---------------------------------------------------------------------------
# Routing: what spec is given decides the stage
# ---------------------------------------------------------------------------

t "route: unclear free text gets one multiple-choice question, build or settle"
  OUTPUT=$(section "$SPEC" '^## Route by what was asked' '^### The stages')
  expect_out '"Build something, or settle a question?'
  expect_out 'A. Build something'
  expect_out 'B. Settle a question'

t "route: --topic goes to research; a task or graph slug goes to the task spec"
  OUTPUT=$(section "$SPEC" '^## Route by what was asked' '^### The stages')
  expect_out 'IF --topic was passed:'
  expect_out 'task_match or graph_match → TASK SPEC'

# ---------------------------------------------------------------------------
# Each stage's file is loaded where its stage runs
# ---------------------------------------------------------------------------

t "the feature spec stage loads context/spec/feature-spec.md"
  OUTPUT=$(section "$SPEC" '^### The stages' '^---$' | flat)
  expect_out "**FEATURE SPEC** — read \`$ROOT/context/spec/feature-spec.md\` and follow it"

t "the research stage loads context/spec/research.md"
  OUTPUT=$(section "$SPEC" '^### The stages' '^---$' | flat)
  expect_out "**RESEARCH** — read \`$ROOT/context/spec/research.md\` and follow it"

t "the task spec's research step loads context/spec/research.md on the task slug"
  OUTPUT=$(section "$SPEC" '^#### Research' '^### Options' | flat)
  expect_out "Read \`$ROOT/context/spec/research.md\` and run it on \`<slug>\`"

t "the task spec's options step loads context/spec/design-options.md"
  OUTPUT=$(section "$SPEC" '^### Options' '^#### A design-question task ends here' | flat)
  expect_out "Read \`$ROOT/context/spec/design-options.md\` and follow it for this task"

t "the task spec dispatches the spec writer"
  OUTPUT=$(section "$SPEC" '^#### Spawn the spec writer agent' '^#### Taxonomy lint gate')
  expect_out '- subagent_type: "sparkle:spec-writer-agent"'

t "the spec writer's prompt pastes research's handoff, matched by the task slug"
  OUTPUT=$(section "$SPEC" '^## Research Handoff' '^## Discovery Context' | flat)
  expect_out 'Glob `.sparkle/research/<slug>-*-handoff.md` finds a file in this checkout'

t "a design-question task ends after its options, pointing at close"
  OUTPUT=$(section "$SPEC" '^#### A design-question task ends here' '^---$')
  expect_out 'Next likely: /sparkle:close <slug>'

t "the feature spec writes numbered success criteria in the shared shape"
  OUTPUT=$(tr -d '\r' < "$FEATURE")
  expect_out 'success_criteria:
  - SC-1: '

# ---------------------------------------------------------------------------
# The preflight runs once, in the command
# ---------------------------------------------------------------------------

t "spec runs the preflight"
  OUTPUT=$(section "$SPEC" '^## Entry' '^## Route by what was asked')
  expect_out "**Run the preflight per \`$ROOT/context/preflight.md\`**"

t "no stage file under context/spec/ runs the preflight again"
  bad=""
  for f in "$STAGE_DIR"/*.md; do
    [ -f "$f" ] || continue
    grep -q 'Run the preflight' "$f" && bad="$bad ${f#"$REPO_ROOT"/}"
  done
  if [ -f "$FEATURE" ] && [ -z "$bad" ]; then _ok
  else _no "stage files that run the preflight:${bad:- (no feature-spec.md found)}"; fi

# ---------------------------------------------------------------------------
# What the stages read: the one project profile (ROADMAP.md Phase 69)
# ---------------------------------------------------------------------------

t "research's init check looks for .sparkle/profile.md"
  OUTPUT=$(section "$STAGE_DIR/research.md" '^## Preconditions' '^2[.] ' | flat)
  expect_out 'Use **Glob** for `.sparkle/profile.md`'
  expect_no_out '.sparkle/product.md'

t "the task spec's startup reads take the profile, not the four old files"
  OUTPUT=$(section "$SPEC" '^## Startup Reads' '^Then explore' | flat)
  expect_out 'show-at.sh" <metadata_branch> .sparkle/profile.md'
  expect_no_out '.sparkle/standards.md'
  expect_no_out '.sparkle/technology.md'

# ---------------------------------------------------------------------------
# The folded commands are gone
# ---------------------------------------------------------------------------

for name in brainstorm research design; do
  t "no command file named $name"
    if [ ! -e "$REPO_ROOT/commands/$name.md" ]; then _ok
    else _no "commands/$name.md still exists: $name is a stage of /sparkle:spec now"; fi
done
