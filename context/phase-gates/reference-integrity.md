# Reference Integrity Checks (Fail-Fast)

Extracted from `context/phase-gates.md` (ROADMAP.md Phase 11). These checks are shared by
several commands (`/sparkle:plan`, `/sparkle:design`, `/sparkle:reflect`, `/sparkle:ship`,
and the build orchestrator), so they load on their own rather than dragging the whole
phase-gates file in behind them.

---

## Reference Integrity Checks (Fail-Fast)

These checks are NOT a separate audit step. They are performed **inline** whenever a command naturally reads a reference to another file. If the reference is broken, STOP immediately with a clear error and suggested fix.

### Discovery → Task File

**When**: Discovery lists an in-flight `feature/<slug>` or `task/<slug>` branch and a command needs its task state.

**Check**: Verify the task file exists on the branch tip: `git show <branch>:.sparkle/tasks/<slug>.md`. (For completed tasks, the registry is `git ls-tree <metadata_branch> .sparkle/tasks/` — verify there instead.)

**If missing**:
```
REFERENCE ERROR: branch <branch> is in flight but carries no task file at
.sparkle/tasks/<slug>.md.

Resolution options:
- Create the task file: /sparkle:plan <slug>
- Delete the orphaned branch if the work was abandoned (/sparkle:go cleanup)
```
**STOP** — do not proceed.

### Task File → Creative Documents

**When**: A command reads a task file and encounters creative phase references marked as complete.

**Check**: For each creative phase marked `[x]` in `## Creative Phases`, verify the corresponding file exists on the branch tip: `git ls-tree <branch> --name-only .sparkle/creative/` filtered for `<slug>-*`.

**If missing**:
```
REFERENCE ERROR: <slug> has creative phase "[phase name]" marked complete,
but no corresponding document found in .sparkle/creative/ on <branch>.

Expected pattern: .sparkle/creative/<slug>-*-[type].md

Resolution options:
- Re-run the creative phase: /sparkle:design <slug>
- Unmark the phase in the task file if it was not actually completed
```
**STOP** — do not proceed.

### Task File → Reflection Document

**When**: A command finds `learn.reflect` closed on the ledger and needs the reflection document.

**Check**: Verify the document exists on the branch tip: `git show <branch>:.sparkle/reflection/<slug>-reflection.md`.

**If missing**:
```
REFERENCE ERROR: <slug> has learn.reflect closed on its ledger but no
reflection document at .sparkle/reflection/<slug>-reflection.md on <branch>.

Resolution options:
- Re-run reflection: /sparkle:reflect <slug>
- Record an amend if reflection was not actually completed — do not hand-edit
  the ledger to match
```
**STOP** — do not proceed.

### Roadmap Feature → Task File

**When**: A command reads a roadmap feature file (`git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md`) and encounters a task slug in its `linked_tasks` frontmatter.

**Check**: Verify the referenced task file exists — either on the metadata branch (`git ls-tree <metadata_branch> .sparkle/tasks/<slug>.md`, completed/baseline) or on an in-flight `feature/<slug>` / `task/<slug>` branch tip from discovery.

**If missing**:
```
REFERENCE ERROR: roadmap/<feat-slug>.md links task <slug> but no task file
exists on <metadata_branch> or any in-flight branch.

Resolution options:
- Create the task: /sparkle:plan <slug>
- Remove the stale slug from linked_tasks in .sparkle/roadmap/<feat-slug>.md
  (via the rolling chore/sparkle-admin branch)
```
**STOP** — do not proceed.
