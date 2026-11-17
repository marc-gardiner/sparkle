# Acceptance Criteria Requirements

## Purpose

This document defines how acceptance criteria must be specified and verified to ensure features actually work for users, not just pass tests.

## The Problem We're Solving

Features can pass all technical checks (unit tests, integration tests, build, lint) but still fail to deliver value to users because:
- Tests verify isolated components, not complete user journeys
- UI components exist but aren't wired to real data
- Backend APIs work but UI doesn't call them
- Features work but users can't find or navigate to them
- Async operations complete but users aren't notified

## Solution: Required Acceptance Criteria

Every feature with a spec has explicit acceptance criteria defined in the user journey document. Without them, nobody can tell when the feature is complete. These criteria become test cases that must pass before the feature is considered complete.

---

## Acceptance Criteria Format

Use the **Given/When/Then** format for each criterion:

```markdown
## Acceptance Criteria

### AC-1: [Short descriptive name]
**Priority**: MUST | SHOULD | COULD

**Given** [precondition - the starting state]
**When** [action - what the user does]
**Then** [outcome - what the user should see/experience]

**Verification**:
- [ ] Unit test covers this scenario
- [ ] Integration test covers this scenario
- [ ] E2E test covers this scenario (if UI involved)
```

---

## Required Acceptance Criteria Categories

> **Closed-set rule (ENFORCEMENT):** The canonical set of AC prefixes is defined in
> `context/canonical-taxonomy.md` (anchor: `taxonomy://AC_PREFIX`) and is **CLOSED**.
> The Spec Writer Agent emits only AC prefixes from this set, because the linter rejects any other.
> New categories require amending `canonical-taxonomy.md` § Project Extension Block first —
> they must never be invented directly in a task file. Enforcement is
> `scripts/taxonomy-lint.sh` rule `ac-prefix`, which reads that block at run time.
>
> See `taxonomy://AC_PREFIX` for the complete allow-list, forbidden patterns, and
> canonical mapping table.

Every user-facing feature includes acceptance criteria in these categories:

### 1. Entry Point Discovery
```markdown
### AC-ENTRY-1: User can find the feature
**Priority**: MUST

**Given** a logged-in user on the main dashboard
**When** they look for [feature name]
**Then** they see a clearly labeled entry point (button/link/menu item)

**Verification**:
- [ ] Entry point exists in expected location
- [ ] Entry point has correct label/icon
- [ ] Entry point is visible (not hidden by permissions/state)
```

### 2. Happy Path Completion
```markdown
### AC-HAPPY-1: User completes the primary journey
**Priority**: MUST

**Given** a user at the feature entry point
**When** they complete steps: [list exact steps]
  1. [Step 1 - specific action]
  2. [Step 2 - specific action]
  3. [Step N - specific action]
**Then** they see [specific success state]
  - [Exact message/screen they should see]
  - [Data should be persisted/visible where]

**Verification**:
- [ ] E2E test walks through all steps
- [ ] Success state is clearly communicated
- [ ] Data is actually saved/processed
```

### 3. Error Recovery
```markdown
### AC-ERROR-1: User recovers from [error type]
**Priority**: MUST

**Given** a user in the middle of the journey
**When** [error condition occurs]
**Then**
  - User sees [specific error message]
  - User can [specific recovery action]
  - User's progress is [preserved/lost - be explicit]

**Verification**:
- [ ] Error state is testable
- [ ] Recovery path works
- [ ] User data is handled correctly
```

### 4. Async Completion (if applicable)
```markdown
### AC-ASYNC-1: User knows when async operation completes
**Priority**: MUST

**Given** a user who initiated [async operation]
**When** the operation completes
**Then**
  - User receives notification via [specific method]
  - User can find results at [specific location]
  - User can take next action: [what they can do next]

**Verification**:
- [ ] Notification is actually sent/shown
- [ ] Results are accessible
- [ ] Next actions are available
```

