# Model Selection Strategy

This document defines which Claude models should be used for different commands and subagents to optimize for both cost and performance.

**This table is the canonical source for model-tier assignment** (`docs/guiding-principles.md`
Lens 3 § Route). The literals that actually run it — each agent's `model:` frontmatter
(`agents/*.md`), each dispatch site's `model:` override, and prose mentions across
`commands/` and `context/` — are typed independently at each site (~107 occurrences
across 49 files, per a 2026-08-10 grep) rather than derived from it. When a rationale
here changes, treat every one of those sites as needing the same edit, not just this
table; and when adding a new agent or dispatch, set its tier by consulting this table
first, not by copying a nearby sibling's literal.

## Model Capabilities Overview

| Model | Speed | Cost | Best For |
|-------|-------|------|----------|
| **Haiku** | Fastest | Lowest | Simple routing, structured tasks, documentation |
| **Sonnet** | Fast | Medium | General coding, testing, analysis, orchestration |
| **Opus** | Slower | Highest | Complex planning, architecture design, hard problems |

## Rule 0: Does this step need a model at all?

Before assigning a tier, ask whether the decision is deterministic. If the pass/fail
outcome can be computed from the inputs — a filename check, a hash comparison, "does
every kept test carry its proof" — it is a **script that exits 0/1**, not a Haiku agent.
Haiku's floor is still an LLM's floor: it can hedge, rationalise, or rubber-stamp a hard
invariant (a dedicated guard agent was once observed doing exactly that — see
`scripts/commit-guard.sh`). Sparkle already runs three such gates as bash with no model
and no override flag: `commit-guard.sh`, `investigation-guard.sh`, `adversarial-guard.sh`.
The cheapest tier is "no tier."

This is the rule that external "match the model to the test type" matrices omit: they
have a row for *linting → Haiku* and *regression verification → Haiku* where the honest
answer is that neither needs a model.

## Rule: judgment upstream → transcription downstream runs at Haiku

When an earlier agent has already made the judgment calls and an upstream step has vetted
the inputs, the agent that *renders* the result runs at Haiku. The synthesis already
happened; what is left is templating. This is one principle, and several agents are
instances of it — stated per-agent below but collected here so a new agent's tier can be
set by asking "has the judgment been made already?" rather than by copying a sibling:

- **`e2e-spec-writer`** — the Walker confirmed selectors and waits, the Synthesizer
  vetted findings; spec-writing is render-scenarios + build-a-selector-registry.
- **`c4-code`** — per-directory signature extraction; component-boundary judgment happens
  in `c4-component`.
- **`c4-entity-aggregator`, `c4-glossary-aggregator`** — merge fields the `c4-code` agents
  already emitted against an inventory the orchestrator already computed.
- **`c4-annotator`, `c4-backlink`, `c4-verifier`** — block replacement between markers,
  lookups, hash arithmetic.
- **`build-documentation-agent`** — inline comments + Sparkle doc updates from a finished,
  reviewed phase.

Corollary: the *first* pass that makes the judgment does not get this discount. Authoring
a spec from raw requirements is Sonnet; rendering a spec from a vetted walk is Haiku.

## Command-Level Model Selection

The following names the model tier of the **primary subagent each command dispatches
to**, not the session model the command itself runs under — no command carries its own
`model:` field; see § Build Phase Subagents for why this distinction matters for
thin-dispatcher commands like `/sparkle:build` and `/sparkle:ship`.

Rows are **invocations, not files.** `/sparkle:verify` and `/sparkle:verify e2e` are one
command file dispatching to different work, so they carry different tiers; the same holds
for the three `/sparkle:ignite` rows.

