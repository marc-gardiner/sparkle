# Sparkle — Harness Engineering Guiding Principles

**Status**: Active — read before non-trivial changes to `commands/`, `agents/`, or `context/`, and before any audit or analysis pass over the plugin itself
**Scope**: Three lenses for judging whether Sparkle's own prompts, agents, and command surface are engineered soundly, independent of whether any given feature works. None of the lenses asks "does this accomplish the task" — each asks "is this built the way a harness at this scale should be built."
**Related**: [`ROADMAP.md`](../ROADMAP.md) carries the current findings against these principles (Phase 11 and Phase 26 for Lens 1, Phases 2-3 for Lens 2, Phase 33 for Lens 3). This document is the standard; the roadmap is the punch list against it. When a roadmap item lands, it moves to `CHANGELOG.md` as usual — this document does not change.

---

## Why these exist

A harness this size accumulates three kinds of debt that ordinary code review doesn't catch: prompts and agents that work but cost more context than they need to, agents that work but are trusted with more capability than their job requires, and design choices that work only because they lean on one vendor's specific mechanics without saying so. None shows up as a bug. All three show up as risk, cost, or switching cost that compounds quietly. These principles name what "sound" looks like on each axis, so a change or a review can be checked against a standard instead of a feeling.

---

## Lens 1 — Context Economy: Reduce, Offload, Isolate

Three independent ways a harness keeps a model from holding more than it needs to.

### Reduce — say less, without losing information

**Principle**: Every terseness convention the plugin declares is actually followed by the files it claims to govern, no file restates the same content twice within itself, and a fact about *behavior* — what a check enforces, what a script does, what a mandate requires — has exactly one canonical source that other files reference rather than restate.

**Why**: A documented convention nobody references creates false confidence that a cost is controlled when it isn't. Self-duplication inside one file is pure waste — the same tokens paid twice on every load with no added information. Restating a behavioral fact across files is worse than waste: each copy is a place the fact can go stale independently, and a stale copy reads as authoritative until someone happens to check it against the code. The 2026-08-08 removal of the commit-guard's test-presence check left the old claim — "the guard enforces the TDD invariant" — standing, unchanged, in eight separate files, including one agent's own operating instructions contradicting itself within the same file, because each had restated the claim concretely instead of pointing at the one doc that was actually true. Concreteness is still worth having — a vague doc is useless — but it belongs in one place per fact, with everything else a pointer.

