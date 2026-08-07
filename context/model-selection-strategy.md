# Model Selection Strategy

This document defines which Claude models should be used for different commands and sub-agents to optimize for both cost and performance.

## Model Capabilities Overview

| Model | Speed | Cost | Best For |
|-------|-------|------|----------|
| **Haiku** | Fastest | Lowest | Simple routing, structured tasks, documentation |
| **Sonnet** | Fast | Medium | General coding, testing, analysis, orchestration |
| **Opus** | Slower | Highest | Complex planning, architecture design, hard problems |

## Command-Level Model Selection

| Command | Model | Rationale |
|---------|-------|-----------|
| `/sparkle:init` | **Haiku** | Simple file reading, task analysis, routing logic |
| `/sparkle:plan` | **Opus** | Complex planning requiring deep strategic thinking |
| `/sparkle:creative` | **Sonnet** | Orchestration logic (delegates to sub-agents) |
| `/sparkle:build` | **Sonnet** | Orchestration logic (delegates to sub-agents) |
| `/sparkle:reflect` | **Sonnet** | Orchestration logic; spawns Reflection Agent (Sonnet) |
| `/sparkle:archive` | **Haiku** | Structured documentation following templates |
| `/sparkle:verify` | **Haiku** | Running tests, linting, basic validation |
| `/sparkle:roadmap` | **Sonnet** | Product planning and feature management |
| `/sparkle:uat` | **Sonnet** | Orchestration logic (delegates to UAT walker, synthesizer, spec writer) |
| `/sparkle:uat-init` | **Sonnet** | Interview-driven setup — structured but conversational |
| `/sparkle:ux-ingest` | **Sonnet** | Orchestration (v1.8 stub: spawns UX walker for live-walk mode) |
| `/sparkle:c4` | **Sonnet** | Orchestration (delegates to c4-code, c4-component, c4-entity-aggregator, c4-glossary-aggregator, c4-container, c4-context, c4-annotator, c4-backlink, c4-verifier); makes grouping judgments between code-level docs and component synthesis |

## Sub-Agent Model Selection

### Creative Phase Sub-Agents

| Sub-Agent | Model | Rationale |
|-----------|-------|-----------|
| **Architecture Design** | **Opus** | Complex system design requiring deep architectural thinking |
| **UI/UX Design** | **Sonnet** | Design exploration but more structured than architecture |
| **Algorithm Design** | **Opus** | Complex algorithmic thinking, performance analysis |

**Why different models:**
- Architecture and algorithms involve high complexity, multiple trade-offs, and system-wide implications → Opus
- UI/UX follows established patterns and frameworks, more structured → Sonnet

### Build Phase Sub-Agents

| Sub-Agent | Model | Routing |
|-----------|-------|---------|
| **Build Orchestrator** (runs Steps 0.5–11 for one phase) | **Sonnet** (effort **medium**) | The whole phase pipeline runs inside `sparkle:build-orchestrator-agent` so orchestration is Sonnet **regardless of the session model**; it dispatches the agents below. Medium effort (not low) so it reliably enforces the gates + drives full coverage; deep reasoning still stays in the dispatched agents. |
| **Integration Verifier** (Step 7 run-and-report) | **Haiku** (no `effort`) | `sparkle:build-verifier-agent` runs full suite + build + lint off the orchestrator loop, returns a structured verdict (the orchestrator owns the gate decision). |
| **Commit Guard** (Step 11 integrity check) | **none — deterministic script** | `${CLAUDE_PLUGIN_ROOT}/scripts/commit-guard.sh` runs the git filename checks (clean-tree, TDD-invariant, reported-present) and **exits 0/1**. The orchestrator runs it and obeys the exit code — there is no LLM in the pass/fail decision, because a model (even a dedicated guard agent) was observed to rubber-stamp the hard invariant (`prod=6 test=0 → PASS`). Hard gates are code, not judgments. |
| **TDD Agent** (tests + code) | **Sonnet** | Opus if Code Reviewer flags complex refactoring |
| **Batch Test Agent** (run + fix) | **Sonnet** | Pre-generation routing → Opus on hard failures (see below) |
| **Code Reviewer** | **Sonnet** | - |
| **Documentation Agent** | **Haiku** | - |

