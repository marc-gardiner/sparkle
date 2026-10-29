# Discovery — In-Flight Work Index

Helper utility that builds an in-memory index of all in-flight sparkle work from git refs. Git branches — not local files — are the source of truth for what is in flight.

**Status**: **mandatory** pre-step for every mutating command (`task`, `brainstorm`, `plan`, `build`, `creative`, `reflect`, `archive`, `roadmap *`, `ignite`); read-only commands (`status`, bare `/sparkle:go`, `doctor`, `verify` without its `e2e` subcommand) background-fetch instead (see Fetch Policy).

---

## Discovery Sequence

Runs once at the start of a `/sparkle:*` invocation. The result is held in memory for the duration of that command (subagents reuse it — pass the index in dispatch prompts). The next slash-command invocation runs discovery fresh.

```
1. git fetch origin --prune
2. git branch --list "feature/*" "chore/*" "task/*"          # local candidates
3. git ls-remote origin "feature/*" "chore/*" "task/*"       # remote candidates
4. git worktree list --porcelain                             # local worktree map
5. Reconcile stale branches (a candidate is STALE, not in-flight, if either holds):
     - its upstream is gone:  git branch -vv shows "[origin/<branch>: gone]"
       (the remote was deleted, e.g. PR merged with --delete-branch)
     - it is fully merged into its base ref (per branch-routing.md § Base Ref
       by Bucket): feature/* and task/* → git branch --merged origin/<pr_target>;
       chore/* → git branch --merged origin/<metadata_branch>. (A feature merges
       into pr_target, not metadata_branch, so checking metadata_branch would miss
       merged-but-undeleted feature branches. When collapsed the two refs are equal.)
   Exclude STALE branches from the in-flight set; record them under `stale[]`
   for `/sparkle:go cleanup` to prune. (`git fetch --prune` clears remote-tracking
   refs but never deletes local branches, so a merged+deleted branch lingers.)
6. For each remaining (non-stale) in-flight branch, its step and owner come from
   the plan view, not from reading the task file by hand:
     scripts/scout-ready.sh --ref <metadata_branch> --base origin/<pr_target> <feature file>
   (the task's in-progress row; a branch no graph lists has no step)
7. Build in-memory index: { slug → (branch, worktree?, step, last-commit, owner) }
8. Refresh .sparkle/.local/feature-index.json (advisory cache)
```

Notes:

- Step 8 only runs if `.sparkle/.local/` exists (created by `/sparkle:ignite`). Skip silently otherwise.
- If `git fetch` fails (no network, no remote), continue with local + cached remote refs and prefix all subsequent output with `WARNING: cached refs only`.

---

## Truth Source per Question

| Question | Source |
|---|---|
| Which tasks/features are in-flight? | `feature/*`, `chore/*`, `task/*` branches (local + remote) |
| Where is feature `<slug>` checked out? | `git worktree list` |
| What step is task `<slug>` at, and who owns it? | `scripts/scout-ready.sh` on its feature file — the plan view reads the branch tip for you |
| What tasks are complete? | Core State on `metadata_branch`: `roadmap/<feat>` feature `status: completed` + the `completed/<slug>-closeout.md` entry. (The live `tasks/<slug>.md` is Work-Specific and rides to `pr_target` with the code, so it is NOT a completion truth-source when `pr_target != metadata_branch`; the COMPLETE marker on it is advisory. When collapsed, the task file lands on `metadata_branch` too and either source agrees.) |
| Roadmap | `metadata_branch:.sparkle/roadmap/*` |
| Learned rules | `metadata_branch:.sparkle/agent-rules/_learned/*` |

`metadata_branch` comes from `.sparkle/sparkle-config.md`.

---

## Minimal Projection (per-agent field subset) — P0-4

Do NOT ship the full discovery blob to every subagent. Pass each agent only the
fields it uses, placed LAST in the dispatch prompt (after the cacheable prefix —
see `${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`).

| Agent | Needs |
|-------|-------|
| Git Setup | `worktree_root`, `metadata_branch`, `pr_target` (the feature base ref; == metadata_branch when collapsed), worktree map, target branch |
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

- **Mutating commands** (`task`, `brainstorm`, `plan`, `build`, `creative`, `reflect`, `archive`, `roadmap *`, `ignite`): may serve discovery from the short-TTL cache (see § Async / Cached Discovery) instead of paying a synchronous fetch on every invocation; `--fresh` forces a fetch.
- **Read-only commands** (`status`, bare `/sparkle:go`, `doctor`, `verify` — but not `verify e2e`, which writes a report and a ledger entry and follows the mutating policy above): display cached results immediately, fetch in the background, refresh the display when the fetch completes (show a "syncing…" indicator in between).
- `--offline` flag on any command skips the fetch with a `WARNING: cached refs only` banner.

---

## Async / Cached Discovery with Freshness Window — P2-3

Mutating commands may serve discovery from a short-TTL cache instead of paying a
synchronous fetch every invocation.

- Cache the discovery blob in `.sparkle/.local/feature-index.json` with
  `generated_at`.
