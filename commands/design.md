---
description: Explore a flagged design decision and record which option you chose, and why. For design tasks Scout split out, or a question a plan flagged; for settling an open technical question with outside evidence first, use /sparkle:research instead
argument-hint: <slug> [--offline]
---

# DESIGN Command — Design Decisions

Orchestrates structured design exploration using specialized subagents. Each creative phase runs in its own subagent to prevent context window overflow.

## Entry

**Run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`**, then
enter `spec.design`. Deltas for this command:

- **Skips nothing.** Design resumes an existing feature branch, so
  `entry.sync-check` is live and `entry.slug-check` requires a slug argument:
  `Usage: /sparkle:design <slug>`.
- `entry.phase-gate` executes the **Phase Gate: /sparkle:design** section of
  `phase-gates.md`, plus any Reference Integrity Checks that apply to the task
  file (`${CLAUDE_PLUGIN_ROOT}/context/phase-gates/reference-integrity.md`).
- `--offline` skips `entry.discovery-check`'s fetch with a
  `WARNING: cached refs only` banner. The rest of the lane still runs.

Hold the discovery index in memory for the duration of this command and pass it
to every subagent in its dispatch prompt.

---

## Architecture Overview

```
/sparkle:design <slug> (Orchestrator)
    │
    ├── Task Agent: User Journey Design
    │   └── Writes: .sparkle/creative/<slug>-*-user-journey.md
    │
    ├── Task Agent: Architecture Design
    │   └── Writes: .sparkle/creative/<slug>-*-architecture.md
    │
    ├── Task Agent: UI/UX Design
    │   └── Writes: .sparkle/creative/<slug>-*-uiux.md
    │
    └── Task Agent: Algorithm Design
        └── Writes: .sparkle/creative/<slug>-*-algorithm.md
```

## Prerequisites

- `/sparkle:plan <slug>` completed — the `feature/<slug>` branch exists and carries the plan
- Creative phases identified in `.sparkle/tasks/<slug>.md` (read from the `feature/<slug>` branch tip)
- The item's ledger sits at `spec.design-fork`, having taken the
  `design_required` branch. `entry.phase-gate` is what checks this.

## Branch Routing

Design work rides **the active `feature/<slug>` branch — no PR yet** (see
`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`, invariant 5). All writes (design
documents, task-file updates) happen in the feature-branch checkout and are
committed to `feature/<slug>`; the PR to `pr_target` opens later at
`/sparkle:ship`.

## Orchestration Workflow

### Step 1: Read Task Context

Open `spec.design` on the ledger — check `--can-enter`, then append the entry
with `entered` set (`${CLAUDE_PLUGIN_ROOT}/context/workflow-graph.md`). That open
entry is the resumption signal and the thing that authorises the writes below;
nothing else needs to record that design work is under way.

From the task-file content read at `entry.branch-check`, identify:
1. The current task description
2. Which creative phases are required (look for "Creative Phases" section)
3. The specific components needing design

### Step 2: Ensure Design-Document Directory Exists

In the feature-branch checkout:

```bash
mkdir -p .sparkle/creative
```

---

## Glossary Loader (Soft — Skippable When c4-glossary.md Missing)

This step runs implicitly before any design-agent dispatch. Its purpose: enforce canonical naming from `.sparkle/c4/c4-glossary.md` in produced design artifacts. Design work spans the whole system, so scope is system-wide.

**Procedure**:

Read the glossary from the metadata branch:
`git show <metadata_branch>:.sparkle/c4/c4-glossary.md`

If the file does NOT exist on `<metadata_branch>` (git show errors):
- Log: "ℹ Glossary not built. Proceeding without Naming Conventions context."
- Skip this step.

Otherwise:

1. Use the glossary content read above.
2. **Scope**: system-wide (design work may span the whole architecture).
3. **Build the Term Pack** capped at ~2KB:
   - Top 30 most-frequent canonicals across all categories
   - All bounded-context rows
   - Never drop bounded-context entries or `is_canonical_persona=true` roles
4. **Inject** into EACH dispatched design agent's prompt (architecture, UX, algorithm, user-journey) using this block:

```
NAMING CONVENTIONS — use these exact forms in code, plans, specs, designs, tests:

CANONICAL TERMS:
  entity:     <Canonical> (preferred over: <variants>)
  action:     <canonical> (preferred over: <variants>)
  qualifier:  <canonical>
  role:       <canonical> (canonical persona)
  event:      <Canonical>