| Command | Model | Rationale |
|---------|-------|-----------|
| `/sparkle:ignite` | **Haiku** | Simple file reading, task analysis, routing logic |
| `/sparkle:ignite e2e` | **Sonnet** | Interview-driven setup — structured but conversational |
| `/sparkle:ignite ux` | **Sonnet** | Orchestration (spawns the UX walker for live-walk mode) |
| `/sparkle:spec` | **Opus** | Acceptance criteria and phase breakdown needing deep strategic thinking |
| `/sparkle:design` | **Sonnet** | Orchestration logic (delegates to subagents) |
| `/sparkle:build` | **Sonnet** | Orchestration logic (delegates to subagents) |
| `/sparkle:reflect` | **Sonnet** | Orchestration logic; spawns the Reflection Agent |
| `/sparkle:ship` | **Haiku** | Structured documentation following templates |
| `/sparkle:verify` | **Haiku** | Running tests, linting, basic validation |
| `/sparkle:verify e2e` | **Sonnet** | Orchestration logic (delegates to E2E walker, synthesizer, spec writer) |
| `/sparkle:roadmap` | **Sonnet** | Product planning and feature management |
| `/sparkle:c4` | **Sonnet** | Orchestration (delegates to c4-code, c4-component, c4-entity-aggregator, c4-glossary-aggregator, c4-container, c4-context, c4-annotator, c4-backlink, c4-verifier); makes grouping judgments between code-level docs and component synthesis |

## Subagent Model Selection

### Creative Phase Subagents

These are registered agents; their tier is in their own frontmatter. The rationale:

| Subagent | Rationale |
|-----------|-----------|
| **Architecture Design** | Complex system design requiring deep architectural thinking |
| **User Journey Design** | End-to-end UX reasoning across the whole flow; grounds acceptance criteria and normally runs first in a design task |
| **UI/UX Design** | Design exploration but more structured than architecture |
| **Algorithm Design** | Complex algorithmic thinking, performance analysis |

**Why they differ:** architecture and algorithms involve high complexity, multiple
trade-offs, and system-wide implications, so they take the strongest tier; UI/UX follows
established patterns and frameworks and is more structured, so it sits a tier below.
User Journey Design reasons about the end-to-end flow rather than one design surface,
closer to Architecture in scope.

### Build Phase Subagents

Each agent's tier and `effort` live in its own frontmatter (`agents/*.md`) — that is the
value, and this table deliberately does not repeat it. What follows is the *reasoning*
for the assignment, which is what goes stale slowly.

| Subagent | Routing |
|-----------|---------|
| **Build Orchestrator** (runs Steps 0.5–11 for one phase) | The whole phase pipeline runs inside `sparkle:build-orchestrator-agent`, so orchestration runs at that agent's own tier **regardless of the session model**; it dispatches the agents below. Its effort is set above the floor so it reliably enforces the gates + drives full coverage; deep reasoning still stays in the dispatched agents. |
| **Integration Verifier** (Step 7 run-and-report) | `sparkle:build-verifier-agent` runs full suite + build + lint off the orchestrator loop, returns a structured verdict (the orchestrator owns the gate decision). Mechanical I/O, so the cheapest tier. |
| **Commit Guard** (Step 11 integrity check) | **No model at all — a deterministic script.** `${CLAUDE_PLUGIN_ROOT}/scripts/commit-guard.sh` runs the git filename checks (clean-tree, reported-present) and **exits 0/1**. The orchestrator runs it and obeys the exit code — there is no LLM in the pass/fail decision (a dedicated guard agent was once observed to rubber-stamp a hard invariant it was supposed to enforce). Hard gates are code, not judgments; test coverage itself is a trust decision, not something this script checks — see the note in `commit-guard.sh` and `docs/quality-engineering-strategy.md`. |
| **TDD Agent** (tests + code) | Escalate a tier if the Standards Agent flags complex refactoring. When re-entered in the fix loop (Steps 7/8a/8b) it is debugging, so it runs under `context/iron-law.md` and its records are gated by the Investigation Guard below. |
| **Batch Test Agent** (investigate + fix) | Pre-generation routing, escalating on **investigation difficulty** — hypotheses exhausted, or a root cause outside its writable scope — rather than on attempt count (see below). |
| **Standards Agent** (Step 8a conformance) | `sparkle:build-standards-agent` — the list-driven half of the old code reviewer (ROADMAP.md Phase 61): `agent-rules/`, guiding principles + architecture, the security checklist, 12-factor/observability, API-doc requirements, glossary, change-scope. Bounded by criteria, so it sits a tier below the old reviewer's `medium` — `sonnet` / `low`. Open-ended design taste is not its job; that is the human's at the phase gate. |
| **Adversarial Verifier** (Step 8b test-quality) | `sparkle:build-adversarial-verifier-agent` — the *"are the tests any good?"* half (Phase 61), and the home for Phase 25's mutation check. It reasons about what the TDD agent did not think of, drives a mutation tool over the phase diff, and writes edge-case tests it must prove discriminate — hard reasoning, procedurally independent, `opus` / `high`, matching `research-adversarial-agent`. Its per-phase cost is the trade to measure with the Phase 14 harness (Phase 25's own thesis is cost-boundedness). **Do not read the mutation loop's high iteration count as a reason to drop this to Haiku** — the mutation tool is mechanical and cheap; the Opus cost is entirely the reasoning about what the tests fail to catch and the proof that a new test discriminates a variant. An external matrix that files "mutation testing → Haiku" is sizing the tool, not the model's work. |
| **Adversarial Guard** (Step 8b kept-test check) | **No model at all — a deterministic script.** `${CLAUDE_PLUGIN_ROOT}/scripts/adversarial-guard.sh` checks that every test the verifier keeps carries its clean-pass / variant-fail proof. Tier 2, same placement and no-override doctrine as the Commit Guard and Investigation Guard: the orchestrator runs it, not the agent being checked. |
| **Investigation Guard** (Step 6 record check) | **No model at all — a deterministic script**, same reason as the Commit Guard. `${CLAUDE_PLUGIN_ROOT}/scripts/investigation-guard.sh` checks that each iteration that edited source recorded a reproduction, a root cause, and the observation that would have falsified it. It covers both fix loops — the batch agent at Step 6 and the TDD agent at Steps 7/8a/8b. Tier 2: the agent generates the diagnosis, the script verifies one exists — it cannot check that a root cause is *right*, only that a skipped investigation is visible rather than silent. The orchestrator runs it, not the batch agent. |

