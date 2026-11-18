# Branch Routing — Where Sparkle Writes Land

Sparkle never commits or merges locally into a **protected** branch. **This is the canonical statement of the protected-branch rule** — every other file calls it "the protected-branch rule" and points here, not repeating the sentence. Enforced by `hooks/protected-branch-guard.sh` (a `PreToolUse` hook, no override) as a local backstop — it refuses `git commit`, `merge`, `revert`, `cherry-pick`, `am`, a `git pull` that can create a merge commit, and a `git pull` that names any branch but the current one's own (`--ff-only` and `--rebase` included) while the target branch is protected (a fast-forward or `--rebase` pull of the branch's own upstream is allowed), judged on the branch an earlier `git checkout`/`git switch` in the same command moves to; not a replacement for GitHub branch protection, since Sparkle is installed into downstream repos whose server-side configuration it cannot assume. Every Sparkle write happens on a routed branch, and **the file's taxonomy bucket** (below) decides which target it reaches: work-specific artifacts ride the code to `pr_target`; global Core State flows to `metadata_branch`, through a PR, as the Routing Table and Auto-Branching Sequence below describe.

`metadata_branch`, `protected_branches`, and `pr_target` come from `.sparkle/sparkle-config.md`.

---

## Sparkle File Taxonomy

Every Sparkle path falls into **exactly one** bucket. This is the authoritative anti-confusion table: when an agent is unsure what to branch off or where a write lands, classify the file here first. Commands and the project `CLAUDE.md` point here.

