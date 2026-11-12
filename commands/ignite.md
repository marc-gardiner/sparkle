---
description: Set up Sparkle in this project — its files, git config, optional CI
model: sonnet
effort: medium
---

# IGNITE Command - Initialization & Sparkle Setup

Sets up Sparkle for the project. This command creates the knowledge base that powers all other workflow commands. It has one flow and takes no arguments.

**This command does NOT:**
- Create tasks (use `/sparkle:spec "<your idea>"`, or `/sparkle:build "<request>"` for a quick fix — Scout splits either into tasks)
- Split work into tasks (Scout runs in `/sparkle:build`, `/sparkle:spec` and `/sparkle:roadmap`)
- Set up browser E2E (`/sparkle:verify` asks its own setup questions on its first browser walk)
- Route to next workflow (user chooses next command)

---

## Entry

**Check the arguments first.** Read `$ARGUMENTS`. If it is empty, continue. If it holds anything else
(a word or a flag), display the usage below and STOP. Nothing is run and no file is read.

```
IGNITE - Initialization & Sparkle Setup

USAGE:
  /sparkle:ignite      Full project initialization (Sparkle files + git + CLAUDE.md)

/sparkle:ignite takes no arguments.
```

**Then run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`.** Ignite configures a repo rather than advancing a work item, so slug
resolution, the branch sync and the checkout do not apply.

**Load and execute in full** `${CLAUDE_PLUGIN_ROOT}/context/ignite/ignite-flow.md`, its named sections run top-to-bottom.

---

## Usage

```
/sparkle:ignite
```

It will:
1. Detect and analyze the codebase (brownfield vs greenfield)
2. Create or refresh the Sparkle files (v2 structure — slug files, no registries)
3. Set up git integration (detect provider, CLI tools, branching model, rolling admin branch)
4. Say how to switch session logs on (no script or hook is copied into your project)
5. **Install or merge CLAUDE.md** (critical for workflow operation)
6. Propose `.sparkle/quality.md`, the project's quality topology, and write it only on yes
7. Offer the CI workflow that topology asks for (`.github/workflows/sparkle-quality-per-pr.yml`, running the test, build and lint commands `/sparkle:build` runs), unless your CI already runs them all, and write it only on yes
8. Commit via `chore/sparkle-init` + PR on protected-branch projects
9. Display summary and next steps

---

## When to Run

- **First time on a project**: Creates the full set of Sparkle files
- **After significant codebase changes**: Refreshes Sparkle files
- **Starting fresh session**: Verifies Sparkle files are current
- **User requests refresh**: Forces full refresh

---

## Next Steps After Ignite

| Scenario | Command |
|----------|---------|
| Any new idea, feature or change (start here) | `/sparkle:spec "<your idea>"` — shapes it into a spec and tasks |
| A quick fix you can state in a sentence (second option) | `/sparkle:build "<request>"` — Scout sizes it |
| A feature to track on the roadmap | `/sparkle:roadmap feature create [name]` |
| View roadmap | `/sparkle:roadmap view` |