> **`/sparkle:build` is a thin dispatcher** (`commands/build.md`): it prints the context line, validates the slug, then dispatches the Build Orchestrator for ONE phase and owns the human gate on its return. The command therefore costs the session model only ~2 turns; the orchestration cost lands on Sonnet. (See `docs/performance-optimization-2.0.md` Part 8 — orchestrator cost ≈ turns × cached-prefix, so moving it to Sonnet + a fresh per-phase context attacks both rate and prefix.)

**Batch Test Agent — pre-generation routing (P2-1):**

Choose the fix model UP FRONT from observable difficulty rather than always
starting cheap and waiting for failed iterations:
- Small failing diff, few/localized failures, no prior escalation → **Sonnet**.
- Large diff, many or cross-file failures, OR this task already escalated → **Opus from iteration 1**.
- Unknown difficulty → Sonnet, escalate to Opus after iteration 3 (legacy cascade fallback).

**Why pre-generation routing:**
- A blind cheap-first cascade has a structural cost/latency ceiling — you pay for
  (and wait on) failed cheap iterations before the strong retry ([R1] arXiv:2605.06350).
- Routing predictably-hard failures straight to Opus removes that ceiling while
  keeping the cascade as the safe default when difficulty is unknown.
- The Batch Test Agent runs AND fixes in one warm context, so the model applies to
  both the run and the fix — no separate runner/fixer split (P0-2).

### UAT Phase Sub-Agents

| Sub-Agent | Model | Rationale |
|-----------|-------|-----------|
| **UAT Walker** | **Sonnet** | Multi-turn judgment, in-line UX flagging, recovery from unexpected page state |
| **UAT Synthesizer** | **Sonnet** | LLM-as-judge with rubric application, deduplication, conformance scoring |
| **UAT E2E Spec Writer** | **Haiku** | Structured templating from already-vetted walker telemetry. Same shape as Documentation Agent — judgment work happened upstream. ~5x cost savings vs Sonnet with no quality loss |
| **UAT UX Walker** (v1.8 stub) | **Sonnet** | Single-source live-walk for ux-patterns.md scaffold; reuses walker plumbing |

**Why Haiku for the E2E spec writer:**
- The Walker confirmed real selectors and waits; the Synthesizer vetted findings.
- Spec writing is mechanical: render scenarios, build a selector registry, build a network-waits table, append framework hints.
- No synthesis, no re-evaluation. Identical pattern to the existing Documentation Agent (also Haiku).

### C4 Architecture Phase Sub-Agents

