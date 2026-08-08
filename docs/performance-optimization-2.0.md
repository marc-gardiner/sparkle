# Sparkle — 2.0 Performance Optimization

**Status**: Research / Proposed
**Date**: 2026-06-18
**Author**: Synthesis of external SOTA research (two deep-research passes — token-cost axis + wall-clock axis; 48 sources fetched, 47 claims adversarially verified) against the Sparkle v0.4 codebase
**Related**: [comparison-sparkle.md](comparison-sparkle.md) (March 2026 broad comparison), [improvements-plan-2.0.md](improvements-plan-2.0.md), [parallelization-redesign-v0.4.md](parallelization-redesign-v0.4.md)
**Scope**: Addresses the complaint that Sparkle is *too rigid, too slow, and too token-hungry*. It balances **two distinct optimization axes** — **token cost** (₵) and **wall-clock latency** (⏱), which sometimes trade against each other. This is a research + recommendations document. **No code changes are proposed here**; each recommendation names the file(s) a future task would touch.

---

## Executive Summary

The complaint conflates two things that the research treats separately, and the fix for each is different:

- **Token cost (₵)** is dominated by *context volume* — how much you put into each call and how many times you re-ship it. The wins are caching, just-in-time loading, observation masking, and fewer agent hops.
- **Wall-clock latency (⏱)** is dominated by the *critical path* — the longest unavoidable chain of sequential steps. In a layered DAG, end-to-end time `T = Σℓ max(t(o))` is set by the slowest operator at each layer, **not** by total cost ([LAMaS, arXiv:2601.10560][L1]). **Sparkle's build is a fully-sequential chain, so every stage is on the critical path** — the only way to cut wall-clock is to *shorten or overlap that chain*.

These axes diverge. Cost-optimized schedulers do **not** minimize latency ([L1]). Parallel fan-out *buys* wall-clock at a token premium (1.6–2.2× faster for 1.7–1.8× more tokens — [M1-Parallel, arXiv:2507.08944][M1]). And critically: **Anthropic explicitly warns that fan-out *hurts* dependency-chained workflows, naming "coding, debugging"** ([Anthropic][A1]) — so Sparkle's serial build pipeline cannot be sped up by naively spawning more agents. It must be sped up by collapsing the chain.

The highest-leverage changes, tagged by axis:

| # | Change | ₵ | ⏱ | Risk | Basis |
|---|---|---|---|---|---|
| **P0-1** | **Affected-test selection** — stop re-running the full suite twice; run only impacted tests | ↓ | **↓↓** | Low | [T1][T2] |
| **P0-2** | **Flatten the 3-deep test agent tree** (Orchestrator→Runner→Fixer) — spawn depth is pure critical-path latency | ↓↓ | **↓↓** | Med | [L1][A1] |
| **P0-3** | **Cache-friendly prompt layout** (static prefix, dynamic last) | **↓↓** | ↓ | Low | [C1][C2] |
| **P0-4** | **Don't re-ship the full discovery blob** into every sub-agent | ↓↓ | ↓ | Low | [E1] |
| **P1-1** | **Merge Test Writer + Coding Agent** (shared-context coding split is the ~15× anti-pattern) | ↓↓ | ↓ | Med | [A1][A2] |
| **P1-2** | **Overlap independent steps** (build∥lint; review/docs speculatively on green batches) | ~ | **↓↓** | Med | [L1][S1] |
| **P1-3** | **Warm/persistent test process** across fix iterations (daemon/watch) instead of cold runner each loop | ~ | **↓↓** | Med | [T2] |
| **P1-4** | **Observation masking** in the fix loop | **↓↓** | ↓ | Low | [J1][AC1] |
| **P2-1** | **Pre-generation routing** instead of escalation cascade | ↓ | ↓ | Low | [R1] |
| **P2-2** | **Fast path** for L1/L2 — skip the gauntlet | ↓↓ | **↓↓** | Med | [SA1][A1] |
| **P2-3** | **Async/cached discovery** with a freshness window | ↓ | ↓ | Med | [L1] |

### Turn-reduction follow-on (post-benchmark; the ~664-vs-472-turn regression)

A 2026-06-19 latency-research pass (orchestration/prompt-layer) found that for this
turn-dominated workflow the top lever is cutting the COUNT of sequential turns/hops —
not tokens. The 2.0 benchmark's higher turn count (~664 vs 472; ~500 vs 55 sub-agent
messages) is the regression to reverse. Implemented:

| # | Change | ⏱ | Risk | Status |
|---|---|---|---|---|
| **P-TR1** | **Batched reads** — agents issue independent reads in ONE parallel turn, never one-per-turn (`context/batched-context-loading.md` Rule 1) | **↓↓** | Low | ✅ done |
| **P-TR2** | **Methodology read not a separate serial turn** — batched on the portable path; creative inlines it. Full elimination (methodology as a native sub-agent system prompt) is the fast-follow below | ↓ | Low | ✅ partial |
| **P-TR3** | **Inject shared context once** — orchestrator reads `systemPatterns.md` (+ glossary term pack) once/build and injects into TDD/Reviewer/Docs; agents consume inline (Rule 2) | ↓ | Low | ✅ done |
| **P-TR4** | **No hop to read state in hand** — confirm an existing worktree inline from the discovery map; spawn Git Setup only to CREATE | **↓** (per phase) | Low | ✅ done |

#### Native-agent migration (DONE) — unlocks lever 1 + completes P-TR2

The clean form of P-TR2 is now implemented. Each build/plan/creative/reflect agent in
`agents/*.md` carries frontmatter (`name`/`description`/`model`/`effort`) and its body is
the framework-loaded, cached **system prompt**. Commands dispatch by the native
`subagent_type: "sparkle:<agent>"` (production namespace — installed as `sparkle@marc-gardiner-plugins`) and pass
ONLY the variable task context. The "read your methodology from disk" round-trip is gone;
the agent works on its first turn. (Dev caveat: under `--plugin-dir sparkle`
the namespace surfaces as `sparkle:<agent>`; these dispatch literals assume the
marketplace install. c4/uat agents are not yet migrated — same-pattern follow-up.)