- **Default:** if the cache is younger than the freshness window (TTL = 90s),
  use it without fetching; otherwise fetch and refresh.
- `--fresh` forces a fetch regardless of TTL. `--offline` uses cache/local refs
  only with the `WARNING: cached refs only` banner.
- **HARD GUARD (non-negotiable):** before ANY write (branch checkout, commit,
  push, PR), re-validate the LIVE branch tip with a targeted
  `git ls-remote origin <branch>` / `git rev-parse`. A stale cache must NEVER
  route a write to the wrong branch. The TTL governs only the read-side index;
  it never authorizes a write against unverified state.

This is advisory cache only (`.local/` is gitignored, never a truth source).

---

## Sync-Before-Resume

For commands that resume work on an existing feature branch (`build`, `creative`, `reflect`, `archive`), run immediately after discovery:

```
1. Compare HEAD of the current feature branch to origin/<pr_target>
   (the feature branch's base ref — see branch-routing.md § Base Ref by Bucket;
    keeps the feature current with the code line it will merge into.
    When collapsed, pr_target == metadata_branch.)
2. If behind:
     - If .sparkle/ has no conflicts: auto-rebase, log it, continue
     - If .sparkle/ has conflicts: HALT with rebase instructions
3. Re-read task state from the feature branch tip (post-rebase)
```

Auto-rebase is local to the feature branch — it never writes to a protected branch. (Distinct from auto-merge, which is forbidden under all conditions.)

---

## Invariants Enforced

Discovery is how the following v2 invariants hold at every command boundary (spec §1):

5. **No commits to protected branches.** Everything goes via PR to `pr_target` (routing: `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`).
6. **No reading Sparkle files from local working trees.** All reads use `git show <branch>:...` — baseline/completed state from `metadata_branch`, in-flight state from the `feature/*`/`task/*` branch tip. (Exception: a file the command is itself about to write, inside the active feature-branch checkout it was routed to.)
7. **No uncommitted Sparkle edits permitted at command start.** Check `git status --porcelain -- .sparkle/` in **the current worktree/checkout only**; non-empty → HALT: `Uncommitted Sparkle changes: <files>. Commit or stash before proceeding.` Do **not** HALT on other worktrees' dirty state — those are other people's in-flight branches, which invariant 6 reads via `git show` (their working tree never feeds the current command). At most, surface a one-line advisory (`note: feature/<slug> has uncommitted Sparkle edits in <worktree>`); since commands continuously append to their own task's workflow ledger, some worktree is almost always dirty, so a cross-worktree HALT would block every co-located dev and defeat the parallel-dev goal.
8. **Always fetch + discovery at every command boundary** for mutating commands; read-only commands background-fetch.

---

## Owner Attribution

Owner of an in-flight branch = author of its most recent commit **unique to the branch** (i.e. not already on `metadata_branch`):

```bash
git log -1 --format='%ae|%an' <base_ref>..<branch>   # author email | author name
# <base_ref> = the branch's base ref (branch-routing.md § Base Ref by Bucket):
#   origin/<pr_target> for feature/* and task/*; origin/<metadata_branch> for chore/*.
# Using metadata_branch for a feature based on pr_target would count all of
# pr_target's lead over metadata_branch as branch-unique, misattributing those
# authors. When collapsed the two refs are equal.
```

`scripts/scout-ready.sh` applies this rule, roster lookup included, for every task in a Scout graph; work it out by hand only for a branch no graph lists.

Using `git log -1 <branch>` (tip committer) misattributes: a branch freshly cut off its base ref with no dev commit yet reports the base-ref tip author — typically whoever squash-merged the last PR, not the feature's owner. Squash merges, `Co-Authored-By:` trailers, and rebases all skew the raw tip. The `<base_ref>..<branch>` range excludes shared history so the result is the first/only person who actually committed on this branch.

**Resolve through the team roster when present.** If `.sparkle/sparkle-config.md` declares a `team:` map (git email → friendly first name — see `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` § Team Roster), look up the author email (`%ae`) and display the friendly name; otherwise fall back to the raw author name (`%an`). This keeps every display (`status`, context line, `@you`) referring to real humans (`Sarah is mid-build`) instead of a skewed git handle. The roster self-populates as devs work, so an author may not be in it yet — the `%an` fallback covers that. If the range is empty (no branch-unique commit yet), fall back to the tip author with a `(no branch commits yet)` note.

---

## Cache Format

`.sparkle/.local/feature-index.json` — advisory cache only, **never a truth source**. Used by read-only commands for instant display while the background fetch runs.

```json
{
  "generated_at": "2026-06-11T15:04:05Z",
  "features": [
    {
      "slug": "fix-auth-null-pointer",
      "branch": "feature/fix-auth-null-pointer",
      "worktree": "~/sparkle-wt/myrepo/feature-fix-auth-null-pointer/",
      "step": "build phase 1/3",
      "last_commit": "2026-06-11T13:22:41Z",
      "owner": "sarah"
    }
  ]
}
```

`.sparkle/.local/` is gitignored — it never syncs between machines and may be deleted at any time without data loss.