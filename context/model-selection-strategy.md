# Model Selection Strategy

This document defines which Claude models should be used for different commands and subagents to optimize for both cost and performance.

**This table is the canonical source for model-tier assignment** (`docs/guiding-principles.md`
`docs/guiding-principles.md § Route — vendor-specific literals`). The literals that actually run it — each agent's `model:` frontmatter
(`agents/*.md`), each dispatch site's `model:` override, and prose mentions across
`commands/` and `context/` — are typed independently at each site (~75 occurrences
across 47 files, per a 2026-11-10 grep for a quoted or backticked tier name or a `model:` line) rather than derived from it. When a rationale
here changes, treat every one of those sites as needing the same edit, not just this
table; and when adding a new agent or dispatch, set its tier by consulting this table
first, not by copying a nearby sibling's literal. `scripts/model-tier-lint.sh` fails when this
table's tier rows or a dispatch site's literal disagree with an agent's frontmatter.

## Model Capabilities Overview

| Model | Speed | Cost | Best For |
|-------|-------|------|----------|
| **Haiku** | Fastest | Lowest | Simple routing, structured tasks, documentation |
| **Sonnet** | Fast | Medium | General coding, testing, analysis, orchestration |
| **Opus** | Slower | Highest | Complex planning, architecture design, hard problems |

## Does this step need a model at all?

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

- **`c4-code`** — per-directory signature extraction; component-boundary judgment happens
  in `c4-component`.
- **`c4-glossary-aggregator`** — merges terms the `c4-code` agents
  already emitted against an inventory the orchestrator already computed.
- **`c4-backlink`, `c4-verifier`** — block replacement between markers,
  lookups, hash arithmetic.

Corollary: the *first* pass that makes the judgment does not get this discount. Reading
source files for the first time to write the component docs is Sonnet; filling a block between markers from a manifest is Haiku.

## Command-Level Model Selection

The following names the model tier each command's own session runs at, or for a command
that carries no `model:` field, the tier of the **primary subagent it dispatches to**; see
§ Build Phase Subagents for why this distinction matters for thin-dispatcher commands like
`/sparkle:build` and `/sparkle:close`.

