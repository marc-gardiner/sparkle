# sparkle-metadata Branch Standardization Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make sparkle opinionated about a dedicated, fixed-name `sparkle-metadata` memory-bank write lane for teams, with a platform-independent CI auto-sync contract that `/sparkle:init` and `/sparkle:upgrade` render per host, and that `/sparkle:doctor` verifies.

**Architecture:** This is a **markdown/spec plugin** — there is no executable code and no test runner. "Implementation" means authoring `context/` docs and editing `commands/` Markdown. The unit of correctness is **structural consistency**: the canonical vocabulary defined once in the new contract doc (Task 1) is referenced verbatim everywhere else, cross-file `${CLAUDE_PLUGIN_ROOT}` references resolve, and idempotency/Grep-gating conventions match the surrounding files. Each task's "tests" are therefore `grep`/read-back verification steps that confirm the authored text exists and that cross-references are consistent — not pytest.

**Tech Stack:** Markdown command/context definitions; bash snippets embedded in command docs; `gh`/`glab`/`bb` PR CLIs; GitHub Actions / GitLab CI / Azure Pipelines (rendered, not shipped).

## Global Constraints

- **Source of truth for the design:** `docs/superpowers/specs/2026-06-29-sparkle-metadata-branch-standardization-design.md`. Every task implements a section of it; section references (§N) below point into that spec.
- **Canonical branch name:** `sparkle-metadata` — fixed, never parameterized, used verbatim in all docs.
- **Mode is derived, never a flag:** `dedicated-lane mode ⇔ metadata_branch ∉ protected_branches`; `classic mode ⇔ metadata_branch ∈ protected_branches`. Classic mode behavior is **unchanged** from current v2.
- **Canonical config field (status only, NOT a mode switch):** `sync_automation: github-actions | gitlab-ci | azure-pipelines | none`.
- **Canonical job names:** `Guard` and `Sync`. **Canonical invariant name:** "memory-bank-only invariant" (`sparkle-metadata` differs from `pr_target` only by `memory-bank/**`).
- **Canonical labels:** `sparkle:sync` (provisioned by automation, added to the doctor canonical set) and `needs-manual-review` (non-`sparkle:*`, provisioned by automation).
- **Canonical contract doc path:** `context/metadata-branch-sync.md`. Reference it from other docs as `${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`.
- **Invariant 5 preserved:** sparkle never directly commits to a `protected_branches` entry. `sparkle-metadata` is unprotected, so direct pushes there are legitimate; the CI Sync job (not sparkle) lands the memory-bank-only delta on `pr_target`.
- **PR-CLI halt rule (existing):** if `gh`/`glab`/`bb` is missing/unauthed, halt before PR creation, leave the branch pushed, print the URL — never silently direct-commit to a protected branch.
- **Idempotency:** every command edit must be Grep/Glob-gated so re-running is safe, matching the existing files' conventions.
- **Version:** **no version bump.** 2.0.0 is the unreleased release candidate (2.1.0/2.2.0 were folded into a single 2.0.0 release), so this feature is *part of* 2.0.0. Do NOT touch `.claude-plugin/plugin.json`, and do NOT add a new `#### Migration:` section — the dedicated-lane work folds into the existing `1.9.0 → 2.0.0` migration (the migration that already introduces the v2 git keys). The CHANGELOG addition goes into the existing `[2.0.0]` entry. Already-2.0.0 projects adopt/repair the lane via the (idempotent) `/sparkle:init` proposal and `/sparkle:doctor --normalize`.
- **No per-platform CI template files are shipped** (decision: "Contract only"). init/upgrade generate provider YAML live from the contract.
- **Commit message footer:** end every commit body with `Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>`.

---

### Task 1: Author the platform-independent contract doc

This is the heart and the dependency root — it defines the vocabulary every later task references. Do it first.

**Files:**
- Create: `context/metadata-branch-sync.md`

**Interfaces:**
- Consumes: nothing (net-new).
- Produces (referenced verbatim by Tasks 2–7): the mode-derivation rule; the branch name `sparkle-metadata`; the "memory-bank-only invariant"; the `Guard` and `Sync` job names; the `sync_automation` field values; the labels `sparkle:sync` / `needs-manual-review`; the provider rendering map; the agentic-resolution validation gate.

- [ ] **Step 1: Create the contract doc with the full content below**

Create `context/metadata-branch-sync.md` with exactly this content:

```markdown
# Metadata Branch Sync — The Dedicated `sparkle-metadata` Lane

This is the platform-independent contract for the dedicated memory-bank write lane.
`/sparkle:init` and `/sparkle:upgrade` render it for the detected host (GitHub / GitLab / Azure
DevOps); `/sparkle:doctor` verifies it. It realizes the "dedicated metadata-only branch + CI
gate" deferred in `docs/parallelization-redesign-v0.4.md` §15.

---

## Two modes, derived from config (never a flag)

sparkle already carries `metadata_branch`, `protected_branches`, and `pr_target` in
`memory-bank/projectConfig.md`. Mode is **derived**, not configured:

```
dedicated-lane mode  ⇔  metadata_branch ∉ protected_branches
classic mode         ⇔  metadata_branch ∈ protected_branches
```

| Mode | When | metadata_branch | Bookkeeping write path |
|------|------|-----------------|------------------------|
| **Classic** | solo / single-branch | a protected branch (`main`) | routed branch → PR into `metadata_branch` (unchanged) |
| **Dedicated-lane** | teams / multi-branch | `sparkle-metadata` (fixed name, **unprotected**) | direct push to `sparkle-metadata`; CI syncs → `pr_target` |

When the dedicated lane is used the branch is **always** named `sparkle-metadata` — never
parameterized. That fixed name is what kills cross-project divergence.

`sync_automation` in projectConfig records what was scaffolded so `/sparkle:doctor` can verify
it. It is a **status record, not a mode switch** — mode is still derived from the rule above:

```
sync_automation: github-actions | gitlab-ci | azure-pipelines | none
```

---

## The memory-bank-only invariant

> `sparkle-metadata` only ever differs from `pr_target` by files under `memory-bank/`.
> Code never lives on `sparkle-metadata`.

The `Guard` job enforces this; everything downstream may assume the delta is
memory-bank-only.

---

## Abstract two-job sync automation

Trigger: push to `sparkle-metadata` (any commit). Concurrency: a single serialized group,
no cancel-in-progress, so merges to `pr_target` never race. Both jobs live in one
workflow so `Guard` heals `sparkle-metadata` before `Sync` reads it.

### Job 1 — `Guard` (enforce the memory-bank-only invariant)

1. Compute paths changed on `sparkle-metadata` relative to `pr_target`.
2. Partition into `memory-bank/**` (allowed) vs out-of-scope (everything else).
3. If out-of-scope paths exist, auto-revert (append-only, **no force-push**): a path that
   exists on `pr_target` → restore its `pr_target` version; a path new on `sparkle-metadata` →
   remove it. Commit `chore(sparkle-metadata): revert out-of-scope change (memory-bank-only branch)`,
   push with the **no-retrigger CI token**.
4. Comment on the offending commit mentioning its author to reroute the change to a code
   PR against `pr_target`.

Corrective, not preventive — the out-of-scope commit briefly exists, then is healed. The
CI-token push does not re-trigger the workflow (no loop); `Sync` in the same run operates
on the healed tree.

### Job 2 — `Sync` (direct merge to `pr_target`), needs: `Guard`

1. Fetch + checkout `pr_target` fresh from origin.
2. `git merge --no-ff sparkle-metadata`.
3. **Clean merge** → run the safety-assert (below) → push `pr_target`. Done.
4. **Conflict** → agentic conflict resolution (below).
5. **Safety-assert before any push:** the merge result's diff vs `pr_target` must touch only
   `memory-bank/**`. If not (should be impossible after `Guard`) → abort the push, label
   `needs-manual-review`, comment, stop.

`--no-ff` keeps each sync a discrete merge commit, so subsequent syncs use it as the
merge-base and already-merged bookkeeping never re-conflicts. `sparkle-metadata` stays a thin,
pure memory-bank branch (it never pulls code back).

### Agentic conflict resolution (gated on `Sync` step 4)

With the conflicted merge in the working tree, invoke an agentic resolver with a tightly
scoped prompt: resolve only conflicted files under `memory-bank/`; do not modify, create,
or delete anything outside `memory-bank/`.

**Validation gate (plain shell, not the model)** — assert: (a) zero remaining conflict
markers (`<<<<<<<`, `=======`, `>>>>>>>`); (b) the staged resolution touches only
`memory-bank/**`. Either fails → `git merge --abort`, label `needs-manual-review`, comment,
stop. On pass → commit the merge, re-run the safety-assert, push. **One attempt only**, then
manual. Blast radius is bounded to memory-bank files.

---

## Provider rendering map

The contract names each element abstractly; `/sparkle:init` and `/sparkle:upgrade` fill it in for
the detected host:

| Contract element | GitHub | GitLab | Azure DevOps |
|---|---|---|---|
| Workflow location | `.github/workflows/sparkle-metadata-sync.yml` | `.gitlab-ci.yml` (include) | pipeline YAML |
| Trigger | `on: push` → `sparkle-metadata` | `rules` on `sparkle-metadata` push | `trigger` branch `sparkle-metadata` |
| No-retrigger CI token | `GITHUB_TOKEN` | `CI_JOB_TOKEN` / project token | `System.AccessToken` |
| Agentic resolver | `anthropics/claude-code-action` | `claude` CLI installed in job | `claude` CLI installed in job |
| API secret | `ANTHROPIC_API_KEY` | masked CI variable | secret pipeline variable |
| Serialized runs | `concurrency:` group | `resource_group` | pipeline lock behavior |
| Labels | `gh label` | `glab`/API labels | tags (best-effort) |

Why the CI-native token suffices: sync merges and guard reverts are memory-bank-only and
must not deploy; CI-token-driven pushes do not re-trigger downstream workflows, so no deploy
fires (belt-and-suspenders with the deploy circuit breaker) and there is no
workflow→workflow loop. Human code merges to `pr_target` go through normal PRs and deploy as
before. The agentic resolver needs only the API-key secret.

---

## Deploy circuit breaker (best-effort auto-patch)

Memory-bank-only changes must not trigger the project's deploy. init/upgrade **detect** the
project's deploy workflows and **attempt to inject** a gate:

- A lightweight first job/stage `changes` computes `memory_bank_only` (true/false) from the
  push diff.
- All real jobs (test, deploy, …) gate on `memory_bank_only == false`.
- **Required-check safety:** shape the gate as an always-run, always-green check that branch
  protection requires, with heavy jobs hanging off it — a skipped heavy job must not block
  merges. Confirm the exact required-check set at scaffold time.
- Applied **symmetrically** to prod: a memory-bank-only `pr_target → main` promotion does not
  redeploy prod.

**Auto-patch with safe fallback:** if the deploy workflow's shape is recognized, inject the
gate; if unrecognized, emit a documented copy-paste snippet + wiring instructions and leave
the file untouched. sparkle **never silently corrupts** user CI — on any ambiguity it prints
guidance and surfaces what it did or skipped.

---

## Labels & secrets

- Labels provisioned by the automation: `sparkle:sync`, `needs-manual-review`.
- Repo secret `ANTHROPIC_API_KEY` (user-supplied — sparkle cannot set secrets; it prints the
  instruction).

---

## Edge cases

- **Empty diff** (`sparkle-metadata == pr_target`): `Sync` is a no-op.
- **Out-of-scope file on `sparkle-metadata`**: healed by `Guard` before `Sync` reads it.
- **Resolver edits outside `memory-bank/`**: caught by the validation gate → manual.
- **Unresolvable conflict**: validation gate aborts; nothing pushed; labeled.
- **Concurrent sparkle writers**: append-only pushes to `sparkle-metadata`; the sync concurrency
  group serializes merges to `pr_target`.
- **Unrecognized deploy shape**: circuit-breaker auto-patch falls back to guidance; file
  untouched.
- **Host not GitHub/GitLab/Azure (or no CLI)**: scaffold nothing; print this contract as
  guidance; set `sync_automation: none`.

---

## Deferred — reverse "freshen" (`pr_target → sparkle-metadata`)

Not implemented (YAGNI). If forward-sync conflicts prove frequent, proactively merging
`pr_target → sparkle-metadata` on each human `pr_target` push shrinks conflicts. If ever added it
MUST carry: a single shared concurrency group across both workflows; CI-token-only pushes;
merge-not-copy with agentic resolution of reverse conflicts; invariant becomes "diff vs
`pr_target` is memory-bank-only"; fetch-remerge-retry on non-fast-forward rejection.
```

- [ ] **Step 2: Verify the doc exists and carries the canonical vocabulary**

Run:
```bash
grep -c "sparkle-metadata" context/metadata-branch-sync.md
grep -n "metadata_branch ∉ protected_branches" context/metadata-branch-sync.md
grep -n "sync_automation: github-actions | gitlab-ci | azure-pipelines | none" context/metadata-branch-sync.md
grep -n "Guard\|Sync\|memory-bank-only invariant\|sparkle:sync\|needs-manual-review" context/metadata-branch-sync.md
```
Expected: `sparkle-metadata` count ≥ 15; each later grep prints ≥ 1 line. If any returns nothing, the canonical term is missing — fix before continuing (every later task depends on these).

- [ ] **Step 3: Commit**

```bash
git add context/metadata-branch-sync.md
git commit -m "feat(context): add platform-independent metadata-branch-sync contract

Defines the dedicated sparkle-metadata lane: mode derivation, the
memory-bank-only invariant, the Guard+Sync two-job automation, agentic
conflict resolution + validation gate, the provider rendering map, and
the deploy circuit breaker. Realizes parallelization-redesign-v0.4 §15.

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 2: Document the config surface (projectConfig template + manifest)

**Files:**
- Modify: `templates/projectConfig-template.md:14-27` (the `## Git & Branching (v2)` block)
- Modify: `context/memory-bank-manifest.md` (note the `sync_automation` machine-config key under projectConfig's description)

**Interfaces:**
- Consumes (from Task 1): `sync_automation` field + values; `sparkle-metadata` name; mode rule.
- Produces (for Tasks 4–6): the documented `sync_automation` key and the dedicated-lane config example that init writes, upgrade migrates to, and doctor reads.

- [ ] **Step 1: Add `sync_automation` + the dedicated-lane example to the template**

In `templates/projectConfig-template.md`, replace the fenced yaml block at lines 19-25 and the paragraph at line 27 with:

```yaml
metadata_branch: main            # where memory-bank truth lives
protected_branches: [main]       # sparkle never commits to these — all writes go via PR
pr_target: main                  # sparkle PRs target this (normally = metadata_branch)
sync_automation: none            # status record for /sparkle:doctor (NOT a mode switch):
                                 # none | github-actions | gitlab-ci | azure-pipelines
archive_strategy: push-and-pr
worktree_root: ~/sparkle-wt/<repo-slug>/
```

Then replace the explanatory paragraph (current line 27) with:

```markdown
Defaults shown are for single-branch (solo) projects — **classic mode**, where
`metadata_branch` is a protected branch and bookkeeping reaches it via PR (unchanged from
v2.0). For teams, `/sparkle:init` proposes the **dedicated `sparkle-metadata` lane** (see
`context/metadata-branch-sync.md`): a fixed-name, **unprotected** memory-bank branch that
CI auto-syncs to a protected `pr_target`. Mode is **derived** from config —
`dedicated-lane ⇔ metadata_branch ∉ protected_branches` — never a flag. The dedicated-lane
shape is:

\```yaml
metadata_branch: sparkle-metadata    # truth lives here; sparkle reads + writes bookkeeping here
protected_branches: [dev, main]  # sparkle-metadata is deliberately NOT protected
pr_target: dev                   # code archives target dev; bookkeeping pushed directly to sparkle-metadata
sync_automation: github-actions  # what was scaffolded; doctor verifies it
\```

`sync_automation` only records what init/upgrade scaffolded so `/sparkle:doctor` can verify
automation health; it does not change routing. The dev → main promotion is your team's
release process; sparkle does not manage it.
```

(Note: in the actual file the inner triple-backticks above are real fences — the `\``` here is escaping for this plan only.)

- [ ] **Step 2: Note the key in the manifest**

In `context/memory-bank-manifest.md`, find the `projectConfig.md` row/description (it currently reads "Machine-config only: version stamp, v2 git keys, team roster, UAT defaults"). Add `sync_automation` to the enumerated machine-config keys so the manifest stays the single canonical description. Use Grep to locate:
```bash
grep -n "Machine-config only\|projectConfig.md" context/memory-bank-manifest.md
```
Edit the matched description to read: `Machine-config only: version stamp, v2 git keys (incl. sync_automation), team roster, UAT defaults`.

- [ ] **Step 3: Verify**

Run:
```bash
grep -n "sync_automation" templates/projectConfig-template.md
grep -n "sparkle-metadata" templates/projectConfig-template.md
grep -n "sync_automation" context/memory-bank-manifest.md
```
Expected: each prints ≥ 1 line.

- [ ] **Step 4: Commit**

```bash
git add templates/projectConfig-template.md context/memory-bank-manifest.md
git commit -m "feat(config): document sync_automation + dedicated sparkle-metadata lane example

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 3: Mode-aware routing in branch-routing.md

**Files:**
- Modify: `context/branch-routing.md:3` (preamble — reconcile invariant 5 with the unprotected lane)
- Modify: `context/branch-routing.md` (new section after `## Rolling chore/sparkle-admin PR`, before `## Chore Branches and Worktrees`)

**Interfaces:**
- Consumes (from Task 1): mode rule; `sparkle-metadata`; direct-push-no-PR semantics.
- Produces (for Tasks 4–6): the documented routing behavior init/upgrade configure and doctor's invariant check assumes.

- [ ] **Step 1: Reconcile the preamble**

In `context/branch-routing.md`, replace the line-3 preamble paragraph:

> Sparkle never commits to a protected branch (invariant 5 — see `docs/parallelization-redesign-v0.4.md` §1, §4). Every memory-bank write happens on a routed branch and reaches `metadata_branch` via PR. `metadata_branch`, `protected_branches`, and `pr_target` come from `memory-bank/projectConfig.md`.

with:

```markdown
Sparkle never commits to a **protected** branch (invariant 5 — see `docs/parallelization-redesign-v0.4.md` §1, §4). How a memory-bank write reaches truth depends on the **routing mode**, derived from config (`dedicated-lane ⇔ metadata_branch ∉ protected_branches`; see `${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`):

- **Classic mode** (`metadata_branch ∈ protected_branches`): every write happens on a routed branch and reaches `metadata_branch` via PR. This is the model the Routing Table and Auto-Branching Sequence below describe.
- **Dedicated-lane mode** (`metadata_branch = sparkle-metadata`, unprotected): bookkeeping pushes **directly** to the unprotected `sparkle-metadata`; CI auto-syncs it to the protected `pr_target` (see `## Dedicated-lane mode` below). Invariant 5 still holds — `sparkle-metadata` is not protected, and the CI sync (not sparkle) lands the memory-bank-only delta on `pr_target`.

`metadata_branch`, `protected_branches`, and `pr_target` come from `memory-bank/projectConfig.md`.
```

- [ ] **Step 2: Add the dedicated-lane routing section**

Insert this new section immediately before `## Chore Branches and Worktrees`:

```markdown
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
- **Reads** are unchanged: `git show sparkle-metadata:memory-bank/...` for baseline/completed
  state.
- **Code archives are unchanged**: `/sparkle:archive` still opens a PR to `pr_target` (reviewed +
  deployed there as today). Feature/task branches and worktrees are unchanged.
- **CI lands truth on `pr_target`**: the `Guard`+`Sync` automation
  (`${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`) merges `sparkle-metadata → pr_target`
  automatically. sparkle does not itself push to `pr_target`.

Classic mode (`metadata_branch ∈ protected_branches`) is unchanged: the Routing Table, the
rolling `chore/sparkle-admin` PR, and the Auto-Branching Sequence above apply as written.
```

- [ ] **Step 3: Verify cross-references resolve**

Run:
```bash
grep -n "metadata-branch-sync.md" context/branch-routing.md
grep -n "Dedicated-lane mode" context/branch-routing.md
grep -n "collapses to a direct push" context/branch-routing.md
```
Expected: each prints ≥ 1 line.

- [ ] **Step 4: Commit**

```bash
git add context/branch-routing.md
git commit -m "feat(routing): mode-aware routing for the dedicated sparkle-metadata lane

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 4: `/sparkle:init` — propose + scaffold the dedicated lane

**Files:**
- Modify: `commands/init.md` Step 1.5 (multi-stage prompt at lines 280-297; config write at 299-311; rolling-admin init at 313-326; productBrief at 327-339)

**Interfaces:**
- Consumes (from Tasks 1–3): mode rule; `sync_automation`; the contract's Guard/Sync + provider map + circuit breaker; the dedicated-lane config shape.
- Produces (for the user at init time): a created `sparkle-metadata` branch, written config, scaffolded automation, attempted circuit-breaker patch, provisioned labels, secret instruction.

- [ ] **Step 1: Offer the dedicated lane in the multi-stage prompt**

In `commands/init.md`, in Step 1.5 sub-step 5 ("Multi-stage promotion question"), replace the "If **Yes**" bullet (line 294) with:

```markdown
   - If **Yes**: propose the **dedicated `sparkle-metadata` lane** (recommended for teams; see
     `${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`):
     ```
     Route memory-bank bookkeeping through a dedicated, auto-synced branch?

       1. Yes - dedicated sparkle-metadata lane (recommended for teams)
          Bookkeeping pushes directly to an unprotected `sparkle-metadata` branch; CI
          auto-syncs it to dev. Keeps dev's review queue + deploys free of doc-only churn.

       2. No  - classic mode
          metadata_branch = dev; bookkeeping reaches dev via PR (more PR/deploy churn).

     How would you like to proceed? [1/2]:
     ```
     - **Yes (1, default for teams)** — dedicated-lane mode:
       `metadata_branch: sparkle-metadata`, `protected_branches: [dev, main]`, `pr_target: dev`.
       Continue to sub-step 5b.
     - **No (2)** — classic multi-stage: `metadata_branch: dev`,
       `protected_branches: [dev, main]`, `pr_target: dev`. `sync_automation: none`. Skip 5b.
```

- [ ] **Step 2: Add Step 1.5 sub-step "5b: Scaffold the dedicated lane"**

Insert a new sub-step 5b immediately after sub-step 5 (and before sub-step 6 "Write the Git & Branching (v2) section"):

```markdown
5b. **Scaffold the dedicated `sparkle-metadata` lane** (only when sub-step 5 chose the dedicated
    lane; skip otherwise). Follow `${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`.

    a. **Create the branch** off `pr_target` (skip if it already exists locally/remotely —
       check discovery):
       ```bash
       git branch sparkle-metadata origin/<pr_target> 2>/dev/null \
         || git branch sparkle-metadata <pr_target>
       ```
       Do NOT switch to it or push yet; the first bookkeeping command pushes it.

    b. **Render the sync automation for the detected host** (provider from sub-step 2 of this
       step). Generate the workflow file live from the contract's two-job spec + provider
       rendering map — `Guard` (revert out-of-scope, no-retrigger token) then `Sync`
       (`merge --no-ff` into `pr_target`, safety-assert, agentic resolver + validation gate).
       Per the provider map:
       - **GitHub** → `.github/workflows/sparkle-metadata-sync.yml`, `GITHUB_TOKEN`,
         `anthropics/claude-code-action`, `concurrency:` group.
       - **GitLab** → `.gitlab-ci.yml` include, `CI_JOB_TOKEN`, `claude` CLI in a job,
         `resource_group`.
       - **Azure DevOps** → pipeline YAML, `System.AccessToken`, `claude` CLI in a job,
         pipeline lock.
       - **Other host / no PR CLI** → scaffold nothing; print the contract as guidance.
         Record `sync_automation: none`.
       Set `sync_automation` to the rendered provider (`github-actions` / `gitlab-ci` /
       `azure-pipelines`), else `none`.

    c. **Best-effort deploy circuit breaker.** Detect the project's deploy workflow(s). If the
       shape is recognized, inject the `memory_bank_only` gate (always-green required-check
       shape; symmetric for prod promotion). If unrecognized, print the copy-paste snippet +
       wiring instructions and leave the file untouched. Never silently edit an unrecognized
       deploy file; report what was patched vs. left for manual wiring.

    d. **Provision labels** (repo-API, direct — same pattern as other label provisioning):
       ```bash
       gh label create "sparkle:sync" --color 0e8a16 --description "Sparkle: metadata sync" 2>/dev/null || true
       gh label create "needs-manual-review" --color d93f0b --description "Sparkle: manual review required" 2>/dev/null || true
       ```
       (GitLab/Bitbucket: the provider equivalent.)

    e. **Print the secret instruction** (sparkle cannot set secrets):
       ```
       ACTION REQUIRED: add an ANTHROPIC_API_KEY secret to this repo so the sync workflow can
       resolve memory-bank conflicts agentically. <provider-specific path>
       ```
```

- [ ] **Step 3: Update the config write (sub-step 6) to include `sync_automation`**

In sub-step 6's yaml block (lines 303-309), add the `sync_automation` line and the dedicated-lane note:

```yaml
   metadata_branch: [main | dev | sparkle-metadata — from steps 5/5b]
   protected_branches: [[main] | [dev, main] — from step 5]
   pr_target: [main | dev — from step 5]
   sync_automation: [none | github-actions | gitlab-ci | azure-pipelines — from step 5b]
   archive_strategy: [push-and-pr or local-merge — from step 4]
   worktree_root: ~/sparkle-wt/<repo-slug>/
```

- [ ] **Step 4: Note dedicated-lane in productBrief Git Configuration (sub-step 8)**

In sub-step 8's markdown block (lines 330-338), add one line after `**Metadata Branch**`:
```markdown
   - **Routing Mode**: classic | dedicated-lane (sparkle-metadata)
   - **Sync Automation**: none | github-actions | gitlab-ci | azure-pipelines
```

- [ ] **Step 5: Verify**

Run:
```bash
grep -n "sparkle-metadata" commands/init.md
grep -n "5b\." commands/init.md
grep -n "sync_automation" commands/init.md
grep -n "metadata-branch-sync.md" commands/init.md
grep -n "sparkle:sync\|needs-manual-review" commands/init.md
```
Expected: each prints ≥ 1 line.

- [ ] **Step 6: Commit**

```bash
git add commands/init.md
git commit -m "feat(init): propose + scaffold the dedicated sparkle-metadata lane for teams

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 5: `/sparkle:upgrade` — fold dedicated-lane proposal into the 1.9.0 → 2.0.0 migration

**No version bump and no new migration section** (see Global Constraints). The work folds into the **existing** `1.9.0 → 2.0.0` migration — the migration that already writes the v2 git keys (`commands/upgrade.md` § "Migration: 1.9.0 → 2.0.0", step 6, lines ~880-887). Already-2.0.0 projects adopt/repair the lane via the idempotent `/sparkle:init` proposal (Task 4) and `/sparkle:doctor --normalize` (Task 6) — not here.

**Files:**
- Modify: `commands/upgrade.md` § "Migration: 1.9.0 → 2.0.0" step 6 (lines ~880-887) + a new step 6b right after it + the migration's "Display after completion" block (lines ~942-962)
- Modify: `CHANGELOG.md` (extend the existing `## [2.0.0]` entry — do NOT add a new entry)
- Do NOT modify `.claude-plugin/plugin.json`.

**Interfaces:**
- Consumes (from Tasks 1–4): mode rule; the dedicated-lane config shape; the init 5b scaffolding steps (b–e) — this migration reuses that same scaffolding sequence.
- Produces: a v1→v2 migration that auto-proposes the `sparkle-metadata` standard for multi-branch teams as part of becoming a v2 project.

- [ ] **Step 1: Extend migration step 6 to detect multi-branch teams and propose the lane**

In `commands/upgrade.md`, in the "Migration: 1.9.0 → 2.0.0" section step 6 ("Update `memory-bank/projectConfig.md`", lines ~880-887), after the `Add metadata_branch: <inferred value>` / `protected_branches` / `pr_target` bullets and before `Add archive_strategy`, insert:

```markdown
   - **Multi-branch team → propose the dedicated `sparkle-metadata` lane.** If the inferred
     `protected_branches` has more than one entry (e.g. `[dev, main]`) — i.e. the project
     already has a promotion chain — auto-propose standardizing on the dedicated lane (one
     Y/n; see `${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`):
     ```
     Your team uses a promotion chain (<protected_branches>). Route memory-bank bookkeeping
     through a dedicated, auto-synced sparkle-metadata branch (recommended)? It keeps your
     protected branches free of doc-only PR/deploy churn.  [Y/n]
     ```
     - **Yes (default)** → write `metadata_branch: sparkle-metadata` (override the inferred value),
       keep `protected_branches` as inferred (it must NOT contain `sparkle-metadata`), keep
       `pr_target` as the protected target. Set `sync_automation` from step 6b. Continue to 6b.
     - **No** → keep the inferred classic config and `sync_automation: none`; skip 6b.
     Single-branch projects (`protected_branches: [main]`) skip this prompt — classic mode.
   - Add `sync_automation: <none | github-actions | gitlab-ci | azure-pipelines>` (from 6b;
     `none` for classic / single-branch)
```

- [ ] **Step 2: Add migration step 6b — scaffold the lane**

Immediately after step 6, insert:

```markdown
6b. **Scaffold the dedicated lane** (only when step 6 chose it). Run the same sequence as
    `/sparkle:init` Step 1.5 sub-step 5b (a–e) — see `${CLAUDE_PLUGIN_ROOT}/commands/init.md` § 5b:
    create `sparkle-metadata` off `pr_target`; render the sync automation for the detected host;
    best-effort deploy circuit-breaker patch; provision `sparkle:sync` + `needs-manual-review`;
    print the `ANTHROPIC_API_KEY` instruction. Idempotent (Grep/Glob-gated). All file writes
    ride on the migration's config-category commit (step 14) and route through the migration
    PR — never a direct commit to a protected branch.
```

- [ ] **Step 3: Extend the migration's completion display**

In the "Migration 1.9.0 → 2.0.0: COMPLETE" display block (lines ~944-956), add a conditional line after the `Created chore/sparkle-admin branch` line:

```markdown
- [if dedicated lane chosen] Standardized memory-bank lane on sparkle-metadata + scaffolded <provider> sync automation; ACTION: add ANTHROPIC_API_KEY secret
```

- [ ] **Step 4: Extend the existing 2.0.0 CHANGELOG entry**

In `CHANGELOG.md`, inside the existing `## [2.0.0] - 2026-06-11` entry, under its `### Added` heading (Grep `## \[2.0.0\]` then locate `### Added`; if there is no `### Added` subsection, add one immediately under the entry's intro paragraph), add this bullet:

```markdown
- **Dedicated `sparkle-metadata` lane + platform-independent auto-sync contract.** Teams can route memory-bank bookkeeping through a fixed-name, unprotected `sparkle-metadata` branch that CI auto-syncs to the protected `pr_target`, keeping protected branches free of doc-only PR/deploy churn. Mode is derived from config (`dedicated-lane ⇔ metadata_branch ∉ protected_branches`) — see `context/metadata-branch-sync.md`. `/sparkle:init` proposes + scaffolds it for multi-branch teams (per-host: GitHub / GitLab / Azure DevOps), the `1.9.0 → 2.0.0` upgrade migration auto-proposes it, and `/sparkle:doctor` verifies lane integrity + automation health (`--normalize` reconciles). Adds the `sync_automation` projectConfig status field and the `sparkle:sync` / `needs-manual-review` labels.
```

- [ ] **Step 5: Verify (and confirm NO version bump)**

Run:
```bash
grep -n "dedicated .sparkle-metadata. lane\|sparkle-metadata" commands/upgrade.md
grep -n "6b\." commands/upgrade.md
grep -n "init.md § 5b" commands/upgrade.md
grep '"version"' .claude-plugin/plugin.json   # MUST still show 2.0.0
grep -c "## \[2.1.0\]" CHANGELOG.md            # MUST be 0
grep -n "metadata-branch-sync.md" CHANGELOG.md
```
Expected: upgrade.md greps print ≥ 1 line; `plugin.json` shows `2.0.0`; the `[2.1.0]` count is `0`; the CHANGELOG bullet is present.

- [ ] **Step 6: Commit**

```bash
git add commands/upgrade.md CHANGELOG.md
git commit -m "feat(upgrade): fold dedicated sparkle-metadata lane into the 1.9.0->2.0.0 migration

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 6: `/sparkle:doctor` — verify lane integrity + sync automation

**Files:**
- Modify: `commands/doctor.md` C9 canonical set (line 147); new checks C10 + C11 after C9 (line ~152); Output Format block (lines 157-171); `--normalize` sequence (after line 210)

**Interfaces:**
- Consumes (from Tasks 1–3): mode rule; the memory-bank-only invariant; `sync_automation`; labels `sparkle:sync` / `needs-manual-review`.
- Produces: report + normalize behavior the user relies on to detect/repair drift.

- [ ] **Step 1: Add `sparkle:sync` to the C9 canonical label set**

In `commands/doctor.md` line 147, change the canonical set line to include `sparkle:sync`:

> Canonical set: `sparkle:feature`, `sparkle:chore-admin`, `sparkle:learning-consolidation`, `sparkle:init`, `sparkle:upgrade`, `sparkle:migration`, `sparkle:sync`.

- [ ] **Step 2: Add checks C10 and C11**

After C9 (line ~151) and before the `---` that precedes `## Output Format`, insert:

```markdown
### C10: dedicated-lane integrity

Applies **only in dedicated-lane mode** (`metadata_branch` set and ∉ `protected_branches`;
see `${CLAUDE_PLUGIN_ROOT}/context/metadata-branch-sync.md`). Classic mode or pre-v2 → ℹ INFO
skip (`not in dedicated-lane mode`).

- `metadata_branch` (`sparkle-metadata`) exists (`git show-ref`) → else RED, fix:
  `Run /sparkle:doctor --normalize to create the sparkle-metadata branch`.
- `metadata_branch` is **not** listed in `protected_branches` → else RED, fix:
  `sparkle-metadata must be unprotected — remove it from protected_branches`.
- **Memory-bank-only invariant** holds — the branch differs from `pr_target` only under
  `memory-bank/`:
  ```bash
  git diff --name-only origin/<pr_target>...sparkle-metadata | grep -v '^memory-bank/' | head
  ```
  Any output (paths outside `memory-bank/`) → RED, fix:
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
```

- [ ] **Step 3: Add C10/C11 to the Output Format example**

In the sample report (lines 160-170), add two lines after the C9 line:
```
  C10 dedicated-lane integrity ....... ℹ INFO  (not in dedicated-lane mode)
  C11 sync automation present ........ ℹ INFO  (not in dedicated-lane mode)
```

- [ ] **Step 4: Extend `--normalize` to reconcile C10/C11**

In the `## --normalize Mode` intro (line 199), change "**C8** structure/naming drift, the **C9** label set, and (multi-contributor) the **C3** CODEOWNERS starter" to also mention C10/C11: append ", and (dedicated-lane mode) **C10/C11** the `sparkle-metadata` branch + sync automation". Then add a numbered reconciliation step at the end of the normalize `**Sequence:**` list:

```markdown
N. **Dedicated-lane reconciliation** (only in dedicated-lane mode): create `sparkle-metadata` off
   `pr_target` if missing; scaffold the sync automation for the detected host and best-effort
   circuit-breaker patch (reuse `${CLAUDE_PLUGIN_ROOT}/commands/init.md` § 5b steps b–c);
   provision `sparkle:sync` + `needs-manual-review` (repo-API, direct). Print the
   `ANTHROPIC_API_KEY` instruction if the probe in C11 found it absent. File writes route
   through the normalize PR; label provisioning is direct.
```
(Replace `N.` with the next sequential number in that list.)

- [ ] **Step 5: Verify**

Run:
```bash
grep -n "C10\|C11" commands/doctor.md
grep -n "dedicated-lane integrity\|sync automation present" commands/doctor.md
grep -n "sparkle:sync" commands/doctor.md
grep -n "metadata-branch-sync.md" commands/doctor.md
```
Expected: each prints ≥ 1 line; `sparkle:sync` appears in both the C9 set and C11.

- [ ] **Step 6: Commit**

```bash
git add commands/doctor.md
git commit -m "feat(doctor): add C10/C11 lane-integrity + sync-automation checks

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 7: Top-level docs + final cross-reference consistency pass

**Files:**
- Modify: `CLAUDE.md` (project instructions — context/ inventory and feature list)
- Modify: `README.md` (the context/ file list)
- Modify: `templates/CLAUDE-template.md` (if it enumerates context files / git keys — Grep first)

**Interfaces:**
- Consumes: all prior tasks' canonical terms.
- Produces: a self-consistent doc set (final gate).

- [ ] **Step 1: Add the contract doc to the context inventories**

Grep for where `context/branch-routing.md` is listed and add a sibling line for the new doc:
```bash
grep -rn "branch-routing.md" CLAUDE.md README.md templates/CLAUDE-template.md
```
For each hit that is a context-file inventory entry, add a line:
`│   ├── metadata-branch-sync.md   # dedicated sparkle-metadata lane + CI auto-sync contract`
(matching the surrounding list's exact formatting).

- [ ] **Step 2: Mention the feature in CLAUDE.md's feature list**

In `CLAUDE.md`, find the "Key Features" / "Protected-Branch Hygiene (v2)" area (Grep `Protected-Branch Hygiene`) and add one bullet:
```markdown
### Dedicated Metadata Lane (teams)
Teams can route memory-bank bookkeeping through a fixed-name, unprotected `sparkle-metadata` branch that CI auto-syncs to the protected `pr_target` — keeping protected branches free of doc-only PR/deploy churn. Mode is derived from config; `/sparkle:init` proposes it, the v2 upgrade migration auto-proposes it, `/sparkle:doctor` verifies it. See `context/metadata-branch-sync.md`.
```

- [ ] **Step 3: Final cross-reference consistency pass**

Run the whole-repo consistency check:
```bash
# every reference to the new contract doc resolves to a real file
grep -rn "metadata-branch-sync.md" commands/ context/ templates/ CLAUDE.md README.md | wc -l
test -f context/metadata-branch-sync.md && echo "contract doc exists"
# canonical terms are spelled consistently (no stray variants)
grep -rn "sparkle_metadata\|sparkle metadata\|metadata-branch\b" commands/ context/ | grep -v "metadata-branch-sync" || echo "no stray spellings"
# sync_automation values match the canonical enum everywhere
grep -rn "sync_automation" commands/ context/ templates/
```
Expected: the contract doc is referenced from init/upgrade/doctor/branch-routing + the inventories; no stray spellings; `sync_automation` values are always drawn from `none | github-actions | gitlab-ci | azure-pipelines`. Fix any mismatch inline.

- [ ] **Step 4: Commit**

```bash
git add CLAUDE.md README.md templates/CLAUDE-template.md
git commit -m "docs: list metadata-branch-sync contract + dedicated-lane feature

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

## Self-Review

**1. Spec coverage** (spec → task):
- §1 two modes / derivation → Task 1 (defined), Tasks 3–6 (applied). ✓
- §2a invariant → Task 1. ✓
- §2b Guard+Sync → Task 1; rendered by Tasks 4–5. ✓
- §2c agentic resolution + validation gate → Task 1. ✓
- §2d provider rendering map → Task 1; consumed by init/upgrade (Tasks 4–5). ✓
- §3 routing change → Task 3. ✓
- §4 deploy circuit breaker → Task 1 (contract) + Task 4 step 2c / Task 5 step 3 (auto-patch). ✓
- §5 init/upgrade/doctor wiring → Tasks 4, 5, 6. ✓ (upgrade folds into the existing 1.9.0→2.0.0 migration — no version bump, since 2.0.0 is the unreleased RC; already-2.0.0 projects use `/sparkle:init` + `/sparkle:doctor --normalize`.)
- §6 edge cases → Task 1. ✓
- §7 config & secrets → Task 2 + Task 4. ✓
- §8 affected files → covered across Tasks 1–7. ✓
- §9 testing strategy → throwaway-repo validation is post-merge manual QA (noted; not a code task — flagged to the user at handoff). ✓
- §10 deferred reverse sync → Task 1 (documented as deferred). ✓

**2. Placeholder scan:** No "TBD/TODO/implement later". The `[main | dev | sparkle-metadata — from steps 5/5b]` style brackets are *authored template content* (they appear verbatim in the command docs as fill-in guidance, matching the existing init.md convention at lines 304-308), not plan placeholders.

**3. Type/term consistency:** `sparkle-metadata`, `sync_automation` (+ enum `none|github-actions|gitlab-ci|azure-pipelines`), `Guard`/`Sync`, "memory-bank-only invariant", `sparkle:sync`, `needs-manual-review`, check IDs `C10`/`C11`, contract path `context/metadata-branch-sync.md` — all defined in Task 1 and used identically in Tasks 2–7.

**Note on §9:** the spec's per-provider throwaway-push validation is real-world QA that requires live GitHub/GitLab/Azure repos + an `ANTHROPIC_API_KEY`. It cannot run in this plugin repo and is **out of scope for the code tasks** — surface it to the user as a post-merge validation checklist.