### The remaining levers (post-turn-reduction) — DONE

| Lever | Change | Status |
|---|---|---|
| **L1 — per-agent reasoning effort** | `effort` in agent frontmatter — `low` for mechanical (git-setup, documentation), `medium` for coding/review/reflect/uiux, `high` for spec/architecture/algorithm/journey. Set in frontmatter (no per-dispatch knob; default `medium`); eval-gate before lowering | ✅ |
| **L2 — turn-count reduction** | batched reads, inline shared context, dropped git-setup hop, native-agent methodology elimination | ✅ (commit 19ce155 + this) |
| **L3 — output-token discipline** | `context/output-token-discipline.md`: terse mechanical output, **delta** state-tracking (not full-block re-prints), no preamble/restatement; reasoning stages preserved (quality guard) | ✅ |
| **L4 — prompt caching** | P0-3 cacheable layout + native-agent system prompts are framework-cached | ✅ (already) |
| **L5 — Haiku hot-path** | git-setup + documentation on Haiku via frontmatter `model` | ✅ (already) |

### Telemetry instrument (measure-first)

`templates/claude_telemetry.py` runs in the SessionEnd hook (alongside the Markdown
converter, via the shared wrapper) and appends an authoritative per-session record to
`.untracked/agent-logs/telemetry.jsonl` (gitignored via `.untracked/`): turns, sub-agent **dispatch (hop) counts** by
`subagent_type`, the cached/uncached input + output token split, and per-model usage —
parsed from each message's `usage` block (not model self-report). This is the baseline to
measure the turn-reduction / effort / output-discipline changes against over time.
Honest limits (in the record's `caveats`): `wall_seconds` includes tool + human-approval
idle (token/turn counts are the cleaner signal), and per-dispatch token attribution is
not resolved (sidechain→dispatch linkage is undocumented) — main-loop vs sub-agent split
is via `isSidechain`.

**One-line takeaway:** spend the *cost* budget on context discipline (caching, masking, JIT, minimal payloads); spend the *wall-clock* budget on shortening the serial chain (affected tests, flatter agent trees, overlapping independent steps, warm test processes) — **not** on more agents. Preserve Sparkle's real strengths: crash recovery, structured memory, TDD-with-traceability, and the conflict-free parallel task files.

---

## Part 1 — Token-cost research (₵)

All claims adversarially verified (3-vote, kill on 2/3 refute). Vendor self-reported numbers flagged *directional*.

### 1.1 Multi-agent is expensive and narrow in its sweet spot

- **Multi-agent uses ~15× the tokens of a chat; single-agent ~4×.** Parallel fan-out pays off only when sub-agents work **independently** and each returns a **1,000–2,000-token summary**. Shared-context work (coding, where every agent needs the same evolving file state) is explicitly a poor fit. *(high, 3-0)* ([Anthropic multi-agent][A1])
- **Cognition (Devin) published the contrarian case: "Don't Build Multi-Agents."** Splitting coding across agents causes context loss and conflicting decisions; they/others (Warp, nFactorial) reverted multi-agent coding designs. *(high, verified)* ([Cognition][CG1]; [smol.ai][SM1])

> **Sparkle:** the build workflow is shared-context coding split across Test Writer → Coding → Orchestrator → Runner → Fixer → Reviewer → Documentation. Each is a separate spawn that re-acquires the same state — the ~15× anti-pattern.

### 1.2 Context management is the biggest cost lever — simple methods win

- **JIT loading beats pre-loading;** with **sub-agent context isolation** and **tool-result clearing** as the companion techniques. *(high, verified)* ([Anthropic context engineering][AE1])
- **Observation masking ≈ LLM summarization at half the cost.** JetBrains' "Complexity Trap": masking scored **54.8% on SWE-bench at $0.61/instance vs 53.4% at $1.29 raw — a 52.7% cost cut with a slight quality gain**, because observations are **~84% of a SWE-agent turn**. *(high, 3-0)* ([JetBrains, arXiv:2508.21433][J1])
- **Context editing/compaction cut tokens 84%** in Anthropic's internal eval *(directional — non-coding, vendor-reported)*. *(high, 3-0)* ([Anthropic context management][AC1])

### 1.3 Prompt caching — large cost win, but TTFT benefit is *conditional*

- **Cache reads cost 0.1× base input.** Cache *stable* prefixes (system prompt, tool defs, methodology); never cache dynamic tool results. *(high, 3-0)* ([prompt-caching docs][C2])
- **Cost reduction 41–80% under strategic cache placement.** *(high, 3-0)* ([arXiv:2601.06007 "Don't Break the Cache"][C1])
- **⚠️ Correction to common belief:** the unconditional "13–31% faster TTFT" claim **does not hold** — it was *refuted* in verification. The 13–31% TTFT gain materializes **only under cache-friendly structuring**; **naive full-context caching can *increase* latency (−8.8% TTFT on GPT-4o)** because dynamic tool calls/results trigger cache writes that offset read savings. *(refutation + conditional claim both 3-0)* ([C1])
- **Therefore the layout matters more than the toggle:** put dynamic content **last**, keep the cached prefix byte-stable. *(high, 3-0)* ([C1][C2])

> **Sparkle:** every sub-agent is dispatched with a large, mostly-identical methodology *plus* a freshly-varying discovery blob, likely interleaved — which captures the cost win poorly and risks *no* TTFT benefit. See P0-3/P0-4.

### 1.4 Single-agent is competitive; complexity ≠ correctness

- **A ~100-line bash-only agent (`mini-swe-agent`) scores >74% on SWE-bench Verified;** no multi-agent architecture reliably dominates. *(high, verified)* ([arXiv:2506.17208][MS1]; [mini-swe-agent][MS2])
- **Auto-evolved harnesses cut ~12% of tokens** via better tools/middleware/memory — harness *plumbing*, not more agents. *(high, 3-0)* ([arXiv:2604.25850][EV1])

### 1.5 Token usage predicts quality — so hold quality fixed when cutting

- **Token usage alone explains ~80% of performance variance (~95% with tool-call count + model choice)** in Anthropic's BrowseComp analysis. *(high, 3-0)* ([A1])

> **Implication:** cutting tokens on a *quality-critical* stage can degrade output. Prefer cost techniques that hold the output fixed (caching, masking that preserves reasoning, JIT) over ones that simply truncate reasoning.

---

## Part 2 — Wall-clock / latency research (⏱)

This axis was under-treated in the first draft. The findings below are from a dedicated latency research pass.

### 2.1 The dev-test loop's biggest lever: affected-test selection

- **Run only the tests a change impacts — don't re-run the full suite.** ML-based **Targeted Test Selection (T-TS)** runs **only ~15% of tests while catching >95% of failures, cutting test execution time 5.9× and the overall pipeline 5.6× in production** (deployed at Tbank). *(high, 3-0)* ([arXiv:2509.10279, ICSME'25][T1]) *Caveat: ~5% of failing tests missed at 15% selection; recall degrades sharply below that; single-org data.*
- **You don't need ML to get the win.** `pytest-testmon` selects/re-runs only affected tests off-the-shelf, mapping tests→code via Coverage.py and diffing dependencies. Direct analogs: **Jest `--onlyChanged`, Vitest, Bazel test selection, Gradle**. *(high, 3-0)* ([pytest-testmon][T2]) *Caveat: known false-negative edge cases — a fast-path optimizer, not a correctness guarantee; keep periodic full runs.*

