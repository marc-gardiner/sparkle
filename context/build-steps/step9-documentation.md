### Step 9: Spawn Documentation Agent

> May be invoked speculatively on already-green batches (P1-2, read-only). If a
> covered file changes afterward, this step re-runs on the final code.

**Purpose**: Update inline documentation and technical context files.

**IMPORTANT - Responsibility Split:**
- **Documentation Agent (Step 9)**: Inline comments, techContext.md, systemPatterns.md, diagrams, READMEs (all edited in the feature-branch checkout; committed to the feature branch at Step 11)
- **Orchestrator (Step 10)**: tasks/<slug>.md phase completion and Execution State

**ORCHESTRATOR ACTION - Update `tasks/<slug>.md` Execution State BEFORE spawning:**
```markdown
### Current Build Step
**Step**: Step 9 - Documentation Agent
**Status**: RUNNING
**Started**: [timestamp]
```

**Task tool call** (synchronous — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
```
- subagent_type: "sparkle:build-documentation-agent"  # methodology = system prompt (cached); model=haiku, no effort (Haiku takes none)
- model: "haiku"
- run_in_background: false      # blocks; consume the agent's return directly (no polling, no notification wait)
- description: "Update documentation"
- prompt: [See Documentation Agent Prompt below — variable task context only]
```

**Agent Prompt Template:**
```
You are a Documentation Agent ensuring proper documentation of implemented code.

## Your Task
Document the implementation for: [PHASE NAME]

## Working Directory
All work must be done in: [WORKTREE_PATH]
Use absolute paths or tool flags (e.g., `git -C [WORKTREE_PATH]`, `terraform -chdir=[WORKTREE_PATH]`) instead of `cd [WORKTREE_PATH] && ...` — chained commands break permission matching.

## Files Changed
[List ALL source files from this phase]

## Test Files
[List ALL test files from this phase]

## Startup reads (batch — per ${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md)
Your methodology is your **system prompt** (dispatched as `sparkle:build-documentation-agent`) —
already loaded; do NOT read it from disk. Batch any independent reads (the changed
source/test files) into one parallel turn (Rule 1) — never one-per-turn. Do NOT read
`systemPatterns.md` to consult current patterns; use the SYSTEM PATTERNS block below
(Rule 2). You may still EDIT `systemPatterns.md` in the worktree if architecture changed
(that is a write, not a read).

[SYSTEM PATTERNS block here — orchestrator injects systemPatterns.md excerpt (P3)]

## Documentation Requirements (YOUR SCOPE)
1. **Inline Comments** - Add comments where logic is non-obvious
2. **techContext.md** - Update if new technologies/libraries/infrastructure added
3. **systemPatterns.md** - Update if architecture or design patterns changed
4. **Diagrams** - Update any architecture diagrams if structure changed
5. **README Updates** - If new commands or setup steps added

## NOT YOUR SCOPE (Orchestrator handles these in Step 10)
- DO NOT update tasks/<slug>.md phase completion checkboxes
- DO NOT update tasks/<slug>.md Execution State build status

## Output Requirements
1. Add appropriate inline documentation
2. Update techContext.md if technology changes occurred
3. Update systemPatterns.md if architecture changes occurred
4. Note any diagrams that need updating

Document the implementation now.
```

**The dispatch blocks and returns the agent's result** — consume it directly (no
agent ID to capture, no polling, no notification wait).

**ORCHESTRATOR ACTION - After agent completes, update `tasks/<slug>.md` Execution State:**
```markdown
### Current Build Step
**Step**: Step 9 - Documentation Agent
**Status**: COMPLETE
**Completed**: [timestamp]

### Sub-Agent: Documentation Agent
**Agent Type**: Documentation Agent
**Status**: COMPLETE
**Completed**: [timestamp]
**Output**: [Summary: inline comments added to N files, techContext updated: YES/NO, systemPatterns updated: YES/NO]

### Completed Steps
- ... (previous steps)
- Step 9 Documentation Agent: COMPLETE ([timestamp]) - [summary]
```