# Agent Rules Loading Instructions

This document defines how user-supplied rules from Sparkle reach a subagent.

## Overview

Users can supply project-specific instructions in `.sparkle/agent-rules/`. These rules are indexed
in `.sparkle/agent-rules-index.md` and matched to the work by file pattern, path or topic. **A
script picks them and the session pastes them into the dispatch; the agent opens no rule file
itself** (reasoning in `docs/quality-programme-design.md § Agent rules picked by a script` and `docs/quality-programme-design.md § Agent rules pasted into the dispatch`).

## How rules reach an agent: pasted, by script

`scripts/agent-rules-select.sh` makes the choice in `§ What the Selector Does` below, the way
`scripts/quality-lenses.sh` chooses the lenses: give it `--task <task file>` and the files, and
it prints each matching rule with its priority and what matched it (`glob:`, `path:`, `topic:`
and the token), highest priority first, then by path. Same input, same output. `--inject` adds
the rules' text in a `=== RULES <n> ===` block with a hash per rule; nothing matched prints the
empty block, `=== RULES 0 ===`. Its header gives the exact matching rules: a glob with no `/` is
tried against the file name, a path matches at a folder boundary, and a topic matches whole words
in the task's title and `## Task Description` only.

**Which dispatches carry the block.** The session runs `--inject` before each of these and pastes
its whole output, unedited, into the prompt's `## Agent Rules` section, in the variable part of
the prompt (`context/cacheable-prompt-layout.md`: it changes with the files):

| Dispatch | Where it is written | The files it is given |
|---|---|---|
| `build-tdd-agent`, the tests-first step | `build-steps/tdd.md § The Rules block` | the `files` of the task's entry in Scout's graph (no code exists yet); none when there is no entry |
| `build-tdd-agent`, every fix-loop re-entry (the verifier, the standards check, the adversarial check) | the same section, named at each re-entry | every file the phase has changed so far |
| `build-standards-agent`, the standards check and each re-run | `build-steps/standards-check.md § The Rules block` | the files the Lenses block is given |
| both, for a task that drops `spec` | `build-steps/spec-dropped.md` § Order and dispatch | as above: Scout's `files` first, then the diff's files |

`hooks/dispatch-record.sh` re-hashes each pasted rule and logs `rules=<rule>:<hash>:ok|altered`,
or `rules=none` for the empty block, on the dispatch's line, so which rules were in front of
which agent is on record.

**A refusal is not skipped.** The selector exits 1 when the index is missing or stale, meaning
not what `scripts/rules-index.sh` would build from the rule files now. The session rebuilds the
index (`bash ${CLAUDE_PLUGIN_ROOT}/scripts/rules-index.sh .sparkle`) and runs the selector once more; a second
exit 1, or an exit 2, stops the step, and the dispatch does not go out. No rule files at all is
not a refusal: the selector exits 0 with the empty block.

No other agent is handed rules today. An agent that should be is wired the same way: its
dispatch site runs `--inject` and pastes the block, and its own file says to apply what the block
carries and open nothing.

## What the Selector Does

### Read the Index

```
IF .sparkle/agent-rules/ holds no rule file:
    → No agent rules configured: nothing is selected (the empty block)
ELSE IF .sparkle/agent-rules-index.md is missing, or stale:
    → Refuse (exit 1)
ELSE:
    → Read the index's glob, path and topic tables; continue to Identify Matching Rules
```

### Identify Matching Rules

**Match by File Pattern (globs):**
```
FOR each file given:
    - Match it against the glob patterns in the index
    - Example: "src/utils/auth.ts" matches "*.ts" (a glob with no `/` is tried
      against the file name, at any depth)
```

**Match by Path:**
```
FOR each file given:
    - Check if the file lies under a path pattern in the index, at a folder boundary
    - Example: "src/auth/login.ts" matches "src/auth/"; "src/oauth/x.ts" does not
```

**Match by Topic:**
```
FOR the task's title and its ## Task Description:
    - Check for any topic keyword from the index, as whole words, any case
    - Example: "fix JWT validation bug" matches topics ["jwt", "authentication"]
```

### List Rules in Priority Order

```
1. Collect all matching rules, each once
2. Sort by priority (critical > high > medium > low), then by path
3. With --inject, print each rule file's text, hashed, in that order
```

## Applying Rules (the agent's part)

The agent's input is the block. The list lines at its top say, for each rule, its priority and
every token that matched it, so two rules that matched the same token, and their order, are
visible there; the agent does not open the index's Pattern Overlaps section.

