# Persistent Context Line

Every `/sparkle:*` command prints a one-line context header **before any other output**. It gives constant ambient orientation: repo, current branch and phase, promotion chain, team-wide in-flight count.

```
[myrepo · fix/fix-auth (build phase 2/3) · → dev → main · 3 in-flight by team]
```

---

## Format

```
[<repo> · <branch>[ (<step>)] · → <promotion chain> · <N> in-flight by team]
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

Append the task's step from the plan view — ` (build phase 2/3)` — only when:
- the current branch is a task branch, `<type>/<slug>`: this prints its slug, and nothing
  for any other branch (`scripts/lib/task-branch.sh` is the one reader of the types)
  ```bash
  bash -c '. "$1"; tb_slug_of "$2"' _ "${CLAUDE_PLUGIN_ROOT}/scripts/lib/task-branch.sh" "$(git branch --show-current)"
  ```
  AND
- the branch's task file names its feature in its frontmatter (`feature:`), and that
  feature's roadmap file lists the task. Read both from the branch tip.

**Derive it; never parse it out of prose.** The step is the seventh column of the
task's row in:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/scout-ready.sh" --ref <metadata_branch> --base origin/<pr_target> <feature-file>
```

with the refs discovery's step 6 passes. `--ref` is where a task counts as done (its
close-out), and it defaults to HEAD: run from a task branch, which holds none of the other
tasks' close-outs, every finished task upstream would read as not done.

the same query `/sparkle:go` reads. This used to read `Phase X/Y` out of the task
file's Execution State, and later a position from a workflow ledger; both were
records kept by hand beside what the branch already shows.

Items the plan view does not list (no feature, or started outside Sparkle) get no
step segment. Omit it rather than guessing — per Graceful Degradation below.

### promotion chain

- If `.sparkle/sparkle-config.md` declares `metadata_branch` / `protected_branches`: render the chain from `pr_target` through the remaining protected branches, e.g. `protected_branches: [dev, main]` with `pr_target: dev` → `→ dev → main`.
- Otherwise: the repo default branch per `${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` § Detect Default Branch → e.g. `→ main`.

### in-flight count

- If discovery has already run this command (see `${CLAUDE_PLUGIN_ROOT}/context/discovery.md`): use its index size.
- Otherwise, count from cached refs without fetching:
  ```bash
  bash -c '. "$1"; tb_types' _ "${CLAUDE_PLUGIN_ROOT}/scripts/lib/task-branch.sh"     | sed 's#^#origin/#; s#$#/*#' | xargs git branch -r --list     | grep -v -e 'origin/chore/sparkle-admin$' -e 'origin/chore/sparkle-init$' -e 'origin/chore/sparkle-learning$' | wc -l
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