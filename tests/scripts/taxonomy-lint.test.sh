#!/usr/bin/env bash
# Tests for scripts/taxonomy-lint.sh — the Tier 0 port of rules ac-prefix..header-for-type,
# which used to be an agent reading context/taxonomy-linter.md and reporting
# what it believed it found.
#
# Runs against the REAL context/canonical-taxonomy.md by default (no mocking
# the data source) so a change to that file's shape is caught here rather than
# discovered later as a silent parse failure. A few cases override TAXONOMY
# with a synthetic fixture to prove the reader itself, independent of the real
# file's current content.
#
# Every rule is pinned in BOTH directions — a case that fires it and a case
# that must not — because a linter that only ever says FAIL is as useless as
# one that only ever says PASS, and only the pair distinguishes them.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
LINT="${TAXONOMY_LINT:-$ROOT/scripts/taxonomy-lint.sh}"

run_lint() {
  OUTPUT=$(bash "$LINT" "$@" 2>&1)
  STATUS=$?
}

# mk_task <name> <content> — writes a task fixture and sets TASK_PATH.
mk_task() {
  local name="$1" content="$2"
  printf '%s\n' "$content" > "$TEST_TMP/$name"
  TASK_PATH="$TEST_TMP/$name"
}

# A specification that violates nothing, as the base for single-defect edits.
# Kept as a function rather than a constant so each case gets a fresh copy.
clean_nfr() {
  cat <<'EOF'
---
slug: sample-task
---
# sample-task: Sample

## Specification

**Work Item Type**: NFR Infrastructure
**Design Exploration Needed**: No

### Verification Method
- **Test method**: bash tests/run.sh
- **Success metrics**: all assertions pass
- **Standard**: none — an internal gate, no external standard covers it
- **Observable at**: CI log
- **Verification frequency**: on-deploy

### Acceptance Criteria

#### AC-VERIFY-1: The gate rejects a non-canonical prefix
**Priority**: MUST
**Given** a task file containing a forbidden prefix
**When** the linter runs
**Then** it exits 1

### Scope Boundaries
- **In scope**: the port

## Test Strategy

### Approach
- **Emphasis**: unit
EOF
}

clean_enduser() {
  cat <<'EOF'
---
slug: sample-feature
---
## Specification

**Work Item Type**: End-User Feature

### Invocation Method
- **Location**: the settings page

### Acceptance Criteria

#### AC-ENTRY-1: User can find the feature
**Priority**: MUST
**Given** the user is signed in
**When** they open settings
**Then** they see the toggle

#### AC-HAPPY-1: User completes the journey
**Priority**: SHOULD
**Given** the toggle is visible
**When** they enable it
**Then** the preference persists
EOF
}

# --- usage and error paths (exit 2) -----------------------------------------

t "usage: no arguments exits 2"
  run_lint
  expect_exit 2
  expect_out "usage"

t "usage: unknown flag exits 2, no override flags exist"
  run_lint --skip-taxonomy
  expect_exit 2
  expect_out "no override flags"

t "usage: --no-verify is not accepted either"
  run_lint --no-verify
  expect_exit 2
  expect_out "no override flags"

t "usage: missing file exits 2"
  run_lint "$TEST_TMP/does-not-exist.md"
  expect_exit 2
  expect_out "file not found"

t "usage: too many arguments exits 2"
  mk_task "extra.md" "$(clean_nfr)"
  run_lint "$TASK_PATH" "$TASK_PATH"
  expect_exit 2
  expect_out "too many arguments"

t "a missing canonical-taxonomy.md is exit 2, never a silent pass"
  mk_task "orphan.md" "$(clean_nfr)"
  OUTPUT=$(TAXONOMY="$TEST_TMP/nope.md" bash "$LINT" "$TASK_PATH" 2>&1)
  STATUS=$?
  expect_exit 2
  expect_out "canonical-taxonomy.md not found"

# --- clean files pass (exit 0) ----------------------------------------------

t "a canonical NFR spec is CLEAN"
  mk_task "clean-nfr.md" "$(clean_nfr)"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "TAXONOMY LINT CLEAN"
  expect_out "RESULT: PASS"

t "a canonical End-User spec is CLEAN"
  mk_task "clean-eu.md" "$(clean_enduser)"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "TAXONOMY LINT CLEAN"

t "the slug comes from frontmatter when present"
  mk_task "clean-slug.md" "$(clean_nfr)"
  run_lint "$TASK_PATH"
  expect_out "Task: sample-task"

t "the slug falls back to the filename when frontmatter has none"
  mk_task "fallback-slug.md" $'## Specification\n\n**Work Item Type**: End-User Feature\n'
  run_lint "$TASK_PATH"
  expect_out "Task: fallback-slug"

# --- ac-prefix: AC prefix allow-list (ERROR) ------------------------------------

t "ac-prefix: a non-canonical AC prefix is an ERROR"
  mk_task "t001.md" "$(clean_nfr | sed 's/#### AC-VERIFY-1:/#### AC-DATA-1:/')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| ac-prefix"
  expect_out "AC-DATA-1"

