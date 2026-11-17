# Discovery — In-Flight Work Index

Helper utility that builds an in-memory index of all in-flight sparkle work from git refs. Git branches — not local files — are the source of truth for what is in flight.

**Status**: **mandatory** pre-step for every mutating command (`spec`, `build`, `reflect`, `close`, `roadmap *`, `ignite`); read-only commands (`status`, bare `/sparkle:go`, `doctor`, `verify`) background-fetch instead (see Fetch Policy).

---

## Discovery Sequence

Runs once at the start of a `/sparkle:*` invocation. The result is held in memory for the duration of that command (subagents reuse it — pass the index in dispatch prompts). The next slash-command invocation runs discovery fresh.

```
1. GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=20 git fetch origin --prune   # limit: see Notes
2. TB="${CLAUDE_PLUGIN_ROOT}/scripts/lib/task-branch.sh"      # the one reader of the task-branch types
   bash -c '. "$1"; tb_types' _ "$TB" | sed 's#$#/*#' | xargs git branch --list 'sparkle/*'   # local candidates
3. bash -c '. "$1"; tb_types' _ "$TB" | sed 's#$#/*#' | xargs git ls-remote origin 'sparkle/*'  # remote candidates
   (a candidate is a task branch, <type>/<slug>, or one of Sparkle's own branches,
   sparkle/admin, sparkle/ignite and sparkle/learning, which the sparkle/* pattern lists)
4. git worktree list --porcelain                             # local worktree map
5. Reconcile stale branches (a candidate is STALE, not in-flight, if either holds):
     - its upstream is gone:  git branch -vv shows "[origin/<branch>: gone]"
       (the remote was deleted, e.g. PR merged with --delete-branch)
     - it is fully merged into its base ref (per branch-routing.md § Base Ref
       by Bucket): a task branch → git branch --merged origin/<pr_target>;
       sparkle/admin, sparkle/ignite and sparkle/learning, by exact name →
       git branch --merged origin/<metadata_branch>. (A task merges into pr_target,
       not metadata_branch, so checking metadata_branch would miss merged-but-undeleted
       task branches. When collapsed the two refs are equal.)
   Exclude STALE branches from the in-flight set; record them under `stale[]`
   for a later cleanup to prune. (`git fetch --prune` clears remote-tracking
   refs but never deletes local branches, so a merged+deleted branch lingers.)
6. For each remaining (non-stale) in-flight branch, its step and owner come from
   the plan view, not from reading the task file by hand:
     scripts/scout-ready.sh --ref <metadata_branch> --base origin/<pr_target> <feature file>
   (the task's in-progress row; a branch no graph lists has no step)
7. Build in-memory index: { slug → (branch, worktree?, step, last-commit, owner) }
8. Refresh .sparkle/.local/feature-index.json (advisory cache)
```

Notes:

