# UAT Report: [Journey Title]

**Journey**: [journey-id]
**Run Date**: [ISO 8601]
**Run ID**: [uuid-short]
**Task**: [<task-slug> or n/a]
**Feature**: [<feat-slug> or n/a]
**Sections Run**: [happy, mobile, ...]
**Environment**: [base URL]
**UAT Agent Version**: [plugin version]
**Result**: [PASS | PASS_WITH_RECOMMENDATIONS | FAIL]

**Counts**: Required=N  Recommended=N  Optional=N
**Confidence Distribution**: high=N  medium=N  low=N

**Artifacts**: memory-bank/uat/artifacts/[run-id]/

---

## Summary

[1-paragraph human-readable summary: what was walked, how it went, the top 1-2 issues if any]

---

## Findings

### Required (N)

#### UAT-R-01 — [Short title]
- **Severity**: Required
- **Confidence**: [high | medium | low]
- **Section**: [happy | mobile | negatives-<slug> | errors-<slug>]
- **Step(s)**: Step N ([step title from journey])
- **Persona**: [role]
- **Source**: [walker | axe-core | ux-pattern]
- **What happened**: [narrative]
- **Expected**: [from journey Verify checklist / acceptance criterion]
- **Observed**: [what actually occurred]
- **Repro**:
  1. [step 1]
  2. [step 2]
  3. ...
- **Evidence**: [list of artifact paths and/or console/network excerpts]
- **Suggested fix**: [1-line recommendation]
- **References**: [ux-patterns.md#<rule-anchor> if applicable]

### Recommended (N)
[same schema; severity: Recommended; includes axe-core impact: serious/moderate, ux-pattern violations, visual regressions]

### Optional (N)
[same schema; severity: Optional; includes axe-core impact: minor, polish suggestions]

---

## Journey Coverage

### Section: happy (serial)
- [✓] Step 1: [title] — PASS
- [✓] Step 2: [title] — PASS
- [✗] Step N: [title] — FAIL ([UAT-R-XX])
- ...

### Section: mobile (parallel)
- [✓] Variables toggle visible at 375px — PASS
- [!] Drawer auto-dismiss — DEVIATION ([UAT-REC-XX])

### Section: negatives (if run)
- [✓] [persona] sees Access Denied — PASS
- ...

### Section: errors (if run)
- [✓] [error scenario] — PASS
- ...

---

## UX Pattern Conformance

Checked against `ux-patterns.md` (hash `<commit-sha>`).

| Rule                                    | Status                          |
|-----------------------------------------|---------------------------------|
| [rule title]                            | ✓ conforms                      |
| [rule title]                            | ✗ violates ([UAT-REC-XX])       |
| [rule title]                            | — unverified ([reason])         |

---

## Next Action

**If Required findings > 0**:
Required findings detected. Do NOT proceed to E2E spec generation.

Recommended next step:
```
/sparkle:build [<task-slug>]
```
Feed this report path to the build cycle as input:
```
memory-bank/uat/uat-[<task-slug>].md
```

**If Required findings == 0**:
UAT PASS. E2E test specification generated at:
```
memory-bank/uat/spec-[<task-slug>]-e2e.md
```

Recommended next step:
```
/sparkle:build [<task-slug>]
```
This will implement the E2E spec using the project's test framework ([detected framework from techContext.md]).