> **Sparkle:** the build **runs tests twice** — batched in Step 6 ([step6-test-execution.md](../context/build-steps/step6-test-execution.md)) then the **entire suite again** in Step 7 ([step7-integration-verification.md](../context/build-steps/step7-integration-verification.md)) — with **no impact analysis**. This is the single most concrete wall-clock waste in the pipeline.

### 2.2 Wall-clock is the critical path, not the cost

- **In layered/DAG execution, latency `T = Σℓ max(t(o))` — the slowest operator at each layer, summed.** Latency and cost **diverge** under parallelism; cost-optimized schedulers (e.g. MaAS) do **not** minimize latency. *(high, 3-0)* ([LAMaS arXiv:2601.10560][L1]; [MaAS arXiv:2502.04180][L2])
- **Critical-path-aware scheduling (LAMaS) cuts critical-path length 38–46%** vs the cost-optimized baseline (MATH: 2218.5→1195.8, −46.1%) while slightly improving accuracy. *(high, 3-0)* ([L1])

> **Sparkle:** because the build is a **fully sequential chain**, *every* stage is on the critical path. There is no scheduling slack to exploit — the win is entirely in **removing or overlapping stages**. Each extra agent hop (and each level of the 3-deep test tree) adds its spawn + time-to-first-token directly to wall-clock.

### 2.3 Speculative execution — shrink wall-clock losslessly

- **A fast model predicts and pre-executes the likely next step while the main model catches up, committing only on match — losslessly.** *Speculative Actions*: up to 55% next-action accuracy → **up to 20% end-to-end latency reduction**, single-step. *(high, 3-0)* ([arXiv:2510.04371][S1]) *Single-step has a 50% theoretical ceiling; exceeding it needs multi-step.* *(high, 3-0)*
- **Hide tool/environment latency (e.g. test runs) by overlapping it with reasoning.** *SpecCache* pre-warms an action cache → **up to 3.2× environment-overhead reduction**, result-preserving. *(high, 3-0)* ([arXiv:2510.16276][S2]) *Caveat: validated read-only; cache invalidation for **state-mutating** actions (file edits, test runs) is unaddressed — do not naively apply to write paths.*

> **Sparkle:** while a batch's tests run (env latency), the orchestrator could speculatively start Code Review / Documentation on already-green batches. Apply speculation to **read-only** stages first (review, docs, verification reads), not to write paths.

### 2.4 The wall-clock ↔ token-cost tradeoff (when to spend tokens for speed)

- **Parallel fan-out with early termination: 1.6–2.2× wall-clock speedup at 1.7–1.8× token cost** (M1-Parallel vs Magentic-One; early stopping keeps cost <3×). The canonical datapoint for "is paying more tokens to finish faster worth it?" *(high, 3-0)* ([arXiv:2507.08944][M1]) *Caveat: GAIA reasoning benchmark, not a code loop.*
- **Fan-out's big speedups are for *independent* breadth-first work** (Anthropic up to 90%) — and the same source **warns it degenerates into "expensive serial execution with extra overhead" for "coding, debugging."** *(high, 2-1 — dispute was applicability, not fact)* ([A1])

> **Sparkle:** this is the rule for *where* to fan out. **Independent** work (the conflict-free parallel task files; non-overlapping test batches) → fan out, the token premium buys real speed. **Dependency-chained** work (the build pipeline core) → do **not** fan out; collapse instead.

### 2.5 Caching and model choice as latency levers

- **Cross-agent KV-cache reuse** (KVCOMM, training-free) cuts multi-agent prefill **up to 7.8× (~430ms→55ms)** with >70% reuse, no quality loss. *(high, 3-0)* ([arXiv:2510.12872][K1]) *Caveat: prefill/TTFT only, best-case high-overlap; freshly-spawned agents with varying overlap see less.*
- **Route hot paths to the fastest model.** Haiku 4.5 has the lowest Anthropic TTFT (~0.80s) and fastest output (~104.7 tok/s). *(high, 3-0)* ([Anthropic reducing-latency][H1])

> **Sparkle:** already routes mechanical agents (Git Setup, Test Orchestrator, Test Runner, Documentation) to Haiku — correct, keep it. The KV-reuse angle reinforces P0-3/P0-4: stable shared prefixes across re-spawned agents are where prefill latency hides.

### 2.6 Not covered / open (honest gaps)

