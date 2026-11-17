#!/usr/bin/env bash
# Tests for the fold in scripts/quality-evidence.sh --render (output-cleanup batch, D3;
# docs/quality-programme-design.md § Evidence lines, update 2026-11-15).
#
# A dimension that did not apply to the change, in every phase, folds into one line that still
# names it. A skip with another cause keeps its own line with its reason: a step Scout dropped, a
# dimension read on a schedule, and test-effectiveness's skip (the adversarial step not running).
# --render only reads the evidence lines already in the task file, so each case writes a task file
# by hand; the full script's other cases are in quality-evidence.test.sh.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
QE="$REPO_ROOT/scripts/quality-evidence.sh"

run_qe() { OUTPUT=$(cd "$TEST_TMP" && bash "$QE" "$@" 2>&1); STATUS=$?; }

# mk_task <blocks> -- a task file whose Trust Ledger holds <blocks>. Sets T.
mk_task() {
  T="$TEST_TMP/task-$RANDOM$RANDOM.md"
  {
    printf '# Task: t\n\n## Trust Ledger\n\n```yaml\n%s\n```\n\n## Guard & Recovery Log\n' "$1"
  } > "$T"
}

# mk_lines <item lines> -- a phase-1 block whose quality list is given as is.
mk_lines() {
  mk_task "- phase: 1
  quality:   # dimension | mode | checker | measured | threshold | result
$1
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}"
}

# --- D3: the Quality bullet lists only what applied --------------------------------------------
# A dimension that did not apply to the change folds into one line that still names it. The unsafe
# neighbour is a skip with another cause: a step Scout dropped, a dimension read on a schedule, the
# adversarial step not running. Each keeps its own line, with its reason.

t "fold: dimensions that did not apply become one line naming each of them"
  mk_lines '    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
    - llm-security | n/a | context/lenses/llm-security.md | - | - | skipped — the product makes no model calls
    - code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass'
  run_qe --render "$T"
  expect_exit 0
  expect_out '  - 2 did not apply to this change: `observability`, `llm-security`'
  expect_no_out '  - `observability` (enforce)'
  expect_no_out '  - `llm-security` (n/a)'
  expect_out '  - `code-security` (enforce) — context/lenses/code-security.md — 0 vs 0: pass'
  expect_out '- **Quality** — 3 dimension(s), 1 phase(s)'

t "fold: one dimension that did not apply is still one line, not a list item per dimension"
  mk_lines '    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
    - code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass'
  run_qe --render "$T"
  expect_out '  - 1 did not apply to this change: `observability`'

t "fold twin: a skip caused by a dropped step is never folded"
  mk_lines '    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
    - code-security | enforce | context/lenses/code-security.md | - | 0 | skipped — standards dropped: docs only
    - functional-correctness | enforce | agents/build-verifier-agent.md | - | yes | skipped — verifier dropped: a rename
    - latency | enforce | scripts/latency-apdex.sh | - | 0.85 | skipped — verify dropped: no runnable surface'
  run_qe --render "$T"
  expect_exit 0
  expect_out '  - `code-security` (enforce) — context/lenses/code-security.md — skipped — standards dropped: docs only'
  expect_out '  - `functional-correctness` (enforce) — agents/build-verifier-agent.md — skipped — verifier dropped: a rename'
  expect_out '  - `latency` (enforce) — scripts/latency-apdex.sh — skipped — verify dropped: no runnable surface'
  expect_out '  - 1 did not apply to this change: `observability`'
  expect_no_out 'did not apply to this change: `observability`, '
  expect_no_out '`code-security`, '

t "fold twin: a dimension read on a schedule is never folded"
  mk_lines '    - code-smells | advise | context/lenses/code-smells.md | - | 0 | skipped — runs nightly, not per phase
    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code'
  run_qe --render "$T"
  expect_out '  - `code-smells` (advise, does not block) — context/lenses/code-smells.md — skipped — runs nightly, not per phase'
  expect_out '  - 1 did not apply to this change: `observability`'

t "fold twin: test-effectiveness's skip, the adversarial step not running, is never folded"
  mk_lines '    - test-effectiveness | enforce | scripts/adversarial-guard.sh | - | yes | skipped — the adversarial step did not run
    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code'
  run_qe --render "$T"
  expect_out '  - `test-effectiveness` (enforce) — scripts/adversarial-guard.sh — skipped — the adversarial step did not run'
  expect_out '  - 1 did not apply to this change: `observability`'

t "fold twin: a dimension that applied in one phase and not another keeps its line"
  mk_task '- phase: 1
  quality:   # dimension | mode | checker | measured | threshold | result
    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
    - code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}
- phase: 2
  quality:   # dimension | mode | checker | measured | threshold | result
    - observability | enforce | context/lenses/observability.md | 3 | 0 | fail
    - code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}'
  run_qe --render "$T"
  expect_exit 0
  expect_out '  - `observability` (enforce) — context/lenses/observability.md — phase 1: skipped — the change touches no service code; phase 2: 3 vs 0: fail'
  expect_no_out 'did not apply to this change'

t "fold twin: measured in the first phase and skipped as not applying in the second keeps its line"
  mk_task '- phase: 1
  quality:   # dimension | mode | checker | measured | threshold | result
    - observability | enforce | context/lenses/observability.md | 3 | 0 | fail
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}
- phase: 2
  quality:   # dimension | mode | checker | measured | threshold | result
    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}'
  run_qe --render "$T"
  expect_exit 0
  expect_out '  - `observability` (enforce) — context/lenses/observability.md — phase 1: 3 vs 0: fail; phase 2: skipped — the change touches no service code'
  expect_no_out 'did not apply to this change'

t "fold twin: a skip that did not apply in one phase and came from a dropped step in the other keeps its line"
  mk_task '- phase: 1
  quality:   # dimension | mode | checker | measured | threshold | result
    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}
- phase: 2
  quality:   # dimension | mode | checker | measured | threshold | result
    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — standards dropped: docs only
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}'
  run_qe --render "$T"
  expect_exit 0
  expect_out '  - `observability` (enforce) — context/lenses/observability.md — phase 1: skipped — the change touches no service code; phase 2: skipped — standards dropped: docs only'
  expect_no_out 'did not apply to this change'

t "fold twin: a dimension with no line in a phase is not folded, and is still reported missing"
  mk_task '- phase: 1
  quality:   # dimension | mode | checker | measured | threshold | result
    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
    - code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}
- phase: 2
  quality:   # dimension | mode | checker | measured | threshold | result
    - code-security | enforce | context/lenses/code-security.md | 0 | 0 | pass
  phase_gate: {verdict: approved, by: human, at: 2026-11-04T00:00:00Z}'
  run_qe --render "$T"
  expect_exit 0
  expect_out '  - `observability` (enforce) — context/lenses/observability.md — phase 1: skipped — the change touches no service code'
  expect_out '- `observability` — no evidence line in phase 2.'
  expect_no_out 'did not apply to this change'

t "fold: the off-by-default line is kept beside the folded line"
  mk_lines '    - observability | enforce | context/lenses/observability.md | - | 0 | skipped — the change touches no service code
  quality_off_by_default: 12'
  run_qe --render "$T"
  expect_out '  - 1 did not apply to this change: `observability`'
  expect_out '- 12 other dimensions — off by default, not named in quality.md.'