t "ac-prefix: the hint is looked up from the taxonomy's own mapping table"
  mk_task "t001-hint.md" "$(clean_nfr | sed 's/#### AC-VERIFY-1:/#### AC-DATA-1:/')"
  run_lint "$TASK_PATH"
  expect_out "Use AC-VERIFY-N"

t "ac-prefix: a prefix with no recorded mapping still reports, with a generic hint"
  mk_task "t001-unmapped.md" "$(clean_nfr | sed 's/#### AC-VERIFY-1:/#### AC-WIDGET-1:/')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| ac-prefix"
  expect_out "No mapping is recorded for AC-WIDGET"

t "ac-prefix: a digit-bearing prefix (AC-D3) is caught, not skipped as canonical"
  mk_task "t001-digit.md" "$(clean_nfr | sed 's/#### AC-VERIFY-1:/#### AC-D3-1:/')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| ac-prefix"

t "ac-prefix: the list form of an AC declaration is checked too"
  mk_task "t001-list.md" $'## Specification\n\n**Work Item Type**: End-User Feature\n\n### Acceptance Criteria\n- AC-DATA-1: something\n'
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| ac-prefix"

t "ac-prefix: a prose reference to an AC is NOT a declaration and is not flagged"
  mk_task "t001-prose.md" "$(clean_nfr | sed 's/^\*\*In scope\*\*.*$/- **In scope**: supersedes AC-DATA-1 from the old spec/')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_no_out "| ac-prefix"

t "ac-prefix: the canonical prefix set passes unchanged"
  mk_task "t001-ok.md" "$(clean_nfr)"
  run_lint "$TASK_PATH"
  expect_no_out "| ac-prefix"

# --- work-item-type: Work Item Type canonical value (ERROR) ----------------------------

t "work-item-type: a non-canonical Work Item Type is an ERROR"
  mk_task "t002.md" "$(clean_nfr | sed 's|^\*\*Work Item Type\*\*.*$|**Work Item Type**: Research Workflow|')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| work-item-type"
  expect_out "Research Workflow"

t "work-item-type: a trailing parenthetical is a violation, not a tolerated annotation"
  mk_task "t002-paren.md" "$(clean_nfr | sed 's|^\*\*Work Item Type\*\*.*$|**Work Item Type**: NFR Infrastructure (analytical deliverable)|')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| work-item-type"

t "work-item-type: a parenthetical Work Item Type still counts as NFR for verification-method and prefix-for-type"
  mk_task "t002-nfr-still.md" "$(clean_nfr \
    | sed 's|^\*\*Work Item Type\*\*.*$|**Work Item Type**: NFR Infrastructure (analytical deliverable)|' \
    | sed 's/#### AC-VERIFY-1:/#### AC-HAPPY-1:/')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| prefix-for-type"

t "work-item-type: the unbolded field spelling is recognized"
  mk_task "t002-plain.md" $'## Specification\n\nWork Item Type: Research Workflow\n'
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| work-item-type"

# --- ac-priority: Priority present and valid (ERROR) ------------------------------

t "ac-priority: a missing Priority is an ERROR at the AC header line"
  mk_task "t003.md" "$(clean_nfr | sed '/^\*\*Priority\*\*: MUST$/d')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| ac-priority"
  expect_out "(no **Priority** field)"

t "ac-priority: an out-of-set Priority value is an ERROR"
  mk_task "t003-val.md" "$(clean_nfr | sed 's/^\*\*Priority\*\*: MUST$/**Priority**: CRITICAL/')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| ac-priority"
  expect_out "CRITICAL"

t "ac-priority: SHOULD and COULD are accepted"
  mk_task "t003-should.md" "$(clean_nfr | sed 's/^\*\*Priority\*\*: MUST$/**Priority**: COULD/')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_no_out "| ac-priority"

t "ac-priority: a list-form AC has no block, so it is not reported as missing Priority"
  mk_task "t003-list.md" $'## Specification\n\n**Work Item Type**: End-User Feature\n\n### Acceptance Criteria\n- AC-ENTRY-1: something\n'
  run_lint "$TASK_PATH"
  expect_no_out "| ac-priority"

# --- given-when-then: Given / When / Then (WARNING) -----------------------------------

t "given-when-then: a missing Then is a WARNING and does NOT block"
  mk_task "t004.md" "$(clean_nfr | sed '/^\*\*Then\*\* it exits 1$/d')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "| given-when-then"
  expect_out "WARNING"
  expect_out "PASS WITH WARNINGS"

t "given-when-then: the missing clauses are named, not just counted"
  mk_task "t004-named.md" "$(clean_nfr | sed '/^\*\*When\*\* the linter runs$/d; /^\*\*Then\*\* it exits 1$/d')"
  run_lint "$TASK_PATH"
  expect_out "missing: When | Then"

t "given-when-then: a complete Given/When/Then body is not flagged"
  mk_task "t004-ok.md" "$(clean_nfr)"
  run_lint "$TASK_PATH"
  expect_no_out "| given-when-then"

