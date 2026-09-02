# Complexity Evaluation - Shared Context

This file is the **single source of truth** for complexity evaluation across all workflow commands.

**Referenced by:**
- `/sparkle:task` - For evaluating quick task complexity
- `/sparkle:roadmap feature create` - For assigning complexity to new features

---

## Decision Tree

Use this decision tree to determine complexity level:

```
Q1: Is this a bug fix, typo, or simple config change?
    YES → Level 1
    NO  → Continue

Q2: Does it affect a single file or 2-3 files max?
    AND: Is the solution obvious/straightforward?
    YES to both → Level 1
    NO  → Continue

Q3: Is it a simple enhancement with clear requirements?
    AND: No design decisions needed?
    YES to both → Level 2
    NO  → Continue

Q4: Does it require design decisions (architecture, UI/UX, algorithm)?
    AND: Affects multiple components but not system-wide?
    YES to both → Level 3
    NO  → Continue

Q5: Does it have system-wide impact?
    OR: Requires phased implementation?
    OR: Multiple creative phases needed?
    YES to any → Level 4
```

---

## Level Definitions

### Level 1 - Quick Task
**Characteristics:**
- Bug fixes, typos, simple config changes
- Single file or minimal changes (2-3 files max)
- Clear solution, no design decisions needed
- Can be completed in a single focused session

**Examples:**
- Fix a typo in documentation
- Update a dependency version
- Add a missing null check
- Fix a CSS alignment issue
- Update environment variable names

**Workflow:** `/sparkle:task` → (optional: `/sparkle:reflect` → `/sparkle:ship`)

`/sparkle:task`'s fast path is the default and implements inline — one TDD agent, one
affected-test run, one commit — so there is no separate `/sparkle:build` step to invoke
afterwards. `/sparkle:task --full` hands off to `/sparkle:build` for the complete pipeline
instead.

**Does NOT require:** Roadmap feature, planning phase

---

### Level 2 - Simple Enhancement
**Characteristics:**
- Small features, minor improvements
- Multiple files but straightforward implementation
- May need basic planning but no design exploration
- Clear requirements with obvious approach

**Examples:**
- Add a new API endpoint with existing patterns
- Create a simple CRUD form
- Add validation to existing forms
- Implement a basic filter or sort feature
- Add logging to existing functions

**Workflow:** `/sparkle:plan` → `/sparkle:build` → (optional: `/sparkle:reflect` → `/sparkle:ship`)

**Requires:** Roadmap feature, planning phase

---

### Level 3 - Intermediate Feature
**Characteristics:**
- New features requiring design decisions
- Multiple components affected
- Creative phases needed (architecture, UI/UX, or algorithm)
- May have dependencies or integration points

**Examples:**
- Add user authentication system
- Build a notification center
- Create a dashboard with multiple widgets
- Implement a search feature with filters
- Add real-time collaboration features

**Workflow:** `/sparkle:plan` → `/sparkle:design` → `/sparkle:build` (per phase) → `/sparkle:reflect` → (recommended: `/sparkle:ship`)

**Requires:** Roadmap feature, planning phase, creative phase(s)

---

### Level 4 - Enterprise/Architectural
**Characteristics:**
- Major features or system-wide changes
- Cross-cutting concerns (security, performance, scalability)
- Multiple phases, extensive planning
- May require multiple creative phases
- Significant testing and documentation

**Examples:**
- Multi-tenant architecture implementation
- Payment processing integration
- Role-based access control system
- Database migration with schema changes
- Microservices decomposition
- i18n/l10n implementation

**Workflow:** `/sparkle:plan` → `/sparkle:design` → `/sparkle:build` (per phase) → `/sparkle:reflect` → `/sparkle:ship` (mandatory)

**Requires:** Roadmap feature, planning phase, creative phase(s), mandatory archiving

---

## Complexity Indicators

Use these indicators to help classify complexity:

| Indicator | Level 1 | Level 2 | Level 3 | Level 4 |
|-----------|---------|---------|---------|---------|
| Files Changed | 1-3 | 3-10 | 10-30 | 30+ |
| Components | 1 | 1-3 | 3-10 | 10+ |
| Design Decisions | None | None | 1-3 | 3+ |
| Testing Scope | Unit | Unit + Integration | Full | Full + Performance |
| Documentation | Minimal | README update | Feature docs | Architecture docs |
| Rollback Risk | Low | Low-Medium | Medium | High |

---

## Escalation Rules

If during work you discover higher complexity:

```
TASK ESCALATION NEEDED
Current Level: Level [X]
Recommended Level: Level [Y]
Reason: [Explanation]
```

**Escalation triggers:**
- Fix requires more components than expected
- Design decisions become necessary
- Testing reveals broader systemic issues
- Impacts core functionality
- Dependencies discovered that weren't anticipated

**Escalation process:**
1. Document the escalation in `.sparkle/tasks/<slug>.md`
2. If escalating from Level 1 to Level 2+:
   - Stop current work
   - Create feature in roadmap via `/sparkle:roadmap feature create`
   - Resume with appropriate workflow
3. If escalating within Level 2-4:
   - Update complexity in roadmap feature
   - Add necessary planning/creative phases

---

## Feature Template with Complexity

When creating a feature in roadmap, include complexity:

```markdown
### <feat-slug>: Feature Name
- **Version**: next
- **Status**: planned
- **Priority**: high | medium | low
- **Complexity**: Level [1-4]
- **Description**: [User-provided description]
- **Linked Tasks**: None
- **Branch**: feature/<feat-slug>
- **Created**: YYYY-MM-DD
```

---

## Quick Reference

| Question | Yes → | No → |
|----------|-------|------|
| Bug fix, typo, or config change? | **Level 1** | Continue |
| Single file / obvious solution? | **Level 1** | Continue |
| Simple enhancement / no design? | **Level 2** | Continue |
| Design needed / multiple components? | **Level 3** | Continue |
| System-wide / phased / multi-creative? | **Level 4** | - |