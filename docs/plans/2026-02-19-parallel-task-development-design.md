# Parallel Task Development Design

**Date**: 2026-02-19
**Status**: Approved

## Problem

The current workflow is single-threaded. `tasks.md` holds one task plan at a time, and `activeContext.md` tracks one active build/creative state. This prevents pipeline parallelism — you cannot have Task A in BUILD while Task B is in PLAN.

## Goal

Enable pipeline parallelism: multiple tasks can exist simultaneously, each independently progressing through PLAN → CREATIVE → BUILD → ARCHIVE. A user working on three features can have one building, one in creative design, and one in planning — all at the same time.

## Design

### Parallelism Model

Pipeline parallelism with explicit task targeting. Each command takes a task ID argument:

```
/sparkle-plan TASK-001
/sparkle-creative TASK-002
/sparkle-build TASK-003
```

No auto-detection or interactive menus. The user always specifies which task to operate on.

### Data Model

#### Before

```
memory-bank/
├── tasks.md              ← Single task: plan + execution state mixed together
├── activeContext.md      ← Global + per-task execution state mixed together
├── progress.md
├── creative/
│   └── feature-*.md     ← No task prefix, assumes single active task
├── roadmap.md
├── projectbrief.md
├── techContext.md
├── systemPatterns.md
└── productBrief.md
```

#### After

```
memory-bank/
├── tasks.md              ← Registry table only: ID | Task | Phase | Status
├── tasks/
│   ├── TASK-001.md       ← All plan + execution state for this task
│   └── TASK-002.md
├── progress.md           ← Immutable append-only history (unchanged)
├── creative/
│   └── TASK-001-*.md    ← Task prefix added
├── roadmap.md            ← Unchanged
├── projectbrief.md       ← Unchanged
├── techContext.md        ← Unchanged
├── systemPatterns.md     ← Unchanged
└── productBrief.md       ← Unchanged
```

Files eliminated: `activeContext.md` (entirely).

#### `tasks.md` — Registry Table

Simple at-a-glance dashboard. One row per task.

```markdown
| ID       | Task                   | Phase    | Status       |
|----------|------------------------|----------|--------------|
| TASK-001 | Add newsletter feature | BUILD    | Phase 2/4    |
| TASK-002 | Fix auth flow          | PLAN     | PLANNING     |
| TASK-003 | Add dark mode          | CREATIVE | Architecture |
| TASK-004 | Update API docs        | ARCHIVE  | COMPLETE     |
```

Phase values: `PLAN` | `CREATIVE` | `BUILD` | `REFLECT` | `ARCHIVE`
Status values: free-form short description of current state within that phase.

#### `tasks/TASK-XXX.md` — Per-Task File

One file per task. Contains everything about that task: static plan content
and live execution state in dedicated sections. Since the file is scoped to a
single task it stays small.

```markdown
# TASK-001: Add Newsletter Feature

**Complexity**: Level 3
**Status**: BUILD - Phase 2/4
**Roadmap**: FEAT-005
**Branch**: feature/TASK-001-newsletter
**Worktree**: .claude-worktrees/TASK-001

## User Journey Definition

**Feature Type**: End-User Feature
**Invocation**: Settings > Notifications > Subscribe button
**Success**: Toast "Subscribed successfully!" + row in subscriptions table

### Journey Steps
1. User navigates to Settings > Notifications
2. Clicks Subscribe
3. Selects frequency (daily/weekly)
4. Confirms → toast shown, subscription active

### Acceptance Criteria
- AC-ENTRY-1: Subscribe button visible at Settings > Notifications
- AC-HAPPY-1: Completing the form creates active subscription
- AC-ERROR-1: Invalid email shows inline error, form stays open

## Implementation Roadmap

- [x] Phase 1: Data model and migrations
- [ ] Phase 2: API endpoints          ← currently building
- [ ] Phase 3: Frontend UI
- [ ] Phase 4: E2E tests

## Creative Phases

- [x] Architecture design → creative/TASK-001-newsletter-architecture.md
- [ ] User Journey design → pending

## Execution State

**Build Status**: RUNNING
**Current Phase**: Phase 2 - API endpoints
**Current Step**: Step 4 - Coding Agent
**Step Started**: 2026-02-19T14:22:00Z
**Can Resume**: YES
**Resume From**: Step 4 - Coding Agent

### Active Sub-Agents
- Coding Agent: RUNNING, Agent ID: task_abc123, Started: 2026-02-19T14:22:00Z

### Completed Steps
- Step 0.5 Git Setup: COMPLETE (2026-02-19T14:18:00Z) - Worktree verified
- Step 1 Read Task Context: COMPLETE (2026-02-19T14:18:30Z) - Phase 2 identified
- Step 2 Load Context: COMPLETE (2026-02-19T14:18:45Z) - Level 3 rules loaded
- Step 3 Test Writer: COMPLETE (2026-02-19T14:20:00Z) - 18 tests in 3 files
```

