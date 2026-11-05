### Step 8a: Spawn Standards Agent

The standards check. A Blocker verdict routes to the standards fix loop (fix → check
again; ceiling 2, counted by `scripts/investigation-guard.sh` I9, escalates to a
human); a clean verdict goes on to Step 8b (adversarial verification).

> ROADMAP.md Phase 61 split the old code reviewer. This step runs the **conformance
> and security half** — `build-standards-agent`. The *"are the tests any good?"* half
> is Step 8b (`build-adversarial-verifier-agent`), which runs after this one.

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
WORKTREE (write ALL files here, absolute paths only): [WORKTREE_PATH]
slug: <slug>
Use absolute paths or tool flags (e.g., `git -C [WORKTREE_PATH]`) instead of `cd [WORKTREE_PATH] && ...` — chained commands break permission matching.

## Files Changed
[List ALL source files created/modified during this phase]

## Test Coverage
[List all test files and pass status]

## Startup reads (batch — per ${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md)
Your methodology is your **system prompt** (dispatched as `sparkle:build-standards-agent`) —
already loaded; do NOT read it from disk. Run `scripts/quality-lenses.sh` first (your Step
0.5), then batch any independent reads (the changed files, every lens it lists as `load`, any
`api-*-requirements.md`) into one parallel turn (Rule 1) — never one-per-turn. Do NOT
read `standards.md`; use the SYSTEM PATTERNS block provided below (Rule 2).

[SYSTEM PATTERNS block here — you inject the standards.md excerpt (P3); do NOT re-read the file]

Your output MUST include:
1. Standards findings with file:line references
2. The `Lenses:` list, every line quality-lenses.sh printed
3. The `API security:` and `LLM security:` lines, `n/a` when that lens did not load, and the
   `Lens results:` line
4. When the code-security lens loaded: the Security Review section (code-level), the
   Dependency Security Audit, and the Upgrade Recommendations (IN-SPRINT vs DEDICATED-TASK)
```

**LOOP LOGIC:**
- If Blocker issues → Spawn TDD Agent with fixes (at the task's `model` and `effort`, as Step 3) → Re-run the affected tests → Integration verify → re-run this step
- If no Blocker issues → handle security recommendations (below), then proceed to Step 8b
- Maximum 2 fix iterations per phase, shared with Step 8b's (`investigation-guard.sh` I9 counts the `tdd-<PHASE_SLUG>` logs whose `Trigger:` names Step 8), then escalate — or immediately on a same-failure recurrence (context/iron-law.md), regardless of iterations remaining

**A blocking finding that describes a defect is debugging** — the TDD Agent's
re-dispatch runs under `${CLAUDE_PLUGIN_ROOT}/context/iron-law.md` and its records are
gated by the fix-loop investigation gate in
`${CLAUDE_PLUGIN_ROOT}/context/build-steps/step7-integration-verification.md`; run it
here on return, unchanged. A finding that names something *unimplemented* is not
debugging — build it, and expect no investigation record.

**SECURITY RECOMMENDATION HANDLING (yours, not the agent's):**

After the Standards Agent completes, parse the Security Section from its output:

1. **IN-SPRINT Upgrades:**
   - If any IN-SPRINT upgrades recommended, spawn TDD Agent to apply them (at the task's `model` and `effort`, as Step 3)
   - Re-run the affected tests to verify upgrade doesn't break functionality
   - Re-run the Standards Agent to verify fixes

2. **DEDICATED-TASK Upgrades:**
   - For each DEDICATED-TASK recommendation, append to `.sparkle/product.md` — **Core State** (branch-routing.md § Sparkle File Taxonomy). When collapsed (`pr_target == metadata_branch`), write it in the feature-branch checkout; it rides the feature branch to `metadata_branch` via the close-out PR. When split, route this append to `metadata_branch` (via `chore/sparkle-admin`) so it does not land on `pr_target`/dev where product truth is not read:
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
`## Trust Ledger` block (Step 10): `standards: {rule_violations_fixed: N, security: pass|blocking-<n>, deferred_upgrades: N, llm_surface: yes|no|n/a, observability: pass|blocking-<n>|n/a, naming: N|n/a, api_security: pass|blocking-<n>|n/a, llm_security: pass|blocking-<n>|n/a, functional_completeness: pass|blocking-<n>|n/a, resource_use: pass|blocking-<n>, fault_tolerance: pass|blocking-<n>, operability: pass|blocking-<n>, readability_complexity: N, structure_drift: pass|blocking-<n>, code_smells: N, documentation_accuracy: pass|blocking-<n>|n/a}` (`llm_surface` is `scripts/llm-surface.sh`'s answer as the agent's `LLM surface:` line quotes it, `n/a` when the project turns llm-security off; `observability` is its Observability Summary verdict, `n/a` when it omitted the block because no service code changed; `naming` is its `Naming findings:` count, `n/a` when the naming-glossary lens did not run; `api_security` and `llm_security` are its `API security:` and `LLM security:` lines, `n/a` when that lens did not load; the last eight are its `Lens results:` line, copied as given, with a field left out when its lens did not load). `scripts/quality-evidence.sh` reads `security` and every field after `deferred_upgrades` except `llm_surface`, each for its dimension's evidence line.
