# Sparkle — Harness Engineering Guiding Principles

**Status**: Active — read before non-trivial changes to `commands/`, `agents/`, or `context/`, and before any audit or analysis pass over the plugin itself
**Scope**: Six lenses for judging whether Sparkle's own prompts, agents, and command surface are engineered soundly, independent of whether any given feature works. None of the lenses asks "does this accomplish the task" — five ask "is this built the way a harness at this scale should be built," and the sixth asks "does running it make the next run better."
**Related**: [`ROADMAP.md`](../ROADMAP.md) carries the current findings against these principles (Phases 11, 15 and 27 for Lens 1, Phase 106 for Lens 3, Phase 77 for Lens 4, Phase 22 and Phase 55 for Lens 6; the Lens 2 phases (2-3) and Phase 26 (Lenses 1 and 5) are done). This document is the standard; the roadmap is the punch list against it. When a roadmap item lands, it moves to `CHANGELOG.md` as usual — this document does not change: a new lens is added when a new class of debt is found, but an existing lens is not rewritten when its findings land.

---

## Why these exist

A harness this size accumulates six kinds of debt that ordinary code review doesn't catch: prompts and agents that work but cost more context than they need to, agents that work but are trusted with more capability than their job requires, design choices that work only because they lean on one vendor's specific mechanics without saying so, output that is correct but expensive for a human to check, instructions an agent reads that do not change what it does, and feedback loops that look like they close but resolve on the system's own inference. None shows up as a bug. All six show up as risk, cost, or switching cost that compounds quietly. These principles name what "sound" looks like on each axis, so a change or a review can be checked against a standard instead of a feeling.

Lens 1 and Lens 4 are the same discipline pointed at different budgets: Lens 1 rations the **model's** context, Lens 4 rations the **human's** attention. The second is the scarcer of the two, and until Lens 4 existed it was the only one nothing here measured.

---

## Founding choices

Five structural decisions predate the lenses and shape everything they are applied to. They are recorded here rather than in `README.md` because they are rationale, not description — a reader asking *why is Sparkle built like this* comes to this document, and a reader asking *what does Sparkle do* should not have to read past four Q&As to find out. Moved here 2026-09-03.

Unlike the lenses below, these are not tests to apply. They are settled choices, written down so a future change that contradicts one is recognised as a reversal rather than made by accident.

**Why markdown commands, rather than code?** Nothing to compile, so the edit-test loop is a file save. Readable and modifiable by the people who use them, not just the people who wrote them. Diffs review as prose in version control. And the file is its own documentation — there is no second artifact to keep in sync. The cost, accepted deliberately: nothing type-checks a command file, which is why the Tier 0 gates in `scripts/` exist as real code (Lens 2 §4).

**Why progressive context loading?** A command that loads everything pays for everything on every invocation, and the model's attention is spent proportionally on material it does not need. Loading only what the current path requires cuts token cost, shortens time-to-first-action, and keeps the agent's attention on the problem in front of it. This is Lens 1's *Offload* applied at the command layer, and it is the reason `context/` exists as a directory of small files rather than a few large ones.

**Why subagent delegation?** Three separate wins that happen to share a mechanism: a fresh context per agent means a long task cannot overflow the one it started in; independent work runs concurrently rather than in sequence; and an agent given one job with one set of inputs can be evaluated, improved, or replaced on its own. The constraint that keeps it honest is Lens 1's *Isolate* — delegation only pays when the work moved out is larger than the context needed to describe it, which is why `context/subagent-dispatch.md` exists rather than a general encouragement to spawn agents.

**Why TDD enforcement?** A test written before the code is a specification; a test written after it is a description of whatever got built. Writing it first is what makes the difference between the two checkable. It catches defects while the author still holds the context, and it is what makes later refactoring safe enough to attempt. Running only the tests a change can affect keeps the fix loop fast and its context small (`context/affected-test-selection.md`). What TDD alone does *not* prove is whether the tests are any good — that gap, and what closes it, is `docs/quality-engineering-strategy.md`.

