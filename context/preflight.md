# The Preflight — the prologue, authored once

**Canonical source for what every `/sparkle:*` command does before it does
anything.** Commands reference this file; they do not restate it. A copy in
each command drifts, and each once carried its own, and the same operation was numbered
differently in every file.

---

## The steps

Nine steps, in order. Each names the file carrying its detail; none of that
detail is repeated here.

| Step | What it does | Detail |
|---|---|---|
| The context line | Print the one-line context header. | `context-line.md` |
| Discovery | Fetch refs, index in-flight branches. | `discovery.md` § Discovery Sequence |
| The version check | Stop if the project's Sparkle files are older than the format floor. | § The version check, below |
| The clean-tree check | Refuse to run over uncommitted Sparkle edits. | `discovery.md` § Invariants Enforced |
| Slug resolution | Resolve which work item this is about. | `slug-rules.md` |
| The branch sync | Rebase the work item branch onto its base ref. | `discovery.md` § Sync-Before-Resume |
| The checkout | Read task state from the branch tip; move into the checkout. | `branch-routing.md` § Routing Table + § Auto-Branching Sequence |
| The phase gate | Check this command's preconditions. | `phase-gates.md` (+ sidecars `phase-gates/reference-integrity.md`, `phase-gates/e2e-gate.md`) |
| The rules-index check | Rebuild the agent-rules index if it is stale. | `agent-rules-loading.md` |

Then the command goes on to its own work. A subcommand is part of the invocation: each
runs the phase gate section written for it, not its parent command's.

A failed phase gate stops the command. The work item has not moved, and the next
attempt starts the steps again from the top.

**Every stop reads in two parts.** First what happened, in plain words, with the internal id (a
gate or check name such as `tests-proven`) in brackets at the end of that line. Then one line that starts
`Fix:` with the one thing to run or say. Fact lines the person needs (a version, a path, a PR link)
may sit between the two. A stop is still a stop: the `Fix:` line does not turn it into a warning.

**Unknown flags stop the command.** Before step one, check every argument that starts with `--`.
It must be `--fresh` (discovery's, taken by every command) or a flag on the command's
`Flags:` line, the line under its `## Entry` heading. The `argument-hint:` frontmatter shows only
what a person normally types, so it is not the list. A command with no `Flags:` line takes no
flags. If one is not, stop with `<flag> is not a flag this command takes. [UNKNOWN FLAG]` and
`Fix: run it again with one of: <the Flags: line>`, and run nothing else. A
misspelled flag would otherwise be read as part of the request, and the command would do
something other than what was asked.

**Computing the context line must never block the command.** On any error print
the short form `[<repo> · <branch>]` and carry on. It is a road sign, not a gate.

---

## The version check

Read the `**Sparkle Version**` line from `.sparkle/sparkle-config.md` and the `version` from
`${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json`.

- **No `sparkle-config.md`, or no version line in it** — stop:
  ```
  This project has no .sparkle/sparkle-config.md, or it has no Sparkle Version line. [SPARKLE VERSION UNKNOWN]
  Fix: run /sparkle:ignite to set up or update Sparkle in this project.
  ```
- **A pre-release stamp** (one with a `-` suffix, such as the benchmark fixture's
  `0.0.0-fixture`) — carry on. It marks a test project, not a release to upgrade from.
- **The project's major version is below the format floor** — stop:
  ```
  This project's Sparkle files are older than the format floor this plugin reads. [SPARKLE VERSION MISMATCH]
  Project Sparkle:   v<project_version>
  Installed plugin:  v<plugin_version>
  Fix: run /sparkle:ignite to bring them to the latest format.
  ```
- **The setup PR is already open.** Before it prints either stop above, run
  `gh pr list --head sparkle/ignite --state open --json url`. When it lists a PR, the fix line is
  `Fix: merge the setup PR first: <link>`, because a run of `/sparkle:ignite` now would only open
  a second one. With no such PR, or `gh` missing or offline, print the stop as written. The check
  reads the PR list and nothing from the `sparkle/ignite` branch: the version stamp and every other
  setting still come from the default branch (`origin/HEAD`), so unmerged setup files never steer
  the checks (`docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD`).
- **At or above the format floor** — carry on. Minor and patch differences never stop a command,
  and neither does a newer plugin major: Sparkle ships a minor release most days.

The format floor is 22: the last major that changed `.sparkle/` files. Stop only when the project's
major is below the floor. The floor covers `.sparkle/` files, not branch names. A release that
changes those files raises the floor to its own major; re-running `/sparkle:ignite` is the way up.

---

## When a step does not apply

A step whose condition holds is not run. Nothing records that it was skipped.

| Step | Does not apply when |
|---|---|
| The context line | the header was already printed in this invocation; a command started by `/sparkle:go` counts as the same invocation |
| Discovery | discovery already ran this session and its index is still in memory; `bug-hunt` and `docs-review` (they name no work item, and each runs `git fetch origin --prune` itself) |
| The version check | `ignite` (it writes the version stamp), `doctor` (it reports a missing stamp itself), `bug-hunt` and `docs-review` (they read the repo, not Sparkle's state, so they run with no `.sparkle/`) |
| The clean-tree check | the invocation only reads — `doctor`, bare `go` |
| Slug resolution | no slug argument and none inferable — `ignite`, `doctor`, `roadmap`, `c4`, `bug-hunt`, `docs-review` |
| The branch sync | the work item branch is already current with its base; `bug-hunt` and `docs-review` (each cuts its own branch from the PR target) |
| The checkout | as slug resolution |
| The phase gate | the command has no Phase Gate section — `go`, `doctor`, `roadmap`, `bug-hunt`, `docs-review` |
| The rules-index check | `.sparkle/agent-rules/*.md` is empty |
