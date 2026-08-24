# Level 2 Implementation: Simple Enhancement

## Workflow Overview

```
REVIEW PLAN → IMPLEMENT SUBTASKS → VERIFY → DOCUMENT
```

Level 2 balances PROCESS with EFFICIENCY. Follow the structure but avoid unnecessary overhead.

## Phase 1: Review Plan

1. Read implementation plan from `.sparkle/tasks/<slug>.md` (in the active feature-branch checkout — it carries the plan committed by /sparkle:plan)
2. Review subtask breakdown
3. Understand dependencies

**Checkpoint:**
```
✓ PLAN REVIEW
- Plan understood? [YES/NO]
- Subtasks clear? [YES/NO]
- Dependencies identified? [YES/NO]
```

## Phase 2: Implement Subtasks

For each subtask:

1. Implement the subtask
2. Write unit tests covering:
   - Main functionality
   - Edge cases
   - Error handling
3. Run tests and ensure passing
4. Update status in `.sparkle/tasks/<slug>.md`

**Subtask Loop:**
```
┌─────────────────────────────────────┐
│ For each subtask:                   │
│ 1. Implement                        │
│ 2. Write tests                      │
│ 3. Run tests → must pass            │
│ 4. Update tasks/<slug>.md status    │
│ 5. Move to next subtask             │
└─────────────────────────────────────┘
```

## Phase 3: Verification

1. Run the project's unit test command (see `.sparkle/standards.md` § Test Execution Strategy; fall back to the patterns in this file's Testing and Quality Commands section below)
2. Verify complete implementation
3. Self-review code changes

**Checkpoint:**
```
✓ VERIFICATION
- All subtasks completed? [YES/NO]
- All tests passing? [YES/NO]
- Code self-reviewed? [YES/NO]
```

## Phase 4: Documentation

1. Update `.sparkle/tasks/<slug>.md`:
   - Mark all subtasks complete
   - Update overall status
   - Note any deviations from plan
2. Commit to the feature branch with a message summarizing the implementation (the branch's `git log` is the timeline — there is no separate progress log in v2)

## Testing and Quality Commands

Consult `.sparkle/standards.md` for test commands and `.sparkle/technology.md`
for lint/build commands.

**Common patterns across tech stacks:**

Node.js:
```bash
npm run test:unit      # Unit tests
npm run lint           # Linting
npm run lint:fix       # Auto-fix linting issues
```

Python:
```bash
pytest                 # Unit tests
ruff check             # Linting
ruff check --fix       # Auto-fix
```

Go:
```bash
go test ./...          # Unit tests
golangci-lint run      # Linting
```

Rust:
```bash
cargo test             # Unit tests
cargo clippy           # Linting
```

## Level Transition

**Downgrade to Level 1 if:**
- Simpler than expected
- Quick fix possible
- Single component affected

**Upgrade to Level 3 if:**
- More complex than expected
- Multiple components affected
- Design decisions needed

## Final Checkpoint

```
LEVEL 2 COMPLETE
- All subtasks completed? [YES/NO]
- Status updates maintained? [YES/NO]
- Enhancement fully implemented? [YES/NO]
- All tests passing? [YES/NO]

-> Next: /sparkle:reflect <slug> (optional) to create reflection document
-> Then: /sparkle:ship <slug> (optional) to open the PR
```

**Note**: For Level 2 tasks, `/sparkle:reflect` and `/sparkle:ship` are optional but recommended for tracking learnings.