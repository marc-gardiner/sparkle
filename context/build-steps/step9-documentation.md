### Step 9: Spawn Documentation Agent

**Purpose**: Update inline documentation and technical context files.

**IMPORTANT - Responsibility Split:**
- **Documentation Agent (Step 9)**: Inline comments, profile.md, diagrams, READMEs (all edited in the feature-branch checkout; committed to the feature branch at Step 11)
- **You, the build session (Step 10)**: tasks/<slug>.md phase completion and the Trust Ledger

**Task tool call** (synchronous — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
```
- subagent_type: "sparkle:build-documentation-agent"  # methodology = system prompt (cached)
- model: "haiku"
- run_in_background: false      # blocks; consume the agent's return directly (no polling, no notification wait)
- description: "HM · Update documentation"
- prompt: [See Documentation Agent Prompt below — variable task context only]
```

**Agent Prompt Template:**
```
You are a Documentation Agent ensuring proper documentation of implemented code.

## Your Task
Document the implementation for: [PHASE NAME]

## Working Directory
WORKTREE (write ALL files here, absolute paths only): [WORKTREE_PATH]
slug: <slug>
Use absolute paths or tool flags (e.g., `git -C [WORKTREE_PATH]`, `terraform -chdir=[WORKTREE_PATH]`) instead of `cd [WORKTREE_PATH] && ...` — chained commands break permission matching.

## Files Changed
[List ALL source files from this phase]

## Test Files
[List ALL test files from this phase]

## Startup reads (batch — per ${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md)
Your methodology is your **system prompt** (dispatched as `sparkle:build-documentation-agent`) —
already loaded; do NOT read it from disk. Batch any independent reads (the changed
source/test files) into one parallel turn (Rule 1) — never one-per-turn. Do NOT read
`profile.md` to consult current patterns; use the SYSTEM PATTERNS block below
(Rule 2). You may still EDIT `profile.md` in the worktree if a command, the layout or a
test pattern changed (that is a write, not a read).

[SYSTEM PATTERNS block here — you inject the profile.md excerpt (P3)]

## Documentation Requirements (YOUR SCOPE)
1. **Inline Comments** - Add comments where logic is non-obvious
2. **profile.md** - Update a `value` section (§ Commands, § Layout, § Testing, § Stack) if this phase changed it. A derived section is never edited: change the project's own doc it points at
3. **The project's own docs** - Update them if architecture or design patterns changed
4. **Diagrams** - Update any architecture diagrams if structure changed
5. **README Updates** - If new commands or setup steps added

## NOT YOUR SCOPE (the build session handles these in Step 10)
- DO NOT touch tasks/<slug>.md at all — neither its phase checkboxes nor its
  Trust Ledger. Both are the build session's

## Output Requirements
1. Add appropriate inline documentation
2. Update profile.md if a command, the layout, a test pattern or the stack changed
3. Update the project's own architecture doc if architecture changes occurred
4. Note any diagrams that need updating

Document the implementation now.
```

**The dispatch blocks and returns the agent's result** — consume it directly (no
agent ID to capture, no polling, no notification wait).
