---
description: Design exploration for Level 3-4 tasks using specialized agents
argument-hint: <slug> [--offline]
---

# CREATIVE Command - Design Decisions

Orchestrates structured design exploration using specialized sub-agents. Each creative phase runs in its own sub-agent to prevent context window overflow.

## Context Line (always first)

Before any other output, print the one-line context header per
`${CLAUDE_PLUGIN_ROOT}/context/context-line.md`:

```
[<repo> · <branch>[ (Phase X/Y)] · → <promotion chain> · <N> in-flight by team]
```

Computing the line must never block the command — on any error, print the
short form `[<repo> · <branch>]` and continue.

---

## Discovery (mandatory)

Run the discovery sequence per `${CLAUDE_PLUGIN_ROOT}/context/discovery.md`
(synchronous fetch — creative is a mutating command). Hold the result in
memory for the duration of this command and pass it to every sub-agent in its
dispatch prompt. `--offline` skips the fetch with a `WARNING: cached refs only`
banner.

`metadata_branch` comes from `memory-bank/projectConfig.md` (read via
`git show <metadata_branch>:memory-bank/projectConfig.md`; bootstrap from the
repo default branch).

---

## Clean-Tree Gate (invariant 7)

After discovery: if `git status --porcelain -- memory-bank/` is non-empty in
the current checkout **or any worktree** (`git worktree list` from discovery):
HALT — `Uncommitted memory-bank changes: <files>. Commit or stash before
proceeding.`

---

## Architecture Overview

```
/sparkle:creative <slug> (Orchestrator)
    │
    ├── Task Agent: User Journey Design (Opus)
    │   └── Writes: memory-bank/creative/<slug>-*-user-journey.md
    │
    ├── Task Agent: Architecture Design (Opus)
    │   └── Writes: memory-bank/creative/<slug>-*-architecture.md
    │
    ├── Task Agent: UI/UX Design (Sonnet)
    │   └── Writes: memory-bank/creative/<slug>-*-uiux.md
    │
    └── Task Agent: Algorithm Design (Opus)
        └── Writes: memory-bank/creative/<slug>-*-algorithm.md
```

## Prerequisites

- `/sparkle:plan <slug>` command completed — the `feature/<slug>` branch exists and carries the plan
- Creative phases identified in `memory-bank/tasks/<slug>.md` (read from the `feature/<slug>` branch tip)
- Status: PLANNING_COMPLETE or PLANNING

## Branch Routing

Creative work rides **the active `feature/<slug>` branch — no PR yet** (see
`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`). All writes (creative
documents, task-file updates) happen in the feature-branch checkout and are
committed to `feature/<slug>`; the PR to `pr_target` opens later at
`/sparkle:archive`. Never commit to a branch listed in `protected_branches`.

## Orchestration Workflow

### Step 0.01: Resolve Slug (REQUIRED)

**Arguments provided**: `$ARGUMENTS`

```
IF $ARGUMENTS is empty:
    STOP with: "Usage: /sparkle:creative <slug>"

ELSE:
    SET slug = first word of $ARGUMENTS
    SET task_file = "memory-bank/tasks/<slug>.md"
    LOCATE feature/<slug> in the discovery index
        IF no such branch: STOP with
        "No in-flight branch feature/<slug>. Run /sparkle:plan first."
    VERIFY the task file exists on the branch tip:
        git show feature/<slug>:memory-bank/tasks/<slug>.md
    STOP if not.
```

The slug is the display label everywhere in this command's output — never a
numeric label.

---

### Step 0.02: Sync-Before-Resume (MANDATORY)

This command resumes an existing feature branch. Run the Sync-Before-Resume
sequence per `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` §Sync-Before-Resume:

```
1. Compare HEAD of feature/<slug> to origin/<pr_target>
   (the feature base ref — branch-routing.md § Base Ref by Bucket;
    collapsed, == origin/<metadata_branch>)
2. If behind:
     - If memory-bank/ has no conflicts: auto-rebase the feature branch,
       log "Auto-rebased feature/<slug> onto origin/<pr_target>", continue
     - If memory-bank/ has conflicts: HALT with rebase instructions
3. Re-read task state from the feature branch tip (post-rebase):
     git show feature/<slug>:memory-bank/tasks/<slug>.md
```

Auto-rebase is local to the feature branch — it never writes to a protected
branch.

---

### Step 0.03: Read Task State, Then Enter the Feature Branch Checkout

**Reads come from branches, not the working tree** (invariant 6):

