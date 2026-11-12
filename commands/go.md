---
description: Start here. Works out where your work stands and what to run next.
argument-hint: [continue | status | cd <slug> | cleanup]
---

# GO Command — Single Entrypoint

The one command a team member needs to know. With no argument, `/sparkle:go` inspects discovery state and runs the right thing; subcommands cover team status, worktree navigation, and cleanup. The commands it points at (`/sparkle:spec`, `/sparkle:build`, ...) can also be run directly.

---

## Entry

**Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`.** `/sparkle:go`
is a query — it reports where work is, it does not move it. Deltas:

- Discovery fetches in the **background** and shows a "syncing…"
  indicator, displaying cached results immediately (`discovery.md` § Fetch
  Policy). `--offline` skips it with a `WARNING: cached refs only` banner.
- The clean-tree check does not apply — bare `go` and `status` write nothing.
- `cleanup` is the exception: it performs worktree cleanup, so it runs the
  full preflight.

When inference dispatches to a mutating command (build/reflect/close), that
command runs its own preflight — do not skip it on the grounds that this one
already ran. Discovery does not run twice in one session (`preflight.md` § When a
step does not apply); the rest of the preflight is about the work item, which `go` did not
resolve.

---

## Inference (no argument)

**Ask the plan view. Do not keep a routing table here.** Where a task stands is
worked out by `scripts/scout-ready.sh` from git: whether its branch exists, what its
task file says on that branch, and whether its close-out has landed. The rules for
the step it is at live in that script's header and are tested there; this file does
not restate them, so they cannot drift apart.

1. **Not on a `feature/<slug>` branch** → show team status
   (see `status` below), which ends with the next task to start from Scout's graphs. On `chore/sparkle-admin`, show instead: "Currently editing
   roadmap; commit and push when ready (the rolling admin PR auto-updates)."

2. **On a work-item branch** → find the task's feature (the `feature:` line in the task
   file's frontmatter, read off the branch tip) and ask the plan view. The script takes
   a path, so materialize the feature file from `<metadata_branch>` first (the
   `chore/sparkle-admin` tip for a graph pending merge):

   ```bash
   GRAPH=$(mktemp "${TMPDIR:-/tmp}/sparkle-graph.XXXXXX")
   git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md > "$GRAPH"
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/scout-ready.sh" --ref <metadata_branch> \
     --base origin/<pr_target> --checks --outcomes --as-of "$(date -u +%F)" \
     "$GRAPH"
   ```

   Print the task's row, and any `warning:` line the script printed (two tasks that share a file with no
   order between them): say it in one sentence. Its seventh column is the step (columns are only ever
   appended, so count from the left), and the step's first word is the command: run `/sparkle:<first word> <slug>`, announcing it and why. Two steps
   are not dispatched as they stand:
   - `build missing-evidence <n>` — phase `n` was ticked built with no Trust Ledger
     block, so nothing shows its verifier, standards and adversarial steps ran. Tell
     the human; `/sparkle:build` would refuse it at its phase gate
     (`phase-gates.md` § build, check 4).
   - `build changes-requested <n>` — the human said no at phase `n`'s gate. Say so
     and ask what they want changed before running `/sparkle:build`.

   The row's eleventh column (filled because of `--checks`, which asks GitHub through `gh`,
   twice per in-progress task) is what the branch's pull request checks say: `passing`,
   `failing: <check names>`, `pending`, or `unknown — <why>` (the script's header says
   when each is printed). Show it as `checks: <value>` under the row; `-` (no open pull
   request) shows nothing. It is a fact for the human, not a step: it does not change
   which command runs, and `go` never says checks pass from anything but that column.

   **When the value starts `failing:`, offer the repair, and run it only on a yes.** Print, under
   the `checks:` line:

   ```
   repair: /sparkle:build <slug> --ci-repair   (up to 3 attempts; context/ci-repair.md)
   ```

   The command is the same for a task that keeps `spec` and one that drops it. `go` does not run the
   gate or fetch a log itself: it is a query, and `scripts/ci-repair-gate.sh` is the repair's first
   step, where its answer (a block, or nothing to repair) is read. Only a `failing:` value gets the
   offer: `pending` is waiting, not failing, and `unknown` is not claimed. Do not poll: the human
   runs `go` again after the push.

   The twelfth column (filled because of `--outcomes`, git only, judged against the UTC date
   passed) is what git recorded after a closed task merged, from `scripts/outcome-git.sh`:
   `reverted — …`, `refixed — …`, `reverted,refixed — …`, `clean — …`, `open — …`,
   `unknown — …` or `not-closed — …` (the script's header says when each is printed). For
   each of the feature's rows where it is not `-`, show `outcome <slug>: <value>` under the
   task's row, word for word. A reverted task's row reads `ready` again (the revert deleted its
   close-out), and this line is why. It is a fact for the human, not a step: it changes no
   command, and `go` never calls a task's work right or wrong from anything but that column.

3. **The task is in no feature's graph** (it was started before Scout, or outside
   Sparkle) → fall back to team status and say why. Do not infer a step from prose.

Announce dispatches with the step, not just the command:

```
fix-auth-null-pointer · build phase 2/3 → running /sparkle:build fix-auth-null-pointer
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
  feature/newsletter-distribution     @Sarah   build phase 2/3   updated 2h ago
  feature/payment-integration         @Kevin   build gate 1      updated 4h ago   checks: failing: tests, lint
  feature/fix-auth-null-pointer       @you     close             updated 12m ago  checks: passing