No command sets its session model. Claude Code applies a command's `model` and `effort`
frontmatter to the turn it starts and puts the session's own model back at the next prompt
([Skills, Frontmatter reference](https://code.claude.com/docs/en/skills)), and a background
agent reporting back starts the next turn. `/sparkle:ignite` and `/sparkle:c4` once carried
`model: sonnet`: on Chronium's ignite (2026-11-14) it held for the first turn, $0.89 of $4.04,
and the 36 requests after the explorers reported back ran on Opus. No setting a command can carry
keeps its agents inside the turn (`context/subagent-dispatch.md` § A command's model). Both keep
`effort: medium`, which costs nothing when it lapses. `scripts/model-tier-lint.sh` (its `command-model` check) fails a
command with a `model:` field, and ignite or c4 without `effort:`.

Rows are **invocations, not files.** One command file can dispatch to different work, so
the rows carry different tiers.

**This table is a recommendation, not a pin.** A `model:` field
forces the model for the turn, so a person could not choose another. `hooks/session-notice.sh` instead prints one line when the
session's model differs from the recommendation, and never blocks. The recommendation is the row
for `spec` (Opus), `reflect`, `roadmap`, `ignite`, `c4`, `bug-hunt` and `docs-review` (Sonnet), and, for `build`, `verify` and `close`, the
task's `model` in Scout's graph (`scripts/task-model.sh`, `context/model-map.md`), so it follows how
hard the work is; those three rows are the tier for a task with no graph entry, where the hook
says nothing because it has no recommendation to compare. The hook learns the session's model from
a `PostModelSwitch` event (`to_model`) or the last reply in the transcript; the first prompt of a
fresh session has neither, so it gets no line; `ignite` and `c4`, which usually start one, print
the line themselves. The saving depends on the person acting on the line.

| Command | Model | Rationale |
|---------|-------|-----------|
| `/sparkle:ignite` | **Sonnet** | Reads the repository, asks the setup questions and orchestrates the explorer subagents, which run at `sonnet` / `medium` too. Not Haiku: it writes the project profile files and judges what it found |
| `/sparkle:spec` | **Opus** | The feature spec, then each task's acceptance criteria and phase breakdown, needing deep strategic thinking. Its research stage dispatches the research agents (`context/spec/research.md`), which keep the tiers in their own rows below; its options stage (`context/spec/design-options.md`) dispatches nothing and runs the design lenses in this session, so design work runs on Opus |
| `/sparkle:build` | **Sonnet** | Orchestration logic (delegates to subagents); a new request runs Scout first |
| `/sparkle:reflect` | **Sonnet** | Writes the reflection itself, from templates (no agent: measured cheaper than handing it the same records), then runs the learning step |
| `/sparkle:close` | **Haiku** | Structured documentation following templates |
| `/sparkle:verify` | **Sonnet** | Orchestration logic (delegates to the E2E runner and synthesizer) |
| `/sparkle:roadmap` | **Sonnet** | Product planning and feature management |
| `/sparkle:bug-hunt` | **Sonnet** | Charters the hunt, runs the aim scripts, merges the hunters' tests, runs them twice (gate on, gate off) and writes the document. The agents carry the heavy reading, at the tiers in their own row below |
| `/sparkle:docs-review` | **Sonnet** | Runs the scan, classifies the findings and puts one decision per turn to the human, who answers each. The claim checks are the agents', at the tier in their own row below |
| `/sparkle:c4` | **Sonnet** | Run in its own session, never inside ignite. Orchestration (delegates to c4-code, c4-component, c4-glossary-aggregator, c4-container, c4-backlink, c4-verifier); makes grouping judgments between code-level docs and component synthesis, and writes the context level itself |

## Subagent Model Selection

### Design work (no subagents)

`/sparkle:spec`'s options stage (`context/spec/design-options.md`) runs the four design kinds
(architecture, user journey, UI/UX, algorithm) in the `/sparkle:spec` session, which is Opus. Each
kind's method is a lens file under `context/spec/design-lenses/`, read only when that kind is
picked. No subagent: the split would be by problem type, the session already holds the task and
the profile, the design needs the session's own tier, and the human reviews the result straight
away, so a handoff would cost more than the separate context saves.

### Build Phase Subagents

Each agent's tier and `effort` live in its own frontmatter (`agents/*.md`) — that is the
value, and this table deliberately does not repeat it. What follows is the *reasoning*
for the assignment, which is what goes stale slowly.

| Subagent | Routing |
|-----------|---------|
| **Integration Verifier** (the verifier's run-and-report) | `sparkle:build-verifier-agent` runs full suite + build + lint off the build session's loop, returns a structured verdict (the session owns the gate decision). Mechanical I/O, so the cheapest tier. |
| **Commit Guard** (the phase commit's integrity check) | **No model at all — a deterministic script.** `${CLAUDE_PLUGIN_ROOT}/scripts/commit-guard.sh` runs the git filename checks (clean-tree, reported-present) and **exits 0/1**. The build session runs it and obeys the exit code — there is no LLM in the pass/fail decision (a dedicated guard agent was once observed to rubber-stamp a hard invariant it was supposed to enforce). Hard gates are code, not judgments; test coverage itself is a trust decision, not something this script checks — see the note in `commit-guard.sh` and `docs/quality-engineering-strategy.md`. |
| **TDD Agent** (tests + code) | Runs at the task's `model` and `effort` (`context/model-map.md`), or at its frontmatter when the task has no graph entry. When re-entered in the fix loop (from the verifier, the standards check or the adversarial check) it is debugging, so it runs under `context/iron-law.md` and its records are gated by the Investigation Guard below. |
| **Standards Agent** (the standards check's conformance run) | `sparkle:build-standards-agent` — the list-driven half of the old code reviewer: `agent-rules/`, guiding principles + architecture, the security checklist, 12-factor/observability, API-doc requirements, glossary, change-scope. Bounded by criteria, so it sits a tier below the old reviewer's `medium` — `sonnet` / `low`. Open-ended design taste is not its job; that is the human's at the phase gate. |
| **Adversarial Verifier** (the adversarial check's test-quality run) | `sparkle:build-adversarial-verifier-agent` — the *"are the tests any good?"* half, and the home of the per-phase mutation check. It reasons about what the TDD agent did not think of, drives a mutation tool over the phase diff, and writes edge-case tests it must prove discriminate — hard reasoning, procedurally independent, `opus` / `high`, matching `research-challenge-agent`. Its per-phase cost is the trade to measure with the benchmark harness (`benchmark/`). **Do not read the mutation loop's high iteration count as a reason to drop this to Haiku** — the mutation tool is mechanical and cheap; the Opus cost is entirely the reasoning about what the tests fail to catch and the proof that a new test discriminates a variant. An external matrix that files "mutation testing → Haiku" is sizing the tool, not the model's work. |
| **Adversarial Guard** (the adversarial check's kept-test check) | **No model at all — a deterministic script.** `${CLAUDE_PLUGIN_ROOT}/scripts/adversarial-guard.sh` checks that every test the verifier keeps carries its clean-pass / variant-fail proof. Tier 2, same placement and no-override doctrine as the Commit Guard and Investigation Guard: the dispatching session runs it, not the agent being checked. |
| **Investigation Guard** (fix-loop record check) | **No model at all — a deterministic script**, same reason as the Commit Guard. `${CLAUDE_PLUGIN_ROOT}/scripts/investigation-guard.sh` checks that each iteration that edited source recorded a reproduction, a root cause, and the observation that would have falsified it. It covers the one fix loop, the TDD agent re-entered from the verifier, the standards check or the adversarial check. Tier 2: the agent generates the diagnosis, the script verifies one exists — it cannot check that a root cause is *right*, only that a skipped investigation is visible rather than silent. The dispatching session runs it, not the agent it checks. |

> **`/sparkle:build` runs its phase in the session** (`commands/build.md`): it runs the preflight and every step from the worktree to the phase gate itself, dispatches the workers above, and asks the human at the phase gate. Only ignite and c4 pin their model, so the build's orchestration runs on the session's model. A Sonnet `build-orchestrator-agent` once ran the phase instead; the first measured `--full` run put it at 14.9% of the run, too little to justify a second orchestration contract beside the direct path's, and it was folded (see `CHANGELOG.md`). On a multi-phase task the session carries each phase's worker returns unless a fresh session runs each phase.

### Research Subagents

Dispatched by `/sparkle:spec`'s research stage (`context/spec/research.md`). Each registered agent's tier and `effort` are in its own frontmatter; what follows is the reasoning.

| Subagent | Rationale |
|-----------|-----------|
| **Research Lane** (`research-lane-agent`) | Retrieves and grades sources into an evidence brief. Sonnet at medium: search and grading against a rubric, with the judgment left to synthesis. One agent serves the four web lanes and the deep probe, because they share one contract and one tool grant and differ only in where they search. A deep probe is a deeper lane, so its dispatch raises `effort` to high for that call and the agent's frontmatter stays at medium |
| **Codebase lane** (built-in `Explore`) | Reads this repo on disk and needs no web, so it stays apart from the web lanes, whose agent reads fetched pages. A built-in type has no frontmatter of ours, so the dispatch names `sonnet` / `medium` (`scripts/model-tier-lint.sh`'s `built-in-dispatch` check). It is read-only, so the session writes its card |
| **Research Synthesis** | Assigns the verdicts the whole run exists for, and reads a fan-in of 5 to 8 briefs. Opus, high; no downgrade |
| **Research Challenge** (`research-challenge-agent`) | Tries to refute a high-stakes ADOPT, or audits the assumptions under the whole surface. Hostile, independent reasoning, so Opus, high; a weaker model fails to land a challenge in a way that looks like the claim survived |

Framing is not an agent: the `/sparkle:spec` session frames the question itself, because its output is a routing choice the human approves at once.

### Sweep Subagents

Dispatched by `/sparkle:bug-hunt` (one per area) and `/sparkle:docs-review` (one per doc group). Each registered agent's tier and `effort` are in its own frontmatter; what follows is the reasoning.

| Subagent | Model | Rationale |
|-----------|-------|-----------|
| **Bug Hunt** | **Opus** | Reasons about what a missing check lets through, then writes a test that must fail for the stated reason. Hard, independent reasoning, so the adversarial verifier's tier. Not Haiku: a missing check has no line to match on. It writes test files only, and `scripts/bug-hunt-guard.sh` checks that |
| **Docs Review** | **Sonnet** | Opens the file that decides each claim and compares the two. Bounded by the claim, so it does not need Opus; it has no `Write` or `Edit`, and the decisions stay with the human |

### E2E Phase Subagents

| Subagent | Model | Rationale |
|-----------|-------|-----------|
| **E2E Runner** | **Sonnet** | Multi-turn judgment, in-line UX flagging, recovery from unexpected page state. Also drafts `ux-patterns.md` on a first run (draft mode) |
| **E2E Synthesizer** | **Sonnet** | LLM-as-judge with rubric application, deduplication, conformance scoring |

### C4 Architecture Phase Subagents

| Subagent | Model | Rationale |
|-----------|-------|-----------|
| **c4-code** | **Haiku** | Per-directory mechanical extraction of function/class signatures, file:line refs, dependencies. No synthesis, no judgment. About 20× cheaper per token than Sonnet on prompts under 100K tokens (prices checked 2026-10-23; was "~5x") on the highest-volume agent in the workflow (one dispatch per source directory). Same economic pattern as the other mechanical agents below. |
| **c4-component** | **Sonnet** | Component-boundary identification requires judgment (domain vs technical vs ownership boundaries). Synthesizes per-directory code docs into logical components. Also synthesizes per-component Entity Lifecycles and Glossary (Bounded Context) sections. |
| **c4-glossary-aggregator** | **Haiku** | Clusters per-code-doc terms into a system-wide `.sparkle/c4/c4-glossary.md` with auto-canonicalization of high-confidence clusters, USER-MANAGED ambiguity blocks for medium-confidence ones, and carryover of prior decisions across runs. High-volume mechanical clustering — same economic pattern as c4-code. Dispatched once per `/sparkle:c4` run (its glossary aggregation step, after entity aggregation). |
| **c4-container** | **Sonnet** | Tech-stack mapping, deployment-def parsing, API spec discovery; reconciles per-component tech with deployment manifests. Per-container mode also consumes the entity list and writes an `Entities Backed Here` section. |
| **c4-backlink** | **Haiku** | Reads c4-manifest.md and fills AUTO-MANAGED `parent-*` blocks in lower-level docs (code → component, component → container, container → context). Pure lookup + in-place block replacement; no synthesis, no source reading. Dispatched once at the end of every `/sparkle:c4` run. |
| **c4-verifier** | **Haiku** | Read-only sanity check: re-discovers source dirs, recomputes hashes, compares against manifest. No synthesis, no judgment — pure file-existence checks and hash arithmetic. Dispatched at the end of every `/sparkle:c4` run. |

**Why Haiku for c4-code:**
- The c4-code agent is dispatched once per source directory. On a 200-directory codebase, that's 200 dispatches per refresh — the cost dimension that dominates.
- The work is extraction, not synthesis: read files, write signatures with file:line refs, list dependencies. Higher-level judgment happens in c4-component.
- The same economic pattern as the other mechanical agents above.

**Why Haiku for c4-backlink:**
- Reads `c4-manifest.md` (which the orchestrator just rewrote), looks up parent/child relationships, and edits a small templated block between AUTO-MANAGED markers in each lower-level doc.
- No content generation, no synthesis, no source reading.
- Touches every code/component/container doc, but the work per doc is one Read + one Edit — perfect Haiku territory.

**Why Haiku for c4-verifier:**
- Pure read-only verification: file existence checks and hash recomputation.
- No content generation, no judgment, no synthesis.
- Dispatched on every `/sparkle:c4` run (post-manifest sanity check) — keeping it on the cheapest model is critical given dispatch frequency.

## Implementation Guidelines

### Command Files

Commands should specify the model when spawning subagents via the Agent tool (formerly
the Task tool):

```markdown
Agent tool call:
- subagent_type: "sparkle:<agent-name>"   # the agent file IS its system prompt
- model: "haiku" | "sonnet" | "opus"   # overrides the agent's frontmatter model for this dispatch
- effort: "low" | "medium" | "high"   # overrides the agent's frontmatter effort for this dispatch (Sparkle never uses xhigh or max)
- description: "<model letter><effort letter> · [Agent type] for [component]"
- prompt: [variable task context ONLY — never the methodology]
```

**No dispatch inherits the session's model.** A registered agent (`sparkle:<name>`) runs at its
frontmatter `model` and `effort`, so it needs neither line unless a dispatch means to override them
(`scripts/model-tier-lint.sh`'s `agent-effort` check fails an agent with no `effort`). A built-in type such as `Explore`
has no frontmatter of ours, so its dispatch names both: Sparkle's explorers (`context/ignite/`)
run at `model: "sonnet"`, `effort: "medium"`, and `built-in-dispatch` fails a dispatch of a built-in type that
leaves either out. The Agent tool takes `model` and `effort` per call
([Sub-agents, Choose a model](https://code.claude.com/docs/en/sub-agents#choose-a-model) and
[Choose an effort level](https://code.claude.com/docs/en/sub-agents#choose-an-effort-level)). The
Agent tool's own text says to pass `effort` only when instructions ask for it; the dispatch sites
are those instructions (see § Reasoning Effort per Agent below).

**Every description starts with what the dispatch runs at**: two capital letters and a middle
dot, the model (`O` opus, `S` sonnet, `H` haiku) then the effort (`L` low, `M` medium, `H` high), as
in `SM · Integration verify <slug> phase 1`. The person watching a run sees what each subagent costs
in the dispatch line itself. The letters are the dispatch's own `model` / `effort` if it names them,
else the agent's frontmatter. The TDD agent's value is the task's (`context/model-map.md`), known
only at run time, so its description starts with the placeholder `<me>` and the build session
writes the real two letters. `scripts/agent-registry-guard.sh` (its `dispatch-letters` check) checks the prefix at every
dispatch site, so changing an agent's tier or effort means changing its dispatch descriptions too.

### Cacheable Prompt Layout

Structure every dispatch prompt stable-prefix-first, variable-data-last, per
`${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`. The methodology
tool/output definitions form the byte-stable cacheable prefix; the
task specifics and the minimal discovery projection go LAST. Naive caching
without this ordering can *regress* TTFT.

### Turn / round-trip reduction

Wall-clock is dominated by the COUNT of sequential model turns, not tokens. Every
dispatch and every agent follows `${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`:
subagents batch independent reads into one parallel turn, and the
orchestrator reads shared stable docs (the profile sections, the glossary excerpt)
**once per command** and injects them into the cacheable prefix of the agents that
need them rather than having each agent cold-read the same file. Orchestrators
also avoid spawning a subagent merely to read state already in hand — e.g. the build
confirms an existing worktree inline from the discovery map, and creates a missing one
with a direct `scripts/worktree-setup.sh` call rather than an agent.

### Reasoning Effort per Agent (lever 1)

Output tokens (including thinking) are the serial, decode-bound driver of per-turn
latency. The `effort` parameter is the direct knob: lower effort emits fewer tokens
across thinking + text + tool-call args. Each agent's default is set **in its own
frontmatter** (`agents/*.md`), and a dispatch can now override it per call (see the
finding below). The API default depends on the model: `medium` on Opus 5.5 and Haiku 5.5,
`high` on Sonnet 5.5, whose levels are also recalibrated from Sonnet 5
([Effort](https://platform.claude.com/docs/en/build-with-claude/effort#how-effort-works),
checked 2026-10-23). Every frontmatter `effort` value in `agents/` was set against older
models; `context/model-map.md` sets the TDD agent's task-level override. **Read the current value off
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
> spells it out at the dispatch site. For Scout's model map that means: an agent's frontmatter
> `effort` stays its default, and the model map (`context/model-map.md`) overrides it per task by being
> written into the dispatch instruction. A user who sets `CLAUDE_CODE_EFFORT_LEVEL`
> overrides the map, and the plugin cannot stop that; `scripts/task-model.sh` warns. What belongs here is the character of each agent's work, which is what
justifies a setting (eval-gate before lowering any agent — `low` is a capability
reduction, fine for mechanical work, risky for hard reasoning):

| Agent | Character of the work |
|-------|-----------------------|
| build-tdd-agent | agentic coding default |
| build-standards-agent | conformance judgment, bounded by criteria |
| build-adversarial-verifier-agent | hostile reasoning about test-coverage gaps; procedurally independent |
| bug-hunt-agent | reasoning about the check nobody wrote, then a failing test proving it; one area, one session |
| docs-review-agent | claim-by-claim comparison of a doc against the file that decides it; read-only |
| scout-agent | read-only trace of a request through the code, then a judgment on where to split it |
| spec-writer-agent | planning / strategy |

**Haiku 5.5 takes `effort` (corrected 2026-10-23).** This section used to say Haiku
takes no `effort`. That was true of Haiku 4.5, which rejects the parameter. Haiku 5.5
accepts all five levels and defaults to `medium`
([Effort](https://platform.claude.com/docs/en/build-with-claude/effort), section
"Recommended effort levels for Claude Haiku 5.5").

**Every agent states its `effort`.** The nine Haiku agents and the six Sonnet agents
(the C4 component, container and context agents, the E2E synthesizer and runner) had
none, so they ran at the model's default. Each now carries that default as an explicit value:
`medium` for Haiku, `high` for Sonnet, so nothing runs differently. Lowering any of them (`low` for
the mechanical C4 and templating agents is the obvious candidate) is a separate decision that needs
the eval gate above. `scripts/model-tier-lint.sh`'s `agent-effort` check fails an agent with no `effort` line.

**The C4 and E2E agents are registered agents like every other.** They carry
`name`/`description`/`model`/`tools`, so `effort` has somewhere to live, and dispatch as
`sparkle:<name>`, which makes them routable on the same terms as the rest — subject to the
Haiku rule above, which is what actually governs most of them.

`effort` is the mechanical half of output reduction; the prompt-content half is
`${CLAUDE_PLUGIN_ROOT}/context/output-token-discipline.md` (lever 3) — terse mechanical
output, delta state-tracking, no preamble/restatement, with reasoning stages preserved.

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
   - Hard debugging problems (a task Scout set to `opus`, or the rescue)
   - Adversarial verification (hostile reasoning about test gaps)

4. **Choose the model up front.** Sonnet to Opus is a one-way rescue: `context/model-map.md` § The cascade.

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
└── Complex tasks → Opus
```

## Future Enhancements

Potential improvements to model selection:
1. **Dynamic cost tracking** - Monitor token usage per phase
2. **Learning from history** - Analyze which model performed best for similar tasks
3. **Hybrid approaches** - Use multiple models for different aspects of same task