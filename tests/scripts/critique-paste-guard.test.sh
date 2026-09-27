#!/usr/bin/env bash
# Tests for scripts/critique-paste-guard.sh — the Tier 0 non-canonical-token
# scan for context/critique-paste-guard.md Step 1, replacing the model
# re-deriving the same scan from prose every time it fires.
#
# Runs against the REAL context/canonical-taxonomy.md by default (no mocking
# the data source) so a change to that file's shape is caught here, not
# discovered later as a silent parse failure. One case overrides TAXONOMY
# with a synthetic fixture to prove the extractor itself, independent of the
# real file's current content.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
CPG="${CPG:-$ROOT/scripts/critique-paste-guard.sh}"

# run_cpg <args>... — sets STATUS and OUTPUT (stdout+stderr merged).
run_cpg() {
  OUTPUT=$(bash "$CPG" "$@" 2>&1)
  STATUS=$?
}

# mk_paste <name> <content> — writes a paste fixture under TEST_TMP.
mk_paste() {
  local name="$1" content="$2"
  printf '%s' "$content" > "$TEST_TMP/$name"
  PASTE_PATH="$TEST_TMP/$name"
}

# --- usage and error paths (exit 2) -----------------------------------------

t "usage: no arguments exits 2"
  run_cpg
  expect_exit 2
  expect_out "usage"

t "usage: unknown flag exits 2, no override flags exist"
  run_cpg --skip-canonical
  expect_exit 2
  expect_out "no override flags"

t "usage: missing file exits 2"
  run_cpg "$TEST_TMP/does-not-exist.txt"
  expect_exit 2
  expect_out "file not found"

t "usage: too many arguments exits 2"
  mk_paste "extra.txt" "clean"
  run_cpg "$PASTE_PATH" "$PASTE_PATH"
  expect_exit 2
  expect_out "too many arguments"

# --- clean pastes pass (exit 0) ---------------------------------------------

t "canonical AC prefix passes"
  mk_paste "clean-ac.txt" "AC-VERIFY-3: Scenario totals reconcile to per-row figures"
  run_cpg "$PASTE_PATH"
  expect_exit 0
  expect_out "VERDICT: CLEAN"

t "canonical Work Item Type passes"
  mk_paste "clean-ft.txt" "Work Item Type: NFR Infrastructure"
  run_cpg "$PASTE_PATH"
  expect_exit 0

t "bolded Work Item Type field is recognized"
  mk_paste "clean-ft-bold.txt" "**Work Item Type**: End-User Feature"
  run_cpg "$PASTE_PATH"
  expect_exit 0

t "canonical spec-section heading passes"
  mk_paste "clean-head.txt" $'## Acceptance Criteria\n'
  run_cpg "$PASTE_PATH"
  expect_exit 0

t "canonical test-strategy heading passes"
  mk_paste "clean-test-head.txt" $'### Per-Phase Test Guidance\n'
  run_cpg "$PASTE_PATH"
  expect_exit 0

t "a realistic multi-line clean paste passes"
  mk_paste "clean-mixed.txt" $'Suggestions:\n- AC-VERIFY-3: Scenario totals reconcile\n- Work Item Type: End-User Feature\n## Verification Method\n### Approach\n'
  run_cpg "$PASTE_PATH"
  expect_exit 0

# --- non-canonical tokens fail (exit 1) -------------------------------------

t "non-canonical AC prefix (AC-MATH) is flagged"
  mk_paste "bad-ac.txt" "AC-MATH-1: totals reconcile"
  run_cpg "$PASTE_PATH"
  expect_exit 1
  expect_out "AC prefix"
  expect_out "AC-MATH-1"

t "non-canonical Work Item Type is flagged"
  mk_paste "bad-ft.txt" "Work Item Type: Research Workflow"
  run_cpg "$PASTE_PATH"
  expect_exit 1
  expect_out "Work Item Type"

t "non-canonical heading is flagged"
  mk_paste "bad-head.txt" $'## Tests / Validation\n'
  run_cpg "$PASTE_PATH"
  expect_exit 1
  expect_out "Heading"
  expect_out "Tests / Validation"

t "report never proposes a canonical replacement (model's job, not the script's)"
  mk_paste "bad-ac2.txt" "AC-DROPIN-1: output is self-contained"
  run_cpg "$PASTE_PATH"
  expect_exit 1
  expect_no_out "AC-VERIFY-N"

t "multiple violations are all reported, not just the first"
  mk_paste "bad-multi.txt" $'AC-MATH-1: x\nWork Item Type: Research Workflow\n## Tests / Validation\n'
  run_cpg "$PASTE_PATH"
  expect_exit 1
  expect_out "AC prefix"
  expect_out "Work Item Type"
  expect_out "Heading"

# --- extractor correctness against a synthetic taxonomy (no drift risk) ----

t "extractor disambiguates SPEC vs TEST_STRATEGY headers with identical marker text"
  SYN_TAXONOMY="$TEST_TMP/synthetic-taxonomy.md"
  cat > "$SYN_TAXONOMY" <<'EOF'
---
#   taxonomy://WORK_ITEM_TYPE
#   taxonomy://AC_PREFIX
#   taxonomy://SPEC_SECTION_HEADERS
#   taxonomy://TEST_STRATEGY_HEADERS
---

## `taxonomy://WORK_ITEM_TYPE` — Work Item Type Values

```
ALLOWED VALUES (exact strings, case-sensitive):
  End-User Feature
  NFR Infrastructure
```

## `taxonomy://AC_PREFIX` — Acceptance Criteria Category Prefixes

```
ALLOWED PREFIXES:
  AC-ONLY        A single synthetic prefix
```

## `taxonomy://SPEC_SECTION_HEADERS` — Specification Section Headers

```
ALLOWED SUB-HEADERS (exact strings):
  Spec Only Header
```

## `taxonomy://TEST_STRATEGY_HEADERS` — Test Strategy Sub-Headers

```
ALLOWED SUB-HEADERS (exact strings):
  Test Only Header
```
EOF
  mk_paste "syn-spec.txt" $'## Spec Only Header\n### Test Only Header\n'
  OUTPUT=$(TAXONOMY="$SYN_TAXONOMY" bash "$CPG" "$PASTE_PATH" 2>&1)
  STATUS=$?
  expect_exit 0

t "extractor rejects a header that belongs to neither synthetic section"
  SYN_TAXONOMY="$TEST_TMP/synthetic-taxonomy.md"
  mk_paste "syn-bad.txt" $'## Neither Section\n'
  OUTPUT=$(TAXONOMY="$SYN_TAXONOMY" bash "$CPG" "$PASTE_PATH" 2>&1)
  STATUS=$?
  expect_exit 1
  expect_out "Neither Section"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------

t "BUG-71: '## Test Strategy' — a canonical task-file section — is clean"
  mk_paste "b71a.txt" $'## Test Strategy\n### Approach\n'
  run_cpg "$PASTE_PATH"
  expect_exit 0
  expect_out "CLEAN"

t "BUG-71: '## Specification' is clean"
  mk_paste "b71b.txt" $'## Specification\n'
  run_cpg "$PASTE_PATH"
  expect_exit 0

t "BUG-71 control: a task-file SECTION name used as a '### ' sub-header is still flagged"
  mk_paste "b71c.txt" $'### Workflow Provenance\n'
  run_cpg "$PASTE_PATH"
  expect_exit 1
  expect_out "Workflow Provenance"

t "BUG-71 control: '## Tests / Validation' is still flagged"
  mk_paste "b71d.txt" $'## Tests / Validation\n'
  run_cpg "$PASTE_PATH"
  expect_exit 1
