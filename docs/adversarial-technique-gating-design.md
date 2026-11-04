# Adversarial technique gating — extending one verifier instead of building five

> **Note (2026-11-03):** PR1 (§ 10: fault injection and the `TECHNIQUES` plumbing) shipped in
> v18.4.0 as `scripts/adversarial-techniques.sh`. Two differences from § 6: the resolver reads
> the diff only, because `taxonomy://WORK_ITEM_TYPE` has no integration or `Architecture` value to
> key on; and the guard checks a `Technique:` value against a closed set under AV2. PR2 (contract,
> and property-based candidates in Step 2) shipped in v18.8.0: the resolver now also reads the task
> file, for § 6's contract trigger, and fires on a changed interface schema file as well as a
> client, adapter or gateway module. PR3 (characterization, Step 2c) shipped in v18.10.0 as the
> documented no-op D3 chose: the resolver fires it only on a task file whose Work Item Type is
> `Technology`, which `taxonomy://WORK_ITEM_TYPE` does not allow until Phase 60 adds it.

**Status**: Not built. This is the design record for three of `ROADMAP.md` Phase 63's open
gaps (fault injection, contract testing, characterization testing) and the scoping call on two
others (property-based testing, diff coverage/flake detection). Nothing below has shipped.
**Date**: 2026-09-08
**Roadmap**: `ROADMAP.md` Phase 63 (Quality engineering: an implementation plan, not a decision
record). Builds on the shipped Phase 61 (`build-adversarial-verifier-agent`, the reviewer split)
and Phase 25 (the mutation check Phase 61 absorbed). Touches Phase 60 (the `Technology` work-item
type the characterization pass needs) and cites Phase 27 (subagent roster audit) and Phase 56
(deterministic context selection) as precedent, not as blockers.
**Decision driver**: Marc raised the idea of shaping dedicated subagents per testing technique —
a mutation-testing agent, a property-testing agent, a fault-injection agent, and so on — while
scoping Phase 63's remaining gaps, and asked whether that was a good idea. This document is the
case against that shape and the concrete alternative: extend the one agent that already attacks a
phase's diff with technique-specific passes, gated by structured signals the orchestrator
resolves, rather than growing the roster once per technique.

---

## 1. The question

Phase 63 lists six testing techniques Sparkle has no answer for: mutation (now shipped),
fault injection, characterization/approval, contract, property-based, diff coverage, and flake
detection. Each entry asks the same three questions — where does it plug in, which agent owns
it, which gate does it report to. The naive reading of "which agent owns it" is one new agent per
technique. This document checks that reading against what Sparkle already decided when it built
the first one, and finds it does not hold.

## 2. Why not one agent per technique

**The cold-context tax is real and already named in this repo.** Phase 23's critique of the old
code reviewer was exactly this: a fresh dispatch that re-derives the diff and the phase's intent
from scratch returns *plausible* findings, not *confirmed* ones, because it has no memory of
having just watched the code get written. A dedicated fault-injection agent, dispatched
separately from the mutation/edge-case agent, pays that tax again to do a structurally identical
motion — read the seam this phase touched, construct a hostile variant, prove a test discriminates
it — with a different generator for the variant. Five agents means paying to re-establish the same
context five times per phase.

**Phase 61 already chose fusion over separation, for the same reason.** Mutation testing and
adversarial edge-case authoring were two candidate agents at design time and shipped as one
(`build-adversarial-verifier-agent`) precisely because they are the same question — *would a test
here catch a real break?* — asked two ways. Splitting fault injection, contract testing, and
characterization back out into separate agents reverses that decision for no new reason; it does
not become a different question just because the variant-construction method changes from
"flip a branch" to "throw from the mock" or "diff two behavior snapshots."

**Phase 27's constraint is explicit: roster size is earned by turns removed, not by variety of
technique.** A new agent per testing style adds dispatch overhead (a Task-tool round trip, a
fresh model-selection line, a new entry every roster audit has to re-justify) without removing any
turns anywhere else. The bar Phase 27 sets is not "is this technique different enough to deserve
its own prompt" — it is "does adding this dispatch reduce total turns more than folding it into an
existing one would."

