# Sparkle — Parallelization Redesign, Spec v0.4

**Status**: Implemented — shipped in 2.0.0; still cited from the live surface as the design
rationale of record for v2 branch routing and the removal of shared mutable state.
**Targets plugin version**: 2.0.0
**Last updated**: 2026-05-01

> **Reading note (2026-08-15).** This is a design record, so it names the v1 files it
> *removes* (`tasks.md`, `progress.md`, `roadmap.md`, `learning-log.md`) and the v1 IDs it
> migrates away from (`TASK-XXX`, `FEAT-XXX`). Those references are the point and are left
> as written. **One part did not survive: the `legacy_id` back-compat path** (§ migration,
> steps 6 and 8 below) — accepting a `TASK-XXX` argument and resolving it to a slug through
> a `legacy_id` frontmatter key. Phase 0 deleted backwards compatibility wholesale in
> 2026-08-05 (see `CHANGELOG.md`); `legacy_id` appears nowhere in `commands/`, `agents/`,
> `context/` or `templates/` today, and a slug is the only accepted task identifier. Do not
> implement against those steps.

---

## Summary

Sparkle's parallelization workflow is structurally broken: shared mutable state files (`tasks.md`, `roadmap.md`, `progress.md`, `learning-log.md`) live on the metadata branch but are written by every parallel feature, producing chronic merge conflicts and silent state divergence. This redesign eliminates shared mutable files entirely, routes all writes through PRs (no direct commits to protected branches), and adds discovery and DX primitives so the system scales cleanly to a team of 5+ working in parallel.

## Goals

- Eliminate merge conflicts on memory state during parallel feature development
- Enforce protected-branch hygiene (no direct commits to main/dev)
- Support multi-stage promotion (feature → dev → main) as a first-class case
- Compress administrative PR overhead so reviewers aren't drowned
- Reduce cognitive load for new and returning users

## Non-goals

