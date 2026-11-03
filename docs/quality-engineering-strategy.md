# Quality Engineering Strategy

**Status**: Draft — 2026-08-08. First cut, written the day `scripts/commit-guard.sh` stopped enforcing test presence by script. Owns the question that check used to answer: *how does Sparkle actually know the code it ships is tested and sound, if nothing is classifying files and blocking commits over it?*
**Decision it implements**: Marc, 2026-08-08 — Sparkle will carry a TDD mandate and this strategy instead of a deterministic per-file test-presence gate. *"We will not be helping it differentiate file types, we will trust it, and we will watch it to sustain that trust."*
**Which testing techniques are in, and who owns each**: [`docs/quality-programme-design.md`](quality-programme-design.md) § 13 (decided 2026-11-03). Check it before proposing a technique.
**Related**: [`docs/guiding-principles.md`](guiding-principles.md) Lens 2 §7 (human-in-the-loop cadence) is the standing principle this strategy is an instance of. `ROADMAP.md` § Dropped ("The test-presence check and its dependents" and "Test-weakening as a `commit-guard.sh` check") carries the history of what was removed and why.

---

## The bet, stated plainly

A script that classifies files and blocks a commit is cheap and it fails in one specific way: it can't see what it wasn't told to look for, and every consumer project speaks a different mix of languages. Sparkle tried extending the list twice this session and closed one hole by opening a design question that didn't have a clean answer. The alternative is not "no quality control" — it's moving the control from *a script judging a diff* to *a mandate the build agent follows, and a human who is actually looking*. That's a real trade, not a free one: it can fail differently than a missed file extension can. This document is what keeps that failure rare enough that the trade is worth it.

## What still runs

Removing the test-presence check didn't remove everything. Unaffected by the 2026-08-08 decision:

- **`scripts/commit-guard.sh` C1** — the working tree is clean after a phase commit. No judgment involved; still no override.
- **`scripts/commit-guard.sh` C3** — every file a subagent reported writing is actually in the commit. Catches the propagation bug (work written outside the worktree), not test coverage.
- **`scripts/commit-guard.sh` C6** — the commit is refused unless the TDD, verifier, standards and adversarial agents each have a dispatch on record for this phase (or, on a no-spec task, for each quality step the task keeps), logged by `hooks/dispatch-record.sh`. It proves the agents ran, not that the tests are good.
- **`build-verifier-agent`** (Step 7) — runs the full test suite, the build, and lint, and returns a structured PASS/FAIL. This is the check that actually exercises the code; it was never a file-classification exercise, and nothing here removed it.
- **`build-standards-agent`** (Step 8a) — reads the diff for security and conformance to the project's recorded rules, patterns, and architecture before commit. (Was `build-code-reviewer-agent` until ROADMAP.md Phase 61 split it.)
- **`build-adversarial-verifier-agent`** (Step 8b) — the Phase 61 split's other half, and the home for the mutation check (the old Phase 25, now part of Phase 63): it mutates the phase diff and writes edge-case tests it must prove discriminate. A real defect blocks; a survived mutant is recorded to the task file's `## Trust Ledger`, not blocked. This is the mechanism that starts to answer *"are these tests any good?"* — the gap this document's § "Watching for the signal that trust is drifting" concedes. Phase 63 folds it into a full quality-engineering plan; this entry records only that it now exists.

The thing that's gone is narrower than "quality control": it's specifically *"a script that infers, from filenames alone, whether a test was written."* Everything that reads the actual work — running it, reviewing it — is unchanged.

## What replaces the file-classification check

### 1. The TDD mandate

`build-tdd-agent` already writes a failing test before implementation (RED → GREEN) as its methodology, not as an instruction it can silently skip in its own step sequence. That's the primary mechanism. It was true before this decision and remains true after it — the change is that nothing downstream re-verifies it by inspecting the commit's file list.

### 2. A human watching, on a cadence that matches the work

Per `guiding-principles.md` Lens 2 §7: trust earned in a session where someone is present isn't automatically evidence it holds unattended. Concretely, for this decision to be sound rather than hopeful:

- **Review the evidence, not just the test-suite result, at each phase gate** — a green build tells you the tests that exist pass; it says nothing about whether the right tests exist. The phase's Trust Ledger block answers that: the mutation score, the surviving mutants, and what the TDD agent deliberately left untested. That question needs an actual look.
- **Weight review attention by risk, not by habit.** A one-line config change and a new payment-handling function are not the same review. This is Lens 2 §5's principle (severity determines urgency) applied here specifically.
- **Treat a build that "just works" with suspiciously thin tests as a finding, not a pass.** The absence of a script that would have caught this means a human's skepticism is now the check. Complacency here is exactly the failure mode this strategy is betting against.

### 3. Watching for the signal that trust is drifting

Nothing computes this automatically today — that's the honest gap. Until it does, the low-cost version is: when `/sparkle:reflect` runs, look at whether shipped phases correlate with thin or absent tests more than they used to. The old Phase 18a plan to record observed error signals (gate failures, budget exhaustion, replans) as exit codes rather than self-reports went with the workflow graph in 11.0.0; `ROADMAP.md` Phase 22 (outcome-based evidence) is now the natural home for it — it would let "commits with disproportionately few test changes relative to production changes" become an observed signal instead of an impression. Not built yet; noted here so it isn't lost.

## What this deliberately does not do

- It does not reintroduce file-type classification anywhere in the build pipeline. If a future contributor proposes a "smarter" version of the old check, read this document and `ROADMAP.md` § Dropped first — the design question was examined, not overlooked.
- It does not lower the bar on `build-verifier-agent`, `build-standards-agent`, or `build-adversarial-verifier-agent`. Those aren't file classifiers; they're the parts of the pipeline that actually read, run, and attack the work, and they stay exactly as strict as before.
- It does not apply to the `NFR/Infrastructure` vs. `End-User Feature` split from the Story Complete integration work — that's a separate axis (what kind of work this is) from this one (how test coverage on that work is verified).

## If trust stops holding

Per `guiding-principles.md` Lens 2 §6 — capability ships as broadly as it's shown reliable, and defaults to reduced scope until it has evidence, not the reverse. If review turns up a real pattern of shipped, untested production code, the answer is not silently reintroducing a script. It's: name the pattern, bring it to Marc, and decide deliberately whether a narrower, better-scoped check earns its way back in — the same way this decision was made, not by default.