> **`/sparkle:build` is a thin dispatcher** (`commands/build.md`): it prints the context line, validates the slug, then dispatches the Build Orchestrator for ONE phase and owns the human gate on its return. The command therefore costs the session model only ~2 turns; the orchestration cost lands on a cheaper tier. (See `docs/orchestrator-cost-findings.md` — orchestrator cost ≈ turns × cached-prefix, so moving it down a tier + a fresh per-phase context attacks both rate and prefix.)

**Batch Test Agent — pre-generation routing (P2-1):**

Choose the fix model UP FRONT from observable difficulty rather than always
starting cheap and waiting for failed iterations:
- Small failing diff, few/localized failures, no prior escalation → **Sonnet**.
- Large diff, many or cross-file failures, OR this task already escalated → **Opus from iteration 1**.
- Unknown difficulty → Sonnet, escalate to Opus after iteration 3 (legacy cascade fallback).

With Opus 5.5 at 2× Sonnet 5.5, whether this route still pays is an open question for
the Phase 89 sweep (see § Performance vs Cost Trade-offs). It is unchanged until then.

**Why pre-generation routing:**
- A blind cheap-first cascade has a structural cost/latency ceiling — you pay for
  (and wait on) failed cheap iterations before the strong retry ([R1] arXiv:2605.06350).
- Routing predictably-hard failures straight to Opus removes that ceiling while
  keeping the cascade as the safe default when difficulty is unknown.
- The Batch Test Agent runs AND fixes in one warm context, so the model applies to
  both the run and the fix — no separate runner/fixer split (P0-2).

### E2E Phase Subagents

| Subagent | Model | Rationale |
|-----------|-------|-----------|
| **E2E Walker** | **Sonnet** | Multi-turn judgment, in-line UX flagging, recovery from unexpected page state |
| **E2E Synthesizer** | **Sonnet** | LLM-as-judge with rubric application, deduplication, conformance scoring |
| **E2E Spec Writer** | **Haiku** | Structured templating from already-vetted walker telemetry. Same shape as the Documentation Agent — judgment work happened upstream. About 20× cheaper per token than Sonnet on prompts under 100K tokens (prices checked 2026-10-23; was "~5x") with no quality loss |
| **UX Walker** | **Sonnet** | Single-source live-walk for the ux-patterns.md scaffold; reuses walker plumbing |

**Why Haiku for the E2E spec writer:**
- The Walker confirmed real selectors and waits; the Synthesizer vetted findings.
- Spec writing is mechanical: render scenarios, build a selector registry, build a network-waits table, append framework hints.
- No synthesis, no re-evaluation. Identical pattern to the existing Documentation Agent.

### C4 Architecture Phase Subagents

