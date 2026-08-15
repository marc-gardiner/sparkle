### Step 11: Phase Git Completion

**Purpose**: Commit phase changes to the **active feature branch** (`feature/<slug>`, or `task/<slug>` for Level 1). No phase branches or PRs - one commit per phase (invariant 5) — the PR to `pr_target` is opened by `/sparkle:archive`, not by the build.

#### Step 11.1: Commit Phase Changes

**In the worktree directory:**

1. **Stage all changes:**
   ```bash
   cd [worktree_path]
   git add -A
   ```

2. **Create commit with phase-labeled message:**
   ```bash
   git commit -m "$(cat <<'EOF'
   Phase [N]: [Phase Name]

   ## Changes
   - [Key change 1]
   - [Key change 2]
   - [Key change 3]

   ## Test Results
   - Tests: [count] passing
   - Batches: [count] executed
   - Code Review: [status]

   Co-Authored-By: Claude <executing model name> <noreply@anthropic.com>
   EOF
   )"
   ```

   Fill `<executing model name>` with whichever model is actually running this
   session (e.g. `Claude Sonnet 5`) — never hardcode a specific model name here,
   since this template outlives any one model generation.

3. **Push to feature branch:**
   ```bash
   git push origin [feature_branch]
   ```

**Note**: All phases commit directly to the feature branch. No phase branches or phase PRs are created. The single PR to `pr_target` is opened (or extended) by `/sparkle:archive` after all phases are complete.

#### Step 11.3: Determine Next Action

**Check if more phases remain:**

Read the Implementation Roadmap in `.sparkle/tasks/<slug>.md` (feature-branch checkout — just committed):
- Count total phases
- Count completed phases (including the one just finished)
- Identify if there are unchecked `[ ]` phases remaining

**CASE A: More Phases Remaining (Multi-Phase Task)**

Close `make.build` with `next: make.phase-gate` on the ledger, and close
`make.phase-gate` once the human returns, with `next: make.phase-each`. Commit
both on the feature branch — amend, or a follow-up commit.

Output:
```
╔═══════════════════════════════════════════════════════════════════╗
║                    PHASE COMPLETE - BUILD PAUSED                   ║
╠═══════════════════════════════════════════════════════════════════╣
║ Phase: [N/TOTAL] - [PHASE NAME]                                    ║
║ Status: COMPLETE ✅                                                ║
║                                                                    ║
║ Test Execution Summary:                                            ║
║   ┌──────────────────────┬───────┬────────┬──────────┐            ║
║   │ Batch                │ Tests │ Status │ Fixes    │            ║
║   ├──────────────────────┼───────┼────────┼──────────┤            ║
║   │ [Component A]        │ [N]   │ PASS   │ [N]      │            ║
║   │ [Component B]        │ [N]   │ PASS   │ [N]      │            ║
║   └──────────────────────┴───────┴────────┴──────────┘            ║
║                                                                    ║
║ Integration Verification: PASS                                     ║
║ Code Review: [APPROVED/APPROVED WITH NOTES]                        ║
║                                                                    ║
║ Git Status:                                                        ║
║   Feature Branch: [feature_branch]                                 ║
║   Commit: "Phase [N]: [phase name]"                                ║
║                                                                    ║
║ Implementation Progress: [N/TOTAL] phases complete                 ║
║ Next Phase: Phase [N+1]: [next phase name]                         ║
║                                                                    ║
║ ⏭️  READY FOR NEXT PHASE                                           ║
║     Review the commit, then run /sparkle:build for next phase       ║
╚═══════════════════════════════════════════════════════════════════╝

Next likely: /sparkle:build <slug>
```

**STOP HERE** - Wait for human to review commit and invoke `/sparkle:build` again. The final display ends with the `Next likely: /sparkle:build <slug>` breadcrumb.

**CASE B: All Phases Complete (or Single-Phase Task)**

Close `make.build` and `make.phase-gate` as in Case A, then close the loop head
`make.phase-each` taking its exit: `input: {class: observed, result:
all_phases_complete}`, `next: prove.verify-gate`. **That recorded exit is what
tells every later command the build is done** — leave it out and the item still
looks like it has phases remaining. Commit on the feature branch.

Output:
```
╔═══════════════════════════════════════════════════════════════════╗
║              ALL IMPLEMENTATION PHASES COMPLETE                    ║
╠═══════════════════════════════════════════════════════════════════╣
║ Final Phase: Phase [N/N] - [PHASE NAME]                            ║
║ Status: COMPLETE ✅                                                ║
║                                                                    ║
║ Implementation Progress: [N/N] phases complete ✅                  ║
║                                                                    ║
║ Total Tests: [count] passing                                       ║
║ Total Files: [count] created/modified                              ║
║                                                                    ║
║ Git Status:                                                        ║
║   Feature Branch: [feature_branch]                                 ║
║   All phase commits on feature branch                              ║
║                                                                    ║
║ Next Steps:                                                        ║
║   1. Run /sparkle:reflect to create task reflection                 ║
║   2. Then run /sparkle:archive to open the PR to pr_target          ║
╚═══════════════════════════════════════════════════════════════════╝

Next likely: /sparkle:reflect <slug>
```

**STOP HERE** - Wait for human to run `/sparkle:reflect`. The final display ends with the `Next likely: /sparkle:reflect <slug>` breadcrumb.