- In-flight task state: `git show feature/<slug>:memory-bank/tasks/<slug>.md` (post-rebase tip — already in hand from Step 0.02)
- Baseline docs (productBrief, systemPatterns, techContext, c4 glossary, ...): `git show <metadata_branch>:memory-bank/...`

Then switch into the `feature/<slug>` checkout for writes: if discovery shows
a worktree for `feature/<slug>`, operate there; otherwise check out
`feature/<slug>` in the current clone. Files this command writes (creative
documents, task-file updates) are edited in this active feature-branch
checkout — that is the one permitted exception to the git-show rule.

---

### Step 0.05: Phase Gate (MANDATORY)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/phase-gates.md` — execute the **Phase Gate: /sparkle:creative** section, using the task-file content read from the `feature/<slug>` branch tip.

This is a **hard block**. If any check fails, STOP and display the error. Do not proceed.

Also execute any **Reference Integrity Checks** that apply when reading the task file.

---

### Step 0.1: Check for Interrupted Creative Session (RESUMPTION LOGIC)

**FIRST ACTION**: Before starting any work, check if there's an interrupted creative session to resume.

**Read**: the Execution State section of `memory-bank/tasks/<slug>.md` (from the branch-tip content read in Step 0.03)

**Check the following:**
1. **Build Status** in task file Execution State: Is it "RUNNING"?
2. **Active Creative Sub-Agents**: Are there agents with RUNNING status listed?
3. **Current Phase**: Is it showing CREATIVE?

**Resumption Decision Tree:**

```
IF tasks/<slug>.md Execution State shows "Build Status: RUNNING" AND "Current Phase: CREATIVE":
    ├─> READ the task file completely (branch-tip content)
    ├─> READ the task file's Completed Steps section to see which creative phases completed
    ├─> IDENTIFY which creative phases are complete (output file exists) vs incomplete
    ├─> UPDATE task file Execution State with "RESUMING" note
    ├─> RE-DISPATCH agents for the incomplete phases only (from clean state)
    └─> CONTINUE workflow
    # Dispatch is synchronous (context/subagent-dispatch.md): no design agent is left
    # "RUNNING" across a resume — the crash killed it. Do NOT hold agent IDs or
    # TaskOutput-poll; a phase is done iff its output file exists, else re-dispatch it.
ELSE IF no RUNNING creative state in task file:
    ├─> This is a NEW creative session
    ├─> INITIALIZE task file Execution State
    └─> PROCEED to Step 1
```

**If Resuming:**
- Log: "🔄 RESUMING INTERRUPTED CREATIVE SESSION"
- Log: "Completed phases: [list from task file Completed Steps]"
- Log: "Remaining phases: [list]"
- Verify outputs exist for completed phases in `memory-bank/creative/` (in the feature-branch checkout)
- Update task file Execution State to show resumption

**If Starting New:**
- Log: "▶️  STARTING NEW CREATIVE SESSION"
- Initialize task file Execution State section
- Proceed to Step 0.5

---

### Step 0.5: Agent Rules Index Check

**Purpose**: Ensure user-supplied agent rules are indexed and current before creative exploration. This step operates in the active `feature/<slug>` checkout (the index, if regenerated, is a file this command writes and rides the feature branch).

**IMPORTANT**: Use the **Glob** and **Read** tools for all checks below. Do NOT use Bash commands (ls, find, test -d, etc.) for existence checks.

1. Use **Glob** with pattern `memory-bank/agent-rules/*.md` to check if any rule files exist.
   - If no matches: No agent rules configured (optional). Skip to next step.
   - If matches found: Continue.

2. Use **Glob** with pattern `memory-bank/agent-rules-index.md` to check if the index exists.
   - If no match: Agent rules found but not indexed. Run `/sparkle:rules-index` workflow inline, then continue.
   - If match found: Agent rules index exists. Continue.

3. Check if reindex is needed by comparing file modification times. Use **Glob** to list `memory-bank/agent-rules/*.md` (sorted by modification time) and compare the most recent rule file's modification time against `memory-bank/agent-rules-index.md`.
   - If any rule file is newer than the index: Run `/sparkle:rules-index` workflow inline.
   - Otherwise: Agent rules index is current.

---

### Step 1: Read Task Context

**Update the `tasks/<slug>.md` Execution State (in the feature-branch checkout):**
```markdown
**Build Status**: RUNNING
**Current Phase**: CREATIVE
**Current Step**: Reading task context
**Step Started**: [timestamp]
**Can Resume**: YES
```

From the task-file content (branch tip, Step 0.03), identify:
1. The current task description
2. Which creative phases are required (look for "Creative Phases" section)
3. The specific components needing design