t "given-when-then: unbolded Given/When/Then clauses satisfy the rule"
  mk_task "t004-plain.md" $'## Specification\n\n**Work Item Type**: End-User Feature\n\n### Acceptance Criteria\n\n#### AC-ENTRY-1: x\n**Priority**: MUST\nGiven a state\nWhen an action\nThen a result\n'
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_no_out "| given-when-then"

# --- verification-method: NFR Verification Method completeness (ERROR) --------------------

t "verification-method: an NFR task with no Verification Method section is an ERROR"
  mk_task "t005.md" "$(clean_nfr | sed 's/^### Verification Method$/### Deliverable Definition/')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| verification-method"
  expect_out "no ### Verification Method section"

t "verification-method: each missing field is reported by name"
  mk_task "t005-field.md" "$(clean_nfr | sed '/^- \*\*Verification frequency\*\*/d')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| verification-method"
  expect_out "missing field: Verification frequency"

t "verification-method: a Verification Method with no Standard is an ERROR, naming it (Phase 87 Wave 2 item 3)"
  mk_task "t005-std.md" "$(clean_nfr | sed '/^- \*\*Standard\*\*/d')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "missing field: Standard"
  expect_out "All 5:"

t "verification-method: 'none — <reason>' is a legal Standard, and a named one is too"
  mk_task "t005-none.md" "$(clean_nfr)"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_no_out "| verification-method"
  mk_task "t005-named.md" "$(clean_nfr | sed 's/^- \*\*Standard\*\*:.*$/- **Standard**: Apdex Technical Specification 1.1, T=300ms/')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_no_out "| verification-method"

t "verification-method: an End-User task is not required to have a Verification Method"
  mk_task "t005-eu.md" "$(clean_enduser)"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_no_out "| verification-method"

t "verification-method: fields belonging to the NEXT section do not satisfy the rule"
  mk_task "t005-bleed.md" "$(clean_nfr | sed 's/^- \*\*Verification frequency\*\*: on-deploy$//' \
    | sed 's|^### Acceptance Criteria$|### Acceptance Criteria\n- **Verification frequency**: on-deploy|')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "missing field: Verification frequency"

# --- spec-headers / test-strategy-headers: canonical sub-headers (WARNING) -------------------------

t "spec-headers: a non-canonical Specification sub-header is a WARNING"
  mk_task "t006.md" "$(clean_nfr | sed 's/^### Scope Boundaries$/### Definition of Done/')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "| spec-headers"
  expect_out "Definition of Done"

t "test-strategy-headers: a non-canonical Test Strategy sub-header is a WARNING"
  mk_task "t007.md" "$(clean_nfr | sed 's/^### Approach$/### Verification Steps (per AC)/')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "| test-strategy-headers"
  expect_out "Per-Phase Test Guidance"

t "spec-headers: a Test Strategy header is not judged against the Specification list"
  mk_task "t006-scope.md" "$(clean_nfr)"
  run_lint "$TASK_PATH"
  expect_no_out "| spec-headers"
  expect_no_out "| test-strategy-headers"

t "spec-headers: ## headings outside Specification are never flagged"
  mk_task "t006-toplevel.md" "$(clean_nfr)
## Implementation Roadmap

## Trust Ledger
"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "TAXONOMY LINT CLEAN"

t "spec-headers: #### AC headers are not judged as section sub-headers"
  mk_task "t006-ac.md" "$(clean_nfr)"
  run_lint "$TASK_PATH"
  expect_no_out "AC-VERIFY-1 is not"

# --- task-sections: canonical top-level sections (WARNING) --------------------------

t "task-sections: a non-canonical ## section is a WARNING"
  mk_task "t009.md" "$(clean_nfr)
## Invented Section
"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "| task-sections"
  expect_out "## Invented Section"

t "task-sections: the retired Execution State block gets its own hint"
  mk_task "t009-exec.md" "$(clean_nfr)
## Execution State

Build Status: IN_PROGRESS
"
  run_lint "$TASK_PATH"
  expect_out "| task-sections"
  expect_out "No longer used — a task file records no position"
  expect_no_out "Workflow Provenance ledger"

# ROADMAP.md Phase 97 removed the workflow ledger and research's resume record. Task
# files written before it still carry them: a warning that says they are safe to
# delete, never a block.
t "task-sections: a leftover Workflow Provenance section warns that it is safe to delete"
  mk_task "t009-prov.md" "$(clean_nfr)
## Workflow Provenance
"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "| task-sections"
  expect_out "## Workflow Provenance"
  expect_out "No longer used; safe to delete"

t "task-sections: a leftover Research State section warns that it is safe to delete"
  mk_task "t009-rstate.md" "$(clean_nfr)
## Research State
"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "| task-sections"
  expect_out "## Research State"
  expect_out "No longer used; safe to delete"

t "task-sections: every section the shipped surface writes is accepted"
  # Guard & Recovery Log survived Execution State's deletion and is the one most
  # likely to be forgotten when the set is edited, so it is named explicitly.
  mk_task "t009-all.md" "$(clean_nfr)
## Task Description
## Implementation Roadmap
## Completed Bug Fixes
## Implementation Notes
## Out of Scope
## Design Decisions
## Guard & Recovery Log
## Trust Ledger
"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "TAXONOMY LINT CLEAN"

