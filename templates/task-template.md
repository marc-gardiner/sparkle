---
slug: [kebab-slug]
feature: [feat-slug]          # the feature whose Scout graph lists this task
status: INITIALIZED
---

# [slug]: [Task Title]

<!-- Route is Scout's: fast or full, copied from this task's entry in the feature's
     graph (taxonomy://SCOUT_TASK_FIELDS, context/scout.md). -->
**Route**: [fast | full]
<!-- Status is COARSE and binary: INITIALIZED until /sparkle:ship flips it to
     COMPLETE. It is NOT the item's position — that is a node id in the
     ## Workflow Provenance ledger below. Do not reintroduce intermediate
     tokens here; ROADMAP.md Phase 7 deleted them for being a second, driftable
     copy of what the ledger already says. -->
**Status**: INITIALIZED
**Roadmap**: [feat-slug or N/A]
**Branch**: [task/<slug> or feature/<slug>]
**Worktree**: [worktree path or N/A]

## Task Description

[Full task description and context]

## Specification

<!-- Section and sub-header names are a closed set, and so are AC prefixes and
     Priority values: ${CLAUDE_PLUGIN_ROOT}/context/canonical-taxonomy.md. The
     gate is scripts/taxonomy-lint.sh, which reads that file — it is not a
     style preference, it blocks /sparkle:build. Keep the two blocks below that
     do NOT apply to this task's Work Item Type deleted, not emptied: an
     End-User feature has Invocation Method + Success Criteria, an
     NFR Infrastructure one has Verification Method instead. -->

**Work Item Type**: [End-User Feature | NFR Infrastructure]
**Creative Phase Required**: [Yes - Type | No]

### Invocation Method
- **Location**: [exact page/screen/component]
- **Element**: [exact button/link/command]
- **Visibility**: [always visible | conditional]
- **Navigation**: [steps from entry to feature]

### Success Criteria
- **User sees**: [exact message/screen/feedback]
- **User can verify at**: [exact location]
- **Data persisted**: [what and where]
- **Observable within**: [timeframe]

### Verification Method
<!-- NFR Infrastructure only. All four fields are required — taxonomy-lint.sh
     T-005 fails the task file if any is missing. -->
- **Test method**: [exact command/tool]
- **Success metrics**: [specific thresholds]
- **Observable at**: [dashboard/log location]
- **Verification frequency**: [one-time | continuous | on-deploy]

### Acceptance Criteria

<!-- One `#### AC-<TYPE>-<n>:` block each, with a Priority and a Given/When/Then
     body. The block form is load-bearing: T-003 and T-004 have nothing to check
     in a one-line list item. AC-ENTRY and AC-HAPPY are End-User only (T-008). -->

#### AC-ENTRY-1: [user can find the feature]
**Priority**: MUST
**Given** [starting state]
**When** [user navigates to the feature]
**Then** [they see the entry point at the specified location]

#### AC-HAPPY-1: [user completes primary journey]
**Priority**: MUST
**Given** [user at entry point]
**When** [they complete the primary journey]
**Then** [they see the success indicator and data is persisted]

#### AC-ERROR-1: [error handling]
**Priority**: MUST
**Given** [user in journey]
**When** [error condition]
**Then** [user sees the error and can recover]

## Test Strategy

### Approach
- **Emphasis**: [unit | integration | E2E | balanced — override standards.md default if needed]
- **Target test count**: [N total across all phases — justify if >20]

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
  its explicit path AND extension, resolved from standards.md → Code
  Organization Patterns / architecture.md → Source extensions. This removes the
  extension from being an ad-hoc build-time guess. Use "extend" for files modified.
-->
- [ ] [e.g., `frontend/src/hooks/useFeedbackSubmitMutation.ts` — submit mutation hook]
- [ ] [e.g., `frontend/src/components/FeedbackWidget.tsx` — widget]

### Phases
- [ ] Phase 1: [phase name]
- [ ] Phase 2: [phase name]

## Creative Phases

<!-- Type is a closed set — taxonomy://CREATIVE_PHASE_TYPE. It selects which agent
     /sparkle:design dispatches, so a token outside the set is a routing failure,
     not a naming preference. -->

- [ ] [Architecture | User Journey | UI/UX | Algorithm] design → pending

---

## Workflow Provenance

<!--
  The item's committed path through the workflow graph, and the path it actually
  took. Contract: ${CLAUDE_PLUGIN_ROOT}/context/workflow-graph.md.

  `itineraries` is written once at the plan-approval gate and only ever changed
  by a recorded amend/replan/restart. `provenance` is APPEND-ONLY: one entry per
  node entered, `entered` when you start it, `completed` + `next` when you finish.

  Before entering a node, check that it is permitted — this is the gate, and it
  fails closed:
    scripts/provenance-validator.sh .sparkle/tasks/<slug>.md --can-enter <node-id>

  An entry with `entered` and no `completed` is an interruption, not an error.
  That is the resumption signal, and it is why nothing here needs a "can resume"
  flag. Do not hand-edit to tidy it: this block is the evidence the run was legal.
-->

```yaml
itineraries:
  - version: 1
    status: active
    confirmed_by: [who approved the plan]
    confirmed_at: [ISO-8601 UTC]
    # Add spec.design if a creative phase was flagged, and verify.e2e-gate if
    # this repo has E2E configured and the task ships an end-user journey. Those
    # are the optional nodes — including one you do not visit fails the run just
    # as surely as visiting one you did not list.
    nodes: [spec.intake, spec.route-fork, spec.plan, spec.plan-gate, spec.design-fork, build.phase-each, build.build, build.phase-gate, verify.verify-gate, verify.e2e-fork, learn.reflect, learn.rules-extract, land.archive, land.pr, land.worktree-clean, land.done-end]
    budgets:
      build.phase-each: [phase count from the Implementation Roadmap]
provenance:
  - node: spec.intake
    entered: [ISO-8601 UTC]
    completed: [ISO-8601 UTC]
    input: {class: state, result: created}
    next: spec.route-fork
```

---

## Trust Ledger

<!--
  One block per build phase. /sparkle:build's orchestrator agent writes every
  field except phase_gate at Step 10 and commits it with the phase; phase_gate
  starts `pending` because the orchestrator never talks to a human
  (agents/build-orchestrator-agent.md § Execution Model). The dispatcher
  (commands/build.md Step 5) fills phase_gate in a small follow-up commit once
  it has the human's answer — the same phase's own block, not a prior one.
  APPEND-ONLY beyond that — never edit a prior phase's block. Every field
  traces to a process that ran (the verifier, the standards agent, the
  adversarial verifier, the human phase gate) — grounded evidence, not a
  self-report. /sparkle:ship reads this back to assemble the trust package that
  makes the human merge decision cheap (ROADMAP.md Phase 62). Absent until the
  first phase is built.
  Contract: ${CLAUDE_PLUGIN_ROOT}/agents/build-orchestrator-agent.md § Trust Ledger.
-->

```yaml
- phase: [N]
  verifier: {tests: [p]/[t], build: pass, lint: pass, spec: n/a, preexisting_failures: 0}   # spec: pass | pass-with-warnings | n/a (no universe_path)
  standards: {rule_violations_fixed: 0, security: pass, deferred_upgrades: 0}
  adversarial:
    mutation: "[killed]/[total] killed on phase diff"   # or "n/a — <reason>"
    survivors: []                                        # [file:line — what no test asserts]
    adversarial_tests_kept: 0
    adversarial_tests_discarded: 0
    defects_found: 0
  deliberately_not_tested: []
  phase_gate: {verdict: pending}   # filled by commands/build.md Step 5 once the human answers
                                    # → {verdict: approved|changes-requested, by: human, at: [ISO-8601 UTC][, note: "..."]}
```
