---
description: Set up Sparkle in this project — memory files, git config, optional browser UAT
argument-hint: [uat|ux] [args...]
---

# INIT Command - Initialization & Memory Setup

Initializes Memory for the project. This command sets up the knowledge base that powers all other workflow commands.

It is also the **setup hub**: two one-time configuration flows that used to be their own commands are subcommands here — `/sparkle:init uat` (UAT infrastructure config) and `/sparkle:init ux` (UX pattern scaffolding).

**This command does NOT:**
- Create tasks (use `/sparkle:task` for Level 1 tasks)
- Evaluate complexity (happens in `/sparkle:task` or `/sparkle:roadmap`)
- Route to next workflow (user chooses next command)

---

## Entry

**Classify the subcommand first.** Read the first token of `$ARGUMENTS` and pick the
branch in `§ Classify the Subcommand` before running anything else. Which sub-flow you
load — and which graph node you enter — depends on it, and classification is pure
argument parsing: it costs no bash and no tool call.

**Then run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`.** Every
branch here configures a repo rather than advancing a work item, so all three record
no provenance and `entry.slug-check`, `entry.sync-check` and `entry.branch-check`
skip. Per-branch deltas:

| Branch | Node | Entry-lane delta |
|---|---|---|
| *(none)* | `ops.init` | The entry lane runs **after** `context/init/init-flow.md § Pre-Provision the Deny List` — the one ordering exception in the plugin: permissions are pre-provisioned before any bash runs, and `entry.discovery-check` runs bash. |
| `uat` | `ops.uat-init` | `entry.phase-gate` executes **Phase Gate: /sparkle:init uat** in `phase-gates.md` (soft overwrite prompt only). No ordering exception — the entry lane runs first. |
| `ux` | `ops.ux-ingest` | `entry.phase-gate` executes **Phase Gate: /sparkle:init ux** in `phase-gates.md`. No ordering exception — the entry lane runs first. |

---

## Classify the Subcommand

**Arguments provided**: `$ARGUMENTS`

### Dispatch

| First token | Branch | Load and execute in full |
|---|---|---|
| *(empty)* | full initialization | `${CLAUDE_PLUGIN_ROOT}/context/init/init-flow.md` |
| `uat` | UAT config interview | `${CLAUDE_PLUGIN_ROOT}/context/init/uat-init.md` |
| `ux` | UX pattern scaffold | `${CLAUDE_PLUGIN_ROOT}/context/init/ux-ingest.md` |
| anything else | — | Display the usage summary below and STOP |

**Load exactly one of those files.** They are mutually exclusive branches, not
chapters of one document — loading a sub-flow you are not running is the whole cost
this dispatch exists to avoid. Everything after the load is that file's own named
sections, run top-to-bottom; pass it the remaining arguments (the subcommand token is
consumed here).

### Unrecognised First Token

```
INIT - Initialization & Memory Setup

USAGE:
  /sparkle:init                    Full project initialization (memory + git + CLAUDE.md)
  /sparkle:init uat [--force]      UAT infrastructure config interview (uat-config.md)
  /sparkle:init ux [flags]         Scaffold ux-patterns.md (--scaffold | --live-walk <url>)

EXAMPLES:
  /sparkle:init                                      Initialize this project
  /sparkle:init uat                                  Interview for .sparkle/uat-config.md
  /sparkle:init uat --force                          Overwrite an existing uat-config.md
  /sparkle:init ux                                   Scaffold .sparkle/ux-patterns.md
  /sparkle:init ux --live-walk https://dev.example.com   Scaffold + draft from a live walk

The uat and ux subcommands are one-time setup for /sparkle:verify uat.
Run them in any order; neither depends on the other.
```

---

## Usage

```
/sparkle:init
```

No arguments needed for the default branch. It will:
1. Detect and analyze the codebase (brownfield vs greenfield)
2. Create or refresh the Memory files (v2 structure — slug files, no registries)
3. Set up git integration (detect provider, CLI tools, branching model, rolling admin branch)
4. Configure session logging hooks (if not already set up)
5. **Install or merge CLAUDE.md** (critical for workflow operation)
6. Commit via `chore/sparkle-init` + PR on protected-branch projects
7. Display summary and next steps

---

## When to Run

- **First time on a project**: Creates full Memory
- **After significant codebase changes**: Refreshes Memory
- **Starting fresh session**: Verifies Memory is current
- **User requests refresh**: Forces full refresh
- **Before your first `/sparkle:verify uat` run**: `/sparkle:init uat`, then optionally `/sparkle:init ux`

---

## Next Steps After Init

| Scenario | Command |
|----------|---------|
| Quick bug fix or typo | `/sparkle:task Fix the typo in README` |
| Simple Level 1 task | `/sparkle:task [task description]` |
| New feature (Level 2+) | `/sparkle:roadmap feature create [name]` |
| View roadmap | `/sparkle:roadmap view` |
| Set up browser UAT | `/sparkle:init uat` |