**Fragmenting the proof bound is the sharpest cost.** Phase 61's whole discipline —
`scripts/adversarial-guard.sh`'s clean-pass/variant-fail bound, so an agent rewarded for finding
gaps cannot manufacture them — lives in one script today. Five agents means either five copies of
that bound (five places it can drift, five places a fix has to land) or one shared script five
agents all call, which is real coordination cost for a bound that generalizes over the technique
for free if it stays in one place (§ 5 below).

## 3. What already exists (reuse inventory)

Checked against the repo, not assumed:

| Capability needed | Where it already exists | Reusable as-is? |
|---|---|---|
| Attack-and-prove-it-discriminates mechanism | `agents/build-adversarial-verifier-agent.md` §§ 2–3 — clean-pass / variant-fail bound | Yes — the mechanism is technique-agnostic already; only the variant-construction method varies |
| The bound enforced deterministically | `scripts/adversarial-guard.sh` (AV1–AV6) — reads the log back, no override flag | Yes — needs one optional field, not a rewrite (§ 5.3) |
| Evidence surfaced to the human without blocking | `## Trust Ledger` block, `context/ship/trust-package.md` (Phase 62) | Yes |
| "Resolve the conditional set upstream, don't let the sub-agent decide" | `context/batched-context-loading.md` Rule 2 + Phase 56's not-yet-built move for `build-standards-agent` | Pattern reusable now; Phase 56 itself is a sibling application to the *standards* agent, not a dependency of this one |
| A structured field to gate a pass on work-item type | `context/canonical-taxonomy.md` `taxonomy://WORK_ITEM_TYPE` (today: two values; Phase 60 proposes `Technology`) | Partially — the characterization pass is inert until Phase 60 lands (§ 6) |
| Diff-scoping doctrine ("run only what the phase touched") | `context/affected-test-selection.md`, already applied by the mutation pass | Yes — every new technique below inherits it |

**The agent does not need rebuilding.** What follows is the delta.

## 4. The three techniques that fit this agent

All three are the same shape the mutation pass already uses: construct a hostile variant at the
seam the phase diff introduced, then prove a candidate test passes clean and fails the variant.

- **Fault injection.** The variant is the phase's own error-handling/retry/fallback path with the
  fault it exists to handle removed or bypassed — a thrown exception from the wrapped dependency,
  a timeout, a malformed or truncated response, a dropped connection. Injected the cheapest way the
  stack already supports (a mock raising, a fake forced into a failure mode) — never a live
  external dependency, and never a standing chaos-engineering harness against a running system.
  Scoped to the seam this phase just introduced, exactly as Phase 63's own entry already specifies.
- **Contract testing.** The variant is a plausible contract violation at the boundary the diff
  crosses — a renamed, missing, or mistyped field; an unexpected null; an extra field if the schema
  is closed. The candidate proves the boundary either validates and rejects loudly, or is provably
  tolerant by design.
- **Characterization / approval testing.** The proof inverts but the mechanism does not: the
  "variant" is the base-ref behavior itself rather than a hand-broken one, and a candidate proves
  *parity* rather than *correctness* — the pass/fail question is "did behavior change where it
  wasn't supposed to," which is exactly what a `Technology` work item needs proven (Phase 60 § "the
  question it answers").

Each is a new numbered step in the existing agent, gated on whether it applies (§ 6), not a new
dispatch.

## 5. The two that don't belong here

**Diff coverage and flake detection are Tier-0 facts about a test run, not adversarial attacks.**
Neither constructs a hostile variant or asks whether a test discriminates one — they read output
that already exists (coverage report, repeated-run pass rate) and compare it to a threshold. That
is a script's job, in the same family as `scripts/commit-guard.sh`'s C1/C3, not a `Bash`+judgment
agent's. Putting them in `build-adversarial-verifier-agent` would violate its own stated scope
("Code smells, style, and design taste are not yours") in the other direction — mechanical checks
are not yours either, once a script can read them directly. **Recommendation:** a diff-coverage
check belongs beside Step 7's existing test/build/lint checks (`build-verifier-agent`) or as a new
Tier-0 script gate; flake detection is a property of *re-running* the suite, which nothing in the
build pipeline does today, and needs its own home (possibly CI-side, not build-time) rather than
being retrofitted into a single-pass agent.

