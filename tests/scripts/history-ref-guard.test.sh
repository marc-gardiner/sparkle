#!/usr/bin/env bash
# Tests for scripts/history-ref-guard.sh: a prompt file names no roadmap phase or wave, and numbers
# no step or section. A task's own build phases are not history and pass: told apart by the
# number's size, by a lowercase "phase", and by a pointer to ROADMAP, CHANGELOG or a design record
# on the same or the previous line. In c4 and research files any numbered phase is a label that
# should be a name. "Step <digit>" and "§ <digit>" are flagged everywhere except the journey files,
# which keep the user's own journey steps.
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

# --- a task's own build phases: passed -------------------------------------------------------

t "passes: a build phase is not history, in a lowercase sentence or an example"
  T=$(mk_prompts commands/a.md $'Run phase 2 of this task after phase 1 is approved, and phase 12 of a long one.\nPhase 1\x27s dispatches do not cover phase 2.\n- Phase 3: guard FAIL C1 -> PASS')
  run_ref --repo "$T"
  expect_exit 0
  expect_out "history-ref-guard: 0 reference(s)"

t "passes: a task's own build phases, in a build command or the task template"
  T=$(mk_prompts commands/build.md $'Run Phase 3 next. Phase 1b probes come first.\nThe Phase 4 gate follows Phase 3/3b.')
  mkdir -p "$T/templates" "$T/context"
  printf -- '- [ ] Phase 1: [phase name]\n- Phase 2: [N tests]\n' > "$T/templates/task-template.md"
  printf 'Phase 1: Foundation\n' > "$T/context/phase-gates.md"
  run_ref --repo "$T"
  expect_exit 0

# --- a numbered phase in a c4 or research file is a label that wants its name -----------------

t "found: any numbered phase in a c4 file, however small"
  T=$(mk_prompts commands/c4.md $'### Phase 1 — Code Level\nThe orchestrator runs Phase 3/3b after Phase 2.')
  mkdir -p "$T/context/c4-steps" "$T/agents" "$T/templates"
  printf 'Phase 4 gate\n' > "$T/context/c4-steps/container.md"
  printf 'Phase 1 walk\n' > "$T/agents/c4-code-agent.md"
  printf 'Phase 2 table\n' > "$T/templates/c4-code-template.md"
  run_ref --repo "$T"
  expect_exit 1
  expect_out "commands/c4.md:1: Phase 1"
  expect_out "commands/c4.md:2: Phase 3"
  expect_out "commands/c4.md:2: Phase 2"
  expect_out "context/c4-steps/container.md:1: Phase 4"
  expect_out "agents/c4-code-agent.md:1: Phase 1"
  expect_out "templates/c4-code-template.md:1: Phase 2"

t "found: any numbered phase in a research file, however small"
  T=$(mk_prompts context/spec/research.md $'## Phase 3 adversarial pass')
  mkdir -p "$T/agents" "$T/templates" "$T/context"
  printf 'Phase 2 synthesis\n' > "$T/agents/research-synthesis-agent.md"
  printf 'Phase 1 probe\n' > "$T/templates/deep-research-probe-prompt-template.md"
  printf 'Phase 5 table\n' > "$T/templates/options-analysis-template.md"
  printf 'Phase 4 brief\n' > "$T/context/evidence-brief-contract.md"
  run_ref --repo "$T"
  expect_exit 1
  expect_out "context/spec/research.md:1: Phase 3"
  expect_out "agents/research-synthesis-agent.md:1: Phase 2"
  expect_out "templates/deep-research-probe-prompt-template.md:1: Phase 1"
  expect_out "templates/options-analysis-template.md:1: Phase 5"
  expect_out "context/evidence-brief-contract.md:1: Phase 4"

t "passes: the same small phase in a file that is neither c4 nor research (the twin of the two above)"
  T=$(mk_prompts commands/spec.md $'## Phase 3 adversarial pass')
  mkdir -p "$T/agents" "$T/context"
  printf 'Phase 1 walk\n' > "$T/agents/scout-agent.md"
  printf 'Phase 4 brief\n' > "$T/context/discovery.md"
  run_ref --repo "$T"
  expect_exit 0

# --- Step and section numbers ---------------------------------------------------------------

t "found: a capitalised Step plus a digit, with a dotted or lettered number or a range"
  T=$(mk_prompts commands/a.md $'### Step 7.4: The spec check\nAfter Step 8a runs, see Steps 3-5.\nStep 0 reads the argument.')
  run_ref --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:1: Step 7"
  expect_out "commands/a.md:2: Step 8a"
  expect_out "commands/a.md:2: Steps 3"
  expect_out "commands/a.md:3: Step 0"

t "found: a Step plus a digit inside a code block or a code span"
  T=$(mk_prompts agents/a.md $'```\n# see Step 12\n```\nRun `Step 2` first.')
  run_ref --repo "$T"
  expect_exit 1
  expect_out "agents/a.md:2: Step 12"
  expect_out "agents/a.md:4: Step 2"

t "passes: step in lowercase, Step with no digit, a word that ends in Step, a numbered list"
  T=$(mk_prompts commands/a.md $'Do step 2 after step 1.\nStep N is the current step, and a Step [N] block.\nThe SubStep 2 and a MissStep 3 and Step2x and Step 12ab.\n1. read\n2. write')
  run_ref --repo "$T"
  expect_exit 0

t "found: a section sign plus a digit, with or without a space"
  T=$(mk_prompts commands/a.md $'See `pr-conventions.md § 1.2` for it.\nSee §46 and also § 3.')
  run_ref --repo "$T"
  expect_exit 1
  expect_out "commands/a.md:1: § 1"
  expect_out "commands/a.md:2: §46"
  expect_out "commands/a.md:2: § 3"

t "passes: a section sign followed by a name, not a digit"
  T=$(mk_prompts commands/a.md $'See `pr-conventions.md § PR body` and § Readings and cadence.')
  run_ref --repo "$T"
  expect_exit 0

t "passes: a journey step in the journey files, and found in every other file (the twin)"
  T=$(mk_prompts templates/journey-template.md $'archive the workshop created in Step 2\n- [ ] Step 1: [title]')
  mkdir -p "$T/context/spec/design-lenses" "$T/templates"
  printf '[Entry] -> [Step 1] -> [Step 2]\n' > "$T/context/spec/design-lenses/uiux.md"
  printf '#### Step 1: [State Name]\n' > "$T/context/spec/design-lenses/user-journey.md"
  printf '  1. [Step 1 - action]\n' > "$T/context/acceptance-criteria-requirements.md"
  printf -- '- [x] Step 1: [title] - PASS\n' > "$T/templates/e2e-report-template.md"
  run_ref --repo "$T"
  expect_exit 0
  printf 'archive the workshop created in Step 2\n' > "$T/templates/other-template.md"
  run_ref --repo "$T"
  expect_exit 1
  expect_out "templates/other-template.md:1: Step 2"

t "found: a section number is flagged even in a journey file (only Step is exempt there)"
  T=$(mk_prompts templates/journey-template.md $'Step 1 is fine, `docs/x.md § 4` is not.')
  run_ref --repo "$T"
  expect_exit 1
  expect_out "templates/journey-template.md:1: § 4"
  expect_no_out "Step 1"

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
