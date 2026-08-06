# Design: Standardize the `sparkle-metadata` branch + platform-independent auto-sync contract

**Date:** 2026-06-29
**Status:** Approved (design)
**Author:** Mike Kazmier + Claude
**Base branch:** `feature/parallelization-redesign-v0.4` (v2 integration line; PR targets this, not `main`)

---

## Problem

Sparkle v2 routes every memory-bank write to a branch that PRs into `metadata_branch`. `metadata_branch` is currently free-form (commonly `main`, or `dev` for multi-stage promotion). Two failures fall out of this for teams on modern git workflows (it is a non-issue for solo developers):

1. **Divergence.** Because `metadata_branch` can be any branch and is set per-project by inference, real teams have ended up with inconsistent, drifting setups. There is no single opinionated standard, and `/sparkle:upgrade` does not normalize an existing project onto one.
2. **Protected-branch friction.** When `metadata_branch` points at a protected, deploy-triggering branch (e.g. `dev`), every bookkeeping write clutters that branch's review queue with PRs and — because deploy pipelines fire on any push/PR — triggers full deploys for documentation-only changes.

The fix is to make sparkle **opinionated**: standardize on a dedicated, fixed-name `sparkle-metadata` branch as the memory-bank write lane for teams, and bake in a **platform-independent specification** for the CI automation that keeps it synced to the protected branch. `/sparkle:init` and `/sparkle:upgrade` detect the project's actual setup (host, branch topology, deploy workflows) and **propose/generate the concrete automation** that satisfies that contract.

This design realizes the "dedicated metadata-only branch + CI gate" item explicitly deferred as future work in `docs/parallelization-redesign-v0.4.md` §15.

---

## Goals

