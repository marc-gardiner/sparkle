### Step 8: Spawn Code Reviewer Agent

> May be invoked speculatively on already-green batches (P1-2, read-only). If a
> covered file changes afterward, this step re-runs on the final code.

**Purpose**: Review all code quality after tests pass.

**ORCHESTRATOR ACTION - Update `tasks/<slug>.md` Execution State BEFORE spawning:**
```markdown
### Current Build Step
**Step**: Step 8 - Code Reviewer Agent
**Status**: RUNNING
**Started**: [timestamp]
```

**Task tool call** (synchronous — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
```
- subagent_type: "sparkle:build-code-reviewer-agent"  # methodology = system prompt (cached); effort=medium per its definition
- model: "sonnet"
- run_in_background: false      # blocks; the review verdict returns as the tool result — consume it directly
- description: "Review code quality"
- prompt: [See Code Reviewer Agent Prompt below — variable task context only]
```

**Agent Prompt Template:**
```
You are a Code Reviewer Agent focused on code quality, maintainability, and security.

## Your Task
Review the implementation for: [PHASE NAME]

## Working Directory
All work must be done in: [WORKTREE_PATH]
Use absolute paths or tool flags (e.g., `git -C [WORKTREE_PATH]`, `terraform -chdir=[WORKTREE_PATH]`) instead of `cd [WORKTREE_PATH] && ...` — chained commands break permission matching.

## Files Changed
[List ALL source files created/modified during this phase]

## Test Coverage
[List all test files and pass status]

## Startup reads (batch — per ${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md)
Your methodology is your **system prompt** (dispatched as `sparkle:build-code-reviewer-agent`) —
already loaded; do NOT read it from disk. Batch any independent reads (the changed files,
any `api-*-requirements.md`) into one parallel turn (Rule 1) — never one-per-turn. Do NOT
read `systemPatterns.md`; use the SYSTEM PATTERNS block provided below (Rule 2).

[SYSTEM PATTERNS block here — orchestrator injects systemPatterns.md excerpt (P3); do NOT re-read the file]

Your output MUST include:
1. Standard code review with file:line references
2. Security Review section (code-level)
3. Dependency Security Audit section
4. Upgrade Recommendations (IN-SPRINT vs DEDICATED-TASK)
```

**LOOP LOGIC:**
- If BLOCKING issues → Spawn TDD Agent with fixes → Re-run affected test batch → Integration verify
- If no BLOCKING issues → Proceed to handle security recommendations, then Documentation Agent
- Maximum 3 review iterations

**SECURITY RECOMMENDATION HANDLING (Orchestrator):**

After Code Reviewer completes, parse the Security Section from the review output:

1. **IN-SPRINT Upgrades:**
   - If any IN-SPRINT upgrades recommended, spawn TDD Agent to apply them
   - Re-run affected test batches to verify upgrade doesn't break functionality
   - Re-run Code Reviewer to verify fixes

2. **DEDICATED-TASK Upgrades:**
   - For each DEDICATED-TASK recommendation, append to `memory-bank/productBrief.md` — **Core State** (branch-routing.md § Memory-Bank File Taxonomy). When collapsed (`pr_target == metadata_branch`), write it in the feature-branch checkout; it rides the feature branch to `metadata_branch` via the archive PR. When split, route this append to `metadata_branch` (via `chore/sparkle-admin`) so it does not land on `pr_target`/dev where productBrief truth is not read:
     ```markdown
     ## Security Debt (Auto-Generated)

     ### Dependency Upgrade: [dependency name]
     - **Current Version**: [version]
     - **Target Version**: [version]
     - **Security Issue**: [CVE or description]
     - **Scope**: [N files affected]
     - **Breaking Changes**: [details]
     - **Recommended Priority**: [HIGH/MEDIUM/LOW based on risk level]
     - **Generated From**: Task <slug>, Phase [N], Date [timestamp]
     ```
   - Log to user: "⚠️ Security upgrade deferred: [dependency] - added to productBrief for future task"

3. **No Security Issues:**
   - Log: "✅ Security review passed - no upgrades required"

**ORCHESTRATOR ACTION - Update `tasks/<slug>.md` Execution State AFTER review completes:**
```markdown
### Current Build Step
**Step**: Step 8 - Code Reviewer Agent
**Status**: COMPLETE
**Completed**: [timestamp]
**Output**: Code Review: APPROVED, Security Review: PASS

### Sub-Agent: Code Reviewer Agent
**Agent Type**: Code Reviewer
**Status**: COMPLETE
**Completed**: [timestamp]
**Output**: APPROVED [or APPROVED WITH NOTES], [N] blocking issues, [N] deferred upgrades

### Completed Steps
- ... (previous steps)
- Step 8 Code Reviewer: COMPLETE ([timestamp]) - APPROVED, Security: PASS
```