### 5. Navigation & State Persistence
```markdown
### AC-NAV-1: User can navigate away and return
**Priority**: SHOULD

**Given** a user in the middle of [feature]
**When** they navigate to another page and return
**Then**
  - Their progress is [preserved/reset - be explicit]
  - They can continue from [specific point]

**Verification**:
- [ ] State persistence works as specified
- [ ] Return navigation works
```

---

## Acceptance Criteria in Workflow

### During /sparkle:spec (Spec Writer Agent)

The **Spec Writer Agent** produces initial acceptance criteria as part of the feature specification:
1. Generates ACs from the canonical `taxonomy://AC_PREFIX` allow-list only (see `canonical-taxonomy.md`)
2. Human reviews and approves or adjusts the criteria
3. The plan maps each AC to specific implementation tasks and identifies which tests will verify each AC

### During /sparkle:spec's options stage (User Journey Phase — if flagged)

When design exploration is needed, the options stage's user-journey lens (`context/spec/design-lenses/user-journey.md`):
1. Refines and expands acceptance criteria from the Spec Writer's draft
2. Adds criteria for design decisions that were flagged as LOW confidence
3. Produces the full set of acceptance criteria with verification checklists

### During /sparkle:build (Build Phase)

**The TDD Agent**:
1. Load the user journey document
2. Create tests for EVERY acceptance criterion, except a quality dimension's criterion whose
   `**Verified by**` names another checker or says `n/a — <reason>` (`canonical-taxonomy.md`
   § `taxonomy://AC_PREFIX`): that checker covers it
3. Include E2E tests for UI-based criteria

**The Standards Agent**:
1. Verify implementation matches acceptance criteria
2. Confirm entry points exist and are discoverable
3. Verify navigation and state management work

**The E2E verification step**:
1. Execute each acceptance criterion as a test
2. Verify user can complete the happy path
3. Verify error recovery works
4. Verify async completion is visible

---

## Example: Newsletter Subscription Feature

### AC-ENTRY-1: User can find subscription form
**Priority**: MUST

**Given** a logged-in user on any page
**When** they look for newsletter subscription
**Then** they see "Subscribe to Newsletter" button in the header

**Verification**:
- [ ] Button exists in header component
- [ ] Button is visible when logged in
- [ ] Button text is "Subscribe to Newsletter"

### AC-HAPPY-1: User successfully subscribes
**Priority**: MUST

**Given** a user who clicked "Subscribe to Newsletter"
**When** they:
  1. Enter their email in the subscription form
  2. Select frequency preference (daily/weekly)
  3. Click "Subscribe" button
**Then**:
  - They see "You're subscribed!" confirmation message
  - They receive confirmation email within 1 minute
  - Their subscription appears in "My Settings > Notifications"

**Verification**:
- [ ] E2E test completes full subscription flow
- [ ] Confirmation message appears
- [ ] Email is actually sent (check in test)
- [ ] Subscription visible in settings

### AC-ERROR-1: User sees error for invalid email
**Priority**: MUST

**Given** a user on the subscription form
**When** they enter an invalid email and click Subscribe
**Then**:
  - They see "Please enter a valid email address" error
  - The form does not submit
  - They can correct and retry

**Verification**:
- [ ] Validation error appears
- [ ] Form submission is blocked
- [ ] Retry works after correction

### AC-ASYNC-1: User knows subscription is active
**Priority**: MUST

**Given** a user who just subscribed
**When** they navigate to "My Settings > Notifications"
**Then**:
  - They see their subscription listed
  - They see status: "Active"
  - They can modify or unsubscribe

**Verification**:
- [ ] Settings page shows subscription
- [ ] Status is correct
- [ ] Modify/unsubscribe actions work

---

## Failure Modes This Prevents

