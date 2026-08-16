---
description: Analyze completed task implementation and capture learnings
argument-hint: <slug> [--offline]
---

# REFLECT Command - Task Reflection

Creates a comprehensive reflection document analyzing the completed task implementation and Claude Code ecosystem effectiveness. Run this command after all `/sparkle:build` phases are complete.

## Entry

**Run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`**, then
enter `learn.reflect`. Deltas for this command:

- `entry.slug-check` requires a slug: `Usage: /sparkle:reflect <slug>`. The
  branch is `feature/<slug>`, or `task/<slug>` for a Level 1 task.
- `entry.sync-check` is live — reflection resumes an existing branch.
- `entry.phase-gate` executes the **Phase Gate: /sparkle:reflect** section of
  `phase-gates.md`, plus any Reference Integrity Checks that apply to the task
  file (creative-phase references marked complete, for instance).
- `--offline` skips `entry.discovery-check`'s fetch with a
  `WARNING: cached refs only` banner.

---

## Architecture Overview

```
/sparkle:reflect <slug> (Orchestrator)
    │
    ├─── Entry lane (context-line.md → discovery → clean tree → slug →
    │    sync → branch → phase gate → rules index)   [entry-lane.md]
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
    │    └── Create reflection document (incl. Extractable Learnings and
    │        Technical Debt & Future Work — both promoted at /sparkle:archive)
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
5. **NO RULE MUTATION** - Do NOT touch `.sparkle/agent-rules/_learned/` — learnings stay in the reflection document's Extractable Learnings section; rule extraction/consolidation happens at `/sparkle:archive` (spec §2)
6. **NO ROADMAP MUTATION** - Do NOT touch `.sparkle/roadmap/` — structural observations stay in the reflection document's Technical Debt & Future Work section; promotion to `roadmap/` happens at `/sparkle:archive` Step 4C.6. Reflection writes nothing outside its own document.

## Memory Integration

**Reads (via `git show`, invariant 6 — never from a working tree other than files this command writes):**
- `git show feature/<slug>:.sparkle/tasks/<slug>.md` - Task details, implementation roadmap, complexity level, git workspace info (post-rebase tip)
- `git show feature/<slug>:.sparkle/creative/<slug>-*.md` - Design decisions (Level 3-4; list via `git ls-tree feature/<slug> .sparkle/creative/`)
- `git log <pr_target>..feature/<slug>` - Phase completion timeline, commit history (the feature base ref is `pr_target` — branch-routing.md § Base Ref by Bucket; collapsed, == `<metadata_branch>..feature/<slug>`; git history is the v2 timeline source — there is no narrative progress log)
- `.untracked/agent-logs/claude/by-task/<slug>/` - Task-specific session logs for metrics (local logs, not memory; if available)

**Creates (in the active feature-branch checkout):**
- `.sparkle/reflection/<slug>-reflection.md`

**Updates (in the active feature-branch checkout):**
- `.sparkle/tasks/<slug>.md` - the `learn.reflect` ledger entry, closed

**Branch routing (R5)**: All writes ride the active `feature/<slug>` branch — no PR yet (see `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`). The PR to `pr_target` is opened or extended at `/sparkle:archive`.

**Removed in v2** (spec §2): the v1 registry and narrative log files no longer exist — git history + `_learned/*.md` frontmatter replace them. **Position** lives in the task file's `## Workflow Provenance` ledger; the header `**Status**` field is only the coarse `INITIALIZED` → `COMPLETE` marker `/sparkle:archive` flips, and is advisory.

---

## Orchestration Workflow

### Step 1: Verify Prerequisites

From the task state read at `entry.branch-check`, verify:

1. **Check Implementation Roadmap**
   - All implementation phases must be marked `[x]` complete
   - If any phases are `[ ]` incomplete, display error and STOP

2. **Check the ledger**
   - The item should sit at `prove.uat-fork` or `prove.uat-gate`, handing to
     `learn.reflect`. `entry.phase-gate` has already checked this; the point here
     is to notice a re-run — if `learn.reflect` is already closed, warn and ask
     the human to confirm before entering it again.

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

Open `learn.reflect` on the ledger — `--can-enter`, then append the entry with
`entered` set. It stays open for the rest of this command.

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

