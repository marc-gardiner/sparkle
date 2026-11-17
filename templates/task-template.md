---
slug: [kebab-slug]
feature: [feat-slug]          # the feature whose Scout graph lists this task
status: INITIALIZED
---

# [slug]: [Task Title]

<!-- Status is COARSE and binary: INITIALIZED until /sparkle:close flips it to
     COMPLETE. It is NOT the item's position — the task file records no
     position; git does (scripts/scout-ready.sh, the plan view). Do not
     reintroduce intermediate tokens here; they were deleted for
     being a second, driftable copy of state kept elsewhere. -->
**Status**: INITIALIZED
**Roadmap**: [feat-slug or N/A]
**Branch**: [<type>/<slug>]
**Worktree**: [worktree path or N/A]

## Task Description

[Spec task description and context]

**Covers**: [the SC ids the graph entry covers, or none]

## Specification

<!-- Section and sub-header names are a closed set, and so are AC prefixes and
     Priority values: ${CLAUDE_PLUGIN_ROOT}/context/canonical-taxonomy.md. The
     gate is scripts/taxonomy-lint.sh, which reads that file — it is not a
     style preference, it blocks /sparkle:build. Keep the two blocks below that
     do NOT apply to this task's Work Item Type deleted, not emptied: an
     End-User feature has Invocation Method + Done when, an
     NFR Infrastructure one has Verification Method instead. -->

**Work Item Type**: [End-User Feature | NFR Infrastructure]
**Design Required**: [Yes - Type | No]

### Invocation Method
- **Location**: [exact page/screen/component]
- **Element**: [exact button/link/command]
- **Visibility**: [always visible | conditional]
- **Navigation**: [steps from entry to feature]

### Done when
- **User sees**: [exact message/screen/feedback]
- **User can verify at**: [exact location]
- **Data persisted**: [what and where]
- **Observable within**: [timeframe]

### Verification Method
<!-- NFR Infrastructure only. All five fields are required — taxonomy-lint.sh
     `verification-method` fails the task file if any is missing. Standard is the external standard
     the threshold comes from, version pinned, or `none — <reason>`. An SLO or an
     Apdex target goes in Success metrics, naming its dimension id: e.g.
     `availability-slo: 99.5% of requests succeed over 28 days` with Standard
     `Google SRE book ch. 4, SLOs`, or `latency: Apdex >= 0.85 at T=300ms` with
     `Apdex Technical Specification 1.1`. -->
- **Test method**: [exact command/tool]
- **Success metrics**: [specific thresholds]
- **Standard**: [named standard + version/level, or none — <reason>]
- **Observable at**: [dashboard/log location]
- **Verification frequency**: [one-time | continuous | on-deploy]

### Acceptance Criteria

<!-- One `#### AC-<TYPE>-<n>:` block each, with a Priority and a Given/When/Then
     body. The block form is load-bearing: `ac-priority` and `given-when-then` have nothing to check
     in a one-line list item. AC-ENTRY and AC-HAPPY are End-User only (`prefix-for-type`).
     Every dimension .sparkle/quality.md raises to enforce gets a block of its own,
     with **Dimension**: <id> and **Verified by**: <checker | n/a — <reason>>, and
     no threshold: `verification-method` fails the file without it (canonical-taxonomy.md).
     Every other block carries **Covers**: the SC ids from the Task Description's
     **Covers** line that it delivers, and each of those ids is named by some block:
     `task-covers` and `ac-covers` fail the file otherwise. -->

#### AC-ENTRY-1: [user can find the feature]
**Priority**: MUST
**Covers**: [SC ids this criterion delivers]
**Given** [starting state]
**When** [user navigates to the feature]
**Then** [they see the entry point at the specified location]

#### AC-HAPPY-1: [user completes primary journey]
**Priority**: MUST
**Covers**: [SC ids this criterion delivers]
**Given** [user at entry point]
**When** [they complete the primary journey]
**Then** [they see the success indicator and data is persisted]

#### AC-ERROR-1: [error handling]
**Priority**: MUST
**Covers**: [SC ids this criterion delivers]
**Given** [user in journey]
**When** [error condition]
**Then** [user sees the error and can recover]