| Without AC | With AC |
|------------|---------|
| Button exists but not wired | AC-ENTRY verifies button works |
| Form submits but data lost | AC-HAPPY verifies data persists |
| Error handling code exists but unreachable | AC-ERROR verifies errors are shown |
| Async completes but user doesn't know | AC-ASYNC verifies notification |
| Feature works but unfindable | AC-ENTRY verifies discoverability |
| **Backend service exists but not used** | AC-HAPPY verifies REAL output |
| **Infrastructure built but not integrated** | AC-HAPPY verifies end-to-end data flow |

---

## Verify Real Output, Not Just "Code Runs"

**Common Mistake**: Writing acceptance criteria that pass even when integrations are broken.

### Example: AI-Powered Content Synthesis

**BAD Acceptance Criteria (would miss broken integration):**
```markdown
### AC-HAPPY-1: Synthesis job completes
**Given** content is submitted
**When** synthesis job runs
**Then** job completes without error

❌ PROBLEM: This passes even if LLM isn't wired up!
   The job could return stub data and this AC would pass.
```

**GOOD Acceptance Criteria (catches broken integration):**
```markdown
### AC-HAPPY-1: User gets REAL AI-generated insights
**Given** raw content "Climate change impacts on agriculture in 2024..."
**When** synthesis job completes
**Then**:
  - Summary contains relevant keywords from input (not generic placeholder)
  - Categorization reflects actual content topic (e.g., "Environment", "Agriculture")
  - Relevance score is calculated (not null/zero/default)
  - Output varies based on input (different content = different summary)

**Test approach**:
  - Submit REAL content, verify output is SPECIFIC to that content
  - Submit DIFFERENT content, verify output CHANGES
  - If output is same regardless of input = integration broken
```

### The "Stub Detection" Pattern

When testing backend integrations, always verify:

1. **Output is specific to input** - not generic/placeholder
2. **Output changes with different input** - not hardcoded
3. **Output contains expected data** - not null/empty/default
4. **Integration is actually called** - mock/spy verification in tests

```typescript
// Example E2E test that catches "not wired up" bug
it('AC-HAPPY-1: Synthesis produces REAL AI insights', async () => {
  // Submit specific content
  const result = await synthesizeContent({
    content: 'Renewable energy adoption increased 40% in Europe during 2024...'
  });

  // Verify output is REAL, not stub
  expect(result.summary).toContain('renewable'); // Specific to input
  expect(result.summary).not.toBe('Content summary placeholder'); // Not stub
  expect(result.categories).toContain('Energy'); // Actual categorization
  expect(result.relevanceScore).toBeGreaterThan(0); // Actually calculated

  // Submit DIFFERENT content, verify output CHANGES
  const result2 = await synthesizeContent({
    content: 'New JavaScript framework released with improved performance...'
  });

  expect(result2.summary).not.toEqual(result.summary); // Output varies
  expect(result2.categories).toContain('Technology'); // Different category
});
```

### Backend Integration Acceptance Criteria Template

For features involving backend services/workers/AI:

```markdown
### AC-INTEGRATION-1: [Service] produces real output
**Priority**: MUST

**Given** [specific input data]
**When** [service/worker/job] processes it
**Then**:
  - Output contains data derived from input (not placeholder)
  - Output changes when input changes (not hardcoded)
  - All expected fields are populated (not null/default)
  - Processing time is reasonable (service actually ran)

**Anti-patterns to detect**:
  - [ ] Output is same regardless of input
  - [ ] Output contains "TODO", "placeholder", "stub"
  - [ ] Critical fields are null/empty/zero
  - [ ] Processing completes instantly (nothing actually ran)
```

---

## Integration with Sparkle

Acceptance criteria are initially generated in: `.sparkle/tasks/<slug>.md` (Specification section, by Spec Writer Agent)

If the design step runs, expanded criteria live in: `.sparkle/design/<slug>-{feature}-user-journey.md`

They are tracked in: `.sparkle/tasks/<slug>.md` (linked to implementation tasks)

They are verified in: the task file's `## Trust Ledger` on the task branch (each phase's verifier, standards and adversarial results, and the human's phase approval; `git log` on the branch is the timeline)