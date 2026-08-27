# Journey: [Journey Title]

**Journey ID**: [journey-id]  <!-- kebab-case, matches this file's name: .sparkle/e2e-journeys/<journey-id>.md -->
**Feature**: [feat-slug or N/A — links this journey to a roadmap feature]
**Author**: [who declared this journey worth walking]

Hand-authored, reusable, cross-task. Use this template when a journey through
the product is worth walking on every UAT run — not tied to one task's
lifetime. For a journey scoped to a single task's build, `/sparkle:creative`
generates one under `.sparkle/creative/<slug>-*-user-journey.md` instead; this
template is not that.

---

## Primary Actor

**Role**: [persona role, matching a role in `product.md` Key Personas]

The persona `/sparkle:verify uat` resolves for the `happy` and (unless overridden
below) `mobile` sections.

---

## Test Accounts Used

Maps each persona role this journey exercises to a resolvable test account.
`/sparkle:verify uat` checks this table before falling back to `uat-config.md`'s
persona map — fill it in only for roles specific to this journey; leave a row
out to fall back to the project-wide default.

| Role | Test Account (email) |
|------|-----------------------|
| [role] | [test-account email] |

---

## Happy Path

The single serial scenario a real user of this role would follow start to
finish.

### Steps

1. [action] → [expected result]
2. [action] → [expected result]
3. ...

### Verify

- [ ] [observable, checkable outcome]
- [ ] ...

### Cleanup

[Data teardown this section requires before another walker or run can reuse
the environment — e.g., "archive the workshop created in Step 2", "delete the
seeded user". Leave "None" if nothing needs teardown.]

---

## Mobile

[Mobile-specific concern this journey needs covered — a layout, gesture, or
viewport-dependent behavior the happy path doesn't exercise. Delete this
section if the journey has no mobile-specific behavior to test; `/sparkle:verify uat`
skips dispatching a mobile walker when it's absent.]

**Actor**: [role, if different from Primary Actor above]

### Steps

1. [action] → [expected result]

### Verify

- [ ] [observable, checkable outcome]

### Cleanup

[teardown, or "None"]

---

## Negative / Access-Denied Paths

One entry per role that should be denied, or see a restricted view of, this
journey. `/sparkle:verify uat` dispatches one walker per entry.

### [role] sees [restriction]

**Actor**: [role]

**Steps**:
1. [action] → [expected denial/restriction]

**Verify**:
- [ ] [the specific denial surfaced — error message, redirect, hidden control]

**Cleanup**: [teardown, or "None"]

<!-- Repeat "### [role] sees [restriction]" for each negative path. -->

---

## Error Scenarios

One entry per failure mode worth walking deliberately (network failure,
validation error, conflict/race condition). `/sparkle:verify uat` dispatches one
walker per entry.

### [error condition]

**Actor**: [role — often shared with Happy Path]

**Steps**:
1. [action that triggers the error] → [expected error handling]

**Verify**:
- [ ] [the specific recovery behavior — message shown, state preserved, retry available]

**Cleanup**: [teardown, or "None"]

<!-- Repeat "### [error condition]" for each error scenario. -->
