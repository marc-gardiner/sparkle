# Sparkle — 2.0: Adopting Claude Code Dynamic Workflows

**Status**: Research / Proposed
**Date**: 2026-06-18
**Source**: Claude Code "Dynamic workflows" feature ([code.claude.com/docs/en/workflows](https://code.claude.com/docs/en/workflows)) + [plugins reference](https://code.claude.com/docs/en/plugins-reference) + direct use (the two research passes behind [performance-optimization-2.0.md](performance-optimization-2.0.md) ran on this exact runtime via `/deep-research`)
**Related**: [performance-optimization-2.0.md](performance-optimization-2.0.md) (the optimizations this maps onto), [comparison-sparkle.md](comparison-sparkle.md)
**Scope**: Does the new dynamic-workflows runtime let Sparkle replace its hand-rolled, command-driven pseudo-orchestration — and does that advance the performance goals already identified? **No code changes proposed**; files named per recommendation.

---

## TL;DR

**Sparkle's commands are pseudo-workflows in which the LLM is the runtime.** `/sparkle:build` is an 11-step orchestration *described in markdown* that Claude executes turn-by-turn: it reads each step's context, spawns each sub-agent, **takes each sub-agent's full output back into its own context window**, decides the next step, and repeats. The orchestrator's context accumulates everything.

Dynamic workflows give Sparkle a **real runtime**: a JavaScript script holds the loop, the branching, and the intermediate results, so *"Claude's context holds only the final answer"* ([workflows docs][W]). This directly attacks the largest, previously-uncounted cost in Sparkle — **the orchestrator turn itself** — and provides native primitives (`pipeline` with no inter-stage barrier, `parallel`, schema-forced compact handoffs, per-stage model routing, in-session resume) that implement several of the [performance-optimization-2.0.md](performance-optimization-2.0.md) recommendations *as language features instead of prose the model must remember to follow*.

**But** there are hard constraints: a **plugin cannot ship a workflow** (not a plugin component type — [plugins reference][P]); workflows allow **no mid-run user input** (incompatible with one workflow spanning Sparkle's human-gated phases); subagents run in **`acceptEdits`** auto-approving edits; resume is **within-session only** (does not replace Sparkle's durable, cross-crash recovery); and the feature is **v2.1.154+, paid-plan, opt-in**. So the move is **hybrid and additive**, not a rewrite: keep commands as the user-facing, human-gated entrypoints; have their *internal multi-agent fan-out* run as workflows where available, with the current path as fallback.

---

## Part 1 — What the feature is

A **dynamic workflow** is a JavaScript script that orchestrates subagents at scale; Claude writes it from your task description and a runtime executes it **in the background** while the session stays responsive ([W]). The defining property, in the docs' own comparison table:

| | Subagents | Skills | Agent teams | **Workflows** |
|---|---|---|---|---|
| Who decides what runs next | Claude, turn by turn | Claude, following the prompt | Lead agent, turn by turn | **The script** |
| Where intermediate results live | Claude's context | Claude's context | Shared task list | **Script variables** |
| What's repeatable | Worker def | Instructions | Team def | **The orchestration itself** |
| Scale | A few/turn | Same | A handful of peers | **Dozens–hundreds/run** |
| Interruption | Restarts the turn | Restarts the turn | Teammates keep running | **Resumable in the same session** |

> *"A workflow moves the plan into code… the script holds the loop, the branching, and the intermediate results itself, so Claude's context holds only the final answer."* ([W])

**Scripting primitives** (from the runtime API, used directly in the research passes):
- `agent(prompt, opts)` — spawn a subagent; with a `schema` it returns a validated object (forced structured output), else its final text. `opts`: `label`, `phase`, `schema`, `model`, `isolation: 'worktree'`, `agentType`.
- `pipeline(items, ...stages)` — run each item through all stages **with NO barrier between stages** (item A can be in stage 3 while B is still in stage 1). Wall-clock = slowest single-item chain, not sum-of-slowest-per-stage.
- `parallel(thunks)` — concurrent with a **barrier** (await all).
- `phase(title)`, `log(msg)` — progress grouping/narration.
- `workflow(name, args)` — call a saved workflow inline.
- `args` — structured input passed at invocation. `budget` — token ceiling with `remaining()` for cost-bounded loops.

**Authoring & reuse**: Claude writes the script; you approve the planned phases; once it does what you want you save it to `.claude/workflows/` (project, shared) or `~/.claude/workflows/` (personal), where it becomes a `/<name>` command. `/deep-research` is a bundled example. Managed via `/workflows` (watch, pause `p`, stop `x`, restart agent `r`, save `s`).

**Limits** ([W]): no mid-run user input (only agent permission prompts pause it; *"for sign-off between stages, run each stage as its own workflow"*); no direct filesystem/shell from the script (agents do that); **≤16 concurrent agents**, **1,000 total per run**; subagents always run in `acceptEdits` and inherit your tool allowlist regardless of session mode; **resume works within the same session** only — exiting Claude Code restarts the workflow fresh next session. Availability: **v2.1.154+, all paid plans + API/Bedrock/Vertex/Foundry, opt-in** (on Pro via `/config`; org-disableable via `disableWorkflows`).

---

## Part 2 — The core insight: Sparkle pseudo-workflows vs. a real runtime

### 2.1 What Sparkle does today

`/sparkle:build` ([commands/build.md](../commands/build.md)) is orchestration encoded as **instructions to the model**. At runtime, Claude *is* the orchestrator. That means:

- **The orchestrator has a context window, and it fills up.** Every sub-agent's returned output, every step's context file, the full discovery blob, the running execution-state edits — all land in the orchestrator's context. This is a real, large cost that the [performance-optimization-2.0.md](performance-optimization-2.0.md) analysis only partially captured (it focused on the *sub-agents'* context; the *orchestrator's* accumulation is arguably bigger).
- **Control flow is the model re-reading prose each turn.** The 11-step sequence, the parallel-batch rule ("put all Task calls in a single message"), the resumption logic — these are markdown the model must interpret correctly every time. The 3-deep test-agent tree exists *partly to protect the orchestrator's context* — a lean Haiku "Test Orchestrator" coordinates so the main orchestrator doesn't ingest raw test output.
- **Parallelism is best-effort and barrier-bound.** Step 6 runs batches in parallel only within a group, with a hard barrier between groups, because that's what a model can reliably coordinate by hand.

### 2.2 What a workflow changes

Move that orchestration into a script and:

- **The orchestrator's context cost largely disappears.** Intermediate results live in script variables; Claude's context gets only the final summary. The entire reason for the lean-coordinator layer (Test Orchestrator Haiku) **evaporates** — a script has no context window to protect, so the 3-deep tree collapses to one agent per batch (directly realizing perf rec **P0-2**).
- **Control flow is deterministic code**, not remembered prose. `pipeline()` overlaps stages with **no barrier** — exactly the critical-path compression perf **P1-2** asks for, for free.
- **Handoffs are schema-forced compact objects** — the "return a 1–2k-token summary, not full context" pattern ([Anthropic multi-agent]) becomes `agent(..., {schema})` returning a validated object, instead of hoping a sub-agent summarizes.
- **Resumability is built in** (within session): completed `agent()` calls return cached results on resume — a partial, free version of Sparkle's crash recovery.

---

## Part 3 — How it maps onto the performance optimizations already identified

The payoff. Each [performance-optimization-2.0.md](performance-optimization-2.0.md) recommendation, and what a workflow runtime does for it:

| Perf rec | Today (pseudo-workflow) | With dynamic workflows | Net |
|---|---|---|---|
| **P0-2 Flatten 3-deep test tree** | Orchestrator→Runner→Fixer spawns to protect the orchestrator's context | Script has no context to protect → **one `agent()` per batch** with internal run+fix; or a `pipeline` | **Largely solved by construction** |
| **P1-2 Overlap independent steps** | Hard barrier between batch groups; review/docs wait | `pipeline()` = **no inter-stage barrier**; `parallel()` for build∥lint | **Native primitive** |
| **P0-4 Minimal discovery payload** | Full blob "passed to every sub-agent" via prose | Compute discovery once in JS; pass only the fields each `agent()` needs | **Trivial in code** |
| **P1-4 Observation masking** | Must instruct each agent to summarize; logs tee'd manually | `agent({schema})` returns a compact object; raw output never enters the orchestrator | **Structural** |
| **P1-1 Merge Test Writer + Coding** | Two spawns, disk re-read between | One `pipeline` stage, or a fused `agent()` | **Easy to express** |
| **P2-1 Pre-gen routing vs cascade** | Prose escalation rule | `opts.model` per `agent()`, chosen from observable difficulty in code | **Cleaner** |
| **P2-2 Fast path L1/L2** | Branch in markdown the model interprets | A small workflow (or skip the workflow entirely for trivial tasks) | **Either way** |
| **Token: orchestrator accumulation** | Orchestrator ingests everything | Intermediate results in script vars; context holds final answer only | **The biggest single win** |
| **P0-3 Cache-friendly layout** | Applies to each dispatch | Still applies — structure each `agent()` prompt static-first | **Orthogonal — still do it** |
| **P0-1 Affected-test selection** | A step the runner does | A stage the batch agent does | **Orthogonal — still do it** |
| **P1-3 Warm test process** | Per-iteration cold start | Agent still runs the tests; warmth is the agent's concern, not the runtime's | **Orthogonal — still do it** |

**Reading the table:** dynamic workflows *directly deliver or trivialize* the **orchestration-shape** optimizations (flattening, overlap, minimal payloads, compact handoffs, routing) — the wall-clock-critical-path and orchestrator-token wins. They are **orthogonal** to the *inside-an-agent* optimizations (affected-test selection, cache-friendly prompt layout, warm test daemons), which you still implement within each agent. The two layers compose: a workflow that runs flattened/overlapped stages whose agents each use affected-test selection and cache-friendly prompts captures **both** axes from [performance-optimization-2.0.md](performance-optimization-2.0.md).

Critically, the docs' **own warning aligns with the perf finding**: workflows shine for *"dozens to hundreds of agents"* and independent fan-out; they are not a license to fan out a dependency chain. The win for Sparkle's build core is **collapsing and overlapping the serial chain in code**, not spawning more agents — exactly the perf doc's conclusion.

---

## Part 4 — Feasibility & constraints (read before planning adoption)

| Constraint | Impact on Sparkle | Mitigation |
|---|---|---|
| **Plugins can't ship workflows** (not a component type — [P]) | Sparkle cannot register `/sparkle:*` workflows from the plugin package | `/sparkle:init`/`/sparkle:upgrade` **write** scripts into the project's `.claude/workflows/`; or Sparkle commands author-and-run a workflow **inline** at runtime when available |
| **No mid-run user input** ([W]) | One workflow **cannot** span Sparkle's human-gated phase boundaries | Map **one workflow per phase** — which matches Sparkle's existing "one phase at a time, human review between" design exactly |
| **Subagents run `acceptEdits`** (auto-approve edits) | Must not let auto-edits bypass protected-branch hygiene | All Sparkle writes already reach protected branches via **git/PR**, not raw edits; keep clean-tree gate + branch-routing as the guard. Verify worktree isolation holds |
| **Resume is within-session only** ([W]) | Does **not** replace Sparkle's cross-crash recovery | Keep the durable task-file/git state machine as the source of truth; treat workflow resume as a bonus for same-session interruptions |
| **v2.1.154+, paid, opt-in** | A plugin used by many teams can't hard-depend on it | **Detect and degrade**: use the workflow path when enabled, fall back to today's command orchestration otherwise. `/sparkle:doctor` reports availability |
| **≤16 concurrent / 1,000 total agents** | Fine for Sparkle; even c4 on a 200-dir repo fits | Chunk very large fan-outs; `log()` any cap-driven truncation |
| **Cost: a run uses more tokens than a chat** | Real, but offset by removing orchestrator accumulation | Use `budget` ceilings; route mechanical stages to Haiku via `opts.model`; pilot on a slice |

---

## Part 5 — What should (and shouldn't) become a workflow

**Strong candidates** (multi-agent fan-out already, mostly mechanical, benefit most from a real runtime):

1. **`/sparkle:c4`** — one `c4-code` agent **per source directory** (up to ~200 dispatches), then aggregation. This is a textbook `pipeline`/`parallel` fan-out-then-synthesize; it is the single best first candidate and a low-risk pilot (mostly read-only extraction).
2. **`/sparkle:build` *phase execution* (Steps 3–9)** — the highest-value target: collapses the 3-deep test tree (P0-2), overlaps build∥lint and speculative review/docs (P1-2), forces compact handoffs (P1-4), and removes orchestrator accumulation. Keep it **one workflow per build phase** so the human gate between phases survives the no-mid-run-input limit.
3. **`/sparkle:uat`** — walker → synthesizer → spec-writer is a clean staged pipeline.

**Keep as commands / conversational** (human-gated, interactive, or single-shot):

- The **user-facing entrypoints and phase gates** (`/sparkle:sparkle`, the approval points) — they need mid-run human judgment workflows can't provide.
- **`/sparkle:plan` / `/sparkle:creative`** — exploratory, benefit from turn-by-turn human steering (though `/sparkle:creative`'s *N-independent-design-options* could be a `parallel` panel that returns to the human to choose).
- **Trivial L1 tasks** — per the perf doc and the SOTA "minimal agent" finding, these shouldn't be orchestrated at all; a workflow would be overhead.

**Rule of thumb** (matches the docs' guidance): use a workflow when the work is *fan-out at scale with codified orchestration*; keep a command when the work needs *human judgment mid-flight* or is *small enough for one turn*.

---

## Part 6 — Recommended adoption path

Additive and reversible. Each step keeps the current command path as fallback.

1. **Pilot on `/sparkle:c4`** (lowest risk, biggest fan-out). `/sparkle:init` writes a `c4` workflow script into `.claude/workflows/`; the command detects it + workflow availability and delegates, else runs today's path. Measure tokens + wall-clock against the current run on the same repo.
2. **Instrument first** (the perf doc's "measure before collapsing"): capture per-stage wall-clock and token spend for the command path so the workflow's gains are provable, not assumed.
3. **Convert `/sparkle:build` phase execution** to a per-phase workflow once the c4 pilot validates the delegation + fallback pattern. This is where the flattening (P0-2) and overlap (P1-2) wins land.
4. **Add a `/sparkle:doctor` check** for workflow availability (version ≥ 2.1.154, enabled, paid plan) and report which commands will use the fast path.
5. **Keep the fallback permanently.** The plugin must work for users without workflows enabled; the workflow path is an accelerator, not a dependency.

---

## Part 7 — Risks & open questions

- **Auto-`acceptEdits` × protected branches.** Workflow subagents auto-approve file edits. Sparkle's safety rests on git/PR routing + clean-tree gates, not edit prompts — *verify* that holds when edits are auto-approved inside worktrees, and that no agent can push to a protected branch.
- **Distribution mechanics.** Init-writing scripts into `.claude/workflows/` means the scripts are versioned with the *project*, not the *plugin* — `/sparkle:upgrade` must reconcile script drift (same problem the memory-bank manifest already solves). Confirm whether a future plugin-component path for workflows lands; if so, prefer it.
- **Cross-session recovery gap.** Workflow resume dies on Claude Code exit; Sparkle's durable recovery must remain the truth source, with the workflow re-derivable from task-file state.
- **Determinism vs. adaptivity.** Moving control flow into a fixed script trades the model's turn-by-turn adaptivity for repeatability. For mechanical fan-out (c4, test batches) that's a clear win; for genuinely adaptive debugging it may be worse — keep the adaptive parts in-agent, not in the script.
- **Token-cost honesty.** A workflow run *can* cost more than a chat ([W]); the net win depends on the orchestrator-accumulation savings exceeding the fan-out premium. **Must be measured** (step 2 above), not assumed.

---

## Sources

- **[W]** Claude Code — *Orchestrate subagents at scale with dynamic workflows*. https://code.claude.com/docs/en/workflows (feature definition, comparison table, limits, availability; quotes verbatim)
- **[P]** Claude Code — *Plugins reference* (component types: skills, commands, agents, hooks, MCP/LSP servers, monitors, output-styles, themes — **no workflows component**). https://code.claude.com/docs/en/plugins-reference
- Claude Code — *Subagents*. https://code.claude.com/docs/en/sub-agents
- Direct use: the two adversarially-verified research passes behind [performance-optimization-2.0.md](performance-optimization-2.0.md) executed on this runtime (`/deep-research` bundled workflow).
- Optimization mapping target: [performance-optimization-2.0.md](performance-optimization-2.0.md) (P0–P2 recommendations); supporting SOTA: [Anthropic multi-agent research system](https://www.anthropic.com/engineering/multi-agent-research-system) (compact-summary handoffs; fan-out warning for coding/debugging).
- **Internal:** [commands/build.md](../commands/build.md), [commands/c4.md](../commands/c4.md), [commands/uat.md](../commands/uat.md), [context/build-steps/](../context/build-steps/), [context/model-selection-strategy.md](../context/model-selection-strategy.md), [context/discovery.md](../context/discovery.md).