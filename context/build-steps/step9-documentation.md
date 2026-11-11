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

### C4 drift check (after the documentation agent returns)

Run it only when the agent's `C4 Documentation Drift Check` block says the manifest is
present and lists at least one affected directory. Otherwise skip it and say nothing.

**Task tool call** (synchronous — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
```
- subagent_type: "sparkle:c4-verifier-agent"  # methodology = system prompt (cached)
- model: "haiku"
- run_in_background: false      # blocks; consume the verifier's return directly
- description: "HM · C4 drift check for phase <phase_name>"
```

The prompt carries, in this order:
1. `WORKTREE (read here, absolute paths only): [WORKTREE_PATH]` and `slug: <slug>`
2. Mode: `drift` (check only whether existing entries' hashes drifted; faster than `full`)
3. Plugin version, a build-scoped run_id (`build-<slug>-<phase_name>-<ISO8601>`) and an ISO 8601 timestamp
4. Manifest path: `.sparkle/c4/c4-manifest.md`
5. Source include patterns, exclusions and hash strategy: copied from the agent's block
6. **Scope**: the affected directories from the agent's block. The verifier limits its drift
   pass to them.
7. Output path: `.sparkle/c4/c4-verification-<slug>-<phase_name>.md` (build-scoped, so it does
   not overwrite the report from the last `/sparkle:c4` run)

Read the `C4-VERIFIER STATUS` line and carry one line into the phase summary at Step 12. The
check never fails the phase:

| Status | Line in the phase summary |
|---|---|
| `CLEAN` | C4 docs unaffected by this build. |
| `DRIFT_DETECTED` | ⚠ C4 docs may be stale: <count> drifted code-level entries. Run `/sparkle:c4` (incremental; only the drifted subtrees re-walk). See `<report path>`. |
| `COVERAGE_GAP` | ⚠ C4 verification gap, unrelated to this build: <details>. Run `/sparkle:c4` to repair. See `<report path>`. |
| `ABORTED` | C4 drift check could not run: <reason>. Non-fatal; check the manifest with `/sparkle:c4 --dry-run`. |

Never run `/sparkle:c4` from inside the build; the refresh is the user's call.
