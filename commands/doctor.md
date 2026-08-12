---
description: Health check for Sparkle git/config state (on-demand; --normalize reconciles structure drift, PR labels, and CODEOWNERS)
argument-hint: [--normalize] [--dry-run]
---

# SPARKLE-DOCTOR Command - Git/Config Health Check

Validates the project's Sparkle git and configuration state and reports green/yellow/red per check, with a one-line fix for every issue.

**On-demand only.** Doctor is never auto-run on shell open or as the first command of the day — it runs when the user invokes it.

## Context Line (always first)

Before any other output, print the one-line context header per
`${CLAUDE_PLUGIN_ROOT}/context/context-line.md`:

```
[<repo> · <branch>[ (Phase X/Y)] · → <promotion chain> · <N> in-flight by team]
```

Computing the line must never block the command — on any error, print the
short form `[<repo> · <branch>]` and continue.

---

## Severity Vocabulary

- **GREEN** — check passed.
- **YELLOW** — degraded but workable; fix recommended.
- **RED** — sparkle workflows will misbehave; fix before running mutating commands.
- **ℹ INFO** — check not applicable to this project; skipped, never counted as a failure.

---

## Checks

Run every check; never stop at the first failure. Collect results, then render the report.

### C1: sparkle-config validity

- Use Glob to check `.sparkle/sparkle-config.md` exists. Missing → RED, fix: `Run /sparkle:init to create sparkle-config.md`.
- Use Grep for `\*\*Sparkle Version\*\*`. Missing → RED, fix: `Run /sparkle:init to stamp the memory version`.
- Validate the git keys (`metadata_branch`, `protected_branches`, `pr_target`, `worktree_root`) — each is required:
  - `metadata_branch` names an existing branch (`git show-ref --verify refs/heads/<branch>` or `refs/remotes/origin/<branch>`) → else RED, fix: `metadata_branch '<value>' does not exist`.
  - `pr_target` is listed in `protected_branches` or equals `metadata_branch` → else YELLOW, fix: `pr_target should normally equal metadata_branch`.
  - `worktree_root` is present and a writable-looking path (no validation beyond non-empty) → else RED, fix: `worktree_root is required — run /sparkle:init to set it`.

### C2: .gitignore covers .sparkle/.local/

- Use Glob to check whether `.sparkle/.local/` exists. Absent → ℹ INFO skip.
- If present:
  ```bash
  grep -E '(^|/)\.sparkle/\.local' .gitignore
  ```
  No match → YELLOW, fix: `Add '.sparkle/.local/' to .gitignore`.

### C3: CODEOWNERS for multi-dev projects

- Count contributors:
  ```bash
  git shortlog -sn --all | wc -l
  ```
- If >1 contributor AND `.github/CODEOWNERS` does not exist (Glob) → YELLOW, fix: `Create .github/CODEOWNERS routing .sparkle/ paths to a review group (offered by /sparkle:init)`.
- Single contributor or CODEOWNERS present → GREEN.

### C4: PR CLI installed and authenticated

- Only when `.sparkle/sparkle-config.md` declares `pr_target` (Grep). Absent → ℹ INFO skip.
- Detect provider per `${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` (remote URL mapping), then check the matching CLI as a separate Bash call:
  ```bash
  gh auth status
  ```
  (or `glab auth status` / `bb auth status` per provider)
- CLI missing or unauthenticated → RED, fix: `Install/authenticate <cli> — sparkle halts before PR creation without it (no silent direct-commit fallback)`.

### C5: Orphan branches / worktrees

- List both sides:
  ```bash
  git worktree list --porcelain
  ```
  ```bash
  git branch --list "feature/*" "task/*" "chore/*"
  ```
- A worktree whose branch no longer exists → YELLOW, fix: `git worktree remove <path> && git worktree prune`.
- A `feature/*`/`task/*` branch fully merged into the metadata branch but still present with no worktree → YELLOW, fix: `git branch -d <branch>` (or `/sparkle:go cleanup` on v2 projects).
- None found → GREEN.

### C6: metadata branch reflects merged sparkle PRs

- Requires a PR CLI (C4 vocabulary). Unavailable → ℹ INFO skip.
- ```bash
  gh pr list --state merged --search "sparkle" --limit 20 --json number,title,mergeCommit
  ```
- For each merged sparkle PR, verify the metadata branch contains its merge commit:
  ```bash
  git merge-base --is-ancestor <mergeCommit> <metadata_branch>
  ```
