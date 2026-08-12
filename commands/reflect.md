---
description: Analyze completed task implementation and capture learnings
argument-hint: <slug> [--offline]
---

# REFLECT Command - Task Reflection

Creates a comprehensive reflection document analyzing the completed task implementation and Claude Code ecosystem effectiveness. Run this command after all `/sparkle:build` phases are complete.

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

Run the discovery sequence per `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` (synchronous fetch). Hold the result for this command; pass it to sub-agents. `--offline` skips fetch with a `WARNING: cached refs only` banner.

**Clean-tree gate (invariant 7)**: After discovery, if `git status --porcelain -- memory-bank/` is non-empty in the current checkout or any worktree: HALT — `Uncommitted memory-bank changes: <files>. Commit or stash before proceeding.`

---

## Architecture Overview

```
/sparkle:reflect <slug> (Orchestrator)
    │
    ├─── Step 0: Resolve Task Reference (REQUIRED)
    │    └── Resolve <slug> argument
    │    └── Verify feature/<slug> branch tip carries memory-bank/tasks/<slug>.md
    │
    ├─── Step 0.1: Sync-Before-Resume
    │    └── Auto-rebase feature branch if behind origin/<pr_target>
    │        (the feature base ref — collapsed, == origin/<metadata_branch>)
    │    └── Re-read task state from the post-rebase branch tip
    │
    ├─── Step 0.2: Check for Interrupted Reflection (RESUMPTION LOGIC)
    │    └── Check tasks/<slug>.md Execution State for running reflection
    │    └── Resume from last incomplete step if interrupted
    │
    ├─── Step 0.3: Phase Gate (MANDATORY)
    │
    ├─── Step 1: Verify Prerequisites (Orchestrator)
    │    └── Check all implementation phases complete
    │    └── Verify task status in tasks/<slug>.md
    │
    ├─── Step 2: Load Complexity-Specific Context (Orchestrator)
    │    └── Read level-specific reflection rules
    │
    ├─── Step 3: Reflection Agent
    │    └── Analyze implementation quality
    │    └── Evaluate Claude Code ecosystem
    │    └── Create reflection document (incl. Extractable Learnings section)
    │
    ├─── Step 4: Git Commit (Orchestrator)
    │    └── Commit reflection document to the active feature branch
    │    └── Update task file status
    │
    └─── Step 5: Report Completion (Orchestrator)
         └── Display summary
         └── Next likely: /sparkle:archive <slug>
```

## Critical Rules

**MANDATORY BEHAVIORS:**
1. **PREREQUISITES** - All implementation phases must be complete before reflection
2. **DUAL EVALUATION** - Must evaluate both task quality AND Claude Code ecosystem
3. **DOCUMENTATION** - Reflection document must be created
4. **NO IMPLEMENTATION** - Do NOT implement ecosystem improvement suggestions
5. **NO RULE MUTATION** - Do NOT touch `memory-bank/agent-rules/_learned/` — learnings stay in the reflection document's Extractable Learnings section; rule extraction/consolidation happens at `/sparkle:archive` (spec §2)

## Sparkle State Integration

**Reads (via `git show`, invariant 6 — never from a working tree other than files this command writes):**
- `git show feature/<slug>:memory-bank/tasks/<slug>.md` - Task details, implementation roadmap, complexity level, git workspace info (post-rebase tip)
- `git show feature/<slug>:memory-bank/creative/<slug>-*.md` - Design decisions (Level 3-4; list via `git ls-tree feature/<slug> memory-bank/creative/`)
- `git log <pr_target>..feature/<slug>` - Phase completion timeline, commit history (the feature base ref is `pr_target` — branch-routing.md § Base Ref by Bucket; collapsed, == `<metadata_branch>..feature/<slug>`; git history is the v2 timeline source — there is no narrative progress log)
- `.untracked/agent-logs/claude/by-task/<slug>/` - Task-specific session logs for metrics (local logs, not memory-bank; if available)

**Creates (in the active feature-branch checkout):**
- `memory-bank/reflection/<slug>-reflection.md`

**Updates (in the active feature-branch checkout):**
- `memory-bank/tasks/<slug>.md` - Status to REFLECTION_COMPLETE, Execution State

**Branch routing (R5)**: All writes ride the active `feature/<slug>` branch — no PR yet (see `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`). The PR to `pr_target` is opened or extended at `/sparkle:archive`.

