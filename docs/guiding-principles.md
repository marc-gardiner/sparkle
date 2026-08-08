# Sparkle — Harness Engineering Guiding Principles

**Status**: Active reference
**Date**: 2026-08-08
**Author**: Synthesis of two audit passes run against Sparkle's own `commands/`, `agents/`, `context/`, and `scripts/` in one session
**Related**: [`ROADMAP.md`](../ROADMAP.md) Phase 4/6b/13d (context economy findings), Phase 19 (agent-security findings) — this document is the *method*; the roadmap phases are the *findings*. Do not duplicate findings back into this file as they're fixed — update the checklist instead, the same way `CHANGELOG.md` absorbs `ROADMAP.md`'s completed items rather than the reverse.
**Scope**: Two lenses for judging whether Sparkle's own prompts, agents, and command surface are engineered soundly — independent of whether any given feature works. Neither lens asks "does this accomplish the task"; both ask "is this built the way a harness at this scale should be built." Written so a future pass can re-run the same method without re-deriving it.

---

## Executive Summary

This session ran two audits against Sparkle itself, not against a project Sparkle builds:

1. **Context economy** — is context actively kept small (Reduce), pushed out of the prompt onto disk/git (Offload), and delegated to sub-agents for token-heavy work (Isolate)?
2. **Agent-security posture** — is each agent scoped to the tools its job needs, are gates that can be checked mechanically actually checked mechanically, are tool interfaces designed so the model can't get identity or shell-escaping wrong, and does anything reach a human before it needs to rather than only after?

Fifteen-plus findings came out of the second lens alone, logged in `ROADMAP.md` Phase 19. The point of this document is not those findings — it's the two checklists that produced them, so the next reassessment starts from a method instead of a blank page.

**A signal worth keeping**: leverage on this kind of audit declines predictably. Round 1 of the agent-security pass found *structural absences* (nothing anywhere does X). Round 2 found the *sharpest instances* of those absences. Round 3 needed narrower, more specific searches to find anything new, and one candidate finding turned out to already be tracked (`ROADMAP.md` Phase 16d). That's the stopping signal: **when a targeted search mostly re-surfaces already-known items, the audit has paid for itself — stop finding, start fixing.** Don't force a next round past that point; re-run the checklist below fresh later instead, once enough has changed to be worth re-checking.

---

## Lens 1 — Context Economy: Reduce, Offload, Isolate

Three ways a harness controls how much a model has to hold in its head at once. All three are already deliberate design goals in Sparkle (`context/output-token-discipline.md`, `context/batched-context-loading.md`, the sub-agent roster) — the audit question is never "does this exist," it's "is it applied everywhere it claims to be."

### Reduce — actively shrink what's in context

**Ask**: Does this file/agent say less than it currently says, without losing information?

- Is there a documented terseness convention (`output-token-discipline.md`-shaped), and does it name specific targets? **Then grep for how many of those targets actually reference it.** A lever that's written down but not wired in is worse than no lever — it creates false confidence that the problem is handled.
- Do agent Return Contracts print fixed-shape sections even when most fields are "N/A"? Compressible reports should compress to a status line plus the fields that vary, not a full template with blanks filled in.
- Does a single file restate the same block more than once (an example, then the same example again as "the" canonical version)? Loaded-whole files pay for every restatement on every invocation.
- Size × load-frequency, not size alone. A 200-line file loaded by every command costs more than a 900-line file loaded once a month. Rank candidates for trimming by exposure, not raw line count.

### Offload — move information out of the prompt entirely

**Ask**: Does this have to be held in the model's working context, or could it live on disk/in git and be re-read on demand?

- Is state checkpointed to a file at boundaries (phase start/end) rather than reprinted every step? Sparkle's own answer is git-backed task files — check whether every command actually uses that pattern or whether some still thread state through the conversation.
- Is a sub-agent's full output relayed back into the parent's context, or does the parent get a short summary while the detail lives in a written artifact? A reviewer that returns 900 tokens of prose every iteration is offloading nothing.
- Would a deterministic script produce the same answer as a model reading and reasoning over a file? If yes, the file's content is being held in context to support a computation a script could do without holding anything.

### Isolate — delegate token-heavy or mechanical work to a sub-agent

**Ask**: Is there a well-defined, mechanical, multi-step piece of work still running inline in the parent conversation that has the same shape as work already isolated elsewhere?

- Look for commands with zero `Agent`/`Task` dispatches. Compare what they do against what already-isolated agents do (a glossary-merging agent exists — does another command do file-merging inline instead of dispatching something similar?).
- Isolating is not free — it costs a spawn hop and (per Sparkle's own `docs/performance-optimization-2.0.md`) can run ~15× the tokens of doing it in-context if the work isn't independent enough to summarize cheaply on return. **The gate is "does a sub-agent remove more parent turns than it adds," not "is this file long."** Don't recommend a new agent without that measurement; flag it as a candidate pending the measurement instead (see Sparkle's own `ROADMAP.md` Phase 13d for the metric).

