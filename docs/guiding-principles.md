# Sparkle — Harness Engineering Guiding Principles

**Status**: Active. Read it before a non-trivial change to `commands/`, `agents/` or `context/`, and before any audit of the plugin itself.

**Scope**: Six lenses for judging whether Sparkle's own prompts, agents and commands are engineered soundly. A lens is a standing question you hold a change up to. None of them asks "does this do the task". Five ask "is this built the way a harness at this scale should be built". The sixth asks "does running it make the next run better".

**Related**: [`ROADMAP.md`](../ROADMAP.md) holds the current findings against these principles. Phases 11, 15 and 27 cover context economy. Phase 106 covers vendor neutrality, Phase 77 covers reviewer load, and Phases 22 and 55 cover compounding. The agent-security phases (2-3) and Phase 26 (context economy and prose craft) are done. This document is the standard. The roadmap is the punch list against it. When a roadmap item lands, it moves to `CHANGELOG.md`, and this document does not change. A new lens is added when a new class of debt turns up. An existing lens is not rewritten when its findings land.

---

## Why these exist

A harness this size collects six kinds of debt that ordinary code review misses:

- Prompts and agents that work but cost more context than they need.
- Agents that work but hold more capability than their job needs.
- Designs that work only because they lean on one vendor's mechanics without saying so.
- Output that is correct but costs a human a lot of effort to check.
- Instructions an agent reads that do not change what it does.
- Feedback loops that look closed but resolve on the system's own guesses.

None of these shows up as a bug. Each shows up as risk, cost or switching cost that grows quietly. These principles describe what "sound" looks like on each axis. With them, a change or a review is checked against a standard instead of a feeling.

The context-economy lens and the reviewer-load lens are the same discipline aimed at different budgets. The context-economy lens rations the **model's** context. The reviewer-load lens rations the **human's** attention. The second is scarcer, and it was the only one nothing here measured until the reviewer-load lens existed.

---

## Founding choices

Five structural decisions come before the lenses and shape everything the lenses are applied to. They live here because they are rationale, not description. A reader who asks *why is Sparkle built like this* comes here. A reader who asks *what does Sparkle do* should not have to read past four Q&As to find out.

These are not tests to apply. They are settled choices. They are written down so that a change that contradicts one is recognised as a reversal, not made by accident.

**Why markdown commands, rather than code?** There is nothing to compile, so the edit-test loop is a file save. The people who use the commands can read and change them. Diffs review as prose. The file is its own documentation, so no second artifact needs to stay in sync. The cost is accepted on purpose: nothing type-checks a command file. That is why the Tier 0 gates in `scripts/` are real code (the agent-security lens: checks a script can answer run as a script). Tier 0 means checks that run as plain scripts, with no model.

**Why progressive context loading?** Progressive context loading means a command reads files only as its steps reach them. A command that loads everything pays for everything on every run. The model's attention also goes to material it does not need. Loading only what the current path needs cuts token cost and shortens the time to the first action. It keeps the agent on the problem in front of it. This is the context-economy lens's *Offload* applied to commands. It is why `context/` is a directory of small files, not a few large ones.

**Why subagent delegation?** A subagent is a helper Claude Code starts with its own fresh context. Delegation gives three wins that share one mechanism:

- A fresh context per agent means a long task cannot overflow the one it started in.
- Independent work can run side by side.
- An agent with one job and one set of inputs can be judged, improved or replaced on its own.

The context-economy lens's *Isolate* keeps this honest. Delegation pays only when the work moved out is larger than the context needed to describe it. That is why `context/subagent-dispatch.md` exists, instead of a general push to start agents.

**Why TDD enforcement?** A test written before the code is a specification. A test written after is a description of whatever got built. Writing it first makes the difference checkable. It catches defects while the author still holds the context, and it makes later refactoring safe enough to attempt. Running only the tests a change can affect keeps the fix loop fast and small (`context/affected-test-selection.md`). TDD alone does *not* prove the tests are any good. [`docs/quality-engineering-strategy.md`](quality-engineering-strategy.md) covers that gap and what closes it.

**What decides the shape of the harness?** The product's ontology (the things the product is about) names the nouns and shows where the natural seams are. A seam is a place where one part can be cut from another. The ontology does not say where a command, an agent or a gate belongs. Two other things decide that: how a person actually moves through the work, and where the work actually breaks.

So the stages follow the path someone walks (`spec → build → verify → close`), not the shape of the data. A gate earns its place by a failure it prevents, not by a tidy taxonomy. Suppose a command, agent or guard can only be justified by the ontology ("there is a Foo, so there should be a Foo agent"). That is the cue to ask which workflow it serves and which failure it stops.

