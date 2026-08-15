---
slug: [kebab-slug]
feature: [feat-slug or omit]   # roadmap feature link
status: INITIALIZED
---

# [slug]: [Task Title]

**Complexity**: Level [1-4]
**Status**: INITIALIZED
**Roadmap**: [feat-slug or N/A]
**Branch**: [task/<slug> or feature/<slug>]
**Worktree**: [worktree path or N/A]

## Task Description

[Full task description and context]

## User Journey Definition

**Feature Type**: [End-User Feature | NFR/Infrastructure]
**Creative Phase Required**: [Yes - Type | No]

### Invocation Method (End-User Features)
- **Location**: [exact page/screen/component]
- **Element**: [exact button/link/command]
- **Visibility**: [always visible | conditional]
- **Navigation**: [steps from entry to feature]

### Success Criteria (End-User Features)
- **User sees**: [exact message/screen/feedback]
- **User can verify at**: [exact location]
- **Data persisted**: [what and where]
- **Observable within**: [timeframe]

### NFR Verification (Infrastructure Features)
- **Test method**: [exact command/tool]
- **Success metrics**: [specific thresholds]
- **Observable at**: [dashboard/log location]

### Acceptance Criteria
- AC-ENTRY-1: [user can find the feature]
- AC-HAPPY-1: [user completes primary journey]
- AC-ERROR-1: [error handling]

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
    nodes: [shape.intake, shape.complexity-fork, shape.plan, shape.plan-gate, shape.creative-fork, make.phase-each, make.build, make.phase-gate, prove.verify-gate, prove.uat-fork, learn.reflect, learn.rules-extract, land.archive, land.pr, land.worktree-clean, land.done-end]
    budgets:
      make.phase-each: [phase count from the Implementation Roadmap]
provenance:
  - node: shape.intake
    entered: [ISO-8601 UTC]
    completed: [ISO-8601 UTC]
    input: {class: state, result: created}
    next: shape.complexity-fork
```

---

## Execution State

<!--
  SUPERSEDED — the ledger above is the truth source for position.

  Read position from `## Workflow Provenance`, never from here: it is a node id,
  which carries lane, purpose, and place in one value and cannot drift, because
  the validator rejects an id that is not a node. The fields below are a legacy
  mirror kept only because ~11 commands and agents still write them by string
  match. ROADMAP.md Phase 7 deletes them along with the rest of the restated
  prologue prose; do not add new readers, and do not reconcile the two by hand
  if they disagree — the ledger wins.
-->

**Build Status**: IDLE
**Last Completed**: N/A
**Can Resume**: NO

### Active Sub-Agents
(none)

### Completed Steps
(none)