| Bucket | Files | Base ref / lives on → flows to | Why |
|---|---|---|---|
| **Core State** (global, cross-task truth) | `sparkle-config.md`, `profile.md`, `roadmap/**`, `agent-rules/**` (incl. `_learned/**`), `agent-rules-index.md`, `completed/**`, `c4/**`, `ux-patterns.md`, `e2e-config.md` | base `origin/<metadata_branch>` → `metadata_branch` via `sparkle/admin` (or `sparkle/ignite`); learned rules, the rules index and `completed/<slug>-sparkle-findings.md` via `sparkle/learning` | True regardless of any one task; the shared baseline every command reads via `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> …` |
| **Work-Specific** (one task's artifacts) | `tasks/<slug>.md`, `design/<slug>-*.md`, `reflection/<slug>-*.md`; `bug-hunt/bug-hunt-<date>.md` | base `origin/<pr_target>` → `pr_target` riding `<type>/<slug>` with the code diff; a hunt document rides `sparkle/bug-hunt-<date>` with the gated tests it describes | Only meaningful for this task or this hunt; belongs with the code diff it describes, reviewed in the same PR |

**Collapse rule (single-branch projects):** when `pr_target == metadata_branch` (the `/sparkle:ignite` default — no separate `dev`), both buckets resolve to the same branch and target. Every split below collapses to today's single-PR behavior with **zero** regression. The split only materializes when a project promotes through a distinct `pr_target` (e.g. `dev`). Learned rules are the exception: they ride the rolling `sparkle/learning` PR in both setups, never a task PR (`${CLAUDE_PLUGIN_ROOT}/context/learning.md`).

### Base Ref by Bucket

The base ref a branch is cut from — and therefore the baseline for every "what did this branch add" computation (rebase target, diff range, `git log A..B` range, owner attribution, merged-detection) — follows the bucket of the work the branch carries:

| Branch | Base ref | Rationale |
|---|---|---|
| `<type>/<slug>`, a task branch: `<type>` is the task's `type` in Scout's graph (`feat`, `fix`, `refactor`, ... `taxonomy://SCOUT_TASK_FIELDS` TYPE VALUES) | `origin/<pr_target>` | Work-Specific + code; keeps the branch current with the code line it merges into, so the diff is meaningful |
| `sparkle/admin`, `sparkle/ignite`, `sparkle/learning`, by exact name | `origin/<metadata_branch>` | Pure Core State. These three names are Sparkle's own branches; `sparkle` is not a task type, so no `<type>/<slug>` can be one of them |
| `sparkle/bug-hunt-<date>`, `sparkle/docs-review-<date>`: the branches of `/sparkle:bug-hunt` and `/sparkle:docs-review`, each ending in one PR. `<date>` is `date -u +%Y-%m-%d`; a second run the same day takes `<date>-2`, `-3`, the first for which neither the local nor the origin branch exists. A hunter's own area branch, `sparkle/bug-hunt-<date>-<area-slug>`, is cut from the hunt branch's base and merged into it by the session | `origin/<pr_target>`; with no `.sparkle/sparkle-config.md`, the branch `origin/HEAD` points at (`git symbolic-ref --short refs/remotes/origin/HEAD`). With neither, the command stops: `origin/HEAD is not set. [NO DEFAULT BRANCH]`, `Fix: run git remote set-head origin --auto` | Work-Specific: the gated tests and the hunt document, or the doc edits, reviewed as code. Not Core State, so not `origin/<metadata_branch>`. `sparkle` is not a task type, so no `<type>/<slug>` is one of these and no task gate (`hooks/task-commit-guard.sh`, `hooks/protected-branch-guard.sh`'s rolling-branch force-push rule) fires on them. Never a protected branch |
| `sparkle-readings` | none: an orphan branch | Scheduled quality readings only (`readings/<id>.tsv`), appended by `scripts/readings-record.sh` from a generated scheduled workflow and pushed straight to it. Never protected, never merged, never a PR; no command checks it out or rebases onto it (`docs/quality-programme-design.md § Scheduled readings get a home`) |

Which branches are task branches is one script's answer, `scripts/lib/task-branch.sh`: the scripts and hooks ask it (commit-guard's `workers-dispatched` to `tests-proven` checks run on every task branch, whatever its type), and a model never keeps a second list.

Any range/diff/merged check **must** use the branch's own base ref. Using `metadata_branch` as the baseline for a `<type>/*` branch based on `pr_target` would wrongly count all of `pr_target`'s lead over `metadata_branch` as branch-unique (skewing scope diffs and owner attribution). When collapsed, both refs are identical, so this is invisible.

---

## Routing Table

| Operation | Branch (base ref) | PR target |
|---|---|---|
| `/sparkle:ignite` | `sparkle/ignite` (off `origin/<metadata_branch>`) | `metadata_branch` |
| `/sparkle:build <task-slug>` (a task that drops `spec`) | `<type>/<slug>` (created at build time, off `origin/<pr_target>`) | `pr_target` |
| `/sparkle:spec <task-slug>` | `<type>/<slug>` (created at spec time off `origin/<pr_target>`, holds the spec and plan, then the implementation) | `pr_target` |
| `/sparkle:spec`, `build`, `reflect` | the active `<type>/<slug>` branch | (no PR yet) |
| `/sparkle:close` (Work-Specific: code, `tasks/<slug>.md` COMPLETE marker, `design/`, `reflection/`) | the active `<type>/<slug>` branch | `pr_target` (PR opened or extended) |
| `/sparkle:close` (Core State bookkeeping: `completed/<slug>-closeout.md`, `futures-ledger.md`, `roadmap/<feat>` status) | **`sparkle/admin`** when split; rides the task branch when collapsed | `metadata_branch` (admin PR) when split |
| The learning step, from `/sparkle:close` and `/sparkle:reflect` (`_learned/**`, `agent-rules-index.md`, `completed/<slug>-sparkle-findings.md`; `context/learning.md`) | **`sparkle/learning`** (long-lived rolling, off `origin/<metadata_branch>`), collapsed or split | `metadata_branch` (learning PR) |
| `/sparkle:roadmap *` (all admin operations) | **`sparkle/admin`** (long-lived rolling, off `origin/<metadata_branch>`) | `metadata_branch` |
| Scout's graph (`roadmap/<feat-slug>.md` `tasks:`, plus `design/<feat-slug>-design.md` from `/sparkle:spec`) — whichever command ran Scout | **`sparkle/admin`** | `metadata_branch` |
| `/sparkle:verify`'s first-run setup (`e2e-config.md`, the `## E2E` section of `sparkle-config.md`, the `ux-patterns.md` draft: `context/verify/e2e-init.md`, `context/verify/ux-ingest.md`), committed from the primary checkout while the task's worktree carries on | **`sparkle/admin`**, never the task's branch | `metadata_branch` |
| `/sparkle:bug-hunt`: the gated repro tests, the shared gate file and the hunt document (`.sparkle/bug-hunt/bug-hunt-<date>.md`; with no `.sparkle/`, `<plans folder>/bug-hunt-<date>.md`, the first of `docs/plans/`, `docs/plan/`, `plans/`, `notes/` that exists, else `docs/plans/`, created) | **`sparkle/bug-hunt-<date>`** (off `origin/<pr_target>`, or `origin/HEAD` with no `.sparkle/`), in a worktree at `<worktree_root>/sparkle-bug-hunt-<date>` | `pr_target` (the hunt PR) |
| `/sparkle:docs-review`: the doc edits, one commit per decision | **`sparkle/docs-review-<date>`** (off the same base), in a worktree at `<worktree_root>/sparkle-docs-review-<date>` | `pr_target` (the docs-review PR) |
| `/sparkle:docs-review`'s marks in `roadmap/doc-drift.md` (`dismissed: fixed by /sparkle:docs-review <YYYY-MM-DD>` under each fixed mismatch; the bullet text stays) | **`sparkle/admin`** when split (Core State bookkeeping, as close's is); rides `sparkle/docs-review-<date>` when collapsed | `metadata_branch` (admin PR) when split |
| Other Sparkle-writing commands (`/sparkle:c4`, E2E artifacts when `artifact_git_policy: commit`) | `sparkle/admin` (off `origin/<metadata_branch>`) | `metadata_branch` |

