# Reference Integrity Checks (Fail-Fast)

Extracted from `context/phase-gates.md`. These checks are shared by
several commands (`/sparkle:spec`, `/sparkle:reflect`, `/sparkle:close`,
and `/sparkle:build`), so they load on their own rather than dragging the whole
phase-gates file in behind them.

---

## Reference Integrity Checks (Fail-Fast)

These checks are NOT a separate audit step. They are performed **inline** whenever a command naturally reads a reference to another file. If the reference is broken, STOP immediately with a clear error and suggested fix.

### Discovery → Task File

**When**: Discovery lists an in-flight `<type>/<slug>` branch and a command needs its task state.

**Check**: Verify the task file exists on the branch tip: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> .sparkle/tasks/<slug>.md`. (For completed tasks, the registry is `git ls-tree <metadata_branch> .sparkle/tasks/` — verify there instead.)

**If missing**:
```
REFERENCE ERROR: branch <branch> is in flight but carries no task file at
.sparkle/tasks/<slug>.md.

Resolution options:
- Create the task file: /sparkle:spec <slug>
- Delete the orphaned branch if the work was abandoned (`git branch -d`)
```
**STOP** — do not proceed.

### Task File → Design Documents

**When**: A command reads a task file and encounters design decision references marked as complete.

**Check**: For each design decision marked `[x]` in `## Design Decisions`, the decision is on record when any one of these holds:

- a file on the branch tip matches `<slug>-*` in `git ls-tree <branch> --name-only .sparkle/design/`;
- a file there matches `<feat-slug>-*`, where `<feat-slug>` is the task file's `feature:` value: the feature's own design document answers it (a task whose slug differs from its feature's is the usual case);
- the entry itself carries the decision: text after the `→` that says what was decided (anything but `pending`), or an indented line under the entry that does.

Only a `[x]` entry with none of the three is a broken reference.

**If missing**:
```
REFERENCE ERROR: <slug> has design decision "[phase name]" marked complete,
but no corresponding document found in .sparkle/design/ on <branch>.

Expected: .sparkle/design/<slug>-*-[type].md or <feat-slug>-*, or the decision written
under the entry in the task file

Resolution options:
- Re-run the options stage: /sparkle:spec <slug>
- Unmark the phase in the task file if it was not actually completed
```
**STOP** — do not proceed.

### Task File → Capture

**When**: A command needs the task's capture (close's close-out reads it).

**Check**: Verify the document exists on the branch tip: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> .sparkle/reflection/<slug>-capture.md`.

**If missing**:
```
REFERENCE ERROR: <slug> has no capture at
.sparkle/reflection/<slug>-capture.md on <branch>.

Resolution: run verify, which writes it — /sparkle:verify <slug>
```
**STOP** — do not proceed.

### Task File → Roadmap Graph

**When**: A command reads a task file whose frontmatter names a feature (`feature: <feat-slug>`).

**Check**: Verify the feature's Scout graph lists the task — `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<feat-slug>.md` (falling back to the `sparkle/admin` tip) has a `tasks:` entry with `slug: <slug>`. The other direction is not checked: a graph entry with no task file is a task nobody has started yet, which is normal.

**If missing**:
```
REFERENCE ERROR: tasks/<slug>.md names feature <feat-slug>, but that feature's
graph has no task <slug>.

Resolution options:
- Re-scout the feature so the graph covers this work:
  /sparkle:roadmap feature scout <feat-slug>
- Correct the task file's feature: frontmatter
```
**STOP** — do not proceed.
