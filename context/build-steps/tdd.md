### The tests-first step: spawn the TDD agent (RED → GREEN)

**Purpose**: Write ALL tests for the current phase (RED), confirm they fail, then
implement minimal code to make them pass (GREEN) — in ONE warm context. This
replaces the former separate Test Writer and Coding Agent.

**Task tool call** (wait for its completion notification — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
```
- subagent_type: "sparkle:build-tdd-agent"  # methodology = this agent's system prompt (framework-cached)
- model: <the task's model>     # from scripts/task-model.sh (commands/build.md § Read the task's graph entry)
- effort: <the task's effort>   # write both into the call; with no graph entry leave both out and the agent runs at its frontmatter
- description: "<me> · TDD (tests + implementation) for [phase name]"
- prompt: [See TDD Agent Prompt below — variable task context only]
```

`<me>` in the description is the two letters the call really runs at, so the description always matches
the call: the task's model (`O` opus, `S` sonnet, `H` haiku) then its effort (`L` low, `M` medium, `H` high),
for example `SM`. With no graph entry the call names neither, the agent runs at its frontmatter, and the
letters are that agent's (`SM`). `scripts/agent-registry-guard.sh`'s `dispatch-letters` check accepts `<me>` for this one agent,
because the value is only known at run time; every other dispatch types its letters.

**TDD Agent Prompt Template** — ordered stable-prefix-first, variable-data-last
per `${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`:

```
# VARIABLE TASK CONTEXT (the agent's methodology is its system prompt — do NOT restate it)

## Startup reads (batch — per ${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md)
Your methodology is your **system prompt** (dispatched as `sparkle:build-tdd-agent`) — already
loaded; do NOT read it from disk. Your agent rules are in the Agent Rules block below; do NOT
open `.sparkle/agent-rules/` or its index. For any task-specific docs you need (a user-journey doc,
an `api-*-requirements.md`), issue those reads TOGETHER in ONE message (parallel calls),
never one-per-turn (Rule 1). Do NOT read `profile.md` or the naming glossary excerpt —
use the inline copies below (Rule 2).

## Output contract
- Emit `RED CONFIRMED: <n> tests failing (no implementation yet)` before any implementation.
- Emit `GREEN: <n>/<n> passing` after implementing.
- Run the tests as your system prompt's § Running the tests says, so each run is recorded.
- Report test files, source files, source→test mapping, security/config/observability notes.

[SYSTEM PATTERNS block here — you inject the profile.md excerpt (P3, from `profile-check.sh --print`); agent does NOT re-read the file]
[NAMING CONVENTIONS block here if the glossary loader produced one]

# VARIABLE SUFFIX (task-specific — always LAST)
## Your Task
Write tests and implement: [PHASE NAME]

## Working Directory
WORKTREE (write ALL files here, absolute paths only): [WORKTREE_PATH]  (use `git -C [WORKTREE_PATH]` / tool flags, never `cd ... &&`)
slug: <slug>

## Context from Task (task-branch tip of .sparkle/tasks/<slug>.md)
- Phase description and requirements
- Done when (the phase's list)
- Relevant design decisions

## User Journey Document (for a task with a spec)
[IF exists]: .sparkle/design/<slug>-[feature]-user-journey.md (not one that belongs to a longer task slug: ${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md § Journey and design files)
Create E2E tests for every `MUST` acceptance criterion: the feature is incomplete without them.

## Discovery (minimal projection per ${CLAUDE_PLUGIN_ROOT}/context/discovery.md)
- worktree_path, active branch

## Agent Rules
[the whole output of agent-rules-select.sh --inject, pasted unedited — see The Rules block below]
```

**The Rules block (yours, before every dispatch of the TDD agent: this step, and every fix-loop
re-entry of the verifier, the standards check and the adversarial check).** A script picks the project's agent rules; the agent opens no
rule file itself. Run, from the worktree:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/agent-rules-select.sh --inject --task .sparkle/tasks/<slug>.md <file-1> [<file-2> ...]
```

The files: at this step no code exists yet, so pass the `files` of the task's entry in Scout's
graph, the list `commands/build.md` § Read the task's graph entry hands the agent as its expected scope (none when the
task has no graph entry: then only the task's topics can match). At a fix-loop re-entry, pass
every file the phase has changed so far, the list the standards check hands the lens loader. Paste its whole
output into the prompt's `## Agent Rules` section, unedited: a summary, an excerpt or "read
.sparkle/agent-rules/x.md" does not count, and `=== RULES 0 ===` is pasted too.
`hooks/dispatch-record.sh` re-hashes each `=== RULE` block in the prompt you send and logs it as
`rules=` (`docs/quality-programme-design.md` § Agent rules picked by a script and § Agent rules pasted into the dispatch).

When the TDD agent writes a test file that Scout's `files` did not list, commit-guard's `rules-delivered` check may select a rule the
tests-first dispatch did not carry and refuse the commit; the fix is to dispatch the TDD agent again with
the selected rules, and this fails closed by design.

**A refusal is not skipped.** Exit 1: the index is missing or stale. Rebuild it,
`bash ${CLAUDE_PLUGIN_ROOT}/scripts/rules-index.sh .sparkle` (the index
it writes rides the work branch, as the preflight's rebuild does), then run the
selector once more. Exit 1 again: **do not dispatch**; stop the step and show the human what the
selector printed. Exit 2: the selection could not be made (a rule file name the record cannot
carry, a task file with no title and no `## Task Description`); stop and show its line. Never
send the dispatch without the block, and never with a block you wrote yourself.

**The dispatch blocks and returns the agent's final message.** From that return,
**verify it contains both `RED CONFIRMED:` and `GREEN:` lines**. Those lines are the agent's own
words; the proof is a record of a failing run and then a passing one. A hook writes it on its own
whenever a test command runs through Bash, and `scripts/commit-guard.sh`'s `tests-proven` check reads it at the phase commit;
there is nothing for you to read or call.
Capture test files, source files, and the source→test mapping (the verifier's affected-test
command selects from them). Do NOT poll the agent's output file for a completion marker and do NOT wait
for a background notification — the blocking dispatch already delivered the result.

**Next**: proceed to the verifier (it runs the affected tests, build and lint). The TDD agent
already produces the initial implementation, so nothing runs between the two.