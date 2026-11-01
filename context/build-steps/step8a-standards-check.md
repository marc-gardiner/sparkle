### Step 8a: Spawn Standards Agent

The standards check. A Blocker verdict routes to the standards fix loop (fix → check
again; ceiling 2, counted by `scripts/investigation-guard.sh` I9, escalates to a
human); a clean verdict goes on to Step 8b (adversarial verification).

> ROADMAP.md Phase 61 split the old code reviewer. This step runs the **conformance
> and security half** — `build-standards-agent`. The *"are the tests any good?"* half
> is Step 8b (`build-adversarial-verifier-agent`), which runs after this one.

> May be invoked speculatively on already-green batches (P1-2, read-only). If a
> covered file changes afterward, this step re-runs on the final code.

**Purpose**: Check the phase diff against the project's rules, guiding principles,
architecture, security checklist, 12-factor/observability requirements, API-doc
requirements, glossary, and change-scope discipline.

**Task tool call** (synchronous — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
```
- subagent_type: "sparkle:build-standards-agent"  # methodology = system prompt (cached)
- run_in_background: false      # blocks; the standards verdict returns as the tool result — consume it directly
- description: "Standards check"
- prompt: [See Standards Agent Prompt below — variable task context only]
```

**Agent Prompt Template:**
```
You are the Standards Agent checking a finished build phase for conformance and security.

## Your Task
Check the implementation for: [PHASE NAME]

## Working Directory
All work must be done in: [WORKTREE_PATH]
Use absolute paths or tool flags (e.g., `git -C [WORKTREE_PATH]`) instead of `cd [WORKTREE_PATH] && ...` — chained commands break permission matching.

## Files Changed
[List ALL source files created/modified during this phase]

## Test Coverage
[List all test files and pass status]

## Startup reads (batch — per ${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md)
Your methodology is your **system prompt** (dispatched as `sparkle:build-standards-agent`) —
already loaded; do NOT read it from disk. Batch any independent reads (the changed files,
any `api-*-requirements.md`) into one parallel turn (Rule 1) — never one-per-turn. Do NOT
read `standards.md`; use the SYSTEM PATTERNS block provided below (Rule 2).

[SYSTEM PATTERNS block here — orchestrator injects standards.md excerpt (P3); do NOT re-read the file]

Your output MUST include:
1. Standards findings with file:line references
2. Security Review section (code-level)
3. Dependency Security Audit section
4. Upgrade Recommendations (IN-SPRINT vs DEDICATED-TASK)
```

**LOOP LOGIC:**
- If Blocker issues → Spawn TDD Agent with fixes (at the task's `model` and `effort`, as Step 3) → Re-run affected test batch → Integration verify → re-run this step
- If no Blocker issues → handle security recommendations (below), then proceed to Step 8b
- Maximum 2 fix iterations per phase, shared with Step 8b's (`investigation-guard.sh` I9 counts the `tdd-<PHASE_SLUG>` logs whose `Trigger:` names Step 8), then escalate — or immediately on a same-failure recurrence (context/iron-law.md), regardless of iterations remaining

**A blocking finding that describes a defect is debugging** — the TDD Agent's
re-dispatch runs under `${CLAUDE_PLUGIN_ROOT}/context/iron-law.md` and its records are
gated by the fix-loop investigation gate in
`${CLAUDE_PLUGIN_ROOT}/context/build-steps/step7-integration-verification.md`; run it
here on return, unchanged. A finding that names something *unimplemented* is not
debugging — build it, and expect no investigation record.

**SECURITY RECOMMENDATION HANDLING (Orchestrator):**

After the Standards Agent completes, parse the Security Section from its output:

1. **IN-SPRINT Upgrades:**
   - If any IN-SPRINT upgrades recommended, spawn TDD Agent to apply them (at the task's `model` and `effort`, as Step 3)
   - Re-run affected test batches to verify upgrade doesn't break functionality
   - Re-run the Standards Agent to verify fixes

2. **DEDICATED-TASK Upgrades:**
   - For each DEDICATED-TASK recommendation, append to `.sparkle/product.md` — **Core State** (branch-routing.md § Sparkle File Taxonomy). When collapsed (`pr_target == metadata_branch`), write it in the feature-branch checkout; it rides the feature branch to `metadata_branch` via the archive PR. When split, route this append to `metadata_branch` (via `chore/sparkle-admin`) so it does not land on `pr_target`/dev where product truth is not read:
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
   - Log to user: "⚠️ Security upgrade deferred: [dependency] - added to product.md for future task"

3. **No Security Issues:**
   - Log: "✅ Security review passed - no upgrades required"

**Record for the trust ledger.** After this step settles, note for the phase's
`## Trust Ledger` block (Step 10): `standards: {rule_violations_fixed: N, security: pass|blocking-<n>, deferred_upgrades: N}`.