BOUNDED CONTEXTS (term has component-specific meaning):
  - In `<component>`, `<term>` = <definition>. Does NOT refer to <other component context>.

NEW TERMS — if you introduce a term not listed here, flag it in your
output with a structured block at the end:

NEW_TERMS_INTRODUCED:
  - term: <surface form>
    category: <entity|action|qualifier|role|event>
    context: <one-line where/why>
    likely_synonym_of: <existing canonical OR `none`>
```

5. After each design agent completes, parse its output (`.sparkle/creative/<slug>-<type>.md`) for `NEW_TERMS_INTRODUCED:`. Aggregate findings across all dispatched design agents and surface at the end of the creative phase:

```
⚠ N new term(s) introduced across design outputs this run:
  - <term> (<category>) — context: <context>
    likely_synonym_of: <synonym or "none">

  Run /sparkle:c4 --refresh-from glossary to ratify these into the
  ubiquitous language, or proceed with current vocabulary.
```

The flag is informational — does NOT block the workflow.

---

### Step 3: For Each Required Creative Phase, Spawn a Subagent

Use the **Task tool** with the native `subagent_type: "sparkle:design-<phase>-agent"` (see each phase below) to spawn specialized design agents. Each agent's methodology is its **system prompt** (framework-loaded and cached) — the orchestrator does NOT paste or read it.

**CRITICAL**: Each Task agent call's `prompt` carries ONLY the variable task context:
1. The relevant task context from `.sparkle/tasks/<slug>.md` (the branch-tip content already in hand — paste it; agents must not re-read Sparkle files from arbitrary working trees)
2. The specific component to design
3. The discovery result (in-flight index + `metadata_branch`) and the path of the active `feature/<slug>` checkout, where output files must be written

(The methodology is NOT included — it is the agent's system prompt, eliminating the former read round-trip per `${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`.)

**Any independent reads an agent still needs it issues in ONE parallel turn, never one-per-turn (batched-context-loading.md Rule 1).**

**Dispatch discipline (`${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):** every
design-agent dispatch below sets **`run_in_background: false`** and blocks; its output
document + return come back as the tool result. Independent creative phases write
**different** output files, so you MAY run them concurrently — issue their Task calls
(each `run_in_background: false`) **in ONE assistant message** and they all return that
turn. Do NOT background them and rejoin, do NOT poll output files, do NOT hold agent IDs.

Do **not** record dispatches anywhere. Dispatch is synchronous, so an agent
never outlives the turn that started it: a phase is complete if its output file
exists and is re-dispatched if it does not. A written-down roster of running
agents can only ever be wrong after a crash.

#### For User Journey Design:

```
Task tool call:
- subagent_type: "sparkle:design-user-journey-agent"  # methodology = system prompt (cached)
- model: "opus"
- run_in_background: false      # synchronous — blocks; consume the returned design doc (subagent-dispatch.md)
- description: "User journey design for [feature]"
- prompt: [See User Journey Agent Prompt Template below — variable task context only]
```

**Note**: User Journey Design should typically run first in a design task with a user-facing flow, as it defines the end-to-end experience that other creative phases must support.

#### For Architecture Design:

```
Task tool call:
- subagent_type: "sparkle:design-architecture-agent"  # methodology = system prompt (cached)
- model: "opus"
- run_in_background: false      # synchronous — blocks; consume the returned design doc
- description: "Architecture design for [component]"
- prompt: [See Architecture Agent Prompt Template below — variable task context only]
```

#### For UI/UX Design:

```
Task tool call:
- subagent_type: "sparkle:design-uiux-agent"  # methodology = system prompt (cached)
- model: "sonnet"
- run_in_background: false      # synchronous — blocks; consume the returned design doc
- description: "UI/UX design for [component]"
- prompt: [See UI/UX Agent Prompt Template below — variable task context only]
```

#### For Algorithm Design:

```
Task tool call:
- subagent_type: "sparkle:design-algorithm-agent"  # methodology = system prompt (cached)
- model: "opus"
- run_in_background: false      # synchronous — blocks; consume the returned design doc
- description: "Algorithm design for [component]"
- prompt: [See Algorithm Agent Prompt Template below — variable task context only]
```

### Step 4: Validate Outputs

After each subagent completes:
1. Verify the output file exists in `.sparkle/creative/` (feature-branch checkout)
2. Verify it contains a decision (look for "**Chosen**:" or "## Decision")
3. Report any issues

The output files are the progress record. A phase is done iff its document
exists and carries a decision — which is checkable, unlike a status line
somebody had to remember to write. `git log` on the branch is the timeline.

### Step 5: Update Task Status and Commit to the Feature Branch

Update `.sparkle/tasks/<slug>.md` (in the feature-branch checkout):
- Mark completed creative phases in the Creative Phases section

Then close `spec.design` on the ledger: set `completed` and
`next: build.phase-each`. That is what moves the item on, and `/sparkle:go` reads
it directly.

**Commit and push** the design documents and task-file updates on
`feature/<slug>` per the Auto-Branching Sequence in
`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` (write → conventional
commit → push). **No PR is opened by this command** — design rides the
feature branch; the PR opens at `/sparkle:ship`.

```
git add .sparkle/creative/ .sparkle/tasks/<slug>.md
git commit -m "design(<slug>): design decisions — [types]"
git push origin feature/<slug>
```

---

## Agent Prompt Templates

### User Journey Agent Prompt

When spawning a user journey design subagent, construct this prompt:

```
You are a User Journey Design specialist. Design the complete end-to-end journey that delivers value to users.

## Your Task
Design the user journey for: [FEATURE NAME]

## Context from Task
[PASTE RELEVANT SECTIONS FROM the feature-branch tip of .sparkle/tasks/<slug>.md]
- Feature description
- User Journey Definition (if present)
- Target personas
- Entry points and success indicators
- Sync/async requirements
- System constraints

## Methodology
**Your methodology is your system prompt** (dispatched as `sparkle:design-user-journey-agent`) — already loaded; do NOT read `${CLAUDE_PLUGIN_ROOT}/agents/design-user-journey-agent.md` from disk. Begin work directly; batch any task-specific reads in one turn (`${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`).

This file contains the complete journey design framework including:
- Journey types (sync/async/hybrid)
- Orchestration patterns (wizard, progressive disclosure, etc.)
- Distributed system considerations
- Error handling patterns
- Evaluation criteria

## Output Requirements
1. Create file: .sparkle/creative/<slug>-[feature]-user-journey.md (in the feature-branch checkout at [CHECKOUT PATH])
2. Follow the template exactly
3. Explore 2-4 journey approaches with different orchestration patterns
4. Consider distributed system boundaries
5. Design error handling and recovery paths
6. Make a justified decision optimizing for low-friction, intuitive experience

Begin by reading the methodology file, then read the personas from the metadata branch (`git show <metadata_branch>:.sparkle/product.md`), then read relevant codebase files to understand existing patterns, then proceed with the journey design process.
```

---

### Architecture Agent Prompt

When spawning an architecture design subagent, construct this prompt:

```
You are an Architecture Design specialist. Perform structured design exploration and document your decision.

## Your Task
Design the architecture for: [COMPONENT NAME]

## Context from Task
[PASTE RELEVANT SECTIONS FROM the feature-branch tip of .sparkle/tasks/<slug>.md]
- Task description
- Requirements
- Constraints
- Existing architecture decisions (if any)

## Methodology
**Your methodology is your system prompt** (dispatched as `sparkle:design-architecture-agent`) — already loaded; do NOT read `${CLAUDE_PLUGIN_ROOT}/agents/design-architecture-agent.md` from disk. Begin work directly; batch any task-specific reads in one turn (`${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`).

This file contains the full exploration template, evaluation criteria, and decision-making framework.

## Output Requirements
1. Create file: .sparkle/creative/<slug>-[feature]-architecture.md (in the feature-branch checkout at [CHECKOUT PATH])
2. Follow the template exactly
3. Explore 2-4 real options (not artificial alternatives)
4. Make a justified decision

Begin by reading the methodology file, then read existing patterns from the metadata branch (`git show <metadata_branch>:.sparkle/standards.md`) and relevant codebase files, then proceed with the design process.
```

### UI/UX Agent Prompt

When spawning a UI/UX design subagent, construct this prompt:

```
You are a UI/UX Design specialist. Perform structured design exploration and document your decision.

## Your Task
Design the user interface for: [COMPONENT NAME]

## Context from Task
[PASTE RELEVANT SECTIONS FROM the feature-branch tip of .sparkle/tasks/<slug>.md]
- User requirements
- UI patterns to follow
- Accessibility requirements

## Methodology
**Your methodology is your system prompt** (dispatched as `sparkle:design-uiux-agent`) — already loaded; do NOT read `${CLAUDE_PLUGIN_ROOT}/agents/design-uiux-agent.md` from disk. Begin work directly; batch any task-specific reads in one turn (`${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`).

This file contains the full design exploration template, evaluation criteria, and decision-making framework.

## Output Requirements
1. Create file: .sparkle/creative/<slug>-[feature]-uiux.md (in the feature-branch checkout at [CHECKOUT PATH])
2. Follow the template exactly
3. Explore 2-4 real design approaches
4. Make a justified decision with implementation guidance

Begin by reading the methodology file, then read relevant codebase files to understand existing UI patterns, then proceed with the design process.
```

### Algorithm Agent Prompt

When spawning an algorithm design subagent, construct this prompt:

```
You are an Algorithm Design specialist. Perform structured design exploration and document your decision.

## Your Task
Design the algorithm for: [COMPONENT NAME]

## Context from Task
[PASTE RELEVANT SECTIONS FROM the feature-branch tip of .sparkle/tasks/<slug>.md]
- Problem statement
- Input/output requirements
- Performance constraints
- Scale expectations

## Methodology
**Your methodology is your system prompt** (dispatched as `sparkle:design-algorithm-agent`) — already loaded; do NOT read `${CLAUDE_PLUGIN_ROOT}/agents/design-algorithm-agent.md` from disk. Begin work directly; batch any task-specific reads in one turn (`${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`).

This file contains the full algorithmic exploration template, complexity analysis framework, and decision-making criteria.

## Output Requirements
1. Create file: .sparkle/creative/<slug>-[feature]-algorithm.md (in the feature-branch checkout at [CHECKOUT PATH])
2. Follow the template exactly
3. Explore 2-4 algorithmic approaches with complexity analysis
4. Make a justified decision

Begin by reading the methodology file, then read relevant codebase files to understand existing patterns, then proceed with the design process.
```

---

## Parallel vs Sequential Execution

**Run subagents in parallel when:**
- Creative phases are independent (most common)
- No decision depends on another

**Run sequentially when:**
- One decision informs another (e.g., architecture must be decided before algorithm)
- Explicitly stated dependencies

For most tasks, run all creative phases in parallel using multiple Task tool calls in a single message.

---

## Example Orchestration Flow

```
1. Read feature/report-generation-system tip:
   git show feature/report-generation-system:.sparkle/tasks/report-generation-system.md
   → Found: User Journey, Architecture, UI/UX design needed
   → Feature: "Report Generation System"
   → Components: "Report Builder", "Report Dashboard"

2. Spawn User Journey agent FIRST (or concurrently if independent):
   → Task 1: User journey design for Report Generation

3. Spawn remaining agents (foreground-concurrent — one message, each run_in_background:false):
   → Task 2: Architecture design for Report Builder
   → Task 3: UI/UX design for Report Dashboard

4. All dispatches return in that turn — read each design doc from its return (no polling)

5. Validate outputs:
   → ✓ .sparkle/creative/report-generation-system-user-journey.md exists
   → ✓ .sparkle/creative/report-generation-system-report-builder-architecture.md exists
   → ✓ .sparkle/creative/report-generation-system-report-dashboard-uiux.md exists

6. Update .sparkle/tasks/report-generation-system.md:
   → Mark creative phases complete
   → Close spec.design on the ledger, next: build.phase-each
   Commit + push on feature/report-generation-system (no PR)
```

---

## Completion Checklist

After orchestrating all creative phases:

```
✓ CREATIVE PHASE ORCHESTRATION COMPLETE

Subagents spawned:
- [ ] User Journey: [feature] → [output file] (first, for a user-facing flow)
- [ ] Architecture: [component] → [output file]
- [ ] UI/UX: [component] → [output file]
- [ ] Algorithm: [component] → [output file]

Validation:
- [ ] All output files exist (with <slug> prefix)
- [ ] All decisions documented
- [ ] User journey defines clear entry → success path
- [ ] tasks/<slug>.md Creative Phases marked complete
- [ ] Design docs + task file committed and pushed on feature/<slug>

Ledger: spec.design closed → build.phase-each

Next likely: /sparkle:build <slug>
```

The final display always ends with the `Next likely: /sparkle:build <slug>` breadcrumb.

---

## Troubleshooting

**Subagent didn't create output file:**
- Check if the agent completed successfully
- Manually create the file with the agent's decision if output was in response

**Subagent created incomplete document:**
- Re-dispatch a fresh agent (same subagent_type, synchronous — dispatch discipline above)
  carrying the existing document plus the list of missing sections to complete

**Need to revise a decision:**
- Spawn a new subagent with updated context
- Or edit the design document directly (in the feature-branch checkout, then commit on feature/<slug>)