**What decides the shape of the harness?** The topography of a harness should be informed by your product ontology, but driven by user workflows and failure modes. The ontology — the things the product is about — names the nouns and shows where the natural seams are. It does not say where a command, an agent, or a gate belongs. That comes from two other things: how a person actually moves through the work, and where the work actually breaks. So the stages follow the path someone walks (`spec → build → verify → close`), not the shape of the data, and a gate earns its place by a failure it prevents, not by a tidy taxonomy. When a proposed command, agent, or guard can be justified only by the ontology ("there is a Foo, so there should be a Foo agent"), that is the signal to ask which workflow it serves and which failure it stops.

---

## Lens 1 — Context Economy: Reduce, Offload, Isolate

Three independent ways a harness keeps a model from holding more than it needs to. Apply them in the order a real cut actually needs: find the exposure that matters most before trimming what's easiest to inspect, confirm what you found is real, then decide whether the cut is free or a trade.

**Find the lever before you pull it.** A file's size is not its cost — its cost is size × how often it's actually loaded, and that second number is invisible to a grep. Sparkle's context-economy work to date (Phase 11, Phase 26) was done entirely by inspection. Tokens per session and per subagent are now recorded (`templates/claude_telemetry.py`), but *which context files a real session actually reads* is still not measured (`ROADMAP.md` Phase 15, which absorbed the old Phase 17). Every cut below is sound on its own terms, but none of them is provably the highest-value one available until that measurement exists — inspection finds real waste, it just can't rank it.

**Then verify what the audit found.** An audit's own numbers are a claim, not a fact, until re-derived. A 2026-08-05 count of decorative box-drawing glyphs came from a locale bug that inflated the true figure roughly 7× (`grep -P`'s Unicode classes silently degrading to byte-matching under the `POSIX` locale) and stood unquestioned until someone re-ran it under the right locale. Cheaper to re-check one number before editing forty files than to redo the edit after.

### Reduce — say less, without losing information

**Principle**: Every terseness convention the plugin declares is actually followed by the files it claims to govern, no file restates the same content twice within itself, and a fact about *behavior* — what a check enforces, what a script does, what a mandate requires — has exactly one canonical source that other files reference rather than restate.

**Why**: A documented convention nobody references creates false confidence that a cost is controlled when it isn't. Self-duplication inside one file is pure waste — the same tokens paid twice on every load with no added information. Restating a behavioral fact across files is worse than waste: each copy is a place the fact can go stale independently, and a stale copy reads as authoritative until someone happens to check it against the code. The 2026-08-08 removal of the commit-guard's test-presence check left the old claim — "the guard enforces the TDD invariant" — standing, unchanged, in eight separate files, including one agent's own operating instructions contradicting itself within the same file, because each had restated the claim concretely instead of pointing at the one doc that was actually true. Concreteness is still worth having — a vague doc is useless — but it belongs in one place per fact, with everything else a pointer. A tracked count is a fact like any other, and it can contradict the rule it sits next to: `build-documentation-agent.md` once reported "Added N comments" as a completion signal while its own principles forbade over-documenting, so the metric argued for the behavior the file existed to prevent.

