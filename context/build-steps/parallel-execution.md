## Parallel vs Sequential Execution

| Step | Execution | Reason |
|------|-----------|--------|
| Step 0-0.6 | Sequential | Setup, phase gate, and context loading |
| TDD Agent | Sequential | Writes tests (RED) → implements (GREEN) in one context |
| Test Batches | **PARALLEL** (when safe) | Independent components can run concurrently |
| Integration Verify (Tests) | Sequential | Full suite once, needs all batches complete |
| Integration Verify (Build) | **PARALLEL** with Lint | Build and Lint are independent (P1-2) |
| Integration Verify (Lint) | **PARALLEL** with Build | Build and Lint are independent (P1-2) |
| Standards Agent (Step 8a) | Sequential (may run speculatively on green batches — P1-2) | Needs verification to pass |
| Adversarial Verifier (Step 8b) | Sequential | Mutates the diff and runs tests — must run on final, standards-clean code |
| Documentation | Sequential (may run speculatively on green batches — P1-2) | Needs final code state |
| Git Operations | Sequential | Needs all previous steps complete |

**Batch Parallelization Rules:**
```
CAN parallelize when:
- Batches have NO overlapping source files
- Batches test independent components
- Algorithm: Group batches with disjoint source file sets

MUST run sequentially when:
- Batches share source files (file conflict risk)
- One component depends on another
- Uncertain about independence (safer to serialize)

Implementation:
1. Analyze all batches for source file overlap
2. Create parallel execution groups (batches within a group have no overlap)
3. Execute groups sequentially
4. Execute batches within each group in parallel (single message, multiple Task calls)
```

**How to Spawn Parallel Batches (foreground-concurrent — the ONLY sanctioned form of
parallelism; see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):**
```
CORRECT (concurrent AND synchronous):
  ONE assistant message with multiple Task tool calls, EACH run_in_background: false:
  - Task call for Batch A   (run_in_background: false)
  - Task call for Batch B   (run_in_background: false)
  - Task call for Batch C   (run_in_background: false)
  → All three run concurrently and ALL return in this same turn (a true barrier).
    You read all three Return Contracts directly — no notifications, no polling.
  → Only co-schedule batches with DISJOINT source-file sets (Step 6 overlap analysis);
    shared-file batches go in separate, sequential messages (single-writer safety).

INCORRECT — deadlocks or serializes:
  - Backgrounding batches (run_in_background: true) and waiting to rejoin → the
    completion notification routes to the top-active leaf, not you → hang.
  - Polling a batch's output/log file for a "done" marker → may never be written → hang.
  - One batch per message, waiting between → correct but slow (loses the concurrency).
```

The Step 6 algorithm and spawn mechanics here are the general statement; `${CLAUDE_PLUGIN_ROOT}/context/build-steps/step6-test-execution.md` §6.1–6.2 applies them with the actual batch data.