- Any miss → YELLOW, fix: `git fetch origin <metadata_branch> — local metadata branch is stale`.

### C7: No uncommitted memory edits anywhere

- For the current checkout AND every worktree from `git worktree list --porcelain`:
  ```bash
  git -C <worktree-path> status --porcelain -- .sparkle/
  ```
- Any non-empty output → RED, fix: `Commit or stash memory edits in <path> before running sparkle commands` (v2 invariant 7 — sparkle refuses to operate over uncommitted memory state).
- All clean → GREEN.

### C8: memory structure / naming drift

Detects drift from the canonical layout (`${CLAUDE_PLUGIN_ROOT}/context/memory-manifest.md`) at two levels: the directory itself (Step 0 — legacy `memory-bank/` from before the v4 rename) and, once the directory is correctly named, the files inside it (Step 1 — case/name collisions like `product.md` vs `productbrief.md`, mis-cased or misplaced files, merged-away names, and missing required files). **Report-only** (like every other check); the fix is `/sparkle:doctor --normalize`.

**Step 0 — directory name:**
- `.sparkle/` exists, `memory-bank/` absent → already on the current name; proceed to Step 1 against `.sparkle/`.
- `memory-bank/` exists, `.sparkle/` absent → **LEGACY-DIR** → RED, fix: `/sparkle:doctor --normalize` (renames the whole directory via `git mv`, preserving history).
- Both exist → **DIR-COLLISION** → RED, manual resolution required — normalize never auto-merges two directories' worth of content; report both paths and stop (skip Step 1 until resolved).
- Neither exists → not yet initialized; unchanged from prior behavior, point to `/sparkle:init`.

**Step 1 — file-level drift** (only once Step 0 is clean):
- Enumerate tracked memory paths with **git, not a working-tree glob** (git is case-sensitive; a case-insensitive filesystem can hide one side of a collision):
  ```bash
  git ls-files -- .sparkle/
  ```
  Also list working-tree entries (`git status --porcelain -- .sparkle/` + a plain listing) so untracked drift is caught too.
- Classify every basename against the manifest using its **Drift Classification Rule** (case-fold based, general — never hard-code individual filenames). Severities:
  - **COLLISION** (two paths case-fold to the same canonical name, both content-bearing) → **RED**, fix: `/sparkle:doctor --normalize` (keeps canonical, archives the variant for manual merge).
  - **VARIANT** (single mis-cased file, e.g. `productbrief.md` → `product.md`) or **MISPLACED** → **YELLOW**, fix: `/sparkle:doctor --normalize`.
  - **MERGED** (a merged-away name like `projectbrief.md` present) → **YELLOW**, fix: `/sparkle:doctor --normalize` (merges content into its new home, then removes the old file).
  - **MISSING** required canonical file/dir → **YELLOW**, fix: `Run /sparkle:init (or restore <file>)`.
  - **STRAY** (unknown file) → **ℹ INFO**, advisory only — never flagged for deletion.
- No drift at either step → GREEN.

### C9: sparkle PR labels defined

Sparkle attaches a `sparkle:*` category label to every PR it opens; `gh` silently drops `--label` for a label that doesn't exist in the repo, so missing labels break label-based review routing/automation invisibly (see `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md`).

- Requires a PR CLI (same vocabulary as C4). Unavailable/unauthed → ℹ INFO skip (`no PR CLI — cannot verify labels`).
- List the repo's labels and check the canonical set is present:
  ```bash
  gh label list --limit 200 --json name -q '.[].name'
  ```
  Canonical set: `sparkle:feature`, `sparkle:chore-admin`, `sparkle:learning-consolidation`, `sparkle:init`, `sparkle:migration`.
- Any missing → YELLOW, fix: `Run /sparkle:doctor --normalize to provision the sparkle:* label set` (or `/sparkle:init` on a fresh project).
- All present → GREEN.

