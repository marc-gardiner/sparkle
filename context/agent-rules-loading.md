# Agent Rules Loading Instructions

This document defines how subagents load and apply user-supplied rules from Sparkle.

## Overview

Users can supply project-specific instructions in `.sparkle/agent-rules/`. These rules are indexed in `.sparkle/agent-rules-index.md` and loaded contextually based on file patterns, paths, or topics.

## The selector script (not wired in yet)

`scripts/agent-rules-select.sh` makes the choice in Steps 1-3 below as a script, the way
`scripts/quality-lenses.sh` chooses the lenses: give it `--task <task file>` and the changed
files, and it prints each matching rule with its priority and what matched it (`glob:`, `path:`,
`topic:` and the token), highest priority first, then by path. Same input, same output.
`--inject` adds the rules' text in a `=== RULES <n> ===` block with a hash per rule, which
`hooks/dispatch-record.sh` re-hashes and logs as a `rules=` field; nothing matched prints the
empty block. It refuses (exit 1) when the index is missing or stale, meaning not what
`scripts/rules-index.sh` would build from the rule files now. Its header gives the exact matching
rules: a glob with no `/` is tried against the file name, a path matches at a folder boundary, and
a topic matches whole words in the task's title and `## Task Description` only.

**Nothing calls it yet.** Until ROADMAP.md Phase 56's item 56b pastes its output into each
dispatch and commit-guard checks the paste, every agent still loads its own rules by the steps
below.

## Loading Workflow (REQUIRED FOR ALL SUBAGENTS)

### Step 1: Check for Index

```
IF .sparkle/agent-rules-index.md exists:
    → Read the index file
    → Continue to Step 2
ELSE:
    → No agent rules configured, skip rule loading
```

### Step 2: Identify Matching Rules

Based on your task context, find rules that match:

**Match by File Pattern (globs):**
```
FOR each file you will modify:
    - Check file extension against glob patterns in index
    - Example: modifying "src/utils/auth.ts" matches "*.ts" and "*.tsx"
```

**Match by Path:**
```
FOR each file you will modify:
    - Check if file path contains any path pattern in index
    - Example: "src/auth/login.ts" matches paths containing "src/auth/"
```

**Match by Topic:**
```
FOR your task description:
    - Check if task contains any topic keywords from index
    - Example: "fix JWT validation bug" matches topics ["jwt", "authentication"]
```

### Step 3: Load Rules in Priority Order

```
1. Collect all matching rules
2. Sort by priority (critical > high > medium > low)
3. Read each rule file from .sparkle/agent-rules/
4. Check the index's Pattern Overlaps section for the tokens you matched — it
   names which rules meet and in what order they apply
```

### Step 4: Apply Rules While Working

**Rules are ADDITIVE** - follow all loaded rules unless they conflict.

**On Conflict:**
- Higher priority rule wins
- If same priority: follow the more specific pattern
- If still tied: follow the more restrictive instruction

**You resolve the conflict, and you are the only one who can.** The index's Pattern
Overlaps section tells you which rules meet on a token and in what order they apply —
that is a fact it computed. Whether two rules that meet actually *disagree* is a
reading of their content, made against the task in front of you, and the index
deliberately publishes no verdict on it.

**Example Application:**
```
Task: "Add input validation to src/auth/login.ts"

Matched rules (all project-authored — Sparkle scaffolds none):
1. house-style.md (high, 90 lines) - via **/*
2. typescript.md (medium, 320 lines) - via *.ts
3. auth-module.md (high, 280 lines) - via src/auth/ and topic "auth"

Pattern Overlaps says, for glob *.ts:
  house-style.md (high) → typescript.md (medium)

Read both. They disagree on indentation — 4-space vs 2-space — so the order above
resolves it: use 4-space.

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

The index includes line counts for each rule. Be aware of total context:

- **< 300 lines total**: Normal load
- **300-500 lines total**: Heavy load - rules may be verbose
- **> 500 lines total**: Overloaded - some rules may need consolidation

If you notice excessive rule content, note this in your output for the user.

## When Rules Don't Apply

Skip rule loading if:
- No `agent-rules-index.md` exists
- No rules match your files/paths/topics
- You're doing non-file work (pure planning, documentation only)

## Index Freshness — the rules-index check

The preflight's rules-index check (`preflight.md`) runs this before any command
dispatches an agent, in the active work item checkout (a regenerated index is a file the
command writes, so it rides the work branch). It was restated in four places
before Phase 7; this is the only copy.

**Use Glob and Read for every existence check below.** Not `ls`, `find`, or
`test -d` — a Bash existence check costs a subprocess and a permission prompt
for something the tools answer directly.

1. Glob `.sparkle/agent-rules/**/*.md`. No matches → **skip the check**;
   agent rules are optional. The glob
   is recursive on purpose — `_learned/` rules (written by `/sparkle:close`'s
   rule extraction) count, and a project can have those with no
   hand-authored rule file at the top level. A non-recursive `*.md` here would
   skip the check and silently drop every learned rule.
2. Glob `.sparkle/agent-rules-index.md`. No match → rules exist but are not
   indexed: run the `/sparkle:rules-index` workflow inline, then continue.
3. Run `bash ${CLAUDE_PLUGIN_ROOT}/scripts/rules-index.sh --check .sparkle`. Exit 1
   (missing or stale) → run `/sparkle:rules-index` inline. Exit 0 → the index is
   current. Exit 2 → stop and show what it printed. This is the same check
   `scripts/agent-rules-select.sh` refuses a stale index with: the index's
   `Freshness:` line holds the hashes of the rule files, of the indexer and of the
   index's own text, and the check recomputes them. File times are not compared: a
   clone or checkout sets them all, so they gave different answers on different
   machines for the same commit, and an index this step called current could still
   be refused by the selector (`docs/quality-programme-design.md` § 55).

## Integration Template

Add this to subagent prompts:

```markdown
## Agent Rules (Load Before Working)

1. **Check**: Does `.sparkle/agent-rules-index.md` exist?
   - If NO: Skip agent rules, proceed with task
   - If YES: Continue

2. **Match**: Identify rules matching your work:
   - File patterns: [list files you'll modify]
   - Path patterns: [directories involved]
   - Topics: [keywords from task]

3. **Load**: Read matching rule files in priority order

4. **Apply**: Follow all rules; higher priority wins conflicts

5. **Note**: If rules seem excessive or contradictory, mention in output
```

## Validation Notes

The index includes validation information:
- **Warnings**: Context load issues, unresolved conflicts
- **Rejected Rules**: Unsafe rules that were not indexed

If you see warnings in the index, you may note them but should still apply the indexed rules.