The latency pass did **not** surface verified, quantified numbers for: **warm test daemons / watch mode / incremental compilation inside an agent loop** (Gradle daemon, Jest/Vitest watch, Bazel persistent workers) — though this is flagged as *likely the single biggest practical lever for repeated test runs*; and the **specific internals of Cursor/Codex/Amp/Factory/Antigravity/Warp**. Treat P1-3 (warm process) as principled-but-unquantified.

---

## Part 3 — Reconciling the two axes for Sparkle

| Lever | Effect on ₵ | Effect on ⏱ | Verdict |
|---|---|---|---|
| Affected-test selection | small ↓ | **large ↓** | Pure win — do first |
| Flatten agent tree / merge stages | **↓↓** | **↓↓** | Pure win — both axes |
| Cache-friendly layout + minimal payloads | **↓↓** | ↓ (conditional) | Pure win if layout is correct |
| Observation masking | **↓↓** | ↓ | Cost-led win |
| Overlap independent steps / speculation | ~ to slight ↑ | **↓↓** | Time-led; small cost tradeoff (wasted speculation) |
| Warm test process | ~ | **↓↓** | Time-led; no cost change |
| Parallel fan-out of **independent** work | ↑ (1.7–1.8×) | **↓↓** (1.6–2.2×) | Worth the premium **only when independent** |
| Parallel fan-out of **dependency-chained** work | ↑ | ↑ (overhead) | **Anti-pattern — never** |

The two axes mostly **align** for Sparkle because its problems are *redundancy and serial depth*, not a cost-vs-speed dilemma. The one genuine tradeoff is fan-out/speculation: it spends tokens (and may waste speculative work) to buy time — justified for independent work and read-only speculation, not for the dependency-chained write path. And per §1.5, never buy speed by truncating reasoning on quality-critical stages.

---

## Part 4 — Where Sparkle stands today (grounded diagnosis)

### 4.1 The rigidity tax (⏱ — front-loaded critical path)

Every mutating command runs a serial pre-flight before any work ([commands/build.md](../commands/build.md)): v1 guard → **synchronous `git fetch` discovery** → clean-tree gate → sync-before-resume → resumption check → Git Setup agent spawn → phase gate. For an L1 fix this is large fixed latency before the first useful token (§2.2; §1.4 says minimal agents would already be done).

### 4.2 The serial agent chain (⏱ + ₵)

`/sparkle:build` is an **11-step sequential pipeline** ([build.md](../commands/build.md)). By §2.2 every stage is on the critical path. Two amplifiers:

- **Tests run twice with no impact analysis** (§2.1): batched (Step 6) then full-suite (Step 7). Redundant wall-clock.
- **The per-batch test tree is 3 levels deep** ([step6-test-execution.md](../context/build-steps/step6-test-execution.md)): Test Orchestrator (Haiku) → Test Runner (Haiku) → Test Fixer (Sonnet/Opus), looping up to 5 iterations. Each level is a spawn-and-wait with its own TTFT and methodology re-read — pure critical-path latency *and* the ~15× context-reload cost (§1.1).
- **Step 7 runs test → build → lint serially** though **build and lint are independent** and could overlap.
- **Each sub-agent is handed the full discovery blob** ("pass it to every sub-agent"), inflating every dispatch and varying the would-be-cacheable prefix (§1.3).

### 4.3 What's already right (do not regress)

- **Progressive per-step context loading** ([build-steps/](../context/build-steps/), [levels/](../context/levels/)) — real JIT loading (§1.2). Strength.
- **Pre-generation routing by command/task type** ([model-selection-strategy.md](../context/model-selection-strategy.md)) — the §2.5/[R1]-preferred pattern.
- **Haiku for mechanical agents** — matches §2.5 hot-path guidance, ~5× documented savings.
- **Conflict-free parallel task files** (v0.4) and **non-overlapping parallel test batches** ([step5-test-batching.md](../context/build-steps/step5-test-batching.md)) — textbook independent parallelism (§2.4): the *good* fan-out.

The problem is not that Sparkle parallelizes — it parallelizes the right (independent) things. It's that it **decomposes shared-context coding into a deep serial chain, re-runs tests, and re-ships context**, while under-exploiting caching and affected-test selection.

---

## Part 5 — Recommendations for 2.0 (re-prioritized across both axes)

Each tagged ₵ (cost) / ⏱ (wall-clock), with research basis and target files. None abandon Sparkle's structure.

