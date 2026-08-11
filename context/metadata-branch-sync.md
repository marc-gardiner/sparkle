# Metadata Branch Sync — The Dedicated `sparkle-metadata` Lane

This is the platform-independent contract for the dedicated memory-bank write lane.
`/sparkle:init` renders it for the detected host (GitHub / GitLab / Azure
DevOps); `/sparkle:doctor` verifies it. It realizes the "dedicated metadata-only branch + CI
gate" deferred in `docs/parallelization-redesign-v0.4.md` §15.

---

## Two modes, derived from config (never a flag)

sparkle already carries `metadata_branch`, `protected_branches`, and `pr_target` in
`memory-bank/sparkle-config.md`. Mode is **derived**, not configured:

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

`sync_automation` in sparkle-config records what was scaffolded so `/sparkle:doctor` can verify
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

The contract names each element abstractly; `/sparkle:init` fills it in for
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