| Sub-Agent | Model | Rationale |
|-----------|-------|-----------|
| **c4-code** | **Haiku** | Per-directory mechanical extraction of function/class signatures, file:line refs, dependencies. No synthesis, no judgment. ~5x cost savings vs Sonnet on the highest-volume agent in the workflow (one dispatch per source directory). Identical pattern to Documentation Agent and UAT E2E Spec Writer. |
| **c4-component** | **Sonnet** | Component-boundary identification requires judgment (domain vs technical vs ownership boundaries). Synthesizes per-directory code docs into logical components. Also synthesizes per-component Entity Lifecycles and Glossary (Bounded Context) sections (added in 1.8.3). |
| **c4-entity-aggregator** | **Sonnet** | Synthesizes per-code-doc entity entries into a system-wide ERD rollup at `memory-bank/c4/c4-entities.md`. Requires judgment on domain-boundary grouping, cross-container reference reconciliation, and aggregate-root identification. Dispatched once per `/sparkle:c4` run (Step 5b.5) between component synthesis and per-container detail. (Added in 1.8.3.) |
| **c4-glossary-aggregator** | **Haiku** | Clusters per-code-doc terms into a system-wide `memory-bank/c4/c4-glossary.md` with auto-canonicalization of high-confidence clusters, USER-MANAGED ambiguity blocks for medium-confidence ones, and carryover of prior decisions across runs. High-volume mechanical clustering — same Haiku economic pattern as c4-code and Documentation Agent. Dispatched once per `/sparkle:c4` run (Step 5b.7) after entity aggregation. (Added in 1.8.3.) |
| **c4-container** | **Sonnet** | Tech-stack mapping, deployment-def parsing, API spec discovery; reconciles per-component tech with deployment manifests. Per-container mode also consumes the entity list and writes an `Entities Backed Here` section (added in 1.8.3). |
| **c4-context** | **Sonnet** | High-level synthesis with persona inference and gap detection; cross-references productBrief.md and surfaces existing journey docs. |
| **c4-annotator** | **Haiku** | Idempotently adds AUTO-MANAGED sections to systemPatterns.md and techContext.md. Pure templating with timestamp + version substitution. |
| **c4-backlink** | **Haiku** | Reads c4-manifest.md and fills AUTO-MANAGED `parent-*` blocks in lower-level docs (code → component, component → container, container → context). Pure lookup + in-place block replacement; no synthesis, no source reading. Dispatched once at the end of every `/sparkle:c4` run. |
| **c4-verifier** | **Haiku** | Read-only sanity check: re-discovers source dirs, recomputes hashes, compares against manifest. No synthesis, no judgment — pure file-existence checks and hash arithmetic. Dispatched at end of every `/sparkle:c4` run and from `/sparkle:build`'s Documentation Agent (drift detection after source changes). |

**Why Haiku for c4-code:**
- The c4-code agent is dispatched once per source directory. On a 200-directory codebase, that's 200 dispatches per refresh — the cost dimension that dominates.
- The work is extraction, not synthesis: read files, write signatures with file:line refs, list dependencies. Higher-level judgment happens in c4-component.
- Identical economic pattern to Documentation Agent (Haiku) and UAT E2E Spec Writer (Haiku).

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

### Reflect Phase Sub-Agents

| Sub-Agent | Model | Rationale |
|-----------|-------|-----------|
| **Reflection Agent** | **Sonnet** | Task analysis and ecosystem evaluation |

**Why Sonnet:**
- Reflection requires structured analysis but follows templates
- Evaluates both task quality and Claude Code ecosystem
- Creates documentation with specific formats

### Verify Phase Sub-Agents

| Sub-Agent | Model | Rationale |
|-----------|-------|-----------|
| **Main Verification** | **Haiku** | Running commands, checking outputs |
| **Test Creation** (if needed) | **Sonnet** | Creating comprehensive unit tests |

**Conditional escalation:**
- If tests are missing and need creation → spawn Sonnet for test writing
- Otherwise Haiku handles lint/type/test execution

## Implementation Guidelines

### Command Files

Commands should specify the model when spawning sub-agents via the Task tool:

```markdown
Task tool call:
- subagent_type: "general-purpose"
- model: "haiku" | "sonnet" | "opus"
- description: "[Agent type] for [component]"
- prompt: [Full methodology + context]
```

### Cacheable Prompt Layout (MANDATORY)

Structure every dispatch prompt stable-prefix-first, variable-data-last, per
`${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`. The methodology
pointer and tool/output definitions form the byte-stable cacheable prefix; the
task specifics and the minimal discovery projection go LAST. Naive caching
without this ordering can *regress* TTFT (P0-3).

### Turn / round-trip reduction (MANDATORY)

Wall-clock is dominated by the COUNT of sequential model turns, not tokens. Every
dispatch and every agent follows `${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`:
sub-agents batch independent reads into one parallel turn (Rule 1), and the
orchestrator reads shared stable docs (`systemPatterns.md`, the glossary term pack)
**once per command** and injects them into the cacheable prefix of the agents that
need them rather than having each agent cold-read the same file (Rule 2). Orchestrators
also avoid spawning a sub-agent merely to read state already in hand — e.g. the build
confirms an existing worktree inline from the discovery map and spawns the Git Setup
agent only to CREATE one (P4).

### Reasoning Effort per Agent (lever 1)

