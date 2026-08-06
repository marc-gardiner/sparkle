### Step 6: Execute Test Batches (With Parallelization Logic)

**IMPORTANT**: Before spawning agents, analyze batches to detect which can run in parallel.

#### Step 6.1: Analyze Batch Overlap

For each batch pair, check if they share source files:

```
Parallelization Analysis:
1. Create a map of batch ID → source files list
2. For each batch pair (A, B):
   - Check if any source file in A appears in B
   - If NO overlap → Mark as "can parallelize"
   - If overlap exists → Mark as "must run sequentially"
3. Group batches into parallel execution groups

Example:
Batch 1: Sources [user-service.ts, user-model.ts]
Batch 2: Sources [auth-service.ts, auth-model.ts]
Batch 3: Sources [user-resolver.ts, user-service.ts]  # Overlaps with Batch 1!

Execution Plan:
- Group 1 (parallel): [Batch 1, Batch 2] → No overlap, run simultaneously
- Group 2 (sequential): [Batch 3] → Wait for Batch 1 to complete first
```

**Algorithm:**
```
parallelGroups = []
remainingBatches = [all batches]

WHILE remainingBatches not empty:
    parallelGroup = []
    usedSourceFiles = Set()

    FOR batch in remainingBatches:
        IF batch.sourceFiles has NO intersection with usedSourceFiles:
            parallelGroup.add(batch)
            usedSourceFiles.union(batch.sourceFiles)
            remainingBatches.remove(batch)

    parallelGroups.append(parallelGroup)

# Result: List of groups, each group runs in parallel, groups run sequentially
```

#### Step 6.2: Execute Parallel Groups

For EACH parallel group (sequentially), spawn Batch Test Agents IN PARALLEL within the group.

**ORCHESTRATOR ACTION - Update `tasks/<slug>.md` Execution State BEFORE starting batches:**
```markdown
### Current Build Step
**Step**: Step 6 - Execute Test Batches
**Status**: RUNNING
**Started**: [timestamp]

### Parallelization Analysis
**Total Batches**: [N]
**Parallel Groups**: [M]
- Group 1: [Batch A, Batch B] (parallel)
- Group 2: [Batch C] (sequential after Group 1)

### Test Batch Execution
**Total**: [N]
**Completed**: 0
**Running**: [List of batch names being launched]
```

**For each parallel group (execute groups sequentially):**

1. **Log the group being executed:**
   ```
   Executing Parallel Group [N]:
   - Batches: [List of batch names]
   - Source files: [Combined list, should have no overlaps within group]
   - Running in parallel: YES
   ```