---

## Context Economy: Reduce, Offload, Isolate

Three independent ways a harness keeps a model from holding more than it needs. Apply them in the order a real cut needs. First find the exposure that matters most, before trimming what is easiest to inspect. Then confirm what you found is real. Then decide whether the cut is free or a trade.

**Find the lever before you pull it.** A file's size is not its cost. Its cost is its size times how often it is loaded, and a grep cannot show the second number. Sparkle's context-economy work so far (Phase 11, Phase 26) was done by inspection. Tokens per session and per subagent are now recorded (`templates/claude_telemetry.py`). But *which context files a real session reads* is still not measured (`ROADMAP.md` Phase 15). Every cut below is sound on its own terms. None is provably the best one available until that measurement exists. Inspection finds real waste, but it cannot rank it.

**Then verify what the audit found.** An audit's own numbers are a claim until you re-derive them. A 2026-08-05 count of decorative box-drawing glyphs came from a locale bug that inflated the true figure about 7 times. `grep -P`'s Unicode classes silently fell back to byte matching under the `POSIX` locale. The wrong count stood until someone re-ran it under the right locale. Re-checking one number is cheaper than redoing an edit across forty files.

### Reduce — say less, without losing information

**Principle**: Every terseness convention the plugin declares is followed by the files it claims to govern. No file repeats the same content twice within itself. A fact about *behavior* has exactly one canonical source that other files point to. Behavior means what a check enforces, what a script does, or what a rule requires.

**Why**: A convention nobody references gives false confidence that a cost is controlled. Repeating content inside one file is pure waste, because the same tokens are paid twice on every load. Repeating a behavioral fact across files is worse. Each copy can go stale on its own, and a stale copy reads as authoritative until someone checks it against the code.

An example: on 2026-08-08 the commit guard's test-presence check was removed. The old claim "the guard enforces the TDD invariant" stayed in eight files. One agent's own instructions contradicted themselves, because each file had restated the claim instead of pointing at the one doc that was true.

Concreteness is still worth having, since a vague doc is useless. But it belongs in one place per fact, and everything else is a pointer. A tracked count is a fact like any other, and it can contradict the rule beside it. A documentation agent (since removed) once reported "Added N comments" as a completion signal while its own principles forbade over-documenting. The metric argued for the behavior the file existed to prevent.

**How to check it holds**:

- For any documented convention (a terseness rule, a batching rule), grep for how many of its named targets reference it.
- For any file over about 500 lines, check whether a template, example or instruction appears more than once.
- Check agent return contracts for fixed sections that print "N/A" instead of being left out. That is the same defect in another shape.
- For any claim about what a script does, grep for its key term across the repo. A key term is a check's letter or a flag. Each hit beyond the canonical source is a place the next refactor must remember to touch. It will not.
- For any completion signal or count an agent reports, check it against that agent's stated principles. A number that rises when the agent does what it is told not to do is not a neutral metric.
- Back a cut made by inspection with a durable check, or it regresses. `/sparkle:doctor`'s `context-weight` check turns a trim of a project's `CLAUDE.md` into an enforced ceiling (over 280 lines goes yellow). A reduction with no such gate is one edit away from coming back.

New prose states only what a competent reader would not already infer from the code or context. The reader is a human for a comment, and a capable model for an instruction. Restating it is a tax paid on every future read.

### Offload — keep information out of the prompt, not just short within it

**Principle**: State lives on disk or in git and is re-read on demand. It is not carried through the conversation longer than the step that needs it. A subagent's detailed output lives in a written file, and the parent holds only a summary.

**Why**: Context that could be a file reference but is inline text pays its cost on every later turn, not once.

**How to check it holds**:

- Confirm state is saved at boundaries (phase start and end), not reprinted every step.
- Confirm a subagent that produces a long report writes it to a file and returns a summary.
- For any file read into context, ask whether a script could give the same answer without holding the file at all.
- For any conditional load (a section that applies to only some runs), confirm the "does not apply" case can be decided without the read. `context/preflight.md` § When a step does not apply names each step's condition. A full read that ends in "nothing to do here" fails this check.

### Isolate — delegate token-heavy or mechanical work, but only when it pays for itself

**Principle**: A subagent exists because it removes more parent turns than it adds, not because a file or a step is long. Justify new decomposition by that measurement, not by inspection. The same rule covers any change that trades capability for tokens: a higher or lower effort level, a firm rule rewritten as judgment, or a model moved to a cheaper tier. Each is a bet against quality, and a bet needs a baseline to check against.

