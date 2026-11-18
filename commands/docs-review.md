---
description: Check the docs against the code and each other, then fix them one decision at a time
argument-hint: [folder or glob] [--scan-only]
disable-model-invocation: true
---

**Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`.** This command reads the repo, not Sparkle's state, and names no work item, so most of the preflight does not apply: the version check, discovery, slug resolution, the branch sync and the phase gate. It runs with no `.sparkle/`. It runs `git fetch origin --prune` itself.

# SPARKLE-DOCS-REVIEW Command - Docs Against the Code and Each Other

Reads a project's docs and finds where they are wrong (a claim the code no longer backs), duplicated, or carrying history in a place meant for open work. Then it fixes them one decision at a time. Nothing is edited until you say yes to a decision, and nothing is deleted without a new home.

Two jobs end the same way. A review of **inaccuracy** checks each claim against the file that decides it. A review of **duplication and rot** looks for the same fact in three places, status in a forward doc, and bloat in files loaded every session. Both end with one decision per turn and each fact in its one home.

**This command does NOT:**
- Change code. A place where the code looks wrong is listed, and you can pass it to `/sparkle:build`.
- Edit a doc you have not said yes to.
- Run on its own: a person starts it, and `/sparkle:go` does not.

## Entry

Flags: --scan-only

`[folder or glob]` limits the review to those docs. With none, the review covers every tracked doc. `--scan-only` runs `scripts/docs-review-scan.sh` and prints what it measured: no agent, no branch, no report file.

## Usage

```
/sparkle:docs-review                   # review every tracked doc
/sparkle:docs-review docs/             # review one folder
/sparkle:docs-review "docs/*.md"       # review a glob
/sparkle:docs-review --scan-only       # print the measurements only
```

## How a run goes

```
/sparkle:docs-review [folder or glob]
        │
  Set up       a branch and worktree off the PR target; the report file
        │
  Measure      scripts/docs-review-scan.sh: sizes, files loaded every session, shared runs,
        │      status marks, stated counts, long index entries, snapshots, broken references
  Carry in     the mismatches /sparkle:close saved in .sparkle/roadmap/doc-drift.md
        │
  Check        docs-review-agent, one per group of docs sized to fit a session:
        │      each claim against the file that decides it
  Classify     the session: one class per finding, one home per fact
        │
  Report       a short table, then one decision per turn, biggest payoff first
        │
  Apply        on a yes: one commit per decision on sparkle/docs-review-<date>,
        │      the scan run again, then one PR
        └──►   a decision too big for a turn is printed as a /sparkle:build request
```

Load `${CLAUDE_PLUGIN_ROOT}/context/docs-review/flow.md` and follow it through Set up, Measure, Carry in, Check, Classify and the report. It names the other two files when the run reaches them: `${CLAUDE_PLUGIN_ROOT}/context/docs-review/classes-and-homes.md` and `${CLAUDE_PLUGIN_ROOT}/context/docs-review/decision-loop.md`. What a finding is, proven or read, what was not looked at and the honest count are in `${CLAUDE_PLUGIN_ROOT}/context/sweep-findings.md`; read it with the flow.

The session asks, decides and applies. The agent (`agents/docs-review-agent.md`) only reads: it has no tool that writes, so a doc changes only through a decision you approved.

What the run leaves behind:

| Where | What |
|---|---|
| `sparkle/docs-review-<date>` | One commit per decision, then one PR to the PR target |
| `<git common dir>/sparkle-sweeps/docs-review-<date>.md` | The review report: a working file, never committed |
| `.sparkle/roadmap/doc-drift.md` | A `dismissed: fixed by /sparkle:docs-review <date>` line under each mismatch a decision fixed (when the project has one) |

When the last decision is done the command ends with the PR link and `Next likely: merge the docs-review PR`. A `--scan-only` run ends with `Next likely: /sparkle:docs-review`.
