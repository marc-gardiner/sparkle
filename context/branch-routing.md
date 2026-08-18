# Branch Routing — Where Sparkle Writes Land

Sparkle never commits or merges locally into a **protected** branch (invariant 5 — see `docs/parallelization-redesign-v0.4.md` §1, §4). **This is the canonical statement of invariant 5** — every other file states it as "invariant 5," not by repeating the sentence. Enforced by `hooks/protected-branch-guard.sh` (a `PreToolUse` hook, no override) as a local backstop; not a replacement for GitHub branch protection, since Sparkle is installed into downstream repos whose server-side configuration it cannot assume. Every memory write happens on a routed branch; **which** target it reaches, and **how**, follow two orthogonal dimensions:

- **The file's taxonomy bucket** (below) decides the *target*: work-specific artifacts ride the code to `pr_target`; global Core State flows to `metadata_branch`.
- **The routing mode**, derived from config (`dedicated-lane ⇔ metadata_branch ∉ protected_branches`; see `${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`), decides *how* a Core State write reaches truth:
  - **Classic mode** (`metadata_branch ∈ protected_branches`): the write happens on a routed branch and reaches `metadata_branch` via PR. This is the model the Routing Table and Auto-Branching Sequence below describe.
  - **Dedicated-lane mode** (`metadata_branch = sparkle-metadata`, unprotected): bookkeeping pushes **directly** to the unprotected `sparkle-metadata`; CI auto-syncs it to the protected `pr_target` (see `## Dedicated-lane mode` below). Invariant 5 still holds — `sparkle-metadata` is not protected, and the CI sync (not sparkle) lands the memory-only delta on `pr_target`.

`metadata_branch`, `protected_branches`, and `pr_target` come from `.sparkle/sparkle-config.md`.

---

## Memory File Taxonomy

Every memory path falls into **exactly one** bucket. This is the authoritative anti-confusion table: when an agent is unsure what to branch off or where a write lands, classify the file here first. Commands and the project `CLAUDE.md` point here.

