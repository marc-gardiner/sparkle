# Parallelization Redesign v0.4 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Implement `docs/parallelization-redesign-v0.4.md` — eliminate shared mutable memory-bank state, route all memory-bank writes through PRs, and add discovery/DX primitives — across four independently shippable phases (v1.9.0, v1.10.0, v2.0.0).

**Architecture:** This plugin is markdown instruction files (commands/, context/, agents/, templates/). "Implementation" means authoring/rewriting those files. The normative source of truth is the spec at `docs/parallelization-redesign-v0.4.md` — every task cites the spec section it implements; where the spec gives verbatim content (tables, migration steps), use it verbatim. Phases land sequentially on one feature branch; each phase ends with a version bump + CHANGELOG entry + consistency audit so any phase boundary is a releasable state.

**Tech Stack:** Markdown command definitions, Keep-a-Changelog, semver, the `/release` skill's consistency audit as the test harness.

**Verification model (replaces TDD for this repo):** There is no test suite. Each phase's final task runs the audit checks from `.claude/skills/release.md` Step 5 (filename casing, structure diagram vs disk, stale references, migration-steps-present) via explicit grep/glob commands with expected results. A task is "passing" when its audit greps return the expected (usually empty) output.

**Branch:** `feature/parallelization-redesign-v0.4` off `main`. Commit after every task. Do NOT push or tag — releasing is the user's call via `/release`.

---

## File Structure

### Phase 1 (v1.9.0 — additive foundation)
- Create: `context/discovery.md` — discovery sequence helper (spec §5), advisory in 1.x
- Create: `commands/sparkle-doctor.md` — health checks (spec §11)
- Create: `context/context-line.md` — persistent context line definition (spec §7.2)
- Modify: all 15 `commands/sparkle-*.md` — insert Context Line step
- Modify: `commands/sparkle-upgrade.md` — framework additions: pre-flight git check, `--dry-run`, branch-aware finalize (spec §12.1); Migration 1.8.4→1.9.0 block
- Modify: `CLAUDE.md`, `README.md`, `templates/CLAUDE-template.md`, `CHANGELOG.md`, `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json`

### Phase 2 (v1.10.0 — migration tooling)
- Create: `context/slug-rules.md` — slug generation + collision policy + legacy_id resolution (spec §3)
- Modify: `commands/sparkle-upgrade.md` — Migration `1.x → 2.0.0` block (spec §12.3), v1-structure auto-detection guard (spec §12.4.7)
- Modify: `CHANGELOG.md`, version files

### Phase 3 (v2.0.0 — hard cutover)
- Create: `context/branch-routing.md` — branch routing table, auto-branching, rolling admin PR (spec §4)
- Modify: `context/discovery.md` — flip advisory→mandatory; invariants 6/7/8 enforcement; sync-before-resume (spec §5.4)
- Modify: `templates/task-template.md`, `templates/projectConfig-template.md`, `templates/CLAUDE-template.md`
- Modify: commands — `sparkle-task.md`, `sparkle-plan.md`, `sparkle-creative.md`, `sparkle-build.md`, `sparkle-reflect.md`, `sparkle-archive.md`, `sparkle-roadmap.md`, `sparkle-init.md`, `sparkle-verify.md`
- Modify: agents — `build-git-setup-agent.md`, `build-documentation-agent.md`, `reflection-agent.md`
- Modify: `context/levels/*.md` (14 files), `context/archive/*.md` (3 files), `context/git-operations.md`
- Modify: `.claude/skills/release.md` (canonical filename list), `CLAUDE.md`, `README.md`, `CHANGELOG.md`, version files

### Phase 4 (v2.0.0 — DX layer, same release)
- Create: `commands/sparkle.md` — single entrypoint with inference, team status, `cd`/`cleanup` helpers (spec §7.1, §8, §10)
- Create: `context/pr-conventions.md` — PR title prefixes, bodies, labels, CODEOWNERS (spec §9)
- Modify: `commands/sparkle-init.md` (CODEOWNERS offer), `README.md` (bcd helper), docs wiring, `CHANGELOG.md`

---

## Shared conventions for all tasks

- **Insertion anchor for the Context Line step** in command files: immediately after the first `---` separator following the command's title/intro block (i.e., before "Memory Bank Integration" or the first numbered Step). Title it `## Context Line (always first)`.
- **Commit message format:** `feat(phaseN): <what>` / `docs(phaseN): <what>`, body listing files, ending with `Co-Authored-By: Claude Fable 5 <noreply@anthropic.com>`.
- **Spec references are normative.** When a task says "per spec §X", open `docs/parallelization-redesign-v0.4.md` §X and transcribe its tables/blocks faithfully — do not paraphrase invariants.

---

# Phase 1 — Foundation (v1.9.0)

### Task 1: Branch setup

- [ ] **Step 1:** `git checkout -b feature/parallelization-redesign-v0.4` from `main`. Verify with `git branch --show-current` → `feature/parallelization-redesign-v0.4`.

### Task 2: Create `context/discovery.md`

**Files:** Create `context/discovery.md`