t "task-sections: does not fire on ### or #### headings"
  mk_task "t009-depth.md" "$(clean_nfr)"
  run_lint "$TASK_PATH"
  expect_no_out "| task-sections"

t "task-sections: warnings only — a bad section never blocks the build"
  mk_task "t009-soft.md" "$(clean_nfr)
## Invented Section
"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "PASS WITH WARNINGS"

t "reader: an empty TASK_SECTIONS set is exit 2, not a warning on every section"
  NO_TS="$TEST_TMP/no-task-sections.md"
  sed '/^  Task Description /,/^  Research State /d' "$ROOT/context/canonical-taxonomy.md" > "$NO_TS"
  mk_task "no-ts.md" "$(clean_nfr)"
  OUTPUT=$(TAXONOMY="$NO_TS" bash "$LINT" "$TASK_PATH" 2>&1)
  STATUS=$?
  expect_exit 2
  expect_out "parsed zero entries for TASK_SECTIONS"

# --- prefix-for-type: NFR tasks must not use End-User-only ACs (ERROR) ----------------

t "prefix-for-type: AC-ENTRY in an NFR task is an ERROR"
  mk_task "t008.md" "$(clean_nfr | sed 's/#### AC-VERIFY-1:/#### AC-ENTRY-1:/')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| prefix-for-type"

t "prefix-for-type: AC-HAPPY in an NFR task is an ERROR"
  mk_task "t008-happy.md" "$(clean_nfr | sed 's/#### AC-VERIFY-1:/#### AC-HAPPY-1:/')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| prefix-for-type"
  expect_out "AC-HAPPY is legal only in: End-User Feature"

t "prefix-for-type: the hint is derived from the allow-list, not a fixed suggestion"
  mk_task "t008-hint.md" "$(clean_nfr | sed 's/#### AC-VERIFY-1:/#### AC-HAPPY-1:/')"
  run_lint "$TASK_PATH"
  # Every prefix legal in an NFR task, and none that is not.
  expect_out "AC-VERIFY"
  expect_out "AC-INTEGRATION"
  expect_out "numbered -1"

t "prefix-for-type: the reverse direction — AC-INTEGRATION in an End-User task — is an ERROR"
  # The hardcoded AC-ENTRY/AC-HAPPY pair never looked for this; reading
  # applicability as data is what makes the rule symmetric. (It used AC-VERIFY
  # until 18.12.0, when AC-VERIFY became legal in both types.)
  mk_task "t008-reverse.md" "$(clean_enduser | sed 's/#### AC-ENTRY-1:/#### AC-INTEGRATION-1:/')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| prefix-for-type"
  expect_out "AC-INTEGRATION is legal only in: NFR Infrastructure"

t "prefix-for-type: AC-VERIFY is legal in an End-User task (a quality dimension's criterion takes it)"
  mk_task "t008-verify-eu.md" "$(clean_enduser | sed 's/#### AC-HAPPY-1:/#### AC-VERIFY-1:/')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_no_out "| prefix-for-type"

t "prefix-for-type: a file with no recognisable Work Item Type is not judged on applicability"
  mk_task "t008-noft.md" $'## Specification\n\n### Acceptance Criteria\n\n#### AC-VERIFY-1: x\n**Priority**: MUST\n**Given** a\n**When** b\n**Then** c\n'
  run_lint "$TASK_PATH"
  expect_no_out "| prefix-for-type"

# --- header-for-type: canonical sub-header in the wrong Work Item Type (WARNING) --------

t "header-for-type: Invocation Method in an NFR task is a WARNING"
  mk_task "t010.md" "$(clean_nfr | sed 's|^### Scope Boundaries$|### Invocation Method|')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "| header-for-type"
  expect_out "Invocation Method is legal only in: End-User Feature"

t "header-for-type: Verification Method in an End-User task is a WARNING"
  mk_task "t010-rev.md" "$(clean_enduser | sed 's|^### Invocation Method$|### Verification Method|')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "| header-for-type"
  expect_out "Verification Method is legal only in: NFR Infrastructure"

t "header-for-type: a sub-header legal in both Work Item Types is never flagged"
  mk_task "t010-both.md" "$(clean_nfr)"
  run_lint "$TASK_PATH"
  expect_no_out "| header-for-type"

t "header-for-type: warnings only — a misplaced heading never blocks the build"
  mk_task "t010-soft.md" "$(clean_nfr | sed 's|^### Scope Boundaries$|### Invocation Method|')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "PASS WITH WARNINGS"

t "header-for-type: a non-canonical heading is spec-headers's, not header-for-type's"
  mk_task "t010-unknown.md" "$(clean_nfr | sed 's|^### Scope Boundaries$|### Made Up|')"
  run_lint "$TASK_PATH"
  expect_out "| spec-headers"
  expect_no_out "| header-for-type"

t "prefix-for-type: AC-ENTRY in an End-User task is fine"
  mk_task "t008-eu.md" "$(clean_enduser)"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_no_out "| prefix-for-type"