### Step 2: Ensure Creative Directory Exists

In the feature-branch checkout:

```bash
mkdir -p memory-bank/creative
```

---

## Glossary Loader (Soft — Skippable When c4-glossary.md Missing)

This step runs implicitly before any creative-agent dispatch. Its purpose: enforce canonical naming from `memory-bank/c4/c4-glossary.md` in produced creative artifacts. Creative work spans the whole system, so scope is system-wide.

**Procedure**:

Read the glossary from the metadata branch:
`git show <metadata_branch>:memory-bank/c4/c4-glossary.md`

If the file does NOT exist on `<metadata_branch>` (git show errors):
- Log: "ℹ Glossary not built. Proceeding without Naming Conventions context."
- Skip this step.

Otherwise:

1. Use the glossary content read above.
2. **Scope**: system-wide (creative designs may span the whole architecture).
3. **Build the Term Pack** capped at ~2KB:
   - Top 30 most-frequent canonicals across all categories
   - All bounded-context rows
   - Never drop bounded-context entries or `is_canonical_persona=true` roles
4. **Inject** into EACH dispatched creative agent's prompt (architecture, UX, algorithm, user-journey) using this block:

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

5. After each creative agent completes, parse its output (`memory-bank/creative/<slug>-<type>.md`) for `NEW_TERMS_INTRODUCED:`. Aggregate findings across all dispatched creative agents and surface at the end of the creative phase:

```
⚠ N new term(s) introduced across creative outputs this run:
  - <term> (<category>) — context: <context>
    likely_synonym_of: <synonym or "none">

  Run /sparkle:c4 --refresh-from glossary to ratify these into the
  ubiquitous language, or proceed with current vocabulary.
```

The flag is informational — does NOT block the workflow.

---

### Step 3: For Each Required Creative Phase, Spawn a Sub-Agent

Use the **Task tool** with the native `subagent_type: "sparkle:creative-<phase>-agent"` (see each phase below) to spawn specialized design agents. Each agent's methodology is its **system prompt** (framework-loaded and cached) — the orchestrator does NOT paste or read it.

**CRITICAL**: Each Task agent call's `prompt` carries ONLY the variable task context:
1. The relevant task context from `memory-bank/tasks/<slug>.md` (the branch-tip content already in hand — paste it; agents must not re-read memory-bank files from arbitrary working trees)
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

**Before spawning, update the `tasks/<slug>.md` Active Sub-Agents section:**
```markdown
### Active Sub-Agents
- [Agent type] (e.g., "Architecture Design"): DISPATCHED, Started: [timestamp]
```

#### For User Journey Design:

```
Task tool call:
- subagent_type: "sparkle:creative-user-journey-agent"  # methodology = system prompt (cached); effort=high per its definition
- model: "opus"
- run_in_background: false      # synchronous — blocks; consume the returned design doc (subagent-dispatch.md)
- description: "User journey design for [feature]"
- prompt: [See User Journey Agent Prompt Template below — variable task context only]
```

**Note**: User Journey Design is REQUIRED for Level 3-4 tasks and should typically run first, as it defines the end-to-end experience that other creative phases must support.

#### For Architecture Design:

```
Task tool call:
- subagent_type: "sparkle:creative-architecture-agent"  # methodology = system prompt (cached); effort=high per its definition
- model: "opus"
- run_in_background: false      # synchronous — blocks; consume the returned design doc
- description: "Architecture design for [component]"
- prompt: [See Architecture Agent Prompt Template below — variable task context only]
```

#### For UI/UX Design:

```
Task tool call:
- subagent_type: "sparkle:creative-uiux-agent"  # methodology = system prompt (cached); effort=medium per its definition
- model: "sonnet"
- run_in_background: false      # synchronous — blocks; consume the returned design doc
- description: "UI/UX design for [component]"
- prompt: [See UI/UX Agent Prompt Template below — variable task context only]
```

#### For Algorithm Design:

```
Task tool call:
- subagent_type: "sparkle:creative-algorithm-agent"  # methodology = system prompt (cached); effort=high per its definition
- model: "opus"
- run_in_background: false      # synchronous — blocks; consume the returned design doc
- description: "Algorithm design for [component]"
- prompt: [See Algorithm Agent Prompt Template below — variable task context only]
```

### Step 4: Validate Outputs

After each sub-agent completes:
1. Verify the output file exists in `memory-bank/creative/` (feature-branch checkout)
2. Verify it contains a decision (look for "**Chosen**:" or "## Decision")
3. Report any issues

