### Step 6: Execute Test Batches (With Parallelization Logic)

The batch test loop: each batch runs, is checked, and on a failure is fixed and run
again — at most 3 fixes per batch, counted by `scripts/investigation-guard.sh` I9 from
the batch's iteration logs, then it escalates to a human.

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
   - model: <the task's model>     # from scripts/task-model.sh (the orchestrator's Step 2)
   - effort: <the task's effort>   # write both into each call; with no graph entry leave both out and the agent runs at its frontmatter
   - run_in_background: false   # blocks; all results return this same turn
   - description: "Test batch: [component name A]"
   - prompt: [See Batch Test Agent Prompt below for Batch A]

   Task tool call 2:
   - subagent_type: "sparkle:build-batch-test-agent"
   - model: <the task's model>
   - effort: <the task's effort>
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

5. **Gate the group on its investigation records before proceeding:**
   ```bash
   bash ${CLAUDE_PLUGIN_ROOT}/scripts/investigation-guard.sh \
     [WORKTREE_PATH]/.sparkle/.test-logs/batch-*-iter-*.md
   ```
   Exit 0 proceeds; exit 1 fails the group. **You run this, not the batch agent** — a
   gate the checked party runs on itself is not a gate, the same reason
   `scripts/commit-guard.sh` sits with you and not with the agent it checks. It is
   Tier 2: the agent generates the root cause, the script verifies one exists.

   **Read which check failed before deciding what to do — the two failure shapes get
   different responses:**
   - **I1–I7 (a missing or evasive field)** — the batch fixed something it never
     diagnosed. Re-dispatch that batch with the guard's output in the prompt, once,
     then escalate.
   - **I8 (same-failure)** — the batch already produced a complete-looking
     investigation on a prior iteration and the identical failure came back anyway.
     **Escalate immediately. Do not re-dispatch first.** A second dispatch under the
     same instructions is exactly the "throw more tokens at it" response
     `context/iron-law.md`'s I8 signal exists to stop — the one retry-then-escalate
     grace given to I1–I7 does not apply here.

   Keep the batch marked failed and preserve its logs, whichever check failed.

6. **A batch returns `BATCH_STATUS: ESCALATE`.** Its `Escalation Trigger:` decides. On
   `hypotheses exhausted` or `root cause outside your scope`, run the rescue in
   `${CLAUDE_PLUGIN_ROOT}/context/model-map.md` § The rescue. Any other trigger, or a
   rescue the page rules out, goes to the human
   (`${CLAUDE_PLUGIN_ROOT}/context/build-steps/error-handling.md`).

**IMPORTANT - One Batch Agent per batch (flattened, P0-2):**

Each batch is handled by ONE `build-batch-test-agent` that runs AND fixes in a
single warm context — no separate coordinator, runner, or fixer subagents are
spawned (the former 3-deep tree is gone). The agent:

```
Batch Test Agent
    ├── Runs affected tests (P0-1), tees FULL output to .sparkle/.test-logs/
    ├── Investigates to a root cause before editing (the Iron Law), recording the
    │   falsifying observation in the iteration log
    ├── Fixes failures in its own context (it already holds the batch's files)
    ├── Masks raw output between iterations (P1-4); keeps reasoning + fix summaries
    └── Repeats until success or max iterations (3), then escalates to human
    └── Escalates immediately on a same-failure recurrence, regardless of budget
        (context/iron-law.md; scripts/investigation-guard.sh's I8 backstop)
```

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

**Hold each group's results in working context** — the group's Task calls all
returned together, so there are no agent IDs and nothing to poll. Batch results
are not written to the task file: they are per-step state inside the phase's build,
and the phase either reaches its commit or it does not. `git log` on the branch
is the timeline.

**All groups have returned once the last concurrent message completes** — there is
nothing to wait on out-of-band.