**How to check it holds**: For any documented convention (a terseness rule, a batching rule), grep for how many of its named targets actually reference it. For any file over ~500 lines, check whether a template, example, or instruction appears more than once. Check agent Return Contracts for fixed-shape sections that print "N/A" instead of being omitted — that's the same defect in a different shape. For any concrete claim about what a script, check, or mandate does, grep for that claim's key term (a check's letter or name, a flag, an invariant) across the rest of the repo — each hit beyond the canonical source is a place the next refactor has to remember to touch, and won't. For any completion signal or tracked count an agent reports, check it against that same agent's stated principles — a number that goes up when the agent does the thing it's told not to do is not a neutral metric. And a cut made by inspection needs a durable check behind it or it regresses on the next PR that doesn't know the reasoning: `/sparkle:doctor`'s C13 turns a trim of a project's `CLAUDE.md` into an enforced ceiling (over 280 lines goes YELLOW) rather than a fact that only lives in a changelog entry — a reduction with no equivalent gate is one edit away from coming back unnoticed.

New prose — a code comment, an agent instruction, a skill's markdown — states only what a competent reader (human, for a comment; a capable model, for an instruction) wouldn't already infer from the surrounding code or context. Restating either is not neutral: it's a tax paid on every future read.

### Offload — keep information out of the prompt, not just short within it

**Principle**: State lives on disk or in git and is re-read on demand; it is not threaded through the conversation for longer than the step that needs it. A subagent's detailed output lives in a written artifact; the parent holds only a summary.

**Why**: Context that could be a file reference instead of inline text pays its cost on every subsequent turn, not just once.

**How to check it holds**: Confirm state is checkpointed at boundaries (phase start/end), not reprinted every step. Confirm a subagent that produces a long report writes it somewhere and returns a summary, not the report itself. Ask, for any file being read into context: would a script produce the same answer without holding the file's content at all? And for any conditional load — a section that only applies to some invocations — confirm the case where it doesn't apply is a condition that can be decided without the read (the way `context/preflight.md` § When a step does not apply names each step's condition) and not a full read that ends in "nothing to do here."

### Isolate — delegate token-heavy or mechanical work, but only when it pays for itself

**Principle**: A subagent exists because it removes more parent turns than it adds, not because a file or a step is long. New decomposition is justified by that measurement, not by inspection. The same discipline applies to any change that trades capability for tokens, not only a new subagent — a higher or lower effort level, a categorical rule rewritten as judgment, a model moved to a cheaper tier. All of these are bets against quality, and a bet needs a baseline to be checked against.

**Why**: Decomposition and tiering are opposite economics — multi-agent systems use about 15× the tokens of a chat, against about 4× for an agent ([Anthropic, *How we built our multi-agent research system*](https://www.anthropic.com/engineering/multi-agent-research-system)), and the extra spend is wasted when the work isn't independent enough to summarize cheaply on return. Isolating the wrong thing is a net loss dressed up as good architecture. The same failure shows up without any new agent involved: `/sparkle:auto-build` shipped a fourth orchestration tier on an argument by analogy from a single measured result, labelled "projected, not yet benchmarked" in its own roadmap entry, and was later removed having never been measured at all. A trade that ships before its baseline exists is not provably a win by the time anyone finds out it wasn't.

**How to check it holds**: Compare a command with no subagent dispatches against already-isolated work of the same shape elsewhere in the plugin — mechanical, multi-step, well-defined work is the right candidate; a single long judgment call is not. Any proposal for a new agent should name the turns-removed measurement it rests on, or be recorded as a candidate pending that measurement rather than built. The same question applies before shipping any other capability trade: what is this being checked against, and does that baseline exist yet? If the answer is "it doesn't yet," the trade waits, the same way a new agent would.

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

**Why**: `context/subagent-dispatch.md` already does this well for one case — it names Claude Code's Agent/Task-tool background-by-default behavior ([Claude Code docs](https://code.claude.com/docs/en/sub-agents#run-subagents-in-foreground-or-background)) explicitly and explains why every dispatch pins `run_in_background: false`. That is what a found seam looks like. Most of the plugin's other host-coupling is not written down anywhere as coupling; it is simply the way things are done, which means a future port (or a future Claude Code behavior change) has to rediscover each one by reading code, not by reading a list.

**How to check it holds**: For any file whose instructions would silently break under a different tool-scheduling model, a different hook system, or a different caching mechanism — does it say so, and does it point at a canonical seam doc, or does it just work today by assumption? Grep for host-specific tool names, hook event names, and scheduling assumptions (`run_in_background`, `subagent_type`) outside `context/subagent-dispatch.md` and confirm each hit is a reference, not a fresh, unlinked assumption.

### Route — vendor-specific literals have one lookup, not many inline copies

**Principle**: A string that names something about the vendor or host — a model tier (`"sonnet"`, `"opus"`, `"haiku"`), a plugin-root path variable (`${CLAUDE_PLUGIN_ROOT}`), a hook event name — has exactly one canonical mapping the rest of the plugin reads, the same discipline Lens 1's "Reduce" principle already requires for behavioral facts, applied here specifically to vendor-identifying literals.

**Why**: `context/model-selection-strategy.md` is the stated canonical source for model-tier rationale, but the literals themselves — `sonnet`, `opus`, `haiku` — are hardcoded directly in every agent's frontmatter and referenced as bare strings roughly 80 times across 48 files of `commands/`, `agents/` and `context/`, not read from that table. `${CLAUDE_PLUGIN_ROOT}` appears as a raw literal 559 times across 111 files (`git grep -o`, 2026-11-10, over `commands/`, `agents/`, `context/`, `scripts/`, `hooks/`, `templates/`, `skills/` and `tools/`). Neither is wrong to use, but a plugin with one lookup for "which vendor tier does this agent run at" swaps vendors by editing one table; a plugin with the literal copied 90 times swaps vendors by finding and judging each of the 80 individually — the same distinction Lens 1 draws between a fact with one source and a fact restated everywhere, just for identifiers that name the vendor instead of identifiers that name behavior.

**How to check it holds**: Grep for a vendor-tier literal or a host-specific template variable; count files touched outside its canonical source. A high, unrouted count is the finding — it does not have to be zero to be sound, but every hit should be traceable to "read from the table" rather than "typed here independently."

### Declare — a deliberate vendor trade says so, in writing, at the point it's made

**Principle**: Where Sparkle knowingly trades portability for a real win — exploiting a specific vendor's prompt-caching mechanics, a specific tool's blocking-dispatch contract, a specific host's Skills or hooks feature — that trade is written down as a decision, next to the code that makes it, not left for a future reader to infer from the fact that it would break elsewhere.

**Why**: `context/cacheable-prompt-layout.md`'s stable-prefix-first mandate is real cost and latency work tuned to Anthropic's specific prompt-caching mechanics — that is exactly the kind of coupling this plugin *should* take, not avoid. The failure mode this principle guards against is not taking the trade; it's taking it silently, so a later reader (or a porting effort) cannot tell "this is vendor-specific by considered design" apart from "this is vendor-specific because no one thought about it." The two look identical in the code and cost completely different amounts to discover.

**How to check it holds**: For a file that would need to change under a different model vendor or a different harness, does the file (or its canonical seam doc) say *why* the coupling exists and what it buys — or does the coupling exist with no accompanying rationale at all? The first is a recorded trade; the second is the debt this lens exists to surface.

---

## Lens 4 — Reviewer Load: Route, Prove, Bound

Lens 1 rations the model's context. This one rations the human's attention, which is the scarcer resource and the one nothing here measured until now. It applies to any artifact a person reads in order to decide something: a PR body, a command's terminal output, a doctor report, an options analysis.

The governing asymmetry: **an agent-authored artifact has no track record to draw on.** A colleague's work earns provisional trust from history; an agent's earns none, so the artifact itself has to carry the evidence a reputation would otherwise carry. That is not politeness — it is load-bearing, and it is why "trust me, tests pass" is a weaker sentence from an agent than from a person.

### Route — spend the agent's recall on directing attention

**Principle**: An agent knows things about its own output that a human author would never bother recording — which files it hand-edited versus swept mechanically, which hunks carry a decision, where it was least certain, what it did not check. That knowledge is spent telling the reader where to look, not left implicit for them to reconstruct.

**Why**: A reader's first question about any sizeable artifact is *"where do I actually need to concentrate?"* — a question the producer can answer exactly and the consumer can only answer by reading everything. Leaving it unanswered transfers the most expensive work in the review to the person least equipped to do it cheaply. A 103-file diff in which 330 lines carry every decision is either a ten-minute review or a two-hour one, and the difference is one paragraph the author could have written for free.

**How to check it holds**: For any artifact over a screenful, is there an explicit reading order, and is it **computed rather than asserted**? A hand-typed "the important files are..." is a claim that drifts; one derived from the diff is a fact. Check whether the artifact says what can be **skipped** and what makes skipping it safe — routing that only adds emphasis, never subtracts, has not reduced anything.

### Prove — settle a claim before a human reads it, rather than presenting it for checking

**Principle**: Anything a script can settle is settled before the artifact reaches a person. What remains is stated so the reader can falsify it: the command and its result, not the conclusion. A claim the reader must verify by hand is work that was moved, not removed.

**Why**: This is Lens 2's principle 4 ("checks a script can answer run as a script") applied to the reader's time rather than to correctness. `CI: pending` typed by an author is a hand-maintained mirror of `gh pr checks`. `/sparkle:go` had the same defect in a hand-kept routing table and now asks the plan view and the PR's real checks instead. Worse, it teaches the reader that fields in this artifact are decorative, which discounts the fields that are not. **A confident claim with nothing behind it costs more trust than an honest gap**, because the reader now has to price in the possibility that any claim is decorative.

**How to check it holds**: Does every factual claim name the command or artifact that settles it? Is any derived field — a path list, a risk class, a status — typed by hand where the tool already knows it? Is there a section stating what the work does **not** prove, and does the largest untested claim come first? An artifact with no stated limits is either trivial or unexamined, and the reader cannot tell which.

### Bound — an unbounded artifact is an unread one

**Principle**: Every human-facing artifact declares a size, and something enforces it. Sections carrying no information in a given instance are **omitted, not filled with "N/A"**.

**Why**: Length is neither free nor neutral — description length is one of the factors that most shapes how long a pull request waits for review ([Zhang et al., *Pull request latency explained*, ESE 2022](https://doi.org/10.1007/s10664-022-10143-4): per the paper's abstract, it carries the most weight at the submission stage). A fixed-shape artifact that always renders every section trains the reader to skim past a heading, including on the one instance where that heading matters — the same defect this document already names for agent Return Contracts that print "N/A" instead of omitting a section. Bounds also act as a size gate on the work itself: an artifact that cannot be described inside its bounds usually describes a change too large to review, not one too complex to summarise.

**How to check it holds**: Is a bound stated, and does a script check it? Count how many sections in a real instance carry only a placeholder. For any template, ask what fires each section — one with no trigger condition always renders. And check the shape underneath: if the artifact needs a long body to be navigable, the underlying change probably needed splitting.

---

## Lens 5 — Agent-Facing Prose Craft

Five properties, adapted from mattpocock/skills'
[`writing-for-agents`](https://github.com/mattpocock/skills/blob/main/skills/productivity/writing-for-agents/SKILL.md)
skill — its own reference for writing any document an agent consumes — applied here to
Sparkle's instruction surface specifically. This lens does not ask *should this passage
load at all*; that is Lens 1's question. It asks, given that a passage already sits in a
file some command or agent loads, whether it sits at the right place in that file and
whether every sentence in it earns its place.

### 1. A context pointer is judged by its wording, not its target

**Principle**: A context pointer — a `Read: ...` line, a skill description, a row in
`preflight.md` naming a doc — is judged by whether its wording gets the right reader to
the right material, not by whether the target file itself is well organized. A pointer
does two jobs: state what the material is, and name the distinct branches (cases) that
should trigger reaching it. Two pointers naming different words for the same branch are
one branch written twice, not two.

**Why**: The source skill calls a weakly worded pointer to a must-have target a variance
bug — sharpen the wording first, and inline the material only if sharpening fails.
Sparkle already runs the structural half of this well (`context/preflight.md`'s
per-step conditions, `${CLAUDE_PLUGIN_ROOT}/context/build-steps/step*.md`'s "read ONLY the
file for the step you are executing"), but a pointer's *wording* has never been the
audited thing on its own terms, separately from whether the target exists and resolves
(already covered by `scripts/reference-guard.sh`).

**How to check it holds**: For a pointer that always loads (a skill description, an
preflight row, a step-table cell), does its wording front-load the trigger word rather
than bury it in a subordinate clause? Does it name one branch per distinct case, or
repeat one case under two phrasings? For a `Read: ${CLAUDE_PLUGIN_ROOT}/context/...`
instruction, does the surrounding sentence say what is at the target and why to go
there, or just "see X"?

### 2. Information hierarchy: in-file step, in-file reference, or disclosed reference

**Principle**: Every passage sits at one of three tiers, ranked by how immediately the
agent needs it: **in-file step** (the ordered actions), **in-file reference** (rules or
facts consulted on demand — often a legitimately flat peer-set, which is a fine
arrangement, not a smell), or **disclosed reference** (pushed into a separate file,
reached by a pointer, loaded only when that pointer fires). The test for whether a
section has earned the third tier is branching: inline what every branch needs; push
behind a pointer what only some branches reach.

**Why**: Push too little down and the file's top bloats past what any single run needs;
push too much down and the agent never sees material it actually needed inline. Sparkle
already applies this instinctively — `context/build-steps/` is exactly the
disclosed-reference tier for `commands/build.md`'s per-step detail — but the
branching test itself (does *every* invocation need this, or only some) has not been the
stated criterion for a split; raw size has (the old Phase 4a's file-size cutoffs, now part
of `ROADMAP.md` Phase 11).

**How to check it holds**: For an in-file reference section over a screenful, does every
branch through this file need it, or only some? If only some, it belongs behind a
pointer regardless of length. For a section already behind a pointer, confirm the file
holding it keeps a concept's definition, rules, and caveats together (co-location)
rather than scattering them between the disclosed file and the file that loads it.

### 3. The no-op test

**Principle**: For any instruction sentence, ask whether it changes the model's behavior
versus what it would already do by default. If not, delete the whole sentence — not
trim it, not soften it, delete it.

**Why**: The test is model-relative, not reader-relative: two people disagreeing whether
a sentence is a no-op are really disagreeing about the model's default, and that is
settled by running the instruction, not by debating it. A no-op sentence still costs
load on every future read while producing nothing — the same tax Lens 1's Reduce
principle already names for a restated *fact*, applied here to an individual *sentence*
instead.

**How to check it holds**: For a candidate sentence, can you name the specific wrong
action the model would take without it? If not, it is a no-op candidate. Watch for the
weak-word version of the same defect: an instruction using a word too weak to beat the
default (`be thorough` when the agent is already thorough-ish) is a no-op wearing a
stronger word's clothes — the fix is a stronger word, not a longer sentence.

### 4. The negation pitfall

**Principle**: Steering by prohibition ("don't do X") drags the forbidden behavior into
the model's context and makes it *more* available, not less. State the positive target
instead ("do Y") so the banned behavior is never spoken. Reserve a bare prohibition for a
hard guardrail the positive framing genuinely cannot express, and even then pair it with
the positive target in the same sentence.

**Why**: A negation is a weak modifier riding on a strongly activated concept, and the
concept tends to win — instruction prose across `agents/` and `commands/` is dense with
imperatives, which makes this the single highest-leverage check in this lens: a "never
X" that could instead be phrased "always Y" is not a style nit, it is a live risk that
the sentence backfires on exactly the runs where it matters most.

**How to check it holds**: Grep an agent or command file for `never`, `don't`, `do NOT`,
`must not`. For each hit, can the same constraint be stated as what *to* do instead? If
yes, rewrite it positive. If the prohibition is a genuine hard guardrail (an irreversible
or unsafe action), confirm it is paired with the positive alternative in the same
breath, not left standing alone.

### 5. Leading words

**Principle**: A leading word is a compact, already-pretrained concept (`tight`,
`frontier`, `phase gate`) reused as the same token everywhere the behavior it names
applies — never re-explained in a full sentence each time it recurs. It anchors twice: in
the body, the agent reaches for the same behavior every time the word appears; in a
pointer, the shared word links the pointer to its target and makes the target more
reliably reached. A coined word can work, but only if defined clearly once — a made-up
term recruits no priors, so a pretrained word is worth reaching for first.

**Why**: A triad spelled out at three separate sites, or a pointer spending a full
sentence gesturing at one idea, is the same restatement Lens 1 already taxes — a leading
word collapses it to one token, paid once at definition and cheaply everywhere after.
The lever has a live failure mode worth naming here specifically: **`test seam`**
(`ROADMAP.md` Phase 50, not yet shipped) is Sparkle's own forward-looking worked
example — a token for "the boundary a test asserts at," borrowed from the source skill's
own `seam`. But bare `seam` was already taken: `ROADMAP.md` Phase 18/19 use capitalized
`Seam 1`–`4` for an unrelated concept (where Sparkle's own pipeline plugs into Story
Complete's engine). Two unrelated meanings on one token defeats the point of adopting
it, which is why Phase 50 settled on the two-word, lowercase `test seam` throughout
Sparkle's own prose rather than bare `seam` — a leading word only pays off if it recruits
one clean prior, and a colliding token recruits the wrong one.

**How to check it holds**: For a concept restated in full at more than one site, is there
a short, pretrained-recognizable word already carrying that meaning (in English, or in a
well-known engineering vocabulary)? If a candidate word already names something else in
this repo (check `ROADMAP.md` and the C4 glossary), it fails this check the way bare
`seam` did — pick a different word, or scope it the way `test seam` was scoped, rather
than let two meanings share one token.

---

## Lens 6 — Compounding: Ground, Close, Label

Three ways a harness earns the property that separates it from a tool: each task run
through it makes the next one go better. Lenses 1–5 ask whether a surface is *built*
soundly; this one asks whether the system it belongs to *learns*. A harness whose feedback
loops resolve on its own inference is not compounding — it is agreeing with itself, and the
agreement reads as progress.

This lens is the standing form of the decision rule `ROADMAP.md` Phase 22 — Outcome-based
evidence introduced and Phase 55 — Grounding the feedback loops asked to make roadmap-wide:
**offered two changes, prefer the one that raises the grounding ratio** — the share of
proceed/stop verdicts derived from an external observation rather than from a model's
conclusion.

### Ground — a verdict rests on an observation, not an inference

**Principle**: Where a gate decides whether work proceeds, its verdict is derived from
something outside the model's own conclusion wherever such a signal exists — a process that
ran and exited, a fact on disk or in git, a real DOM, a person who looked. Where the
verdict can only be judgment, it is named as judgment, not dressed as a check.

**Why**: Evidence classes, ordered by how hard they are to fake — `execution` ·
`filesystem/git` · `browser` · `human` · `runtime` · `inference` — are not interchangeable,
and a model asked to grade its own output grades it generously. When `ROADMAP.md` Phase 22
audited this, Sparkle's contact with the grounded classes was concentrated in a narrow band
around code execution: inside the build loop four of eight gates were genuinely grounded (TDD
RED, tests green, build/lint, commit-guard), while *deciding what to build* and *learning
whether it worked* ran almost entirely on inference. Some of that has moved since: Scout's
measurements and graph check (`scripts/scout-measure.sh`, `scripts/scout-graph-check.sh`) and
the taxonomy lint are scripts, `/sparkle:verify` runs the work the way a user would, and
`scripts/outcome-git.sh` asks git whether a closed task was reverted or its files fixed again. The
principle stands for what is left: spec quality, and which learnings were right. A gate that
infers where it could observe can be talked out of its verdict by the thing it is judging.

**How to check it holds**: For each gate on the surface, name the evidence class behind its
verdict. A gate outside the test loop whose class is `inference`, where a cheaper grounded
signal already exists and is being discarded, is the finding — not the absence of grounding
everywhere, which is sometimes unavoidable, but grounding left on the floor.

### Close — a signal with no reader is not a loop

**Principle**: Every signal the system requires itself to produce — a named dashboard or
log line, an E2E finding, a reflection dimension, a phase-gate outcome — is read back by
something downstream that can act on it. A mandate to emit a signal nothing consumes is
wired up or removed, not left standing as evidence of a loop that does not close.

**Why**: `context/observability-requirements.md` is a large context file loaded across the
plugin, and `commands/spec.md`'s checklist makes a task name its Observable Location — the exact
dashboard or log, not "in metrics" — yet nothing reads that field back (Phase 22). The reflection agent
used to rate Claude Code ecosystem effectiveness on every task (its "Dimension 2") and that
rating flowed nowhere, while the task learnings beside it flowed to `_learned/` (Phase 55).
Each looks like a working feedback loop until the reader is traced, and each costs load on
every run to maintain a connection that was never made. The rating was removed in 19.23.0,
with the reflection's "Learned Rules Applied" section and the capture's satisfaction
question, after a grep found no reader for any of them. (Phase 22's own worked example of this
principle — the E2E learning exclusion — is fixed: `commands/reflect.md` now reads the
E2E report back and `context/stages/reflection.md` treats its findings as eligible
Extractable Learnings source material.)

**How to check it holds**: For any artifact or signal a command emits, grep for what
mandates it, then grep for what loads it back. An empty second set is an open loop. A
signal generated and discarded is worse than one never required: it teaches the reader that
the system's own outputs are decorative, which discounts the outputs that are not.

### Label — promote a rule on outcome, not on salience

**Principle**: A learned rule graduates to something the system enforces only on evidence
that following it produced a better result. How often the rule was mentioned, and that it
has not yet expired, are not that evidence.

**Why**: the learning step (`context/learning.md`) increments a rule's `evidence_count` when an extracted learning
confirms an existing rule — an agent's report that the rule was in play, a measure of salience
rather than validity. A rule that is wrong but conspicuous outscores one that is right but quiet,
and the merge on higher `evidence_count` keeps the louder rule. The 90-day expiry of unreinforced
bullets compounds it: it selects for *unused*, not *wrong*, so a wrong-but-followed rule never
expires. (A `high-stakes` bullet is exempt from expiry and pruning, which guards the rare lesson,
not the count.) The learning step then raises a rule with `evidence_count` of 3 or more from
`low` to `medium` priority, and `ROADMAP.md` Phase 19 plans to turn such a rule into an enforced
check — the harness enforcing its own guesses. Phase 22 states the sequencing constraint this
principle generalizes: do not wire rule promotion to the validator until `evidence_count` has an
external signal, and it names the open fix, to rebase `evidence_count` on outcomes from
`scripts/outcome-git.sh`. Phase 88 goes the other way for rules a script could decide: it
classifies each learned rule `checkable` or `judgment`, so a rule a script could decide can later
be replaced by a check and retired (the classification is built; the proposal flow is not).

**How to check it holds**: For any promotion or reinforcement mechanism, ask what
increments the score — a verdict on the outcome from a person or a process, or an agent's
report that the rule was in play. For any expiry rule, ask what it selects for. If a rule
can become enforced with no grounded signal that it helped, the mechanism measures the
wrong thing.

---

## Applying these principles

1. **Pick the surface** — a file, a command, an agent, or the whole plugin.
2. **Run Lens 1 against it** if the concern is cost: check the largest or most-loaded pieces first (size × load frequency, not size alone), and check whether declared conventions are actually referenced by what they claim to govern.
3. **Run Lens 2 against it** if the concern is trust: work each of the seven principles as a standing question, using the checks above — grep for the specific pattern implied by each check rather than reasoning about what the codebase probably does.
4. **Run Lens 4 against it** if the concern is human cost: take one artifact a person actually reads to decide something — a PR body, a command's terminal output, a report — and ask what it makes them do that a script could have done for them.
5. **Run Lens 3 against it** if the concern is switching cost: for each host- or vendor-specific mechanic the surface relies on, confirm it is isolated behind a named seam, routed through one canonical lookup rather than copied as a literal, and — if it is a deliberate trade — declared as one in writing.
6. **Run Lens 5 against it** if the concern is instruction craft: for a passage some command or agent already loads, check that it sits at the right tier, front-loads its trigger word, steers by the positive target rather than the prohibition, and carries no sentence the model would already obey by default.
7. **Run Lens 6 against it** if the concern is whether the system learns: for each gate or feedback loop on the surface, name the evidence class behind its verdict, and trace whether the signal it emits is read back by anything that can act on it.
8. **Log findings against `ROADMAP.md`**, in the phase the finding matches (Phase 11 for Lens 1, Phase 106 for Lens 3, Phase 77 for Lens 4, Phase 22 and Phase 55 for Lens 6), not in this document. Lens 2's phases (2-3) and Lens 5's (26) are done, so a finding there opens a new phase.
9. **Know when a pass is done.** Returns on this kind of review decline predictably: broad passes find structural absences, narrower follow-ups find specific instances of the same absences, and eventually a targeted search mostly rediscovers findings already tracked. That's the signal a pass is complete — not a failure of the method. Stop, fix what's found, and return to it later once enough has changed to be worth re-checking.