---

### Step 3: Spawn Reflection Agent

**Purpose**: Analyze the entire task implementation and create reflection document.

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
[PASTE from git show <task_branch>:.sparkle/tasks/<slug>.md]:
- Full task description
- All implementation phases
- Success criteria
- Complexity level

## Implementation Artifacts
[PASTE from the task file's phase completion summaries, plus
the commit history: git log --oneline <pr_target>..<task_branch>  (the feature base ref; collapsed, == <metadata_branch>)]:
- All phase completion summaries
- Test results
- Issues encountered and resolved

## Creative Decisions (if Level 3-4)
[LIST all .sparkle/creative/<slug>-*.md files via git ls-tree <task_branch> .sparkle/creative/]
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
- Memory organization
- Suggested improvements to the Claude Code system itself

## Output Requirements
1. Create reflection document: `.sparkle/reflection/<slug>-reflection.md`
   (write it in the active feature-branch checkout: [worktree_path])
2. Follow the reflection template structure from your methodology
3. Provide specific, actionable insights for both dimensions
4. Include build session metrics if available
5. Include the Extractable Learnings section per your methodology — these
   learnings stay in the reflection document; /sparkle:archive consolidates
   them into .sparkle/agent-rules/_learned/ later. Do NOT modify
   _learned/ files yourself.
6. Include the Technical Debt & Future Work section per your methodology, with
   every item naming a future cost rather than a code smell — /sparkle:archive
   promotes these to .sparkle/roadmap/ as status: proposed, and drops any item
   that names no cost. Do NOT write to roadmap/ yourself.

Begin reflection now.
```

**The dispatch blocks and returns the agent's result** — consume it directly (no
polling, no notification wait, no agent ID to record).

The reflection document existing is the record that the agent completed.
Phase-completion narrative lives in git history — there is no separate progress
log to update, and nothing to write down about the dispatch.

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
   git add .sparkle/reflection/<slug>-reflection.md
   git add .sparkle/tasks/<slug>.md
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
   Reflection: .sparkle/reflection/<slug>-reflection.md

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

**Update `tasks/<slug>.md` header:**
```markdown
**Reflection**: .sparkle/reflection/<slug>-reflection.md
```

**Close `learn.reflect` on the ledger**: set `completed` and
`next: learn.rules-extract`.

(Commit and push the header and ledger update with the same commit, or amend
before pushing.)

---

### Step 5: Report Completion

`learn.reflect` was closed with `next: learn.rules-extract` in Step 4. Nothing
further needs recording.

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
║   .sparkle/reflection/<slug>-reflection.md                      ║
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
║   .sparkle/reflection/<slug>-reflection.md                      ║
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
Reflection document saved: .sparkle/reflection/<slug>-reflection.md

Manual commit:
  cd [worktree_path]
  git add .sparkle/reflection/
  git commit -m "<slug>: Add task reflection"
```

---

## Usage

```
/sparkle:reflect <slug>
```

This will:
1. Run discovery, halt on uncommitted memory edits, and resolve the task slug
2. Run the entry lane (entry-lane.md) — sync, phase gate, and resumption included
3. Verify all implementation phases are complete
4. Load complexity-specific reflection rules
5. Spawn Reflection Agent to create reflection document
6. Commit reflection to the active feature branch (if repository)
7. Close learn.reflect on the ledger
8. Suggest /sparkle:archive <slug>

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
- [x] Technical Debt & Future Work captured, each item naming a future cost
      (promoted to roadmap/ as status: proposed at /sparkle:archive — not here;
       an item naming only a code smell is dropped there, so write the cost)

Documentation:
- [x] Reflection document: .sparkle/reflection/<slug>-reflection.md

Git Operations (if repository):
- [x] Reflection committed to the active feature branch
- [x] Branch pushed to remote

Memory:
- [x] tasks/<slug>.md carries the reflection link
- [x] learn.reflect closed → learn.rules-extract

Next likely: /sparkle:archive <slug>
```

---

## Next Steps

After reflection completes:
- Proceed to `/sparkle:archive <slug>` to consolidate learnings and open or extend the PR to `pr_target`
- For Level 4: `/sparkle:archive` is mandatory
- For Level 1-3: `/sparkle:archive` is optional but recommended