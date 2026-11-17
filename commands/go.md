---
description: Start here. Works out where your work stands and what to run next.
argument-hint: [status | "<request>"]
---

# GO Command — Single Entrypoint

The one command a team member needs to know. With no argument, `/sparkle:go` inspects discovery state and runs the right thing; `status` shows team status; a request in quotes goes to Scout. The commands it points at (`/sparkle:spec`, `/sparkle:build`, ...) can also be run directly.

---

## Entry

**Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`.** With no argument or
`status`, `/sparkle:go` is a query: it reports where work is, it does not move it. Given a request it
starts work, by running `/sparkle:build` with it. Deltas:

- Discovery fetches in the **background** and shows a "syncing…"
  indicator, displaying cached results immediately (`discovery.md` § Fetch
  Policy).
- The clean-tree check does not apply — bare `go` and `status` write nothing.

When `go` dispatches to a mutating command (build/reflect/close), that
command runs its own preflight — do not skip it on the grounds that this one
already ran. Discovery does not run twice in one session (`preflight.md` § When a
step does not apply); the rest of the preflight is about the work item, which `go` did not
resolve.

---

## Inference

**A request.** An argument that is not `status` is a request: run `/sparkle:build "<request>"`,
announcing it. Build's Scout step sends the request to Scout, exactly as if you had typed that
command. Whether an argument is a request is a fact about the arguments, not a reading of the words:
`go` does not look at what the request asks for, and does not pick a command from it.

A single bare word that is not `status` is not a request. It is most likely a typo, and a Scout run
costs more than a retry, so stop with the usage line (§ Usage).

**No argument: ask the plan view. Do not keep a routing table here.** Where a task stands is
worked out by `scripts/scout-ready.sh` from git: whether its branch exists, what its
task file says on that branch, and whether its close-out has landed. The rules for
the step it is at live in that script's header and are tested there; this file does
not restate them, so they cannot drift apart.

1. **Not on a task branch (`<type>/<slug>`)** → show team status
   (see `status` below), which ends with the next task to start from Scout's graphs. On `sparkle/admin`, show instead: "Currently editing
   roadmap; commit and push when ready (the rolling admin PR auto-updates)."

2. **On a work-item branch** → find the task's feature (the `feature:` line in the task
   file's frontmatter, read off the branch tip) and ask the plan view. The script takes
   a path, so materialize the feature file from `<metadata_branch>` first (the
   `sparkle/admin` tip for a graph pending merge):

   `show-at.sh` resolves the branch to a commit id and reads the file through that id: Git Bash rewrites a slashed name like `fix/x:path` into a Windows path.

   ```bash
   GRAPH=$(mktemp "${TMPDIR:-/tmp}/sparkle-graph.XXXXXX")
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<feat-slug>.md > "$GRAPH" || { rm -f "$GRAPH"; exit 1; }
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
     (`context/phase-gates.md § Phase Gate: /sparkle:build`, the phase-approvals check).
   - `build changes-requested <n>` — the human said no at phase `n`'s gate. Say so
     and ask what they want changed before running `/sparkle:build`.

   A row whose state is `closed` is a task whose close has run and whose pull request is open: say
   "closed, PR open — waiting on the merge" and run no command. Its dependents stay `blocked` until
   the merge lands.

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

**Domain routing is a considered non-goal, not a missing feature.** With no argument, this
inference routes on git and workflow *state* — never on user *intent*. There is deliberately
no front door that reads an arbitrary request and picks among the commands the way a
lead agent picks among domain specialists. A request given to `go` is passed on, not read: it
goes to `/sparkle:build` unread, which hands it to Scout. Staged software workflows are not parallel
domains the way support-agent categories are, so a deterministic state router is the
correct shape here (`docs/guiding-principles.md § Domain routing is deterministic` asks for exactly this to
be decided on purpose rather than left unexamined). Scout (`context/scout.md`) is the
one place intent is read: it turns a request into a graph of tasks that a human
approves, and this command routes on that graph and on git state, never on the request.

