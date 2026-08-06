# Design — Sparkle 2.0 Performance Optimizations (P0/P1/P2)

**Date**: 2026-06-18
**Branch**: `feature/perf-optimizations-2.0` (off the 2.0 line `feature/parallelization-redesign-v0.4`)
**Source specs**: [performance-optimization-2.0.md](../../performance-optimization-2.0.md) (defines the P-tags), [dynamic-workflows-adoption-2.0.md](../../dynamic-workflows-adoption-2.0.md) (out of scope here)
**Status**: Approved (brainstorming) — pending written-spec review

---

## Goal

Implement 10 of the 11 performance recommendations from `performance-optimization-2.0.md` as **markdown/instruction changes** to Sparkle's existing command-driven architecture. No new runtime, no dynamic-workflow scripts (the workflows-adoption doc is a separate future initiative).

**In scope (10):** P0-1, P0-2, P0-3, P0-4, P1-1, P1-2, P1-4, P2-1, P2-2, P2-3.
**Explicitly excluded:** **P1-3** (warm/persistent test process) — dropped by user; it is the doc's own "principled but unquantified" item.

## Non-goals / invariants to preserve

These are hard constraints (`performance-optimization-2.0.md` Part 7). Every change must keep them:

- **Protected-branch hygiene + clean-tree gate** — any fast path inherits them; cached/async discovery must **always re-validate the branch tip before any write**.
- **TDD-with-traceability** — optimize *how* tests run, never *whether* tests come first. RED must precede GREEN.
- **Crash recovery** — the durable task-file/git state machine stays the source of truth; keep log-tee of full output for recovery.
- **Conflict-free parallel task files + non-overlapping batch parallelism** — do not regress; do not fan out the dependency-chained build core.

## Approved design decisions

1. **Execution strategy = by-target-file with shared conventions extracted first** (approach "C"). Avoids re-editing high-overlap files (`step6`, `step7`, `build.md`, `model-selection-strategy.md`, `discovery.md`) multiple times. P-tag traceability lives in this doc + commit messages.
2. **P1-1 = fuse Test Writer + Coding into one TDD agent.** Single warm context writes tests → implements, with **RED-must-fail gating GREEN internally**. TDD enforcement moves inside the agent's methodology (must be explicit and self-reported).
3. **P2-2/P2-3 = L1 fast path is the default** (full pipeline available via `--full` flag); cached discovery with a **tight TTL** on by default (`--fresh` forces re-fetch; write paths always re-validate tip).

---

## Workstream 1 — Shared convention files (do first)

These are extracted once and referenced by every touchpoint, so later edits just link to them.

### 1A. `context/cacheable-prompt-layout.md` (new) — **P0-3**
Convention: every sub-agent dispatch prompt is ordered **[stable methodology + tool defs] → [variable task/discovery data LAST]**, byte-stable prefix per agent type, dynamic content never interleaved.
- States the verified caveat: naive full-context caching can *regress* TTFT; benefit is conditional on correct layout.
- Referenced by `model-selection-strategy.md` and every dispatch template (build.md, c4.md, uat.md, all `agents/*.md`).

### 1B. `context/affected-test-selection.md` (new) — **P0-1**
Convention: detect the project's test stack and run only impacted tests in the inner loop:
- `pytest-testmon` (Python), `jest --onlyChanged` (Jest), Vitest related, Bazel/Gradle test selection.
- **Safety net:** full suite still runs at phase boundary / pre-archive; documents the false-negative caveat ("periodic full run").
- Referenced by `step6`, `step7`, the merged batch test agent, and the L1 fast path.

### 1C. `discovery.md` — two new sections — **P0-4 + P2-3**
- **"Minimal Projection"** (P0-4): table of which discovery fields each agent type actually needs (most coding agents need `worktree_root` + active branch, not the in-flight team index). Dispatch sites pass the projection, placed *after* the cacheable prefix.
- **"Async / Cached Discovery with Freshness Window"** (P2-3): cache the discovery blob in `memory-bank/.local/` with a short TTL; re-fetch only if older than the window or on `--fresh`. **Hard guard:** before *any* write, re-validate the live branch tip — staleness must never route a write to the wrong branch. TTL bounded tightly.

---

## Workstream 2 — Build pipeline collapse & overlap

### 2A. Flatten the 3-deep test tree — **P0-2**
- `context/build-steps/step6-test-execution.md`: replace the Orchestrator→Runner→Fixer dispatch with **one batch test agent per batch** that runs tests *and* fixes within a single warm context.
- Consolidate `agents/build-test-orchestrator-agent.md`, `build-test-runner-agent.md`, `build-test-fixer-agent.md` into a single **`build-batch-test-agent.md`** methodology. Keep: per-iteration model escalation *inside* the agent (cheap→strong), log-tee to `memory-bank/.test-logs/` for recovery, max-iteration escalation to human.
- Update `build.md` Architecture Overview + Parallel/Sequential table to reflect the flattened tree.
- Leave the old agent files as thin redirects or delete (decide in plan; default: delete + update all references).