When a phase completes and is committed, the Execution State section resets:

```markdown
## Execution State

**Build Status**: IDLE
**Last Completed**: Phase 2 - API endpoints (2026-02-19T15:10:00Z)
**Can Resume**: NO
```

### Command Changes

Every command that previously read/wrote `tasks.md` and `activeContext.md` is
updated to accept a task ID and operate on `tasks/TASK-XXX.md`.

| Command | Change |
|---|---|
| `/sparkle-plan TASK-XXX` | Creates/reads `tasks/TASK-XXX.md`; updates registry row |
| `/sparkle-creative TASK-XXX` | Reads/writes `tasks/TASK-XXX.md`; creative docs gain task prefix |
| `/sparkle-build TASK-XXX` | Reads/writes `tasks/TASK-XXX.md`; execution state written inline |
| `/sparkle-reflect TASK-XXX` | Reads `tasks/TASK-XXX.md` |
| `/sparkle-archive TASK-XXX` | Reads `tasks/TASK-XXX.md`; marks COMPLETE in registry |
| `/sparkle-verify TASK-XXX` | Reads `tasks/TASK-XXX.md` |
| `/sparkle-task` | Level 1 tasks still get their own `tasks/TASK-XXX.md` file |
| `/sparkle-roadmap` | Creates TASK-XXX ID, creates file stub, adds registry row |

`/sparkle-roadmap feature create` is the canonical place that:
1. Generates the next `TASK-XXX` ID
2. Creates `tasks/TASK-XXX.md` with a stub header
3. Adds a row to the `tasks.md` registry

### Template Changes

| Before | After |
|---|---|
| `templates/activeContext-template.md` | **Deleted** |
| `templates/CLAUDE-template.md` | Updated: remove `activeContext.md` refs, describe new structure |
| *(new)* | `templates/task-template.md` — starter template for `tasks/TASK-XXX.md` |

### Creative Doc Naming

Creative docs gain a task ID prefix to support multiple tasks having concurrent
creative work:

```
Before: creative/feature-newsletter-architecture.md
After:  creative/TASK-001-newsletter-architecture.md
```

All agent prompts that reference creative doc paths are updated accordingly.

### `progress.md` — Unchanged

Remains a shared append-only log. Each phase completion appends an entry.
Structure and content unchanged.

## Migration for Existing Setups

`/sparkle-init` detects the old single-file layout and offers to migrate automatically:

1. Read existing `tasks.md` body → write to `tasks/TASK-001.md` (auto-assign first ID)
2. Convert `tasks.md` to registry table format with that task as the first row
3. Read `activeContext.md` execution state → merge into `tasks/TASK-001.md` Execution State section
4. Delete `activeContext.md`
5. Rename `creative/feature-*.md` → `creative/TASK-001-feature-*.md` (prefix existing docs)

Migration is safe to automate (file operations only, no data loss).

## What This Enables

With this structure, a user can:

```bash
/sparkle-plan TASK-001       # Plan newsletter feature
/sparkle-plan TASK-002       # Plan auth fix in parallel
/sparkle-creative TASK-001   # Design newsletter while auth is still being planned
/sparkle-build TASK-001      # Build newsletter while auth is in creative
/sparkle-build TASK-002      # Build auth concurrently in its own worktree
```

Each task is fully isolated: its own plan file, its own execution state, its own
git worktree, its own creative docs. The registry table gives an at-a-glance view
of the whole pipeline.

## Out of Scope

- Automatic parallelism (spawning multiple builds simultaneously without user
  invocation) — the user still triggers each command explicitly
- Cross-task dependency tracking — tasks are treated as independent