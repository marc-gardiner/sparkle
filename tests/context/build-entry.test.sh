#!/usr/bin/env bash
# Tests for /sparkle:build as the one command that builds every task (ROADMAP.md Phase 110).
#
# /sparkle:task folded into /sparkle:build. The wiring is prose, so these cases read it:
# commands/build.md runs Scout for a new request and builds a one-task, silent-approval graph
# that drops spec straight away; it routes a task that drops spec to
# context/build-steps/spec-dropped.md; every build gets its worktree from
# scripts/worktree-setup.sh, which cuts a new <type>/<slug> branch from origin/<pr_target>;
# --ci-repair goes to context/ci-repair.md and nothing else; the build phase gate lets a task
# that drops spec through; and no commands/task.md is left behind.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
BUILD="$REPO_ROOT/commands/build.md"
GATES="$REPO_ROOT/context/phase-gates.md"

# section <file> <start-pattern> <stop-pattern> -- the lines from the first match of start up
# to, not including, the next line matching stop (to the end when stop never matches). Carriage
# returns are taken off, so a CRLF checkout reads the same.
section() {
  tr -d '\r' < "$1" | awk -v a="$2" -v b="$3" 'on && $0 ~ b { exit } $0 ~ a { on = 1; print; next } on'
}

# flat -- stdin with line breaks turned into spaces, so a sentence wrapped across lines reads
# as one.
flat() { tr '\n' ' ' | tr -s ' '; }

# shellcheck disable=SC2016  # the literal ${CLAUDE_PLUGIN_ROOT} the prose names
ROOT='${CLAUDE_PLUGIN_ROOT}'

# ---------------------------------------------------------------------------
# The front door: a task slug or a request
# ---------------------------------------------------------------------------

t "the frontmatter says build takes a task slug or a request, and the moved flags"
  OUTPUT=$(tr -d '\r' < "$BUILD" | grep -a '^argument-hint:')
  expect_out '<task-slug | "request">'
  expect_out '[--slug <slug>]'
  expect_out '[--ci-repair]'
  OUTPUT=$(tr -d '\r' < "$BUILD" | grep -a '^description:')
  expect_out 'Takes a task slug, or a request that Scout sizes first'

t "a request runs Scout, and only a one-task silent graph that drops spec is built at once"
  OUTPUT=$(section "$BUILD" '^## Scout a new request' '^## Route by the task')
  expect_out "Run Scout per \`$ROOT/context/scout.md\` § The steps, with the request as its input."
  # Not flattened: the gate's line has two spaces, `approval  silent`.
  expect_out 'IF the graph is exactly one task AND the gate printed `approval  silent` AND the task drops `spec`:'
  OUTPUT=$(printf '%s\n' "$OUTPUT" | flat)
  expect_out 'Next likely: /sparkle:spec <slug> (the task keeps spec)'
  expect_out 'STOP — each task is its own session.'

t "a free-text argument that is no graph slug goes to Scout"
  OUTPUT=$(section "$BUILD" '^## Read the argument' '^## Scout a new request')
  expect_out '→ § Scout a new request: it is a new request'

# ---------------------------------------------------------------------------
# Routing a task slug by its steps
# ---------------------------------------------------------------------------

t "a task that keeps spec with no branch is sent to /sparkle:spec"
  OUTPUT=$(section "$BUILD" '^## Route by the task' '^### Can it start' | flat)
  expect_out '**It keeps `spec`.**'
  expect_out 'and `Fix: /sparkle:spec <slug>`, and STOP. Create nothing.'

t "a task that drops spec loads context/build-steps/spec-dropped.md, one pass"
  OUTPUT=$(section "$BUILD" '^## A task that drops spec: one pass' '^### The spec check' | flat)
  expect_out "Read \`$ROOT/context/build-steps/spec-dropped.md\` and follow it."
  expect_out 'There is no earlier-phases check, no reading of a phase, no phase tick and no phase gate'

