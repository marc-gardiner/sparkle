### Step 3: Spawn TDD Agent (RED → GREEN)

**Purpose**: Write ALL tests for the current phase (RED), confirm they fail, then
implement minimal code to make them pass (GREEN) — in ONE warm context. This
replaces the former separate Test Writer (Step 3) and Coding Agent (Step 4) (P1-1).

**ORCHESTRATOR ACTION - Update `tasks/<slug>.md` Execution State BEFORE spawning:**
```markdown
### Current Build Step
**Step**: Step 3 - TDD Agent
**Status**: RUNNING
**Started**: [timestamp]
```

**Task tool call** (synchronous — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
```
- subagent_type: "sparkle:build-tdd-agent"  # methodology = this agent's system prompt (framework-cached); effort=medium per its definition
- model: "sonnet"  # override to Opus only if Code Reviewer flags complex refactoring
- run_in_background: false      # blocks; the agent's RED/GREEN return is the tool result — do NOT poll its output file for a marker
- description: "TDD (tests + implementation) for [phase name]"
- prompt: [See TDD Agent Prompt below — variable task context only]
```

**TDD Agent Prompt Template** — ordered stable-prefix-first, variable-data-last
per `${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`:

```
# VARIABLE TASK CONTEXT (the agent's methodology is its system prompt — do NOT restate it)

## Startup reads (batch — per ${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md)
Your methodology is your **system prompt** (dispatched as `sparkle:build-tdd-agent`) — already
loaded; do NOT read it from disk. For any task-specific docs you need (a user-journey doc,
an `api-*-requirements.md`), issue those reads TOGETHER in ONE message (parallel calls),
never one-per-turn (Rule 1). Do NOT read `systemPatterns.md` or the naming term pack —
use the inline copies below (Rule 2).

## Output contract
- Emit `RED CONFIRMED: <n> tests failing (no implementation yet)` before any implementation.
- Emit `GREEN: <n>/<n> passing` after implementing.
- Report test files, source files, source→test mapping, security/config/observability notes.

[SYSTEM PATTERNS block here — orchestrator injects systemPatterns.md excerpt (P3); agent does NOT re-read the file]
[NAMING CONVENTIONS block here if the glossary loader produced one]

# VARIABLE SUFFIX (task-specific — always LAST)
## Your Task
Write tests and implement: [PHASE NAME]

## Working Directory
[WORKTREE_PATH]  (use `git -C [WORKTREE_PATH]` / tool flags, never `cd ... &&`)

## Context from Task (feature-branch tip of memory-bank/tasks/<slug>.md)
- Phase description and requirements
- Success criteria
- Relevant creative/design decisions

## User Journey Document (CRITICAL for Level 2+)
[IF exists]: memory-bank/creative/<slug>-[feature]-user-journey.md
You MUST create E2E tests for ALL "MUST" acceptance criteria.

## Discovery (minimal projection per ${CLAUDE_PLUGIN_ROOT}/context/discovery.md)
- worktree_path, active branch
```

**The dispatch blocks and returns the agent's final message.** From that return,
**verify it contains both `RED CONFIRMED:` and `GREEN:` lines** (TDD gate evidence).
Capture test files, source files, and the source→test mapping (needed for Step 5
batching). Do NOT poll the agent's output file for a completion marker and do NOT wait
for a background notification — the blocking dispatch already delivered the result.

**ORCHESTRATOR ACTION - Update `tasks/<slug>.md` Execution State AFTER agent completes:**
```markdown
### Current Build Step
**Step**: Step 3 - TDD Agent
**Status**: COMPLETE
**Completed**: [timestamp]
**Output**: [N] tests across [M] files (RED confirmed); initial implementation [N]/[N] passing

### Sub-Agent: TDD Agent
**Agent Type**: TDD Agent
**Status**: COMPLETE
**Completed**: [timestamp]
**Output**: [N] tests, [M] test files, [K] source files

### Completed Steps
- ... (previous steps)
- Step 3 TDD Agent: COMPLETE ([timestamp]) - [N] tests (RED→GREEN), [K] source files
```

**Next**: proceed to Step 5 (Test Batching). There is no separate Step 4 — the TDD
agent already produced the initial implementation.