> **Close-out bookkeeping splits into two PRs only when `pr_target != metadata_branch`.** The task PR (to `pr_target`) carries the code + Work-Specific docs; a second commit on the rolling `sparkle/admin` PR carries the Core State bookkeeping to `metadata_branch`. When collapsed, the bookkeeping rides the task PR. Either way, the task's learned rules and Sparkle findings go on the rolling learning PR. See `${CLAUDE_PLUGIN_ROOT}/commands/close.md` § Route Bookkeeping by Taxonomy Bucket.

---

## Auto-Branching Sequence

For protected-branch projects, every mutating command begins:

```
1. Run discovery (${CLAUDE_PLUGIN_ROOT}/context/discovery.md)
2. Determine target branch from operation type (table above)
3. If target branch doesn't exist locally: branch off its base ref per
   § Base Ref by Bucket (task branch → origin/<pr_target>; the two admin branches →
   origin/<metadata_branch>) with `git switch --no-track -c <branch> <base ref>`
   (a branch cut from `origin/<base>` otherwise tracks it, and a plain `git push` from the
   task would aim at the base branch)
4. Make writes
5. Commit with conventional message
6. Push to origin with `git push -u origin <branch>`, so the branch tracks its own origin copy
   If the push is rejected non-fast-forward (a concurrent writer pushed first):
     a. `git pull --rebase origin <branch>`  — rebases YOUR own un-pushed commits
        onto the shared branch tip. This keeps the *shared* history append-only;
        it never rewrites or force-pushes commits another writer already pushed.
     b. Re-run the clean-tree gate if the rebase touched Sparkle files; on a
        rebase conflict, HALT with "Another writer pushed to <branch> first and the rebase hit a conflict. [REBASE CONFLICT]" and "Fix: resolve the conflict in the rebase, `git rebase --continue`, and run the command again." (do not auto-resolve).
     c. Re-push. Repeat a–c if it races again.
7. If branch has no open PR: provision this PR's category label, then open the PR
   via gh with `--label`. Provision first — `gh` silently drops `--label`
   for a non-existent label (see `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md`
   § Label provisioning). Task branches (every type) → `sparkle:feature`; the rolling
   admin branch → `sparkle:admin`; a hunt branch → `sparkle:bug-hunt`; a docs-review branch → `sparkle:docs-review`.
   If branch has an open PR: PR auto-updates from the new push (ensure the label
   is present; attach it if missing).
8. Print PR URL
```

PR title/body/label conventions: `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md`.

---