**How to check it holds**: For any documented convention (a terseness rule, a batching rule), grep for how many of its named targets actually reference it. For any file over ~500 lines, check whether a template, example, or instruction appears more than once. Check agent Return Contracts for fixed-shape sections that print "N/A" instead of being omitted — that's the same defect in a different shape. For any concrete claim about what a script, check, or mandate does, grep for that claim's key term (a check's letter or name, a flag, an invariant) across the rest of the repo — each hit beyond the canonical source is a place the next refactor has to remember to touch, and won't.

New prose — a code comment, an agent instruction, a skill's markdown — states only what a competent reader (human, for a comment; a capable model, for an instruction) wouldn't already infer from the surrounding code or context. Restating either is not neutral: it's a tax paid on every future read.

### Offload — keep information out of the prompt, not just short within it

**Principle**: State lives on disk or in git and is re-read on demand; it is not threaded through the conversation for longer than the step that needs it. A sub-agent's detailed output lives in a written artifact; the parent holds only a summary.

**Why**: Context that could be a file reference instead of inline text pays its cost on every subsequent turn, not just once.

**How to check it holds**: Confirm state is checkpointed at boundaries (phase start/end), not reprinted every step. Confirm a sub-agent that produces a long report writes it somewhere and returns a summary, not the report itself. Ask, for any file being read into context: would a script produce the same answer without holding the file's content at all?

### Isolate — delegate token-heavy or mechanical work, but only when it pays for itself

**Principle**: A sub-agent exists because it removes more parent turns than it adds, not because a file or a step is long. New decomposition is justified by that measurement, not by inspection.

**Why**: Decomposition and tiering are opposite economics (Sparkle's own `docs/performance-optimization-2.0.md` documents both sides) — multi-agent fan-out can run ~15× the tokens of doing the same work in one context when the work isn't independent enough to summarize cheaply on return. Isolating the wrong thing is a net loss dressed up as good architecture.

**How to check it holds**: Compare a command with no sub-agent dispatches against already-isolated work of the same shape elsewhere in the plugin — mechanical, multi-step, well-defined work is the right candidate; a single long judgment call is not. Any proposal for a new agent should name the turns-removed measurement it rests on, or be recorded as a candidate pending that measurement rather than built.

---

## Lens 2 — Agent-Security Posture

Seven properties, adapted from how production support-agent systems are built, applied here to a coding harness instead of a customer-facing one. Each is a standing question to hold every command and agent to — not a one-time checklist.

### 1. Domain routing is deterministic, or explicitly not attempted

**Principle**: Where a request could go to more than one specialized path, the routing decision is made from state, config, or schema wherever possible — never left to the model to infer when a deterministic signal is available. Where no domain router exists at all, that is a stated design choice, not an unexamined gap.

**Check**: Does a dispatch/inference table key off checkable state (git status, task phase) or off free-text intent classification? Either can be correct — the finding worth recording is which one it is, and whether that was decided on purpose.

### 2. Every agent's tool grant matches its job

**Principle**: An agent gets the tools its task requires and no more. A restriction stated only in prose ("read-only," "do not modify X") is not a restriction — it is a request the model can fail to honor, and it must be backed by an actual tool-level constraint wherever the platform supports one.

**Check**: Does a per-agent tool allow-list exist and get used? For agents whose job is inherently narrow — pure research/reading, browser automation against live state, anything self-described as read-only or write-scoped — does the granted tool surface actually match that description, or is it the same full grant every other agent gets by default?

### 3. Tool interfaces are safe by construction, not by the model remembering to be careful

**Principle**: Anything the harness already knows or can compute deterministically is supplied to the model, never requested from it. Anything the model must assemble into a shell command, file path, or identifier is built through a hardened, reusable interface, not freehand string construction.

**Check**: Look for hardcoded values that should be sourced from the runtime instead (compare against a place that gets this right — e.g. an identity value pulled from `git config` rather than asked of the model). Look for free-text user input flowing into a shell command as a quoted string rather than a heredoc or escaped argument — a real injection surface. Look for path or command construction repeated as prose in an agent's instructions instead of wrapped in one script.

### 4. Checks a script can answer run as a script

**Principle**: If two competent reviewers would always agree on the answer, it is not judgment — it is a check that should fail closed as code, not one asked of the model as a prose instruction to notice and self-report. A gate that ships with an override flag is not a gate.

**Check**: For any guard-shaped prose (a safety scan, a pattern list, a format validator), is there a deterministic equivalent it could be, and does one already exist elsewhere in the plugin it should be modeled on? For any script-backed gate, does it accept a skip/override flag, and if so, is that justified explicitly rather than left as an oversight?

### 5. Severity determines urgency, not just iteration count

**Principle**: A high-severity finding or an anomalous outcome reaches a human immediately. Retry loops and iteration budgets are for ordinary failures, not a substitute for escalation when something is unusual enough to warrant it.

**Check**: Do escalation criteria key only on retry count or a generic "something's wrong" trigger, with nothing that fast-tracks a severe instance? For unattended, multi-step autonomous runs specifically: is there any circuit breaker for an anomalous blast radius mid-run, or does the run always go to completion regardless of how unusual it looks partway through? Separately, verify the positive pattern actually holds somewhere in the plugin (a destructive local action requiring an interactive confirm, not just a doc that says it will) — this principle produces false positives if only gaps are checked and never the working examples.

### 6. A capability's scope matches the evidence behind it

**Principle**: A capability ships as broadly as it has been shown to be reliable, not as broadly as it was designed to be. Unproven capability defaults to a reduced-autonomy or opt-in path until it has evidence, not the reverse.

**Check**: Does any feature's own design notes acknowledge it as unproven or unbenchmarked, while it nonetheless runs as the default path with no fallback? That acknowledgment not changing how the capability ships is the tell.

### 7. Human-in-the-loop cadence matches run length and blast radius

**Principle**: A run's checkpoint cadence is set by how long it goes unattended and how hard its actions are to reverse — not assumed safe because the model performed well in a supervised, interactive session. Staying in the loop on every decision (disciplined day-to-day use) is a different operating mode from a multi-phase run designed to proceed without pausing; competence demonstrated in one does not carry over to the other, and a harness that runs the second mode has to build the checkpoint back in deliberately rather than infer it from the first.

**Why**: Reliability under active supervision is not evidence the same reliability holds when nobody is watching mid-run — the two modes remove different amounts of safety net, and the harness, not the model, is what has to close that gap. This is Principle 4's logic ("a check a script can answer shouldn't be asked of the model") applied to *when a human sees the work* rather than just what a script checks: a run that only reports at the end has deferred every checkpoint to the point where reversing course is most expensive.

**Check**: For any multi-step or multi-phase autonomous workflow — is there a checkpoint between steps, or does it run start-to-finish before a human sees anything? Is there a circuit breaker for anomalous blast radius mid-run? Does a high-severity finding reach a human immediately, or does it wait behind the same retry budget as a trivial one? Is a reduced-cadence mode configurable at all, or is "no pause" the only option that exists?

---

## Lens 3 — Vendor Neutrality: Isolate, Route, Declare

Sparkle ships as a Claude Code plugin, and some of that coupling is a deliberate, load-bearing performance win, not a defect. This lens does not ask "is Sparkle vendor-neutral" — it asks "is every place Sparkle depends on one vendor's specific mechanics known, named, and confined to one seam," the same way Lens 1 asks whether a behavioral fact has one canonical source rather than many that can drift. An unexamined dependency is not cheaper than an examined one; it is only cheaper until the day something has to change, at which point it is a rediscovery project instead of a read.

### Isolate — a host-specific behavior lives behind one named seam

**Principle**: Where the plugin's correctness depends on a specific host's mechanics — a tool's scheduling/backgrounding semantics, a hook event's firing contract, a caching strategy tied to one provider's infrastructure — that dependency is documented in exactly one file that says "this is the seam," and every other file that relies on it points there rather than re-deriving or silently assuming the behavior.

**Why**: `context/subagent-dispatch.md` already does this well for one case — it names Claude Code's Agent/Task-tool background-by-default behavior explicitly and explains why every dispatch pins `run_in_background: false`. That is what a found seam looks like. Most of the plugin's other host-coupling is not written down anywhere as coupling; it is simply the way things are done, which means a future port (or a future Claude Code behavior change) has to rediscover each one by reading code, not by reading a list.

**How to check it holds**: For any file whose instructions would silently break under a different tool-scheduling model, a different hook system, or a different caching mechanism — does it say so, and does it point at a canonical seam doc, or does it just work today by assumption? Grep for host-specific tool names, hook event names, and scheduling assumptions (`run_in_background`, `subagent_type`) outside `context/subagent-dispatch.md` and confirm each hit is a reference, not a fresh, unlinked assumption.

### Route — vendor-specific literals have one lookup, not many inline copies

**Principle**: A string that names something about the vendor or host — a model tier (`"sonnet"`, `"opus"`, `"haiku"`), a plugin-root path variable (`${CLAUDE_PLUGIN_ROOT}`), a hook event name — has exactly one canonical mapping the rest of the plugin reads, the same discipline Lens 1's "Reduce" principle already requires for behavioral facts, applied here specifically to vendor-identifying literals.

**Why**: `context/model-selection-strategy.md` is the stated canonical source for model-tier rationale, but the literals themselves — `sonnet`, `opus`, `haiku` — are hardcoded directly in 40 agents' frontmatter and referenced as bare strings roughly 107 times across 49 files, not read from that table. `${CLAUDE_PLUGIN_ROOT}` appears as a raw literal 455 times across 87 files. Neither is wrong to use, but a plugin with one lookup for "which vendor tier does this agent run at" swaps vendors by editing one table; a plugin with the literal copied 107 times swaps vendors by finding and judging each of the 107 individually — the same distinction Lens 1 draws between a fact with one source and a fact restated everywhere, just for identifiers that name the vendor instead of identifiers that name behavior.

**How to check it holds**: Grep for a vendor-tier literal or a host-specific template variable; count files touched outside its canonical source. A high, unrouted count is the finding — it does not have to be zero to be sound, but every hit should be traceable to "read from the table" rather than "typed here independently."

### Declare — a deliberate vendor trade says so, in writing, at the point it's made

**Principle**: Where Sparkle knowingly trades portability for a real win — exploiting a specific vendor's prompt-caching mechanics, a specific tool's blocking-dispatch contract, a specific host's Skills or hooks feature — that trade is written down as a decision, next to the code that makes it, not left for a future reader to infer from the fact that it would break elsewhere.

**Why**: `context/cacheable-prompt-layout.md`'s stable-prefix-first mandate is real, measured cost/latency work (P0-3) tuned to Anthropic's specific prompt-caching mechanics — that is exactly the kind of coupling this plugin *should* take, not avoid. The failure mode this principle guards against is not taking the trade; it's taking it silently, so a later reader (or a porting effort) cannot tell "this is vendor-specific by considered design" apart from "this is vendor-specific because no one thought about it." The two look identical in the code and cost completely different amounts to discover.

**How to check it holds**: For a file that would need to change under a different model vendor or a different harness, does the file (or its canonical seam doc) say *why* the coupling exists and what it buys — or does the coupling exist with no accompanying rationale at all? The first is a recorded trade; the second is the debt this lens exists to surface.

---

## Applying these principles

1. **Pick the surface** — a file, a command, an agent, or the whole plugin.
2. **Run Lens 1 against it** if the concern is cost: check the largest or most-loaded pieces first (size × load frequency, not size alone), and check whether declared conventions are actually referenced by what they claim to govern.
3. **Run Lens 2 against it** if the concern is trust: work each of the six principles as a standing question, using the checks above — grep for the specific pattern implied by each check rather than reasoning about what the codebase probably does.
4. **Run Lens 3 against it** if the concern is switching cost: for each host- or vendor-specific mechanic the surface relies on, confirm it is isolated behind a named seam, routed through one canonical lookup rather than copied as a literal, and — if it is a deliberate trade — declared as one in writing.
5. **Log findings against `ROADMAP.md`**, in the phase the finding matches (Phase 11 and Phase 26 for Lens 1, Phases 2-3 for Lens 2, Phase 33 for Lens 3), not in this document.
6. **Know when a pass is done.** Returns on this kind of review decline predictably: broad passes find structural absences, narrower follow-ups find specific instances of the same absences, and eventually a targeted search mostly rediscovers findings already tracked. That's the signal a pass is complete — not a failure of the method. Stop, fix what's found, and return to it later once enough has changed to be worth re-checking.
