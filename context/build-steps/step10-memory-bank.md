### Step 10: Update Sparkle State (ORCHESTRATOR ACTION - CRITICAL)

**Purpose**: The orchestrator MUST perform these sparkle state updates. This is NOT delegated to a sub-agent. All edits happen in the active feature-branch checkout (the permitted exception to the git-show rule) and are committed to the feature branch in Step 11. In v2 there is no registry file and no narrative progress log — the task file is the execution record and `git log` on the branch is the timeline. (The Documentation Agent already updated standards.md / technology.md / product.md in the feature checkout during Step 9, if needed.)

**ORCHESTRATOR ACTION - Update `tasks/<slug>.md` Execution State at step start:**
```markdown
### Current Build Step
**Step**: Step 10 - Update Sparkle State
**Status**: RUNNING
**Started**: [timestamp]
```

**ORCHESTRATOR ACTIONS (perform in order):**

#### 10.1: Update `memory-bank/tasks/<slug>.md`

The orchestrator MUST directly edit the task file (in the feature-branch checkout):

1. **Mark phase complete**: In the Implementation Roadmap section, change `- [ ] Phase N:` to `- [x] Phase N:`
2. **Add test results** (if not already present):
   ```markdown
   **Test Results**: [total] tests passing
   **Code Review**: APPROVED
   ```
3. **DO NOT** mark the overall task status as "COMPLETE" unless ALL implementation phases are done

**Example edit:**
```markdown
# Before
- [ ] Phase 6: Newsletter Agent

# After
- [x] Phase 6: Newsletter Agent ✓

**Status**: COMPLETED - 2026-01-21
**Test Results**: 258/258 tests passing
**Code Review**: APPROVED
```

**ORCHESTRATOR ACTION - Update `tasks/<slug>.md` Execution State at step completion:**
```markdown
### Current Build Step
**Step**: Step 10 - Update Sparkle State
**Status**: COMPLETE
**Completed**: [timestamp]
**Output**: Updated tasks/<slug>.md (phase marked complete, Execution State current)

### Completed Steps
- ... (previous steps)
- Step 10 Update Sparkle State: COMPLETE ([timestamp]) - task file updated
```

#### 10.2: Validation Checkpoint

**BEFORE proceeding to Step 11, VERIFY:**

1. ✓ `tasks/<slug>.md`: Phase checkbox changed from `[ ]` to `[x]` in Implementation Roadmap
2. ✓ `tasks/<slug>.md` Execution State: Build step shows COMPLETE

**If any validation fails:**
- Log: "⚠️ Sparkle State validation failed: [which file]"
- Fix the missing update before proceeding
- Do NOT proceed to git operations until all validations pass