- **Standardize the name.** When the dedicated lane is used, the branch is **always** `sparkle-metadata` — never arbitrary. This is what kills the divergence.
- **Keep protected branches clean.** Memory-bank bookkeeping accumulates on `sparkle-metadata`, not on `dev`/`main`.
- **No deploys for docs.** Memory-bank-only changes never trigger the project's CI/deploy.
- **Separate code from docs.** Code changes get human review + deploy on the protected branch; pure bookkeeping flows automatically.
- **Always sync truth to the protected branch.** Memory-bank truth still lands on `pr_target` (and promotes onward via the team's normal process), just automatically.
- **Platform-independent.** The contract is provider-agnostic; init/upgrade render it for GitHub / GitLab / Azure DevOps.
- **Graceful migration.** `/sparkle:upgrade` auto-proposes the migration for multi-branch teams and normalizes divergent setups; `/sparkle:doctor` verifies and `--normalize` reconciles.

## Non-goals (YAGNI)

- No reverse "freshen" (`pr_target → sparkle-metadata`) sync. Deferred (see §10); the one-way design resolves conflicts agentically and they should be rare.
- No DLQ-style retries or multi-attempt conflict-resolution loops. One attempt, then manual.
- No syncing any branch pair other than `sparkle-metadata → pr_target`.
- No shipping of concrete per-platform CI template files in the plugin. The plugin carries the **contract**; init/upgrade generate provider-specific YAML live from it.
- No redesign of sparkle's archive internals — code archives target `pr_target`; the guard job enforces the invariant regardless of routing nuance.

---

## 1. Core concept: two modes, derived from config

sparkle v2 already carries `metadata_branch`, `protected_branches`, and `pr_target` in `memory-bank/projectConfig.md`. The entire feature falls out of one derivation rule — **mode is detected, never set by a separate flag**:

```
dedicated-lane mode  ⇔  metadata_branch ∉ protected_branches
classic mode         ⇔  metadata_branch ∈ protected_branches
```

| Mode | When | metadata_branch | Bookkeeping write path | Behavior |
|------|------|-----------------|------------------------|----------|
| **Classic** | solo / single-branch | a protected branch (`main`) | routed branch → PR into `metadata_branch` | **unchanged** (today's v2 behavior) |
| **Dedicated-lane** | teams / multi-branch | `sparkle-metadata` (fixed name, **unprotected**, ∉ `protected_branches`) | direct push to `sparkle-metadata`; CI syncs → `pr_target` | new |

In dedicated-lane mode: `metadata_branch: sparkle-metadata`, `pr_target` is a protected branch (`dev` or `main`), `protected_branches` deliberately **excludes** `sparkle-metadata`.

A status-only field records what was scaffolded so `/sparkle:doctor` can verify automation health (it is **not** a mode switch — mode is still derived from the rule above):

```yaml
sync_automation: github-actions | gitlab-ci | azure-pipelines | none
```

---

## 2. The platform-independent contract (new `context/` doc)

This is the artifact "baked into" the plugin — a provider-agnostic specification with three parts. Proposed location: `context/metadata-branch-sync.md`.

### 2a. Invariant

> `sparkle-metadata` only ever differs from `pr_target` by files under `memory-bank/`. Code never lives on `sparkle-metadata`.

Enforced by the guard job (§2b). Everything downstream may assume the delta is memory-bank-only.

### 2b. Abstract two-job sync automation

Trigger: push to `sparkle-metadata` (any commit). Concurrency: a single serialized group, no cancel-in-progress (serialize merges to `pr_target`). Both jobs live in one workflow so the guard always heals `sparkle-metadata` before the sync reads it.

**Job 1 — Guard (enforce the memory-bank-only invariant):**
1. Compute paths changed on `sparkle-metadata` relative to `pr_target`.
2. Partition into `memory-bank/**` (allowed) vs out-of-scope (everything else).
3. If out-of-scope paths exist, auto-revert (append-only, **no force-push**): path exists on `pr_target` → restore its version; path is new on `sparkle-metadata` → remove it. Commit `chore(sparkle-metadata): revert out-of-scope change`, push with the **no-retrigger CI token**.
4. Comment on the offending commit mentioning its author to reroute the change to a code PR against `pr_target`.

Corrective, not preventive — the out-of-scope commit briefly exists, then is healed. The CI-token push does not re-trigger the workflow (no loop); Job 2 in the same run operates on the healed tree.

**Job 2 — Sync (direct merge to `pr_target`), needs: guard:**
1. Fetch + checkout `pr_target` fresh from origin.
2. `merge --no-ff sparkle-metadata`.
3. **Clean merge** → safety-assert (the merge result's diff vs `pr_target` touches only `memory-bank/**`) → push. Done.
4. **Conflict** → agentic conflict resolution (§2c).
5. Safety-assert before any push: if the delta is not memory-bank-only (should be impossible after the guard) → abort the push, label `needs-manual-review`, comment, stop.

`--no-ff` keeps each sync a discrete merge commit so subsequent syncs use it as the merge-base; already-merged bookkeeping never re-conflicts. `sparkle-metadata` stays a thin, pure memory-bank branch (it never pulls code back).

### 2c. Agentic conflict resolution (gated on Job 2 step 4)

With the conflicted merge in the working tree, invoke an **agentic resolver** with a tightly scoped prompt: resolve only conflicted files under `memory-bank/`; do not modify, create, or delete anything outside `memory-bank/`.

**Validation gate (plain shell, not the model)** — assert: (a) zero remaining conflict markers; (b) the staged resolution touches only `memory-bank/**`. Either fails → `git merge --abort`, label `needs-manual-review`, comment, stop. On pass → commit, re-run the safety-assert, push. **One attempt only**, then manual. Blast radius is bounded to memory-bank files.

### 2d. Provider rendering map

The contract names each element abstractly; init/upgrade fill it in per detected host:

| Contract element | GitHub | GitLab | Azure DevOps |
|---|---|---|---|
| Workflow location | `.github/workflows/sparkle-metadata-sync.yml` | `.gitlab-ci.yml` (include) | pipeline YAML |
| Trigger | `on: push` to `sparkle-metadata` | `rules` on `sparkle-metadata` push | `trigger` branch `sparkle-metadata` |
| No-retrigger CI token | `GITHUB_TOKEN` | `CI_JOB_TOKEN` / project token | `System.AccessToken` |
| Agentic resolver | `anthropics/claude-code-action` | `claude` CLI installed in job | `claude` CLI installed in job |
| API secret | `ANTHROPIC_API_KEY` | masked CI variable | secret pipeline variable |
| Serialized runs | `concurrency:` group | `resource_group` | pipeline lock behavior |
| Labels | `gh label` | `glab`/API labels | tags (best-effort) |

Why the CI-native token is sufficient: sync merges and guard reverts are memory-bank-only and should not deploy; CI-token-driven pushes do not re-trigger downstream workflows, so no deploy fires (belt-and-suspenders with the circuit breaker §4) and there is no workflow→workflow loop. Code merges to `pr_target` are done by humans via normal PRs and deploy as before. No PAT or app token required for the sync itself; the agentic resolver needs only the API-key secret.

---

## 3. Routing change (`context/branch-routing.md`)

Routing becomes **mode-aware**:

- **Classic mode:** unchanged. The rolling `chore/sparkle-admin` PR and routed-branch→PR model stay exactly as today.
- **Dedicated-lane mode:** the `chore/sparkle-admin` rolling PR **collapses to direct pushes** to the unprotected `sparkle-metadata`. Bookkeeping commits (`/sparkle:roadmap`, `/sparkle:c4`, `/sparkle:rules-index`, UAT artifacts, etc.) push directly to `sparkle-metadata` — no bookkeeping PR. Reads remain `git show sparkle-metadata:…`. **Code archives still PR to `pr_target`** (reviewed + deployed there as today).

**Invariant 5 preserved.** "No commits to protected branches" still holds: `sparkle-metadata` is unprotected, so direct commits there are legitimate; `pr_target` and other `protected_branches` still never receive direct commits from sparkle (the CI sync, not sparkle, lands changes on `pr_target`, and that is memory-bank-only by the guard).

Concurrent sparkle writers: append-only pushes to `sparkle-metadata`; the sync workflow's concurrency group serializes merges to `pr_target`. On non-fast-forward push rejection to `sparkle-metadata`, sparkle rebases its own un-pushed commits and retries (existing behavior).

---

## 4. Deploy circuit breaker — best-effort auto-patch

Memory-bank-only changes must not trigger the project's deploy. init/upgrade **detect** the project's deploy workflows and **attempt to inject** a gate:

- Add a lightweight first job/stage `changes` computing `memory_bank_only` (true/false) from the push diff.
- Gate all real jobs (test, deploy, …) on `memory_bank_only == false`.
- **Required-check safety:** shape the gate as an always-run, always-green check that the branch protection requires, with heavy jobs hanging off it — so a skipped heavy job cannot block merges. The exact required-check set is confirmed at scaffold time.
- Applied **symmetrically** to prod: a memory-bank-only `pr_target → main` promotion does not redeploy prod.

**Auto-patch with safe fallback:** if the deploy workflow's shape is recognized, inject the gate automatically; if unrecognized, fall back to emitting a documented copy-paste snippet + wiring instructions. sparkle **never silently corrupts** user CI — on any ambiguity it prints guidance and leaves the file untouched, surfacing what it did or skipped.

---

## 5. init / upgrade / doctor wiring

### `/sparkle:init`
When a team/multi-branch topology is detected (e.g. the existing "do you have a dev branch you promote through?" path, or protected default branch + remote), **propose** dedicated-lane mode. On acceptance:
1. Create `sparkle-metadata` off `pr_target`.
2. Write config: `metadata_branch: sparkle-metadata`, `protected_branches` excludes it, `pr_target` = the protected branch, `sync_automation: <detected>`.
3. Detect host; generate sync automation from the contract (§2).
4. Attempt the circuit-breaker patch (§4).
5. Provision labels (`sparkle:sync`, `needs-manual-review`).
6. Instruct the user to add the `ANTHROPIC_API_KEY` secret (sparkle cannot set secrets).

### `/sparkle:upgrade`
Detect divergent/legacy metadata setups — the "massive divergence" in the field, e.g. `metadata_branch` currently pointed at a protected, deploy-triggering branch. **Auto-propose** the migration for multi-branch teams (no opt-in flag required):
1. Create `sparkle-metadata` off the current `metadata_branch`/`pr_target`.
2. Rewrite config to the standard.
3. Scaffold the sync automation.
4. Attempt the circuit-breaker patch.
5. Print the `ANTHROPIC_API_KEY` instruction.

All file writes route through the appropriate PR per existing upgrade rules (never direct to a protected branch). Solo/classic projects are left unchanged.

### `/sparkle:doctor`
New checks (RED/YELLOW per existing severity model):
- `sparkle-metadata` exists and is **unprotected** (∉ `protected_branches`) when in dedicated-lane mode.
- The invariant holds: `sparkle-metadata` vs `pr_target` diff is memory-bank-only.
- Sync automation present and matches `sync_automation`.
- `ANTHROPIC_API_KEY` secret present (best-effort probe; never blocks).
- Labels (`sparkle:sync`, `needs-manual-review`) exist.

`--normalize` reconciles these (scaffold missing automation, fix config, provision labels), routing writes through PR as today.

---

## 6. Edge cases

- **Empty diff** (`sparkle-metadata == pr_target`): sync is a no-op.
- **Out-of-scope file on `sparkle-metadata`**: healed by the guard before the sync reads it.
- **Agentic resolver edits outside `memory-bank/`**: caught by the validation gate → manual.
- **Unresolvable conflict**: validation gate aborts; nothing pushed; labeled for manual review.
- **Concurrent sparkle writers**: append-only on `sparkle-metadata`; sync concurrency group serializes merges.
- **Unrecognized deploy workflow shape**: circuit-breaker auto-patch falls back to guidance; file untouched.
- **Host not GitHub/GitLab/Azure (or no CLI)**: scaffold nothing; print the contract as guidance so the team can wire it manually; `sync_automation: none`.

---

## 7. Config & secrets summary

`memory-bank/projectConfig.md` (dedicated-lane example):
```yaml
metadata_branch: sparkle-metadata        # truth lives here; sparkle reads + writes bookkeeping here
protected_branches: [dev, main]      # sparkle-metadata is deliberately NOT protected
pr_target: dev                       # code archives target dev; bookkeeping pushed directly to sparkle-metadata
sync_automation: github-actions      # status record for doctor (NOT a mode flag)
archive_strategy: push-and-pr
worktree_root: ~/sparkle-wt/<repo-slug>/
```
- Branch `sparkle-metadata` created off `pr_target`.
- Repo secret `ANTHROPIC_API_KEY` (user-supplied).
- Labels provisioned by the automation: `sparkle:sync`, `needs-manual-review`.

---

## 8. Affected files (implementation surface)

This is a markdown/spec plugin — "implementation" is authoring `context/` and editing `commands/`. No executable code; verification is structural/consistency review plus a dry-run on a throwaway repo.

- **New:** `context/metadata-branch-sync.md` (the contract, §2).
- **Edit:** `context/branch-routing.md` (mode-aware routing, §3).
- **Edit:** `commands/init.md` (propose + scaffold dedicated lane, §5).
- **Edit:** `commands/upgrade.md` (auto-propose migration + normalize divergence, §5; add a versioned migration step).
- **Edit:** `commands/doctor.md` (new checks + `--normalize` reconciliation, §5).
- **Edit:** `templates/projectConfig-template.md` (document `sync_automation`, the dedicated-lane example).
- **Edit (docs):** `context/memory-bank-manifest.md` and/or `CLAUDE.md` / `README.md` as needed for consistency.

---

## 9. Testing strategy

Validated with throwaway pushes on a scratch repo per provider (not unit tests):
1. Bookkeeping push (memory-bank-only) to `sparkle-metadata` → guard no-op; sync merges to `pr_target`; deploy does not run.
2. Out-of-scope push (a code file) to `sparkle-metadata` → guard auto-reverts + notifies; `pr_target` never receives it.
3. Conflicting memory-bank state (a feature→`pr_target` PR changed the same file first) → resolver resolves, validation passes, sync pushes.
4. Unsafe/unresolvable conflict (or resolver editing outside `memory-bank/`) → validation gate aborts; nothing pushed; labeled.
5. Prod breaker: memory-bank-only promotion to `main` → prod deploy does not run.
6. Code to `pr_target` unaffected: a normal feature PR deploys as before.

Plus structural verification of the plugin docs: command/context cross-references resolve, projectConfig template matches the contract, doctor checks align with init/upgrade outputs.

---

## 10. Deferred future option — reverse "freshen" (`pr_target → sparkle-metadata`)

If forward-sync conflicts prove frequent, proactively merging `pr_target → sparkle-metadata` on each human `pr_target` push keeps `sparkle-metadata` based on current `pr_target`, shrinking conflicts. Deferred (the one-way design already resolves conflicts and they should be rare). Purely additive. If added it MUST carry: a **single shared concurrency group across both workflows**; CI-token-only pushes (break the trigger loop); merge-not-copy (resolver handles reverse conflicts too); invariant becomes "diff vs `pr_target` is memory-bank-only"; fetch-remerge-retry on non-fast-forward rejection.