| Bucket | Files | Base ref / lives on → flows to | Why |
|---|---|---|---|
| **Core State** (global, cross-task truth) | `sparkle-config.md`, `product.md`, `standards.md`, `architecture.md`, `technology.md`, `roadmap/**`, `agent-rules/**` (incl. `_learned/**`), `agent-rules-index.md`, `archive/**`, `c4/**`, `ux-patterns.md`, `uat-config.md` | base `origin/<metadata_branch>` → `metadata_branch` via `chore/sparkle-admin` (or `chore/sparkle-init` / `chore/sparkle-upgrade-*`) | True regardless of any one task; the shared baseline every command reads via `git show <metadata_branch>:…` |
| **Work-Specific** (one task's artifacts) | `tasks/<slug>.md`, `creative/<slug>-*.md`, `reflection/<slug>-*.md` | base `origin/<pr_target>` → `pr_target` riding `feature/<slug>` (`task/<slug>` for Level 1) with the code diff | Only meaningful for this task; belongs with the code diff it describes, reviewed in the same PR |

**Collapse rule (single-branch projects):** when `pr_target == metadata_branch` (the `/sparkle:init` default — no separate `dev`), both buckets resolve to the same branch and target. Every split below collapses to today's single-PR behavior with **zero** regression. The split only materializes when a project promotes through a distinct `pr_target` (e.g. `dev`).

### Base Ref by Bucket

The base ref a branch is cut from — and therefore the baseline for every "what did this branch add" computation (rebase target, diff range, `git log A..B` range, owner attribution, merged-detection) — follows the bucket of the work the branch carries:

| Branch | Base ref | Rationale |
|---|---|---|
| `feature/<slug>`, `task/<slug>` | `origin/<pr_target>` | Work-Specific + code; keeps the branch current with the code line it merges into, so the diff is meaningful |
| `chore/sparkle-admin`, `chore/sparkle-init`, `chore/sparkle-upgrade-*` | `origin/<metadata_branch>` | Pure Core State |

Any range/diff/merged check **must** use the branch's own base ref. Using `metadata_branch` as the baseline for a `feature/*` branch based on `pr_target` would wrongly count all of `pr_target`'s lead over `metadata_branch` as branch-unique (skewing scope diffs and owner attribution). When collapsed, both refs are identical, so this is invisible.

---

## Routing Table

| Operation | Branch (base ref) | PR target |
|---|---|---|
| `/sparkle:init` | `chore/sparkle-init` (off `origin/<metadata_branch>`) | `metadata_branch` |
| `/sparkle:task <title>` (Level 1) | `task/<slug>` (created at task time, off `origin/<pr_target>`) | `pr_target` |
| `/sparkle:plan <title-or-feat>` | `feature/<slug>` (created at plan time off `origin/<pr_target>`, holds plan + later impl) | `pr_target` |
| `/sparkle:creative`, `build`, `reflect` | the active `feature/<slug>` branch | (no PR yet) |
| `/sparkle:ship` (Work-Specific: code, `tasks/<slug>.md` COMPLETE marker, `creative/`, `reflection/`) | the active `feature/<slug>` branch | `pr_target` (PR opened or extended) |
| `/sparkle:ship` (Core State bookkeeping: `archive/<slug>-*`, `_learned/**` consolidation, `roadmap/<feat>` status) | **`chore/sparkle-admin`** when split; rides the feature branch when collapsed | `metadata_branch` (admin PR) when split |
| `/sparkle:roadmap *` (all admin operations) | **`chore/sparkle-admin`** (long-lived rolling, off `origin/<metadata_branch>`) | `metadata_branch` |
| `/sparkle:roadmap feature link <feat> <slug>` | Core State → `chore/sparkle-admin` when split; rides the active `feature/<slug>` branch when collapsed | `metadata_branch` (or rides along when collapsed) |
| Other memory-writing commands (`/sparkle:c4`, `/sparkle:rules-index`, `/sparkle:ux-ingest`, UAT artifacts when `artifact_git_policy: commit`) | `chore/sparkle-admin` (off `origin/<metadata_branch>`) | `metadata_branch` |

> **Archive splits into two PRs only when `pr_target != metadata_branch`.** The feature PR (to `pr_target`) carries the code + Work-Specific docs; a second commit on the rolling `chore/sparkle-admin` PR carries the Core State bookkeeping to `metadata_branch`. When collapsed, all of it rides the single feature PR exactly as before. See `${CLAUDE_PLUGIN_ROOT}/commands/ship.md`'s `land.archive` § Route Bookkeeping by Taxonomy Bucket.

---

## Auto-Branching Sequence

For protected-branch projects, every mutating command begins:

```
1. Run discovery (${CLAUDE_PLUGIN_ROOT}/context/discovery.md)
2. Determine target branch from operation type (table above)
3. If target branch doesn't exist locally: branch off its base ref per
   § Base Ref by Bucket (feature/task → origin/<pr_target>; chore/* →
   origin/<metadata_branch>), switch
4. Make writes
5. Self-register in the team roster if missing (see `## Team Roster (self-populating)` below)
6. Commit with conventional message (roster edit, if any, rides along in this commit)
7. Push to origin
   If the push is rejected non-fast-forward (a concurrent writer pushed first):
     a. `git pull --rebase origin <branch>`  — rebases YOUR own un-pushed commits
        onto the shared branch tip. This keeps the *shared* history append-only;
        it never rewrites or force-pushes commits another writer already pushed.
     b. Re-run the clean-tree gate if the rebase touched memory files; on a
        rebase conflict, HALT with conflict instructions (do not auto-resolve).
     c. Re-push. Repeat a–c if it races again.
8. If branch has no open PR: provision this PR's category label, then open the PR
   via gh with `--label`. Provision first — `gh` silently drops `--label`
   for a non-existent label (see `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md`
   § Label provisioning). Feature/task branches → `sparkle:feature`; the rolling
   admin branch → `sparkle:chore-admin`.
   If branch has an open PR: PR auto-updates from the new push (ensure the label
   is present; attach it if missing).
9. Print PR URL
```

PR title/body/label conventions: `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md`.

---

## Team Roster (self-populating)

`.sparkle/sparkle-config.md` carries a `team:` map (git email → friendly first name) used for owner attribution and all human-facing displays (see `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` § Owner Attribution). Rather than collecting every member up front at init, the roster is **crowd-sourced** — each contributor self-registers on their first write, and the entry rides along on whatever branch the command is already pushing.

Step 5 of the auto-branching sequence (and the chore-branch flow below), run **before commit** on v2 projects where `sparkle-config.md` exists:

```
1. id_email=$(git config user.email)   # stable key; skip silently if unset
2. Read the `team:` map from sparkle-config.md on the CURRENT branch
   (the branch this command is writing to — picks up an entry you already
   added earlier on this branch).
3. If `team:` already has a key matching id_email → done, write nothing.
4. Otherwise add `  <id_email>: <friendly name>`:
     - friendly name default = first token of `git config user.name`
     - if interactive, confirm/override the name with that default pre-filled;
       if non-interactive (sub-agent / --yes), use the default without prompting
   Include the edit in the command's existing commit (step 6). Never open a
   separate PR or block the command on it.
```

Idempotent by construction: the map is keyed on email, so a re-add (e.g. from a different branch before yours merged) collides on the same key and dedupes on merge. The entry becomes visible to other devs' displays once the carrying PR merges to `metadata_branch` — eventually-consistent, which is fine for a roster.

**If the PR CLI (`gh`) is missing or unauthenticated**: halt before step 7, leave the branch pushed, print the branch URL so the user can open the PR manually. **Never silently fall back to a direct commit on a protected branch.**

---

## Rolling `chore/sparkle-admin` PR

A single long-lived branch absorbs every admin operation (roadmap edits, version management, learning curation, etc.) so 20–50 admin PRs/week collapse into a handful:

- **Append-only commits** — never rebase or force-push *commits already pushed to* the shared rolling branch. Each admin operation is a single commit with a clear message; the PR accumulates commits between merges.
  - **Exception — your own un-pushed commits**: if your push is rejected non-fast-forward, `git pull --rebase origin chore/sparkle-admin` to replay *your local, not-yet-shared* commit(s) on top of the new tip, then re-push (auto-branching step 6). This is the sanctioned recovery: it leaves the shared, already-pushed history untouched and append-only. The prohibition is on rewriting *shared* history, not on rebasing commits only you hold.
- **PR description auto-updates** with a running list of changes since branch creation:
  ```
  ## Changes
  - Created roadmap feature: newsletter-distribution
  - Moved feature payment-integration to v1.1
  - ...
  ```
- **Cadence**: review-and-merge happens on demand or on the team's preferred rhythm (e.g., end of day). The PR is *expected* to stay open and accumulate.
- **Post-merge (idempotent re-creation)**: after the PR merges, the branch is reset to the new `metadata_branch` HEAD and a fresh PR opened. With N writers this must be a create-or-attach, not an unconditional reset, or two writers both reset and open duplicate/divergent PRs. At discovery, when the remote `chore/sparkle-admin` PR is merged/closed:
  1. `git fetch origin --prune`, then check whether a *new* `origin/chore/sparkle-admin` already exists (a concurrent writer re-created it).
  2. **If it exists** — attach: branch off / fast-forward to `origin/chore/sparkle-admin` and append your commit (use the F1 rebase-own-commits recovery if your push races).
  3. **If it does not exist** — you are the first writer: reset the branch to `origin/<metadata_branch>` HEAD, push (which creates it), and open the fresh PR. A later non-fast-forward rejection means someone beat you to step 3; fall back to step 2.

  The opened-PR check is keyed on the remote branch, so the second writer finds the just-created PR and extends it rather than opening a duplicate.

---

## Dedicated-lane mode (`sparkle-metadata`)

When `metadata_branch = sparkle-metadata` and it is **not** in `protected_branches` (teams; see
`${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`), routing changes for **bookkeeping
only**:

- **Bookkeeping writes** (`/sparkle:roadmap *`, `/sparkle:c4`, `/sparkle:rules-index`, `/sparkle:ux-ingest`,
  UAT artifacts when committed, learning curation) push **directly** to `sparkle-metadata` — the
  rolling `chore/sparkle-admin` PR collapses to a direct push; **no bookkeeping PR is opened**.
  The auto-branching sequence still runs discovery, self-registers the roster, commits with a
  conventional message, and on non-fast-forward rejection rebases your own un-pushed commits
  and re-pushes — it simply targets `sparkle-metadata` and skips PR creation (steps 8–9).
- **Reads** are unchanged: `git show sparkle-metadata:.sparkle/...` for baseline/completed
  state.
- **Code archives are unchanged**: `/sparkle:ship` still opens a PR to `pr_target` (reviewed +
  deployed there as today). Feature/task branches and worktrees are unchanged.
- **CI lands truth on `pr_target`**: the `Guard`+`Sync` automation
  (`${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`) merges `sparkle-metadata → pr_target`
  automatically. sparkle does not itself push to `pr_target`.

Classic mode (`metadata_branch ∈ protected_branches`) is unchanged: the Routing Table, the
rolling `chore/sparkle-admin` PR, and the Auto-Branching Sequence above apply as written.

---

## Chore Branches and Worktrees

Spinning a worktree for a one-file admin edit is heavyweight. Chore operations (`chore/sparkle-admin`, `chore/sparkle-init`, `chore/sparkle-upgrade-*`) skip worktrees and use stash-around-checkout in the primary checkout:

```
1. git stash push --include-untracked   (only if the working tree is dirty with NON-memory changes;
                                         dirty memory state already halted the command — invariant 7)
2. git checkout <chore-branch>          (create off origin/<metadata_branch> if missing)
3. write → self-register in team roster if missing → commit → push
4. git checkout <previous branch>
5. git stash pop                        (if stashed in 1)
```

Worktrees are reserved for `feature/*` branches (see `${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` § Worktree Operations for worktree mechanics and `worktree_root` layout).