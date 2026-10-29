---
description: Start here. Works out where your work stands and what to run next.
argument-hint: [continue | status | cd <slug> | cleanup]
---

# GO Command — Single Entrypoint

The one command a team member needs to know. With no argument, `/sparkle:go` inspects discovery state and runs the right thing; subcommands cover team status, worktree navigation, and cleanup. The original commands (`/sparkle:task`, `/sparkle:plan`, `/sparkle:build`, ...) remain as explicit aliases for muscle memory and scripting.

---

## Entry

**Run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`.** `/sparkle:go`
is a query — it reports where work is, it does not move it — so it **records no
provenance** (`entry-lane.md` § The lane is per-invocation). Deltas:

- `entry.discovery-check` fetches in the **background** and shows a "syncing…"
  indicator, displaying cached results immediately (`discovery.md` § Fetch
  Policy). `--offline` skips it with a `WARNING: cached refs only` banner.
- `entry.clean-tree-check` skips — bare `go` and `status` write nothing.
- `cleanup` is the exception: it performs `land.worktree-clean`, so it runs the
  full lane and records that node.

When inference dispatches to a mutating command (build/reflect/archive), that
command runs its own entry lane — do not skip it on the grounds that this one
already ran. `entry.discovery-check`'s `skip_when: discovery_ran_this_session`
covers the fetch; the rest of the lane is about the work item, which `go` did not
resolve.

---

## Inference (no argument)

**Ask the graph. Do not keep a routing table here.** Guidance is derived from
`graph/workflow-graph.yaml` plus the item's own ledger, per
`${CLAUDE_PLUGIN_ROOT}/context/workflow-graph.md`. This used to be a five-row table
whose own footnote said "if a future command changes a status token, update this
table in lockstep" — a hand-maintained mirror of machine-readable truth, and the
reason guidance could only ever be command-granular.

1. **Not on a `feature/<slug>` or `task/<slug>` branch** → show team status
   (see `status` below), which ends with the next task to start from Scout's graphs. On `chore/sparkle-admin`, show instead: "Currently editing
   roadmap; commit and push when ready (the rolling admin PR auto-updates)."

2. **On a work-item branch** → read the position and the next step:

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/workflow-position.sh" .sparkle/tasks/<slug>.md
   ```

   Print that report verbatim — it *is* the answer to "where am I / what's next /
   what's left / where do I go back to". Then dispatch the command it names:

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/workflow-position.sh" .sparkle/tasks/<slug>.md --mode command
   ```

   - Exit 0 → run that command for `<slug>`, announcing it and why.
   - Exit 1 → a fork decides first, and the report already lists the ways out and
     what decides each. Ask the user to choose rather than guessing; a fork with a
     `human` decider is a decision that belongs to them.

3. **The item has no `## Workflow Provenance` section** (it predates the graph, or
   was started outside Sparkle) → fall back to team status and say why. Do not
   infer a position from prose.

Reading the task file off the branch tip (`git show <branch>:.sparkle/tasks/<slug>.md`)
is fine when the worktree is not checked out; pass the extracted file to the script.

Announce dispatches with the position, not just the verdict:

```
fix-auth-null-pointer · build.phase-each (6 of 16) → running /sparkle:build fix-auth-null-pointer
```

**Domain routing is a considered non-goal, not a missing feature.** This inference
routes on git and workflow *state* — never on user *intent*. There is deliberately
no front door that takes an arbitrary request and picks among the commands the way a
lead agent picks among domain specialists. Staged software workflows are not parallel
domains the way support-agent categories are, so a deterministic state router is the
correct shape here (`docs/guiding-principles.md` Lens 2 §1 asks for exactly this to
be decided on purpose rather than left unexamined). Scout (`context/scout.md`) is the
one place intent is read: it turns a request into a graph of tasks that a human
approves, and this command routes on that graph and on git state, never on the request.

---

## `status` — Team-Aware Status

Also the default display when there is no in-flight context. Format (spec §8):

```
[myrepo · main · 3 in-flight by team]

In-flight features:
  feature/newsletter-distribution     @sarah   build.phase-each 6/16   updated 2h ago
  feature/payment-integration         @kevin   spec.plan-gate 4/16   updated 4h ago
  feature/fix-auth-null-pointer       @you     build.build 7/16        updated 12m ago

Pending review:
  [sparkle:feature] feature/payment-integration #234   awaiting review
  [sparkle:chore-admin] chore/sparkle-admin #240        12 changes since last review

Admin branch: merged & deleted — will recreate fresh off main on the next admin op

Ready to start (from Scout's graphs):
  newsletter-distribution   subscriber-list-import   route full   (2 of 5 done)
  user-authentication       login-button             route fast   (3 of 4 done)

Next likely: /sparkle:go continue (resume your fix-auth-null-pointer)
```

- **In-flight features**: from the discovery index — every `feature/*`/`task/*` branch (local + remote), owner = most recent committer (`git log -1 --format='%an' <branch>`; render the current git user as `@you`), position from `scripts/workflow-position.sh` against the branch-tip task file (blank for items with no ledger), updated-ago from the last commit date.
- **Pending review**: open sparkle PRs via the provider CLI, e.g. `gh pr list --state open --search "[sparkle:" --json number,title,headRefName`. For the rolling admin PR, show the count of commits since branch creation as "N changes since last review". Skip the section silently if no PR CLI.
- **Admin branch line**: show a single standing line for the `chore/sparkle-admin` lifecycle so a returning user never reads the post-merge deleted state as an error. Pick the one that applies:
  - rolling PR open → `Admin branch: chore/sparkle-admin #<n> open — N changes pending review` (this is also the Pending-review row; omit the duplicate line when shown there).
  - branch merged & deleted (no local/remote `chore/sparkle-admin`, its last PR merged) → `Admin branch: merged & deleted — will recreate fresh off <metadata_branch> on the next admin op`.
  - never created yet → omit the line.
  Skip silently if no PR CLI (can't tell merged-vs-never).
- **Ready to start**: for every feature file on `<metadata_branch>` (and the `chore/sparkle-admin` tip, for graphs pending merge) with `status: planned` or `in_progress` and a `tasks:` graph, run
  ```bash
  bash "${CLAUDE_PLUGIN_ROOT}/scripts/scout-ready.sh" --ref <metadata_branch> <feature-file>
  ```
  and list each `ready` task that has no in-flight branch yet, with its route and the feature's done count. Git answers this; nothing records it. Omit the section when there are none.
- **Next likely**: the current user's most recently updated in-flight branch → `/sparkle:go continue`; with no in-flight work of their own → the first ready task: `/sparkle:task <task-slug>` (route fast) or `/sparkle:plan <task-slug>` (route full); with nothing ready either → `/sparkle:task "<request>"`.

---

## `continue`

Resume the user's own most recently updated in-flight feature: pick the in-flight branch whose last committer is the current git user with the newest commit date, then apply the Inference steps above to it (cd guidance + dispatch). If the user has no in-flight work, show team status.

An item whose last ledger entry is `entered` with no `completed` was interrupted mid-node; `workflow-position.sh` says so and names the node to resume at. Resumption needs no separate check — it is the same query.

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