**If the PR CLI (`gh`) is missing or unauthenticated**: halt before opening the PR and leave the branch pushed. Print "The PR tool is missing or not signed in, so no PR was opened. [PR CLI NOT AVAILABLE]" and "Fix: open the PR yourself: <branch URL>" (or sign in to `gh` and run the command again). **Never silently fall back to a direct commit on a protected branch.**

---

## Rolling `sparkle/admin` PR

A single long-lived branch absorbs every admin operation (roadmap edits, version management, learning curation, etc.) so 20–50 admin PRs/week collapse into a handful:

- **Append-only commits** — never rebase or force-push *commits already pushed to* the shared rolling branch. Each admin operation is a single commit with a clear message; the PR accumulates commits between merges.
  - **Exception — your own un-pushed commits**: if your push is rejected non-fast-forward, `git pull --rebase origin sparkle/admin` to replay *your local, not-yet-shared* commit(s) on top of the new tip, then re-push (the push step of `§ Auto-Branching Sequence`). This is the sanctioned recovery: it leaves the shared, already-pushed history untouched and append-only. The prohibition is on rewriting *shared* history, not on rebasing commits only you hold.
- **PR description auto-updates** with a running list of changes since branch creation:
  ```
  ## Changes
  - Created roadmap feature: newsletter-distribution
  - Moved feature payment-integration to v1.1
  - ...
  ```
- **Cadence**: review-and-merge happens on demand or on the team's preferred rhythm (e.g., end of day). The PR is *expected* to stay open and accumulate.
- **Post-merge (idempotent re-creation)**: after the PR merges, the branch is reset to the new `metadata_branch` HEAD and a fresh PR opened. With N writers this must be a create-or-attach, not an unconditional reset, or two writers both reset and open duplicate/divergent PRs. At discovery, when the remote `sparkle/admin` PR is merged/closed:
  1. `git fetch origin --prune`, then check whether a *new* `origin/sparkle/admin` already exists (a concurrent writer re-created it).
  2. **If it exists** — attach: branch off / fast-forward to `origin/sparkle/admin` and append your commit (use the rebase-own-commits recovery if your push races).
  3. **If it does not exist** — you are the first writer: reset the branch to `origin/<metadata_branch>` HEAD, push (which creates it), and open the fresh PR. A later non-fast-forward rejection means someone beat you to it; fall back to attaching.

  The opened-PR check is keyed on the remote branch, so the second writer finds the just-created PR and extends it rather than opening a duplicate.

## Rolling `sparkle/learning` PR

The learning step (`${CLAUDE_PLUGIN_ROOT}/context/learning.md`) writes proposed learned rules, the
rules index and each task's Sparkle findings file here, so they never ride a task PR. It follows
every rule of the rolling admin PR above: append-only commits (the same own-commits recovery),
the same post-merge re-creation, keyed on `sparkle/learning`. Two things differ: its PR body
follows `context/pr-conventions.md § The PR body`, so `scripts/pr-body-guard.sh` checks it (`learned-review` needs the
`REVIEW: learned rules` line), and its label is `sparkle:learning-consolidation`. A rule in it
takes effect only when the PR merges.

---

## Sparkle's Own Branches and Worktrees

Spinning a worktree for a one-file admin edit is heavyweight. Writes to Sparkle's own branches (`sparkle/admin`, `sparkle/ignite`, `sparkle/learning`) skip worktrees and use stash-around-checkout in the primary checkout:

```
1. git stash push --include-untracked   (only if the working tree is dirty with NON-Sparkle changes;
                                         dirty Sparkle state already halted the command — the clean-tree rule)
2. git checkout <sparkle-branch>        (create off origin/<metadata_branch> if missing)
3. write → commit → push
4. git checkout <previous branch>
5. git stash pop                        (if stashed in 1)
```

Worktrees are reserved for task branches, `<type>/<slug>` (`scripts/worktree-setup.sh` refuses any other branch; see `${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` § Worktree Operations for worktree mechanics and where the worktree root comes from). The one exception is the two sweep branches, `sparkle/bug-hunt-<date>` and `sparkle/docs-review-<date>`: each does a long run of work and commits, so it takes a worktree, made with `git worktree add -b <branch> <path> <base>` because `worktree-setup.sh` refuses a branch that is not a task's.