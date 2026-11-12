# User journey design — a lens of the options stage

`context/spec/design-options.md` loads this file when a task has an open **User Journey**
decision. The shared rules (what to read first, the file name, 2-4 real options, the decision
marker) are in that file; this one holds what is specific to journeys.

Output: `.sparkle/design/<slug>-<feature>-user-journey.md`

A feature with no designed journey is incomplete: code that does not connect users to value is
wasted. This lens designs how users (or other systems) go from an entry point to success across
the UI, the system boundaries and the interaction modes, so the result is consistent, low in
friction and easy to follow. When a task has a user-facing flow, run this lens first, since the
other decisions have to support it.

## Read first

Beyond what `design-options.md` has you read, take the profile's Personas (goals, pain points,
proficiency), Purpose (domain terms), Principles, Architecture and Stack sections, and
`.sparkle/quality.md` (the performance users will notice, the accessibility level). The profile
does not record existing journeys: read the code and the project's own docs for the journeys this
one must join, the UI component library, the journey patterns in use (wizards, forms,
dashboards), state management and error-handling conventions.

## Concepts

**Journey types.**

- Synchronous: the user waits. Form submits with immediate feedback, live search, configuration
  wizards, checkout.
- Asynchronous: work continues in the background. Imports and exports, multi-step approvals,
  scheduled operations, cross-system workflows.
- Hybrid: start synchronous and carry on asynchronously (upload, then processing), or async with
  a synchronous checkpoint (a background job, then user approval, then on).

**Orchestration patterns.**

| Pattern | Use when | Characteristics |
|---------|----------|-----------------|
| Single Screen | Simple, focused task | All inputs visible, immediate feedback |
| Wizard/Stepper | Complex, multi-step, with dependencies | Linear progress, clear progress indicator |
| Progressive Disclosure | Advanced options exist | Start simple, reveal on demand |
| Dashboard + Detail | Browse, then act | Overview, drill down, action |
| Inline Editing | Quick changes | Edit in place, little context switch |
| Modal/Dialog | A focused decision or confirmation | Blocks the parent, clear way out |
| Command Palette | Power users, keyboard-first | Quick access, discoverable shortcuts |
| Notification + Action | Async completion or alerts | Non-blocking, actionable |

**Journeys that span systems.** For each step: which system owns it (frontend, API, background
worker, external service), where state lives (client, session, database, queue), what happens when
it fails at each boundary, how progress is shown across boundaries, and what the source of truth
for journey state is.

## Method

1. **Context.** Users: primary and secondary, proficiency, device or context (desktop, mobile,
   API, CLI), their mental model of the task. Task: what triggers it (user action, system event,
   schedule), the happy path, the decisions users make, what they need to know at each step, what
   success looks like to them. System: the systems involved, the latency of each step, the async
   boundaries, the patterns to join.
2. **States.** Model the journey as a state machine: `[Entry] -> [State 1] -> [Decision] ->
   [Branch A] / [Branch B] -> [Success]`. For each state: its action-oriented name, the system
   responsible, what the user sees and can do, what moves it on, the data it needs.
3. **Interaction patterns.** Entry (how users find it, always visible or revealed in context, the
   effort to start). Core (which orchestration pattern, how progress shows, how errors appear and
   recover, what confirms an action). Completion (how the user knows it worked, the next
   actions, partial success).
4. **Failure modes.** For validation errors, timeouts, system errors and partial failures: what
   the user sees and how they recover (retry, alternative, support, resume, roll back).
5. **Async patterns, where they apply.** How the operation starts and what feedback is immediate;
   how progress is shown (polling, websocket, email, notification); how the user learns it is
   done and whether they can miss that; how they get the result and whether a record persists.
6. **Options.** 2-4 distinct approaches. For each: orchestration, entry point, key interactions,
   async handling, pros, cons, who it suits, where users may struggle.
7. **Evaluate and decide.** Discoverability, learnability, efficiency (fewest steps to value for
   repeat users), error prevention, error recovery, feedback, consistency with existing
   patterns, accessibility, delight.

## Output template

```markdown
# User Journey Design: [Feature Name]

**Created**: [Date]
**Status**: DECIDED
**Decision Type**: User Journey

## Journey Overview

**Feature**: [What this feature does]
**Primary Persona**: [Who uses it most]
**Journey Type**: [Synchronous / Asynchronous / Hybrid]
**Orchestration Pattern**: [Chosen pattern]

### Success Statement
> [One sentence: User does X, sees Y, achieves Z]

## Persona Context

### Primary User
- **Who**: [Persona name from the profile's Personas]
- **Goal**: [What they are trying to achieve]
- **Context**: [When and where they use this]
- **Proficiency**: [Technical level, familiarity]

### Secondary Users (if applicable)
- **Who**: [Persona]
- **Different needs**: [How their journey differs]

## Journey Map

### Entry Points
| Entry | Context | User Intent |
|-------|---------|-------------|
| [Button, link or URL] | [Where in the app] | [What the user expects] |

### State Diagram
```
[Entry: User clicks "Create Report"]
    │
    ▼
