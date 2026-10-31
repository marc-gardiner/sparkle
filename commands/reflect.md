---
description: Look back at finished work and record what the next task should do differently
argument-hint: <slug> [--offline]
---

# REFLECT Command - Task Reflection

Creates a comprehensive reflection document analyzing the completed task implementation and Claude Code ecosystem effectiveness. Run this command after all `/sparkle:build` phases are complete.

## Entry

**Run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`**, then
reflect. Deltas for this command:

- Slug resolution requires a slug: `Usage: /sparkle:reflect <slug>`. The
  branch is `feature/<slug>`, or `task/<slug>` for a fast task.
- The branch sync runs — reflection works on an existing branch.
- The phase gate executes the **Phase Gate: /sparkle:reflect** section of
  `phase-gates.md`, plus any Reference Integrity Checks that apply to the task
  file (creative-phase references marked complete, for instance —
  `${CLAUDE_PLUGIN_ROOT}/context/phase-gates/reference-integrity.md`).
- `--offline` skips discovery's fetch with a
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
    ├─── Step 2: Load Reflection Context (Orchestrator)
    │    └── Read context/stages/reflection.md
    │
    ├─── Step 3: Reflection Agent
    │    └── Analyze implementation quality
    │    └── Evaluate Claude Code ecosystem
    │    └── Create reflection document (incl. Extractable Learnings and
    │        Technical Debt & Future Work — both promoted at /sparkle:close)
    │
    ├─── Step 4: Git Commit (Orchestrator)
    │    └── Commit reflection document to the active feature branch
    │    └── Update task file status
    │
    └─── Step 5: Report Completion (Orchestrator)
         └── Display summary
         └── Next likely: /sparkle:close <slug>
```

## Critical Rules

**MANDATORY BEHAVIORS:**
1. **PREREQUISITES** - All implementation phases must be complete before reflection
2. **DUAL EVALUATION** - Must evaluate both task quality AND Claude Code ecosystem
3. **DOCUMENTATION** - Reflection document must be created
4. **NO IMPLEMENTATION** - Do NOT implement ecosystem improvement suggestions
5. **NO RULE MUTATION** - Do NOT touch `.sparkle/agent-rules/_learned/` — learnings stay in the reflection document's Extractable Learnings section; rule extraction/consolidation happens at `/sparkle:close` (spec §2)
6. **NO ROADMAP MUTATION** - Do NOT touch `.sparkle/roadmap/` — structural observations stay in the reflection document's Technical Debt & Future Work section; promotion to `roadmap/` happens at `/sparkle:close`'s close-out § Promote Structural Observations. Reflection writes nothing outside its own document.

## Sparkle Integration

**Reads (via `git show`, invariant 6 — never from a working tree other than files this command writes):**
- `git show feature/<slug>:.sparkle/tasks/<slug>.md` - Task details, implementation roadmap, route, git workspace info (post-rebase tip)
- `git show feature/<slug>:.sparkle/creative/<slug>-*.md` - Design decisions (when a design task fed this one; list via `git ls-tree feature/<slug> .sparkle/creative/`)
- `git log <pr_target>..feature/<slug>` - Phase completion timeline, commit history (the feature base ref is `pr_target` — branch-routing.md § Base Ref by Bucket; collapsed, == `<metadata_branch>..feature/<slug>`; git history is the v2 timeline source — there is no narrative progress log)
- `git show feature/<slug>:.sparkle/e2e/e2e-<slug>.md` - E2E report, if one exists (`git ls-tree feature/<slug> .sparkle/e2e/` first — a task whose verify was dropped with a reason has no report, so absence is not an error). The most grounded signal Sparkle produces — real Chromium, real DOM, real axe-core violations — and a source the reflection agent's Extractable Learnings can draw on (ROADMAP.md Phase 22; `context/verify/e2e.md` § Never touches)
- `.untracked/agent-logs/claude/by-task/<slug>/` - Task-specific session logs for metrics (local logs, not Sparkle files; if available)

