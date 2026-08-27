---
description: Rebuild your agent-rules index so dispatched agents pick up recent edits
argument-hint: (no arguments)
---

# SPARKLE-RULES-INDEX Command

Scans `.sparkle/agent-rules/` and generates `.sparkle/agent-rules-index.md` with validation.

## Entry

**Run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`.** This
command *is* what `entry.rules-check` runs when the index is stale, so it does
not run that node itself — that would recurse. `entry.slug-check`,
`entry.sync-check` and `entry.branch-check` skip; it enters `ops.rules-index`,
task-independent, so there is no provenance to record.

---

## Purpose

Allow users to supply project-specific agent instructions that get loaded contextually based on file patterns, paths, or topics - similar to Cursor rules but integrated with the Memory workflow.

## Prerequisites

- Memory initialized (`/sparkle:init` completed)
- Optional: `.sparkle/agent-rules/` directory with rule files

## Rule File Format

Each rule file in `.sparkle/agent-rules/` should have this structure:

```markdown
---
name: Rule Display Name
globs: ["*.ts", "*.tsx"]      # File patterns to match
paths: ["src/components/"]     # Directory paths to match
topics: ["react", "frontend"]  # Keywords to match in task descriptions
priority: medium               # low | medium | high | critical
---

# Rule Content

Your instructions here...
```

### Priority Levels

| Level | Value | Use Case |
|-------|-------|----------|
| `low` | 100 | General suggestions, optional guidelines |
| `medium` | 300 | Language/domain standards (default) |
| `high` | 500 | Project-specific overrides, base rules |
| `critical` | 900 | Security requirements, compliance, non-negotiable |

### Matching Logic

Rules match when ANY of these conditions are true:
- File extension matches a glob pattern
- File path contains a paths entry
- Task description contains a topic keyword

## Workflow

### Step 1: Scan for Rule Files

```
1. Check if .sparkle/agent-rules/ directory exists
   ├─> IF NOT exists:
   │   ├─> Create directory
   │   ├─> Log: "📁 Created .sparkle/agent-rules/ - add your rule files here"
   │   └─> Generate empty index
   └─> IF exists: Continue to Step 2
```

### Step 2: Parse Rule Files

```
FOR each *.md file in .sparkle/agent-rules/ (including _learned/ subdirectory):
    1. Read file content
    2. Parse YAML frontmatter
    3. Extract: name, globs, paths, topics, priority, auto_generated (if present)
    4. IF missing frontmatter:
       └─> WARNING: "[filename] missing frontmatter - skipping"
    5. Calculate line count (for context load estimation)
    6. Store parsed rule for validation
```

### Step 3: Validate Safety (CRITICAL — deterministic, not a judgment call)

**REJECT rules that contain unsafe patterns. These rules will NOT be indexed.**

This is a **Tier 0 check**: the pass/fail decision is `scripts/rules-safety-guard.sh`'s exit code, not a model reading a pattern table and self-reporting. The six categories (prompt injection, role hijacking, non-dev content, safety bypass, data exfiltration, scope creep) live in that script now, not here — see the script itself for the exact pattern list, so this file cannot drift from what actually runs.

**ALLOWED content (software development only):**
- Coding standards and style guides
- Architecture patterns and design principles
- Testing requirements and conventions
- Documentation standards
- Error handling approaches
- Security best practices for code (input validation, auth patterns)
- Performance guidelines
- API design standards
- Database/schema conventions
- Git workflow rules

```
FOR each parsed rule:
    1. Run: bash ${CLAUDE_PLUGIN_ROOT}/scripts/rules-safety-guard.sh <rule-file>
    2. IF exit code 1 (REJECTED):
       ├─> Mark rule as REJECTED
       ├─> Log: "🚫 REJECTED: [filename] - [category + matched pattern from script output]"
       └─> DO NOT include in index
    3. IF exit code 0 (SAFE):
       └─> Mark rule as SAFE, continue to Step 4
    4. IF exit code 2 (usage/file error):
       └─> Treat as a tooling failure, not a content verdict — do not index, surface the error