**Removed in v2** (spec §2): the v1 registry and narrative log files no longer exist — git history + `_learned/*.md` frontmatter replace them. Task status lives only in the task file's frontmatter/fields.

---

## Orchestration Workflow

### Step 0: Resolve Task Reference (REQUIRED)

**Arguments provided**: `$ARGUMENTS`

```
IF $ARGUMENTS is empty:
    STOP with: "Usage: /sparkle:reflect <slug>

    Example: /sparkle:reflect fix-auth-null-pointer

    In-flight tasks: see the discovery index above, or
    git ls-tree <metadata_branch> memory-bank/tasks/"

ELSE:
    SET slug = first word of $ARGUMENTS
    SET task_file = "memory-bank/tasks/<slug>.md"
    SET task_branch = the in-flight branch for <slug> from discovery
        (the active feature/<slug> branch; task/<slug> for Level 1 tasks)
    VERIFY the task file exists on the branch tip:
        git show <task_branch>:memory-bank/tasks/<slug>.md
        IF missing: STOP with "Task file not found on <task_branch>: [task_file].
        Create the task first with /sparkle:plan or /sparkle:task."
```

---

### Step 0.1: Sync-Before-Resume

Per `${CLAUDE_PLUGIN_ROOT}/context/discovery.md` (Sync-Before-Resume):

```
1. Compare HEAD of <task_branch> to origin/<pr_target>
   (the feature base ref — branch-routing.md § Base Ref by Bucket; collapsed, == origin/<metadata_branch>)
2. If behind:
     - memory-bank/ has no conflicts → auto-rebase the feature branch, log it, continue
     - memory-bank/ has conflicts → HALT with rebase instructions
3. Re-read task state from the branch tip (post-rebase):
   git show <task_branch>:memory-bank/tasks/<slug>.md
```

Auto-rebase is local to the feature branch — it never writes to a protected branch.

---

### Step 0.2: Check for Interrupted Reflection (RESUMPTION LOGIC)

**FIRST ACTION**: Before starting any work, check if there's an interrupted reflection to resume.

**Read**: the Execution State section from `git show <task_branch>:memory-bank/tasks/<slug>.md` (post-rebase tip from Step 0.1)

**Check the following:**
1. **Build Status** in task file Execution State: Is it "RUNNING"?
2. **Can Resume**: Is this flag set to "YES"?
3. **Current Phase**: Is it showing REFLECT?
4. **Current Step**: What was the last step being worked on?

**Resumption Decision Tree:**

```
IF tasks/<slug>.md Execution State shows "Build Status: RUNNING" AND "Current Phase: REFLECT":
    ├─> READ the task file completely (from the branch tip)
    ├─> IDENTIFY last completed step from Execution State
    ├─> UPDATE task file Execution State with "RESUMING" note
    ├─> RE-DISPATCH the first incomplete step from clean state
    └─> CONTINUE workflow from that step
    # Dispatch is synchronous (context/subagent-dispatch.md): no Reflection Agent is
    # left "RUNNING" across a resume — the crash killed it. Do NOT hold an agent ID or
    # TaskOutput-poll; re-dispatch the step.
ELSE IF no RUNNING reflect state in task file:
    ├─> This is a NEW reflection
    ├─> INITIALIZE task file Execution State
    └─> PROCEED to Step 1
```

**If Resuming:**
- Log: "🔄 RESUMING INTERRUPTED REFLECTION"
- Log: "Last completed step: [step name from Execution State]"
- Log: "Resuming from: [next step name]"
- Update task file Execution State to show resumption in progress

**If Starting New:**
- Log: "▶️  STARTING REFLECTION"
- Initialize task file Execution State section
- Proceed to Step 1

Note: the task file is a file this command writes — edit it in the active feature-branch checkout (worktree), where Step 0.1 left HEAD at the post-rebase tip.

---

### Step 0.3: Phase Gate (MANDATORY)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/phase-gates.md` — execute the **Phase Gate: /sparkle:reflect** section.

This is a **hard block**. If any check fails, STOP and display the error. Do not proceed.

Also execute any **Reference Integrity Checks** that apply when reading the task file (e.g., creative phase references marked complete).

---

### Step 1: Verify Prerequisites

From the task state read in Step 0.1 (`git show <task_branch>:memory-bank/tasks/<slug>.md`), verify:

1. **Check Implementation Roadmap**
   - All implementation phases must be marked `[x]` complete
   - If any phases are `[ ]` incomplete, display error and STOP

2. **Check Task Status**
   - Status should be "IN PROGRESS" or "BUILD_COMPLETE"
   - If already "REFLECTION_COMPLETE", warn and ask to confirm re-run

**If Prerequisites NOT Met:**
```
❌ ERROR: Cannot run reflection yet

Implementation Roadmap Status:
- Phase 1: [status]
- Phase 2: [status]
- ...

Incomplete Phases: [list]

Resolution: Run /sparkle:build <slug> to complete remaining implementation phases.
```
**STOP** - Do not proceed.

**If Prerequisites Met:**

Update `tasks/<slug>.md` Execution State (in the feature-branch checkout):
```markdown
**Build Status**: RUNNING
**Current Phase**: REFLECT
**Current Step**: Step 1 - Verify Prerequisites - COMPLETE
**Step Started**: [timestamp]
**Can Resume**: YES
```

Log: "✅ Prerequisites verified - all [N] implementation phases complete"

---

### Step 2: Load Complexity-Specific Context

Based on complexity level from `tasks/<slug>.md`, load the appropriate reflection rules:

| Level | Context File |
|-------|-------------|
| Level 1 | `${CLAUDE_PLUGIN_ROOT}/context/levels/level1-reflection.md` |
| Level 2 | `${CLAUDE_PLUGIN_ROOT}/context/levels/level2-reflection.md` |
| Level 3 | `${CLAUDE_PLUGIN_ROOT}/context/levels/level3-reflection.md` |
| Level 4 | `${CLAUDE_PLUGIN_ROOT}/context/levels/level4-reflection.md` |

**Update `tasks/<slug>.md` Execution State:**
```markdown
**Current Step**: Step 2 - Load Complexity Context - COMPLETE
```

---

### Step 3: Spawn Reflection Agent

**Purpose**: Analyze the entire task implementation and create reflection document.

**Before spawning, update `tasks/<slug>.md` Execution State:**
```markdown
**Current Step**: Step 3 - Spawn Reflection Agent - RUNNING
**Step Started**: [timestamp]
```

