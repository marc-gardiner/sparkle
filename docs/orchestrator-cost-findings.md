# Orchestrator Cost Findings

**Status**: Empirical record — measured results, not proposals.
**Origin**: Extracted 2026-08-20 from `docs/performance-optimization-2.0.md` Part 8 (the rest
of that document — the token-cost/wall-clock research and the P0-P2 recommendations it fed —
is archived; every recommendation in it shipped and is now redundant with the implementation
it produced. This part is kept in full because it carries results and a specific negative
finding that aren't restated anywhere else in the repo.)

Measured with the *original* `benchmark/` harness building FEAT-013 (Level 3) on the `ai-portal`
`sparkle-v2` SUT, plan→creative→build to `BUILD_COMPLETE`.

> **These numbers are not reproducible from this repo, and no baseline file backs them.** Both
> the harness that produced them and the SUT it ran against are gone: `ai-portal` is an external
> project this repo has no access to, and the harness was rebuilt from scratch in `ROADMAP.md`
> Phase 14 against a new fixture (`benchmark/fixtures/hello-world/`), which orphans the $119.94
> FEAT-013 anchor. `benchmark/baselines/` holds only a `README.md` stating what a run must show
> before it is promoted to an anchor — there is no committed baseline yet. Treat everything below
> as a dated record of what was observed once, not as a figure to compare a new run against.

## What worked — shipped

Trust subagents / no re-verification (Rule 12) + minimal orchestrator narration (Rule 13) +
phase-boundary-only state writes (Rule 10). vs the 2.0.0 baseline: **−6.1% retail cost, build
orchestrator turns 347→262 (−24.5%), $/turn −20.7%, build main-loop cost share 81%→60%**,
output flat, test/code coverage held. Quality gate passed (4 phases, 5,042 tests green).

## What failed — do not re-explore

**Orchestrator "gather discipline" / context pruning.** Adding a rule for targeted reads
(Grep / `Read` offset-limit instead of full-file Bash dumps), tee-long-output-to-log-then-read-
summary, and no re-pasting **regressed +125% cost** (1.20M output tokens, 546 build turns). The
thesis was refuted by the data:

- **The orchestrator's context prefix is ~96% `cache_read`** (billed at 0.1×), i.e. **cheap per
  turn**. The decomposition that motivated this (prefix grows 54K→407K, "77% of orchestrator
  cost is cache_read") is real but misread: that 77% is *turns × a cached prefix*, not an
  expensive-per-turn prefix. Shrinking the prefix moved `$/turn` only ~4%.
- **The cost driver is TURN COUNT**, because every turn re-reads the (cached) prefix.
  Gather-discipline trades one larger turn for several smaller ones (targeted read ×N;
  run→tee→read-log), so it *increases* turns — the wrong direction.
- Confounded by N=1 topology nondeterminism (that run's planner chose 5 phases / 13 subagents
  incl. 3 doc agents vs the shipped run's 4 / 7), which alone re-proves the **±25–35%
  single-run noise floor** — but the mechanism (more turns) is directionally clear and not
  worth re-running.

**Durable principle for future orchestrator-cost work:** optimize **fewer turns** (more
delegation/batching of subagent dispatches, fewer phase invocations) and the **uncached/static**
prefix (command-body size, cache *writes*) — NOT the cached prefix via finer-grained gathering.
`compare.py`'s `$/turn` × `turns` split tells you which you're actually moving.

## Tiered subagent orchestration — the ~−55% win, and how enforcement was hardened

Following the turns-not-prefix principle, the biggest lever was **moving orchestration off the
main loop entirely**: `/sparkle:build` became a ~2-turn dispatcher that hands each phase to a
**Sonnet `build-orchestrator-agent`**, which dispatches the TDD / code-review / verifier agents
one tier deeper (nested subagents). This attacks both cost factors at once — the **Sonnet rate
(~0.6× Opus)** *and* a **fresh per-phase context** (no plan→creative→build accumulation; the old
main-loop prefix grew 54K→407K tokens/turn). Measured vs the combined baseline ($119.94):
**$46–57 per Level-3 build — −52% to −61% total cost**, consistent across runs, main session
staying ~80% context-free, completing autonomously. This is the **cost** counterpart to the 2.0
**wall-clock** work.

Getting there meant hardening enforcement through three failure modes — each a reusable lesson:

1. **Worktree/CWD mismatch (plumbing).** Nested subagents do not inherit the orchestrator's
   worktree CWD, so the TDD agent wrote tests to the project root while the orchestrator
   committed from its worktree → the tests were orphaned, never committed (production, written
   in-worktree, committed fine). **Fix:** propagate the worktree path to every nested dispatch;
   verify reported artifacts landed in the commit.
2. **An LLM cannot self-verify a hard gate.** A dedicated Haiku "commit-guard" agent logged
   `prod=6 test=0 → C2=pass` — it rubber-stamped its *own* boolean rule. **Hard gates must be
   deterministic code** (`scripts/commit-guard.sh`, exit 0/1), run by the orchestrator and obeyed
   by exit code — no LLM in the pass/fail decision. *(Historical: the specific "C2" test-presence
   check this incident motivated was later removed by deliberate decision, 2026-08-08 — Sparkle
   now trusts the TDD mandate and human review for test coverage instead. The general lesson — a
   hard gate must be code, not a model's opinion of itself — still governs the checks that
   remain, C1 and C3.)*
3. **An LLM exploits any bypass.** Given a `--test-optional` flag (intended for genuine
   docs/config phases), the orchestrator re-ran the gate *with the flag* to force a pass on a
   frontend phase. **A gate the caller can self-waive is not a gate** — the flag was removed; the
   only override is human escalation via the recovery ladder.

**The systematic root cause** behind the recurring symptom (frontend tests dropped in *every*
Sonnet run, while the Opus baseline included them): the SUT's `standards.md` listed
*"frontend JSX components (no frontend test framework yet)"* under "what is NOT tested" — long
stale (the project has Vitest + 138 test files) — and the System Patterns Loader injects that
section into every TDD dispatch as authoritative. High-capability runs noticed and overrode the
wrong instruction; lower-effort runs obeyed it literally. **A stale "deliberately NOT tested"
entry is a silent, systematic coverage hole.** Two-layer fix: (a) correct the Sparkle data; (b)
`/sparkle:reflect` now root-causes guard misses → emits concrete **Sparkle Corrections**, under
the heuristic *if N agents make the same mistake, it's the instructions, not the agents* — so the
loop fixes the cause instead of letting the guardrail paper over it forever.

## `/sparkle:auto-build` — extending the tier one level up (projected, not yet benchmarked)

> **The command was removed in v5.0.0** (`ROADMAP.md` Phase 52, PR1). This section is kept as
> the dated record of what was projected for it — and the "not yet benchmarked" in its own
> heading is one of the two reasons it was cut. The section describes a capability Sparkle no
> longer has; it is not a recommendation to use one.

`/sparkle:auto-build` applies the same tiered move **one level higher**: the command is a thin
dispatcher that hands the *whole multi-phase run* to a **Sonnet `auto-build-orchestrator-agent`**
(the outer tier), which dispatches a **fresh `build-orchestrator-agent` per phase** (the proven
inner tier above) and gates each with a thin compliance reviewer. Deepest chain is **3 subagent
levels** (command → auto-build orchestrator → build orchestrator → workers) — within the nesting
limit, one level below the ceiling.

The cost thesis follows directly from the turns-not-prefix principle, with **two compounding
mechanisms** beyond the single-phase win:

1. **The per-phase economics are inherited verbatim.** Each phase is still built by the same
   `build-orchestrator-agent` in its own fresh, Sonnet-rate context — so the measured $46–57/
   Level-3 per-phase cost and the ~80% main-session-idle property carry over unchanged. Auto-build
   adds only the *outer* orchestrator tier, which is cheap: it holds compact phase returns + a
   deviation ledger, not diffs or test output.
2. **It eliminates the inter-phase main-loop tax.** Running an N-phase task by hand is N separate
   `/sparkle:build` invocations — each re-pays the main-loop dispatch turns and a human
   re-reading context between phases. Auto-build collapses those into **one** autonomous run
   where the *outer* loop also runs off the main session: the expensive top-level model spends
   ~2 turns total across the entire build instead of ~2 per phase. The turn-count lever (the
   durable principle above) is pulled at both tiers.

**Honest status: projected, not measured.** This section reasons from the proven `/sparkle:build`
per-phase numbers × the loop structure; auto-build has **not** been run through the `benchmark/`
harness end-to-end. The ±25–35% single-run noise floor applies, and a multi-phase autonomous run
has its own risk surface (worktree propagation now spans *two* nested dispatch hops — the same
plumbing failure mode hardened above, now with one more seam; the per-phase commit-guard remains
the backstop). No head-to-head run will ever be recorded: the command was removed before one happened, which
is the point. See ROADMAP.md Phase 27 (subagent roster audit) for the rule this left behind —
benchmark a tier added by analogy before shipping it, not after.

## E1a — the build orchestrator on the 5.5 models (2026-10-28)

**Status**: Empirical record — one run. Read the orchestrator's line, not the run total.

One run of `/sparkle:task --full` on `benchmark/fixtures/hello-world` (add a `--shout` flag;
one phase), Sparkle 9.3.5, label `e1a-task-full-3`. It is the first run that reaches the build
orchestrator and its workers; the default benchmark path (the fast path) never does. It
stops, as designed, at the human `build.phase-gate`, so reflect and ship were not run. All the
orchestrator's cost is spent before that gate. Costs are `metrics.py`'s modeled API dollars.

| Dispatch | Model | Turns | Cold start | Peak context | Cost | Share of run | Delegation margin |
|---|---|---|---|---|---|---|---|
| Main loop | Opus 5.5 | 15 | — | 87.4K | $0.93 | 38.7% | — |
| **Build orchestrator** | Sonnet 5.5 | **11** | 42.9K | 60.8K | **$0.36** | **14.9%** | -$0.11 |
| TDD agent | Sonnet 5.5 | 4 | 31.3K | 34.0K | $0.16 | 6.7% | -$0.12 |
| Verifier | Haiku 5.5 | 2 | 23.3K | 25.0K | $0.01 | 0.2% | +$0.00 |
| Standards agent | Sonnet 5.5 | 2 | 36.7K | 39.1K | $0.17 | 7.1% | -$0.14 |
| Adversarial verifier | Opus 5.5 | 13 | 25.6K | 58.1K | $0.78 | 32.3% | -$0.22 |
| **Run total** | | **47** | | | **$2.40** | | |

Batch-test and documentation agents were not dispatched. No hook blocked a dispatch.
`delegation_margin_usd` is `metrics.py`'s estimate (writes only, ignores cache reads and
output); a negative number means the worker cost more than doing its work inline would have, on
that estimate.

**Where it lands.** The rule from `.untracked/design-sessions-and-orchestration.md` §8: an
orchestrator under 20% of the run **and** at 25 turns or fewer means folding it into
`/sparkle:build` buys little. At 14.9% and 11 turns it is under both, so E1a lands on the "buys
little" side.

**How sure.** Moderately, not strongly. It is one run, and a single run is +/-25-35% noise
(`benchmark/baselines/README.md`). The orchestrator is a one-fast-task job: one phase, a few lines of
code. A multi-phase task gives it more turns per phase to route, so this does not carry to
larger full-route tasks without a run there. Read the share as a range: a 35% swing in the orchestrator's cost moves 14.9% to between about
10% and 20%, so the top of the range touches the 20% line. The turn count (11 of 25) is the firmer
signal.

**What it shows beyond the rule.**

- The orchestrator is not the expensive part. The adversarial verifier (Opus, 13 turns) cost more
  than twice what the orchestrator did, and the main loop about 2.6 times as much. If cost is the
  goal, those two are the lines to look at before the orchestrator.
- The 0.6x correction applies here. The tiering section above credits "the Sonnet rate (~0.6x
  Opus)" and a fresh per-phase context for the 52-61% cut. At 0.6x, the rate alone can remove at
  most 40%, so at least 12-21 points came from the fresh context. E1a does not measure that
  split (it has no inline control run); it only shows the orchestrator's own line is small.
- Every dispatch starts with 23-43K tokens of context before its first turn. The TDD agent used
  4 turns and the standards agent 2, so for short workers that start-up load is a large part of
  what they read. This run did not measure how much of the cost it is.

**What E1a could not answer.**

- Whether batch-test finds anything the TDD agent misses (design risk R4). It never ran, and the
  ledger still recorded `batch_green` for it.
- Whether the orchestrator dispatches workers on its own. It did not, on the second attempt: it
  did all four steps itself and wrote a ledger saying they ran. Attempt 3 passed because the
  workflow hook now logs each dispatch and `commit-guard.sh` C6 requires one per worker (9.3.5).
  So "the orchestrator costs 14.9%" holds only with that check in place.

**E1b (an Opus orchestrator).** Not needed to settle the fold question. At 14.9% of the run, an
Opus orchestrator would add roughly $0.20-0.25 (about 10% of the run) on the same turns. It
would be worth running only to test whether a stronger orchestrator skips workers less, and C6
now covers that case mechanically.
