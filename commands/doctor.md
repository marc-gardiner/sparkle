---
description: Check git and config health, with a one-line fix for each problem found
argument-hint: [--normalize] [--dry-run]
disable-model-invocation: true
---

# SPARKLE-DOCTOR Command - Git/Config Health Check

Validates the project's Sparkle git and configuration state and reports green/yellow/red per check, with a one-line fix for every issue.

**On-demand only.** Doctor is never auto-run on shell open or as the first command of the day — it runs when the user invokes it.

## Entry

Flags: --normalize, --dry-run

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

### config-valid: sparkle-config validity

- Use Glob to check `.sparkle/sparkle-config.md` exists. Missing → RED, fix: `Run /sparkle:ignite to create sparkle-config.md`.
- Use Grep for `\*\*Sparkle Version\*\*`. Missing → RED, fix: `Run /sparkle:ignite to stamp the Sparkle version`.
- Validate the git keys (`metadata_branch`, `protected_branches`, `pr_target`, `worktree_root`) — each is required:
  - `metadata_branch` names an existing branch (`git show-ref --verify refs/heads/<branch>` or `refs/remotes/origin/<branch>`) → else RED, fix: `metadata_branch '<value>' does not exist`.
  - `pr_target` is listed in `protected_branches` or equals `metadata_branch` → else YELLOW, fix: `pr_target should normally equal metadata_branch`.
  - `worktree_root` is present and a writable-looking path (no validation beyond non-empty) → else RED, fix: `worktree_root is required — run /sparkle:ignite to set it`.

### gitignore-entries: .gitignore covers .sparkle/.local/, .sparkle/.test-logs/ and .claude-logs/

- Use Glob to check whether `.sparkle/.local/`, `.sparkle/.test-logs/` and `.claude-logs/` exist. None → ℹ INFO skip.
- For each one that exists:
  ```bash
  grep -E '(^|/)\.sparkle/\.local' .gitignore
  grep -E '(^|/)\.sparkle/\.test-logs' .gitignore
  grep -E '(^|/)\.claude-logs' .gitignore
  ```
  No match for a folder that exists → YELLOW, fix: `Add '.sparkle/.local/' to .gitignore` (or
  `'.sparkle/.test-logs/'`, `'.claude-logs/'`). An un-ignored log folder is swept into the next task PR.

### pr-cli: PR CLI installed and authenticated

- Only when `.sparkle/sparkle-config.md` declares `pr_target` (Grep). Absent → ℹ INFO skip.
- Detect provider per `${CLAUDE_PLUGIN_ROOT}/context/git-operations.md` § Detect Git Provider (remote URL mapping; GitHub only), then check the CLI as a separate Bash call:
  ```bash
  gh auth status
  ```
- CLI missing or unauthenticated → RED, fix: `Install/authenticate gh — sparkle halts before PR creation without it (no silent direct-commit fallback)`.

### orphan-branches: Orphan branches / worktrees