### Apply Rules While Working

**Rules are ADDITIVE** - follow all loaded rules unless they conflict.

**On Conflict:**
- Higher priority rule wins
- If same priority: follow the more specific pattern
- If still tied: follow the more restrictive instruction

**You resolve the conflict, and you are the only one who can.** The block's list tells you which
rules met on a token and in what order they apply — that is a fact a script computed. Whether two
rules that meet actually *disagree* is a reading of their content, made against the task in front
of you, and nothing upstream publishes a verdict on it.

**Example Application:**
```
Task: "Add input validation to src/auth/login.ts"

The block's list (all project-authored — Sparkle scaffolds none):
house-style.md    high    glob:**/*
auth-module.md    high    path:src/auth/; topic:auth
typescript.md     medium  glob:*.ts

house-style.md (high) and typescript.md (medium) both matched src/auth/login.ts.
Both texts are in the block. They disagree on indentation — 4-space vs 2-space — so
the order resolves it: use 4-space.

Apply: All rules, with house-style.md taking precedence on conflicts
```

## Priority Levels Reference

| Priority | Value | Wins Against |
|----------|-------|--------------|
| `critical` | 900 | Everything |
| `high` | 500 | medium, low |
| `medium` | 300 | low |
| `low` | 100 | Nothing |

## Context Load Awareness

The block carries each selected rule's full text. Be aware of its size:

- **< 300 lines total**: Normal load
- **300-500 lines total**: Heavy load - rules may be verbose
- **> 500 lines total**: Overloaded - some rules may need consolidation

If you notice excessive rule content, note this in your output for the user.

## When No Rule Applies

The block is `=== RULES 0 ===` when:
- `.sparkle/agent-rules/` holds no rule file
- No rule matches the files, paths or topics

There is nothing to apply then. That is different from a prompt with no block at all, which the
agent reports.

## Index Freshness — the rules-index check

The preflight's rules-index check (`preflight.md`) runs this before any command
dispatches an agent, in the active work item checkout (a regenerated index is a file the
command writes, so it rides the work branch). It is written here once and
not restated elsewhere.

**Use Glob and Read for every existence check below.** Not `ls`, `find`, or
`test -d` — a Bash existence check costs a subprocess and a permission prompt
for something the tools answer directly.

1. Glob `.sparkle/agent-rules/**/*.md`. No matches → **skip the check**;
   agent rules are optional. The glob
   is recursive on purpose — `_learned/` rules (written by the learning step,
   `context/learning.md`, and merged from its PR) count, and a project can have those with no
   hand-authored rule file at the top level. A non-recursive `*.md` here would
   skip the check and silently drop every learned rule.
2. Glob `.sparkle/agent-rules-index.md`. No match → rules exist but are not
   indexed: run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/rules-index.sh .sparkle` inline, then continue.
3. Run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/rules-index.sh --check .sparkle`. Exit 1
   (missing or stale) → run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/rules-index.sh .sparkle` inline. Exit 0 → the index is
   current. Exit 2 → stop and show what it printed. This is the same check
   `scripts/agent-rules-select.sh` refuses a stale index with: the index's
   `Freshness:` line holds the hashes of the rule files, of the indexer and of the
   index's own text, and the check recomputes them. File times are not compared: a
   clone or checkout sets them all, so they gave different answers on different
   machines for the same commit, and an index this step called current could still
   be refused by the selector (`docs/quality-programme-design.md § The rules index proves itself current`).
4. A rebuild (the check and the inline run above) that exits 1 has still written the index: a learned rule
   declares no `globs`, `paths` or `topics`, so no task selects it (its `UNMATCHED` line names
   it). Print those lines and carry on; the fix is a change to that rule on the learning PR
   (`context/learning.md` § Matching fields). The learning step itself does not commit until
   the script exits 0.

## Wiring a Dispatch

Add this to a dispatch prompt template, in its variable part:

```markdown
## Agent Rules
[the whole output of agent-rules-select.sh --inject, pasted unedited]
```

and, beside it, the run (`bash ${CLAUDE_PLUGIN_ROOT}/scripts/agent-rules-select.sh --inject --task
.sparkle/tasks/<slug>.md <files>`), which files it is given, and the refusal handling above. The
agent's own file says to apply what the block carries and to open no rule file.

## Validation Notes

The index records validation information when `scripts/rules-index.sh` builds it:
- **Warnings**: Context load issues, unresolved conflicts
- **Rejected Rules**: Unsafe rules that were not indexed

A rejected or retired rule is not in the index's tables, so the selector never selects it.
