---
description: Set up Sparkle in this project — its files, git config, optional browser E2E
argument-hint: [e2e|ux] [args...]
---

# IGNITE Command - Initialization & Sparkle Setup

Sets up Sparkle for the project. This command creates the knowledge base that powers all other workflow commands.

It is also the **setup hub**: two one-time configuration flows that used to be their own commands are subcommands here — `/sparkle:ignite e2e` (E2E infrastructure config) and `/sparkle:ignite ux` (UX pattern scaffolding).

**This command does NOT:**
- Create tasks (use `/sparkle:task "<request>"` — Scout splits it into tasks)
- Split work into tasks (Scout runs in `/sparkle:task`, `/sparkle:brainstorm` and `/sparkle:roadmap`)
- Route to next workflow (user chooses next command)

---

## Entry

**Classify the subcommand first.** Read the first token of `$ARGUMENTS` and pick the
branch in `§ Classify the Subcommand` before running anything else. Which sub-flow you
load — and which phase gate runs — depends on it, and classification is pure
argument parsing: it costs no bash and no tool call.

**Then run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`.** Every
branch here configures a repo rather than advancing a work item, so slug
resolution, the branch sync and the checkout do not apply. Per-branch deltas:

| Branch | Preflight delta |
|---|---|
| *(none)* | The preflight runs **after** `context/ignite/ignite-flow.md § Pre-Provision the Deny List` — the one ordering exception in the plugin: permissions are pre-provisioned before any bash runs, and discovery runs bash. |
| `e2e` | The phase gate executes **Phase Gate: /sparkle:ignite e2e** in `phase-gates.md` (soft overwrite prompt only). No ordering exception — the preflight runs first. |
| `ux` | The phase gate executes **Phase Gate: /sparkle:ignite ux** in `phase-gates.md`. No ordering exception — the preflight runs first. |

---

## Classify the Subcommand

**Arguments provided**: `$ARGUMENTS`

### Dispatch

| First token | Branch | Load and execute in full |
|---|---|---|
| *(empty)* | full initialization | `${CLAUDE_PLUGIN_ROOT}/context/ignite/ignite-flow.md` |
| `e2e` | E2E config interview | `${CLAUDE_PLUGIN_ROOT}/context/ignite/e2e-init.md` |
| `ux` | UX pattern scaffold | `${CLAUDE_PLUGIN_ROOT}/context/ignite/ux-ingest.md` |
| anything else | — | Display the usage summary below and STOP |

**Load exactly one of those files.** They are mutually exclusive branches, not
chapters of one document — loading a sub-flow you are not running is the whole cost
this dispatch exists to avoid. Everything after the load is that file's own named
sections, run top-to-bottom; pass it the remaining arguments (the subcommand token is
consumed here).

### Unrecognised First Token

```
IGNITE - Initialization & Sparkle Setup

USAGE:
  /sparkle:ignite                    Full project initialization (Sparkle files + git + CLAUDE.md)
  /sparkle:ignite e2e [--force]      E2E infrastructure config interview (e2e-config.md)
  /sparkle:ignite ux [flags]         Scaffold ux-patterns.md (--scaffold | --live-walk <url>)

EXAMPLES:
  /sparkle:ignite                                      Initialize this project
  /sparkle:ignite e2e                                  Interview for .sparkle/e2e-config.md
  /sparkle:ignite e2e --force                          Overwrite an existing e2e-config.md
  /sparkle:ignite ux                                   Scaffold .sparkle/ux-patterns.md
  /sparkle:ignite ux --live-walk https://dev.example.com   Scaffold + draft from a live walk

The e2e and ux subcommands are one-time setup for /sparkle:verify.
Run them in any order; neither depends on the other.
```

---

## Usage

```
/sparkle:ignite
```

No arguments needed for the default branch. It will:
1. Detect and analyze the codebase (brownfield vs greenfield)
2. Create or refresh the Sparkle files (v2 structure — slug files, no registries)
3. Set up git integration (detect provider, CLI tools, branching model, rolling admin branch)
4. Set the deny list and `defaultMode` in `.claude/settings.local.json`, and say how to switch session logs on (no script or hook is copied into your project)
5. **Install or merge CLAUDE.md** (critical for workflow operation)
6. Propose `.sparkle/quality.md`, the project's quality topology, and write it only on yes
7. Offer the CI workflow that topology asks for (`.github/workflows/sparkle-quality-per-pr.yml`, running the test, build and lint commands `/sparkle:build` runs), and write it only on yes
8. Commit via `chore/sparkle-init` + PR on protected-branch projects
9. Display summary and next steps

---

## When to Run

- **First time on a project**: Creates the full set of Sparkle files
- **After significant codebase changes**: Refreshes Sparkle files
- **Starting fresh session**: Verifies Sparkle files are current
- **User requests refresh**: Forces full refresh
- **Before your first `/sparkle:verify` run**: `/sparkle:ignite e2e`, then optionally `/sparkle:ignite ux`

---

## Next Steps After Ignite

| Scenario | Command |
|----------|---------|
| Quick bug fix or typo | `/sparkle:task Fix the typo in README` |
| Any change, small or large | `/sparkle:task "<request>"` — Scout sizes it |
| A feature to track on the roadmap | `/sparkle:roadmap feature create [name]` |
| View roadmap | `/sparkle:roadmap view` |
| Set up browser E2E | `/sparkle:ignite e2e` |
