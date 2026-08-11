# Persistent Context Line

Every `/sparkle:*` command prints a one-line context header **before any other output** (see `docs/parallelization-redesign-v0.4.md` §7.2). It gives constant ambient orientation: repo, current branch and phase, promotion chain, team-wide in-flight count.

```
[myrepo · feature/fix-auth (Phase 2/3) · → dev → main · 3 in-flight by team]
```

---

## Format

```
[<repo> · <branch>[ (Phase X/Y)] · → <promotion chain> · <N> in-flight by team]
```

Segments are separated by ` · `. Omit a segment entirely when it cannot be computed (see Graceful Degradation).

---

## Computing Each Segment

### repo

```bash
basename "$(git rev-parse --show-toplevel)"
```

### branch (+ phase)

```bash
git branch --show-current
```

Append ` (Phase X/Y)` only when:
- the current branch matches `feature/*` or `task/*`, AND
- the branch's task file declares phases. Read the task file from the branch tip:
  `git show <branch>:memory-bank/tasks/<slug>.md` (slug = branch name minus prefix)
- Parse the current phase / total phases from the task file's Execution State (e.g., "Phase 2 of 3").

### promotion chain

- If `memory-bank/sparkle-config.md` declares `metadata_branch` / `protected_branches`: render the chain from `pr_target` through the remaining protected branches, e.g. `protected_branches: [dev, main]` with `pr_target: dev` → `→ dev → main`.
- Otherwise: the repo default branch per `${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` → e.g. `→ main`.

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