**Creates (in the active feature-branch checkout):**
- `.sparkle/reflection/<slug>-reflection.md`

**Updates (in the active feature-branch checkout):**
- `.sparkle/tasks/<slug>.md` - the `**Reflection**:` header line

**Branch routing (R5)**: All writes ride the active `feature/<slug>` branch — no PR yet (see `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`). The PR to `pr_target` is opened or extended at `/sparkle:close`.

**Removed in v2** (spec §2): the v1 registry and narrative log files no longer exist — git history + `_learned/*.md` frontmatter replace them. Where a task stands is read from git by the plan view (`scripts/scout-ready.sh`); the header `**Status**` field is only the coarse `INITIALIZED` → `COMPLETE` marker `/sparkle:close` flips, and is advisory.

---

## Orchestration Workflow

### Step 1: Verify Prerequisites

From the task state read at the checkout, verify:

1. **Check Implementation Roadmap**
   - All implementation phases must be marked `[x]` complete
   - If any phases are `[ ]` incomplete, display error and STOP

2. **Check for an earlier reflection**
   - The phase gate has already checked that the build is finished; the point here
     is to notice a re-run — if `.sparkle/reflection/<slug>-reflection.md` already
     exists on the branch, warn and ask the human to confirm before writing it again.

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

Log: "✅ Prerequisites verified - all [N] implementation phases complete"

---

### Step 2: Load Reflection Context

Read `${CLAUDE_PLUGIN_ROOT}/context/stages/reflection.md` — the reflection steps and template,
the same for every task.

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
- Route, and Scout's est_context_tokens from the task's graph entry

## Implementation Artifacts
[PASTE from the task file's phase completion summaries, plus
the commit history: git log --oneline <pr_target>..<task_branch>  (the feature base ref; collapsed, == <metadata_branch>)]:
- All phase completion summaries
- Test results
- Issues encountered and resolved

## Creative Decisions (if any)
[LIST all .sparkle/creative/<slug>-*.md files via git ls-tree <task_branch> .sparkle/creative/]
- Read each creative decision document via git show <task_branch>:<path>

## E2E Report (if one exists)
[Check via git ls-tree <task_branch> .sparkle/e2e/ for e2e-<slug>.md; absence is
normal for a task whose verify was dropped with a reason. If present, PASTE from
git show <task_branch>:.sparkle/e2e/e2e-<slug>.md]:
- **Result**, the Required/Recommended/Optional counts, Sections Run
- Any finding worth surfacing as a candidate Extractable Learning — this is the
  most grounded signal Sparkle produces (real Chromium, real DOM, real
  axe-core violations); a well-evidenced, high-confidence finding is eligible
  source material the same as anything else in this prompt (ROADMAP.md Phase 22)

## Build Session Analysis (if available)
Analyze task-specific agent logs using this priority:

1. **Primary**: Check .untracked/agent-logs/claude/by-task/<slug>/ directory
   - If this directory exists and contains files, use ONLY these logs
   - Each file is a session log for this task (plan, creative, build, or subagent session)

2. **Fallback**: If by-task directory is missing or empty, scan .untracked/agent-logs/claude/ date directories (and, on pre-2026-08-08 projects, .agent-logs/claude/ at the repo root instead)
   - Filter logs by task date range (from task file timestamps)
   - Search log content for the task slug to confirm relevance
   - Warn: "Note: by-task log index not available. Run /sparkle:ignite to upgrade session logging."

Extract metrics from whichever source is used:
  - Total tool calls by type
  - Subagent invocations and outcomes
  - Errors encountered and recovery actions
  - Build session counts

Generate build session summary if logs exist.