| Subagent | Model | Rationale |
|-----------|-------|-----------|
| **c4-code** | **Haiku** | Per-directory mechanical extraction of function/class signatures, file:line refs, dependencies. No synthesis, no judgment. About 20× cheaper per token than Sonnet on prompts under 100K tokens (prices checked 2026-10-23; was "~5x") on the highest-volume agent in the workflow (one dispatch per source directory). Identical pattern to Documentation Agent and E2E Spec Writer. |
| **c4-component** | **Sonnet** | Component-boundary identification requires judgment (domain vs technical vs ownership boundaries). Synthesizes per-directory code docs into logical components. Also synthesizes per-component Entity Lifecycles and Glossary (Bounded Context) sections (added in 1.8.3). |
| **c4-entity-aggregator** | **Haiku** | Mechanical merge of the `## Entities` sections the `c4-code` agents already emitted into `.sparkle/c4/c4-entities.md`: apply string-match USER-MANAGED overrides, canonicalize each `container_hint` against the container inventory the orchestrator passes in, look up `compliance_scope` in a fixed tag table, render a Mermaid ERD from a template. It reads `aggregate_root` as an emitted field — it does not identify one — and groups by the given inventory, not by a domain-boundary call of its own. Its own frontmatter and `commands/c4.md` both say `haiku`; instance of the judgment-upstream rule above. Dispatched once per `/sparkle:c4` run (Step 5b.5). (Added in 1.8.3.) |
| **c4-glossary-aggregator** | **Haiku** | Clusters per-code-doc terms into a system-wide `.sparkle/c4/c4-glossary.md` with auto-canonicalization of high-confidence clusters, USER-MANAGED ambiguity blocks for medium-confidence ones, and carryover of prior decisions across runs. High-volume mechanical clustering — same economic pattern as c4-code and the Documentation Agent. Dispatched once per `/sparkle:c4` run (Step 5b.7) after entity aggregation. (Added in 1.8.3.) |
| **c4-container** | **Sonnet** | Tech-stack mapping, deployment-def parsing, API spec discovery; reconciles per-component tech with deployment manifests. Per-container mode also consumes the entity list and writes an `Entities Backed Here` section (added in 1.8.3). |
| **c4-context** | **Sonnet** | High-level synthesis with persona inference and gap detection; cross-references product.md and surfaces existing journey docs. |
| **c4-annotator** | **Haiku** | Idempotently adds AUTO-MANAGED sections to architecture.md and technology.md. Pure templating with timestamp + version substitution. |
| **c4-backlink** | **Haiku** | Reads c4-manifest.md and fills AUTO-MANAGED `parent-*` blocks in lower-level docs (code → component, component → container, container → context). Pure lookup + in-place block replacement; no synthesis, no source reading. Dispatched once at the end of every `/sparkle:c4` run. |
| **c4-verifier** | **Haiku** | Read-only sanity check: re-discovers source dirs, recomputes hashes, compares against manifest. No synthesis, no judgment — pure file-existence checks and hash arithmetic. Dispatched at end of every `/sparkle:c4` run and from `/sparkle:build`'s Documentation Agent (drift detection after source changes). |

> **Resolved 2026-09-08: c4-entity-aggregator stays Haiku.** The old row here argued
> **Sonnet** on a judgment rationale; a read of `agents/c4-entity-aggregator-agent.md`
> settled it the other way. The agent's workflow is parse → string-match overrides →
> canonicalize against a supplied inventory → table lookup → template render, and every
> one of its Critical Rules is "no synthesis." The "requires judgment" claim did not
> match the spec. The row above is rewritten to describe the mechanical work; frontmatter
> and dispatch site were already `haiku` and are unchanged.

**Why Haiku for c4-code:**
- The c4-code agent is dispatched once per source directory. On a 200-directory codebase, that's 200 dispatches per refresh — the cost dimension that dominates.
- The work is extraction, not synthesis: read files, write signatures with file:line refs, list dependencies. Higher-level judgment happens in c4-component.
- Identical economic pattern to the Documentation Agent and E2E Spec Writer.

**Why Haiku for c4-annotator:**
- The annotator's entire job is to insert/replace a fixed block between AUTO-MANAGED markers.
- No content generation — it's mechanical templating.

**Why Haiku for c4-backlink:**
- Reads `c4-manifest.md` (which the orchestrator just rewrote), looks up parent/child relationships, and edits a small templated block between AUTO-MANAGED markers in each lower-level doc.
- No content generation, no synthesis, no source reading.
- Touches every code/component/container doc, but the work per doc is one Read + one Edit — perfect Haiku territory.