Pending review:
  sparkle:feature     feature/payment-integration #234   awaiting review
  sparkle:chore-admin chore/sparkle-admin #240           12 changes since last review

Admin branch: merged & deleted — will recreate fresh off main on the next admin op

Ready to start (from Scout's graphs):
  newsletter-distribution   subscriber-list-import   spec   (2 of 5 done)
  user-authentication       login-button             task   (3 of 4 done)

Sparkle profile:
  <scripts/quality-profile.sh's output, verbatim — `/sparkle:go status` only>

Next likely: /sparkle:go continue (pick up your fix-auth-null-pointer)
```

- **In-flight features**: from the discovery index — every `feature/*` branch (local + remote). Owner and step come from the task's `in-progress` row in `scripts/scout-ready.sh` (run as in Inference step 2; owner follows `context/discovery.md` § Owner Attribution); render the current git user as `@you`. A branch no graph lists shows its discovery owner and a blank step. Updated-ago is the branch's last commit date. When the row's eleventh column is not `-`, add `checks: <value>` after it, word for word (Inference step 2 says what the values are); a branch no graph lists shows no checks.
- **Pending review**: open sparkle PRs via the provider CLI, one `gh pr list --state open --label <name> --json number,title,headRefName` per `sparkle:*` label in `pr-conventions.md` § 2.5 (repeating `--label` in one call means AND, so one call per label). For the rolling admin PR, show the count of commits since branch creation as "N changes since last review". Skip the section silently if no PR CLI.
- **Admin branch line**: show a single standing line for the `chore/sparkle-admin` lifecycle so a returning user never reads the post-merge deleted state as an error. Pick the one that applies:
  - rolling PR open → `Admin branch: chore/sparkle-admin #<n> open — N changes pending review` (this is also the Pending-review row; omit the duplicate line when shown there).
  - branch merged & deleted (no local/remote `chore/sparkle-admin`, its last PR merged) → `Admin branch: merged & deleted — will recreate fresh off <metadata_branch> on the next admin op`.
  - never created yet → omit the line.
  Skip silently if no PR CLI (can't tell merged-vs-never).
- **Ready to start**: for every feature file on `<metadata_branch>` (and the `chore/sparkle-admin` tip, for graphs pending merge) with `status: planned` or `in_progress` and a `tasks:` graph, run
  ```bash
  bash "${CLAUDE_PLUGIN_ROOT}/scripts/scout-ready.sh" --ref <metadata_branch> --base origin/<pr_target> <feature-file>
  ```
  and list each `ready` task, with the command that starts it (`spec` or `task`, the plan view's third column) and the feature's done count. A task with a branch is `in-progress`, never `ready`, so the in-flight list and this one do not overlap. Git answers this; nothing records it. Omit the section when there are none.
- **Sparkle profile** (`/sparkle:go status` only): run, from the project root,
  ```bash
  bash "${CLAUDE_PLUGIN_ROOT}/scripts/quality-profile.sh" --ref <metadata_branch> --as-of "$(date -u +%Y-%m-%d)" 2>&1
  ```
  and paste what it prints, word for word (`--as-of` is today's UTC date: a nightly or weekly reading is judged by its age against it, and the script reads no clock; `docs/quality-programme-design.md` § 46): where the whole project stands on every quality dimension it chose, from the task files on `<metadata_branch>` (no `--task`: status is about the project, not one task; `docs/quality-programme-design.md` § 22). Nothing is summarised, reordered or added — there is no overall score. A project with no `.sparkle/quality.md` gets the registry's default topology, and one with no task file yet prints every chosen dimension hollow ("Readings from 0 task file(s)"); both are the script's to say, not a reason to leave the section out. Exit 1 (a task file's evidence lines on `<metadata_branch>`, or `quality.md`, fail their check) → paste its FAIL lines in place of the table; `go` is a query and fixes nothing, so they stay on screen until the file they name is fixed. Exit 2 (it could not run, e.g. `<metadata_branch>` not found) → paste its one line. Never hand-write the table, and never drop it silently. Bare `/sparkle:go` and `continue` show the status display without this section: the script reads every task file on the branch (about 6 s plus 0.75 s per task file on Windows, measured 2026-11-05), too slow for the command run most often.
- **Next likely**: the current user's most recently updated in-flight branch → `/sparkle:go continue`; with no in-flight work of their own → the first ready task: `/sparkle:build <task-slug>` (the task drops spec) or `/sparkle:spec <task-slug>` (it keeps spec); with nothing ready either → `/sparkle:spec "<your idea>"` (and `/sparkle:build "<request>"` as a second option, for a quick fix).

---

## `continue`

Pick up the user's own most recently updated in-flight feature: pick the in-flight branch whose owner is the current git user with the newest commit date, then apply the Inference steps above to it (cd guidance + dispatch). If the user has no in-flight work, show team status.

A session that stopped partway leaves its branch as it was, and the step is read from what is on the branch, so the same query names where to carry on. Sparkle keeps no separate record of where a session stopped (ROADMAP.md Phase 97).

---

## `cd <slug>`

Print the worktree path for the slug so the user can jump there:

1. Take `<slug>` from the argument.
2. Find the worktree via `git worktree list --porcelain` (branch `feature/<slug>`).
3. Found → print:
   ```
   cd <worktree-path>
   ```
   (Slash commands can't change your shell's directory — copy the line, or use the `bcd <slug>` shell helper documented in the README.)
4. Branch exists but no worktree → offer to create one under the root `scripts/worktree-root.sh` gives, per `${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` §Worktree Location.
5. Nothing matches → list in-flight slugs from discovery.

---

## `cleanup`

Remove orphans left behind by merged/abandoned work. **Never touches branches listed in `protected_branches`.**

1. **Worktree without a branch** (branch deleted): `git worktree remove <path>` then `git worktree prune`.
2. **Branch without a worktree, fully merged into `metadata_branch`** (`git branch --merged <metadata_branch>` among `feature/*`/`chore/sparkle-*`): offer to delete (`git branch -d`); list-and-confirm before deleting, never force-delete unmerged branches.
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
/sparkle:go continue       # pick up your most recent in-flight feature
/sparkle:go status         # team-aware status display, with the sparkle profile
/sparkle:go cd fix-auth    # print the worktree path to jump to
/sparkle:go cleanup        # remove orphan worktrees/branches
```

Every display ends with a `Next likely:` breadcrumb.