2. **Spawn ALL batches in the group foreground-concurrent** — a SINGLE assistant
   message with multiple Task calls, **each `run_in_background: false`**
   (`${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
   ```
   # In a SINGLE assistant message, call Task tool MULTIPLE times:

   Task tool call 1:
   - subagent_type: "sparkle:build-batch-test-agent"
   - model: "sonnet"  # batch agent self-escalates to Opus on hard failures (P2-1)
   - run_in_background: false   # blocks; all results return this same turn
   - description: "Test batch: [component name A]"
   - prompt: [See Batch Test Agent Prompt below for Batch A]

   Task tool call 2:
   - subagent_type: "sparkle:build-batch-test-agent"
   - model: "sonnet"
   - run_in_background: false
   - description: "Test batch: [component name B]"
   - prompt: [See Batch Test Agent Prompt below for Batch B]

   ... (all batches in the parallel group)
   ```

3. **CRITICAL**: All Task calls for a group go in ONE assistant message, each with
   `run_in_background: false`. The harness runs them concurrently and returns **all**
   their Return Contracts in that same turn (a true barrier). Do NOT background them
   and rejoin later, and do NOT poll their output files — either reintroduces the
   silent deadlock (a backgrounded child notifies the top-active leaf, not you).

4. **All batches in the group return together** in that turn — read each Return
   Contract directly, then proceed to the next group. (There is no separate "wait";
   the concurrent foreground calls already blocked until all completed.)

**IMPORTANT - One Batch Agent per batch (flattened, P0-2):**

Each batch is handled by ONE `build-batch-test-agent` that runs AND fixes in a
single warm context — no separate coordinator, runner, or fixer sub-agents are
spawned (the former 3-deep tree is gone). The agent:

```
Batch Test Agent (Sonnet → self-escalates to Opus on hard failures)
    ├── Runs affected tests (P0-1), tees FULL output to memory-bank/.test-logs/
    ├── Fixes failures in its own context (it already holds the batch's files)
    ├── Masks raw output between iterations (P1-4); keeps reasoning + fix summaries
    ├── Pre-generation model routing on observable difficulty (P2-1)
    └── Repeats until success or max iterations (5), then escalates to human
```

**Model Selection:**
- **Batch Test Agent**: Sonnet, self-escalating to Opus on hard failures per
  pre-generation routing (`${CLAUDE_PLUGIN_ROOT}/context/model-selection-strategy.md`).

**Batch Test Agent Prompt Template** — ordered stable-prefix-first, variable-last
per `${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`:
```
# VARIABLE TASK CONTEXT (the agent's methodology is its system prompt — do NOT restate it)

## Startup reads (batch — per ${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md)
Your methodology is your **system prompt** (dispatched as `sparkle:build-batch-test-agent`) —
already loaded; do NOT read it from disk. Your FIRST action: read these two files TOGETHER
in ONE message (parallel calls), not one-per-turn (Rule 1):
- `${CLAUDE_PLUGIN_ROOT}/context/process-management.md`
- `${CLAUDE_PLUGIN_ROOT}/context/affected-test-selection.md`

# VARIABLE SUFFIX (always LAST)
## Your Batch
- Batch ID: [BATCH_ID]
- Component: [COMPONENT_NAME]
- Test Files: [LIST_OF_TEST_FILES]
- Source Files (you may modify): [LIST_OF_SOURCE_FILES]
- Expected Tests: [COUNT]
- Test Command: [TEST_COMMAND]

## Working Directory (minimal discovery projection)
All work in [WORKTREE_PATH]; use `git -C [WORKTREE_PATH]` / tool flags, never `cd ... &&`.
Active branch: [BRANCH]
```

**Parallel Execution Rules:**
- Batches with NO overlapping source files → Run in parallel (same parallel group)
- Batches with shared source files → Run sequentially (different parallel groups)
- When in doubt → Run sequentially (safer approach)

**After each parallel group returns, update `tasks/<slug>.md` Execution State**
(the group's Task calls all returned together — record their results, no agent IDs):
```
Test Batches:
  Total: [N]
  Parallel Group [M]:
    - Batch A: [result]
    - Batch B: [result]
  Completed: [running count]
```

**Also record each completion in the `tasks/<slug>.md` Test Batch Execution section** (there is no separate progress log in v2 — the task file is the execution record):
```
##### Batch [N]: [Component Name]
- Status: COMPLETE
- Tests: [count] passed
- Iterations: [count]
- Fixes: [count]
- Files modified: [list]
```

**All groups have returned once the last concurrent message completes** — there is
nothing to wait on out-of-band.

**ORCHESTRATOR ACTION - Update `tasks/<slug>.md` Execution State AFTER all batches complete:**
```markdown
### Current Build Step
**Step**: Step 6 - Execute Test Batches
**Status**: COMPLETE
**Completed**: [timestamp]
**Output**: All [N] batches complete, [N] tests passing

### Test Batch Results
- Batch 1 ([name]): [N]/[N] passing
- Batch 2 ([name]): [N]/[N] passing
- ...
**Total**: [N]/[N] tests passing

### Completed Steps
- ... (previous steps)
- Step 6 Execute Test Batches: COMPLETE ([timestamp]) - [N] batches, [N] tests passing
```