Output tokens (including thinking) are the serial, decode-bound driver of per-turn
latency. The `effort` parameter is the direct knob: lower effort emits fewer tokens
across thinking + text + tool-call args. It is set **in each agent's frontmatter**
(`agents/*.md`), NOT per-dispatch (the Task tool has no `effort` field) and not globally;
the API default is `medium`. Mapping (eval-gate before lowering any agent — `low` is a
capability reduction, fine for mechanical work, risky for hard reasoning):

| Agent | Model | `effort` | Why |
|-------|-------|----------|-----|
| build-git-setup-agent | haiku | **n/a** | mechanical bash; no reasoning. Haiku does not accept `effort` — see the note below the table. |
| build-documentation-agent | haiku | **n/a** | structured templating. Haiku does not accept `effort`. |
| build-tdd-agent | sonnet | **medium** | agentic coding default |
| build-batch-test-agent | sonnet→opus* | **medium** | run+fix debugging loop |
| build-code-reviewer-agent | sonnet | **medium** | judgment, but bounded by criteria |
| auto-build-phase-reviewer-agent | sonnet | **medium** | thin spec-compliance gate |
| auto-build-final-reviewer-agent | opus | **high** | deep cross-phase whole-branch review |
| reflection-agent | sonnet | **medium** | structured analysis |
| creative-uiux-agent | sonnet | **medium** | structured design exploration |
| spec-writer-agent | opus | **high** | planning / strategy |
| creative-architecture-agent | opus | **high** | deep system design |
| creative-algorithm-agent | opus | **high** | algorithmic trade-offs |
| creative-user-journey-agent | opus | **high** | end-to-end UX reasoning |

\* The batch agent's **model** is overridden to Opus per-dispatch for predictably-hard
batches (pre-generation routing); `effort` is fixed at the frontmatter value (medium)
because it cannot be overridden per-dispatch.

**Haiku takes no `effort`.** The parameter is rejected on Haiku 4.5 — the only Haiku in
the current lineup — so a Haiku agent runs at the model's own default and the tier *is*
the cost control. The three Haiku agents carried `effort: low` for a while; the line was
inert at best, and it is gone. Do not add it back: for a Haiku agent, "make it cheaper"
means shortening the prompt, not lowering a knob that does not exist.

**Thirteen agents cannot carry an effort setting at all.** The C4 and UAT agents
(`agents/c4-*.md`, `agents/uat-*.md`) have **no frontmatter** and are dispatched as
`subagent_type: "general-purpose"` with their methodology read from disk, so their
definition file is never used as an agent definition — `model` comes from the dispatch
site and `effort` has nowhere to live. Registering them (ROADMAP Phase 1) is the
prerequisite for routing them at all; until then they run at the session default.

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
   - Code review
   - Orchestration logic
   - Standard analysis

3. **Use Opus for:**
   - Strategic planning
   - Complex architectural decisions
   - Algorithmic design with trade-offs
   - Hard debugging problems (after Sonnet attempts)

4. **Escalation Strategy:**
   - Start with cheaper model
   - Escalate to expensive model only when:
     - Multiple attempts failed (Batch Test Agent)
     - Explicitly complex task (Architecture, Planning)
     - Code Reviewer flags major refactoring needed

## Performance vs Cost Trade-offs

### Scenario: Batch Test Agent Failures

**Option A: Always use Opus**
- Pro: Might solve in 1 iteration
- Con: Expensive for simple failures (most cases)
- **Cost**: ~$15 per 1M tokens

**Option B: Always use Sonnet**
- Pro: Cheaper for simple failures
- Con: May not solve complex issues even after 5 iterations
- **Cost**: ~$3 per 1M tokens

**Option C: Escalation (Recommended)**
- Pro: Optimal cost for most cases, solves hard problems
- Con: Adds orchestration complexity
- **Cost**: ~$3-15 per 1M tokens (adaptive)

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
2. **Task complexity auto-detection** - Use heuristics to select model
3. **Learning from history** - Analyze which model performed best for similar tasks
4. **Hybrid approaches** - Use multiple models for different aspects of same task