- [ ] **Step 1: Write the file** with these sections (content per spec §5, advisory framing for 1.x):
  1. Title + purpose: "Discovery — In-Flight Work Index. Helper utility that builds an in-memory index of all in-flight sparkle work from git refs. In 1.x this is **advisory** — commands MAY run it for status display. In 2.0 it becomes **mandatory** for mutating commands."
  2. `## Discovery Sequence` — the 7-step sequence from spec §5.1 verbatim (fetch --prune; local branch list `feature/* chore/* task/*`; ls-remote same patterns; worktree list --porcelain; per-branch `git show <branch>:memory-bank/tasks/<slug>.md`; build index `{slug → (branch, worktree?, phase, last-commit, owner)}`; refresh `memory-bank/.local/feature-index.json` advisory cache *only if `memory-bank/.local/` exists*). Note: in 1.x projects task files are `memory-bank/tasks/TASK-XXX.md` — read those when slug files don't exist.
  3. `## Truth Source per Question` — table from spec §5.2 verbatim, plus a 1.x compatibility row: "(1.x projects) task registry | `memory-bank/tasks.md` until migrated".
  4. `## Fetch Policy` — spec §5.3: mutating commands fetch synchronously; read-only commands display cached + background fetch with "syncing…" indicator; `--offline` flag skips fetch with `WARNING: cached refs only` banner.
  5. `## Cadence` — runs once at the start of every `/sparkle-*` invocation; result held in memory for the duration of that command; sub-agents reuse it; next invocation runs fresh.
  6. `## Owner Attribution` — owner = most recent committer on each branch: `git log -1 --format='%an' <branch>`.
  7. `## Cache Format` — `memory-bank/.local/feature-index.json`: `{ "generated_at": ISO8601, "features": [ { "slug", "branch", "worktree", "phase", "last_commit", "owner" } ] }`; advisory only, never a truth source.
- [ ] **Step 2: Verify** — `grep -c '^## ' context/discovery.md` ≥ 5; file references spec sections.
- [ ] **Step 3: Commit** — `git add context/discovery.md && git commit -m "feat(phase1): add discovery helper context (spec §5)"`.

### Task 3: Create `commands/sparkle-doctor.md`

**Files:** Create `commands/sparkle-doctor.md`

- [ ] **Step 1: Write the command** with frontmatter:
  ```markdown
  ---
  description: Health check for Sparkle git/config state (on-demand; doubles as migration pre-flight)
  argument-hint: [--pre-flight]
  ---
  ```
  Sections:
  1. Intro: on-demand only (spec §11 — never auto-run); doubles as the pre-flight check for structural migrations (`--pre-flight` mode used by `/sparkle-upgrade`).
  2. `## Checks` — one numbered check per spec §11 bullet. Each check defines: how to run it (exact bash or Glob/Grep), pass condition, and the one-line fix. The seven checks:
     - **C1 projectConfig validity**: `memory-bank/projectConfig.md` exists and has `**Sparkle Version**`. v2 keys (`metadata_branch`, `protected_branches`, `pr_target`, `worktree_root`) are checked **only if present** — on pre-2.0 projects their absence is ℹ INFO, not a failure (success criterion: doctor passes on v1.8 projects).
     - **C2 gitignore coverage**: if `memory-bank/.local/` exists, `.gitignore` must cover it (`grep -E '(^|/)memory-bank/\.local' .gitignore`). Absent dir → INFO skip.
     - **C3 CODEOWNERS presence**: if `git shortlog -sn --all | wc -l` > 1 and no `.github/CODEOWNERS` → YELLOW with fix "create CODEOWNERS routing memory-bank/ paths".
     - **C4 PR CLI authed**: if projectConfig has `pr_target`: detect provider per `context/git-operations.md`, run `gh auth status` (or glab/bb equivalent). Unauthed → RED. No `pr_target` key → INFO skip.
     - **C5 orphans**: `git worktree list --porcelain` vs `git branch --list 'feature/*' 'task/*' 'chore/*'` — worktree without branch or branch without worktree → YELLOW, fix `/sparkle cleanup` (v2) or manual `git worktree remove` / `git branch -d`.
     - **C6 metadata-branch consistency**: for each closed sparkle PR (if PR CLI available: `gh pr list --state merged --search "sparkle" --limit 20`), verify the metadata branch contains its merge commit. Failures → YELLOW. No PR CLI → INFO skip.
     - **C7 uncommitted memory-bank edits**: `git status --porcelain -- memory-bank/` non-empty in any worktree (iterate `git worktree list --porcelain`) → RED with fix "commit or stash before running sparkle commands".
  3. `## Output format` — green/yellow/red per check, one-line fix per issue, summary line `DOCTOR: <N> green, <M> yellow, <K> red`.
  4. `## --pre-flight mode` — used by structural migrations (spec §12.1 Addition 1): additionally lists in-flight `feature/*`/`task/*` branches with count; returns the count so the migration can prompt drain/include/abort; RED on C7 halts migration.
- [ ] **Step 2: Verify** — all 7 checks present (`grep -c '^- \*\*C' commands/sparkle-doctor.md` or equivalent = 7); no check unconditionally requires v2-only config keys.
- [ ] **Step 3: Commit** — `git commit -m "feat(phase1): add /sparkle-doctor command (spec §11)"`.

### Task 4: Create `context/context-line.md`

**Files:** Create `context/context-line.md`