- Replace the `gh` CLI for PR operations
- Manage release engineering (the dev → main promotion is the team's process)
- Provide a web UI or dashboard
- Auto-merge to protected branches under any condition
- Replicate state to Linear/Jira/etc. (plugin territory, not core)

---

## 1. Core invariants

1. **Per-file structure.** No monolithic mutable registries; one file per entity.
2. **Slug-only canonical IDs.** File slugs *are* the identifier. Auto-derived from titles.
3. **`metadata_branch` is the single source of truth for baseline/completed state.**
4. **`feature/*` and `chore/*` branch tips are the source of truth for in-flight state.**
5. **No commits to protected branches.** Everything goes via PR to `pr_target`.
6. **No reading memory files from local working trees.** All reads use `git show <branch>:...`.
7. **No uncommitted memory edits permitted at command start.** Sparkle refuses to operate.
8. **Always fetch + discovery at every command boundary** for mutating commands; read-only commands background-fetch.
9. **Single rolling `chore/sparkle-admin` PR** absorbs all admin operations between merges.

Notably absent: there is no "append-only event log" invariant. We deliberately do not maintain narrative log files (`progress.md`, `learning-log.md`, `learning-metrics.md`) because git history + per-rule frontmatter carries the same information without duplication. See Section 2 and the decisions log (Section 17).

---

## 2. File structure

| Today (v1.x) | After (v2.0) |
|---|---|
| `.sparkle/tasks.md` (mutable registry) | **removed** — registry is `git ls-tree metadata_branch .sparkle/tasks/` |
| `.sparkle/tasks/TASK-001.md` | `.sparkle/tasks/<slug>.md` |
| `.sparkle/roadmap.md` (one big file) | **removed** |
| *(new)* | `.sparkle/roadmap/<feat-slug>.md` (frontmatter: `version`, `linked_tasks`, `status`) |
| *(new)* | `.sparkle/roadmap/versions/<version-slug>.md` (lists feature slugs) |
| `.sparkle/progress.md` | **removed** — `git log` on `metadata_branch` is the timeline |
| `.sparkle/learning-log.md` | **removed** — `git log -- .sparkle/agent-rules/_learned/` is the timeline |
| `.sparkle/learning-metrics.md` | **removed** — frontmatter on `_learned/*.md` carries the effectiveness signal |
| `.sparkle/agent-rules/_learned/*.md` | unchanged location; only mutated by `/sparkle:archive`. Frontmatter enriched (see below) |
| `.sparkle/creative/`, `reflection/`, `archive/` | unchanged structure; filename pattern updates (`TASK-XXX-*.md` → `<slug>-*.md`) |
| *(new)* | `.sparkle/.local/` — gitignored; advisory cache only |

### Enriched frontmatter on `_learned/*.md`

Each learned-rule file carries the metadata that previously lived in `learning-metrics.md` and `learning-log.md`:

```yaml
---
derived_from: [task-slug-a, task-slug-b]   # which tasks contributed evidence
evidence_count: 5                          # total times this pattern has been confirmed
last_validated: 2026-04-15                 # most recent confirmation date
superseded_by: <slug>                      # set if this rule was merged into another (rule effectively retired)
---
```

`/sparkle:archive` consolidation reads these fields directly when deciding whether to merge, retire, or promote a rule. `git log -- <file>` provides the full audit trail of who-changed-what-and-when.

---

## 3. Slug rules

- Kebab-case, ≤ 60 chars, derived from human-supplied title at creation.
- User may override: `/sparkle:task "fix auth" --slug fix-auth-google-oauth`.
- **Collision policy at creation time**: discovery shows existing in-flight slugs; on conflict, sparkle offers (a) resume the existing branch, (b) pick a different slug with suggestions, (c) abort. Suggestions come from `git log` of the existing branch (recent commits surface scope).
- **Collision policy at PR merge time**: if two parallel chore PRs created the same slug, the second PR's merge errors on file-already-exists. The user resolves by renaming. We don't auto-disambiguate — collisions usually mean genuine duplication.
- The slug is the display label everywhere. No more `TASK-007` references in command output.
- Slugs are immutable once set in v1 of redesign. (Renaming would propagate through every cross-reference.)
- **`legacy_id` resolution**: post-migration, sparkle commands accept `TASK-XXX` as input and resolve to the slug-based file via `legacy_id` frontmatter lookup. Old PR/Slack/Linear references continue to work.

---

## 4. Branch model

### 4.1 Branch routing rules

| Operation | Branch | PR target |
|---|---|---|
| `/sparkle:init` | `chore/sparkle:init` | `metadata_branch` |
| `/sparkle:task <title>` (Level 1) | `task/<slug>` (created at task time) | `metadata_branch` |
| `/sparkle:plan <title-or-feat>` | `feature/<slug>` (created at plan time, holds plan + later impl) | `metadata_branch` |
| `/sparkle:creative`, `build`, `reflect` | the active `feature/<slug>` branch | (no PR yet) |
| `/sparkle:archive` | the active `feature/<slug>` branch | `metadata_branch` (PR opened or extended) |
| `/sparkle:roadmap *` (all admin operations) | **`chore/sparkle-admin`** (long-lived rolling) | `metadata_branch` |
| `/sparkle:roadmap link <feat> <slug>` | rides on the active `feature/<slug>` branch | n/a (rides along) |
| `/sparkle:upgrade` | `chore/sparkle-upgrade-<version>` | `metadata_branch` |

### 4.2 Auto-branching mechanics

For protected-branch projects, every mutating command begins:

```
1. Run discovery (Section 5)
2. Determine target branch from operation type (Section 4.1)
3. If target branch doesn't exist locally: branch off origin/metadata_branch, switch
4. Make writes
5. Commit with conventional message
6. Push to origin
7. If branch has no open PR: open PR via gh
   If branch has an open PR: PR auto-updates from the new push
8. Print PR URL
```

If the PR CLI (`gh`) is missing or unauthed: command halts before step 7, leaves the branch pushed, prints the branch URL. No silent fallback to direct commit.

### 4.3 Rolling `chore/sparkle-admin` PR

A single long-lived branch absorbs every admin operation (roadmap edits, version management, learning curation, etc.):

- **Append-only commits** — never rebase, never force-push. Each admin operation is a single commit with a clear message; the PR accumulates commits between merges.
- **PR description auto-updates** with a running list of changes since branch creation: `## Changes\n- Created roadmap feature: newsletter-distribution\n- Moved feature payment-integration to v1.1\n- ...`
- **Cadence**: review-and-merge happens on demand or on a team's preferred rhythm (e.g., end of day). The PR is *expected* to stay open and accumulate.
- **Post-merge**: sparkle resets `chore/sparkle-admin` to track the new `metadata_branch` HEAD and opens a fresh PR. New admin commits land on the fresh branch.

This collapses 20–50 admin PRs/week into ~5 PRs/week, identical content, much lower review overhead.

---

## 5. Discovery model

### 5.1 Discovery sequence

Runs once at the start of every `/sparkle-*` invocation. Result is held in memory for the duration of that command (sub-agents reuse it). Next slash-command invocation runs discovery fresh.

```
1. git fetch origin --prune
2. git branch --list "feature/*" "chore/*" "task/*"          # local in-flight
3. git ls-remote origin "feature/*" "chore/*" "task/*"       # remote in-flight
4. git worktree list --porcelain                             # local worktree map
5. For each in-flight branch:
     git show <branch>:.sparkle/tasks/<slug>.md           (or roadmap path)
6. Build in-memory index: { slug → (branch, worktree?, phase, last-commit, owner) }
7. Refresh .sparkle/.local/feature-index.json (advisory cache)
```

### 5.2 Truth source per question

| Question | Source |
|---|---|
| Which tasks/features are in-flight? | `feature/*`, `chore/*`, `task/*` branches (local + remote) |
| Where is feature `<slug>` checked out? | `git worktree list` |
| What phase is feature `<slug>` at? | `git show feature/<slug>:.sparkle/tasks/<slug>.md` |
| What tasks are complete? | `metadata_branch:.sparkle/tasks/*` (status COMPLETE) |
| Roadmap | `metadata_branch:.sparkle/roadmap/*` |
| Learned rules | `metadata_branch:.sparkle/agent-rules/_learned/*` |

### 5.3 Fetch policy

- **Mutating commands** (`task`, `plan`, `build`, `creative`, `reflect`, `archive`, `roadmap *`, `init`, `upgrade`): always fetch synchronously before discovery. ~500ms tax, mandatory.
- **Read-only commands** (`status`, bare `/sparkle`, `doctor`): display cached results immediately, fetch in background, refresh display when fetch completes (with a "syncing…" indicator in between).
- `--offline` flag on any command skips fetch with a `WARNING: cached refs only` banner.

### 5.4 Sync-before-resume

For commands that resume work on an existing feature branch (`build`, `creative`, `reflect`, `archive`):

```
1. Compare HEAD of current feature branch to origin/metadata_branch
2. If behind:
     - If .sparkle/ has no conflicts: auto-rebase, log it, continue
     - If .sparkle/ has conflicts: HALT with rebase instructions
3. Re-read task state from feature branch tip (post-rebase)
```

Auto-rebase is local to the feature branch — never writes to a protected branch. (Distinct from auto-merge, which is forbidden.)

---

## 6. Multi-stage promotion

`sparkle-config.md` declares:

```yaml
metadata_branch: dev          # canonical branch for project state
protected_branches: [dev, main]
pr_target: dev                # sparkle PRs target this
archive_strategy: push-and-pr
worktree_root: ~/sparkle-wt/<repo-slug>/
```

Defaults for new projects: `metadata_branch: main`, `protected_branches: [main]`, `pr_target: main`. `/sparkle:init` asks "do you have a dev branch you promote through?" and sets the multi-stage values if yes.

The `dev → main` promotion is the team's release process — sparkle does not manage it.

---

## 7. Command surface

### 7.1 Single `/sparkle` entrypoint with inference

Top-level: `/sparkle [arg]`. With no arg, sparkle inspects discovery state and runs the right thing:

| Discovery state | Action |
|---|---|
| Not in a feature branch, no in-flight | Show team status (Section 8) |
| In a `feature/<slug>` branch, task at `PLAN` | Run `/sparkle:build` |
| In a `feature/<slug>` branch, task at `BUILD_COMPLETE` | Run `/sparkle:reflect` |
| In a `feature/<slug>` branch, task at `REFLECTION_COMPLETE` | Run `/sparkle:archive` |
| In `chore/sparkle-admin` | Show "currently editing roadmap; commit and push when ready" |

Original commands (`/sparkle:task`, `/sparkle:plan`, `/sparkle:build`, etc.) remain as explicit aliases for muscle memory and scripting.

Every command's output ends with a `Next likely:` breadcrumb.

### 7.2 Persistent context line

Every `/sparkle-*` command prints a one-line context header before any other output:

```
[myrepo · feature/fix-auth (Phase 2/3) · → dev → main · 3 in-flight by team]
```

Reads as: repo, current branch and phase, promotion chain, team-wide in-flight count. Constant ambient orientation.

Optional shell prompt integration is documented as opt-in.

---

## 8. Team-aware status

Bare `/sparkle` (with no in-flight context) defaults to:

```
[myrepo · main · 3 in-flight by team]

In-flight features:
  feature/newsletter-distribution     @sarah   Phase 2/3   updated 2h ago
  feature/payment-integration         @kevin   Phase 1/3   updated 4h ago
  feature/fix-auth-null-pointer       @you     Phase 1/3   updated 12m ago

Pending review:
  [sparkle:feature] feature/payment-integration #234   awaiting review
  [sparkle:chore-admin] chore/sparkle-admin #240        12 changes since last review

Next likely: /sparkle:continue (resume your fix-auth-null-pointer)
```

Owner attribution comes from the most recent committer on each branch.

---

## 9. PR conventions

Every sparkle-opened PR gets:

- **Title prefix by category**: `[sparkle:feature]`, `[sparkle:chore-admin]`, `[sparkle:learning]`, `[sparkle:init]`, `[sparkle:upgrade]`, `[sparkle:migration]`
- **Auto-generated body**: change summary, scope (paths touched), risk class (additive vs mutating), related slugs, CI status placeholder
- **Labels**: `sparkle:feature`, `sparkle:chore-admin`, `sparkle:learning-consolidation`, etc.
- **CODEOWNERS routing** if `.github/CODEOWNERS` declares owners for `.sparkle/` paths

Mutating changes (feature moves, learning consolidation deletes) are tagged in the PR body with a `REVIEW: mutating change` callout. Additive changes (new feature, new task) don't get the callout.

`/sparkle:init` offers to write a starter `CODEOWNERS` routing memory PRs to a configurable group.

---

## 10. Worktree management

- `sparkle-config.md` declares `worktree_root` (default `~/sparkle-wt/<repo-slug>/`).
- All worktrees live there: `~/sparkle-wt/myrepo/feature-fix-auth/`, etc.
- `/sparkle:cd <slug>` prints the path the user should `cd` to. (Slash commands can't change the user's shell.) Documented `bcd <slug>` shell helper does the cd directly.
- **Auto-cleanup post-merge**: when a feature's PR merges, sparkle removes the worktree at next discovery and prunes.
- `/sparkle:cleanup` removes orphans (worktree without branch, branch without worktree).

---

## 11. `/sparkle:doctor`

A single command, runs:

- Validate `sparkle-config.md` (required keys, sane values)
- Verify `.gitignore` covers `.sparkle/.local/`
- Verify `CODEOWNERS` exists if multi-dev signals (>1 contributor in git log)
- Verify `gh` CLI is authed if `pr_target` is set
- Verify no orphan branches/worktrees
- Verify `metadata_branch` reflects merged state of all closed sparkle PRs
- Verify no uncommitted memory edits anywhere

Outputs green/yellow/red with one-line fix per issue.

**On-demand only.** Not auto-run on shell open or first command of day.

Doubles as the **pre-flight check for migration** (Section 12).

---

## 12. Migration plan

This is the first **structural** migration sparkle has shipped. Prior migrations (1.0.4 → 1.2.0 → 1.4.0 → 1.5.0 → 1.6.0 → 1.7.2 → 1.8.0) were all *additive* — a new section, a casing fix, an appended row. The existing migration framework in `commands/sparkle:upgrade.md` carries over with three small additions to handle structural changes.

### 12.1 Migration framework additions

The existing framework needs three additions to handle this and any future structural migration:

**Addition 1: Pre-flight git state check.**
Before the first migration step, run a check (equivalent to `/sparkle:doctor`):
- List in-flight feature branches; count > 0 → prompt drain/include/abort
- Detect uncommitted memory edits anywhere → halt

**Addition 2: Dry-run mode.**
Migration accepts `--dry-run`. Prints planned actions (sample renames, document splits) without writing. User reviews, then re-runs without the flag.

**Addition 3: Branch-aware finalize.**
The existing framework's finalize step assumes direct commit to current branch. For structural migrations under v0.4 protected-branch rules:
- Detect `protected_branches` from sparkle-config.md (or ask user if pre-v0.4 project)
- If protected: push branch, open PR, print PR URL — does not commit to protected branch
- If not protected: existing direct-commit instructions remain

These three additions become permanent capabilities of the framework.

### 12.2 Three operational scenarios

How invasive migration is depends on what's in flight when it runs.

**Scenario 1: No in-flight features.**
Trivial. Run `/sparkle:upgrade` → it chains 1.x → 2.0.0 automatically. Single afternoon for an entire team.

**Scenario 2: In-flight features, team can drain.**
Recommended path. Announce migration date a week out. Drive in-flight features to archive under v1.x. On migration day: drain complete → run `/sparkle:upgrade` → done. Slight feature-velocity hit for one week; clean cutover.

**Scenario 3: In-flight features that can't drain (long-running work).**
Two paths:

- **3a. Pause + post-migration replan (recommended).** Long-running features pause at a clean phase boundary. Migration runs. Post-migration, paused features resume by re-running `/sparkle:plan` — generating a new slug-based task file. Implementation commits preserved (same feature branch, same code). `legacy_id` frontmatter ensures cross-references still resolve.
- **3b. Migrate in-flight features individually (`--include-in-flight`).** Migration rewrites task files in place on each feature branch. One commit per branch, pushed, reviewers notified. Riskier but no work pause.

Document (3a) as standard; (3b) is an escape hatch.

### 12.3 Migration block (slots into commands/sparkle:upgrade.md)

Add as `Migration: 1.8.0 → 2.0.0`:

```
**Context**: v2.0.0 is a structural redesign. Shared mutable
registries (tasks.md, roadmap.md, progress.md, learning-log.md)
are eliminated in favor of per-entity files. All commits to
protected branches go through PRs. Discovery replaces local
state caching. See docs/parallelization-redesign-v0.4.md for
the full design.

**Pre-flight (new for structural migrations):**

0. Run /sparkle:doctor or equivalent to detect in-flight features.
   - 0 in-flight: proceed
   - >0 in-flight: prompt for drain / include / abort
   - Uncommitted memory edits anywhere: halt

**Steps:**

1. Create chore/sparkle-v2-migration branch off metadata_branch.

2. For each .sparkle/tasks/TASK-*.md:
   - Generate slug from **Title** (kebab-case, ≤60 chars)
   - On collision: prompt for override or abort
   - Rename file → .sparkle/tasks/<slug>.md
   - Add legacy_id: TASK-XXX to frontmatter
   - Rewrite cross-references in body from TASK-XXX to <slug>

3. Parse .sparkle/roadmap.md:
   - Extract each feature → write .sparkle/roadmap/<feat-slug>.md
   - Extract version sections → write .sparkle/roadmap/versions/<version>.md
   - Add legacy_id: FEAT-XXX to frontmatter
   - Delete roadmap.md

4. Delete narrative log files (replaced by git history + rule frontmatter):
   - rm .sparkle/progress.md
   - rm .sparkle/learning-log.md
   - rm .sparkle/learning-metrics.md

5. Enrich agent-rules/_learned/*.md frontmatter where missing:
   - derived_from: []                  (best-effort backfill from old learning-log if parseable; else empty)
   - evidence_count: <existing or 1>    (preserve if v1.x already tracked it)
   - last_validated: <today>            (today's date if missing)
   - superseded_by: <unset>             (only set during future archive consolidations)

6. Update .sparkle/sparkle-config.md:
   - Add metadata_branch: <main|dev — prompt user>
   - Add protected_branches: [<list — prompt user>]
   - Add pr_target: <metadata_branch>
   - Add worktree_root: ~/sparkle-wt/<repo-slug>/
   - Stamp **Sparkle Version**: 2.0.0

7. Add .sparkle/.local/ to .gitignore.

8. Rename per-task files in creative/, reflection/, archive/:
   - TASK-XXX-*.md → <slug>-*.md
   - Cross-reference rewrites

9. Initialize empty chore/sparkle-admin branch off metadata_branch.

10. Tag pre-migration state: pre-sparkle-v2-migration on metadata_branch.

11. Commit, push, open PR with auto-generated body summarizing
    all transformations (file counts, sample before/after).

**Idempotency**: Each step checks for already-migrated state.
Re-running on a partially-migrated tree resumes from where it
stopped.

**Dry-run**: --dry-run prints all planned changes without writing.

**Display after completion:**

Migration 1.8.0 → 2.0.0: COMPLETE
- Renamed [N] task files to slug-based naming
- Split roadmap.md into [N] feature files + [M] version files
- Deleted progress.md, learning-log.md, learning-metrics.md (replaced by git history + rule frontmatter)
- Enriched [N] _learned/ rule files with derived_from / evidence_count / last_validated frontmatter
- Updated sparkle-config.md with v2.0 settings
- Created chore/sparkle-admin branch
- Tagged pre-migration state: pre-sparkle-v2-migration
- Migration PR: <URL>
```

### 12.4 Non-obvious gotchas

1. **External references to `TASK-XXX`.** Linear tickets, Slack threads, PR descriptions in the wild reference old IDs. Migration writes `legacy_id` to frontmatter; sparkle commands accept `TASK-XXX` as input and resolve via legacy_id lookup. Without that, every past reference becomes a search problem.

2. **Active worktrees.** A worktree at `~/wt/feature-foo/` was checked out at a pre-migration commit. After migration merges, the worktree's checkout is on a branch with the old file structure. Next sync rebase will rewrite many files. Document: post-migration, every active feature branch needs an explicit rebase (or deletion + recreation).

3. **CI/scripts referencing memory paths.** Uncommon but real. `grep -r "\.sparkle/tasks.md"` in the repo before migrating; flag any matches.

4. **The migration PR is enormous.** Hundreds of file renames, content rewrites. Reviewing it commit-by-commit is unrealistic. Mitigations:
   - Migration runs in `--dry-run` mode first, prints summary diff (counts, samples, no actual changes). User reads and confirms.
   - PR commits are structured by category (one commit for tasks, one for roadmap, one for progress, etc.) so reviewers scan by section.
   - PR body auto-generates a "what changed" summary with sample before/after for each category.

5. **Rollback window.** Pre-migration, sparkle creates `pre-sparkle-v2-migration` tag on `metadata_branch`. If migration is wrong, user can `git revert` the merge or hard-reset to the tag — but only viable for ~7 days, before new commits build on top. After that, rollback is effectively impossible.

6. **Idempotency.** If migration is interrupted (network failure mid-push, reviewer rejects, partial run), `/sparkle:migrate-v2` must be re-runnable. It checks current state file-by-file: already-migrated entries are skipped.

7. **Auto-detection in `/sparkle:upgrade`.** When a user runs `/sparkle:upgrade` from a v1.x project, it detects old structure (`.sparkle/tasks.md` exists). Refuses normal upgrade chain past 1.8.0 without explicit confirmation: "v2.0.0 requires structural migration. Continue?"

---

## 13. The original failure, replayed under v0.4

Failure scenario: Phase 0a shipped via `feature/fix-roles → dev → main`. Worktree was stale, dev checkout had uncommitted task-file edits. Sparkle inferred wrong next phase from a stale local copy.

User runs `/sparkle:build fix-roles` post-merge:

1. **Invariant 7** fires: "Uncommitted memory changes in dev checkout: tasks/fix-roles.md. Resolve before proceeding." User stashes or commits via sparkle.
2. **Invariant 8 + sync-before-resume** fire: "feature/fix-roles is 4 commits behind origin/dev. Auto-rebasing… done."
3. **Invariant 6** fires: sparkle reads `tasks/fix-roles.md` from `git show feature/fix-roles:.sparkle/tasks/fix-roles.md` (post-rebase tip), correctly sees Phase 0a complete and Phase 1 next.
4. Persistent context line tells user: `[myrepo · feature/fix-roles (Phase 1/3) · → dev → main · 2 in-flight by team]`. No silent stale-read possible.

The class of bug becomes structurally impossible.

---

## 14. Out of scope

- Custom dashboard or web UI
- Managing dev → main promotion
- Preventing all merge conflicts in source code (some will happen; recovery is cheap, that's enough)
- Auto-merge to protected branches under any condition
- Per-developer analytics / "manager mode"
- External system replication (Linear, Jira, etc.)
- Slug rename after the fact (revisit if demand emerges)

---

## 15. Open / decide-later

- **Worktree implementation for chore branches**: spinning a worktree for one-file admin edits is heavyweight. Recommend chore commands skip worktrees and use `git checkout -B` in a temp clone or stash-around-checkout. Worktrees stay reserved for `feature/*`.
- **CI integration**: a workflow that runs `/sparkle:doctor` on PRs touching sparkle-config.md. Useful but not required for v0.4.
- **gh CLI fallback**: when missing/unauthed, push branch + print URL for manual PR. No silent fallback (locked).
- **Cross-task narrative reporting**: if anyone ever wants a "what did the team accomplish this week" digest, write it as a one-shot script over `git log` rather than reintroducing a narrative log file.

---

## 16. Implementation phasing

Implementation breaks into four phases. Each is independently shippable.

### Phase 1 — Foundation (additive, ships in 1.x)

Goal: ship the supporting infrastructure that v2.0 depends on, without breaking anything.

- `/sparkle:doctor` command (Section 11)
- Discovery sequence as a helper utility (not yet mandatory) (Section 5.1)
- Persistent context line on existing commands (Section 7.2)
- Migration framework additions: `--dry-run`, pre-flight git check, branch-aware finalize (Section 12.1)

**Success criteria:** doctor passes on existing v1.8 projects; context line displays correctly on every existing command; dry-run produces correct preview output for migration.

**Ships as:** v1.9.0

### Phase 2 — Migration tooling (additive, ships in 1.x)

Goal: build the migration so users can preview and prepare without committing to v2.0.

- Migration block `1.8.0 → 2.0.0` added to `commands/sparkle:upgrade.md` (Section 12.3)
- Slug generation + collision handling (Section 3, used by migration)
- `legacy_id` frontmatter writing
- `pre-sparkle-v2-migration` tag creation
- Dry-run output covers all transformations end-to-end

**Success criteria:** dry-run on a real v1.8 project produces correct planned-changes output; actual migration on a test repo produces a working v2.0 structure.

**Ships as:** v1.9.1 or v1.10.0 (point release)

### Phase 3 — v2.0 hard cutover (breaking, ships as 2.0.0)

Goal: switch all commands to operate on v0.4 file structure with v0.4 invariants enforced.

- File structure migration (mandatory for new commands)
- All commands rewritten to use slug-based files (Sections 2, 3, 4)
- Discovery as mandatory pre-step on mutating commands (Section 5.3)
- Invariant 5 enforcement: no commits to protected branches; auto-branching mechanics (Section 4.2)
- Invariant 6 enforcement: all reads via `git show <branch>:...` (Section 5.2)
- Invariant 7 enforcement: refuse uncommitted memory edits at command start
- Sync-before-resume on `build`, `creative`, `reflect`, `archive` (Section 5.4)
- Single rolling `chore/sparkle-admin` PR for admin operations (Section 4.3)
- Per-archive learning consolidation rides on the active feature branch
- `/sparkle:init` updated to ask for `metadata_branch`, set defaults, write CODEOWNERS

**Success criteria:** all commands work on a freshly-migrated v2.0 project; parallel features run without merge conflicts on memory files; protected-branch invariants hold under adversarial testing (concurrent admin operations, stale worktrees, mid-flight crashes).

**Ships as:** v2.0.0

### Phase 4 — DX layer (additive, ships as 2.0.0 or 2.1.0)

Goal: reduce cognitive load and speed up team adoption.

- Single `/sparkle` entrypoint with state-based inference (Section 7.1)
- Centralized worktree root + `bcd` shell helper (Section 10)
- PR conventions: title prefixes, auto-generated bodies, labels (Section 9)
- CODEOWNERS routing for memory PRs
- Team-aware status display (Section 8)
- `/sparkle:cd <slug>` and `/sparkle:cleanup` helpers

**Success criteria:** a new team member can complete a full task lifecycle (plan → build → reflect → archive) using only `/sparkle` with no other commands; review queue for chore PRs is reduced ≥75% versus pre-redesign baseline.

**Ships as:** v2.0.0 if schedule permits, otherwise v2.1.0

### Sequencing rationale

Phases 1 and 2 ship as 1.x point releases — purely additive, prepare the ground without forcing anything on users.

Phase 3 is the v2.0 release — the breaking change. Users who haven't run migration get a clear error pointing to `/sparkle:upgrade`.

Phase 4 lands in v2.0 if schedule permits; otherwise deferred to v2.1 without blocking the breaking-change release.

### Cross-phase dependencies

| Depends on | Required by |
|---|---|
| Phase 1 doctor | Phase 2 migration pre-flight |
| Phase 1 dry-run framework | Phase 2 migration |
| Phase 2 migration | Phase 3 v2.0 release |
| Phase 3 invariants | Phase 4 DX layer |

Phase 4 components individually have no internal dependencies and can be parallelized within the phase.

---

## 17. Decisions made during spec development

For traceability when implementation questions arise:

| Question | Decision | Rationale |
|---|---|---|
| Numeric IDs vs slug-only | Slug-only | Eliminates ID-collision races entirely |
| Auto-create branches vs stage for user | Auto-create | Matches existing `/sparkle:archive` pattern |
| Auto-merge for trivial PRs | No | If branch is protected, all merges go through human review |
| Per-archive vs batched learning consolidation | Per-archive | Simpler; rides on the feature branch's PR |
| Multi-write operations (e.g., link feat to task) | Commit to active feature branch | One PR with all related changes |
| Rolling chore branch: rebase vs append | Append-only | Avoids force-push hazards on shared branch |
| `/sparkle:doctor` auto-run vs on-demand | On-demand only | Respects user attention; opt-in via sparkle-config if desired |
| Fetch policy | Always-fetch on mutating commands; background on read-only | Safety on writes, snappiness on reads |
| Discovery cadence | Once per slash-command invocation | Per-turn would be absurd; per-command is sufficient |
| Default `metadata_branch` | `main` | Multi-stage opt-in via init prompt |
| Keep progress.md / learning-log.md / learning-metrics.md? | Cut all three | Narrative duplicates of git history + rule frontmatter; no command actually reads them for decisions. Removing simplifies the migration and eliminates write-only state. |