**Why**: Splitting work up and picking a tier have opposite economics. Multi-agent systems use about 15 times the tokens of a chat. A single agent uses about 4 times ([Anthropic, *How we built our multi-agent research system*](https://www.anthropic.com/engineering/multi-agent-research-system)). That extra spend is wasted when the work is not independent enough to summarize cheaply on return. Isolating the wrong thing is a net loss dressed up as good architecture.

The same failure appears without any new agent. `/sparkle:auto-build` shipped a fourth orchestration tier on an argument by analogy from one measured result. Its own roadmap entry said "projected, not yet benchmarked". It was later removed having never been measured. A trade that ships before its baseline exists is not provably a win by the time anyone learns it was not.

**How to check it holds**: Compare a command with no subagent dispatches against already-isolated work of the same shape elsewhere in the plugin. Mechanical, multi-step, well-defined work is a good candidate. A single long judgment call is not. A proposal for a new agent should name the turns-removed measurement it rests on. Otherwise, record it as a candidate pending that measurement and do not build it. Ask the same question before any other capability trade: what is this checked against, and does that baseline exist yet? If not, the trade waits.

---

## Agent-Security Posture

Seven properties, adapted from how production support-agent systems are built, and applied here to a coding harness. Each is a standing question to hold every command and agent to. None is a one-time checklist.

### Domain routing is deterministic, or explicitly not attempted

**Principle**: Sometimes a request could go to more than one specialized path. Make the routing decision from state, config or schema wherever you can. Deterministic means a given input always gives the same answer. Do not leave the model to guess when a checkable signal exists. Where no router exists at all, that is a stated design choice, not an unexamined gap.

**Check**: Does a dispatch or inference table key off checkable state (git status, task phase), or off a free-text guess at intent? Either can be correct. The finding worth recording is which one it is, and whether that was decided on purpose.

### Every agent's tool grant matches its job

**Principle**: An agent gets the tools its task requires and no more. A limit stated only in prose ("read-only", "do not modify X") is not a limit. It is a request the model can fail to honor. Back it with a real tool-level limit wherever the platform supports one.

**Check**: Does a per-agent tool allow-list exist, and is it used? Some agents have an inherently narrow job: pure research or reading, browser automation against live state, or anything described as read-only or write-scoped. Does the granted tool set match that description, or is it the same full grant every other agent gets by default?

### Tool interfaces are safe by construction, not by the model remembering to be careful

**Principle**: Anything the harness already knows, or can compute deterministically, is given to the model, never requested from it. Anything the model must assemble into a shell command, file path or identifier is built through a hardened, reusable interface, not freehand string building.

**Check**: Look for hardcoded values that should come from the runtime. A good example is an identity pulled from `git config` instead of asked of the model. Look for free-text user input that flows into a shell command as a quoted string. A heredoc or escaped argument is safer. The quoted string is a real injection surface. Look for path or command building repeated as prose in an agent's instructions instead of wrapped in one script.

### Checks a script can answer run as a script

**Principle**: Suppose two competent reviewers would always agree on an answer. Then it is not judgment. It is a check that should fail closed as code. Fail closed means any doubt counts as a failure. Do not ask the model, in prose, to notice and report it. A gate that ships with an override flag is not a gate.

**Check**: For any guard-shaped prose (a safety scan, a pattern list, a format validator), could it be a script? Does a similar script already exist in the plugin to copy? For any script-backed gate, does it accept a skip or override flag? If so, is that justified in writing, or left as an oversight?

### Severity determines urgency, not just iteration count

**Principle**: A high-severity finding or an unusual outcome reaches a human at once. Retry loops and iteration budgets are for ordinary failures. They are not a substitute for escalation when something is unusual enough to warrant it.

**Check**:

- Do escalation rules key only on retry count or a generic "something is wrong" trigger, with nothing that fast-tracks a severe case?
- For unattended multi-step runs, is there a circuit breaker for an unusually large blast radius mid-run? Blast radius is how much a mistake can damage. Or does the run always go to the end, however odd it looks partway?
- Does the good pattern hold somewhere in the plugin? An example is a destructive local action that needs an interactive confirm, and not only a doc that says it does.

This principle gives false alarms if you check only gaps and never the working examples.

### A capability's scope matches the evidence behind it

**Principle**: A capability ships as broadly as it has been shown to be reliable, not as broadly as it was designed to be. Unproven capability defaults to reduced autonomy or an opt-in path until it has evidence.

**Check**: Do a feature's own design notes call it unproven or unbenchmarked, while it still runs as the default path with no fallback? That admission failing to change how the capability ships is the tell.

### Human-in-the-loop cadence matches run length and blast radius

**Principle**: Set a run's checkpoint cadence by how long it runs unattended and how hard its actions are to undo. Do not assume it is safe because the model did well in a supervised session. Cadence here means how often a human checks in. Staying in the loop on every decision is a different mode from a multi-phase run that proceeds without pausing. Good results in one mode do not carry over to the other. A harness that runs the second mode must build the checkpoints back in on purpose.

**Why**: Reliability under active supervision is not evidence the same reliability holds when nobody is watching. The two modes remove different amounts of safety net, and the harness, not the model, has to close that gap. This is Principle 4's logic applied to *when a human sees the work*. Principle 4 says a check a script can answer should not be asked of the model. A run that reports only at the end has pushed every checkpoint to the point where changing course costs the most.

**Check**: For any multi-step or multi-phase autonomous workflow, is there a checkpoint between steps, or does it run start to finish before a human sees anything? Is there a circuit breaker for an unusual blast radius mid-run? Does a high-severity finding reach a human at once, or does it wait behind the same retry budget as a trivial one? Can a reduced-cadence mode be configured at all, or is "no pause" the only option?

---

## Vendor Neutrality: Isolate, Route, Declare

Sparkle ships as a Claude Code plugin. Some of that coupling is a deliberate, load-bearing performance win, not a defect. This lens does not ask "is Sparkle vendor-neutral". It asks "is every place Sparkle depends on one vendor's mechanics known, named and confined to one seam".

The context-economy lens asks the same of a behavioral fact: does it have one canonical source, or many that can drift? An unexamined dependency is not cheaper than an examined one. It is only cheaper until the day something must change. Then it is a rediscovery project instead of a read.

### Isolate — a host-specific behavior lives behind one named seam

**Principle**: Sometimes the plugin's correctness depends on one host's mechanics: a tool's scheduling or backgrounding rules, a hook event's firing contract, or a caching strategy tied to one provider. Document that dependency in exactly one file that says "this is the seam". Every other file that relies on it points there. None re-derives or silently assumes the behavior.

**Why**: `context/subagent-dispatch.md` already does this well for one case. It names Claude Code's background-by-default behavior for the Agent and Task tools ([Claude Code docs](https://code.claude.com/docs/en/sub-agents#run-subagents-in-foreground-or-background)). It also explains why Sparkle sets no foreground flag and proves each finish with a hook instead. That is what a found seam looks like.

Most of the plugin's other host coupling is written down nowhere. It is only how things are done. A future port, or a change in Claude Code, has to rediscover each one by reading code, not by reading a list.

**How to check it holds**: Take any file whose instructions would silently break under a different scheduling model, hook system or caching mechanism. Does it say so and point at a canonical seam doc, or does it work today by assumption? Grep for host-specific tool names, hook event names and scheduling assumptions (`run_in_background`, `subagent_type`) outside `context/subagent-dispatch.md`. Confirm each hit is a reference, not a new unlinked assumption.

### Route — vendor-specific literals have one lookup, not many inline copies

**Principle**: A string that names something about the vendor or host has exactly one canonical mapping that the rest of the plugin reads. Examples are a model tier (`"sonnet"`, `"opus"`, `"haiku"`), a plugin-root path variable (`${CLAUDE_PLUGIN_ROOT}`) and a hook event name. This is the context-economy lens's "Reduce" rule applied to vendor-naming literals.

**Why**: `context/model-selection-strategy.md` is the stated source for model-tier reasoning. But the literals `sonnet`, `opus` and `haiku` are typed straight into every agent's frontmatter. Frontmatter is the settings block at the top of a markdown file. They also appear as bare words about 66 times across 31 files of `commands/`, `agents/` and `context/`. They are not read from that table. `${CLAUDE_PLUGIN_ROOT}` appears as a raw literal 536 times across 97 files (`git grep -o`, 2026-11-12, over `commands/`, `agents/`, `context/`, `scripts/`, `hooks/`, `templates/`, `skills/` and `tools/`).

Neither is wrong to use. But a plugin with one lookup for "which tier does this agent run at" swaps vendors by editing one table. A plugin that copies the literal dozens of times must find and judge each copy.

**How to check it holds**: Grep for a vendor-tier literal or a host-specific template variable. Count the files that use it outside its canonical source. A high, unrouted count is the finding. It need not be zero to be sound, but every hit should trace to "read from the table", not "typed here on its own".

### Declare — a deliberate vendor trade says so, in writing, at the point it is made

**Principle**: Sometimes Sparkle knowingly trades portability for a real win: one vendor's prompt-caching mechanics, one tool's blocking-dispatch contract, or one host's Skills or hooks feature. Write that trade down as a decision, next to the code that makes it. Do not leave a future reader to infer it from the fact that it would break elsewhere.

**Why**: `context/cacheable-prompt-layout.md` puts the stable part of a prompt first. That is real cost and latency work tuned to Anthropic's prompt caching. It is exactly the kind of coupling this plugin *should* take. The failure this principle guards against is not taking the trade. It is taking it silently. Then a later reader, or a port, cannot tell "vendor-specific by considered design" from "vendor-specific because nobody thought about it". The two look identical in the code and cost very different amounts to discover.

**How to check it holds**: Take a file that would need to change under a different model vendor or harness. Does the file, or its canonical seam doc, say *why* the coupling exists and what it buys? That is a recorded trade. A coupling with no rationale at all is the debt this lens exists to surface.

---

## Reviewer Load: Route, Prove, Bound

The context-economy lens rations the model's context. This lens rations the human's attention, which is scarcer. It applies to any artifact a person reads to decide something: a PR body, a command's terminal output, a doctor report or an options analysis.

The governing asymmetry is that **an agent-written artifact has no track record to draw on.** A colleague's work earns provisional trust from history. An agent's work earns none. So the artifact itself has to carry the evidence a reputation would carry. That is not politeness. It is why "trust me, tests pass" is a weaker sentence from an agent than from a person.

### Route — spend the agent's recall on directing attention

**Principle**: An agent knows things about its own output that a human author would never bother to record. It knows which files it edited by hand and which it changed mechanically. It knows which hunks carry a decision, where it was least sure, and what it did not check. Spend that knowledge telling the reader where to look. Do not leave it for them to reconstruct.

**Why**: A reader's first question about any large artifact is "where do I need to concentrate?" The producer can answer it exactly. The consumer can only answer it by reading everything. Leaving it unanswered hands the most expensive work in the review to the person least able to do it cheaply. A 103-file diff where 330 lines carry every decision is either a ten-minute review or a two-hour one. The difference is one paragraph the author could have written for free.

**How to check it holds**: For any artifact over a screenful, is there an explicit reading order, and is it **computed, not asserted**? A hand-typed "the important files are..." is a claim that drifts. One derived from the diff is a fact. Check whether the artifact says what can be **skipped** and what makes skipping safe. Routing that only adds emphasis and never subtracts has not reduced anything.

### Prove — settle a claim before a human reads it, rather than presenting it for checking

**Principle**: A script settles anything it can before the artifact reaches a person. What is left is stated so the reader can test it: the command and its result, not the conclusion. A claim the reader must check by hand is work that was moved, not removed.

**Why**: This is the agent-security lens's principle "Checks a script can answer run as a script" applied to the reader's time. `CI: pending`, typed by an author, is a hand-kept copy of `gh pr checks`. `/sparkle:go` had the same defect in a hand-kept routing table. It now asks the plan view and the PR's real checks. A decorative field also teaches the reader that all fields are decorative. **A confident claim with nothing behind it costs more trust than an honest gap.** The reader must now allow for the chance that any claim is decorative.

**How to check it holds**: Does every factual claim name the command or artifact that settles it? Is any derived field (a path list, a risk class, a status) typed by hand where the tool already knows it? Is there a section stating what the work does **not** prove, with the largest untested claim first? An artifact with no stated limits is either trivial or unexamined, and the reader cannot tell which.

### Bound — an unbounded artifact is an unread one

**Principle**: Every human-facing artifact declares a size, and something enforces it. A section that carries no information in a given case is **left out, not filled with "N/A"**.

**Why**: Length is neither free nor neutral. Description length is one of the factors that most shapes how long a pull request waits for review. At the submission stage it carries the most weight ([Zhang et al., *Pull request latency explained*, ESE 2022](https://doi.org/10.1007/s10664-022-10143-4), per its abstract). A fixed-shape artifact that always renders every section trains the reader to skim past a heading, even on the one case where it matters. Agent return contracts that print "N/A" have the same defect. Bounds also act as a size gate on the work.

An artifact that cannot be described inside its bounds usually describes a change that is too large to review. It is rarely one that is too complex to summarise.

**How to check it holds**: Is a bound stated, and does a script check it? Count how many sections in a real case carry only a placeholder. For any template, ask what fires each section. A section with no trigger condition always renders. Also check the shape underneath. If the artifact needs a long body to be navigable, the change probably needed splitting.

---

## Agent-Facing Prose Craft

Five properties, adapted from mattpocock/skills'
[`writing-for-agents`](https://github.com/mattpocock/skills/blob/main/skills/productivity/writing-for-agents/SKILL.md)
skill. It is that project's own reference for writing any document an agent reads. This lens applies it to Sparkle's instruction files. It does not ask *should this passage load at all*, which is the context-economy lens's question. Given that a passage already sits in a file some command or agent loads, it asks two things. Is the passage in the right place in that file? Does every sentence in it earn its place?

### A context pointer is judged by its wording, not its target

**Principle**: A context pointer is a `Read: ...` line, a skill description, or a row in `preflight.md` naming a doc. Judge it by whether its wording gets the right reader to the right material. Do not judge it by how well the target file is organized. A pointer does two jobs. It says what the material is, and it names the distinct cases that should trigger reaching it. Two pointers that use different words for the same case are one case written twice, not two.

**Why**: The source skill calls a weakly worded pointer to a must-have target a variance bug. Sharpen the wording first. Inline the material only if sharpening fails. Sparkle already does the structural half well. `context/preflight.md` has per-step conditions, and `context/build-steps/step*.md` say "read ONLY the file for the step you are executing". But a pointer's *wording* has never been audited on its own terms, apart from whether the target exists and resolves (`scripts/reference-guard.sh` covers that).

**How to check it holds**: Take a pointer that always loads, such as a skill description, a row in `context/preflight.md` (the steps every command runs first) or a step-table cell. Does its wording put the trigger word first, or bury it in a subordinate clause? Does it name one case per distinct situation, or repeat one case in two phrasings? For a `Read: ${CLAUDE_PLUGIN_ROOT}/context/...` instruction, does the sentence say what is at the target and why to go there, or only "see X"?

### Information hierarchy: in-file step, in-file reference, or disclosed reference

**Principle**: Every passage sits at one of three tiers, ranked by how soon the agent needs it:

- **In-file step:** the ordered actions.
- **In-file reference:** rules or facts looked up on demand. A flat set of peers here is a fine arrangement, not a smell.
- **Disclosed reference:** pushed into a separate file, reached by a pointer, and loaded only when that pointer fires.

The test for whether a section has earned the third tier is branching. Keep inline what every branch needs. Push behind a pointer what only some branches reach.

**Why**: Push too little down and the top of the file bloats past what any single run needs. Push too much down and the agent never sees material it needed inline. Sparkle already does this by instinct. `context/build-steps/` is the disclosed-reference tier for `commands/build.md`'s per-step detail. But the branching test itself (does *every* run need this, or only some) has not been the stated rule for a split. Raw size has been (the old Phase 4a file-size cutoffs, now part of `ROADMAP.md` Phase 11).

**How to check it holds**: Take an in-file reference section longer than a screen. Does every branch through the file need it, or only some? If only some, it belongs behind a pointer, however short. Take a section already behind a pointer. Confirm the file that holds it keeps a concept's definition, rules and caveats together. They should not be scattered between that file and the file that loads it.

### The no-op test

**Principle**: For any instruction sentence, ask whether it changes the model's behavior from what it would do by default. If not, delete the whole sentence. Do not trim it or soften it.

**Why**: The test is relative to the model, not to the reader. Two people who disagree on whether a sentence is a no-op are really disagreeing about the model's default. Running the instruction settles that, and debate does not. A no-op sentence costs load on every future read and produces nothing. It is the same tax the context-economy lens's Reduce principle names for a repeated *fact*, applied to one *sentence*.

**How to check it holds**: For a candidate sentence, can you name the specific wrong action the model would take without it? If not, it is a no-op candidate. Watch for the weak-word version of the same defect. An instruction with a word too weak to beat the default is a no-op in a stronger word's clothes. `be thorough` is one, when the agent is already thorough-ish. The fix is a stronger word, not a longer sentence.

### The negation pitfall

**Principle**: Steering by prohibition ("don't do X") pulls the forbidden behavior into the model's context and makes it *more* available, not less. State the positive target ("do Y") so the banned behavior is never spoken. Keep a bare prohibition for a hard guardrail that the positive framing cannot express. Even then, pair it with the positive target in the same sentence.

**Why**: A negation is a weak modifier on a strongly active concept, and the concept tends to win. Instruction prose across `agents/` and `commands/` is full of imperatives, so this is the check with the most effect in this lens. A "never X" that could be phrased "always Y" is not a style nit. It is a live risk. The sentence can backfire on exactly the runs where it matters most.

**How to check it holds**: Grep an agent or command file for `never`, `don't`, `do NOT` and `must not`. For each hit, can the same limit be stated as what *to* do instead? If so, rewrite it. Suppose the prohibition is a true hard guardrail, such as an irreversible or unsafe action. Confirm it comes with the positive alternative in the same breath and does not stand alone.

### Leading words

**Principle**: A leading word is a compact, already-known concept (`tight`, `frontier`, `phase gate`). Reuse it as the same token everywhere the behavior it names applies. Do not re-explain it in a full sentence each time. It anchors twice:

- In the body, the agent reaches for the same behavior every time the word appears.
- In a pointer, the shared word links the pointer to its target and makes the target more likely to be reached.

A coined word can work, but only if you define it clearly once. A made-up term brings no prior meaning with it, so a word the model already knows is worth reaching for first.

**Why**: A triad spelled out at three sites is the same repetition the context-economy lens already taxes. So is a pointer that spends a full sentence gesturing at one idea. A leading word collapses it to one token, paid once at definition and cheaply after.

The lever has a live failure mode. **`test seam`** (`ROADMAP.md` Phase 50, not yet shipped) is Sparkle's own forward-looking example. It means the boundary a test asserts at, borrowed from the source skill's own `seam`. But bare `seam` was already taken. `ROADMAP.md` Phase 18/19 use capitalized `Seam 1` to `Seam 4` for an unrelated idea: where Sparkle's pipeline plugs into Story Complete's engine. Two unrelated meanings on one token defeats the point. That is why Phase 50 settled on the two-word, lowercase `test seam` throughout Sparkle's prose. A leading word pays off only if it brings one clean prior meaning.

**How to check it holds**: Take a concept restated in full at more than one site. Is there a short, well-known word that already carries that meaning, in English or in common engineering vocabulary? If a candidate word already names something else in this repo (check `ROADMAP.md` and the C4 glossary), it fails the way bare `seam` did. Pick a different word, or scope it as `test seam` was scoped. Do not let two meanings share one token.

---

## Compounding: Ground, Close, Label

Three ways a harness earns the property that separates it from a tool: each task run through it makes the next one go better. The first five lenses ask whether a surface is *built* soundly. This one asks whether the system it belongs to *learns*. A harness whose feedback loops resolve on its own guesses is not compounding. It is agreeing with itself, and the agreement reads as progress.

This lens is the standing form of a decision rule. `ROADMAP.md` Phase 22 (Outcome-based evidence) and Phase 55 (Grounding the feedback loops) set it out for the roadmap. **Offered two changes, prefer the one that raises the grounding ratio.** That ratio is the share of proceed-or-stop verdicts that come from an outside observation, not from a model's conclusion.

### Ground — a verdict rests on an observation, not an inference

**Principle**: Where a gate decides whether work proceeds, derive its verdict from something outside the model's own conclusion wherever such a signal exists. Examples are a process that ran and exited, a fact on disk or in git, a real DOM, or a person who looked. Where the verdict can only be judgment, name it as judgment. Do not dress it as a check.

**Why**: Evidence comes in classes, ordered by how hard each is to fake: `execution`, `filesystem/git`, `browser`, `human`, `runtime` and `inference`. They are not interchangeable. A model asked to grade its own output grades it generously.

When Phase 22 audited this, Sparkle's grounded checks clustered around code execution. Inside the build loop, four of eight gates were truly grounded: TDD RED, tests green, build and lint, and commit-guard. But *deciding what to build* and *learning whether it worked* ran almost entirely on inference.

Some of that has moved since:

- Scout's measurements and graph check (`scripts/scout-measure.sh`, `scripts/scout-graph-check.sh`) and the taxonomy lint are scripts.
- `/sparkle:verify` runs the work the way a user would.
- `scripts/outcome-git.sh` asks git whether a closed task was reverted or its files fixed again.
- The commit hook now proves RED then GREEN from recorded test runs (`commit-guard.sh`'s `tests-proven` check). The proof no longer rests on the agent saying so.

The principle still applies to what is left: spec quality, and which learnings were right. A gate that infers where it could observe can be talked out of its verdict by the thing it judges.

**How to check it holds**: For each gate on the surface, name the evidence class behind its verdict. The finding is a gate outside the test loop whose class is `inference`, where a cheaper grounded signal already exists and is being thrown away. The finding is not the lack of grounding everywhere, which is sometimes unavoidable. It is grounding left on the floor.

### Close — a signal with no reader is not a loop

**Principle**: Something downstream reads back every signal the system requires itself to produce, and can act on it. Signals include a named dashboard or log line, an E2E finding, a reflection dimension and a phase-gate outcome. A rule to emit a signal that nothing reads is either wired up or removed. It does not stay as proof of a loop that does not close.

**Why**: `context/observability-requirements.md` is a large context file loaded across the plugin. `commands/spec.md`'s checklist makes a task name its Observable Location, the exact dashboard or log and not "in metrics". Yet nothing reads that field back (Phase 22). Another case: the reflection agent used to rate Claude Code ecosystem effectiveness on every task, and that rating flowed nowhere. The task learnings beside it did flow to `_learned/` (Phase 55).

Each looks like a working feedback loop until you trace the reader. Each costs load on every run to maintain a connection that was never made. The rating was removed in 19.23.0, with the reflection's "Learned Rules Applied" section and the capture's satisfaction question. A grep had found no reader for any of them. The reflection agent itself is gone now. `/sparkle:reflect` writes the reflection in the session.

Phase 22's own worked example of this principle, the E2E learning exclusion, is fixed. `commands/reflect.md` now reads the E2E report back. `context/stages/reflection.md` treats its findings as eligible Extractable Learnings material.

**How to check it holds**: For any artifact or signal a command emits, grep for what requires it. Then grep for what loads it back. An empty second set is an open loop. A signal generated and discarded is worse than one never required. It teaches the reader that the system's own outputs are decorative, which discounts the outputs that are not.

### Label — promote a rule on outcome, not on salience

**Principle**: A learned rule graduates to something the system enforces only on evidence that following it gave a better result. How often the rule was mentioned, and that it has not yet expired, are not that evidence.

**Why**: The learning step (`context/learning.md`) raises a rule's `evidence_count` when an extracted learning confirms an existing rule. That count comes from an agent's report that the rule was in play. It measures salience, not validity. A rule that is wrong but conspicuous outscores one that is right but quiet. When two files merge, the higher `evidence_count` wins, so the louder rule stays.

The 90-day expiry of unreinforced bullets makes it worse. It selects for *unused*, not *wrong*, so a wrong-but-followed rule never expires. A `high-stakes` bullet is exempt from expiry and pruning. That protects the rare lesson, not the count.

The learning step then raises a rule with `evidence_count` of 3 or more from `low` to `medium` priority. `ROADMAP.md` Phase 19 plans to turn such a rule into an enforced check, so the harness would be enforcing its own guesses. Phase 22 states the order that follows. Do not wire rule promotion to the validator until `evidence_count` has an outside signal. Its open fix is to rebase `evidence_count` on outcomes from `scripts/outcome-git.sh`.

Phase 88 goes the other way for rules a script could decide. It labels each learned rule `checkable` or `judgment`, so a checkable rule can later be replaced by a check and retired. The labels are built. The proposal flow is not.

A learned rule now reaches agents only through the rolling learning PR. A person reads each rule change there, with a `REVIEW: learned rules` line, before it takes effect. That puts a human check between the count and the enforcement. It does not make the count mean more.

**How to check it holds**: For any promotion or reinforcement mechanism, ask what raises the score. Is it a verdict on the outcome from a person or a process, or an agent's report that the rule was in play? For any expiry rule, ask what it selects for. If a rule can become enforced with no grounded signal that it helped, the mechanism measures the wrong thing.

---

## Applying these principles

1. **Pick the surface**: a file, a command, an agent or the whole plugin.
2. **Run the context-economy lens** if the concern is cost. Check the largest or most-loaded pieces first (size times load frequency, not size alone). Check that declared conventions are referenced by what they claim to govern.
3. **Run the agent-security lens** if the concern is trust. Work each of the seven principles as a standing question, using the checks above. Grep for the specific pattern each check implies. Do not reason about what the codebase probably does.
4. **Run the reviewer-load lens** if the concern is human cost. Take one artifact a person reads to decide something, such as a PR body, a command's terminal output or a report. Ask what it makes them do that a script could have done for them.
5. **Run the vendor-neutrality lens** if the concern is switching cost. Take each host or vendor mechanic the surface relies on. Confirm it sits behind a named seam and is routed through one canonical lookup, not copied as a literal. If it is a deliberate trade, confirm it is declared in writing.
6. **Run the prose-craft lens** if the concern is instruction craft. For a passage some command or agent already loads, check that it sits at the right tier and puts its trigger word first. Check that it steers by the positive target and not the prohibition. Check that it holds no sentence the model would obey by default.
7. **Run the compounding lens** if the concern is whether the system learns. For each gate or feedback loop on the surface, name the evidence class behind its verdict. Trace whether anything that can act on the signal reads it back.
8. **Log findings against `ROADMAP.md`**, in the phase the finding matches. Use Phase 11 for context economy, Phase 106 for vendor neutrality, Phase 77 for reviewer load, and Phases 22 and 55 for compounding. Do not log them in this document. The agent-security phases (2-3) and the prose-craft phase (26) are done, so a finding there opens a new phase.
9. **Know when a pass is done.** Returns on this kind of review decline in a predictable way. Broad passes find structural gaps. Narrower follow-ups find specific cases of the same gaps. Eventually a targeted search mostly finds what is already tracked. That is the sign a pass is complete, not a failure of the method. Stop, fix what you found, and come back once enough has changed to be worth re-checking.
