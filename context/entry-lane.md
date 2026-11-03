# The Entry Lane — the prologue, authored once

**Canonical source for what every `/sparkle:*` command does before it does
anything.** Commands reference this file; they do not restate it. Until Phase 7
each command carried its own copy under its own numbering — `Step 0.01`,
`0.02`, `0.03`, `0.05`, `0.1`, `0.5` in `design.md` alone — and the same
operation had a different number in every file.

---

## The steps

Nine steps, in order. Each names the file carrying its detail; none of that
detail is repeated here.

| Step | What it does | Detail |
|---|---|---|
| The context line | Print the one-line context header. | `context-line.md` |
| Discovery | Fetch refs, index in-flight branches. | `discovery.md` § Discovery Sequence |
| The version check | Stop if the project's Sparkle files are from an older major version. | § The version check, below |
| The clean-tree check | Refuse to run over uncommitted Sparkle edits. | `discovery.md` § Invariants Enforced (7) |
| Slug resolution | Resolve which work item this is about. | `slug-rules.md` |
| The branch sync | Rebase the work item branch onto its base ref. | `discovery.md` § Sync-Before-Resume |
| The checkout | Read task state from the branch tip; move into the checkout. | `branch-routing.md` § Routing Table + § Auto-Branching Sequence |
| The phase gate | Check this command's preconditions. | `phase-gates.md` (+ sidecars `phase-gates/reference-integrity.md`, `phase-gates/e2e-gate.md`) |
| The rules-index check | Rebuild the agent-rules index if it is stale. | `agent-rules-loading.md` |

Then the command goes on to its own work. A subcommand is part of the invocation: each
runs the phase gate section written for it, not its parent command's.

A failed phase gate stops the command. The work item has not moved, and the next
attempt starts the steps again from the top.

**Computing the context line must never block the command.** On any error print
the short form `[<repo> · <branch>]` and carry on. It is a road sign, not a gate.

---

## The version check

Read the `**Sparkle Version**` line from `.sparkle/sparkle-config.md` and the `version` from
`${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json`.

- **No `sparkle-config.md`, or no version line in it** — stop:
  ```
  SPARKLE VERSION UNKNOWN

  No .sparkle/sparkle-config.md, or no Sparkle Version line in it.
  Run /sparkle:ignite to set up or update Sparkle in this project.
  ```
- **A pre-release stamp** (one with a `-` suffix, such as the benchmark fixture's
  `0.0.0-fixture`) — carry on. It marks a test project, not a release to upgrade from.
- **The project's major version is older than the plugin's** — stop:
  ```
  SPARKLE VERSION MISMATCH

  Project Sparkle:   v<project_version>
  Installed plugin:  v<plugin_version>

  This project's Sparkle files predate the current major release.
  Run /sparkle:ignite to bring them to the latest format.
  ```
- **Same major version** — carry on. Minor and patch differences never stop a command. Until
  17.0.0 three commands stopped on a minor difference too, and Sparkle ships a minor release
  most days.

---

## When a step does not apply

A step whose condition holds is not run. Nothing records that it was skipped.

| Step | Does not apply when |
|---|---|
| The context line | the header was already printed in this invocation |
| Discovery | discovery already ran this session and its index is still in memory |
| The version check | `ignite` (it writes the version stamp) and `doctor` (it reports a missing stamp itself) |
| The clean-tree check | the invocation only reads — `doctor`, bare `go` |
| Slug resolution | no slug argument and none inferable — `ignite`, `doctor`, `roadmap`, `c4`, `rules-index` |
| The branch sync | the work item branch is already current with its base |
| The checkout | as slug resolution |
| The phase gate | the command has no Phase Gate section — `go`, `doctor`, `roadmap`, `research`, `brainstorm`, `rules-index`, `task` |
| The rules-index check | `.sparkle/agent-rules/*.md` is empty |

---

## A command that stops part-way

There is no resume step in any command, and no record of where a run stopped. A
command that dies is run again. Its steps read what is already on the branch:
`/sparkle:build` builds the first unchecked phase in `## Implementation Roadmap`,
and `/sparkle:go` reads the plan view (`scripts/scout-ready.sh`) to say which tasks
are in progress and at which step. A session can also be picked up with Claude
Code's own `/resume`.

Dispatch is synchronous (`subagent-dispatch.md`), so no subagent survives a
stopped session: an artifact is done if its output file exists, and re-dispatched
otherwise. Never hold agent ids across sessions.

---

## What a command still writes for itself

Everything above is shared. A command's own file carries only what is **true of
that command and not of the others**:

- which steps do not apply to it, and why, when the reason is not the table above
- its argument shape and usage error
- which `phase-gates.md` section (or sidecar — `phase-gates/reference-integrity.md`,
  `phase-gates/e2e-gate.md`) its phase gate executes
- the work it does once the steps are done

If you find yourself writing a fetch sequence, a clean-tree check, or a rebase
ladder into a command, it belongs here instead — or it is already here.
