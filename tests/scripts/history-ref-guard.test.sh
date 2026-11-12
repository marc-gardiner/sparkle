#!/usr/bin/env bash
# Tests for scripts/history-ref-guard.sh: a prompt file names no roadmap phase or wave. A
# procedure's own phases (a build's, /sparkle:c4's levels, the research stages) are not history
# and pass: told apart by the number's size, by a lowercase "phase", and by a pointer to
# ROADMAP, CHANGELOG or a design record on the same or the previous line.
#
# Fixtures are plain folders with a commands/ or agents/ file each; the script needs no git.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
GUARD_SH="$REPO_ROOT/scripts/history-ref-guard.sh"
run_ref() { run_cmd bash "$GUARD_SH" "$@"; }

# mk_prompts <file-under-the-folder> <content> -- a throwaway folder holding that one file.
mk_prompts() {
  local d
  d=$(mktemp -d "$TEST_TMP/refs.XXXXXX")
  mkdir -p "$d/$(dirname "$1")"
  printf '%s\n' "$2" > "$d/$1"
  printf '%s' "$d"
}

# --- found ----------------------------------------------------------------------------------

t "found: a large phase number is history, at its file and line"
  T=$(mk_prompts agents/a.md $'# A\n\nDescription (Phase 89) of the agent.')
  run_ref --repo "$T"
  expect_exit 1
  expect_out "agents/a.md:3: Phase 89"
  expect_out "history-ref-guard: 1 reference(s)"

t "found: a phase number with a letter suffix, and a number of 10 or more, are read whole"
  T=$(mk_prompts commands/a.md $'It landed in Phase 18a.\nAnd Phase 10 too.\nNot Phase 9 though.')
  run_ref --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:1: Phase 18a"
  expect_out "commands/a.md:2: Phase 10"
  expect_no_out "commands/a.md:3"

t "found: every wave is history, whatever its number"
  T=$(mk_prompts commands/a.md $'Wave 0 § 5 sets it.\nSee Wave 3b item 1b.')
  run_ref --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:1: Wave 0"
  expect_out "commands/a.md:2: Wave 3b"

t "found: a small phase number beside a ROADMAP or CHANGELOG pointer is history"
  T=$(mk_prompts commands/a.md $'This is a gate (ROADMAP.md Phase 2).\nA plain line between.\nSee CHANGELOG.md, Phase 5.')
  run_ref --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:1: Phase 2"
  expect_out "commands/a.md:3: Phase 5"

t "found: a small phase number beside a design record or a docs/ file is history"
  T=$(mk_prompts commands/a.md $'The design record explains Phase 3.\nA plain line between.\nSee docs/quality-design.md for Phase 4.')
  run_ref --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:1: Phase 3"
  expect_out "commands/a.md:3: Phase 4"

t "found: a pointer on the line before counts, so a wrapped sentence is still caught"
  T=$(mk_prompts commands/a.md $'the script replaces that step (ROADMAP.md\nPhase 8).')
  run_ref --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:2: Phase 8"

t "found: the plural, and several references on one line"
  T=$(mk_prompts commands/a.md 'Phases 12 and Phase 14, then Wave 2.')
  run_ref --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:1: Phases 12"
  expect_out "commands/a.md:1: Phase 14"
  expect_out "commands/a.md:1: Wave 2"
  expect_out "3 reference(s)"

t "found: a reference inside a code block or a code span is read too"
  T=$(mk_prompts commands/a.md $'```\n# built in Phase 87\n```\nSee `Phase 61`.')
  run_ref --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:2: Phase 87"
  expect_out "commands/a.md:4: Phase 61"

t "found: every default folder is read (commands, agents, context, templates)"
  T=$(mk_prompts commands/a.md 'Phase 20')
  mkdir -p "$T/agents" "$T/context/deep" "$T/templates"
  printf 'Phase 21\n' > "$T/agents/b.md"
  printf 'Wave 1\n' > "$T/context/deep/c.md"
  printf 'Phase 22\n' > "$T/templates/d.md"
  run_ref --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:1: Phase 20"
  expect_out "agents/b.md:1: Phase 21"
  expect_out "context/deep/c.md:1: Wave 1"
  expect_out "templates/d.md:1: Phase 22"

# --- a procedure's own phases: passed -------------------------------------------------------

t "passes: a build phase is not history, in a lowercase sentence or an example"
  T=$(mk_prompts commands/a.md $'Run phase 2 of this task after phase 1 is approved, and phase 12 of a long one.\nPhase 1\x27s dispatches do not cover phase 2.\n- Phase 3: guard FAIL C1 -> PASS')
  run_ref --repo "$T"
  expect_exit 0
  expect_out "history-ref-guard: 0 reference(s)"

t "passes: a command's own levels and a research stage name a phase of that procedure"
  T=$(mk_prompts commands/a.md $'### Step 3: Phase 1 — Code Level\n### Step 4: Phase 2 — Component Level\nThe orchestrator runs Phase 3/3b and the Phase 4 gate. Phase 1b probes come first.')
  run_ref --repo "$T"
  expect_exit 0

t "passes: Phase N with a letter in place of the number, and words that end in Phase or Wave"
  T=$(mk_prompts commands/a.md $'Phase N is the current phase.\nA Phase [N] block, and a SubPhase 12, a MyWave 3, Phase11 and Phase 12ab.')
  run_ref --repo "$T"
  expect_exit 0

t "passes: a plain mention of ROADMAP.md or CHANGELOG.md with no phase beside it"
  T=$(mk_prompts commands/a.md $'Open a ROADMAP item, not a task.\nThe CHANGELOG.md entry lists the version.')
  run_ref --repo "$T"
  expect_exit 0

# --- scope ----------------------------------------------------------------------------------

t "scope: only .md files are read"
  T=$(mk_prompts commands/a.md 'fine')
  printf '# Phase 89\n' > "$T/commands/x.sh"
  run_ref --repo "$T"
  expect_exit 0

t "scope: named paths replace the default folders"
  T=$(mk_prompts commands/a.md 'Phase 89')
  mkdir -p "$T/agents"
  printf 'fine\n' > "$T/agents/b.md"
  run_ref --repo "$T" agents
  expect_exit 0
  run_ref --repo "$T" commands/a.md
  expect_exit 1
  expect_out "commands/a.md:1: Phase 89"

t "scope: a repo with none of the default folders is a pass"
  T=$(mktemp -d "$TEST_TMP/empty.XXXXXX")
  run_ref --repo "$T"
  expect_exit 0

# --- usage (exit 2) -------------------------------------------------------------------------

t "usage: an unknown flag exits 2 (no override flag)"
  T=$(mk_prompts commands/a.md 'Phase 89')
  run_ref --repo "$T" --force
  expect_exit 2
  expect_out "no override flag"

t "usage: a named path that is not there exits 2, not a pass"
  T=$(mk_prompts commands/a.md 'fine')
  run_ref --repo "$T" no-such-folder
  expect_exit 2
  expect_out "no such file or folder: no-such-folder"

t "usage: a --repo that is not a directory exits 2"
  run_ref --repo "$TEST_TMP/nope"
  expect_exit 2
  expect_out "no such directory"