**After each agent completes (the dispatch returned), update `tasks/<slug>.md`:**
```markdown
### Active Sub-Agents
- [Agent type]: COMPLETE

### Completed Steps
- [Agent type] Creative Design: COMPLETE ([timestamp]) - Output: memory-bank/creative/<slug>-[name]-[type].md
```

(The task file's Completed Steps section is the resumption record — there is no separate progress log in v2; `git log` on the branch is the timeline.)

### Step 5: Update Task Status and Commit to the Feature Branch

Update `memory-bank/tasks/<slug>.md` (in the feature-branch checkout):
- Mark completed creative phases in the Creative Phases section
- Set header `**Status**: CREATIVE_COMPLETE` when all phases done

**Update the `tasks/<slug>.md` Execution State when all creative work done:**
```markdown
**Build Status**: IDLE
**Current Phase**: CREATIVE → BUILD
**Can Resume**: NO
```

**Commit and push** the creative documents and task-file updates on
`feature/<slug>` per the Auto-Branching Sequence in
`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md` (write → conventional
commit → push). **No PR is opened by this command** — creative rides the
feature branch; the PR opens at `/sparkle:archive`.

```
git add memory-bank/creative/ memory-bank/tasks/<slug>.md
git commit -m "creative(<slug>): design decisions — [types]"
git push origin feature/<slug>
```

---

## Agent Prompt Templates

### User Journey Agent Prompt

When spawning a user journey design sub-agent, construct this prompt:

```
You are a User Journey Design specialist. Design the complete end-to-end journey that delivers value to users.

## Your Task
Design the user journey for: [FEATURE NAME]

## Context from Task
[PASTE RELEVANT SECTIONS FROM the feature-branch tip of memory-bank/tasks/<slug>.md]
- Feature description
- User Journey Definition (if present)
- Target personas
- Entry points and success indicators
- Sync/async requirements
- System constraints

## Methodology
**Your methodology is your system prompt** (dispatched as `sparkle:creative-user-journey-agent`) — already loaded; do NOT read `${CLAUDE_PLUGIN_ROOT}/agents/creative-user-journey-agent.md` from disk. Begin work directly; batch any task-specific reads in one turn (`${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`).

This file contains the complete journey design framework including:
- Journey types (sync/async/hybrid)
- Orchestration patterns (wizard, progressive disclosure, etc.)
- Distributed system considerations
- Error handling patterns
- Evaluation criteria

## Output Requirements
1. Create file: memory-bank/creative/<slug>-[feature]-user-journey.md (in the feature-branch checkout at [CHECKOUT PATH])
2. Follow the template exactly
3. Explore 2-4 journey approaches with different orchestration patterns
4. Consider distributed system boundaries
5. Design error handling and recovery paths
6. Make a justified decision optimizing for low-friction, intuitive experience

Begin by reading the methodology file, then read the personas from the metadata branch (`git show <metadata_branch>:memory-bank/productBrief.md`), then read relevant codebase files to understand existing patterns, then proceed with the journey design process.
```

---

### Architecture Agent Prompt

When spawning an architecture design sub-agent, construct this prompt:

```
You are an Architecture Design specialist. Perform structured design exploration and document your decision.

## Your Task
Design the architecture for: [COMPONENT NAME]

## Context from Task
[PASTE RELEVANT SECTIONS FROM the feature-branch tip of memory-bank/tasks/<slug>.md]
- Task description
- Requirements
- Constraints
- Existing architecture decisions (if any)

## Methodology
**Your methodology is your system prompt** (dispatched as `sparkle:creative-architecture-agent`) — already loaded; do NOT read `${CLAUDE_PLUGIN_ROOT}/agents/creative-architecture-agent.md` from disk. Begin work directly; batch any task-specific reads in one turn (`${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`).

This file contains the full exploration template, evaluation criteria, and decision-making framework.

## Output Requirements
1. Create file: memory-bank/creative/<slug>-[feature]-architecture.md (in the feature-branch checkout at [CHECKOUT PATH])
2. Follow the template exactly
3. Explore 2-4 real options (not artificial alternatives)
4. Make a justified decision

Begin by reading the methodology file, then read existing patterns from the metadata branch (`git show <metadata_branch>:memory-bank/systemPatterns.md`) and relevant codebase files, then proceed with the design process.
```

### UI/UX Agent Prompt

When spawning a UI/UX design sub-agent, construct this prompt:

```
You are a UI/UX Design specialist. Perform structured design exploration and document your decision.

## Your Task
Design the user interface for: [COMPONENT NAME]

## Context from Task
[PASTE RELEVANT SECTIONS FROM the feature-branch tip of memory-bank/tasks/<slug>.md]
- User requirements
- UI patterns to follow
- Accessibility requirements

## Methodology
**Your methodology is your system prompt** (dispatched as `sparkle:creative-uiux-agent`) — already loaded; do NOT read `${CLAUDE_PLUGIN_ROOT}/agents/creative-uiux-agent.md` from disk. Begin work directly; batch any task-specific reads in one turn (`${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`).

This file contains the full design exploration template, evaluation criteria, and decision-making framework.

## Output Requirements
1. Create file: memory-bank/creative/<slug>-[feature]-uiux.md (in the feature-branch checkout at [CHECKOUT PATH])
2. Follow the template exactly
3. Explore 2-4 real design approaches
4. Make a justified decision with implementation guidance

Begin by reading the methodology file, then read relevant codebase files to understand existing UI patterns, then proceed with the design process.
```

### Algorithm Agent Prompt

When spawning an algorithm design sub-agent, construct this prompt:

```
You are an Algorithm Design specialist. Perform structured design exploration and document your decision.

## Your Task
Design the algorithm for: [COMPONENT NAME]

## Context from Task
[PASTE RELEVANT SECTIONS FROM the feature-branch tip of memory-bank/tasks/<slug>.md]
- Problem statement
- Input/output requirements
- Performance constraints
- Scale expectations

## Methodology
**Your methodology is your system prompt** (dispatched as `sparkle:creative-algorithm-agent`) — already loaded; do NOT read `${CLAUDE_PLUGIN_ROOT}/agents/creative-algorithm-agent.md` from disk. Begin work directly; batch any task-specific reads in one turn (`${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`).

This file contains the full algorithmic exploration template, complexity analysis framework, and decision-making criteria.

## Output Requirements
1. Create file: memory-bank/creative/<slug>-[feature]-algorithm.md (in the feature-branch checkout at [CHECKOUT PATH])
2. Follow the template exactly
3. Explore 2-4 algorithmic approaches with complexity analysis
4. Make a justified decision

Begin by reading the methodology file, then read relevant codebase files to understand existing patterns, then proceed with the design process.
```

---

## Parallel vs Sequential Execution

**Run sub-agents in parallel when:**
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
   git show feature/report-generation-system:memory-bank/tasks/report-generation-system.md
   → Found: User Journey, Architecture, UI/UX design needed
   → Feature: "Report Generation System"
   → Components: "Report Builder", "Report Dashboard"

2. Spawn User Journey agent FIRST (or concurrently if independent):
   → Task 1: User journey design for Report Generation (Opus)

3. Spawn remaining agents (foreground-concurrent — one message, each run_in_background:false):
   → Task 2: Architecture design for Report Builder (Opus)
   → Task 3: UI/UX design for Report Dashboard (Sonnet)

4. All dispatches return in that turn — read each design doc from its return (no polling)

5. Validate outputs:
   → ✓ memory-bank/creative/report-generation-system-user-journey.md exists
   → ✓ memory-bank/creative/report-generation-system-report-builder-architecture.md exists
   → ✓ memory-bank/creative/report-generation-system-report-dashboard-uiux.md exists

6. Update memory-bank/tasks/report-generation-system.md:
   → Mark creative phases complete
   → Status: CREATIVE_COMPLETE
   Commit + push on feature/report-generation-system (no PR)
```

---

## Completion Checklist

After orchestrating all creative phases:

```
✓ CREATIVE PHASE ORCHESTRATION COMPLETE

Sub-agents spawned:
- [ ] User Journey: [feature] → [output file] (Level 3-4 required)
- [ ] Architecture: [component] → [output file]
- [ ] UI/UX: [component] → [output file]
- [ ] Algorithm: [component] → [output file]

Validation:
- [ ] All output files exist (with <slug> prefix)
- [ ] All decisions documented
- [ ] User journey defines clear entry → success path
- [ ] tasks/<slug>.md Creative Phases marked complete
- [ ] Creative docs + task file committed and pushed on feature/<slug>

Status: CREATIVE_COMPLETE

Next likely: /sparkle:build <slug>
```

The final display always ends with the `Next likely: /sparkle:build <slug>` breadcrumb.

---

## Troubleshooting

**Sub-agent didn't create output file:**
- Check if the agent completed successfully
- Manually create the file with the agent's decision if output was in response

**Sub-agent created incomplete document:**
- Resume the agent with its ID and ask it to complete the missing sections

**Need to revise a decision:**
- Spawn a new sub-agent with updated context
- Or edit the creative document directly (in the feature-branch checkout, then commit on feature/<slug>)