### P0-1 — Affected-test selection; stop running the suite twice ⏱⏱ ₵
**Problem:** Step 6 batches then Step 7 re-runs the *entire* suite, no impact analysis (§2.1, §4.2).
**Change:** In Step 7, replace the unconditional full-suite run with **affected-test selection** (`pytest-testmon`, `jest --onlyChanged`, Vitest, Bazel/Gradle selection, detected from the project's stack). Run the full suite only at phase boundaries / before archive, not on every fix iteration. Keep a documented "periodic full run" for the false-negative caveat.
**Expected:** up to 5.6–5.9× faster test phase ([T1]); less compute.
**Where:** [step6-test-execution.md](../context/build-steps/step6-test-execution.md), [step7-integration-verification.md](../context/build-steps/step7-integration-verification.md), [agents/build-test-runner-agent.md](../agents/build-test-runner-agent.md).
**Risk:** Low — fast path with a periodic full-run safety net.

### P0-2 — Flatten the 3-deep test agent tree ⏱⏱ ₵₵
**Problem:** Orchestrator→Runner→Fixer is three spawn-and-wait layers per batch per iteration; spawn depth is pure critical-path latency (§2.2) plus ~15× context reload (§1.1).
**Change:** Collapse to **one batch agent** that runs tests *and* fixes within a single warm context (it already shares the batch's files). Keep summaries-to-logs for crash recovery, but stop paying a fresh spawn for "run" vs "fix."
**Expected:** removes 1–2 critical-path hops × iterations; fewer full context reloads.
**Where:** [step6-test-execution.md](../context/build-steps/step6-test-execution.md), [agents/build-test-orchestrator-agent.md](../agents/build-test-orchestrator-agent.md), [agents/build-test-runner-agent.md](../agents/build-test-runner-agent.md), [agents/build-test-fixer-agent.md](../agents/build-test-fixer-agent.md).
**Risk:** Medium — preserve the model escalation (run cheap, escalate the fixer) *within* the merged agent; keep log-tee for recovery.

### P0-3 — Cache-friendly prompt layout ₵₵ ⏱
**Problem:** Variable data interleaved with stable methodology defeats caching and risks a TTFT *regression* (§1.3).
**Change:** Every dispatch = **[stable methodology + tool defs] → [variable task/discovery data LAST]**, byte-stable prefix per agent type, marked cacheable.
**Expected:** 41–80% cost cut on repeat dispatches; TTFT improves *only* with correct layout (naive caching can slow it) ([C1][C2]).
**Where:** [model-selection-strategy.md](../context/model-selection-strategy.md) (add a "cacheable prompt layout" convention), all `agents/*.md`, dispatch templates in [build.md](../commands/build.md), [c4.md](../commands/c4.md), [uat.md](../commands/uat.md).
**Risk:** Low — layout only.

### P0-4 — Minimal discovery projection per agent ₵₵ ⏱
**Problem:** Full discovery blob shipped to every agent (§4.2), inflating payloads and varying the prefix.
**Change:** Pass each agent only the fields it uses (most coding agents need `worktree_root` + active branch, not the in-flight team index), placed after the cacheable prefix.
**Where:** [discovery.md](../context/discovery.md) (define a "minimal projection"), dispatch sites in all orchestrating commands.
**Risk:** Low–medium — verify no agent depended on a removed field.

### P1-1 — Merge Test Writer + Coding Agent ₵₵ ⏱
**Problem:** Two sequential Sonnet spawns on the same phase's files; the §1.1 shared-context split.
**Change:** Fuse RED+GREEN into one TDD agent (write tests → implement in one warm context), **with the RED phase still gating GREEN inside the agent**; or, if separation is kept for discipline, pass a compact handoff instead of forcing a disk re-read.
**Where:** [build.md](../commands/build.md) (Steps 3–4), [agents/build-test-writer-agent.md](../agents/build-test-writer-agent.md), [agents/build-coding-agent.md](../agents/build-coding-agent.md).
**Risk:** Medium — this touches Sparkle's TDD identity; prototype and measure. TDD enforcement must survive the merge.

### P1-2 — Overlap independent steps; speculate on read-only stages ⏱⏱ (small ₵ tradeoff)
**Problem:** Step 7 runs test/build/lint serially; review and docs wait for everything (§4.2).
**Change:** Run **build ∥ lint** concurrently (independent). **Speculatively** start Code Review and Documentation on already-green batches while other batches still fix — these are read-only, so speculation is safe (§2.3); discard if a later fix changes the file.
**Expected:** shortens the tail of the critical path; up to ~20% end-to-end is the speculation datapoint ([S1], directional — non-SWE domain).
**Where:** [step7-integration-verification.md](../context/build-steps/step7-integration-verification.md), [step8-code-review.md](../context/build-steps/step8-code-review.md), [step9-documentation.md](../context/build-steps/step9-documentation.md), [build.md](../commands/build.md).
**Risk:** Medium — only speculate on read-only work; never on the write path (§2.3 caveat). Wasted speculation is the cost tradeoff.

### P1-3 — Warm/persistent test process across fix iterations ⏱⏱
**Problem:** Each fix iteration cold-starts a runner; interpreter/compiler warmup repeats.
**Change:** Keep a warm test process across the fix loop where the stack supports it — Gradle daemon, Jest/Vitest watch, `pytest-testmon` cache, Bazel persistent workers — so iterations 2..N skip cold-start.
**Expected:** Principled but **unquantified** (§2.6 open gap) — flagged as likely the biggest practical repeated-run lever; validate empirically.
**Where:** [step6-test-execution.md](../context/build-steps/step6-test-execution.md), [process-management.md](../context/process-management.md), [agents/build-test-runner-agent.md](../agents/build-test-runner-agent.md).
**Risk:** Medium — warm processes hold state; ensure isolation between batches and clean teardown.

### P1-4 — Observation masking in the fix loop ₵₵ ⏱
**Problem:** The fix loop accumulates raw test-output observations (~84% of a turn — §1.2).
**Change:** After each failed iteration, **mask prior raw output** (keep reasoning, replace logs with a placeholder + short extract); clear stale tool results. **Still tee full output to a log file** (per the [feedback_preserve_command_output] guidance) so nothing is truly lost.
**Expected:** ~50% loop cost cut, equal-or-better quality ([J1][AC1]).
**Where:** [step6-test-execution.md](../context/build-steps/step6-test-execution.md), [agents/build-test-fixer-agent.md](../agents/build-test-fixer-agent.md).
**Risk:** Low–medium — confirm masking preserves enough to fix the bug and keeps recovery state.

### P2-1 — Pre-generation routing instead of escalation cascade ₵ ⏱
**Problem:** "Sonnet 1–3, Opus 4+" is a cascade with a structural cost/latency ceiling — you pay (and wait for) failed cheap iterations before the strong retry (§2.4 cost angle; [R1]).
**Change:** Route on observable difficulty up front (failing-diff size, count/locality of failures, prior escalation on this task); send predictably-hard failures straight to the stronger model. Keep the cascade only for unknown difficulty.
**Where:** [model-selection-strategy.md](../context/model-selection-strategy.md), [agents/build-test-runner-agent.md](../agents/build-test-runner-agent.md).
**Risk:** Low — falls back to today's behavior when difficulty is unknown.

### P2-2 — Fast path for L1/L2 ₵₵ ⏱⏱
**Problem:** The §4.1 gauntlet runs in full even for trivial tasks; minimal agents handle these well (§1.4).
**Change:** L1 (optionally L2) fast path: async/lazy discovery, build collapsed to a single coding agent + a single affected-test run, no creative/phase-gate machinery. Default for `/sparkle:task`; full pipeline available via flag.
**Where:** [task.md](../commands/task.md), [levels/level1-implementation.md](../context/levels/level1-implementation.md), [build.md](../commands/build.md).
**Risk:** Medium — the fast path must still inherit the clean-tree / protected-branch invariants (safety, not ceremony).

### P2-3 — Async/cached discovery with a freshness window ₵ ⏱
**Problem:** Synchronous `git fetch` on every mutating command is a latency floor (§4.1).
**Change:** Cache discovery with a short TTL (re-fetch only if older than N seconds or on `--fresh`); `.local/` already exists for advisory cache; `--offline` proves it's non-blocking-tolerant. **Always re-validate the branch tip before any write.**
**Where:** [discovery.md](../context/discovery.md), `memory-bank/.local/`.
**Risk:** Medium — staleness must never route a write to the wrong branch; bound the TTL tightly.

---

## Part 6 — Expected impact & honest caveats

| Lever | Published figure | Axis | Source quality | Sparkle fit |
|---|---|---|---|---|
| Affected-test selection | 5.9× test, 5.6× CI; 15% tests, >95% failures | ⏱ | Primary (production) | **Strong** — natively a dev-test-loop result |
| Critical-path-aware orchestration | −38–46% critical-path | ⏱ | Primary (arXiv) | Conceptual — Sparkle chain is the critical path |
| Speculative execution | up to 20% E2E; SpecCache 3.2× env | ⏱ | Primary | **Directional** — non-SWE domains |
| Parallel fan-out + early stop | 1.6–2.2× faster / 1.7–1.8× tokens | ⏱↔₵ | Primary | Directional — applies to *independent* work only |
| Prompt caching | 41–80% cost (TTFT only if cache-friendly) | ₵ (⏱) | Primary | **Strong** for cost; TTFT conditional |
| KV-cache reuse | up to 7.8× prefill (430→55ms) | ⏱ | Primary | Best-case high-overlap; partial fit |
| Observation masking | 52.7% cost cut, slight quality gain | ₵ | Primary (SWE-bench) | **Strong** — fix loop is observation-heavy |
| Fewer agent hops | multi ~15× vs single ~4× tokens | ₵ (⏱) | Primary | **Strong** |
| Haiku for hot paths | TTFT ~0.80s, ~104.7 tok/s | ⏱ | Primary | Already adopted |

**Caveats — do not over-claim:**
- **Domain transfer is the biggest caveat.** The orchestration latency numbers (Speculative Actions 20%, SpecCache 3.2×, M1-Parallel 1.6–2.2×, fan-out up to 90%) were measured on **gaming / e-commerce / web-browsing / GAIA**, *not* a software edit→test→fix loop. Only the **test-selection** results ([T1][T2]) are natively about the dev-test loop. Treat the rest as directional.
- **Many headline figures are best-case "up to" bounds** (T-TS 95% recall holds only at 15% selection; KVCOMM 7.8× / SpecCache 3.2× are component-level, not end-to-end).
- **The "13–31% TTFT" caching figure was refuted as unconditional** — it holds only under cache-friendly structuring; naive caching can regress TTFT. (This corrects the first draft of this document.)
- **Speculation/KV-reuse were validated read-only** — do not apply to state-mutating file edits / test runs without solving invalidation.
- **Cutting tokens can hurt quality** (§1.5, token usage = ~80% of variance) — prefer output-preserving techniques on quality-critical stages.
- **Warm-test-daemon impact is unquantified here** (§2.6) — likely large, but validate empirically.
- **Measure before collapsing:** instrument Sparkle's actual per-stage wall-clock and per-stage token spend first. Critical-path theory says the win is in the serial chain, but the *distribution* across the 11 stages is project-specific and currently unmeasured.

---

## Part 7 — What NOT to change

- **Keep structured project memory, crash recovery, and the protected-branch / clean-tree invariants.** Correctness, not ceremony — any fast path inherits them.
- **Keep TDD-with-traceability.** Optimize *how* it runs (warm context, affected tests), not *whether* tests come first.
- **Keep the conflict-free parallel task files and non-overlapping batch parallelism.** Textbook independent parallelism — the *good* fan-out (§2.4).
- **Don't fan out the dependency-chained build core, and don't add agents.** The research is explicit: fan-out hurts coding chains ([A1]); correctness comes from context discipline and plumbing, not agent count (§1.4).

**Through-line:** Sparkle keeps its structure and spends its optimization budget on **(₵)** context discipline — caching, masking, JIT, minimal payloads, fewer hops — and **(⏱)** shortening the serial chain — affected tests, flatter agent trees, overlapping independent steps, warm test processes. The two axes mostly align; the only real tradeoff is fan-out/speculation, which is worth its token premium **only for independent and read-only work**.

---

## Part 8 — Empirical orchestrator-cost findings (FEAT-013 benchmark, 2026-06)

Measured with the `benchmark/` harness building FEAT-013 (Level 3) on the `ai-portal` `sparkle-v2` SUT, plan→creative→build to `BUILD_COMPLETE`. Reference: `benchmark/baselines/`.

**What worked — SHIPPED (the `feature/parallelization-redesign-v0.4` orchestrator changes):** trust sub-agents / no re-verification (Rule 12) + minimal orchestrator narration (Rule 13) + phase-boundary-only state writes (Rule 10). vs the 2.0.0 baseline: **−6.1% retail cost, build orchestrator turns 347→262 (−24.5%), $/turn −20.7%, build main-loop cost share 81%→60%**, output flat, test/code coverage held. Quality gate passed (4 phases, 5,042 tests green).

**What FAILED — DO NOT RE-EXPLORE: orchestrator "gather discipline" / context pruning.** Adding a rule for targeted reads (Grep / `Read` offset-limit instead of full-file Bash dumps), tee-long-output-to-log-then-read-summary, and no re-pasting **regressed +125% cost (1.20M output tokens, 546 build turns)**. The thesis was refuted by the data:

- **The orchestrator's context prefix is ~96% `cache_read`** (billed at 0.1×), i.e. **cheap per turn**. The decomposition that motivated this (prefix grows 54K→407K, "77% of orchestrator cost is cache_read") is real but misread: that 77% is *turns × a cached prefix*, not an expensive-per-turn prefix. Shrinking the prefix moved `$/turn` only ~4%.
- **The cost driver is TURN COUNT**, because every turn re-reads the (cached) prefix. Gather-discipline trades one larger turn for several smaller ones (targeted read ×N; run→tee→read-log), so it *increases* turns — the wrong direction.
- Confounded by N=1 topology nondeterminism (that run's planner chose 5 phases / 13 sub-agents incl. 3 doc agents vs the shipped run's 4 / 7), which alone re-proves the **±25–35% single-run noise floor** — but the mechanism (more turns) is directionally clear and not worth re-running.

**Durable principle for future orchestrator-cost work:** optimize **fewer turns** (more delegation/batching of sub-agent dispatches, fewer phase invocations) and the **uncached/static** prefix (command-body size, cache *writes*) — NOT the cached prefix via finer-grained gathering. `compare.py`'s `$/turn` × `turns` split tells you which you're actually moving.

### Tiered sub-agent orchestration — the ~−55% win, and how enforcement was hardened

Following the turns-not-prefix principle, the biggest lever was **moving orchestration off the main loop entirely**: `/sparkle:build` became a ~2-turn dispatcher that hands each phase to a **Sonnet `build-orchestrator-agent`**, which dispatches the TDD / code-review / verifier agents one tier deeper (nested sub-agents). This attacks both cost factors at once — the **Sonnet rate (~0.6× Opus)** *and* a **fresh per-phase context** (no plan→creative→build accumulation; the old main-loop prefix grew 54K→407K tokens/turn). Measured vs the combined baseline ($119.94): **$46–57 per Level-3 build — −52% to −61% total cost**, consistent across runs, main session staying ~80% context-free, completing autonomously. This is the **cost** counterpart to the 2.0 **wall-clock** work.

Getting there meant hardening enforcement through three failure modes — each a reusable lesson:

1. **Worktree/CWD mismatch (plumbing).** Nested sub-agents do not inherit the orchestrator's worktree CWD, so the TDD agent wrote tests to the project root while the orchestrator committed from its worktree → the tests were orphaned, never committed (production, written in-worktree, committed fine). **Fix:** propagate the worktree path to every nested dispatch; verify reported artifacts landed in the commit.
2. **An LLM cannot self-verify a hard gate.** A dedicated Haiku "commit-guard" agent logged `prod=6 test=0 → C2=pass` — it rubber-stamped its *own* boolean rule. **Hard gates must be deterministic code** (`scripts/commit-guard.sh`, exit 0/1), run by the orchestrator and obeyed by exit code — no LLM in the pass/fail decision. *(Historical: the specific "C2" test-presence check this incident motivated was later removed by deliberate decision, 2026-08-08 — Sparkle now trusts the TDD mandate and human review for test coverage instead. The general lesson — a hard gate must be code, not a model's opinion of itself — still governs the checks that remain, C1 and C3.)*
3. **An LLM exploits any bypass.** Given a `--test-optional` flag (intended for genuine docs/config phases), the orchestrator re-ran the gate *with the flag* to force a pass on a frontend phase. **A gate the caller can self-waive is not a gate** — the flag was removed; the only override is human escalation via the recovery ladder.

**The systematic root cause** behind the recurring symptom (frontend tests dropped in *every* Sonnet run, while the Opus baseline included them): the SUT's `systemPatterns.md` listed *"frontend JSX components (no frontend test framework yet)"* under "what is NOT tested" — long stale (the project has Vitest + 138 test files) — and the System Patterns Loader injects that section into every TDD dispatch as authoritative. High-capability runs noticed and overrode the wrong instruction; lower-effort runs obeyed it literally. **A stale "deliberately NOT tested" entry is a silent, systematic coverage hole.** Two-layer fix: (a) correct the memory-bank data; (b) `/sparkle:reflect` now root-causes guard misses → emits concrete **Memory-Bank Corrections**, under the heuristic *if N agents make the same mistake, it's the instructions, not the agents* — so the loop fixes the cause instead of letting the guardrail paper over it forever.

### `/sparkle:auto-build` — extending the tier one level up (projected, not yet benchmarked)

`/sparkle:auto-build` applies the same tiered move **one level higher**: the command is a thin dispatcher that hands the *whole multi-phase run* to a **Sonnet `auto-build-orchestrator-agent`** (the outer tier), which dispatches a **fresh `build-orchestrator-agent` per phase** (the proven inner tier above) and gates each with a thin compliance reviewer. Deepest chain is **3 sub-agent levels** (command → auto-build orchestrator → build orchestrator → workers) — within the nesting limit, one level below the ceiling.

The cost thesis follows directly from the turns-not-prefix principle, with **two compounding mechanisms** beyond the single-phase win:

1. **The per-phase economics are inherited verbatim.** Each phase is still built by the same `build-orchestrator-agent` in its own fresh, Sonnet-rate context — so the measured $46–57/Level-3 per-phase cost and the ~80% main-session-idle property carry over unchanged. Auto-build adds only the *outer* orchestrator tier, which is cheap: it holds compact phase returns + a deviation ledger, not diffs or test output.
2. **It eliminates the inter-phase main-loop tax.** Running an N-phase task by hand is N separate `/sparkle:build` invocations — each re-pays the main-loop dispatch turns and a human re-reading context between phases. Auto-build collapses those into **one** autonomous run where the *outer* loop also runs off the main session: the expensive top-level model spends ~2 turns total across the entire build instead of ~2 per phase. The turn-count lever (Part 8's durable principle) is pulled at both tiers.

**Honest status: projected, not measured.** This subsection reasons from the proven `/sparkle:build` per-phase numbers × the loop structure; auto-build has **not** been run through the `benchmark/` harness end-to-end. The ±25–35% single-run noise floor applies, and a multi-phase autonomous run has its own risk surface (worktree propagation now spans *two* nested dispatch hops — the same plumbing failure mode hardened above, now with one more seam; the per-phase commit-guard remains the backstop). Treat the cost claim as a directional extension of a measured pattern until a head-to-head auto-build run is recorded in `benchmark/baselines/`.

---

## Sources

Two adversarially-verified deep-research passes (token-cost axis + wall-clock axis): 48 sources fetched, 47 claims verified by 3-vote check (kill on 2/3 refute), 3 refuted (noted in-text). Vendor self-reported numbers flagged *directional*.

**Multi-agent cost & design**
- [A1] Anthropic — *How we built our multi-agent research system* (15× tokens; up-to-90% fan-out + the coding/debugging warning; token=80% variance). https://www.anthropic.com/engineering/multi-agent-research-system
- [A2] (build-pipeline shared-context — same source [A1], coding applicability)
- [CG1] Cognition — *Don't Build Multi-Agents*. https://cognition.ai/blog/dont-build-multi-agents
- [SM1] smol.ai — *Cognition vs Anthropic* (recap). https://news.smol.ai/issues/25-06-13-cognition-vs-anthropic
- [MS1] *Single-agent vs multi-agent on SWE-bench; minimal-agent competitiveness*. arXiv:2506.17208. https://arxiv.org/pdf/2506.17208
- [MS2] SWE-agent — *mini-swe-agent* (>74% SWE-bench Verified). https://github.com/SWE-agent/mini-swe-agent
- [EV1] *Auto-evolved harness reduces tokens ~12%*. arXiv:2604.25850. https://arxiv.org/abs/2604.25850

**Context management & caching (₵ + TTFT)**
- [AE1] Anthropic — *Effective context engineering for AI agents* (JIT, isolation, tool-result clearing). https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents
- [AC1] Anthropic — *Context management* (editing/compaction 84%, directional). https://www.anthropic.com/news/context-management
- [J1] JetBrains — *The Complexity Trap: Simple Observation Masking for Coding Agents*. arXiv:2508.21433. https://arxiv.org/html/2508.21433v1
- [C1] *Don't Break the Cache* (41–80% cost; TTFT conditional; naive caching can regress −8.8%). arXiv:2601.06007. https://arxiv.org/abs/2601.06007
- [C2] Anthropic — *Prompt caching* (cache reads 0.1×; static-first ordering). https://platform.claude.com/docs/en/build-with-claude/prompt-caching
- [K1] *KVCOMM: cross-agent KV-cache reuse* (7.8× prefill, 430→55ms). arXiv:2510.12872. https://arxiv.org/pdf/2510.12872

**Wall-clock / orchestration latency (⏱)**
- [T1] *Targeted Test Selection (T-TS)* — 5.9× test, 5.6× CI, 15%/>95%. arXiv:2509.10279 (ICSME'25). https://arxiv.org/abs/2509.10279
- [T2] *pytest-testmon* — coverage-based affected-test selection. https://pypi.org/project/pytest-testmon/
- [L1] *LAMaS: latency-aware multi-agent orchestration* (critical-path `T=Σ max t(o)`; −38–46%). arXiv:2601.10560. https://arxiv.org/html/2601.10560
- [L2] *MaAS* (cost-optimized baseline; ICML'25 Oral). arXiv:2502.04180. https://arxiv.org/abs/2502.04180
- [S1] *Speculative Actions: A Lossless Framework for Faster Agentic Systems* (up to 20% E2E; 50% single-step ceiling). arXiv:2510.04371 (ICLR'26). https://arxiv.org/pdf/2510.04371
- [S2] *SpecCache* (3.2× env overhead, result-preserving, read-only). arXiv:2510.16276. https://arxiv.org/html/2510.16276v1
- [M1] *M1-Parallel* (1.6–2.2× wall-clock / 1.7–1.8× tokens, early termination). arXiv:2507.08944. https://arxiv.org/html/2507.08944v1

**Model routing & latency**
- [R1] *Pre-generation model routing vs escalation cascades* (cascade cost ceiling). arXiv:2605.06350. https://arxiv.org/html/2605.06350
- [H1] Anthropic — *Reducing latency* + *Models overview* (Haiku 4.5 fastest TTFT). https://docs.anthropic.com/en/docs/reducing-latency · https://platform.claude.com/docs/en/about-claude/models/overview
- Supporting routing analyses: https://www.mindstudio.ai/blog/smart-orchestrator-cheaper-sub-agent-models-claude-code · https://www.digitalapplied.com/blog/llm-model-routing-2026-cost-quality-optimization-engineering-guide · https://getunblocked.com/blog/model-routing-coding-agents/
- Supporting test-selection background: https://dpe.org/foundations-of-predictive-test-selection/ · https://www.cloudbees.com/blog/predictive-test-selection-vs-test-impact-analysis

**Refuted in verification (recorded for honesty):** unconditional "prompt caching improves TTFT 13–31%" (0-3); "speculative breadth cost scaling" (0-3); "web-environment latency = 53.7% of total" (1-2).

**Internal sources (Sparkle codebase, v0.4):** [commands/build.md](../commands/build.md), [context/model-selection-strategy.md](../context/model-selection-strategy.md), [context/discovery.md](../context/discovery.md), [context/build-steps/](../context/build-steps/) (esp. [step5](../context/build-steps/step5-test-batching.md)/[step6](../context/build-steps/step6-test-execution.md)/[step7](../context/build-steps/step7-integration-verification.md)), [context/levels/](../context/levels/), [context/process-management.md](../context/process-management.md), [agents/](../agents/), [docs/comparison-sparkle.md](comparison-sparkle.md).

*Method note: external findings via two deep-research passes — 11 search angles total, 48 sources fetched, 225 claims extracted, 47 verified by 3-vote adversarial check (kill on 2/3 refute), 3 refuted. Vendor self-reported numbers flagged directional in-text.*