### 2B. Fuse Test Writer + Coding into one TDD agent — **P1-1**
- New `agents/build-tdd-agent.md`: write tests (RED) → confirm they fail → implement (GREEN). RED gate explicit and self-reported in output.
- `context/build-steps/step3-test-writer.md` + `step4-coding-agent.md`: collapse into a single `step3-tdd.md` (or keep step3 and retire step4). Renumber references in `build.md`.
- `agents/build-test-writer-agent.md` + `build-coding-agent.md`: fold into the TDD agent; update references.
- **Glossary loader** (build.md) NAMING CONVENTIONS injection list updated for the new agent set.

### 2C. Overlap independent steps; speculate read-only — **P1-2**
- `context/build-steps/step7-integration-verification.md`: run **build ∥ lint** in parallel (independent); only tests gate them.
- Speculatively start **Code Review (step8) + Documentation (step9)** on already-green batches while other batches still fix — read-only only; **discard speculative work if a later fix touches the reviewed file**.
- `build.md` Parallel/Sequential table updated.

### 2D. Affected-test selection; stop running the suite twice — **P0-1**
- `step7`: replace the unconditional full-suite re-run with affected-test selection per `affected-test-selection.md`; full suite only at phase boundary / pre-archive.
- `step6` + merged batch agent + (now-removed) runner methodology reference the convention.

### 2E. Observation masking in the fix loop — **P1-4**
- `step6` + merged batch test agent: after each failed iteration, mask prior raw test output (keep reasoning + short extract, replace logs with a placeholder), clear stale tool results. **Still tee full output to `.test-logs/`** (per `feedback_preserve_command_output`).

### 2F. Pre-generation routing vs escalation cascade — **P2-1**
- `context/model-selection-strategy.md`: add pre-generation routing on observable difficulty (failing-diff size, count/locality of failures, prior escalation on this task) — predictably-hard failures go straight to the strong model; cascade retained only for unknown difficulty.
- Merged batch test agent references this for its internal escalation.

---

## Workstream 3 — Fast path

### 3A. L1 (optionally L2) fast path, default for L1 — **P2-2**
- `commands/task.md` + `context/levels/level1-implementation.md` + `build.md`: L1 default = lazy discovery, build collapsed to a single coding/TDD agent + a single affected-test run, no creative/phase-gate machinery.
- Full pipeline available via `--full` flag.
- **Invariant:** fast path still runs the clean-tree gate + protected-branch routing (safety, not ceremony).

### 3B. Cached discovery default — **P2-3**
- Wire the `discovery.md` cached/async section as the default for mutating commands with a tight TTL; `--fresh` forces re-fetch; `--offline` already exists. Branch-tip re-validation before every write is mandatory regardless of cache.

---

## Files touched (summary)

**New:** `context/cacheable-prompt-layout.md`, `context/affected-test-selection.md`, `agents/build-batch-test-agent.md`, `agents/build-tdd-agent.md`.
**Modified:** `commands/build.md`, `commands/task.md`, `context/discovery.md`, `context/model-selection-strategy.md`, `context/build-steps/step3-test-writer.md` (→tdd), `step4-coding-agent.md` (retire), `step5-test-batching.md`, `step6-test-execution.md`, `step7-integration-verification.md`, `step8-code-review.md`, `step9-documentation.md`, `context/levels/level1-implementation.md`, dispatch templates referencing layout (`commands/c4.md`, `commands/uat.md` where applicable).
**Removed/retired:** `agents/build-test-orchestrator-agent.md`, `build-test-runner-agent.md`, `build-test-fixer-agent.md`, `build-test-writer-agent.md`, `build-coding-agent.md` (folded into the two new agents; all references updated).
**Doc updates:** `CLAUDE.md` (agent count + structure), `README.md` if it enumerates agents.

## Verification (this is a markdown plugin — no runtime tests)

1. **Reference integrity:** no dangling `${CLAUDE_PLUGIN_ROOT}/...` paths after renames/removals. Grep for every removed/renamed filename across `commands/`, `context/`, `agents/`, `templates/`, `CLAUDE.md`, `README.md`.
2. **Agent-roster consistency:** CLAUDE.md "27 agents" count + list updated to the new set; any `model-selection-strategy.md` agent table matches.
3. **Invariant preservation review:** clean-tree gate, protected-branch routing, RED-before-GREEN, log-tee, branch-tip re-validation all still present in the rewritten files.
4. **Traceability:** each commit message names the P-tag(s) it implements.
5. **No behavioral regressions to the "what's already right" list** (Part 4.3): progressive context loading, Haiku hot-path routing, conflict-free parallel task files, non-overlapping batch parallelism.

## Risks

- **P0-2/P1-1 collapse** removes the lean-coordinator layer; ensure crash-recovery state (task-file Execution State + `.test-logs/`) still fully reconstructs an interrupted build.
- **P1-2 speculation** must never run on the write path; discard rule must be explicit.
- **P2-3 cached discovery** is the highest-risk item — branch-tip re-validation before writes is non-negotiable; keep the TTL tight.
- **Reference churn** from agent removals/renames is the most likely source of breakage — verification step 1 is mandatory.