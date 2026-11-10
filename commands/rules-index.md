---
description: Rebuild your agent-rules index so dispatched agents pick up recent edits
argument-hint: (no arguments)
---

# SPARKLE-RULES-INDEX Command

Scans `.sparkle/agent-rules/` and generates `.sparkle/agent-rules-index.md`.

**This command is a wrapper around `scripts/rules-index.sh`.** Every step of the build —
scanning, parsing frontmatter, running the safety gate, measuring context load, classifying
`auto_generated`, writing the index, printing the summary — is mechanical, so it runs as a
script and costs zero model turns. Run the script, report what it printed.

## Entry

**Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`.** This
command *is* what the rules-index check runs when the index is stale, so it does
not run that check itself — that would recurse. It names no work item, so slug
resolution, the branch sync and the checkout do not apply.

---

## Purpose

Allow users to supply project-specific agent instructions that get loaded contextually based on file patterns, paths, or topics - similar to Cursor rules but integrated with the Sparkle workflow.

## Prerequisites

- Sparkle initialized (`/sparkle:ignite` completed)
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

`globs`, `paths` and `topics` each accept the inline form above or a YAML block
sequence; both parse identically.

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

### Step 1: Build the index

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/rules-index.sh .sparkle
```

The script owns the whole build. It creates `.sparkle/agent-rules/` if it is
absent, walks every `.md` under it including `_learned/`, and writes
`.sparkle/agent-rules-index.md`.

**Safety validation is a Tier 0 gate inside that run.** Each rule file is passed to
`scripts/rules-safety-guard.sh`, whose exit code is the verdict — a rejected rule
is recorded in the index and not indexed. The six categories (prompt injection,
role hijacking, non-dev content, safety bypass, data exfiltration, scope creep)
live in that script, so this file cannot drift from what actually runs. No
override flag exists for it, same convention as `scripts/commit-guard.sh`.

Leaving a rule out of the index does not stop the file being committed. For learned
rules (`agent-rules/_learned/`, written by `/sparkle:close`) that is
`hooks/learned-rules-guard.sh`'s job: it runs the same guard before every `git commit`
and blocks the commit while an unsafe one is staged or in the working tree.

Allowed content is software development material: coding standards, architecture
patterns, testing conventions, documentation standards, error handling, security
practices for code, performance guidelines, API design, schema conventions, git
workflow rules.

### Step 2: Report what it printed

```
Exit 0 → the index was written. Relay the script's summary lines verbatim:
         counts, rejections, warnings, and the path written.
Exit 2 → a tooling failure (no Sparkle root, an unreadable rule, a safety-guard
         error). No index was written. Surface the script's stderr and stop —
         an index missing an unscanned rule reads as if that rule were absent.
```

Add nothing to the verdict. Rejections and warnings are the script's findings, not
a starting point for your own judgment about a rule's content.

## What the index contains

`.sparkle/agent-rules-index.md` carries a health-check summary, any warnings and
rejections, one table per match kind (file pattern, path, topic), and a **Pattern
Overlaps** section.

**Pattern Overlaps lists rules that match the same token, highest priority first,
then filename.** It states which rules meet and in what order; it makes no claim
about whether their content agrees. That is deliberate: a semantic conflict table
is a judgment two competent reviewers would not always share, and one a model
guessed at reads as authoritative when it is not. The consuming agent already
holds the resolution rule — higher priority wins, then the more specific pattern,
then the more restrictive instruction (`context/agent-rules-loading.md`) — so what
it needs from the index is the ordered list, which is a fact.

## Usage

```
/sparkle:rules-index
```

Run this command:
- After adding or modifying rule files
- Every command's preflight rebuilds the index when it is stale (`context/preflight.md`, the rules-index check), so you rarely need to run this yourself

## Auto-Reindex Check

Every command checks whether reindexing is needed, in its preflight (`context/preflight.md`): it skips the check only when `.sparkle/agent-rules/` holds no rule file.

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
- Testing conventions
- API design standards
- Module-specific rules

## Next Steps

After indexing:
- `scripts/agent-rules-select.sh` reads `agent-rules-index.md` to pick the matching rules, which
  the session pastes into each TDD and standards dispatch (`context/agent-rules-loading.md`)
- Matching rules are picked by the files being changed and the task's topics
- Higher priority rules win on conflicts