---

## `status` — Team-Aware Status

Also the default display when there is no in-flight context. Format:

```
[myrepo · main · 3 in-flight by team]

In-flight features:
  feat/newsletter-distribution        @Sarah   build phase 2/3   updated 2h ago
  feat/payment-integration            @Kevin   build gate 1      updated 4h ago   checks: failing: tests, lint
  fix/fix-auth-null-pointer           @you     close             updated 12m ago  checks: passing

Merge next:
  1. https://github.com/acme/myrepo/pull/231   fix/fix-auth-null-pointer   unblocks login-button, logout-button
  2. https://github.com/acme/myrepo/pull/241   sparkle/learning   learned rules take effect
  3. https://github.com/acme/myrepo/pull/240   sparkle/admin      graphs and bookkeeping land (12 changes since last review)

Pending review:
  sparkle:feature     feat/payment-integration #234      awaiting review

Admin branch: merged & deleted — will recreate fresh off main on the next admin op

Ready to start (from Scout's graphs):
  newsletter-distribution   subscriber-list-import   spec   (2 of 5 done)
  user-authentication       login-button             build  (3 of 4 done)

Sparkle profile:
  <scripts/quality-profile.sh's output, verbatim — `/sparkle:go status` only>

Next likely: /sparkle:build fix-auth-null-pointer (pick up where you left off)
```

- **In-flight features**: from the discovery index — every task branch, `<type>/<slug>` (local + remote). Owner and step come from the task's `in-progress` row (a `closed` row shows "closed, PR open" in place of a step) in `scripts/scout-ready.sh` (run as in the work-item-branch case under `§ Inference`; owner follows `context/discovery.md` § Owner Attribution); render the current git user as `@you`. A branch no graph lists shows its discovery owner and a blank step. Updated-ago is the branch's last commit date. When the row's eleventh column is not `-`, add `checks: <value>` after it, word for word (that case says what the values are); a branch no graph lists shows no checks.
- **Merge next** (above Pending review): the order to merge the open PRs in, so the person does not work it out. Skip the block when there is nothing to merge. Three kinds of line, in this order:
  1. The task PRs. From every `merge <slug> unblocks <slug,slug,...>` line `scripts/scout-ready.sh` printed (run as in Ready to start, for every feature; the script puts the task with the most waiting tasks first, so keep its order). Look up the PR with `gh pr list --state open --head <branch> --json number,url`, where `<branch>` is the fifth column of that slug's `closed` row, and print its link, the branch and `unblocks <slugs>`. A closed task that nothing waits on has no `merge` line and is not listed here: it stays in Pending review.
  2. The `sparkle/learning` PR, when open: `learned rules take effect`.
  3. The `sparkle/admin` PR, when open: `graphs and bookkeeping land`, then the count of commits since branch creation as `(N changes since last review)`.
  These stay separate PRs; Sparkle does not merge or combine them. A PR shown here is not repeated in Pending review. With no PR CLI, print the `merge` lines without links and leave out lines 2 and 3.