## Test Strategy

### Approach
- **Emphasis**: [unit | integration | E2E | balanced — override the profile's Testing default if needed]
- **Target test count**: [N total across all phases — justify if >20]
- **Seams under test**: [1 to 3 interfaces the tests call (a public function, an endpoint, a command), each with what a test there catches and what it misses. Approving the spec confirms them.]

### File Organization
- **New test files**: [list files to create and what they cover]
- **Extend existing**: [list existing test files to add tests to, rather than creating new ones]

### What NOT to Test
- [Thing] — [reason: covered by type system / existing tests / framework / out of scope]

### Per-Phase Test Guidance
- Phase 1: [N tests — what behaviors to verify]
- Phase 2: [N tests — what behaviors to verify]

## Implementation Roadmap

### New Source Files (pin path + extension)
<!--
  Pin EVERY new source file (incl. hooks/utils/types — not just components) with
  its explicit path AND extension, resolved from the profile's Layout table (its `New files` column). This removes the
  extension from being an ad-hoc build-time guess. Use "extend" for files modified.
-->
- [ ] [e.g., `frontend/src/hooks/useFeedbackSubmitMutation.ts` — submit mutation hook]
- [ ] [e.g., `frontend/src/components/FeedbackWidget.tsx` — widget]

### Phases
- [ ] Phase 1: [phase name]
- [ ] Phase 2: [phase name]

## Design Decisions

<!-- Type is a closed set — taxonomy://DESIGN_TYPE. It selects which lens
     /sparkle:spec's options stage reads, so a token outside the set is a routing failure,
     not a naming preference. -->

- [ ] [Architecture | User Journey | UI/UX | Algorithm] design → pending

---

## Trust Ledger

<!--
  One block per build phase. The /sparkle:build session writes every field
  except phase_gate when it updates Sparkle's files and commits it with the phase; phase_gate
  starts `pending` because the phase commit is pushed before the human is
  asked. The phase gate of commands/build.md fills phase_gate in a small follow-up
  commit once it has the human's answer — the same phase's own block, not a
  prior one. The quality: lines are written by scripts/quality-evidence.sh
  when the session updates Sparkle's files, never by hand; the phase gate fills process-integrity's from the
  commit guard's exit code, in the same commit as phase_gate.
  APPEND-ONLY beyond that — never edit a prior phase's block. Every field
  traces to a process that ran (the verifier, the standards agent, the
  adversarial verifier, the human phase gate) — grounded evidence, not a
  self-report. /sparkle:close reads this back to assemble the trust package that
  makes the human merge decision cheap. Absent until the
  first phase is built.
  Contract: ${CLAUDE_PLUGIN_ROOT}/context/build-steps/update-sparkle-files.md § The Trust Ledger block.
-->

```yaml
- phase: [N]
  verifier: {tests: [p]/[t], build: pass, lint: pass, spec: n/a, preexisting_failures: 0}   # spec: pass | pass-with-warnings | n/a (no universe_path)
  runner_summary: "[the test runner's own last line, verbatim]"
  standards: {rule_violations_fixed: 0, deferred_upgrades: 0, llm_surface: no}   # lens values: read from the kept standards report
  adversarial:
    mutation: "[killed]/[total] killed on phase diff"   # or "n/a — <reason>"
    survivors: []                                        # [file:line — what no test asserts]
    adversarial_tests_kept: 0
    adversarial_tests_discarded: 0
    defects_found: 0
    guard: pass
  deliberately_not_tested: []
  quality:   # dimension | mode | checker | measured | threshold | result
    - regression-safety | enforce | agents/build-verifier-agent.md | [failures] | 0 | pass
    - process-integrity | enforce | scripts/commit-guard.sh | - | yes | pending
  quality_off_by_default: [N]
  phase_gate: {verdict: pending}   # filled by commands/build.md § The phase gate once the human answers
                                    # → {verdict: approved|changes-requested, by: human, at: [ISO-8601 UTC][, note: "..."]}
```