**Why Haiku for c4-verifier:**
- Pure read-only verification: file existence checks and hash recomputation.
- No content generation, no judgment, no synthesis.
- Dispatched on every `/sparkle:c4` run (post-manifest sanity check) and on every `/sparkle:build` phase (drift detection) — keeping it on the cheapest model is critical given dispatch frequency.

### Reflect Phase Subagents

| Subagent | Rationale |
|-----------|-----------|
| **Reflection Agent** | Task analysis and ecosystem evaluation |

**Why a mid tier:**
- Reflection requires structured analysis but follows templates
- Evaluates both task quality and Claude Code ecosystem
- Creates documentation with specific formats

### Verify Phase Subagents

| Subagent | Model | Rationale |
|-----------|-------|-----------|
| **Main Verification** | **Haiku** | Running commands, checking outputs |
| **Test Creation** (if needed) | **Sonnet** | Creating comprehensive unit tests |

**Conditional escalation:**
- If tests are missing and need creation → spawn Sonnet for test writing
- Otherwise Haiku handles lint/type/test execution

## Implementation Guidelines

### Command Files

Commands should specify the model when spawning subagents via the Agent tool (formerly
the Task tool):

```markdown
Agent tool call:
- subagent_type: "sparkle:<agent-name>"   # the agent file IS its system prompt
- model: "haiku" | "sonnet" | "opus"   # overrides the agent's frontmatter model for this dispatch
- effort: "low" | "medium" | "high" | "xhigh" | "max"   # optional; overrides the agent's frontmatter effort for this dispatch
- description: "[Agent type] for [component]"
- prompt: [variable task context ONLY — never the methodology]
```

Pass `effort` only where a command or context file says to — see § Reasoning Effort per
Agent below for why the instruction has to be written down.

### Cacheable Prompt Layout (MANDATORY)

Structure every dispatch prompt stable-prefix-first, variable-data-last, per
`${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`. The methodology
tool/output definitions form the byte-stable cacheable prefix; the
task specifics and the minimal discovery projection go LAST. Naive caching
without this ordering can *regress* TTFT (P0-3).

### Turn / round-trip reduction (MANDATORY)

Wall-clock is dominated by the COUNT of sequential model turns, not tokens. Every
dispatch and every agent follows `${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`:
subagents batch independent reads into one parallel turn (Rule 1), and the
orchestrator reads shared stable docs (`standards.md`, the glossary term pack)
**once per command** and injects them into the cacheable prefix of the agents that
need them rather than having each agent cold-read the same file (Rule 2). Orchestrators
also avoid spawning a subagent merely to read state already in hand — e.g. the build
confirms an existing worktree inline from the discovery map and spawns the Git Setup
agent only to CREATE one (P4).

### Reasoning Effort per Agent (lever 1)