t "a task that drops spec because a failing test defines done hands its repro tests to the TDD agent"
  OUTPUT=$(tr -d '' < "$REPO_ROOT/context/build-steps/spec-dropped.md" | flat)
  expect_out 'When the entry names `repro:` tests, add to the first TDD prompt'
  expect_out 'run them first, on their own, as the failing run'

t "a task that drops spec gets its task file at intake, with no Implementation Roadmap"
  OUTPUT=$(section "$BUILD" '^## The task file, written at intake' '^## Read the task; find the phase' | flat)
  expect_out '**Branch**: <type>/<slug>'
  expect_out '**No `## Implementation Roadmap`.**'
  expect_out 'git -C <worktreePath> push -u origin <type>/<slug>'

# ---------------------------------------------------------------------------
# Every build gets a worktree
# ---------------------------------------------------------------------------

t "§ Create the worktree calls worktree-setup.sh, with origin/<pr_target> as the base for a new branch"
  OUTPUT=$(section "$BUILD" '^### Create the worktree' '^[|] Exit' | flat)
  expect_out 'bash "${CLAUDE_PLUGIN_ROOT}/scripts/worktree-setup.sh" "<repo>"'
  expect_out 'Give `"origin/<pr_target>"` when this build creates the branch'

t "a missing branch is created for a task that drops spec, and refused for one that keeps it"
  OUTPUT=$(section "$BUILD" '^### Confirm the worktree' '^### Create the worktree')
  expect_out '→ The task drops `spec` (§ Route by the task'"'"'s steps): § Create the worktree creates the branch and its worktree.'
  expect_out '→ The task keeps `spec`: STOP and show:'
  expect_out 'There is no <type>/<slug> branch yet. [no task branch]'
  expect_out 'Fix: /sparkle:spec <slug>'

t "build names one branch prefix"
  OUTPUT=$(tr -d '\r' < "$BUILD")
  expect_no_out 'task/<slug>'

# ---------------------------------------------------------------------------
# --ci-repair moved in from task, as it was
# ---------------------------------------------------------------------------

t "--ci-repair diverts to the one procedure and nothing after § Read the argument runs"
  OUTPUT=$(section "$BUILD" '^## Read the argument' '^## Scout a new request')
  expect_out 'IF it contains `--ci-repair`:'
  expect_out 'Follow ${CLAUDE_PLUGIN_ROOT}/context/ci-repair.md and'
  expect_out 'no step after this one runs'
  expect_out 'pass its slug'

# ---------------------------------------------------------------------------
# The build phase gate lets a task that drops spec through
# ---------------------------------------------------------------------------

t "build's plan check reads the approved graph through step-dropped.sh before it refuses"
  OUTPUT=$(section "$GATES" '^1[.] [*][*]Task has a populated plan' '^2[.] ' | flat)
  expect_out "bash $ROOT/scripts/step-dropped.sh"
  expect_out '<slug> spec'
  expect_out 'The check passes.'
  expect_out 'and the task keeps `spec`:'

# ---------------------------------------------------------------------------
# /sparkle:task is gone
# ---------------------------------------------------------------------------

t "no commands/task.md is left behind"
  if [ -e "$REPO_ROOT/commands/task.md" ]; then _no "commands/task.md still exists"; else _ok; fi

# CR-521: worktree-setup.sh adds a short suffix to the folder name when the plain one is taken, so
# the path on disk can differ from <root>/<branch-with-slashes-as-hyphens>. § Confirm the worktree
# found the worktree by that plain path, so the next phase fell through to § Create the worktree
# and git refused a branch that was already checked out. It finds the worktree by its branch now.
t "§ Confirm the worktree finds a worktree by its branch, whatever its path is called"
  OUTPUT=$(section "$BUILD" '^### Confirm the worktree' '^### Create the worktree' | flat)
  expect_out 'A worktree is found by its branch, never by its path.'
  expect_out 'worktreePath = that entry'"'"'s path, whatever it is called'
  expect_no_out 'its path matches WORKTREE_PATH'
