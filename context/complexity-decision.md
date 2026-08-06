# Complexity Level Decision

Use this decision tree to determine task complexity.

## Decision Tree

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

## Level Definitions

### Level 1 - Quick Bug Fix
- Bug fixes, typos, simple changes
- Single file or minimal changes
- Clear solution, no design decisions
- **Workflow:** INIT → BUILD → REFLECT

### Level 2 - Simple Enhancement
- Small features, minor improvements
- Multiple files but straightforward
- May need basic planning
- **Workflow:** INIT → PLAN → BUILD → REFLECT

### Level 3 - Intermediate Feature
- New features requiring design decisions
- Multiple components affected
- Creative phases needed
- **Workflow:** INIT → PLAN → CREATIVE → BUILD → REFLECT

### Level 4 - Enterprise/Architectural
- Major features or system changes
- Cross-cutting concerns
- Multiple phases, extensive planning
- **Workflow:** INIT → PLAN → CREATIVE → BUILD → REFLECT → ARCHIVE

## Task Entry Template

```markdown
## Current Task
**Task ID**: [task-id]
**Complexity**: Level [1-4]
**Status**: INITIALIZED
**Started**: YYYY-MM-DD

### Task Description
[Description]

### Key Requirements
1. [Requirement 1]
2. [Requirement 2]
```

## Escalation

If during work you discover higher complexity:

```
⚠️ TASK ESCALATION NEEDED
Current Level: Level [X]
Recommended Level: Level [Y]
Reason: [Explanation]
```

Escalation triggers:
- Fix requires multiple components
- Design decisions needed
- Testing reveals broader issues
- Impacts core functionality
