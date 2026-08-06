# Level 1 Implementation: Quick Bug Fix

## Workflow Overview

```
INIT → IMPLEMENT → DOCUMENT
```

Level 1 prioritizes SPEED and EFFICIENCY. Minimize process overhead while ensuring adequate documentation.

**Fast path (default — P2-2):** Level 1 runs the collapsed pipeline described in
`${CLAUDE_PLUGIN_ROOT}/commands/task.md` § Fast Path — a single TDD agent
(`${CLAUDE_PLUGIN_ROOT}/agents/build-tdd-agent.md`) writes tests (RED) and
implements (GREEN), followed by one affected-test run
(`${CLAUDE_PLUGIN_ROOT}/context/affected-test-selection.md`). No test batching,
no creative, no phase-gate machinery. The clean-tree gate, protected-branch
routing, and branch-tip re-validation before writes still apply — speed comes
from dropping ceremony, never safety. Pass `--full` to run the complete
`/sparkle:build` pipeline instead.

## Phase 1: Initialization

1. Identify the specific issue to fix
2. Understand the problem and its impact
3. Locate relevant code

**Checkpoint:**
```
✓ INITIALIZATION
- Issue clearly identified? [YES/NO]
- Problem understood? [YES/NO]
- Relevant code located? [YES/NO]
```

## Phase 2: Implementation

1. Locate the source of the issue
2. Develop a targeted fix
3. Write test(s) validating the fix
4. Run tests and ensure they pass
5. Verify resolution

**Checkpoint:**
```
✓ IMPLEMENTATION
- Fix developed? [YES/NO]
- Test written? [YES/NO]
- Test passing? [YES/NO]
- Resolution verified? [YES/NO]
```

## Phase 3: Documentation

1. Update `memory-bank/tasks/<slug>.md` with fix details (in the active task-branch checkout; commit to that branch)
2. Document the solution concisely
3. Mark task complete

**Task Structure in tasks/<slug>.md:**
```markdown
## Completed Bug Fixes
- [X] [Level 1] Fixed: [Bug description] (Completed: YYYY-MM-DD)
  - Issue: [Brief issue description]
  - Solution: [Brief solution description]
  - Files changed: [File paths]
```

## Escalation

If you discover the task is more complex:
```
⚠️ TASK ESCALATION NEEDED
Current Level: Level 1
Recommended Level: Level [2/3/4]
Reason: [Brief explanation]
```

Escalation indicators:
- Fix requires changes to multiple components
- Solution requires design decisions
- Testing reveals broader issues
- Fix impacts core functionality

## Testing

Run tests using commands from `memory-bank/techContext.md`.

**Common patterns:**
```bash
# Node.js
npm test

# Python
pytest

# Go
go test ./...

# Rust
cargo test
```

Consult techContext.md for your project's specific test commands.

## Final Checkpoint

```
LEVEL 1 COMPLETE
- Issue fixed and verified? [YES/NO]
- Test passing? [YES/NO]
- tasks/<slug>.md updated? [YES/NO]

-> Next: /sparkle:reflect <slug> (optional) to create reflection document
-> Then: /sparkle:archive <slug> (optional) to open the PR
```

**Note**: For Level 1 tasks, `/sparkle:reflect` and `/sparkle:archive` are optional but recommended for tracking learnings.