t "prefix-for-type: AC-ERROR is legal in an NFR task"
  mk_task "t008-err.md" "$(clean_nfr | sed 's/#### AC-VERIFY-1:/#### AC-ERROR-1:/')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_no_out "| prefix-for-type"

# --- severity split and report shape ----------------------------------------

t "warnings alone never block: exit 0 with a PASS WITH WARNINGS verdict"
  mk_task "warn-only.md" "$(clean_nfr | sed '/^\*\*Then\*\* it exits 1$/d')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "Warnings (soft): 1"
  expect_out "Errors (hard):   0"

t "one error blocks even when every other rule passes"
  mk_task "one-error.md" "$(clean_nfr | sed 's/^\*\*Priority\*\*: MUST$/**Priority**: CRITICAL/')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "Errors (hard):   1"
  expect_out "RESULT: FAIL"

t "the report carries Found / Expected / Hint for every violation"
  mk_task "shape.md" "$(clean_nfr | sed 's/#### AC-VERIFY-1:/#### AC-DATA-1:/')"
  run_lint "$TASK_PATH"
  expect_out "Found:"
  expect_out "Expected:"
  expect_out "Hint:"

t "violations are numbered and counted"
  mk_task "counted.md" "$(clean_nfr | sed 's/#### AC-VERIFY-1:/#### AC-DATA-1:/' | sed '/^\*\*Then\*\* it exits 1$/d')"
  run_lint "$TASK_PATH"
  expect_out "VIOLATIONS FOUND: 2"
  expect_out "  1. Line"
  expect_out "  2. Line"

t "violations are ordered by line, so a human fixes down the file once"
  mk_task "ordered.md" "$(clean_nfr | sed 's/#### AC-VERIFY-1:/#### AC-DATA-1:/' | sed 's/^### Approach$/### Bad Header/')"
  run_lint "$TASK_PATH"
  first=$(printf '%s\n' "$OUTPUT" | sed -nE 's/^  1\. Line ([0-9]+).*/\1/p')
  second=$(printf '%s\n' "$OUTPUT" | sed -nE 's/^  2\. Line ([0-9]+).*/\1/p')
  if [ -n "$first" ] && [ -n "$second" ] && [ "$first" -lt "$second" ]; then
    OUTPUT="ordered"; STATUS=0
  else
    OUTPUT="first=$first second=$second"; STATUS=1
  fi
  expect_exit 0

t "the Expected line is derived from the live allow-list, not a second copy"
  mk_task "derived.md" "$(clean_nfr | sed 's/#### AC-VERIFY-1:/#### AC-DATA-1:/')"
  run_lint "$TASK_PATH"
  expect_out "AC-ENTRY, AC-HAPPY, AC-ERROR, AC-ASYNC, AC-VERIFY, AC-INTEGRATION"

# --- the reader, against a synthetic taxonomy (no drift risk) ---------------

t "reader: a project extension block entry becomes an allowed prefix"
  SYN="$TEST_TMP/syn-taxonomy.md"
  cat > "$SYN" <<'EOF'
---
#   taxonomy://WORK_ITEM_TYPE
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
  AC-VERIFY      base
```

## `taxonomy://AC_PRIORITY` — Priority Field Values

```
ALLOWED VALUES (exact strings, case-sensitive):
  MUST     required
```

## `taxonomy://TASK_SECTIONS` — Task-File Top-Level Sections

```
ALLOWED SECTIONS (exact strings):
  Specification    the spec
```

## `taxonomy://SPEC_SECTION_HEADERS` — Specification Section Headers

```
ALLOWED SUB-HEADERS (exact strings):
  Acceptance Criteria
```

## `taxonomy://TEST_STRATEGY_HEADERS` — Test Strategy Sub-Headers

```
ALLOWED SUB-HEADERS (exact strings):
  Approach
```

## `taxonomy://VERIFICATION_METHOD_FIELDS` — Required Fields in Verification Method

```
REQUIRED FIELDS (exact bold-key strings):
  - **Test method**:
```

## Project Extension Block