- List both sides:
  ```bash
  git worktree list --porcelain
  ```
  ```bash
  bash -c '. "$1"; tb_types' _ "${CLAUDE_PLUGIN_ROOT}/scripts/lib/task-branch.sh" | sed 's#$#/*#' | xargs git branch --list 'sparkle/*'
  ```
  (every task-branch type, `<type>/*`, and Sparkle's own branches, `sparkle/*`)
- A worktree whose branch no longer exists → YELLOW, fix: `git worktree remove <path> && git worktree prune`.
- A task branch, `<type>/<slug>`, fully merged into the metadata branch but still present with no worktree → YELLOW, fix: `git branch -d <branch>`.
- None found → GREEN.

### metadata-current: metadata branch reflects merged sparkle PRs

- Requires a PR CLI (pr-cli vocabulary). Unavailable → ℹ INFO skip.
- ```bash
  # one call per label in context/pr-conventions.md § Labels (sparkle:feature, sparkle:admin,
  # sparkle:learning-consolidation, sparkle:ignite, sparkle:migration), merged together:
  gh pr list --state merged --label <sparkle:label> --limit 20 --json number,title,mergeCommit
  ```
- For each merged sparkle PR, verify the metadata branch contains its merge commit:
  ```bash
  git merge-base --is-ancestor <mergeCommit> <metadata_branch>
  ```
- Any miss → YELLOW, fix: `git fetch origin <metadata_branch> — local metadata branch is stale`.

### no-uncommitted-edits: No uncommitted Sparkle edits anywhere

- For the current checkout AND every worktree from `git worktree list --porcelain`:
  ```bash
  git -C <worktree-path> status --porcelain -- .sparkle/
  ```
- Any non-empty output → RED, fix: `Commit or stash Sparkle edits in <path> before running sparkle commands` (the clean-tree rule — sparkle refuses to operate over uncommitted Sparkle state).
- All clean → GREEN.

### naming-drift: Sparkle structure / naming drift

Detects files that have drifted from the canonical layout (`${CLAUDE_PLUGIN_ROOT}/context/sparkle-manifest.md`) — case/name collisions like `profile.md` vs `Profile.md`, mis-cased or misplaced files, and missing required files. **Report-only** (like every other check); the fix is `/sparkle:doctor --normalize`.

- Enumerate tracked Sparkle paths with **git, not a working-tree glob** (git is case-sensitive; a case-insensitive filesystem can hide one side of a collision):
  ```bash
  git ls-files -- .sparkle/
  ```
  Also list working-tree entries (`git status --porcelain -- .sparkle/` + a plain listing) so untracked drift is caught too.
- Classify every basename against the manifest using its **Drift Classification Rule** (case-fold based, general — never hard-code individual filenames). Severities:
  - **COLLISION** (two paths case-fold to the same canonical name, both content-bearing) → **RED**, fix: `/sparkle:doctor --normalize` (keeps canonical, archives the variant for manual merge).
  - **VARIANT** (single mis-cased file, e.g. `Profile.md` → `profile.md`) or **MISPLACED** → **YELLOW**, fix: `/sparkle:doctor --normalize`.
  - **MISSING** required canonical file → **YELLOW**, fix: `Run /sparkle:ignite (or restore <file>)`. A canonical folder that is absent (or empty) is **not** MISSING: Sparkle creates each one when it first writes into it.
  - **STRAY** (unknown file) → **ℹ INFO**, advisory only — never flagged for deletion.
- No drift → GREEN.

### pr-labels: sparkle PR labels defined

Sparkle attaches a `sparkle:*` category label to every PR it opens; `gh` silently drops `--label` for a label that doesn't exist in the repo, so missing labels break label-based review routing/automation invisibly (see `${CLAUDE_PLUGIN_ROOT}/context/pr-conventions.md`).

- Requires a PR CLI (same vocabulary as pr-cli). Unavailable/unauthed → ℹ INFO skip (`no PR CLI — cannot verify labels`).
- List the repo's labels and check the canonical set is present:
  ```bash
  gh label list --limit 200 --json name -q '.[].name'
  ```
  Canonical set: `sparkle:feature`, `sparkle:admin`, `sparkle:learning-consolidation`, `sparkle:ignite`, `sparkle:migration`.
- Any missing → YELLOW, fix: `Run /sparkle:doctor --normalize to provision the sparkle:* label set` (or `/sparkle:ignite` on a fresh project).
- All present → GREEN.

---

### project-profile: project profile

**Script-backed** — from the project root, run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh` and
report its output; do not re-derive the answer by reading the file. The profile is
`.sparkle/profile.md` (format: `templates/profile-template.md`).

No `.sparkle/profile.md` → **ℹ INFO** skip: that is naming-drift's MISSING, not this. Otherwise:

- Exit 1 → **YELLOW**. The profile no longer holds its own format: a reader that takes a section by
  name, or a script that reads `## Commands`, may get nothing or the wrong thing. Name each `FAIL`
  line's check name; fix: `edit .sparkle/profile.md as the FAIL line says, or re-run
  /sparkle:ignite`.
- Exit 2 → **YELLOW**, `could not run the profile check — <its message>`.
- Each `STALE <question> <path>` line → **ℹ INFO**: `<question> was read from <path>, which has
  changed since — re-run /sparkle:ignite to refresh it`. A stale digest warns and never blocks: what
  it says may still be right.
- Open questions → **ℹ INFO**: every `gap` row in `## Sources`, as `<N> open profile questions
  (<ids>) — tracked in .sparkle/roadmap/profile-gaps.md`. A gap is a question nobody has answered
  yet, not a defect.
- Then run it again with `--provenance` (report only, always exit 0). Each `FINDING` line → **ℹ INFO**, `<the line>`: a section repeats a project doc with no
  pointer, which goes stale without anyone noticing.
- Exit 0, no `STALE` line, no gap and no finding → **GREEN**.

Why it exists: agents read the profile as *ambient context*, so a filler value is
indistinguishable from a decision — a reader cannot tell "nobody assessed this" from "this has no
requirement". The profile's rules (`filler`: no `[placeholder]`, `To be determined`, `TBD` or `N/A`; an
unanswered question is a row in `## Sources`, never a section) make that difference visible, and
this check holds the file to them.

`quality.md` is not scanned here: it carries no placeholders, and quality-topology checks it.

### context-weight: Context weight

**Why this check exists:** a doctor command is the usual place to rightsize what loads into
context, and every other check here is git/config health, not context sizing. This check does
that sizing, so the name has one clear job.

- **CLAUDE.md weight.** Use Glob for the project's root `CLAUDE.md`. Absent → ℹ INFO skip
  (`no CLAUDE.md — run /sparkle:ignite`). Present: count lines (`wc -l`). CLAUDE.md loads on
  every turn of every session regardless of whether Sparkle is in use that session
  (the same cost the shipped `templates/CLAUDE-template.md` is held to 25 lines or fewer
  to limit) — a project CLAUDE.md that has grown past that is the same drift recurring locally.
  - `> 280` lines → YELLOW, fix: `CLAUDE.md is <N> lines
    (the Sparkle block alone is 25 lines or fewer) — move project detail into the project's own docs
    (.sparkle/profile.md points at them) and keep CLAUDE.md to codebase-specific gotchas a competent
    reader would not already infer`.
  - `<= 280` lines → GREEN.
- **Profile weight** is not measured here: `.sparkle/profile.md` is held to 250 lines, and to 15
  body lines per derived or owner section, by project-profile's check (`size`).
- No CLAUDE.md drift → GREEN.

### glossary-staleness: Glossary staleness

Applies only when `.sparkle/c4/c4-glossary.md` exists on the metadata branch
(`bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/c4/c4-glossary.md` succeeds) → else ℹ
INFO skip (`no glossary yet — run /sparkle:c4`). A missing glossary is
correctly silent everywhere it's consulted; this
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

### old-e2e-paths: pre-rename E2E config/runtime paths

The `uat` lane was renamed to `e2e` — `.sparkle/uat-config.md` → `.sparkle/e2e-config.md`,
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

### mutation-config: mutation config present

Reports whether the project has set up a whole-codebase mutation sweep. **ℹ INFO in every
case, never YELLOW or RED, and never GREEN either**: a sweep is an occasional diagnostic aimed at
a suspect module, not a gate, and the adversarial verifier mutation-tests every phase's own diff
without one. A missing config is not a defect, so this check has nothing to fail.

- Read the `Mutation config: <path>` line under `## Testing` in `.sparkle/profile.md` (Grep). No
  profile, no `## Testing` section or no such line counts as not recorded.
- Recorded → check the path exists (Glob):
  - present → ℹ INFO, `mutation config at <path>`.
  - absent → ℹ INFO, `profile.md names <path> for mutation config, but it is not there`.
- Not recorded → look for the files in the **Config file** column of the tool table in
  `agents/build-adversarial-verifier-agent.md § Mutation pass` (Glob for a file; Grep the
  build file for a section or plugin name, such as `[tool.mutmut]` or `pitest-maven`):
  - found → ℹ INFO, `found <path> — add a "Mutation config: <path>" line under ## Testing in profile.md`.
  - none → ℹ INFO, `no mutation config found — a one-off sweep on a suspect module sets one up`.

### quality-topology: quality topology

Checks the project's `.sparkle/quality.md` against the
quality registry. Script-backed — run it from the project root and report its output:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-topology-check.sh
```

- No `quality.md` → **ℹ INFO**, `no quality.md — the registry's defaults apply: 14 enforced, 4 advised`. That is
  the normal state for a project that never chose otherwise, not a defect.
- Exit 0 → **GREEN**, with the script's `enforce` line.
- Exit 1 → **RED**: a later step reads this file, and a wrong entry turns into a wrong verdict
  there. Name each `FAIL` line's check name and dimension; fix: `edit .sparkle/quality.md — <the
  FAIL line's advice>`.
- Exit 2 → **YELLOW**, `could not run the quality check — <its message>`.

### generated-ci: generated CI drift

Checks the CI files Sparkle generates from the topology: the per-pr file, and a nightly or weekly
one (the design record's `docs/quality-programme-design.md § The generated CI, first part`, `docs/quality-programme-design.md § Ignite writes the CI` and `docs/quality-programme-design.md § API design conformance`).

- Use Glob for `.github/workflows/sparkle-quality-*.yml`. None → **ℹ INFO**, `no generated CI
  yet — /sparkle:ignite offers it`. No file is not drift: ignite writes it only after a human
  says yes, and a no is a valid answer.
- Any found → script-backed; run it from the project root and report its output:
  ```bash
  bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-ci.sh --check
  ```
  - Exit 0 → **GREEN**.
  - Exit 1 → **YELLOW**: the pull request's CI no longer matches the topology, but no Sparkle
    command reads the file. Name each `FAIL` line's check name; fix: `regenerate it —
    bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-ci.sh` (it reads the commands from `.sparkle/profile.md`
    § Commands: Full Suite, Build, Lint, Type Check, and the Install block). For an `install` failure (the Install block changed), that is all.
    For an `edited` failure (hand edit), add: `the regenerated file drops the hand edit; move it into the
    topology or those commands first`. For a `pin` failure (the file pins an older Sparkle, as after an
    upgrade), add: `the regenerated file pins this Sparkle's release tag`. For a `scheduled` failure (a
    scheduled file differs from what this Sparkle writes), add: `quality-topology-check's scheduled check refuses enforce on its
    dimensions until it is regenerated`.
  - Exit 2 → **YELLOW**, `could not run the CI check — <its message>`.

### line-numbers: line numbers in lasting docs

Lists every line-number citation (`path:N` or `path:N-M`, the grammar in
`scripts/lib/citations.awk`) in the project's lasting docs: READMEs, `docs/`, and the lasting
`.sparkle/` files. A line number goes stale as soon as a line is added
above it; a file plus a function, heading or section name survives edits and can be searched
for. Script-backed — run it from the project root and report its output:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/line-cite-check.sh
```

- Exit 0 → **GREEN**.
- Exit 1 → **ℹ INFO**, advisory: the count, and the first few listed lines as the script prints
  them. It never blocks and there is nothing to override. Fix: `replace path:N with the file
  plus the function, heading or section it points at`.
- Exit 2 → **YELLOW**, `could not run the line-citation check — <its message>`.

### jq-installed: jq installed

Sparkle's hooks read their input with `jq`. Without it they cannot check a command, so they
block every `git commit` and `git push` made from Claude Code (`hooks/lib/hook-common.sh`
`hook_no_jq`), and the test-run and dispatch records are not written.

```bash
command -v jq
```

- Found → **GREEN**.
- Not found → **RED**, `jq: missing`, fix: `install jq (https://jqlang.org/download/): winget install
  jqlang.jq (Windows), brew install jq (macOS), sudo apt-get install jq (Debian, Ubuntu); until then
  git commit and git push from Claude Code are blocked`.

---

## Output Format

```
SPARKLE DOCTOR

  config-valid ........................ GREEN
  gitignore-entries ................... ℹ INFO  (.sparkle/.local/ not present)
  pr-cli .............................. ℹ INFO  (no pr_target configured)
  orphan-branches ..................... GREEN
  metadata-current .................... ℹ INFO  (no PR CLI)
  no-uncommitted-edits ................ GREEN
  naming-drift ........................ RED     profile.md + Profile.md collide — run /sparkle:doctor --normalize
  pr-labels ........................... YELLOW  3 of 5 sparkle:* labels missing — run /sparkle:doctor --normalize
  project-profile ..................... ℹ INFO  2 open questions (personas, external-systems); 1 stale (principles)
  context-weight ...................... GREEN
  glossary-staleness .................. ℹ INFO  (no glossary yet — run /sparkle:c4)
  old-e2e-paths ....................... GREEN
  mutation-config ..................... ℹ INFO  (no mutation config found)
  quality-topology .................... ℹ INFO  (no quality.md — the registry's defaults apply: 14 enforced, 4 advised)
  generated-ci ........................ ℹ INFO  (no generated CI yet — /sparkle:ignite offers it)
  line-numbers ........................ ℹ INFO  3 line citations (docs/setup.md:12 cites src/app.py:40 …) — name the function, heading or section instead
  jq-installed ........................ GREEN

DOCTOR: 6 green, 2 yellow, 1 red
```

Every YELLOW/RED line carries its one-line fix. End with the summary line `DOCTOR: <N> green, <M> yellow, <K> red`. When naming-drift finds drift, list each affected file under it with its classification (COLLISION/VARIANT/MISPLACED/MISSING).

---

## --normalize Mode

Reconciles drift back to the canonical state: **naming-drift** (structure/naming drift), the **pr-labels** label set, and **old-e2e-paths** (the pre-rename E2E config/runtime paths). Unlike the read-only report, this **writes** — file writes route through a PR exactly like every other mutating command (never a direct commit to a protected branch); label provisioning is a repo-API operation (`gh label create`) and happens directly.

**Pre-conditions** (halt if unmet):
- Run discovery + the clean-tree gate first (the clean-tree rule). Uncommitted Sparkle edits → HALT with `Uncommitted Sparkle edits are in <path>, so --normalize did not run. [clean-tree gate]` and `Fix: commit or stash them, then run /sparkle:doctor --normalize again`.

**Sequence:**

1. Run naming-drift detection to build the drift list (using `git ls-files` for case-accuracy).
2. **Preview** every planned change and require confirmation before writing (treat as a dry-run when `--dry-run` is passed — print and stop):
   - **VARIANT / MISPLACED** → `git mv <actual> <canonical>` (rename to canonical casing / correct directory). On a case-insensitive filesystem, rename via a temp name (`git mv Profile.md _tmp && git mv _tmp profile.md`) so the case-only change takes.
   - **COLLISION, only one side content-bearing** → keep the content-bearing file under the canonical name; delete the empty one.
   - **COLLISION, both content-bearing** → keep the canonical-cased file; move the variant to `.sparkle/.archive-drift/<name>.<n>` (committed, not deleted) and flag it **RED** in the summary as needing a manual merge. Never auto-merge prose.
   - **MISSING** → report only (normalize never fabricates content); point to `/sparkle:ignite`.
   - **STRAY** → never touched; reported with its naming-drift guidance.
3. **Provision the pr-labels label set** (idempotent; runs directly, not via the admin PR — labels are repo-side, not files). Skip silently if no PR CLI. Using the `ensure_label` helper from `context/pr-conventions.md § Label provisioning`, ensure all five `sparkle:*` labels exist:
   ```bash
   ensure_label() { gh label create "$1" --color "$2" --description "$3" 2>/dev/null || true; }
   ensure_label "sparkle:feature"                0e8a16 "Sparkle: feature/task work"
   ensure_label "sparkle:admin"                  1d76db "Sparkle: rolling admin operations"
   ensure_label "sparkle:learning-consolidation" 5319e7 "Sparkle: learned-rule consolidation"
   ensure_label "sparkle:ignite"                   c5def5 "Sparkle: state initialization"
   ensure_label "sparkle:migration"              d93f0b "Sparkle: structural migration"
   ```
4. Route the **file** writes (naming-drift renames/moves) per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`: make the changes on `sparkle/admin`, commit with a conventional message (`chore(sparkle): normalize structure drift`), push, and open/extend the rolling admin PR. If the PR CLI is missing/unauthed: halt, leave the branch pushed, print the URL (no direct commit). (Label provisioning above already happened directly and needs no PR.)
5. Print a summary: per-file action taken, labels provisioned, plus any RED manual-merge items the user must resolve.
6. **Pre-rename E2E path migration** (only when `old-e2e-paths` found drift): `git mv
   .sparkle/uat-config.md .sparkle/e2e-config.md` when present; rewrite the `## UAT` header in
   `.sparkle/sparkle-config.md` to `## E2E` in place; `git mv .sparkle/uat/ .sparkle/e2e/`
   (carries `artifacts/` and every report/spec file along with the directory — filenames
   inside are left as-is, since only the directory name was ever the drift). These are file
   writes and ride the same admin PR as the file writes above.

**Idempotent**: re-running after a clean normalize finds no drift, all labels present, and writes nothing.

## Usage

```
/sparkle:doctor                # full health report (incl. naming-drift detection)
/sparkle:doctor --normalize    # reconcile structure/naming drift via the rolling admin PR
/sparkle:doctor --normalize --dry-run   # preview the normalization without writing
```