- [ ] **Step 1: Write the file**:
  1. Purpose: every `/sparkle-*` command prints a one-line context header before any other output (spec §7.2).
  2. Format: `[<repo> · <branch>[ (Phase X/Y)] · → <promotion chain> · <N> in-flight by team]`
  3. How to compute each segment, with graceful degradation:
     - repo: `basename "$(git rev-parse --show-toplevel)"`
     - branch: `git branch --show-current`; phase suffix only when the current branch is `feature/*`/`task/*` and the task file (1.x: `memory-bank/tasks/TASK-XXX.md` matching the branch; 2.0: `memory-bank/tasks/<slug>.md`) declares phases.
     - promotion chain: from `projectConfig.md` `metadata_branch`/`protected_branches` when present (e.g., `→ dev → main`); fallback to the repo default branch (`→ main`).
     - in-flight count: from discovery (`context/discovery.md`) when it has run; fallback `git branch -r --list 'origin/feature/*' 'origin/task/*' | wc -l` from cached refs; omit segment entirely if not a git repo.
  4. Failure mode: computing the line must never block the command — on any error, print `[<repo> · <branch>]` and continue.
  5. Shell prompt integration: documented as opt-in (point to `tools/context-status-line/`).
- [ ] **Step 2: Commit** — `git commit -m "feat(phase1): add persistent context line definition (spec §7.2)"`.

### Task 5: Wire the Context Line step into all 15 commands

**Files:** Modify every `commands/sparkle-*.md` (15 files: archive, build, c4, creative, init, plan, reflect, roadmap, rules-index, task, uat, uat-init, upgrade, ux-ingest, verify)

- [ ] **Step 1:** Insert this exact block into each file at the shared anchor (after the first `---` separator following the title/intro, before Memory Bank Integration / Step 0):
  ```markdown
  ## Context Line (always first)

  Before any other output, print the one-line context header per
  `${CLAUDE_PLUGIN_ROOT}/context/context-line.md`:

  ```
  [<repo> · <branch>[ (Phase X/Y)] · → <promotion chain> · <N> in-flight by team]
  ```

  Computing the line must never block the command — on any error, print the
  short form `[<repo> · <branch>]` and continue.

  ---
  ```
- [ ] **Step 2: Verify** — `grep -l "Context Line (always first)" commands/*.md | wc -l` → `15`.
- [ ] **Step 3: Commit** — `git commit -m "feat(phase1): print persistent context line in every command"`.

### Task 6: Migration framework additions in `commands/sparkle-upgrade.md`

**Files:** Modify `commands/sparkle-upgrade.md`

- [ ] **Step 1: `--dry-run` support (spec §12.1 Addition 2).** Change frontmatter `argument-hint` to `[--dry-run]`. In `## Workflow` before Step 1, add `### Mode: --dry-run` — when present, every migration step prints its planned actions (sample renames, document splits, sections to add) **without writing**; at the end print `DRY RUN COMPLETE — no changes written. Re-run /sparkle-upgrade without --dry-run to apply.`; version stamps are also skipped.
- [ ] **Step 2: Pre-flight git state check (Addition 1).** Add `### Step 1.5: Pre-Flight (structural migrations only)` between Step 1 and Step 2: if the migration chain contains any migration marked `**Structural**: yes`, run `/sparkle-doctor --pre-flight` (per `commands/sparkle-doctor.md`); >0 in-flight branches → prompt `drain / include (--include-in-flight) / abort`; uncommitted memory-bank edits anywhere → HALT. Non-structural chains skip this step. Also document the `**Structural**: yes|no` marker in the "Adding Migration Steps" maintainer section (default: no).
- [ ] **Step 3: Branch-aware finalize (Addition 3).** Rewrite `### Step 3: Finalize` item 2's commit guidance: detect `protected_branches` from `memory-bank/projectConfig.md` (if the key is absent — pre-v2 project — ask the user "Are direct commits to <current branch> allowed, or does your team require PRs?"); if current branch is protected: create `chore/sparkle-upgrade-<version>`, commit there, push, open PR via gh/glab/bb (per `context/git-operations.md`), print PR URL; if the PR CLI is missing/unauthed: halt before PR creation, leave branch pushed, print branch URL — **no silent fallback to direct commit**; if not protected: keep existing direct-commit instructions.
- [ ] **Step 4: Verify** — file contains `--dry-run`, `Pre-Flight`, `protected_branches`, and the maintainer section documents the `Structural` marker.
- [ ] **Step 5: Commit** — `git commit -m "feat(phase1): migration framework — dry-run, pre-flight, branch-aware finalize (spec §12.1)"`.

### Task 7: Migration block 1.8.4 → 1.9.0

**Files:** Modify `commands/sparkle-upgrade.md` (add block above Step 3, after the 1.8.3→1.8.4 block)

- [ ] **Step 1: Add the block:**
  ```markdown
  #### Migration: 1.8.4 → 1.9.0

  **Context**: v1.9.0 is the additive foundation for the v2.0 parallelization
  redesign (see docs/parallelization-redesign-v0.4.md). It ships /sparkle-doctor,
  the persistent context line, the discovery helper, and migration-framework
  upgrades (--dry-run, pre-flight, branch-aware finalize). No memory bank file
  structure changes.

  **Structural**: no

  **Steps:**

  1. **Add `/sparkle-doctor` to CLAUDE.md command table** if not present:
     - Use Grep to search `CLAUDE.md` for `sparkle-doctor`
     - If NOT found AND CLAUDE.md contains the command table:
       - Find the `/sparkle-verify` row, insert after it:
         | `/sparkle-doctor` | Git/config health check (on-demand) | - |

  2. **Stamp version**: Update `memory-bank/projectConfig.md` → `**Sparkle Version**: 1.9.0`

  **Idempotency**: Grep-gated.

  **Display after completion:**
  Migration 1.8.4 → 1.9.0: COMPLETE
  - Added /sparkle-doctor to CLAUDE.md command table (if missing)
  ```