- The cache refresh (the last item above) only runs if `.sparkle/.local/` exists (created by `/sparkle:ignite`). Skip silently otherwise.
- If `git fetch` or `git ls-remote` fails (no network, no remote, or a call stopped by the limit below), continue with local + cached remote refs and prefix all subsequent output with `WARNING: cached refs only`.
- Run the fetch and the remote-candidates call, and the pre-write check in § Async / Cached Discovery, with `GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=20` in the environment: git aborts an HTTP(S) transfer that stays under 1000 bytes a second for 20 seconds ([`http.lowSpeedLimit`](https://git-scm.com/docs/git-config); the two variables override the config). An aborted call is a failed one, so the line above applies. These are git's own settings, so no `timeout` command is needed; they cover HTTP(S) remotes only, not SSH ones.

---

## Truth Source per Question

| Question | Source |
|---|---|
| Which tasks/features are in-flight? | task branches, `<type>/<slug>` (`scripts/lib/task-branch.sh`), and Sparkle's own three branches (local + remote) |
| Where is feature `<slug>` checked out? | `git worktree list` |
| What step is task `<slug>` at, and who owns it? | `scripts/scout-ready.sh` on its feature file — the plan view reads the branch tip for you |
| What tasks are complete? | Core State on `metadata_branch`: `roadmap/<feat>` feature `status: completed` + the `completed/<slug>-closeout.md` entry. (The live `tasks/<slug>.md` is Work-Specific and rides to `pr_target` with the code, so it is NOT a completion truth-source when `pr_target != metadata_branch`; the COMPLETE marker on it is advisory. When collapsed, the task file lands on `metadata_branch` too and either source agrees.) |
| Roadmap | `metadata_branch:.sparkle/roadmap/*` |
| Learned rules | `metadata_branch:.sparkle/agent-rules/_learned/*` (merged); `sparkle/learning`'s tip for the ones proposed and not yet merged (`context/learning.md`) |

`metadata_branch` comes from `.sparkle/sparkle-config.md`.

---

## Minimal Projection (per-agent field subset) — P0-4

Do NOT ship the full discovery blob to every subagent. Pass each agent only the
fields it uses, placed LAST in the dispatch prompt (after the cacheable prefix —
see `${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`).

| Agent | Needs |
|-------|-------|
| TDD agent / Coding | `worktree_path`, active branch |
| Batch test agent | `worktree_path`, active branch |
| Standards agent | `worktree_path`, active branch |
| Adversarial verifier | `worktree_path`, active branch |
| Documentation | `worktree_path`, active branch, `metadata_branch` |

The in-flight team index and `stale[]` list are orchestrator-only — never project
them into coding/test/review/doc agents. Projecting fewer fields also keeps the
cacheable prefix stable across dispatches.

---

## Fetch Policy

- **Mutating commands** (`spec`, `build`, `reflect`, `close`, `roadmap *`, `ignite`): may serve discovery from the short-TTL cache (see § Async / Cached Discovery) instead of paying a synchronous fetch on every invocation; `--fresh` forces a fetch.
- **Read-only commands** (`status`, bare `/sparkle:go`, `doctor`): display cached results immediately, fetch in the background, refresh the display when the fetch completes (show a "syncing…" indicator in between).

---

## Async / Cached Discovery with Freshness Window — P2-3

Mutating commands may serve discovery from a short-TTL cache instead of paying a
synchronous fetch every invocation.

- Cache the discovery blob in `.sparkle/.local/feature-index.json` with
  `generated_at`.
- **Default:** if the cache is younger than the freshness window (TTL = 90s),
  use it without fetching; otherwise fetch and refresh.
- `--fresh` forces a fetch regardless of TTL.
- **HARD GUARD (non-negotiable):** before ANY write (branch checkout, commit,
  push, PR), re-validate the LIVE branch tip with a targeted
  `git ls-remote origin <branch>` / `git rev-parse`. A stale cache must not
  route a write to the wrong branch. The TTL governs only the read-side index;
  it never authorizes a write against unverified state.
- **Offline:** when discovery printed `WARNING: cached refs only`, GitHub cannot be reached,
  so check the local tip with `git rev-parse` only, and let the local writes (branch checkout,
  commit) go ahead. Push and PR need the network: stop there and say "GitHub cannot be reached;
  the work is committed locally. [OFFLINE]" and "Fix: push it when the network is back."

This is advisory cache only (`.local/` is gitignored, never a truth source).

---

## Sync-Before-Resume

For commands that continue work on an existing task branch (`spec`, `build`, `reflect`, `close`), run immediately after discovery:

```
1. Compare HEAD of the current task branch to origin/<pr_target>
   (the task branch's base ref — see branch-routing.md § Base Ref by Bucket;
    keeps the feature current with the code line it will merge into.
    When collapsed, pr_target == metadata_branch.)
2. If behind:
     - If .sparkle/ has no conflicts: auto-rebase, log it, continue
     - If .sparkle/ has conflicts: HALT with "The task branch could not be rebased onto <pr_target>: .sparkle/ has conflicts. [REBASE CONFLICT]" and "Fix: run `git rebase origin/<pr_target>`, resolve the conflicts, and run the command again."
3. Re-read task state from the task branch tip (post-rebase)
```

A rebase rewrites the task branch's commits, so when the branch is already on the remote its next push needs `git push --force-with-lease origin <type>/<slug>`: a plain push is rejected as non-fast-forward. This happens after an admin PR merges and the task branch is rebased onto the new `metadata_branch`. The lease makes the push fail when someone else pushed to the branch since you last fetched, so it never overwrites their work. Use it on the task branch only, never on `sparkle/admin` or another rolling branch.

Auto-rebase is local to the task branch — it never writes to a protected branch. (Distinct from auto-merge, which is forbidden under all conditions.)

---

## Invariants Enforced

Discovery is how the following v2 invariants hold at every command boundary (spec §1):

5. **No commits to protected branches.** Everything goes via PR to `pr_target` (routing: `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`).
6. **No reading Sparkle files from local working trees.** All reads use `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> ...` — baseline/completed state from `metadata_branch`, in-flight state from the task branch tip (`<type>/<slug>`). (Exception: a file the command is itself about to write, inside the active task-branch checkout it was routed to.)
7. **No uncommitted Sparkle edits permitted at command start.** Check `git status --porcelain -- .sparkle/` in **the current worktree/checkout only**; non-empty → HALT: `Uncommitted Sparkle changes: <files>. [UNCOMMITTED SPARKLE EDITS]` then `Fix: commit or stash them, then run the command again.` Do **not** HALT on other worktrees' dirty state — those are other people's in-flight branches, which invariant 6 reads via `git show` (their working tree never feeds the current command). At most, surface a one-line advisory (`note: <type>/<slug> has uncommitted Sparkle edits in <worktree>`); since commands continuously write to their own task's files, some worktree is almost always dirty, so a cross-worktree HALT would block every co-located dev and defeat the parallel-dev goal.
8. **Always fetch + discovery at every command boundary** for mutating commands; read-only commands background-fetch.

---

## Owner Attribution

Owner of an in-flight branch = author of its most recent commit **unique to the branch** (i.e. not already on `metadata_branch`):

```bash
git log -1 --format='%ae|%an' <base_ref>..<branch>   # author email | author name
# <base_ref> = the branch's base ref (branch-routing.md § Base Ref by Bucket):
#   origin/<pr_target> for a task branch; origin/<metadata_branch> for the two admin branches.
# Using metadata_branch for a feature based on pr_target would count all of
# pr_target's lead over metadata_branch as branch-unique, misattributing those
# authors. When collapsed the two refs are equal.
```

`scripts/scout-ready.sh` applies this rule for every task in a Scout graph; work it out by hand only for a branch no graph lists.

Using `git log -1 <branch>` (tip committer) misattributes: a branch freshly cut off its base ref with no dev commit yet reports the base-ref tip author — typically whoever squash-merged the last PR, not the feature's owner. Squash merges, `Co-Authored-By:` trailers, and rebases all skew the raw tip. The `<base_ref>..<branch>` range excludes shared history so the result is the first/only person who actually committed on this branch.

**Show the owner by the git author name (`%an`)** in every display (`status`, context line, `@you`). If the range is empty (no branch-unique commit yet), fall back to the tip author with a `(no branch commits yet)` note.

---

## Cache Format

`.sparkle/.local/feature-index.json` — advisory cache only, **never a truth source**. Used by read-only commands for instant display while the background fetch runs.

```json
{
  "generated_at": "2026-06-11T15:04:05Z",
  "features": [
    {
      "slug": "fix-auth-null-pointer",
      "branch": "fix/fix-auth-null-pointer",
      "worktree": "~/sparkle-wt/myrepo/fix-fix-auth-null-pointer/",
      "step": "build phase 1/3",
      "last_commit": "2026-06-11T13:22:41Z",
      "owner": "sarah"
    }
  ]
}
```

`.sparkle/.local/` is gitignored — it never syncs between machines and may be deleted at any time without data loss.