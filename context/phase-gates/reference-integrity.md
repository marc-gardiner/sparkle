# Reference Integrity Checks (Fail-Fast)

Extracted from `context/phase-gates.md`. These checks are shared by
several commands (`/sparkle:spec`, `/sparkle:reflect`, `/sparkle:close`,
and `/sparkle:build`), so they load on their own rather than dragging the whole
phase-gates file in behind them.

---

## Reference Integrity Checks (Fail-Fast)

These checks are NOT a separate audit step. They are performed **inline** whenever a command naturally reads a reference to another file. If the reference is broken, STOP immediately with what is broken and one `Fix:` line.

### Discovery → Task File

**When**: Discovery lists an in-flight `<type>/<slug>` branch and a command needs its task state.

**Check**: Verify the task file exists on the branch tip: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> .sparkle/tasks/<slug>.md`. (For completed tasks, the registry is `git ls-tree <metadata_branch> .sparkle/tasks/` — verify there instead.)

**If missing**:
```
Branch <branch> is in flight but has no task file at .sparkle/tasks/<slug>.md. [REFERENCE ERROR]
Fix: run /sparkle:spec <slug> to create it (or `git branch -d <branch>` if the work was abandoned).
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
<slug> marks design decision "[phase name]" complete, but .sparkle/design/ on <branch> has no
document for it. [REFERENCE ERROR]
Expected: .sparkle/design/<slug>-*-[type].md or <feat-slug>-*, or the decision written under the entry in the task file.
Fix: run /sparkle:spec <slug> to redo the options stage (or unmark the phase in the task file if it was not completed).
```
**STOP** — do not proceed.

### Task File → Capture

**When**: A command needs the task's capture (close's close-out reads it).

**Check**: Verify the document exists on the branch tip: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> .sparkle/reflection/<slug>-capture.md`.

**If missing**:
```
<slug> has no capture at .sparkle/reflection/<slug>-capture.md on <branch>. [REFERENCE ERROR]
Fix: run /sparkle:verify <slug>; it writes the capture.
```
**STOP** — do not proceed.

### Task File → Roadmap Graph

**When**: A command reads a task file whose frontmatter names a feature (`feature: <feat-slug>`).

**Check**: Verify the feature's Scout graph lists the task — `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<feat-slug>.md` (falling back to the `sparkle/admin` tip) has a `tasks:` entry with `slug: <slug>`. The other direction is not checked: a graph entry with no task file is a task nobody has started yet, which is normal.

**If missing**:
```
tasks/<slug>.md names feature <feat-slug>, but that feature's graph has no task <slug>. [REFERENCE ERROR]
Fix: run /sparkle:roadmap feature scout <feat-slug> so the graph covers this work (or correct the task file's feature: line).
```
**STOP** — do not proceed.