Output tokens (including thinking) are the serial, decode-bound driver of per-turn
latency. The `effort` parameter is the direct knob: lower effort emits fewer tokens
across thinking + text + tool-call args. Each agent's default is set **in its own
frontmatter** (`agents/*.md`), and a dispatch can now override it per call (see the
finding below). The API default depends on the model: `medium` on Opus 5.5 and Haiku 5.5,
`high` on Sonnet 5.5, whose levels are also recalibrated from Sonnet 5
([Effort](https://platform.claude.com/docs/en/build-with-claude/effort#how-effort-works),
checked 2026-10-23). Every frontmatter `effort` value in `agents/` was set against older
models; ROADMAP.md Phase 89's sweep is what re-tunes them. **Read the current value off
the agent's frontmatter, never off this page.**

> **Finding, 2026-10-23: a dispatch can set `effort` per call.** Corrects the earlier
> claim here that "the Task tool has no `effort` field". Claude Code's subagent docs say
> that when Claude is asked to run a non-fork subagent at a specific effort level, it can
> pass an `effort` parameter for that call, that the parameter **overrides the agent's
> `effort` frontmatter** (and holds when the subagent is resumed), and that the
> `CLAUDE_CODE_EFFORT_LEVEL` environment variable overrides both. It needs Claude Code
> v2.1.292 or later
> ([Subagents § Choose an effort level](https://code.claude.com/docs/en/sub-agents#choose-an-effort-level)).
> Plugin agents support `effort` in frontmatter
> ([Plugin components § Agents](https://code.claude.com/docs/en/plugins/components#agents),
"Frontmatter fields in plugin agents").
> Order, highest first: `CLAUDE_CODE_EFFORT_LEVEL` → per-call `effort` → agent
> frontmatter `effort` → session effort.
>
> The catch: the Agent tool's own description (seen in a session on 2026-10-22 and again
> 2026-10-23, Claude Code 2.1.309) tells Claude to set `effort` **only when instructions
> explicitly ask**. So the per-call value only happens if a command or context file
> spells it out at the dispatch site. For Phase 89 that means: an agent's frontmatter
> `effort` stays its default, and the model map (`context/model-map.md`, once Phase 89's sweep writes it) overrides it per task by being
> written into the dispatch instruction. A user who sets `CLAUDE_CODE_EFFORT_LEVEL`
> overrides the map, and the plugin cannot stop that. What belongs here is the character of each agent's work, which is what
justifies a setting (eval-gate before lowering any agent — `low` is a capability
reduction, fine for mechanical work, risky for hard reasoning):

| Agent | Character of the work |
|-------|-----------------------|
| build-git-setup-agent | mechanical bash; no reasoning |
| build-documentation-agent | structured templating |
| build-tdd-agent | agentic coding default |
| build-batch-test-agent | investigate-then-fix debugging loop |
| build-standards-agent | conformance judgment, bounded by criteria |
| build-adversarial-verifier-agent | hostile reasoning about test-coverage gaps; procedurally independent |
| reflection-agent | structured analysis |
| design-uiux-agent | structured design exploration |
| scout-agent | read-only trace of a request through the code, then a judgment on where to split it |
| spec-writer-agent | planning / strategy |
| design-architecture-agent | deep system design |
| design-algorithm-agent | algorithmic trade-offs |
| design-user-journey-agent | end-to-end UX reasoning |

The batch agent's **model** is raised per-dispatch for predictably-hard batches
(pre-generation routing). Its `effort` stays at the frontmatter value today. A per-call
override is now possible (finding above), but no dispatch site asks for one yet.

**Haiku 5.5 takes `effort` (corrected 2026-10-23).** This section used to say Haiku
takes no `effort`. That was true of Haiku 4.5, which rejects the parameter. Haiku 5.5
accepts all five levels and defaults to `medium`
([Effort](https://platform.claude.com/docs/en/build-with-claude/effort), section
"Recommended effort levels for Claude Haiku 5.5"). None of the ten Haiku agents in
`agents/` carries an `effort` line, so they run at that `medium` default. The same goes
for the Sonnet agents with no `effort` line (the C4, E2E and UX walker agents): they run
at Sonnet 5.5's `high` default, which is higher than the `medium` set on most Sonnet
agents that do declare one. Whether to set these — `low` for the mechanical C4 and
templating agents is the obvious candidate — is a question for the Phase 89 sweep, not
for this correction.

**The C4 and E2E agents are registered agents like every other** (ROADMAP Phase 3, shipped
2026-08-15). They previously had no frontmatter and dispatched as
`subagent_type: "general-purpose"` with their methodology read from disk, so `effort` had
nowhere to live. They now carry `name`/`description`/`model`/`tools` and dispatch as
`sparkle:<name>`, which makes them routable on the same terms as the rest — subject to the
Haiku rule above, which is what actually governs most of them.

`effort` is the mechanical half of output reduction; the prompt-content half is
`${CLAUDE_PLUGIN_ROOT}/context/output-token-discipline.md` (lever 3) — terse mechanical
output, delta state-tracking, no preamble/restatement, with reasoning stages preserved.

### Batch Test Agent Routing Pattern

The Batch Test Agent runs AND fixes in one warm context. Model is chosen by
pre-generation routing (P2-1), with a cascade fallback for unknown difficulty:

```
At dispatch (pre-generation routing on observable difficulty):
    small/localized failures, no prior escalation → Sonnet
    large/cross-file failures OR task already escalated → Opus

Fallback when difficulty is unknown:
    iterations 1-3: Sonnet
    iterations 4-5: Opus
    iteration >= 5: escalate to human
```

Implementation:
1. Orchestrator picks the dispatch model from observable difficulty up front.
2. Unknown difficulty starts on Sonnet; the agent self-escalates to Opus after iteration 3.
3. After the 5th failed iteration, escalate to human.

## Cost Optimization Principles

1. **Use Haiku for:**
   - File reading and routing
   - Running predefined commands
   - Structured documentation
   - Template-based outputs

2. **Use Sonnet for:**
   - General coding tasks
   - Test writing
   - Standards conformance checks
   - Orchestration logic
   - Standard analysis

3. **Use Opus for:**
   - Strategic planning
   - Complex architectural decisions
   - Algorithmic design with trade-offs
   - Hard debugging problems (after Sonnet attempts)
   - Adversarial verification (hostile reasoning about test gaps)

4. **Escalation Strategy** (under review — see the open question in § Performance vs
   Cost Trade-offs):
   - Start with cheaper model
   - Escalate to expensive model only when:
     - Multiple attempts failed (Batch Test Agent)
     - Explicitly complex task (Architecture, Planning)
     - The Standards Agent flags major refactoring needed

## Performance vs Cost Trade-offs

### Current prices (checked 2026-10-23)

Per million tokens, Claude API, from Anthropic's
[pricing page](https://platform.claude.com/docs/en/about-claude/pricing). This replaces
the old ~$15 Opus / ~$3 Sonnet figures, which were for earlier models.

| Model | Input | 5-min cache write | Cache read | Output |
|-------|-------|-------------------|------------|--------|
| Opus 5.5 | $4 | $5 | $0.20 | $20 |
| Sonnet 5.5 | $2 | $2.50 | $0.10 | $10 |
| Haiku 5.5 (prompts up to 100K tokens) | $0.10 | $0.125 | $0.01 | $0.50 |
| Haiku 5.5 (prompts over 100K tokens) | $0.50 | $0.625 | $0.05 | $2.50 |

Opus is now **2× Sonnet** on every line, not 5×. Haiku is 20× cheaper than Sonnet on
short prompts but only 4× on prompts over 100K tokens. `benchmark/metrics.py` `RATES`
carries the same numbers.

### Scenario: Batch Test Agent Failures

**Option A: Always use Opus**
- Pro: Might solve in 1 iteration
- Con: Costs more for simple failures (most cases)
- **Cost**: $4 in / $20 out per 1M tokens

**Option B: Always use Sonnet**
- Pro: Cheaper for simple failures
- Con: May not solve complex issues even after 5 iterations
- **Cost**: $2 in / $10 out per 1M tokens

**Option C: Escalation (current setting)**
- Pro: Cheaper for most cases, still reaches Opus on hard problems
- Con: Adds orchestration complexity; the switch to Opus starts a cold cache
- **Cost**: between the two (adaptive)

> **Open question for the Phase 89 sweep (added 2026-10-23): is the escalation still
> worth it?** Option C was chosen when Opus cost about 5× Sonnet. At 2×, the saving from
> starting on Sonnet is much smaller. Against it: prompt caches are kept per model, so
> moving a batch to Opus throws away the warm cache the Sonnet iterations built, and the
> failed Sonnet iterations still cost time and tokens. For Opus 5.5, Anthropic says to
> "run an effort sweep on your own evals rather than carrying settings over from an
> earlier model"
> ([Effort](https://platform.claude.com/docs/en/build-with-claude/effort), section
> "Recommended effort levels for Claude Opus 5.5"). Opus 5.5 at `low` or `medium` against the current
> Sonnet-then-Opus route, judged on cost per finished task, is one of the sweep's two
> questions. **The cascade is unchanged until that result exists.**

### Scenario: Planning Phase

**Always use Opus** (No escalation):
- Planning decisions are critical
- Poor planning cascades to expensive rework
- Upfront cost saves downstream cost
- Opus's deep reasoning prevents architectural debt

## Model Selection Summary

```
Quick Reference:
├── Simple tasks → Haiku
├── Standard tasks → Sonnet
├── Complex tasks → Opus
└── Hard problems after attempts → Escalate to Opus
```

## Future Enhancements

Potential improvements to model selection:
1. **Dynamic cost tracking** - Monitor token usage per phase
2. **Calibrated model assignment** - Scout's interim rule (`context/scout.md` S3) replaced by the measured model map
3. **Learning from history** - Analyze which model performed best for similar tasks
4. **Hybrid approaches** - Use multiple models for different aspects of same task