**Property-based testing is not a fourth pass — it's a way to generate the candidates the existing
pass already writes.** Step 2 ("Adversarial test authoring") already asks the agent to find
boundary values, error paths, and hostile input. When the stack already has a property-based
framework (Hypothesis, fast-check, proptest — checked against `technology.md`, never added as a
new dependency by this agent), it should generate those candidates instead of the agent hand-
picking them. The clean-pass/variant-fail proof in Step 3 applies to a generated candidate exactly
as it does to a hand-written one — no new step, no new gate, one sentence added to Step 2's
existing instructions (§ 7.2).

This is also the answer to Phase 63's closing bullet — *"say what is deliberately out of
scope, and why"* — for these two: diff coverage and flake detection are explicitly **not** this
agent's job, stated here so the decision isn't re-litigated the next time someone reads the gap
list.

## 6. Technique resolution — pushed upstream, not agent judgment

Which of the three new passes run for a given phase is a **fact about the diff and the task file**,
not a judgment call, so it is resolved by the orchestrator before dispatch and handed to the agent
as a fixed list — the same "replace a judgment with a check" move the determinism ladder names for
every new gate, applied here to *which attack techniques run* rather than to a gate verdict. This
is the same doctrine Phase 56 applies to the standards agent's conditional context set; the two are
siblings, not a dependency — Phase 56 does not need to ship first.