- [ ] **Step 2: Commit** — `git commit -m "feat(phase1): add 1.8.4→1.9.0 migration block"`.

### Task 8: Phase 1 docs wiring + version bump to 1.9.0

**Files:** Modify `CLAUDE.md`, `README.md`, `templates/CLAUDE-template.md`, `CHANGELOG.md`, `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json`

- [ ] **Step 1:** Add `/sparkle-doctor` row to the command tables in `CLAUDE.md`, `README.md`, and `templates/CLAUDE-template.md` (match each table's existing style). Update `CLAUDE.md` plugin-structure tree: `commands/sparkle-doctor.md`, `context/discovery.md`, `context/context-line.md`. Update the "10 slash commands" counts to 11 where stated.
- [ ] **Step 2:** Add CHANGELOG entry `## [1.9.0] - 2026-06-11` summarizing: /sparkle-doctor, context line, discovery helper, migration framework additions (Added section), per the Keep-a-Changelog style of existing entries. Reference the spec doc.
- [ ] **Step 3:** Bump `version` to `1.9.0` in `plugin.json`; bump `metadata.version` and `plugins[0].version` in `marketplace.json`.
- [ ] **Step 4: Phase 1 audit:**
  - `grep -rn "phase branch\|phase-branch\|activeContext" templates/ CLAUDE.md` → empty
  - Structure diagram in CLAUDE.md lists exactly the files on disk for the dirs it covers
  - `grep -n "sparkle-doctor" CLAUDE.md README.md templates/CLAUDE-template.md` → ≥1 hit each
  - plugin.json and marketplace.json versions match
- [ ] **Step 5: Commit** — `git commit -m "feat(phase1): ship v1.9.0 — doctor, context line, discovery, migration framework"`.

---

# Phase 2 — Migration tooling (v1.10.0)

### Task 9: Create `context/slug-rules.md`

**Files:** Create `context/slug-rules.md`

- [ ] **Step 1: Write the file** per spec §3:
  1. `## Generation` — kebab-case; ≤60 chars; derived from human title: lowercase → strip punctuation → spaces→hyphens → collapse repeats → trim hyphens → truncate at 60 on a word boundary. Worked examples: `"Fix auth NULL pointer!"` → `fix-auth-null-pointer`; 70-char title → truncated example. User override: `--slug <value>` (validated against the same charset/length).
  2. `## Collision policy — creation time` — discovery shows existing in-flight slugs; on conflict offer (a) resume existing branch (b) different slug, with suggestions sourced from `git log --oneline -10 <existing-branch>` (c) abort.
  3. `## Collision policy — merge time` — second PR errors on file-already-exists; user resolves by renaming; never auto-disambiguate (collisions usually mean genuine duplication).
  4. `## Immutability` — slugs immutable once set; slug is the display label everywhere (no TASK-XXX in command output post-v2).
  5. `## legacy_id resolution` — commands accept `TASK-XXX`/`FEAT-XXX` input and resolve via frontmatter lookup: `grep -rl "legacy_id: TASK-007" memory-bank/tasks/` (and `memory-bank/roadmap/` for FEAT); 0 matches → error "unknown task"; >1 → list and ask.
- [ ] **Step 2: Commit** — `git commit -m "feat(phase2): add slug rules context (spec §3)"`.

### Task 10: v1-structure detection guard in `/sparkle-upgrade`

**Files:** Modify `commands/sparkle-upgrade.md` (Step 1)

- [ ] **Step 1:** In `### Step 1: Determine Migration Path`, after building the migration chain, add: if the chain crosses 2.0.0 (i.e., target ≥ 2.0.0 and `memory-bank/tasks.md` exists — Glob check), display spec §12.4.7's confirmation gate: `v2.0.0 requires structural migration (per-entity files, PR-routed writes). This is not a normal additive upgrade. Continue? (yes/no)` — `no` stops before any migration.
- [ ] **Step 2: Commit** — `git commit -m "feat(phase2): v2 structural-migration confirmation gate"`.

### Task 11: Migration block `1.9.0 → 2.0.0`

**Files:** Modify `commands/sparkle-upgrade.md` (add block after 1.8.4→1.9.0)

- [ ] **Step 1: Add the block**, marked `**Structural**: yes`, with the **Context**, **Pre-flight**, **Steps 1–11**, **Idempotency**, **Dry-run**, and **Display after completion** content from spec §12.3 transcribed faithfully, adapted to the framework conventions of this file (Glob/Grep gating language per step). Key fidelity points:
  - Step 2 slug generation references `${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md`; collision → prompt override or abort; `legacy_id: TASK-XXX` frontmatter; body cross-reference rewrites.
  - Step 3 roadmap split: per-feature files `memory-bank/roadmap/<feat-slug>.md` (frontmatter `version`, `linked_tasks`, `status`, `legacy_id: FEAT-XXX`) + `memory-bank/roadmap/versions/<version-slug>.md` listing feature slugs; delete `roadmap.md`.
  - Step 4 deletes `progress.md`, `learning-log.md`, `learning-metrics.md` — note these are replaced by git history + rule frontmatter.
  - Step 5 `_learned/*.md` frontmatter enrichment exactly per spec (derived_from best-effort backfill, evidence_count preserve-or-1, last_validated today, superseded_by unset).
  - Step 6 projectConfig keys: `metadata_branch` (prompt main|dev), `protected_branches` (prompt list), `pr_target` (= metadata_branch), `worktree_root: ~/sparkle-wt/<repo-slug>/`, stamp `2.0.0`.
  - Step 7 `.gitignore` += `memory-bank/.local/`.
  - Step 8 rename `TASK-XXX-*.md` → `<slug>-*.md` in creative/, reflection/, archive/ + cross-reference rewrites.
  - Step 9 init empty `chore/sparkle-admin` branch off metadata_branch. Step 10 tag `pre-sparkle-v2-migration` on metadata_branch. Step 11 commit on `chore/sparkle-v2-migration`, push, open PR with auto-generated body (file counts, sample before/after), **commits structured by category** (tasks / roadmap / deletions / rules / config / renames) per spec §12.4.4.
  - Also include a **CI/script reference scan** pre-step (spec §12.4.3): `grep -rn "memory-bank/tasks\.md\|memory-bank/roadmap\.md\|memory-bank/progress\.md" --exclude-dir=memory-bank .` → flag matches to the user before proceeding.
- [ ] **Step 2: Verify** — block contains all 11 numbered steps, `**Structural**: yes`, dry-run note, idempotency note, and the completion display from spec §12.3.
- [ ] **Step 3: Commit** — `git commit -m "feat(phase2): add 1.x→2.0.0 structural migration block (spec §12.3)"`.

### Task 12: Phase 2 wiring + bump to 1.10.0

**Files:** Modify `CHANGELOG.md`, `CLAUDE.md` (structure tree: slug-rules.md), version files

- [ ] **Step 1:** CHANGELOG `## [1.10.0] - 2026-06-11`: migration block for 2.0.0, slug rules, confirmation gate. Bump plugin.json + marketplace.json to `1.10.0`. Add `context/slug-rules.md` to CLAUDE.md tree.
- [ ] **Step 2: Audit** — same checks as Task 8 Step 4 (minus doctor-specific greps); additionally `grep -n "1.9.0 → 2.0.0\|1.9.0 -> 2.0.0" commands/sparkle-upgrade.md` → ≥1.
- [ ] **Step 3: Commit** — `git commit -m "feat(phase2): ship v1.10.0 — v2 migration tooling"`.

---

# Phase 3 — v2.0 hard cutover (v2.0.0)

## Shared v2 Command Transformation Rules

Every Phase 3 command task applies the applicable subset of these rules. Rule text is normative; the spec section is in parentheses.

- **R1 — Mandatory discovery (§5.3):** Mutating commands (`task`, `plan`, `build`, `creative`, `reflect`, `archive`, `roadmap *`, `init`, `upgrade`) add, immediately after the Context Line step: `## Discovery (mandatory)` — "Run the discovery sequence per `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` (synchronous fetch). Hold the result for this command; pass it to sub-agents. `--offline` skips fetch with a `WARNING: cached refs only` banner." Read-only commands (`verify`, doctor) instead note background-fetch behavior.
- **R2 — Clean-tree gate (invariant 7):** After discovery: "If `git status --porcelain -- memory-bank/` is non-empty in the current checkout or any worktree: HALT — `Uncommitted memory-bank changes: <files>. Commit or stash before proceeding.`"
- **R3 — Reads via git show (invariant 6):** Replace every instruction to Read a `memory-bank/*` file from the working tree with a read from the authoritative branch: baseline/completed state → `git show <metadata_branch>:memory-bank/...`; in-flight task state → `git show feature/<slug>:memory-bank/tasks/<slug>.md`. Exception: files the command itself is about to write within an active feature-branch checkout may be read/edited in that checkout after R5 has routed it there.
- **R4 — Slug-only IDs (§3):** Replace `TASK-XXX`-based file paths, registry lookups, and display labels with slugs: task files `memory-bank/tasks/<slug>.md`; "next task ID" logic deleted; registry = `git ls-tree <metadata_branch> memory-bank/tasks/`; accept `TASK-XXX` input via legacy_id lookup (`context/slug-rules.md`). Remove all reads/writes of `memory-bank/tasks.md`.
- **R5 — Branch routing + PR (invariant 5, §4.1–4.2):** Writes happen on the branch given by the routing table in `context/branch-routing.md`; commands embed the 8-step auto-branching sequence by reference, not by copying it. No command ever commits to a branch listed in `protected_branches`.
- **R6 — Registry/log removals (§2):** Delete every instruction that writes `memory-bank/tasks.md`, `memory-bank/roadmap.md`, `memory-bank/progress.md`, `memory-bank/learning-log.md`, `memory-bank/learning-metrics.md`. Where a command displayed registry/roadmap contents, source them from `git ls-tree`/`git show` on the metadata branch instead.
- **R7 — Sync-before-resume (§5.4):** Commands resuming an existing feature branch (`build`, `creative`, `reflect`, `archive`) add after discovery: compare branch HEAD to `origin/<metadata_branch>`; behind + no memory-bank conflicts → auto-rebase the feature branch, log it; conflicts → HALT with rebase instructions; re-read task state from the post-rebase tip.
- **R8 — Next-likely breadcrumb (§7.1):** Every command's final display ends with `Next likely: <command>` derived from the task's resulting phase.
- **R9 — 1.x guard:** Step 0 of each rewritten command: if `memory-bank/tasks.md` exists (Glob), STOP: `This project uses the v1 memory-bank structure. Run /sparkle-upgrade to migrate to v2 before using this command.`
- **R10 — Naming:** Creative/reflection/archive artifact filenames `TASK-XXX-*` → `<slug>-*`.

### Task 13: Create `context/branch-routing.md`

- [ ] **Step 1: Write the file:**
  1. `## Routing table` — spec §4.1 table verbatim (init→chore/sparkle-init; task→task/<slug>; plan→feature/<slug>; creative/build/reflect→active feature branch, no PR yet; archive→feature branch, PR opened/extended to metadata_branch; roadmap admin→chore/sparkle-admin; roadmap link→rides feature branch; upgrade→chore/sparkle-upgrade-<version>). Add one extension row: "other memory-bank-writing commands (`/sparkle-c4`, `/sparkle-rules-index`, `/sparkle-ux-ingest`, UAT artifacts when `artifact_git_policy: commit`) → `chore/sparkle-admin`".
  2. `## Auto-branching sequence` — spec §4.2's 8 steps verbatim, plus the PR-CLI-missing rule: halt before PR creation, leave branch pushed, print branch URL, no silent direct-commit fallback.
  3. `## Rolling chore/sparkle-admin PR` — spec §4.3 verbatim: append-only (never rebase/force-push); PR description auto-updates with running change list; expected to stay open; post-merge reset to new metadata_branch HEAD + fresh PR.
  4. `## Chore branches and worktrees` — chore commands skip worktrees; use stash-around-checkout in the primary checkout (spec §15 recommendation). Worktrees reserved for `feature/*`.
- [ ] **Step 2: Commit.**

### Task 14: Update `context/discovery.md` + `context/git-operations.md` for v2

- [ ] **Step 1 (discovery.md):** Change the advisory framing to: "**Mandatory** pre-step for every mutating command; read-only commands background-fetch (spec §5.3)." Add `## Sync-before-resume` section with spec §5.4's 3-step sequence (note: auto-rebase is local to the feature branch — never writes a protected branch; distinct from auto-merge, which is forbidden). Add `## Invariants enforced` listing invariants 5–8 from spec §1 verbatim.
- [ ] **Step 2 (git-operations.md):** Update the worktree section: worktrees live under `worktree_root` from projectConfig (default `~/sparkle-wt/<repo-slug>/`), path pattern `<worktree_root>/<branch-with-slashes-as-hyphens>/`; keep `.claude-worktrees/` documented as the pre-v2 legacy location. Update "Integration with Claude Code Workflow" ARCHIVE phase: merge happens via PR to `pr_target` — never a local merge to a protected branch.
- [ ] **Step 3: Commit.**

### Task 15: Templates for v2

**Files:** Modify `templates/task-template.md`, `templates/projectConfig-template.md`, `templates/CLAUDE-template.md`

- [ ] **Step 1 (task-template.md):** Add YAML frontmatter block at top:
  ```yaml
  ---
  slug: <kebab-slug>
  legacy_id:            # only set by v2 migration for pre-2.0 tasks
  feature: <feat-slug>  # optional roadmap link
  status: INITIALIZED
  ---
  ```
  Replace `TASK-XXX` placeholders in headings/labels with `<slug>`.
- [ ] **Step 2 (projectConfig-template.md):** Add a `## Git & Branching (v2)` section after the Sparkle section:
  ```yaml
  metadata_branch: main            # where memory-bank truth lives
  protected_branches: [main]       # sparkle never commits to these
  pr_target: main                  # sparkle PRs target this
  archive_strategy: push-and-pr
  worktree_root: ~/sparkle-wt/<repo-slug>/
  ```
  with the spec §6 note: defaults shown; `/sparkle-init` asks "do you have a dev branch you promote through?" and sets `metadata_branch: dev`, `protected_branches: [dev, main]`, `pr_target: dev` if yes; dev→main promotion is the team's process.
- [ ] **Step 3 (CLAUDE-template.md):** Rewrite the Memory Bank structure documentation: remove `tasks.md`, `roadmap.md`, `progress.md`, `learning-log.md`, `learning-metrics.md`; add `tasks/<slug>.md`, `roadmap/<feat-slug>.md`, `roadmap/versions/<version-slug>.md`, `.local/` (gitignored advisory cache); state the four registry-replacement facts from spec §2's table (registry = `git ls-tree`, timeline = `git log`, learning timeline = `git log -- agent-rules/_learned/`, effectiveness = rule frontmatter). Update command table (add `/sparkle-doctor`, `/sparkle` entrypoint placeholder note added in Phase 4). Document invariants 5–7 in a short "Git rules" section.
- [ ] **Step 4: Commit.**

### Tasks 16–24: Command rewrites (one task per command; dispatch a subagent per command with the rules above, the spec, and the target file)

Each task = Steps: (1) read the command file fully + spec §§1–5,7; (2) apply the listed rules; (3) verify with the listed greps; (4) commit `feat(phase3): v2 rewrite — <command>`.

- [ ] **Task 16 `sparkle-task.md`** — R1,R2,R3,R4,R5(route `task/<slug>` created at task time),R6,R8,R9. Slug generated from the task title per `context/slug-rules.md` with creation-time collision check against discovery; `--slug` override documented in argument-hint. Verify: `grep -n "tasks\.md\|TASK-XXX" commands/sparkle-task.md` → only legacy_id-lookup and migration-guard references remain.
- [ ] **Task 17 `sparkle-plan.md`** — R1,R2,R3,R4,R5(route `feature/<slug>` created at plan time; holds plan + later impl),R6,R8,R9. Version gates that read `roadmap.md` now read `git show <metadata_branch>:memory-bank/roadmap/<feat-slug>.md` and `roadmap/versions/`.
- [ ] **Task 18 `sparkle-creative.md`** — R1,R2,R3,R4,R5(rides active feature branch, no PR),R7,R8,R9,R10 (`memory-bank/creative/<slug>-<feature-type>.md`).
- [ ] **Task 19 `sparkle-build.md`** — R1,R2,R3,R4,R5(rides feature branch),R6 (step10-memory-bank: no progress.md; task-file state updates commit to the feature branch),R7,R8,R9. Build-steps context files under `context/build-steps/` updated in the same task where they reference tasks.md/progress.md/TASK-XXX paths.
- [ ] **Task 20 `sparkle-reflect.md`** — R1,R2,R3,R4,R5(rides feature branch),R6 (no learning-log.md writes),R7,R8,R9,R10 (`memory-bank/reflection/<slug>-reflection.md`).
- [ ] **Task 21 `sparkle-archive.md`** — R1,R2,R3,R4,R5(PR opened or extended to `pr_target`),R6,R7,R8,R9,R10. Plus: per-archive learning consolidation rides the feature branch (spec §16 P3 bullet) and reads/writes `_learned/*.md` enriched frontmatter (`derived_from`, `evidence_count`, `last_validated`, `superseded_by`) per spec §2 when deciding merge/retire/promote; archive moves task file status to COMPLETE on the feature branch so it lands on metadata_branch via the PR; post-merge worktree auto-cleanup noted (next discovery removes it, §10).
- [ ] **Task 22 `sparkle-roadmap.md`** — R1,R2,R3,R5(all admin ops on rolling `chore/sparkle-admin` per §4.3; `feature link` rides the active feature branch),R6 (per-feature files `memory-bank/roadmap/<feat-slug>.md` + `versions/<version-slug>.md`; FEAT-XXX accepted via legacy_id),R8,R9. Feature create runs slug collision policy. Every admin op = one commit on the rolling branch + PR description update.
- [ ] **Task 23 `sparkle-init.md`** — R5(route `chore/sparkle-init`). Ask "do you have a dev branch you promote through?" → write v2 projectConfig keys per Task 15 Step 2 defaults; create `memory-bank/` per v2 structure (tasks/, roadmap/, roadmap/versions/, .local/ gitignored — **no** tasks.md/roadmap.md/progress.md); add `memory-bank/.local/` to .gitignore; init `chore/sparkle-admin` branch.
- [ ] **Task 24 `sparkle-verify.md` + `sparkle-upgrade.md` touch-up** — verify is read-only: background-fetch note only (R1 read-only variant), R9 guard optional skip (verify works pre-migration). Upgrade: confirm finalize references `pr_target` key name (not just protected detection).
- [ ] **Verify after Task 24 (cross-command audit):** `grep -rln "memory-bank/tasks\.md\|memory-bank/progress\.md\|memory-bank/roadmap\.md\b" commands/` → only `sparkle-upgrade.md` (migration blocks) and R9 guard lines.

### Task 25: Agent + levels/archive context sweep

**Files:** `agents/build-git-setup-agent.md`, `agents/build-documentation-agent.md`, `agents/reflection-agent.md`, `context/levels/*.md`, `context/archive/*.md`, `context/phase-gates.md` (if it references registries)

- [ ] **Step 1 (git-setup agent):** worktrees under `worktree_root` from projectConfig; branch off `origin/<metadata_branch>`; never checkout protected branches for writes.
- [ ] **Step 2 (documentation agent):** remove progress.md update instructions; memory-bank doc updates commit to the active feature branch.
- [ ] **Step 3 (reflection agent):** output path `memory-bank/reflection/<slug>-reflection.md`; no learning-log.md.
- [ ] **Step 4 (levels + archive contexts):** `grep -rn "tasks\.md\|progress\.md\|roadmap\.md\|learning-log\|TASK-XXX" context/levels/ context/archive/ context/phase-gates.md` and fix every hit per R3/R4/R6/R10. archive/merge-and-pr.md: merges to protected branches happen only via PR; local `git merge` instructions apply only to non-protected targets.
- [ ] **Step 5: Verify** — re-run the grep from Step 4 → empty (excluding deliberate legacy/migration mentions). Commit.

### Task 26: Release-skill + top-level docs + ship v2.0.0 (phase-3 portion)

**Files:** `.claude/skills/release.md`, `CLAUDE.md`, `README.md`, `CHANGELOG.md`, version files

- [ ] **Step 1 (release.md):** Update 5.4 canonical filename list: remove `tasks.md`, `roadmap.md`, `progress.md`; add `tasks/<slug>.md`, `roadmap/<feat-slug>.md`. Add to 5.6 stale patterns: `memory-bank/tasks.md`, `memory-bank/progress.md`, `learning-log.md` (removed in v2.0.0) — excluding `commands/sparkle-upgrade.md` migration blocks and CHANGELOG.
- [ ] **Step 2 (CLAUDE.md + README):** Rewrite "Memory Bank Structure" sections to the v2 tree (per Task 15 Step 3 content); update Key Features (add: protected-branch hygiene, discovery, PR-routed writes); structure tree gains `context/branch-routing.md`.
- [ ] **Step 3:** CHANGELOG `## [2.0.0] - 2026-06-11` — Breaking Changes section (registry removal, slug IDs, PR-only writes, mandatory discovery), Added, Migration pointer (`/sparkle-upgrade`). Bump version files to `2.0.0`.
- [ ] **Step 4: Full audit** — release-skill checks 5.4/5.5/5.6 greps + migration-block presence (5.7) + version sync. Commit `feat(phase3): ship v2.0.0 hard cutover`.

---

# Phase 4 — DX layer (lands in v2.0.0)

### Task 27: Create `commands/sparkle.md` (single entrypoint)

- [ ] **Step 1: Write the command:** frontmatter `description: Sparkle entrypoint — infers the right action from discovery state`, `argument-hint: [continue | status | cd <slug> | cleanup]`.
  1. Context Line step (Task 5 block) + discovery (read-only fetch policy: cached display + background fetch).
  2. `## Inference (no argument)` — spec §7.1 table verbatim: no feature context → team status; feature branch at PLAN → run `/sparkle-build`; at BUILD_COMPLETE → `/sparkle-reflect`; at REFLECTION_COMPLETE → `/sparkle-archive`; on `chore/sparkle-admin` → "currently editing roadmap; commit and push when ready".
  3. `## status` — team-aware display per spec §8 verbatim sample: in-flight features (slug, owner from last committer, phase, updated-ago), pending review (sparkle-prefixed PRs via `gh pr list --search "[sparkle:" --state open`), `Next likely:` breadcrumb.
  4. `## cd <slug>` — print the worktree path (resolve via `git worktree list` + worktree_root); note slash commands can't change the shell; mention the `bcd` helper.
  5. `## cleanup` — remove orphans: worktree without branch → `git worktree remove` + prune; branch without worktree and merged → offer delete; never touch protected branches.
  6. `## continue` — resume the user's most recently updated in-flight feature via the inference table.
- [ ] **Step 2: Commit.**

### Task 28: Create `context/pr-conventions.md` + wire into archive/roadmap/upgrade/init

- [ ] **Step 1: Write the file** per spec §9: title prefixes (`[sparkle:feature]`, `[sparkle:chore-admin]`, `[sparkle:learning]`, `[sparkle:init]`, `[sparkle:upgrade]`, `[sparkle:migration]`); auto-generated body template (change summary, scope paths, risk class additive|mutating, related slugs, CI status placeholder); labels (`sparkle:feature`, `sparkle:chore-admin`, `sparkle:learning-consolidation`, ...); `REVIEW: mutating change` callout rule (mutating only); CODEOWNERS routing note.
- [ ] **Step 2:** In `sparkle-archive.md`, `sparkle-roadmap.md`, `sparkle-upgrade.md`, `sparkle-init.md`: point their PR-creation steps at `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md` for title/body/labels.
- [ ] **Step 3: Commit.**

### Task 29: init CODEOWNERS offer + bcd helper doc

- [ ] **Step 1 (sparkle-init.md):** add step — offer to write starter `.github/CODEOWNERS`: `memory-bank/ @<team-or-user — prompt>`; skippable.
- [ ] **Step 2 (README.md):** add `### Shell helper: bcd` section:
  ```bash
  # Add to ~/.zshrc — jump to a sparkle feature worktree by slug
  bcd() { cd "$(git worktree list | awk -v s="$1" '$0 ~ s {print $1; exit}')" || echo "no worktree for $1"; }
  ```
  plus the opt-in shell-prompt context-line pointer (tools/context-status-line/).
- [ ] **Step 3: Commit.**

### Task 30: Final wiring + audit

- [ ] **Step 1:** Add `/sparkle` (entrypoint), `cd`, `cleanup` to command tables in CLAUDE.md, README.md, CLAUDE-template.md; note original commands remain as explicit aliases (spec §7.1). Structure trees gain `commands/sparkle.md`, `context/pr-conventions.md`. Fold Phase 4 items into the CHANGELOG `[2.0.0]` entry (Added subsection "DX layer").
- [ ] **Step 2: Full audit** (release skill 5.1–5.7 equivalents, no tagging):
  - version sync plugin.json == marketplace.json == 2.0.0
  - CHANGELOG has [1.9.0], [1.10.0], [2.0.0]
  - filename-casing greps clean; structure diagram matches disk; stale-reference greps clean
  - migration blocks exist for 1.8.4→1.9.0 and 1.9.0→2.0.0
  - `grep -l "Context Line (always first)" commands/*.md | wc -l` → 16 (15 + sparkle.md)
- [ ] **Step 3: Commit** — `feat(phase4): DX layer — /sparkle entrypoint, PR conventions, CODEOWNERS, bcd`.

---

## Self-review notes (spec coverage)

- §1 invariants → R1–R6 + discovery/branch-routing contexts. §2 file structure → Tasks 11, 15, 16–24. §3 slugs → Task 9. §4 branch model → Task 13 + R5. §5 discovery → Tasks 2, 14 + R1/R7. §6 multi-stage → Tasks 15, 23. §7 command surface → Tasks 4, 5, 27 + R8. §8 status → Task 27. §9 PR conventions → Task 28. §10 worktrees → Tasks 14, 21, 27, 29. §11 doctor → Task 3. §12 migration → Tasks 6, 7, 10, 11. §14/§15 honored as exclusions (no auto-merge anywhere; chore branches skip worktrees). §16 phasing → plan structure. §17 decisions encoded in rule text.
- Deliberately out of scope per spec §14: dashboards, dev→main promotion management, auto-merge, external replication, slug rename.