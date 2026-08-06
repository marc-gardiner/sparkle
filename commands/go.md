---
description: Sparkle entrypoint (go) — infers the right action from discovery state
argument-hint: [continue | status | cd <slug> | cleanup]
---

# GO Command — Single Entrypoint

The one command a team member needs to know. With no argument, `/sparkle:go` inspects discovery state and runs the right thing; subcommands cover team status, worktree navigation, and cleanup. The original commands (`/sparkle:task`, `/sparkle:plan`, `/sparkle:build`, ...) remain as explicit aliases for muscle memory and scripting.

---

## Context Line (always first)

Before any other output, print the one-line context header per
`${CLAUDE_PLUGIN_ROOT}/context/context-line.md`:

```
[<repo> · <branch>[ (Phase X/Y)] · → <promotion chain> · <N> in-flight by team]
```

Computing the line must never block the command — on any error, print the
short form `[<repo> · <branch>]` and continue.

---

## Discovery (read-only fetch policy)

Bare `/sparkle:go` and `status` are read-only: display cached discovery results immediately, fetch in the background, and refresh the display when the fetch completes (show a "syncing…" indicator in between) per `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` §Fetch Policy. `--offline` skips the background fetch with a `WARNING: cached refs only` banner.

When inference dispatches to a mutating command (build/reflect/archive), that command runs its own mandatory synchronous discovery — do not skip it.

## Inference (no argument)

Determine the current state from discovery + the current branch, then act per this table (spec §7.1):

| Discovery state | Action |
|---|---|
| Not in a feature branch, no in-flight context | Show team status (see `status` below) |
| In a `feature/<slug>` (or `task/<slug>`) branch, task at `PLANNING_COMPLETE` (or `CREATIVE_COMPLETE`; build not started) | Run `/sparkle:build <slug>` |
| In a `feature/<slug>` branch, task at `BUILD_COMPLETE` | Run `/sparkle:reflect <slug>` |
| In a `feature/<slug>` branch, task at `REFLECTION_COMPLETE` | Run `/sparkle:archive <slug>` |
| In `chore/sparkle-admin` | Show: "Currently editing roadmap; commit and push when ready (the rolling admin PR auto-updates)." |

- The task's phase comes from `git show <branch>:memory-bank/tasks/<slug>.md` (Status field / Execution State).
- A task mid-build (phases remaining) routes to `/sparkle:build <slug>` for the next phase.
- If the state is ambiguous (e.g., task file missing on the branch), fall back to team status and say why.
- Every status token in the table above must be one a command actually writes: `PLANNING_COMPLETE`/`CREATIVE_COMPLETE` (`/sparkle:plan`, `/sparkle:creative`), `BUILD_COMPLETE` (`/sparkle:build`), `REFLECTION_COMPLETE` (`/sparkle:reflect`). If a future command changes a status token, update this table in lockstep.

When dispatching, announce which command is being run and why, e.g.:

```
fix-auth-null-pointer is at REFLECTION_COMPLETE → running /sparkle:archive fix-auth-null-pointer
```

---

## `status` — Team-Aware Status

Also the default display when there is no in-flight context. Format (spec §8):

```
[myrepo · main · 3 in-flight by team]

In-flight features:
  feature/newsletter-distribution     @sarah   Phase 2/3   updated 2h ago
  feature/payment-integration         @kevin   Phase 1/3   updated 4h ago
  feature/fix-auth-null-pointer       @you     Phase 1/3   updated 12m ago

Pending review:
  [sparkle:feature] feature/payment-integration #234   awaiting review
  [sparkle:chore-admin] chore/sparkle-admin #240        12 changes since last review

Admin branch: merged & deleted — will recreate fresh off main on the next admin op

Next likely: /sparkle:go continue (resume your fix-auth-null-pointer)
```

- **In-flight features**: from the discovery index — every `feature/*`/`task/*` branch (local + remote), owner = most recent committer (`git log -1 --format='%an' <branch>`; render the current git user as `@you`), phase from the branch-tip task file, updated-ago from the last commit date.
- **Pending review**: open sparkle PRs via the provider CLI, e.g. `gh pr list --state open --search "[sparkle:" --json number,title,headRefName`. For the rolling admin PR, show the count of commits since branch creation as "N changes since last review". Skip the section silently if no PR CLI.
- **Admin branch line**: show a single standing line for the `chore/sparkle-admin` lifecycle so a returning user never reads the post-merge deleted state as an error. Pick the one that applies:
  - rolling PR open → `Admin branch: chore/sparkle-admin #<n> open — N changes pending review` (this is also the Pending-review row; omit the duplicate line when shown there).
  - branch merged & deleted (no local/remote `chore/sparkle-admin`, its last PR merged) → `Admin branch: merged & deleted — will recreate fresh off <metadata_branch> on the next admin op`.
  - never created yet → omit the line.
  Skip silently if no PR CLI (can't tell merged-vs-never).
- **Next likely**: the current user's most recently updated in-flight branch → `/sparkle:go continue`; with no in-flight work of their own → `/sparkle:task <description>` or `/sparkle:plan <feature>`.

---

## `continue`

Resume the user's own most recently updated in-flight feature: pick the in-flight branch whose last committer is the current git user with the newest commit date, then apply the Inference table to it (cd guidance + dispatch). If the user has no in-flight work, show team status.

---

## `cd <slug>`

Print the worktree path for the slug so the user can jump there:

1. Take `<slug>` from the argument.
2. Find the worktree via `git worktree list --porcelain` (branch `feature/<slug>` or `task/<slug>`).
3. Found → print:
   ```
   cd <worktree-path>
   ```
   (Slash commands can't change your shell's directory — copy the line, or use the `bcd <slug>` shell helper documented in the README.)
4. Branch exists but no worktree → offer to create one under `worktree_root` per `${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` §Worktree Location.
5. Nothing matches → list in-flight slugs from discovery.

---

## `cleanup`

Remove orphans left behind by merged/abandoned work. **Never touches branches listed in `protected_branches`.**

1. **Worktree without a branch** (branch deleted): `git worktree remove <path>` then `git worktree prune`.
2. **Branch without a worktree, fully merged into `metadata_branch`** (`git branch --merged <metadata_branch>` among `feature/*`/`task/*`/`chore/sparkle-*`): offer to delete (`git branch -d`); list-and-confirm before deleting, never force-delete unmerged branches.
3. **Stale remote refs**: `git fetch origin --prune` (already done by discovery).
4. Report what was removed and what was kept (and why), e.g.:
   ```
   CLEANUP COMPLETE
   - Removed worktree ~/sparkle-wt/myrepo/feature-old-thing (branch gone)
   - Deleted branch feature/shipped-feature (merged into main via PR #231)
   - Kept feature/payment-integration (unmerged — in flight)
   ```

---

## Usage

```
/sparkle:go                # infer: status, or next step for the current branch
/sparkle:go continue       # resume your most recent in-flight feature
/sparkle:go status         # team-aware status display
/sparkle:go cd fix-auth    # print the worktree path to jump to
/sparkle:go cleanup        # remove orphan worktrees/branches
```

Every display ends with a `Next likely:` breadcrumb.