**Task tool call** (synchronous — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
```
- subagent_type: "sparkle:reflection-agent"  # methodology = system prompt (cached)
- model: "sonnet"
- run_in_background: false      # blocks; the reflection result returns as the tool result — consume it directly
- description: "Reflect on task <slug>"
- prompt: [See Reflection Agent Prompt below — variable task context only]
```

**Reflection Agent Prompt Template:**
```
You are a Reflection Agent analyzing a completed task implementation.

## Your Task
Reflect on the ENTIRE implementation for: [SLUG] - [TASK_NAME]

## Task Context
[PASTE from git show <task_branch>:memory-bank/tasks/<slug>.md]:
- Full task description
- All implementation phases
- Success criteria
- Complexity level

## Implementation Artifacts
[PASTE from the task file's phase completion summaries / Execution State, plus
the commit history: git log --oneline <pr_target>..<task_branch>  (the feature base ref; collapsed, == <metadata_branch>)]:
- All phase completion summaries
- Test results
- Issues encountered and resolved

## Creative Decisions (if Level 3-4)
[LIST all memory-bank/creative/<slug>-*.md files via git ls-tree <task_branch> memory-bank/creative/]
- Read each creative decision document via git show <task_branch>:<path>

## Build Session Analysis (if available)
Analyze task-specific agent logs using this priority:

1. **Primary**: Check .untracked/agent-logs/claude/by-task/<slug>/ directory
   - If this directory exists and contains files, use ONLY these logs
   - Each file is a session log for this task (plan, creative, build, or sub-agent session)

2. **Fallback**: If by-task directory is missing or empty, scan .untracked/agent-logs/claude/ date directories (and, on pre-2026-08-08 projects, .agent-logs/claude/ at the repo root instead)
   - Filter logs by task date range (from task file timestamps)
   - Search log content for the task slug to confirm relevance
   - Warn: "Note: by-task log index not available. Run /sparkle:init to upgrade session logging."

Extract metrics from whichever source is used:
  - Total tool calls by type
  - Sub-agent invocations and outcomes
  - Errors encountered and recovery actions
  - Build session counts

Generate build session summary if logs exist.

## Startup Reads (batch — one parallel turn)
Your methodology is your **system prompt** (dispatched as `sparkle:reflection-agent`) —
already loaded; do NOT read it from disk. Batch any independent reads — the
creative/design docs, build-session logs, and task file — into ONE parallel turn
(per `${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md` Rule 1), never one-per-turn.

## Two-Dimensional Evaluation

Your reflection must evaluate BOTH dimensions:

### Dimension 1: Task Implementation Quality
- Were all requirements met?
- Were success criteria achieved?
- Code quality and maintainability
- Test coverage and reliability
- Technical decisions and trade-offs

### Dimension 2: Claude Code Ecosystem Effectiveness
- Command workflow efficiency
- Context file usefulness
- Sub-agent performance
- Tool effectiveness
- Sparkle State organization
- Suggested improvements to the Claude Code system itself

## Output Requirements
1. Create reflection document: `memory-bank/reflection/<slug>-reflection.md`
   (write it in the active feature-branch checkout: [worktree_path])
2. Follow the reflection template structure from your methodology
3. Provide specific, actionable insights for both dimensions
4. Include build session metrics if available
5. Include the Extractable Learnings section per your methodology — these
   learnings stay in the reflection document; /sparkle:archive consolidates
   them into memory-bank/agent-rules/_learned/ later. Do NOT modify
   _learned/ files yourself.

Begin reflection now.
```

**The dispatch blocks and returns the agent's result** — consume it directly (no
polling, no notification wait, no agent ID to record).

**After completion, update `tasks/<slug>.md` Completed Steps:**
```markdown
### Completed Steps
- Reflection Agent: COMPLETE ([timestamp]) - Output: memory-bank/reflection/<slug>-reflection.md
```

(Phase-completion narrative lives in git history — there is no separate progress log to update.)

---

### Step 4: Git Commit

**Purpose**: Commit the reflection document to the active feature branch. Per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`, reflect rides the active `feature/<slug>` branch — no PR yet; `/sparkle:archive` opens or extends the PR to `pr_target`.

Read the task file header for **Worktree** path and **Branch** info.

**If NOT a git repository:**
- Skip commit creation
- Log: "ℹ️  Not a git repository - skipping commit creation"
- Proceed to Step 5

**If git repository:**

1. **Navigate to worktree:**
   ```bash
   cd [worktree_path]
   ```

2. **Stage reflection and task file updates:**
   ```bash
   git add memory-bank/reflection/<slug>-reflection.md
   git add memory-bank/tasks/<slug>.md
   ```

3. **Read the reflection document** and extract key insights for commit message.

4. **Create commit using heredoc:**
   ```bash
   git commit -m "$(cat <<'EOF'
   <slug>: Add task reflection

   ## Summary
   - [Key insight 1 from reflection]
   - [Key insight 2 from reflection]
   - [Key insight 3 from reflection]

   ## Evaluation
   - Task Quality: [rating from reflection]
   - Ecosystem Effectiveness: [rating from reflection]

   ## Documentation
   Reflection: memory-bank/reflection/<slug>-reflection.md

   Co-Authored-By: Claude <executing model name> <noreply@anthropic.com>
   EOF
   )"
   ```
   Fill `<executing model name>` with whichever model is actually running this
   session (e.g. `Claude Sonnet 5`) — never hardcode a specific model name here,
   since this template outlives any one model generation.

5. **Push to remote:**
   ```bash
   git push origin [current_branch]
   ```

6. **Capture commit SHA:**
   ```bash
   git rev-parse --short HEAD
   ```

**Update `tasks/<slug>.md` header (status lives only here — there is no registry file):**
```markdown
**Status**: REFLECTION_COMPLETE
**Reflection**: memory-bank/reflection/<slug>-reflection.md
```

**Update `tasks/<slug>.md` Execution State:**
```markdown
**Current Step**: Step 4 - Git Commit - COMPLETE
**Latest Commit**: [short_sha]
```

(Commit and push the header/Execution State update with the same commit, or amend before pushing.)

---

### Step 5: Report Completion

**Update `tasks/<slug>.md` Execution State:**
```markdown
**Build Status**: IDLE
**Current Phase**: REFLECT → ARCHIVE
**Can Resume**: NO
```

**Output:**

**If git repository:**
```
╔═══════════════════════════════════════════════════════════════════╗
║                    REFLECTION COMPLETE                             ║
╠═══════════════════════════════════════════════════════════════════╣
║ Task: <slug>                                                       ║
║ Complexity: Level [N]                                              ║
║                                                                    ║
║ Reflection Document:                                               ║
║   memory-bank/reflection/<slug>-reflection.md                      ║
║                                                                    ║
║ Evaluation Summary:                                                ║
║   Task Quality: [rating]                                           ║
║   Ecosystem Effectiveness: [rating]                                ║
║                                                                    ║
║ Git Status:                                                        ║
║   Branch: [current_branch]                                         ║
║   Commit: [short_sha]                                              ║
║                                                                    ║
║ /sparkle:archive consolidates learnings and opens the PR to        ║
║ [pr_target]                                                        ║
╚═══════════════════════════════════════════════════════════════════╝