| Technique | Fires when |
|---|---|
| `mutation`, `edge-case` | Always — unchanged from today |
| `fault-injection` | The phase diff adds or touches error-handling, retry, timeout, circuit-breaker, or fallback code (detected by keyword grep over the diff, or the task's declared type is integration/`Architecture` work) |
| `contract` | The task file names an external API/service, or the diff touches a client/adapter/gateway module |
| `characterization` | The task's declared work-item type is `Technology` (Phase 60; the branch is a no-op — never a gate failure — until that type exists, § 8) |

An empty resolution beyond the always-on two is the normal case, not a gap to explain.

## 7. The design surface, concretely

### 7.1 Orchestrator — `context/build-steps/step8b-adversarial-verification.md`

Add a resolution block before the dispatch template, computed from the signals in § 6, and inject
the result into the prompt as `TECHNIQUES: <list>`.

### 7.2 Agent — `agents/build-adversarial-verifier-agent.md`

- **Input Context** gains one line: `TECHNIQUES` — which passes are in scope this run; the agent
  reads it, never decides it.
- **Step 2** (adversarial test authoring) gains one sentence: prefer an existing property-based
  framework for candidate generation when the stack already has one.
- **New Steps 2a/2b/2c** — fault injection, contract, characterization — each gated on its entry
  in `TECHNIQUES`, each ending at the existing Step 3 proof mechanics unchanged.
- **Return contract** gains one line: `techniques_run: mutation, edge-case[, fault-injection]...`,
  and each `adversarial_tests_kept` entry gains a trailing `— technique: <name>`.

### 7.3 Guard — `scripts/adversarial-guard.sh`

One optional `Technique:` field per block, defaulting to `edge-case` when absent so every log
already on disk from before this change still validates unmodified. **No new AV check is needed**
— AV3/AV4's clean-pass/variant-fail bound is technique-agnostic by construction, which is the
entire payoff of extending one agent instead of building N: one proof mechanism, one gate script,
growing the number of attack techniques without growing the number of places the bound is checked.

### 7.4 Trust ledger

`context/ship/trust-package.md`'s `adversarial:` block gains `techniques_run`, read straight from
the return contract — no new plumbing.

## 8. Fit with the rest of Sparkle

- **Phase 60 (work item types)** — the characterization pass's gating condition does not exist
  yet. This is not a blocking dependency the way Phase 63's own header treats it: the pass is
  simply inert (never resolved into `TECHNIQUES`) until `Technology` exists as a value, exactly
  like the mutation pass already records `n/a — <reason>` for a diff with no production lines
  rather than failing. Fault injection and contract testing have no such dependency and can ship
  first.
- **Phase 25 / Phase 61 (mutation)** — unchanged; this document extends the same agent without
  touching the mutation pass's mechanics.
- **Phase 56 (deterministic context selection)** — sibling application of the same doctrine to a
  different agent (`build-standards-agent`'s conditional checklist set). Worth building with an eye
  to a shared "resolve structured signals upstream" helper if Phase 56 lands first, but neither
  blocks the other.
- **Phase 27 (subagent roster audit)** — this design is itself an argument in that audit's favor:
  it is the alternative to roster growth this phase would otherwise need to evaluate as five new
  entries.
- **Phase 38 (per-cycle lint/typecheck back-pressure)** — different point in the loop (inside the
  TDD fix cycle, not the once-per-phase Step 8b pass); no overlap.

## 9. Open decisions

*Decided 2026-11-03: every recommendation below was accepted. See
[`docs/quality-programme-design.md`](quality-programme-design.md) § 10.*

**D1 — Signal precision for the resolution table.** § 6's fault-injection and contract triggers are
keyword/heuristic greps over the diff and task file. *Recommendation: ship the heuristic, log every
resolution decision (which techniques fired and why) into the phase record so a wrong call is
visible and correctable, and revisit precision only if the benchmark harness (Phase 14) shows a
real false-positive/negative rate* — building a more principled classifier before there is data
showing the grep is wrong would be solving a problem that has not been observed yet.

**D2 — Fault-injection mechanics per language.** Unlike mutation testing, there is no single
standard tool per language the way `mutmut`/Stryker/PIT are standard (Step 1's table). *Recommendation:
hand-authored fault injection via the stack's existing mocking/faking library (never a new
dependency), scoped strictly to the phase's new seam* — a cross-language tool survey is worth doing
once this ships and a real gap in hand-authored coverage shows up, not before.

**D3 — Should the characterization branch exist in code before Phase 60 ships?** *Recommendation:
yes — land the `TECHNIQUES` resolution's `characterization` row now as a documented no-op keyed on
a work-item type that does not exist yet, rather than adding the row later as a second edit to the
same file.* This mirrors how the mutation pass already documents its own `n/a` path; a no-op branch
that is visibly waiting on a named phase is cheaper to read than a silent gap.

**D4 — Does the guard need a seventh check confirming every resolved technique was actually
addressed?** An agent handed `TECHNIQUES: fault-injection, contract` could silently skip one
without the guard noticing, since AV1's "at least one candidate, or `NO CANDIDATES:`" is satisfied
by any technique reporting in. *Recommendation: defer.* Adding an AV7 is a real change to a shipped
Tier-0 gate and deserves its own scrutiny rather than riding in with this extension; the interim
mitigation is that `techniques_run` (§ 7.2) is visible in the return contract and the trust ledger,
so a silently-skipped technique is at minimum inspectable, even if not yet gated.

## 10. Execution plan

Sliced so each PR is independently useful and independently abandonable, smallest first:

**PR1 — fault injection, plus the resolution plumbing.** The `TECHNIQUES` resolution block, Step
2a, the `techniques_run` return-contract line, and the guard's optional `Technique:` field
(defaulting to `edge-case`, verified against existing logs for backward compatibility). This is the
whole extension shape proven on the technique with no external dependency (Phase 60) and no
existing-tool gap (D2 is a recommendation, not a blocker).

**PR2 — contract testing.** Step 2b, using the resolution plumbing PR1 already built.

**PR3 — characterization testing.** Step 2c, gated on Phase 60's `Technology` type; ships as a
documented no-op (D3) if Phase 60 has not landed yet, and starts firing the day it does.

**Prerequisites:** none block PR1 or PR2. PR3's gating condition depends on Phase 60; the code
path can land before Phase 60 without effect (D3).

## 11. What would prove it works

1. **Backward compatibility.** Every `adversarial-<phase-slug>.md` log already on disk still
   passes `scripts/adversarial-guard.sh` unmodified after the `Technique:` field is added.
2. **Zero overhead on the common case.** A phase where no new technique's trigger fires (no error
   handling touched, no service boundary crossed) shows no measurable turn or token increase at
   Step 8b — the resolution block is upstream and cheap, and the agent never reads the gated steps
   when `TECHNIQUES` doesn't name them.
3. **The fault-injection pass catches a real regression.** Replay it against a phase from this
   repo's own history that shipped a retry/fallback path with a since-fixed bug in the failure
   branch (`ROADMAP.md` Phase 54's bug-hunt findings are a candidate source) and confirm the
   candidate would have failed against the unpatched code.
4. **The bound holds under the new techniques.** A hand-broken fault-injection or contract
   candidate that does *not* actually discriminate (passes clean, also passes the "broken" variant
   because the fault was injected somewhere the code never reads) is discarded, not kept — proving
   AV3/AV4 catches a bad proof regardless of which technique produced it.
