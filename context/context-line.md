# Persistent Context Line

Every `/sparkle:*` command prints a one-line context header **before any other output** (see `docs/parallelization-redesign-v0.4.md` §7.2). It gives constant ambient orientation: repo, current branch and phase, promotion chain, team-wide in-flight count.

```
[myrepo · feature/fix-auth (make.phase-each 6/16) · → dev → main · 3 in-flight by team]
```

---

## Format

```
[<repo> · <branch>[ (<node-id> X/Y)] · → <promotion chain> · <N> in-flight by team]
```

Segments are separated by ` · `. Omit a segment entirely when it cannot be computed (see Graceful Degradation).

---

## Computing Each Segment

### repo

```bash
basename "$(git rev-parse --show-toplevel)"
```

### branch (+ position)

```bash
git branch --show-current
```

Append the item's position on the workflow graph — ` (make.phase-each 6/16)` — only when:
- the current branch matches `feature/*` or `task/*`, AND
- the branch's task file carries a `## Workflow Provenance` section. Read it from the
  branch tip: `git show <branch>:.sparkle/tasks/<slug>.md` (slug = branch name minus prefix).

**Derive it; never parse it out of prose.** The position is the first line of:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/workflow-position.sh" <task-file>
```

See `${CLAUDE_PLUGIN_ROOT}/context/workflow-graph.md`. This used to read `Phase X/Y`
out of the task file's Execution State, which made it the third place navigation was
hand-maintained — alongside `/sparkle:go`'s routing table and the Execution State
prose itself. None was derived from the others, and a node id is strictly more
informative than a phase count: it carries lane, purpose, and place in one value.

Items with no ledger (started before the graph, or outside Sparkle) get no position
segment. Omit it rather than guessing — per Graceful Degradation below.

### promotion chain

- If `.sparkle/sparkle-config.md` declares `metadata_branch` / `protected_branches`: render the chain from `pr_target` through the remaining protected branches, e.g. `protected_branches: [dev, main]` with `pr_target: dev` → `→ dev → main`.
- Otherwise: the repo default branch per `${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` § Detect Default Branch → e.g. `→ main`.

### in-flight count

- If discovery has already run this command (see `${CLAUDE_PLUGIN_ROOT}/context/discovery.md`): use its index size.
- Otherwise, count from cached refs without fetching:
  ```bash
  git branch -r --list "origin/feature/*" "origin/task/*" | wc -l
  ```
- Render as `<N> in-flight by team`.

---

## Graceful Degradation

Computing the line must **never block or fail the command**:

- Not a git repository → skip the line entirely.
- Any individual segment errors → drop that segment; minimum useful form is `[<repo> · <branch>]`.
- Never run a network operation (fetch) just for the context line — cached refs only.

---

## Shell Prompt Integration (opt-in)

Users who want the context line in their shell prompt can use the opt-in status line tooling at `tools/context-status-line/` (see its README). This is documentation-only — sparkle never modifies shell configuration.