---

## Lens 2 — Agent-Security Posture

Six properties borrowed from how production support-agent systems are built, applied here to a coding harness instead of a customer-facing one. Each is a question to ask about *every* command and agent, not a one-time pass over a handful of files.

### 1. Domain routing
**Ask**: When a request could plausibly go to more than one specialized path, is the routing decision made deterministically (state, config, a schema) or does the model have to infer it, and is there a single front door or does the user have to already know which entry point to use?
**Check for**: an inference/dispatch table and whether it keys off *state* (git status, task phase — checkable) or *intent* (free-text classification — not checkable the same way). Neither is automatically wrong; a coding harness routing by workflow stage is a legitimate different shape from a support system routing by topic. The finding worth recording either way is *which one this is*, explicitly, so it isn't mistaken for an oversight later.

### 2. Bounded tool access
**Ask**: Does each agent's tool grant match what its job actually needs, or does every agent get the full tool surface by default?
**Check for**: a per-agent tool allow-list mechanism (Claude Code supports one; verify whether it's used or only available). Then check specific high-risk roles by hand: anything that automates a browser or external system against live state, anything that self-declares "read-only" or "write-scoped" in prose, anything whose job is pure research/reading. A self-imposed restriction stated only in prose is not a restriction — it's a request the model can decline to honor if it misreads the situation. **This is usually the single highest-leverage finding in this lens**, because one missing mechanism (an allow-list field) tends to explain many individual instances at once.

### 3. Tool interfaces designed for agents
**Ask**: Is the model asked to know or construct something the harness already knows or could compute deterministically?
**Check for**: hardcoded identity values that should be sourced from the runtime (compare against a place that gets this right, e.g. deriving an author from `git config` rather than asking); free-text user input flowing into a shell command as a quoted string rather than a heredoc or escaped argument (a real injection surface, not a style nit); path or command construction done as ad hoc string-building in an agent's prose rather than through one hardened, reusable script. The general fix shape is always the same: wrap the operation in a script/interface that takes structured input, and stop asking the model to assemble the dangerous part freehand.

### 4. Deterministic guardrails
**Ask**: For a check whose answer two competent reviewers would always agree on, does it run as a script that fails closed, or does it run as a prose instruction asking the model to notice something mid-conversation and improvise a response?
**Check for**: places that already use the "hard gates are code, not judgments" pattern (Sparkle's own `scripts/commit-guard.sh` is the existing model) versus other guard-shaped prose elsewhere (safety scans, injection-pattern lists, format validators) that were never ported to the same pattern. Also check whether a script-backed gate still ships a documented override flag — an escape hatch defeats the point of making it a script in the first place, and should be justified explicitly if kept.

### 5. Explicit human handoffs
**Ask**: For a failure or a finding, does severity determine urgency — does a severe case escalate immediately regardless of retry count — or does everything funnel through the same generic retry loop before a human ever sees it?
**Check for**: escalation criteria that key only on iteration count or generic "fundamental issue" language, with nothing that fast-tracks a high-severity instance. Also check unattended/autonomous multi-step runs specifically: is there any circuit breaker for an anomalously large or unexpected blast radius mid-run, or does the run always go to completion before a human sees anything, regardless of how unusual it looks partway through? Separately, confirm the *positive* pattern is actually present somewhere (destructive local actions like discarding uncommitted work should require an interactive confirm, not just documentation saying they will) — this lens produces false positives if you only look for gaps and never verify the working examples.

### 6. Controlled scope
**Ask**: Is a capability's availability gated by evidence that it's reliable, or does it ship live by default with reliability noted only in passing?
**Check for**: any feature explicitly documented elsewhere as "not yet benchmarked" or "projected" that nonetheless runs as the default path with no reduced-autonomy fallback. The tell is a capability whose own design notes acknowledge the risk (e.g. "no human sees this until the end") without that acknowledgment changing how the capability actually ships.

---

## How to re-run this

1. **Context economy pass**: pick the 3-5 largest or most-loaded files by exposure (size × load frequency, not size alone); check each against Reduce/Offload/Isolate above; check whether any documented convention (terseness rules, batching rules) is actually referenced by the files it claims to govern, not just present somewhere in the repo.
2. **Agent-security pass**: for each of the six properties, run the specific greps implied by the "Check for" lines above (frontmatter fields, hardcoded strings, shell-interpolation patterns, escalation criteria, skip flags) rather than reasoning from memory about what the codebase probably does — every finding in `ROADMAP.md` Phase 19 came from reading the actual file, not from applying the framework abstractly.
3. **Stop when a targeted search mostly rediscovers tracked items.** That's not a failure of the method — it means the current pass is done. Log new findings against the relevant `ROADMAP.md` phase (Phase 19 for lens 2; the token-efficiency/context-engineering phases for lens 1) rather than starting a new phase per pass, unless the findings are large enough in number to warrant their own.
