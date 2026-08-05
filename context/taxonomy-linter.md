# Taxonomy Linter

This file defines the deterministic ruleset executed by the `/sparkle:plan` lint gate (Step 3.3) and the `/sparkle:verify --taxonomy` mode. Any agent invoking the linter reads this file and applies the rules below in order against the target task file.

---

## How to Run the Linter

The linter is a structured reading protocol, not a Bash script. An agent executes it by:

1. Reading the target task file (`memory-bank/tasks/<slug>.md`) with the **Read** tool.
2. Applying each rule below against the content.
3. Accumulating violations in the output schema defined in **§ Violation Output Schema**.
4. Returning the full violation list; an empty list means CLEAN.

The linter MUST load `context/canonical-taxonomy.md` before running (to get the closed sets) unless the sets are already in its context from the plan step.

---

## Rule Set

### Rule T-001 — AC prefix must be in canonical allow-list

**Applies to:** Every line matching the pattern `^#### AC-([A-Z0-9]+)-\d+:`

**Check:** The captured prefix (group 1) must be one of:
`ENTRY`, `HAPPY`, `ERROR`, `ASYNC`, `VERIFY`, `INTEGRATION`, `NAV`, `PERF`

(NAV and PERF are permitted only if declared in the project's `canonical-taxonomy.md` extension block.)

**On violation:**
```
(line, ERROR, T-001,
  found:    "AC-[FOUND_PREFIX]-N",
  expected: "One of: AC-ENTRY, AC-HAPPY, AC-ERROR, AC-ASYNC, AC-VERIFY, AC-INTEGRATION, AC-NAV*, AC-PERF*",
  hint:     "[Mapping suggestion from taxonomy://AC_PREFIX forbidden-patterns table]"
)
```

---

### Rule T-002 — Feature Type must be a canonical value

**Applies to:** Every line matching `^\*\*Feature Type\*\*:` or `^Feature Type:`

**Check:** The value after the colon, trimmed, must be exactly:
- `End-User Feature`, or
- `NFR/Infrastructure`

Trailing parentheticals (e.g. `NFR/Infrastructure (analytical deliverable)`) are a violation.

**On violation:**
```
(line, ERROR, T-002,
  found:    "[FOUND VALUE]",
  expected: '"End-User Feature" or "NFR/Infrastructure"',
  hint:     "Move any sub-classification to a *Note:* line below the field."
)
```

---

### Rule T-003 — Every AC block must contain a Priority field

**Applies to:** Every `#### AC-*` block (bounded by the next `####` or `###` heading or end-of-file).

**Check:** The block must contain a line matching `^\*\*Priority\*\*:` with a value of `MUST`, `SHOULD`, or `COULD`.

**On violation (missing):**
```
(line_of_AC_header, ERROR, T-003,
  found:    "(no **Priority** field)",
  expected: "**Priority**: MUST | SHOULD | COULD",
  hint:     "Add **Priority**: MUST immediately after the AC header."
)
```

**On violation (invalid value):**
```
(line_of_priority, ERROR, T-003,
  found:    "**Priority**: [FOUND VALUE]",
  expected: "MUST | SHOULD | COULD",
  hint:     "Correct the priority value."
)
```

---

### Rule T-004 — Every AC block must contain Given / When / Then

**Applies to:** Every `#### AC-*` block.

**Check:** The block must contain all three of:
- A line starting with `**Given**` or `Given`
- A line starting with `**When**` or `When`
- A line starting with `**Then**` or `Then`

**On violation:**
```
(line_of_AC_header, WARNING, T-004,
  found:    "(missing: [Given | When | Then])",
  expected: "All three: Given / When / Then",
  hint:     "Expand the AC body with concrete Given/When/Then clauses."
)
```

---

### Rule T-005 — NFR tasks must include a Verification Method section

**Applies to:** Task files where `**Feature Type**: NFR/Infrastructure` is present.

**Check:** The file must contain a `### Verification Method` sub-section (under `## Specification`) with all four required fields:
- `**Test method**:`
- `**Success metrics**:`
- `**Observable at**:`
- `**Verification frequency**:`

**On violation (section missing):**
```
(line_of_feature_type, ERROR, T-005,
  found:    "(no ### Verification Method section)",
  expected: "### Verification Method with all four fields",
  hint:     "Add ### Verification Method after ## Specification."
)
```

**On violation (field missing):**
```
(line_of_verification_method, ERROR, T-005,
  found:    "(missing field: [field name])",
  expected: "All four: Test method, Success metrics, Observable at, Verification frequency",
  hint:     "Add the missing field to ### Verification Method."
)
```

---

### Rule T-006 — Section headers must be from the canonical spec-section allow-list

**Applies to:** Every `## ` and `### ` heading inside the `## Specification` section (up to the next `## ` heading).

**Check — `##` level:** May only be `Specification` itself or `Test Strategy`.

**Check — `### ` level inside `## Specification`:** Must be one of:
`Invocation Method`, `Verification Method`, `Success Criteria`, `Acceptance Criteria`, `Scope Boundaries`, `Creative Exploration Needed`, `Implementation Guide Required`

**On violation:**
```
(line, WARNING, T-006,
  found:    "### [FOUND HEADER]",
  expected: "One of the canonical spec sub-headers (see taxonomy://SPEC_SECTION_HEADERS)",
  hint:     "[Mapping suggestion, e.g. 'Deliverable Definition → Verification Method']"
)
```

---

### Rule T-007 — Test Strategy sub-headers must be canonical

**Applies to:** Every `### ` heading inside the `## Test Strategy` section.

**Check:** Must be one of:
`Approach`, `File Organization`, `What NOT to Test`, `Per-Phase Test Guidance`

**On violation:**
```
(line, WARNING, T-007,
  found:    "### [FOUND HEADER]",
  expected: "One of: Approach, File Organization, What NOT to Test, Per-Phase Test Guidance",
  hint:     "[Mapping suggestion, e.g. 'Verification Steps → Per-Phase Test Guidance']"
)
```

---

### Rule T-008 — NFR tasks must not use End-User-only ACs

**Applies to:** Task files where `**Feature Type**: NFR/Infrastructure` is present.

**Check:** The file must NOT contain `AC-ENTRY-` or `AC-HAPPY-` prefixes (those are End-User only).

**On violation:**
```
(line, ERROR, T-008,
  found:    "AC-[ENTRY|HAPPY]-N (NFR task)",
  expected: "AC-VERIFY or AC-INTEGRATION for structural checks; AC-ERROR or AC-ASYNC as appropriate",
  hint:     "Replace AC-ENTRY / AC-HAPPY with AC-VERIFY-N for NFR deliverables."
)
```

---

## Violation Output Schema

Each violation is a structured record. When multiple violations exist, output as a numbered list. When zero violations exist, output `TAXONOMY LINT CLEAN`.

```
TAXONOMY LINT [CLEAN | VIOLATIONS FOUND: N]
Task: <slug>
File: memory-bank/tasks/<slug>.md

[If violations:]

Violations:
  1. Line [N] | [ERROR|WARNING] | [RULE_ID]
     Found:    [what was found]
     Expected: [what was expected]
     Hint:     [suggested fix]

  2. ...

Summary:
  Errors (hard):   [N]
  Warnings (soft): [N]

[If errors > 0:]
RESULT: FAIL — task file has taxonomy errors that must be fixed before proceeding.
        Fix all ERRORs and re-run the linter.

[If errors == 0 and warnings > 0:]
RESULT: PASS WITH WARNINGS — no hard errors; review warnings before /sparkle:build.

[If errors == 0 and warnings == 0:]
RESULT: PASS — task file is taxonomy-clean.
```

---

## Severity Levels

| Severity | Meaning | Blocks? |
|---|---|---|
| `ERROR` | Hard violation — non-canonical token or missing mandatory field | YES — blocks `/sparkle:build` and the `/sparkle:plan` lint gate |
| `WARNING` | Soft violation — structural recommendation (e.g. missing GWT, non-canonical header) | NO — surfaced but does not block build |

---

## Linter Invocation Points

1. **`/sparkle:plan` Step 3.3** (auto-runs after Spec Writer Agent) — see `commands/plan.md`
2. **`/sparkle:verify --taxonomy [<slug>]`** — explicit taxonomy-only mode
3. **Phase gate before `/sparkle:build`** — runs from `context/phase-gates.md` taxonomy gate entry
4. **Critique-paste guard** — runs against user-pasted content before it is applied

---

## Quick-Reference Mapping Table

For use when formulating the `Hint:` field in violations:

| Non-canonical prefix | Recommended mapping |
|---|---|
| `AC-DATA-N` | `AC-VERIFY-N` |
| `AC-MODEL-N` | `AC-VERIFY-N` |
| `AC-MATH-N` | `AC-VERIFY-N` |
| `AC-CITE-N` | `AC-VERIFY-N` |
| `AC-SUMMARY-N` | `AC-VERIFY-N` |
| `AC-DROPIN-N` | `AC-VERIFY-N` |
| `AC-DELTA-N` | `AC-VERIFY-N` |
| `AC-SCOPE-N` | `AC-VERIFY-N` |
| `AC-CAVEAT-N` | `AC-VERIFY-N` |
| `AC-D3-N` | `AC-VERIFY-N` |
| `AC-BLOCKER-N` | `AC-ERROR-N` |
| `AC-SPOT-N` | `AC-INTEGRATION-N` |

| Non-canonical section header | Recommended mapping |
|---|---|
| `Deliverable Definition` | `Verification Method` |
| `Output Specification` | body of `Verification Method` |
| `Definition of Done` | individual AC bodies |
| `Quality Checks` | `Test Strategy` (top-level `##`) |
| `Tests / Validation` | `Test Strategy` |
| `Verification Steps (per AC)` | `Per-Phase Test Guidance` |
| `What NOT to Verify` | `What NOT to Test` |