- **Pending review**: open sparkle PRs via the provider CLI, one `gh pr list --state open --label <name> --json number,title,headRefName` per `sparkle:*` label in `context/pr-conventions.md § Labels` (repeating `--label` in one call means AND, so one call per label). Skip the section silently if no PR CLI.
- **Admin branch line**: show a single standing line for the `sparkle/admin` lifecycle so a returning user never reads the post-merge deleted state as an error. Pick the one that applies:
  - rolling PR open → `Admin branch: sparkle/admin #<n> open — N changes pending review` (this is also the Merge next line; omit the duplicate line when shown there).
  - branch merged & deleted (no local/remote `sparkle/admin`, its last PR merged) → `Admin branch: merged & deleted — will recreate fresh off <metadata_branch> on the next admin op`.
  - never created yet → omit the line.
  Skip silently if no PR CLI (can't tell merged-vs-never).
- **Ready to start**: for every feature file on `<metadata_branch>` (and the `sparkle/admin` tip, for graphs pending merge) with `status: planned` or `in_progress` and a `tasks:` graph, run
  ```bash
  bash "${CLAUDE_PLUGIN_ROOT}/scripts/scout-ready.sh" --ref <metadata_branch> --base origin/<pr_target> <feature-file>
  ```
  and list each `ready` task, with the command that starts it (`spec` or `build`, the plan view's third column) and the feature's done count. A task with a branch is `in-progress` (or `closed`, once its close-out is on that branch and its pull request is open), never `ready`, so the in-flight list and this one do not overlap. When the script prints `together <slug,slug,...>` lines, add one line under the list: those ready tasks share no file, so they can be built at the same time. The script already holds each line to the graph's `max_parallel`, counting the tasks already in progress against it (a `closed` task does not count), and prints none when that leaves room for fewer than two, so the line shows the most the plan allows (one at a time is always fine; `docs/user-guide.md` § Running Scout's plan). Git answers this; nothing records it. Omit the section when there are none.
- **Sparkle profile** (`/sparkle:go status` only): run, from the project root,
  ```bash
  Q=$(mktemp "${TMPDIR:-/tmp}/sparkle-quality.XXXXXX")
  bash "${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh" . "$Q" &&
  bash "${CLAUDE_PLUGIN_ROOT}/scripts/quality-profile.sh" --ref <metadata_branch> --quality "$Q" --as-of "$(date -u +%Y-%m-%d)" 2>&1
  ```
  (`judged-quality.sh` writes the `quality.md` the project is judged by, the metadata branch's and not the checkout's own; if it exits 2, paste its one-line message and skip the table) and paste what the profile script prints, word for word (`--as-of` is today's UTC date: a nightly or weekly reading is judged by its age against it, and the script reads no clock; `docs/quality-programme-design.md § Scheduled readings get a home`): where the whole project stands on every quality dimension it chose, from the task files on `<metadata_branch>` (no `--task`: status is about the project, not one task; `docs/quality-programme-design.md § The sparkle profile, first part`). Nothing is summarised, reordered or added — there is no overall score. A project with no `.sparkle/quality.md` gets the registry's default topology, and one with no task file yet prints every chosen dimension hollow ("Readings from 0 task file(s)"); both are the script's to say, not a reason to leave the section out. Exit 1 (a task file's evidence lines on `<metadata_branch>`, or `quality.md`, fail their check) → paste its FAIL lines in place of the table; `go` is a query and fixes nothing, so they stay on screen until the file they name is fixed. Exit 2 (it could not run, e.g. `<metadata_branch>` not found) → paste its one line. Never hand-write the table, and never drop it silently. Bare `/sparkle:go` shows the status display without this section: the script reads every task file on the branch (about 6 s plus 0.75 s per task file on Windows, measured 2026-11-05), too slow for the command run most often.
- **Next likely**: the current user's most recently updated in-flight branch → the command its step names (the work-item-branch case under `§ Inference`); with no in-flight work of their own → the first ready task: `/sparkle:build <task-slug>` (the task drops spec) or `/sparkle:spec <task-slug>` (it keeps spec); with nothing ready either → `/sparkle:spec "<your idea>"` (and `/sparkle:build "<request>"` as a second option, for a quick fix).

---

## Usage

```
/sparkle:go                # infer: status, or next step for the current branch
/sparkle:go status         # team-aware status display, with the sparkle profile
/sparkle:go "<request>"    # Scout splits the request into tasks, as /sparkle:build "<request>" does
```

A lone word that is not `status` stops with this block, so a typo does not start a Scout run.
Before the block, say what happened, then end with the fix:

```
"<word>" is not a command go knows, and one word is not a request. [unknown argument]
<the usage block above>
Fix: /sparkle:go status, or put the request in quotes: /sparkle:go "<request>"
```

Every display ends with a `Next likely:` breadcrumb.