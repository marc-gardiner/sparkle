# E2E Report: [Journey Title]

**Journey**: [journey-id]
**Run Date**: [ISO 8601]
**Run ID**: [uuid-short]
<!-- Mode: `browser` for a walker run (context/verify/e2e.md); `entry-point` when
     context/verify/entry-point.md wrote the report. -->
**Mode**: [browser | entry-point]
**Task**: [<task-slug> or n/a]
**Feature**: [<feat-slug> or n/a]
**Sections Run**: [happy, mobile, ...]
**Environment**: [base URL]
<!-- Pinned in context/wcag-criteria.md. `n/a` in entry-point mode. -->
**Accessibility target**: WCAG 2.2 AA ([W3C Recommendation](https://www.w3.org/TR/WCAG22/)), checked by axe-core 4.10.2
**E2E Agent Version**: [plugin version]
**Result**: [PASS | PASS_WITH_MAJOR_FINDINGS | FAIL]

<!-- Severity is a closed set — taxonomy://FINDING_SEVERITY in
     context/canonical-taxonomy.md. Blocker is the gate-failing tier: a run with
     Blocker findings takes verify.e2e-gate's failure edge. -->
**Counts**: Blocker=N  Major=N  Minor=N
**Confidence Distribution**: high=N  medium=N  low=N

**Artifacts**: .sparkle/e2e/artifacts/[run-id]/

---

## Summary

[1-paragraph human-readable summary: what was walked, how it went, the top 1-2 issues if any]

---

## Findings

### Blocker (N)

#### E2E-BLK-01 — [Short title]
- **Severity**: Blocker
- **Confidence**: [high | medium | low]
- **Section**: [happy | mobile | negatives-<slug> | errors-<slug>]
- **Step(s)**: Step N ([step title from journey])
- **Persona**: [role]
- **Class**: [functional | accessibility | ux-consistency | responsive]
- **WCAG**: [accessibility findings only, written per context/wcag-criteria.md — e.g. `1.4.3 Contrast (Minimum), AA`, or `none — axe best-practice rule, not a WCAG success criterion`]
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

### Major (N)
[same schema; severity: Major; includes axe-core impact: serious/moderate, ux-pattern violations, visual regressions]

### Minor (N)
[same schema; severity: Minor; includes axe-core impact: minor, polish suggestions]

---

## Journey Coverage

### Section: happy (serial)
- [✓] Step 1: [title] — PASS
- [✓] Step 2: [title] — PASS
- [✗] Step N: [title] — FAIL ([E2E-BLK-XX])
- ...

### Section: mobile (parallel)
- [✓] Variables toggle visible at 375px — PASS
- [!] Drawer auto-dismiss — DEVIATION ([E2E-MAJ-XX])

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
| [rule title]                            | ✗ violates ([E2E-MAJ-XX])       |
| [rule title]                            | — unverified ([reason])         |

---

## Core Web Vitals

<!-- What scripts/web-vitals.sh printed over this run's walker files, pasted unchanged
     (docs/quality-programme-design.md § 69): each metric's p75 against web.dev's "good"
     threshold, then the share of the three that are good. A quality reading for `latency`,
     not a finding: it never changes the Result. `n/a` in entry-point mode. -->

```
web-vitals: LCP p75 [ms] ms (good <= 2500 ms): [good | needs improvement | poor], [n] page load(s)
web-vitals: INP p75 [ms] ms (good <= 200 ms): [...]
web-vitals: CLS p75 [score] (good <= 0.1): [...]
web-vitals: [1.00 | 0.66 | 0.33 | 0.00] — [g] of 3 Core Web Vitals good at p75, [N] page load(s) from [F] walker file(s)
```

---

## Next Action

**If Blocker findings > 0**:
Blocker findings detected. Do NOT proceed to E2E spec generation.

Recommended next step:
```
/sparkle:build [<task-slug>]
```
Feed this report path to the build cycle as input:
```
.sparkle/e2e/e2e-[<task-slug>].md
```

**If Blocker findings == 0**:
E2E PASS. E2E test specification generated at:
```
.sparkle/e2e/spec-[<task-slug>]-e2e.md
```

Recommended next step:
```
/sparkle:build [<task-slug>]
```
This will implement the E2E spec using the project's test framework ([detected framework from profile.md § Testing]).