---
description: Check git and config health, with a one-line fix for each problem found
argument-hint: [--normalize] [--dry-run]
---

# SPARKLE-DOCTOR Command - Git/Config Health Check

Validates the project's Sparkle git and configuration state and reports green/yellow/red per check, with a one-line fix for every issue.

**On-demand only.** Doctor is never auto-run on shell open or as the first command of the day — it runs when the user invokes it.

## Entry

**Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`.** Doctor
is read-only and names no work item, so most of the preflight does not apply: the
clean-tree check (doctor *reports* dirty Sparkle edits rather than refusing over
them), and slug resolution, the branch sync and the checkout.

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

- Use Glob to check `.sparkle/sparkle-config.md` exists. Missing → RED, fix: `Run /sparkle:ignite to create sparkle-config.md`.
- Use Grep for `\*\*Sparkle Version\*\*`. Missing → RED, fix: `Run /sparkle:ignite to stamp the Sparkle version`.
- Validate the git keys (`metadata_branch`, `protected_branches`, `pr_target`, `worktree_root`) — each is required:
  - `metadata_branch` names an existing branch (`git show-ref --verify refs/heads/<branch>` or `refs/remotes/origin/<branch>`) → else RED, fix: `metadata_branch '<value>' does not exist`.
  - `pr_target` is listed in `protected_branches` or equals `metadata_branch` → else YELLOW, fix: `pr_target should normally equal metadata_branch`.
  - `worktree_root` is present and a writable-looking path (no validation beyond non-empty) → else RED, fix: `worktree_root is required — run /sparkle:ignite to set it`.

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
- If >1 contributor AND `.github/CODEOWNERS` does not exist (Glob) → YELLOW, fix: `Create .github/CODEOWNERS routing .sparkle/ paths to a review group (offered by /sparkle:ignite)`.
- Single contributor or CODEOWNERS present → GREEN.

### C4: PR CLI installed and authenticated

- Only when `.sparkle/sparkle-config.md` declares `pr_target` (Grep). Absent → ℹ INFO skip.
- Detect provider per `${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` § Detect Git Provider (remote URL mapping; GitHub only), then check the CLI as a separate Bash call:
  ```bash
  gh auth status
  ```
- CLI missing or unauthenticated → RED, fix: `Install/authenticate gh — sparkle halts before PR creation without it (no silent direct-commit fallback)`.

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

### C7: No uncommitted Sparkle edits anywhere

- For the current checkout AND every worktree from `git worktree list --porcelain`:
  ```bash
  git -C <worktree-path> status --porcelain -- .sparkle/
  ```
- Any non-empty output → RED, fix: `Commit or stash Sparkle edits in <path> before running sparkle commands` (v2 invariant 7 — sparkle refuses to operate over uncommitted Sparkle state).
- All clean → GREEN.

### C8: Sparkle structure / naming drift

Detects files that have drifted from the canonical layout (`${CLAUDE_PLUGIN_ROOT}/context/sparkle-manifest.md`) — case/name collisions like `product.md` vs `Product.md`, mis-cased or misplaced files, and missing required files. **Report-only** (like every other check); the fix is `/sparkle:doctor --normalize`.

- Enumerate tracked Sparkle paths with **git, not a working-tree glob** (git is case-sensitive; a case-insensitive filesystem can hide one side of a collision):
  ```bash
  git ls-files -- .sparkle/
  ```
  Also list working-tree entries (`git status --porcelain -- .sparkle/` + a plain listing) so untracked drift is caught too.
- Classify every basename against the manifest using its **Drift Classification Rule** (case-fold based, general — never hard-code individual filenames). Severities:
  - **COLLISION** (two paths case-fold to the same canonical name, both content-bearing) → **RED**, fix: `/sparkle:doctor --normalize` (keeps canonical, archives the variant for manual merge).
  - **VARIANT** (single mis-cased file, e.g. `Product.md` → `product.md`) or **MISPLACED** → **YELLOW**, fix: `/sparkle:doctor --normalize`.
  - **MISSING** required canonical file/dir → **YELLOW**, fix: `Run /sparkle:ignite (or restore <file>)`.
  - **STRAY** (unknown file) → **ℹ INFO**, advisory only — never flagged for deletion.
- No drift → GREEN.

### C9: sparkle PR labels defined

Sparkle attaches a `sparkle:*` category label to every PR it opens; `gh` silently drops `--label` for a label that doesn't exist in the repo, so missing labels break label-based review routing/automation invisibly (see `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md`).

- Requires a PR CLI (same vocabulary as C4). Unavailable/unauthed → ℹ INFO skip (`no PR CLI — cannot verify labels`).
- List the repo's labels and check the canonical set is present:
  ```bash
  gh label list --limit 200 --json name -q '.[].name'
  ```
  Canonical set: `sparkle:feature`, `sparkle:chore-admin`, `sparkle:learning-consolidation`, `sparkle:ignite`, `sparkle:migration`.
- Any missing → YELLOW, fix: `Run /sparkle:doctor --normalize to provision the sparkle:* label set` (or `/sparkle:ignite` on a fresh project).
- All present → GREEN.

### C10: dedicated-lane integrity

Applies **only in dedicated-lane mode** (`metadata_branch` set and ∉ `protected_branches`;
see `${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`). Classic mode → ℹ INFO
skip (`not in dedicated-lane mode`).

- `metadata_branch` (`sparkle-metadata`) exists (`git show-ref`) → else RED, fix:
  `Run /sparkle:doctor --normalize to create the sparkle-metadata branch`.
- `metadata_branch` is **not** listed in `protected_branches` → else RED, fix:
  `sparkle-metadata must be unprotected — remove it from protected_branches`.
- **Sparkle-only invariant** holds — the branch differs from `pr_target` only under
  `.sparkle/`:
  ```bash
  git diff --name-only origin/<pr_target>...sparkle-metadata | grep -v '^\.sparkle/' | head
  ```
  Any output (paths outside `.sparkle/`) → RED, fix:
  `Out-of-scope files on sparkle-metadata — the Guard job reverts these; investigate <path>`.
- All hold → GREEN.

### C11: sync automation present

Applies only in dedicated-lane mode (same gate as C10) → else ℹ INFO skip.

- The workflow matching `sync_automation` exists: `.github/workflows/sparkle-metadata-sync.yml`
  (Glob). Missing → RED, fix: `Run /sparkle:doctor --normalize to scaffold the sync automation`.
- `sync_automation: none` while in dedicated-lane mode → YELLOW, fix:
  `No sync automation scaffolded — run /sparkle:doctor --normalize`.
- Labels `sparkle:sync` and `needs-manual-review` exist (PR CLI; reuse C9 vocabulary; no CLI →
  ℹ INFO skip) → else YELLOW, fix: `Run /sparkle:doctor --normalize to provision sync labels`.
- `CLAUDE_CODE_OAUTH_TOKEN` secret present — **best-effort probe only, never blocks**:
  ```bash
  gh secret list 2>/dev/null | grep -q CLAUDE_CODE_OAUTH_TOKEN && echo present || echo unknown-or-absent
  ```
  Absent/unknown → YELLOW, fix:
  `Add a CLAUDE_CODE_OAUTH_TOKEN repo secret (claude setup-token, Pro/Max — never ANTHROPIC_API_KEY) so the Sync job can resolve conflicts agentically`.
- All present → GREEN.

---

### C12: Sparkle files still carrying their template

**Script-backed** — run it and report its output; do not re-derive the answer by reading the
files:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/placeholder-scan.sh .sparkle/<file>.md
```

for each of `product.md`, `standards.md`, `architecture.md`, `technology.md` (skip any absent —
that is C8's MISSING, not this). Exit 0 = filled in, 1 = unfilled lines found, 2 = usage.

Why it exists: agents read these files as *ambient context*, so an unfilled
`**Uptime Target**: [SLA, e.g., 99.9%]` is indistinguishable from a decision — a reader cannot
tell "nobody assessed this" from "this has no requirement". `agents/c4-context-agent.md:73`
already works around it by hand for one file; this is that workaround as a check, for all of
them.

- Any unfilled lines → **ℹ INFO**, advisory. A project legitimately leaves sections unfilled
  for a long time, and this reports distance from a *starting point*, not a defect — so it
  never blocks and there is nothing to override. Report the count per file and name the
  sections, not every line.
- All four filled (or absent) → GREEN.

`quality.md` is not scanned here: it carries no placeholders, and C17 checks it. A product.md
from before 18.9.0 may still hold `**Assessed**:` NFR groups; they are neither counted nor
reported, and `/sparkle:ignite`'s refresh moves them into `quality.md`
(`context/ignite/quality-topology.md`).

### C13: Context weight

**Why this check exists, explicitly:** doctor occupies the name the context-engineering
research Phase 11 audited against (archived 2026-08-20; see CHANGELOG.md) uses for exactly
this purpose — rightsizing what loads into context — and every other check here is git/config
health, not context sizing. This is the deliberate fix for that collision, not a
coincidence: the check below is real, not a placeholder that leaves the name ambiguous.

- **CLAUDE.md weight.** Use Glob for the project's root `CLAUDE.md`. Absent → ℹ INFO skip
  (`no CLAUDE.md — run /sparkle:ignite`). Present: count lines (`wc -l`). CLAUDE.md loads on
  every turn of every session regardless of whether Sparkle is in use that session
  (the same cost Phase 11 cut `templates/CLAUDE-template.md` from 631 to 93 lines to
  address) — a project copy that has grown back past the shipped template's ~93-line
  target is the same drift recurring locally.
  - `> 280` lines (3× the shipped template) → YELLOW, fix: `CLAUDE.md is <N> lines
    (shipped template target: ~93) — move project detail into .sparkle/standards.md or
    .sparkle/architecture.md and keep CLAUDE.md to codebase-specific gotchas a competent
    reader would not already infer`.
  - `<= 280` lines → GREEN.
- **Ambient Sparkle-file weight.** `product.md`, `standards.md`, `architecture.md`,
  `technology.md` are read as ambient context by agents on every command that touches them
  (C12's framing). Unlike CLAUDE.md these are expected to grow with a real project, so
  there is no universal "too big" line — report exposure, don't gate on it:
  ```bash
  wc -c .sparkle/product.md .sparkle/standards.md .sparkle/architecture.md .sparkle/technology.md 2>/dev/null
  ```
  Any file `> 20000` bytes (the size Phase 11's own audit used as its "worth auditing"
  cutoff for Sparkle's own context files) → ℹ INFO, `<file> is <N> KB — no fix implied;
  worth a conditional-loading pass if commands that don't need all of it still read it
  whole`. Never YELLOW/RED — size alone isn't a defect in a file meant to hold real
  content, only a fact worth surfacing (Lens 1, `docs/guiding-principles.md`).
- No CLAUDE.md drift and no file over the byte cutoff → GREEN.

### C14: Glossary staleness

Applies only when `.sparkle/c4/c4-glossary.md` exists on the metadata branch
(`git show <metadata_branch>:.sparkle/c4/c4-glossary.md` succeeds) → else ℹ
INFO skip (`no glossary yet — run /sparkle:c4`). A missing glossary is
correctly silent everywhere it's consulted (ROADMAP.md Phase 16 item 4); this
check is the one place a glossary that **exists but no longer reflects the
source** stops being silent too.

- Read the recorded hash: `**Terms input hash**:` field from the glossary
  (Grep).
- Recompute the current hash the identical way the aggregator wrote it —
  same script, not a re-derivation, so the two can never independently drift:
  ```bash
  bash ${CLAUDE_PLUGIN_ROOT}/scripts/glossary-hash.sh .
  ```
  (run from the project root, same as every other doctor check)
- Recorded hash ≠ recomputed hash → YELLOW, fix: `c4-glossary.md is stale —
  code/component docs changed since the last glossary refresh. Run
  /sparkle:c4 --refresh-from glossary.`
- Hashes match → GREEN.

### C15: pre-rename E2E config/runtime paths (ROADMAP.md Phase 67)

Phase 67 renamed the `uat` lane to `e2e` — `.sparkle/uat-config.md` → `.sparkle/e2e-config.md`,
the `## UAT` config section → `## E2E`, and the `.sparkle/uat/` runtime directory (reports,
specs, `artifacts/`) → `.sparkle/e2e/`. A project that ran `/sparkle:ignite uat` before the
rename still carries the old names; this check finds them so `--normalize` can migrate.

- Use Glob for `.sparkle/uat-config.md`. Present → RED, fix: `Run /sparkle:doctor --normalize
  to migrate .sparkle/uat-config.md to .sparkle/e2e-config.md`.
- Use Grep for `^## UAT` in `.sparkle/sparkle-config.md`. Match → RED, fix: `Run
  /sparkle:doctor --normalize to rewrite the '## UAT' config section header to '## E2E'`.
- Use Glob for `.sparkle/uat/` (directory). Present → RED, fix: `Run /sparkle:doctor
  --normalize to move .sparkle/uat/ to .sparkle/e2e/`.
- None of the above found → GREEN.

### C16: mutation config present

Reports whether the project has set up a whole-codebase mutation sweep. **ℹ INFO in every
case, never YELLOW or RED, and never GREEN either**: a sweep is an occasional diagnostic aimed at
a suspect module, not a gate, and the adversarial verifier mutation-tests every phase's own diff
without one. A missing config is not a defect, so this check has nothing to fail.

- Read `**Config path**:` and `**Baseline set**:` under `### Mutation Testing` in
  `.sparkle/standards.md` (Grep). A bracketed template placeholder counts as not recorded.
- Recorded → check the path exists (Glob):
  - present → ℹ INFO, `mutation config at <path>, baseline set <date>` (or `no baseline date
    recorded`).
  - absent → ℹ INFO, `standards.md names <path> for mutation config, but it is not there`.
- Not recorded → look for the files in the **Config file** column of the Step 1 tool table in
  `${CLAUDE_PLUGIN_ROOT}/agents/build-adversarial-verifier-agent.md` (Glob for a file; Grep the
  build file for a section or plugin name, such as `[tool.mutmut]` or `pitest-maven`):
  - found → ℹ INFO, `found <path> — record it under ### Mutation Testing in standards.md`.
  - none → ℹ INFO, `no mutation baseline established — a one-off sweep on a suspect module sets
    one`.

### C17: quality topology

Checks the project's `.sparkle/quality.md` (ROADMAP.md Phase 87, Wave 2 item 3) against the
quality registry. Script-backed — run it from the project root and report its output:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-topology-check.sh
```

- No `quality.md` → **ℹ INFO**, `no quality.md — the registry's defaults apply: 15 enforced, 2 advised`. That is
  the normal state for a project that never chose otherwise, not a defect.
- Exit 0 → **GREEN**, with the script's `enforce` line.
- Exit 1 → **RED**: a later step reads this file, and a wrong entry turns into a wrong verdict
  there. Name each `FAIL` line's code and dimension; fix: `edit .sparkle/quality.md — <the
  FAIL line's advice>`.
- Exit 2 → **YELLOW**, `could not run the quality check — <its message>`.

### C18: generated CI drift

Checks the CI file Sparkle generates from the topology, as C11 checks
`sparkle-metadata-sync.yml` (ROADMAP.md Phase 87, Wave 3b; the design record's sections 17
and 18, `docs/quality-programme-design.md`).

- Use Glob for `.github/workflows/sparkle-quality-*.yml`. None → **ℹ INFO**, `no generated CI
  yet — scripts/quality-ci.sh writes it`. Until `/sparkle:ignite` runs the generator, no file
  is the normal state, not drift.
- Any found → script-backed; run it from the project root and report its output:
  ```bash
  bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-ci.sh --check
  ```
  - Exit 0 → **GREEN**.
  - Exit 1 → **YELLOW**: the pull request's CI no longer matches the topology, but no Sparkle
    command reads the file. Name each `FAIL` line's code (QC1-QC7); fix: `regenerate it —
    bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-ci.sh` with `--test`, `--build`, `--lint` (and
    `--setup`) set to the commands Step 7 uses, from the Test Execution Strategy section of
    `standards.md` and the Development Commands section of `technology.md`.
    For a QC3 (hand edit), add: `the regenerated file drops the hand edit; move it into the
    topology or those commands first`.
  - Exit 2 → **YELLOW**, `could not run the CI check — <its message>`.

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
  C7 no uncommitted Sparkle edits  GREEN
  C8 structure/naming drift .......... RED     product.md + Product.md collide — run /sparkle:doctor --normalize
  C9 sparkle PR labels defined ........ YELLOW  3 of 5 sparkle:* labels missing — run /sparkle:doctor --normalize
  C10 dedicated-lane integrity ....... ℹ INFO  (not in dedicated-lane mode)
  C11 sync automation present ........ ℹ INFO  (not in dedicated-lane mode)
  C12 Sparkle still templated ........ ℹ INFO  product.md 54 unfilled (Personas, User Flows, Integration Points)
  C13 context weight ................. GREEN
  C14 glossary staleness ............. ℹ INFO  (no glossary yet — run /sparkle:c4)
  C15 pre-rename E2E paths ........... GREEN
  C16 mutation config ................ ℹ INFO  (no mutation baseline established)
  C17 quality topology ............... ℹ INFO  (no quality.md — the registry's defaults apply: 15 enforced, 2 advised)
  C18 generated CI ................... ℹ INFO  (no generated CI yet — scripts/quality-ci.sh writes it)

DOCTOR: 6 green, 2 yellow, 1 red
```

Every YELLOW/RED line carries its one-line fix. End with the summary line `DOCTOR: <N> green, <M> yellow, <K> red`. When C8 finds drift, list each affected file under it with its classification (COLLISION/VARIANT/MISPLACED/MISSING).

---

## --normalize Mode

Reconciles drift back to the canonical state: **C8** structure/naming drift, the **C9** label set, (multi-contributor) the **C3** CODEOWNERS starter, (dedicated-lane mode) **C10/C11** the `sparkle-metadata` branch + sync automation, and **C15** the pre-rename E2E config/runtime paths. Unlike the read-only report, this **writes** — file writes route through a PR exactly like every other mutating command (never a direct commit to a protected branch); label provisioning is a repo-API operation (`gh label create`) and happens directly.

**Pre-conditions** (halt if unmet):
- Run discovery + the clean-tree gate first (invariant 7). Uncommitted Sparkle edits → HALT.

**Sequence:**

1. Run C8 detection to build the drift list (using `git ls-files` for case-accuracy).
2. **Preview** every planned change and require confirmation before writing (treat as a dry-run when `--dry-run` is passed — print and stop):
   - **VARIANT / MISPLACED** → `git mv <actual> <canonical>` (rename to canonical casing / correct directory). On a case-insensitive filesystem, rename via a temp name (`git mv Product.md _tmp && git mv _tmp product.md`) so the case-only change takes.
   - **COLLISION, only one side content-bearing** → keep the content-bearing file under the canonical name; delete the empty one.
   - **COLLISION, both content-bearing** → keep the canonical-cased file; move the variant to `.sparkle/.archive-drift/<name>.<n>` (committed, not deleted) and flag it **RED** in the summary as needing a manual merge. Never auto-merge prose.
   - **MISSING** → report only (normalize never fabricates content); point to `/sparkle:ignite`.
   - **STRAY** → never touched; reported with its C8 guidance.
3. **Provision the C9 label set** (idempotent; runs directly, not via the admin PR — labels are repo-side, not files). Skip silently if no PR CLI. Using the `ensure_label` helper from `context/pr-conventions.md § Label provisioning`, ensure all five `sparkle:*` labels exist:
   ```bash
   ensure_label() { gh label create "$1" --color "$2" --description "$3" 2>/dev/null || true; }
   ensure_label "sparkle:feature"                0e8a16 "Sparkle: feature/task work"
   ensure_label "sparkle:chore-admin"            1d76db "Sparkle: rolling admin operations"
   ensure_label "sparkle:learning-consolidation" 5319e7 "Sparkle: learned-rule consolidation"
   ensure_label "sparkle:ignite"                   c5def5 "Sparkle: state initialization"
   ensure_label "sparkle:migration"              d93f0b "Sparkle: structural migration"
   ```
4. **CODEOWNERS backfill (C3)** — only when there is >1 contributor (`git shortlog -sn --all | wc -l`) AND `.github/CODEOWNERS` is absent. Offer to write the same starter entry `context/ignite/ignite-flow.md § CODEOWNERS Offer (optional)` offers (confirm the review group; treat `--dry-run`/non-interactive as "show, don't write"):
   ```
   # Sparkle — review all Sparkle changes
   .sparkle/ <handle>
   ```
   This is a tracked file, so it rides the same admin PR as the C8 changes.
5. Route the **file** writes (C8 renames/moves, CODEOWNERS) per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`: make the changes on `chore/sparkle-admin`, commit with a conventional message (`chore(sparkle): normalize structure drift`), push, and open/extend the rolling admin PR. If the PR CLI is missing/unauthed: halt, leave the branch pushed, print the URL (no direct commit). (Label provisioning in step 3 already happened directly and needs no PR.)
6. Print a summary: per-file action taken, labels provisioned, CODEOWNERS status, plus any RED manual-merge items the user must resolve.
7. **Dedicated-lane reconciliation** (only in dedicated-lane mode): create `sparkle-metadata` off
   `pr_target` if missing; scaffold the sync automation for the detected host and best-effort
   circuit-breaker patch (reuse `context/ignite/ignite-flow.md § Scaffold the Dedicated sparkle-metadata Branch`'s sync-automation-rendering and deploy-circuit-breaker sub-steps);
   provision `sparkle:sync` + `needs-manual-review` (repo-API, direct). Print the
   `CLAUDE_CODE_OAUTH_TOKEN` instruction if the probe in C11 found it absent. File writes route
   through the normalize PR; label provisioning is direct.
8. **C15 pre-rename E2E path migration** (only when C15 found drift): `git mv
   .sparkle/uat-config.md .sparkle/e2e-config.md` when present; rewrite the `## UAT` header in
   `.sparkle/sparkle-config.md` to `## E2E` in place; `git mv .sparkle/uat/ .sparkle/e2e/`
   (carries `artifacts/` and every report/spec file along with the directory — filenames
   inside are left as-is, since only the directory name was ever the drift). These are file
   writes and ride the same admin PR as step 5.

**Idempotent**: re-running after a clean normalize finds no drift, all labels present, and writes nothing.

## Usage

```
/sparkle:doctor                # full health report (incl. C8 drift detection)
/sparkle:doctor --normalize    # reconcile C8 structure/naming drift via the rolling admin PR
/sparkle:doctor --normalize --dry-run   # preview the normalization without writing
```