Next likely: /sparkle:archive <slug>
```

**If NOT git repository:**
```
╔═══════════════════════════════════════════════════════════════════╗
║                    REFLECTION COMPLETE                             ║
╠═══════════════════════════════════════════════════════════════════╣
║ Task: <slug>                                                       ║
║ Complexity: Level [N]                                              ║
║                                                                    ║
║ Reflection Document:                                               ║
║   memory-bank/reflection/<slug>-reflection.md                      ║
║                                                                    ║
║ Evaluation Summary:                                                ║
║   Task Quality: [rating]                                           ║
║   Ecosystem Effectiveness: [rating]                                ║
╚═══════════════════════════════════════════════════════════════════╝

Next likely: /sparkle:archive <slug>
```

**STOP HERE** - Do not proceed to /sparkle:archive automatically.

---

## Error Handling

### Prerequisites Not Met
If implementation phases are incomplete:
```
❌ ERROR: Cannot run reflection yet

Implementation Roadmap Status:
[List all phases with status]

Resolution: Run /sparkle:build to complete remaining phases, then run /sparkle:reflect.
```
**STOP** - Do not proceed.

### Reflection Agent Fails
If the Reflection Agent encounters errors:
```
⚠️ REFLECTION AGENT ERROR

Error: [error message]

Resolution options:
1. Re-run /sparkle:reflect to retry
2. Manually create reflection document using template from:
   ${CLAUDE_PLUGIN_ROOT}/agents/reflection-agent.md
```

### Git Commit Fails
If commit cannot be created:
```
⚠️ WARNING: Could not create git commit

Reason: [error message]
Reflection document saved: memory-bank/reflection/<slug>-reflection.md

Manual commit:
  cd [worktree_path]
  git add memory-bank/reflection/
  git commit -m "<slug>: Add task reflection"
```

---

## Usage

```
/sparkle:reflect <slug>
```

This will:
1. Run discovery, halt on uncommitted memory-bank edits, and resolve the task slug
2. Sync-before-resume: auto-rebase the feature branch if behind origin/<pr_target> (collapsed, == origin/<metadata_branch>)
3. Check for interrupted reflection and resume if needed
4. Verify all implementation phases are complete
5. Load complexity-specific reflection rules
6. Spawn Reflection Agent to create reflection document
7. Commit reflection to the active feature branch (if repository)
8. Update the task file status to REFLECTION_COMPLETE
9. Suggest /sparkle:archive <slug>

---

## Reflection Completion Checklist

```
✓ REFLECTION COMPLETE

Sub-agents executed:
- [x] Reflection Agent: Created reflection document

Evaluation:
- [x] Task Implementation Quality: Assessed
- [x] Claude Code Ecosystem: Evaluated
- [x] Improvement Suggestions: Documented (NOT implemented)

Continuous Learning:
- [x] Extractable Learnings captured in the reflection document
      (consolidated into agent-rules/_learned/ at /sparkle:archive — not here)

Documentation:
- [x] Reflection document: memory-bank/reflection/<slug>-reflection.md

Git Operations (if repository):
- [x] Reflection committed to the active feature branch
- [x] Branch pushed to remote

Sparkle State:
- [x] tasks/<slug>.md status: REFLECTION_COMPLETE
- [x] tasks/<slug>.md Execution State: IDLE, ready for /sparkle:archive

Status: REFLECTION_COMPLETE
Next likely: /sparkle:archive <slug>
```

---

## Next Steps

After reflection completes:
- Proceed to `/sparkle:archive <slug>` to consolidate learnings and open or extend the PR to `pr_target`
- For Level 4: `/sparkle:archive` is mandatory
- For Level 1-3: `/sparkle:archive` is optional but recommended