```
PROJECT EXTENSIONS (add per-project entries here):
  AC-WIDGET
```
EOF
  mk_task "syn-ext.md" $'## Specification\n\n**Work Item Type**: End-User Feature\n\n### Acceptance Criteria\n\n#### AC-WIDGET-1: x\n**Priority**: MUST\n**Given** a\n**When** b\n**Then** c\n'
  OUTPUT=$(TAXONOMY="$SYN" bash "$LINT" "$TASK_PATH" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out "TAXONOMY LINT CLEAN"

t "reader: a prefix absent from BOTH base set and extensions is still an ERROR"
  mk_task "syn-bad.md" $'## Specification\n\n**Work Item Type**: End-User Feature\n\n### Acceptance Criteria\n\n#### AC-GADGET-1: x\n**Priority**: MUST\n**Given** a\n**When** b\n**Then** c\n'
  OUTPUT=$(TAXONOMY="$SYN" bash "$LINT" "$TASK_PATH" 2>&1)
  STATUS=$?
  expect_exit 1
  expect_out "| ac-prefix"

t "reader: the shipped '(none)' extension placeholder is not read as a prefix"
  mk_task "none-ext.md" "$(clean_nfr | sed 's/#### AC-VERIFY-1:/#### AC-none-1:/')"
  run_lint "$TASK_PATH"
  expect_no_out "Expected: One of: AC-ENTRY, AC-HAPPY, AC-ERROR, AC-ASYNC, AC-VERIFY, AC-INTEGRATION, AC-NAV, AC-PERF, (none)"

t "reader: a single-value WORK_ITEM_TYPE set does not corrupt the report"
  # A project may legitimately declare one Work Item Type. Building the Expected:
  # line as ${WORK_ITEM_TYPES[0]} or ${WORK_ITEM_TYPES[1]} died on `set -u` inside a
  # $(...), which does not abort the caller — it substitutes empty and shifts
  # every argument after it, so the hint printed under "Expected:" and "Hint:"
  # came out blank. The violation must still read correctly with one value.
  ONE_FT="$TEST_TMP/one-ft-taxonomy.md"
  sed '/^  NFR\/Infrastructure$/d' "$ROOT/context/canonical-taxonomy.md" > "$ONE_FT"
  mk_task "one-ft.md" $'## Specification\n\n**Work Item Type**: Bogus\n'
  OUTPUT=$(TAXONOMY="$ONE_FT" bash "$LINT" "$TASK_PATH" 2>&1)
  STATUS=$?
  expect_exit 1
  expect_out 'Expected: "End-User Feature"'
  expect_out "Hint:     Move any sub-classification"
  expect_no_out "unbound variable"

t "reader: an empty required set is exit 2, never a pass-everything allow-list"
  EMPTY="$TEST_TMP/empty-taxonomy.md"
  cat > "$EMPTY" <<'EOF'
## `taxonomy://WORK_ITEM_TYPE` — Work Item Type Values

```
ALLOWED VALUES (exact strings, case-sensitive):
```
EOF
  mk_task "vs-empty.md" "$(clean_nfr)"
  OUTPUT=$(TAXONOMY="$EMPTY" bash "$LINT" "$TASK_PATH" 2>&1)
  STATUS=$?
  expect_exit 2
  expect_out "parsed zero entries"

# --- the shipped template is the shape the linter expects -------------------

from_template() {  # <name> [sed-expr] — template with the Work Item Type filled in
  local name="$1" extra="${2:-}"
  sed 's|^\*\*Work Item Type\*\*.*$|**Work Item Type**: End-User Feature|' \
    "$ROOT/templates/task-template.md" > "$TEST_TMP/$name"
  [ -n "$extra" ] && sed -i.bak "$extra" "$TEST_TMP/$name" && rm -f "$TEST_TMP/$name.bak"
  TASK_PATH="$TEST_TMP/$name"
}

t "a task file derived from templates/task-template.md carries no ERRORS"
  # The template ships BOTH feature-type branches — Invocation Method + Done when
  # for End-User, Verification Method for NFR — with an instruction to
  # delete the pair that does not apply. So filling in the Work Item Type alone
  # can never be error-free-and-warning-free, and header-for-type firing here is the
  # template's own instruction being enforced rather than a defect.
  from_template "from-template.md"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "Errors (hard):   0"

t "the template's End-User branch warns on exactly the NFR-only block"
  from_template "from-template-eu.md"
  run_lint "$TASK_PATH"
  expect_out "| header-for-type"
  expect_out "### Verification Method (End-User Feature task)"
  expect_no_out "### Invocation Method (End-User Feature task)"

t "the template's NFR branch warns on exactly the End-User-only blocks"
  from_template "from-template-nfr.md" 's|^\*\*Work Item Type\*\*.*$|**Work Item Type**: NFR Infrastructure|'
  run_lint "$TASK_PATH"
  expect_out "### Invocation Method (NFR Infrastructure task)"
  expect_out "### Done when (NFR Infrastructure task)"
  expect_no_out "### Verification Method (NFR Infrastructure task)"

t "deleting the inapplicable block makes a template-derived file fully clean"
  # The end state the template's instruction is asking for.
  from_template "from-template-clean.md" '/^### Verification Method$/,/^### Acceptance Criteria$/{/^### Acceptance Criteria$/!d;}; s/^\*\*Covers\*\*: \[the SC ids.*$/**Covers**: none/'
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "TAXONOMY LINT CLEAN"

t "the template's ACs are real blocks the rules engage with, not vacuous text"
  # THE case that pins this phase's finding, and the reason the clean-template
  # case above is not enough on its own: the pre-Phase-8 template passed the
  # linter cleanly while every AC rule matched nothing at all. Its ACs were
  # one-line list items under a section called "User Journey Definition", so
  # there was no block for ac-priority to inspect and no "## Specification" for spec-headers
  # to scope to — a green report that meant only "the rules found nothing to
  # read". Deleting a Priority line here must therefore FAIL. Against the old
  # template the deletion is a no-op (there were no Priority lines to delete)
  # and the file stays green, which turns this case red.
  from_template "template-teeth.md" '0,/^\*\*Priority\*\*: MUST$/{/^\*\*Priority\*\*: MUST$/d;}'
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| ac-priority"
  expect_out "(no **Priority** field)"

t "the template's spec sub-headers are scoped to ## Specification for spec-headers"
  # Same discrimination, on the heading half: renaming a sub-header must warn.
  # Under the old template these headers sat outside any "## Specification"
  # section, so spec-headers had nothing to judge them against.
  from_template "template-headers.md" 's|^### Invocation Method$|### Deliverable Definition|'
  run_lint "$TASK_PATH"
  expect_out "| spec-headers"
  expect_out "Deliverable Definition"

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

# ---------------------------------------------------------------------------
# BUG-18  lib/taxonomy-sets.sh — FIXED, kept as a regression test
#
# _tx_extract set seen_anchor at its section heading and never cleared it at
# the NEXT heading, so a section that did not carry its own block marker
# silently adopted the block of a LATER section. The load still succeeded --
# the "parsed zero entries" guard only fires on an EMPTY set, not a wrong one
# -- so the gate quietly enforced the wrong allow-list. canonical-taxonomy.md
# is documented as per-project editable, so this was reachable by design.
# Extraction now stops at the next "## ", which turns an absent block into an
# empty set -- exactly what the existing guard is there to catch loudly.
# ---------------------------------------------------------------------------

t "BUG-18: a section with no block of its own does not inherit a later section's"
  cat > "$TEST_TMP/tax.md" <<'EOF'
# Canonical Taxonomy

## `taxonomy://WORK_ITEM_TYPE` — Work Item Type Values

This project documents its values in prose, with no ALLOWED VALUES block.

## `taxonomy://AC_PRIORITY` — Priorities

```
ALLOWED VALUES (exact strings, case-sensitive):
  MUST
  SHOULD
  COULD
```
EOF
  cat > "$TEST_TMP/tax-probe.sh" <<EOF
. "$ROOT/scripts/lib/taxonomy-sets.sh"
taxonomy_load "$TEST_TMP/tax.md" probe WORK_ITEM_TYPES 2>/dev/null
printf 'WORK_ITEM_TYPES=[%s]\n' "\${WORK_ITEM_TYPES[*]}"
EOF
  run_cmd bash "$TEST_TMP/tax-probe.sh"
  # MUST/SHOULD/COULD are AC priorities. They must never appear as Work Item Types.
  expect_no_out "MUST"

# ---------------------------------------------------------------------------
# BUG-27  scripts/taxonomy-lint.sh:266,271-273
#
# ac-priority finds the Priority with `^\*\*Priority\*\*:` and given-when-then finds
# Given/When/Then with `^(\*\*Given\*\*|Given)` — both anchored at column 0, so
# the ordinary markdown form `- **Priority**: MUST` inside an AC block is not
# seen. ac-priority is ERROR severity and gates /sparkle:spec and /sparkle:build, so a
# correctly-specified AC is rejected for its bullet.
#
# verification-method in the SAME file already tolerates the bulleted form
# (`^[[:space:]]*[-*]?[[:space:]]*\*\*"$field"\*\*:`, line 325) — the fix landed
# on one rule and not on its siblings.
# ---------------------------------------------------------------------------

write_task() { # write_task <file> <priority-line> <given-line>
  cat > "$1" <<EOF
---
slug: demo
---

# Demo

## Specification

**Work Item Type**: End-User Feature

### Acceptance Criteria

#### AC-HAPPY-1: the thing works

$2
$3
**When** the user clicks it
**Then** it works
EOF
}

t "BUG-27: a bulleted '- **Priority**: MUST' satisfies ac-priority"
  write_task "$TEST_TMP/bulleted.md" '- **Priority**: MUST' '- **Given** a logged-in user'
  run_cmd bash "$TAXONOMY_LINT" "$TEST_TMP/bulleted.md"
  expect_exit 0
  expect_no_out "| ac-priority"

t "BUG-27 control: the column-0 form passes"
  write_task "$TEST_TMP/plainac.md" '**Priority**: MUST' '**Given** a logged-in user'
  run_cmd bash "$TAXONOMY_LINT" "$TEST_TMP/plainac.md"
  expect_exit 0

t "BUG-27 control: a genuinely missing Priority is still an error"
  write_task "$TEST_TMP/noprio.md" '' '**Given** a logged-in user'
  run_cmd bash "$TAXONOMY_LINT" "$TEST_TMP/noprio.md"
  expect_out "| ac-priority"

# --- task-covers / ac-covers: the task's success criteria and its acceptance criteria agree ---------------
#
# The task file lists the success criteria it delivers on a `**Covers**:` line, and each AC block
# names the ones it delivers. The check holds for a project with no Story Complete universe: both
# lists come from the feature file. Each case below is a pair with a twin that must still pass.

# covers_task <task covers line, or "-" for none> <AC1 extra line, or ""> <AC2 extra line, or ""> [<frontmatter feature>]
covers_task() {
  local feature="${4-feature: sign-in}"
  printf -- '---\nslug: sample-feature\n%s\n---\n## Task Description\n\nSign in with a password.\n\n' "$feature"
  [ "$1" != "-" ] && printf '%s\n\n' "$1"
  cat <<'SPEC'
## Specification

**Work Item Type**: End-User Feature

### Invocation Method
- **Location**: the sign-in page

### Acceptance Criteria

#### AC-ENTRY-1: User can find the sign-in page
**Priority**: MUST
SPEC
  [ -n "$2" ] && printf '%s\n' "$2"
  printf '**Given** a visitor\n**When** they open the site\n**Then** they see the form\n\n#### AC-HAPPY-1: User signs in\n**Priority**: MUST\n'
  [ -n "$3" ] && printf '%s\n' "$3"
  printf '**Given** the form\n**When** they submit a good password\n**Then** they are signed in\n'
}

t "task-covers/ac-covers: every success criterion is named by a block and every block names one: clean"
  mk_task "cov-ok.md" "$(covers_task '**Covers**: SC-1, SC-2' '**Covers**: SC-1' '**Covers**: SC-2')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_no_out "| task-covers"
  expect_no_out "| ac-covers"

t "task-covers: a success criterion no acceptance criterion names fails, and the id is named"
  mk_task "cov-uncovered.md" "$(covers_task '**Covers**: SC-1, SC-2' '**Covers**: SC-1' '**Covers**: SC-1')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| task-covers"
  expect_out "(no acceptance criterion covers SC-2)"

t "ac-covers: an acceptance criterion with no Covers line fails, and the block is named"
  mk_task "cov-blockless.md" "$(covers_task '**Covers**: SC-1, SC-2' '**Covers**: SC-1, SC-2' '')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| ac-covers"
  expect_out "AC-HAPPY-1: (no **Covers** naming a success criterion)"
  expect_no_out "| task-covers"

t "ac-covers: a Covers line that names no SC id is the same as none"
  mk_task "cov-noid.md" "$(covers_task '**Covers**: SC-1' '**Covers**: SC-1' '**Covers**: the sign-in')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| ac-covers"

t "ac-covers: an acceptance criterion naming a success criterion the task does not cover fails"
  mk_task "cov-stray.md" "$(covers_task '**Covers**: SC-1' '**Covers**: SC-1' '**Covers**: SC-9')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| ac-covers"
  expect_out "**Covers**: SC-9"

t "task-covers/ac-covers: a bulleted Covers line is read like the plain one"
  mk_task "cov-bullet.md" "$(covers_task '- **Covers**: SC-1' '- **Covers**: SC-1' '- **Covers**: SC-1')"
  run_lint "$TASK_PATH"
  expect_exit 0

t "task-covers/ac-covers: none on the task's line means no block has to name one"
  mk_task "cov-none.md" "$(covers_task '**Covers**: none' '' '')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_no_out "| ac-covers"

t "ac-covers: none on the task's line, and a block that names a success criterion, fails"
  mk_task "cov-none-named.md" "$(covers_task '**Covers**: none' '**Covers**: SC-1' '')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| ac-covers"

t "task-covers: a Covers line that is neither ids nor none fails"
  mk_task "cov-garbage.md" "$(covers_task '**Covers**: the sign-in work' '' '')"
  run_lint "$TASK_PATH"
  expect_exit 1
  expect_out "| task-covers"

t "task-covers: an unfilled template placeholder on the Covers line warns and does not block"
  mk_task "cov-placeholder.md" "$(covers_task '**Covers**: [the SC ids the graph entry covers, or none]' '' '')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "| task-covers"
  expect_out "WARNING"

t "task-covers: a task from a graph with no Covers line warns, and an older file with no feature is left alone"
  mk_task "cov-absent.md" "$(covers_task '-' '' '')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "no **Covers** line in ## Task Description"
  mk_task "cov-absent-nofeature.md" "$(covers_task '-' '' '' '')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_no_out "| task-covers"

t "task-covers/ac-covers: a task that drops spec has no ## Specification, and is not judged"
  mk_task "cov-nospec.md" "$(printf -- '---\nslug: fix-one\nfeature: sign-in\n---\n## Task Description\n\nFix it.\n\n**Covers**: SC-1\n')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_no_out "| task-covers"

t "ac-covers: a dimension criterion checks a quality dimension, so it needs no Covers"
  mk_task "cov-dim.md" "$(covers_task '**Covers**: SC-1, SC-2' '**Covers**: SC-1' '**Covers**: SC-2'; printf '\n#### AC-VERIFY-1: it holds to the accessibility standard\n**Priority**: SHOULD\n**Dimension**: accessibility\n**Verified by**: n/a — no UI in this task\n**Given** the page\n**When** it is checked\n**Then** it meets the threshold in the quality topology\n')"
  run_lint "$TASK_PATH"
  expect_no_out "| ac-covers"
  expect_no_out "| task-covers"

t "task-covers: a Covers line outside ## Task Description is not the task's list"
  mk_task "cov-elsewhere.md" "$(covers_task '-' '' '' | sed 's/^\*\*Work Item Type\*\*: End-User Feature$/&\n\n**Covers**: SC-5/')"
  run_lint "$TASK_PATH"
  expect_exit 0
  expect_out "no **Covers** line in ## Task Description"