```

No override flag exists for this check, same convention as `scripts/commit-guard.sh`.

### Step 4: Detect Conflicts

```
FOR each pair of SAFE rules with overlapping patterns:
    1. Check if globs/paths/topics overlap
    2. IF overlap exists:
       ├─> Compare content for similar topics (headers, keywords)
       ├─> IF conflicting instructions found:
       │   ├─> Determine winner by priority
       │   ├─> Log conflict and resolution
       │   └─> IF same priority: Log as UNRESOLVED
       └─> ELSE: No conflict (additive rules)
```

### Step 5: Calculate Context Load

```
FOR each unique file pattern combination:
    1. Find all rules that would match
    2. Sum total line counts
    3. IF total > 500 lines:
       └─> ERROR: "Context overload for [pattern] - [N] lines"
    4. IF total > 300 lines:
       └─> WARNING: "Heavy context for [pattern] - [N] lines"
    5. IF > 5 rules match same pattern:
       └─> WARNING: "Too many rules for [pattern] - consider consolidating"
```

### Step 5.5: Classify Auto-Generated Rules

```
FOR each SAFE rule:
    1. Check YAML frontmatter for `auto_generated: true`
    2. IF auto_generated:
       └─> Classify as "learned" rule
    3. ELSE:
       └─> Classify as "human-authored" rule
    4. Track counts separately for index summary
```

### Step 6: Generate Index File

Write `.sparkle/agent-rules-index.md`:

```markdown
# Agent Rules Index

Generated: [ISO timestamp]
Indexed: [N] rules ([M] human-authored, [K] learned) | Rejected: [N] (unsafe) | Warnings: [N]

## Validation Summary

### Health Check
- Total rules: [N]
- Human-authored rules: [M]
- Learned rules (auto-generated): [K]
- Estimated max context: ~[N] lines (OK | WARNING | ERROR)
- Conflicts detected: [N] (resolved by priority)

### ⚠️ Warnings
[List any context load warnings or unresolved conflicts]

### 🚫 Rejected Rules (Unsafe)
[List rejected rules with reasons - these are NOT indexed]

---

## Rules by File Pattern

| Pattern | Rule | Priority | Lines |
|---------|------|----------|-------|
| [glob] | [rule.md](agent-rules/rule.md) | [priority] | [N] |

## Rules by Path

| Path Contains | Rule | Priority | Lines |
|---------------|------|----------|-------|
| [path] | [rule.md](agent-rules/rule.md) | [priority] | [N] |

## Rules by Topic

| Keywords | Rule | Priority |
|----------|------|----------|
| [topics] | [rule.md](agent-rules/rule.md) | [priority] |

---

## Conflict Resolutions

| Topic | Winner | Overrides |
|-------|--------|-----------|
| [topic] | [rule.md] (priority) | [other-rule.md] |
```

### Step 7: Output Summary

```
Log to console:
───────────────────────────────────────────────────────────────
AGENT RULES INDEX COMPLETE
───────────────────────────────────────────────────────────────
✅ Indexed: [N] rules ([M] human-authored, [K] learned)
⚠️  Warnings: [N]
🚫 Rejected: [N] (unsafe content)

Index written to: .sparkle/agent-rules-index.md
───────────────────────────────────────────────────────────────
```

## Usage

```
/sparkle:rules-index
```

Run this command:
- After adding or modifying rule files
- The command is automatically triggered by `/sparkle:plan`, `/sparkle:design`, and `/sparkle:build` if rules have changed

## Auto-Reindex Check

The following commands check if reindexing is needed:
- `/sparkle:plan`
- `/sparkle:design`
- `/sparkle:build`

**Check logic:**
```
IF .sparkle/agent-rules/ exists:
    IF .sparkle/agent-rules-index.md does NOT exist:
        → Run /sparkle:rules-index
    ELSE IF any file in agent-rules/ is newer than agent-rules-index.md:
        → Run /sparkle:rules-index
    ELSE:
        → Index is current, proceed
```

## Example Rule Files

See `docs/agent-rules-examples.md` for example rule files covering:
- Language-specific rules (TypeScript, Python)
- Testing conventions
- API design standards
- Module-specific rules

## Next Steps

After indexing:
- All subagents will automatically load `agent-rules-index.md`
- Matching rules are loaded based on files being modified
- Higher priority rules win on conflicts