(GitLab/Bitbucket: check via `glab label list` / the provider equivalent; if the CLI can't list labels, ℹ INFO skip.)

### C10: dedicated-lane integrity

Applies **only in dedicated-lane mode** (`metadata_branch` set and ∉ `protected_branches`;
see `${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`). Classic mode → ℹ INFO
skip (`not in dedicated-lane mode`).

- `metadata_branch` (`sparkle-metadata`) exists (`git show-ref`) → else RED, fix:
  `Run /sparkle:doctor --normalize to create the sparkle-metadata branch`.
- `metadata_branch` is **not** listed in `protected_branches` → else RED, fix:
  `sparkle-metadata must be unprotected — remove it from protected_branches`.
- **Memory-only invariant** holds — the branch differs from `pr_target` only under
  `.sparkle/`:
  ```bash
  git diff --name-only origin/<pr_target>...sparkle-metadata | grep -v '^\.sparkle/' | head
  ```
  Any output (paths outside `.sparkle/`) → RED, fix:
  `Out-of-scope files on sparkle-metadata — the Guard job reverts these; investigate <path>`.
- All hold → GREEN.

### C11: sync automation present

Applies only in dedicated-lane mode (same gate as C10) → else ℹ INFO skip.

- The workflow matching `sync_automation` exists: GitHub → `.github/workflows/sparkle-metadata-sync.yml`
  (Glob); GitLab → `.gitlab-ci.yml` references the sync include; Azure → the pipeline YAML.
  Missing → RED, fix: `Run /sparkle:doctor --normalize to scaffold the sync automation`.
- `sync_automation: none` while in dedicated-lane mode → YELLOW, fix:
  `No sync automation scaffolded — run /sparkle:doctor --normalize`.
- Labels `sparkle:sync` and `needs-manual-review` exist (PR CLI; reuse C9 vocabulary; no CLI →
  ℹ INFO skip) → else YELLOW, fix: `Run /sparkle:doctor --normalize to provision sync labels`.
- `ANTHROPIC_API_KEY` secret present — **best-effort probe only, never blocks**:
  ```bash
  gh secret list 2>/dev/null | grep -q ANTHROPIC_API_KEY && echo present || echo unknown-or-absent
  ```
  Absent/unknown → YELLOW, fix:
  `Add an ANTHROPIC_API_KEY repo secret so the Sync job can resolve conflicts agentically`.
- All present → GREEN.

---

## Output Format

```
SPARKLE DOCTOR

  C1 sparkle-config validity .......... GREEN
  C2 .gitignore covers .local/ ....... ℹ INFO  (.sparkle/.local/ not present)
  C3 CODEOWNERS ...................... YELLOW  Create .github/CODEOWNERS routing .sparkle/ paths
  C4 PR CLI authenticated ............ ℹ INFO  (no pr_target configured)
  C5 orphan branches/worktrees ....... GREEN
  C6 metadata branch current ......... ℹ INFO  (no PR CLI)
  C7 no uncommitted memory edits  GREEN
  C8 structure/naming drift .......... RED     product.md + productbrief.md collide — run /sparkle:doctor --normalize
  C9 sparkle PR labels defined ........ YELLOW  3 of 5 sparkle:* labels missing — run /sparkle:doctor --normalize
  C10 dedicated-lane integrity ....... ℹ INFO  (not in dedicated-lane mode)
  C11 sync automation present ........ ℹ INFO  (not in dedicated-lane mode)

DOCTOR: 3 green, 2 yellow, 1 red
```

Every YELLOW/RED line carries its one-line fix. End with the summary line `DOCTOR: <N> green, <M> yellow, <K> red`. When C8 finds drift, list each affected file under it with its classification (COLLISION/VARIANT/MISPLACED/MERGED/MISSING). For a MERGED file that splits across several targets, name each target.

---

## --normalize Mode

Reconciles drift back to the canonical state: **C8** structure/naming drift, the **C9** label set, (multi-contributor) the **C3** CODEOWNERS starter, and (dedicated-lane mode) **C10/C11** the `sparkle-metadata` branch + sync automation. Unlike the read-only report, this **writes** — file writes route through a PR exactly like every other mutating command (never a direct commit to a protected branch); label provisioning is a repo-API operation (`gh label create`) and happens directly.

**Pre-conditions** (halt if unmet):
- Run discovery + the clean-tree gate first (invariant 7). Uncommitted memory edits → HALT.

**Sequence:**

1. Run C8 Step 0 (directory-level) detection.
   - **LEGACY-DIR** → `git mv memory-bank .sparkle` — a single whole-directory move, which preserves per-file history far better than recreating each file under the new name. Do this before anything else below, so Step 3 onward already sees `.sparkle/`.
   - **DIR-COLLISION** → halt normalize here, report both `memory-bank/` and `.sparkle/` with their contents, and require manual resolution (merge or remove one) before re-running. Never auto-merge two directories' worth of content.
2. Run C8 Step 1 (file-level) detection to build the drift list (using `git ls-files` for case-accuracy) against `.sparkle/`.
3. **Preview** every planned change and require confirmation before writing (treat as a dry-run when `--dry-run` is passed — print and stop):
   - **VARIANT / MISPLACED** → `git mv <actual> <canonical>` (rename to canonical casing / correct directory). On a case-insensitive filesystem, rename via a temp name (`git mv productbrief.md _tmp && git mv _tmp product.md`) so the case-only change takes.
   - **COLLISION, only one side content-bearing** → keep the content-bearing file under the canonical name; delete the empty one.
   - **COLLISION, both content-bearing** → keep the canonical-cased file; move the variant to `.sparkle/.archive-drift/<name>.<n>` (committed, not deleted) and flag it **RED** in the summary as needing a manual merge. Never auto-merge prose.
   - **MERGED** (e.g. `projectbrief.md`) → append its content into the new home under the manifest's heading (e.g. `product.md` § `## Project Foundation (merged from projectbrief.md)`), then `git rm` the old file. Never discard content.
     - A merged-away file with **several rows** in the manifest table is split section-by-section: match each `##`/`###` heading in the old file against the rows' `Sections` lists (heading text only, ignoring level, so a name that appeared at two levels in the old file collapses into one), append each matched block under its row's heading in that row's target file, and send **everything unmatched to the row marked `remainder`**. Nothing is dropped, and an unrecognized hand-added heading lands somewhere a human will find it.
     - When the old file is one of several merging into the same target, append in manifest-row order so the result is stable across runs.
   - **MISSING** → report only (normalize never fabricates content); point to `/sparkle:init`.
   - **STRAY** → never touched; reported with its C8 guidance.
4. **Provision the C9 label set** (idempotent; runs directly, not via the admin PR — labels are repo-side, not files). Skip silently if no PR CLI. Using the `ensure_label` helper from `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` § Label provisioning, ensure all five `sparkle:*` labels exist:
   ```bash
   ensure_label() { gh label create "$1" --color "$2" --description "$3" 2>/dev/null || true; }
   ensure_label "sparkle:feature"                0e8a16 "Sparkle: feature/task work"
   ensure_label "sparkle:chore-admin"            1d76db "Sparkle: rolling admin operations"
   ensure_label "sparkle:learning-consolidation" 5319e7 "Sparkle: learned-rule consolidation"
   ensure_label "sparkle:init"                   c5def5 "Sparkle: state initialization"
   ensure_label "sparkle:migration"              d93f0b "Sparkle: structural migration"
   ```
5. **CODEOWNERS backfill (C3)** — only when there is >1 contributor (`git shortlog -sn --all | wc -l`) AND `.github/CODEOWNERS` is absent. Offer to write the starter entry from `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` § CODEOWNERS Routing (confirm the review group; treat `--dry-run`/non-interactive as "show, don't write"). This is a tracked file, so it rides the same admin PR as the C8 changes.
6. Route the **file** writes (the directory move if it fired, C8 file renames/moves, CODEOWNERS) per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`: make the changes on `chore/sparkle-admin`, commit with a conventional message (`chore(memory): normalize structure drift` — or `chore(memory): migrate memory-bank/ to .sparkle/` when the directory move fired), push, and open/extend the rolling admin PR. If the PR CLI is missing/unauthed: halt, leave the branch pushed, print the URL (no direct commit). (Label provisioning in step 4 already happened directly and needs no PR.)
7. Print a summary: directory migration status (if applicable), per-file action taken, labels provisioned, CODEOWNERS status, plus any RED manual-merge items the user must resolve.
8. **Dedicated-lane reconciliation** (only in dedicated-lane mode): create `sparkle-metadata` off
   `pr_target` if missing; scaffold the sync automation for the detected host and best-effort
   circuit-breaker patch (reuse `${CLAUDE_PLUGIN_ROOT}/commands/init.md` § 5b steps b–c);
   provision `sparkle:sync` + `needs-manual-review` (repo-API, direct). Print the
   `ANTHROPIC_API_KEY` instruction if the probe in C11 found it absent. File writes route
   through the normalize PR; label provisioning is direct.

**Idempotent**: re-running after a clean normalize finds no drift, all labels present, and writes nothing.

## Usage

```
/sparkle:doctor                # full health report (incl. C8 drift detection)
/sparkle:doctor --normalize    # reconcile C8 structure/naming drift via the rolling admin PR
/sparkle:doctor --normalize --dry-run   # preview the normalization without writing
```