[Configure: Select report parameters]
    │
    ├──[Cancel] → [Exit: Return to dashboard]
    │
    ▼
[Generate: Async processing]
    │
    ├──[Error] → [Retry: Show error, offer retry]
    │
    ▼
[Complete: Report ready notification]
    │
    ▼
[Success: View or download report]
```

### Step-by-Step Journey

#### Step 1: [State Name]
- **System**: [Which component or service]
- **User Sees**: [UI description]
- **User Actions**: [Available interactions]
- **Feedback**: [What confirms the action]
- **Transitions**: [What moves to the next step]
- **Data Flow**: [What data is captured or shown]

#### Step N: Success
- **User Sees**: [Success confirmation]
- **Value Delivered**: [What the user can now do]
- **Next Actions**: [Logical follow-ups offered]

## Async Handling (if applicable)

### Operation Lifecycle
| Phase | Duration | User Experience |
|-------|----------|-----------------|
| Initiation | Immediate | [Confirmation, estimated time] |
| Processing | [Expected time] | [Progress indicator, can navigate away] |
| Completion | N/A | [Notification method, where to find results] |

### Progress Communication
- **Method**: [Polling / WebSocket / Push / Email]
- **Frequency**: [How often updates show]
- **Persistence**: [Can the user see a history of operations?]

## Distributed System Flow

### System Boundaries
```
[Frontend] ──HTTP──▶ [API Gateway] ──Queue──▶ [Worker]
     │                    │                       │
     │◀── WebSocket ──────│                       │
     │                    │◀──── Callback ────────│