## Startup Reads (batch — one parallel turn)
Your methodology is your **system prompt** (dispatched as `sparkle:reflection-agent`) —
already loaded; do NOT read it from disk. Batch any independent reads — the
creative/design docs, build-session logs, the E2E report (if any), and task file — into ONE parallel turn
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
- Subagent performance
- Tool effectiveness
- Sparkle file organization
- Suggested improvements to the Claude Code system itself

## Output Requirements
1. Create reflection document: `.sparkle/reflection/<slug>-reflection.md`
   (write it in the active feature-branch checkout: [worktree_path])
2. Follow the reflection template structure from your methodology
3. Provide specific, actionable insights for both dimensions
4. Include build session metrics if available
5. Include the Extractable Learnings section per your methodology — these
   learnings stay in the reflection document; /sparkle:close consolidates
   them into .sparkle/agent-rules/_learned/ later. Do NOT modify
   _learned/ files yourself.
6. Include the Technical Debt & Future Work section per your methodology, with
   every item naming a future cost rather than a code smell — /sparkle:close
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

**Purpose**: Commit the reflection document to the active feature branch. Per `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`, reflect rides the active `feature/<slug>` branch — no PR yet; `/sparkle:close` opens or extends the PR to `pr_target`.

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

(Commit and push the header update with the reflection, in the same commit, or amend
before pushing.)

---

### Step 5: Report Completion

Nothing further needs recording: the reflection document on the branch is the record.

**Output:**

**If git repository:**
```
REFLECTION COMPLETE

Task: <slug>
Route: [fast|full]

Reflection Document:
  .sparkle/reflection/<slug>-reflection.md

Evaluation Summary:
  Task Quality: [rating]
  Ecosystem Effectiveness: [rating]

Git Status:
  Branch: [current_branch]
  Commit: [short_sha]

/sparkle:close consolidates learnings and opens the PR to [pr_target]

Next likely: /sparkle:close <slug>
```

**If NOT git repository:**
```
REFLECTION COMPLETE

Task: <slug>
Route: [fast|full]

Reflection Document:
  .sparkle/reflection/<slug>-reflection.md

Evaluation Summary:
  Task Quality: [rating]
  Ecosystem Effectiveness: [rating]

Next likely: /sparkle:close <slug>
```

**STOP HERE** - Do not proceed to /sparkle:close automatically.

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
1. Run discovery, halt on uncommitted Sparkle edits, and resolve the task slug
2. Run the entry lane (entry-lane.md) — sync and phase gate included
3. Verify all implementation phases are complete
4. Load the reflection context
5. Spawn Reflection Agent to create reflection document
6. Commit reflection to the active feature branch (if repository)
7. Suggest /sparkle:close <slug>

---

## Reflection Completion Checklist

```
✓ REFLECTION COMPLETE

Subagents executed:
- [x] Reflection Agent: Created reflection document

Evaluation:
- [x] Task Implementation Quality: Assessed
- [x] Claude Code Ecosystem: Evaluated
- [x] Improvement Suggestions: Documented (NOT implemented)

Continuous Learning:
- [x] Extractable Learnings captured in the reflection document
      (consolidated into agent-rules/_learned/ at /sparkle:close — not here)
- [x] Technical Debt & Future Work captured, each item naming a future cost
      (promoted to roadmap/ as status: proposed at /sparkle:close — not here;
       an item naming only a code smell is dropped there, so write the cost)

Documentation:
- [x] Reflection document: .sparkle/reflection/<slug>-reflection.md

Git Operations (if repository):
- [x] Reflection committed to the active feature branch
- [x] Branch pushed to remote

Sparkle files:
- [x] tasks/<slug>.md carries the reflection link
- [x] Learnings left in the reflection for /sparkle:close to consolidate

Next likely: /sparkle:close <slug>
```

---

## Next Steps

After reflection completes:
- Proceed to `/sparkle:close <slug>` to consolidate learnings and open or extend the PR to `pr_target`
- `/sparkle:close` is required: its close-out document is what marks the task done in its feature's graph