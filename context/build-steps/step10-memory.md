### Step 10: Update Sparkle files (ORCHESTRATOR ACTION - CRITICAL)

**Purpose**: The orchestrator MUST perform these Sparkle file updates. This is NOT delegated to a subagent. All edits happen in the active feature-branch checkout (the permitted exception to the git-show rule) and are committed to the feature branch in Step 11. In v2 there is no registry file and no narrative progress log — the task file's ledger is the execution record and `git log` on the branch is the timeline. (The Documentation Agent already updated standards.md / technology.md / product.md in the feature checkout during Step 9, if needed.)

**ORCHESTRATOR ACTIONS (perform in order):**

#### 10.1: Update `.sparkle/tasks/<slug>.md`

The orchestrator MUST directly edit the task file (in the feature-branch checkout):

1. **Mark phase complete**: In the Implementation Roadmap section, change `- [ ] Phase N:` to `- [x] Phase N:`
2. **Add test results** (if not already present):
   ```markdown
   **Test Results**: [total] tests passing
   **Standards Check**: PASS
   ```
3. **Append this phase's `## Trust Ledger` block** — the per-phase evidence record
   (verifier verdict, standards result, adversarial mutation score / survivors / kept
   tests, deliberately-not-tested, phase-gate verdict). Shape and rationale:
   `agents/build-orchestrator-agent.md` § Trust Ledger. Append only — never edit a
   prior phase's block. `/sparkle:ship` reads it back for the trust package (Phase 62).
4. Mark the overall task status `COMPLETE` only once all implementation phases are done

**Example edit:**
```markdown
# Before
- [ ] Phase 6: Newsletter Agent

# After
- [x] Phase 6: Newsletter Agent ✓

**Status**: COMPLETED - 2026-01-21
**Test Results**: 258/258 tests passing
**Standards Check**: PASS
```

#### 10.2: Validation Checkpoint

**BEFORE proceeding to Step 11, VERIFY:**

1. ✓ `tasks/<slug>.md`: Phase checkbox changed from `[ ]` to `[x]` in Implementation Roadmap
2. ✓ `tasks/<slug>.md`: this phase's `## Trust Ledger` block is present and its
     `adversarial:` / `verifier:` / `standards:` fields are filled from the subagent returns
3. ✓ `tasks/<slug>.md` ledger: `build.build` is still open (Step 11 closes it, after
     the commit lands) and the ledger validates:
     `bash ${CLAUDE_PLUGIN_ROOT}/scripts/provenance-validator.sh .sparkle/tasks/<slug>.md`

**If any validation fails:**
- Log: "⚠️ Sparkle validation failed: [which file]"
- Fix the missing update before proceeding
- Proceed to Step 11 (git operations) only after all validations above pass