```

### Responsibility Matrix
| Step | Owner | State Storage | Failure Handling |
|------|-------|---------------|------------------|
| [Step 1] | Frontend | Local state | Validation errors inline |
| [Step 2] | API | Database | Return error, allow retry |
| [Step 3] | Worker | Job queue | Retry with backoff, dead-letter queue |

## Error Handling

### Error States
| Error Type | When | User Sees | Recovery |
|------------|------|-----------|----------|
| Validation | Before submit | Inline field errors | Fix and retry |
| Network | API call fails | Toast and retry button | Auto-retry, manual option |
| Business | Rule violation | Explanation | Guidance to fix |
| System | Unexpected error | Friendly error page | Support contact, retry later |

### Partial Failure
- **Scenario**: [What can partially fail]
- **User Experience**: [What they see]
- **Recovery**: [How to complete or roll back]

## Options Explored

### Option 1: [Name]
- **Orchestration**: [Pattern]
- **Flow Summary**: [Brief description]
- **Wireframe**:
  ```
  ┌─────────────────────────────────┐
  │  [Header]                       │
  ├─────────────────────────────────┤
  │  Step 1 of 3: [Title]           │
  │  ┌─────────────────────────┐    │
  │  │  [Input fields]         │    │
  │  └─────────────────────────┘    │
  │           [Back] [Next]         │
  └─────────────────────────────────┘
  ```
- **Pros**: [List]
- **Cons**: [List]

### Option 2: [Name]
[Same structure]

## Evaluation Matrix

| Criterion | Option 1 | Option 2 | Option 3 |
|-----------|----------|----------|----------|
| Discoverability | [H/M/L] | [H/M/L] | [H/M/L] |
| Learnability | | | |
| Efficiency | | | |
| Error Prevention | | | |
| Error Recovery | | | |
| Consistency | | | |
| Accessibility | | | |

## Decision

**Chosen**: Option [N] - [Name]

### Rationale
[Why this journey best serves users and fits the system]

### Trade-offs Accepted
- [Trade-off]: [Why acceptable, or the mitigation]

## Implementation Guidelines

### Frontend Requirements
1. [Component or page needed]
2. [State management approach]

### Backend Requirements
1. [API endpoints needed]
2. [Async job handling]
3. [State persistence]

### Integration Points
| System | Interface | Data Exchanged |
|--------|-----------|----------------|
| [System] | [API or event] | [What flows] |

## Acceptance Criteria

These criteria become test cases, and the feature is not complete until every `MUST` criterion
passes. Full requirements: `${CLAUDE_PLUGIN_ROOT}/context/acceptance-criteria-requirements.md`.

### AC-ENTRY-1: User can find the feature
**Priority**: MUST

**Given** [starting context: where the user is]
**When** [how the user looks for the feature]
**Then** [what they see: location, label, visibility]

**Verification**:
- [ ] E2E: Entry point exists and is clickable
- [ ] E2E: Entry point has the correct label or icon
- [ ] E2E: Entry point is visible (not hidden by state or permissions)

### AC-HAPPY-1: User completes the primary journey
**Priority**: MUST

**Given** [starting state]
**When** the user performs these exact steps:
  1. [Specific action with specific input]
  2. [Specific action]
  3. [Final action]
**Then**:
  - User sees: [exact success message or screen]
  - Data is: [where it is saved, in what state]
  - User can: [next available actions]

**Verification**:
- [ ] E2E: Complete flow from entry to success
- [ ] Integration: Data persisted correctly
- [ ] E2E: Success state displayed

### AC-ERROR-1: User recovers from a validation error
**Priority**: MUST

**Given** [user in the middle of the journey]
**When** [specific invalid input or action]
**Then**:
  - User sees: [exact error message]
  - User can: [specific recovery action]
  - Progress is: [preserved or lost]

**Verification**:
- [ ] E2E: Error message displays
- [ ] E2E: Recovery action works
- [ ] E2E: Progress handled correctly

### AC-ERROR-2: User recovers from a system error
**Priority**: MUST

**Given** [user in the middle of the journey]
**When** [a system error: network, server]
**Then**:
  - User sees: [friendly message, not technical]
  - User can: [retry, cancel or contact support]
  - Data is: [not corrupted or lost]

**Verification**:
- [ ] E2E: Error handling with a mocked failure
- [ ] E2E: Retry works

### AC-ASYNC-1: User knows when an async operation completes (if applicable)
**Priority**: MUST (when the feature has async operations)

**Given** the user started [async operation]
**When** it completes [successfully or with an error]
**Then**:
  - User is notified by: [toast, email, push]
  - User finds results at: [specific place in the UI]
  - User can: [next logical action]

**Verification**:
- [ ] E2E: Notification appears or is sent
- [ ] E2E: Results are at the stated place
- [ ] E2E: Next actions are available

### AC-NAV-1: User can navigate away and return (if multi-step)
**Priority**: SHOULD

**Given** the user is partway through the journey
**When** they navigate away and come back
**Then**:
  - Progress is: [preserved at step X, or reset]
  - User sees: [what they return to]

**Verification**:
- [ ] E2E: Navigate away and back
- [ ] E2E: State preserved or reset as stated

### AC-INTEGRATION-1: Backend service produces real output (if applicable)
**Priority**: MUST (for backend processing, AI or workers)

**Given** [specific input data, concrete not generic]
**When** [the backend service, worker or AI] processes it
**Then**:
  - Output contains data derived from the input (not a placeholder)
  - Output changes when the input changes (not hardcoded)
  - Every expected field is filled (not null or default)

**Anti-stub verification**:
  - [ ] Submit real input, check the output is specific to it
  - [ ] Submit different input, check the output changes
  - [ ] Check there is no placeholder text ("TODO", "sample", "test")

### Additional Acceptance Criteria
[Feature-specific criteria in the same format]

---

## Test Scenarios (derived from the acceptance criteria)

The TDD agent writes a test for each.

### Happy Path Tests
1. AC-ENTRY-1: entry point exists and works
2. AC-HAPPY-1: complete journey from entry to success
3. AC-ASYNC-1: async completion notification (if applicable)

### Error Scenario Tests
1. AC-ERROR-1: validation error handling
2. AC-ERROR-2: system error handling

### Edge Case Tests
1. AC-NAV-1: navigation and state persistence

## Accessibility Checklist

- [ ] Keyboard navigation through the whole journey
- [ ] Screen reader announces state changes
- [ ] Focus management on transitions
- [ ] Error messages tied to their inputs
- [ ] Loading states announced
- [ ] No time limit without a way to extend it

## Analytics & Observability

### Key Metrics
| Metric | Purpose | Target |
|--------|---------|--------|
| Journey completion rate | Success | > [X]% |
| Time to completion | Efficiency | < [X] seconds |
| Drop-off by step | Find friction | Minimize |
| Error rate by type | Quality | < [X]% |

### Instrumentation Points
- [Event]: [When it fires, what data]

## Validation Checklist

- [ ] Journey delivers the stated value
- [ ] Every persona can complete it
- [ ] Errors are recoverable
- [ ] Async states are clear
- [ ] Consistent with existing patterns
- [ ] Accessible per requirements
- [ ] Testable with the defined scenarios

## Next Steps

1. [Step]
```

## Notes

- The journey exists to deliver value; each step should move toward it.
- Match how users think, not how the system is built.
- Every step has a recovery path.
- Familiar patterns lower the cognitive load.
- Async journeys lose the user's context, so say more about status than feels necessary.
- Walk every path before the human approves.
- Everyone should be able to complete the journey.
