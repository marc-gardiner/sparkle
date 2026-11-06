# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Sparkle

This project uses the **Sparkle** system for structured development and task management. All
Sparkle files live in `.sparkle/` at the project root. `/sparkle:go` is the single entrypoint —
it infers the next action (`status`, `continue`, `cd <slug>`, `cleanup`) from git state and is
the only command a new team member needs to know by heart; every other command documents itself
when read.

### Core Sparkle Files

- **`.sparkle/tasks/<slug>.md`** - Per-task file: full plan, user journey, implementation roadmap, and live execution state for one task. The slug **is** the task ID (kebab-case, derived from the task title — there are no numeric task IDs)
- **`.sparkle/sparkle-config.md`** - Machine-config only (auto-managed by `/sparkle:ignite`): version stamp and the v2 git keys `metadata_branch`, `protected_branches`, `pr_target`, `close_strategy`, `worktree_root`, plus the team roster, E2E defaults, glossary policy and the opt-in Story Complete `universe_path`. No prose
- **`.sparkle/product.md`** - Product & project context: project foundation, objectives, repository structure, key functionality, markets, personas, and integrations
- **`.sparkle/quality.md`** - Optional quality topology: per quality dimension, `enforce`, `advise`, `off` or `n/a — <reason>`, with its standard. A dimension it does not list keeps the registry's default; with no file, what the build already checks applies (fourteen enforced, three advised). Checked by `/sparkle:doctor` C17
- **`.sparkle/standards.md`** - How we build and how we test: guiding principles, code organization, testing patterns, and test execution (including the test commands)
- **`.sparkle/architecture.md`** - How the system is shaped: component structure, system architecture, design and integration patterns, C4 architecture
- **`.sparkle/technology.md`** - What we build it with: technology stack, external services, API & communication, and the lint/type-check/build commands
- **`.sparkle/roadmap/<feat-slug>.md`** - One file per roadmap feature (frontmatter: `version`, `status`, and Scout's `tasks:` graph)
- **`.sparkle/roadmap/versions/<version-slug>.md`** - One file per version; lists the feature slugs assigned to that version
- **`.sparkle/design/<slug>-[feature].md`** - Design decisions, prefixed with the task slug
- **`.sparkle/reflection/<slug>-capture.md`** - Short capture of how the task went, written by `/sparkle:verify`; `/sparkle:close` needs it
- **`.sparkle/reflection/<slug>-reflection.md`** - Optional deeper review, written by `/sparkle:reflect`
- **`.sparkle/completed/`** - Completed task close-out docs (`<slug>-*.md`)
- **`.sparkle/futures-ledger.md`** - One structural reading per closed task (each component number in its own column, nothing that sums them, and the files that task touched). Append-only. Written by `/sparkle:close`; a threshold crossing opens a roadmap item, never a task
- **`.sparkle/agent-rules/`** - User-authored rule files, loaded contextually by file pattern, path, or topic; `_learned/` under it holds the rules `/sparkle:close` extracts
- **`.sparkle/agent-rules-index.md`** - Generated index of `agent-rules/`, written by `/sparkle:rules-index`. Regenerate it rather than hand-editing
- **`.sparkle/.local/`** - Gitignored advisory cache; never a truth source, safe to delete at any time

There are **no mutable registry files** — git itself carries that state: the task registry is
`git ls-tree <metadata_branch> .sparkle/tasks/`, the progress timeline is `git log` on
`metadata_branch`, the learning timeline is `git log -- .sparkle/agent-rules/_learned/`.
`<metadata_branch>` comes from `.sparkle/sparkle-config.md`.

### Git Rules (v2)

Three invariants govern every Sparkle file interaction:

1. **No commits to protected branches.** All Sparkle writes happen on a routed branch (`feature/<slug>`, `task/<slug>`, `chore/sparkle-admin`, ...) and reach a protected branch via PR.
2. **Sparkle reads use `git show <branch>:...`, never the local working tree.** (Exception: a file the command is itself about to write, inside the active checkout it was routed to.)
3. **Sparkle refuses to run with uncommitted Sparkle edits.** If `git status --porcelain -- .sparkle/` is non-empty, commands HALT until you commit or stash.

Full routing table (which file bucket flows to which branch/PR): `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`.

### Workflow

Scout splits a request into a graph of session-sized tasks, a human approves the graph, and it is
saved in the roadmap feature file — see `${CLAUDE_PLUGIN_ROOT}/context/scout.md`. Each task lists the
steps it keeps and the steps it drops, each drop with a reason. Which command starts it follows from that list:

- **Drops `spec`**: `/sparkle:task <slug>` → `/sparkle:verify` → `/sparkle:close`. A small task with no open design question.
- **Keeps `spec`**: `/sparkle:spec <slug>` → (`/sparkle:design` if flagged) → `/sparkle:build` → `/sparkle:verify` → `/sparkle:close`. `/sparkle:reflect` is an optional deeper look before close.

`/sparkle:go` names the next ready task. Which steps a task keeps or drops is in its feature's `tasks:` graph
(`.sparkle/roadmap/<feat-slug>.md`); its phases and live state are in `.sparkle/tasks/<slug>.md`.

### Where everything else lives

This file stays short by design; detail loads on demand from the files that already own it.

| Topic | Read |
|---|---|
| Where each task stands (done, in progress, ready, blocked) | `${CLAUDE_PLUGIN_ROOT}/scripts/scout-ready.sh` (what `/sparkle:go` reads) |
| What every command does first | `${CLAUDE_PLUGIN_ROOT}/context/preflight.md` |
| Quality dimensions: what each asks, what checks it, its default mode | `${CLAUDE_PLUGIN_ROOT}/context/quality-registry.yaml`; how close the project is to its targets: `/sparkle:go status` |
| Phase gates & reference integrity | `${CLAUDE_PLUGIN_ROOT}/context/phase-gates.md` (+ `context/phase-gates/` sidecars) |
| 12-Factor & observability requirements | `${CLAUDE_PLUGIN_ROOT}/context/observability-requirements.md` |
| Process management for parallel agents | `${CLAUDE_PLUGIN_ROOT}/context/process-management.md` |
| Bash/file-creation/log-preservation discipline | `${CLAUDE_PLUGIN_ROOT}/context/tool-usage-conventions.md` |
| Model selection strategy | `${CLAUDE_PLUGIN_ROOT}/context/model-selection-strategy.md` |
| Agent-rules format & loading | `${CLAUDE_PLUGIN_ROOT}/context/agent-rules-loading.md` |
| Continuous learning (`_learned/` rules) | `/sparkle:verify` (writes the capture) and `/sparkle:close` (where it's implemented) |
| Roadmap CLI reference, version lifecycle | `/sparkle:roadmap` (self-documenting) |
| C4 architecture docs, flags | `/sparkle:c4` (self-documenting) |
| E2E setup, severity rubric | `/sparkle:ignite e2e`, `/sparkle:verify` (self-documenting) |

### Commands

| Command | Purpose |
|---------|---------|
| `/sparkle:go` | Start here. Works out where your work stands and what to run next. |
| `/sparkle:brainstorm` | Talk a rough idea into a design and a graph of tasks that are ready to build |
| `/sparkle:ignite` | Set up Sparkle in this project — its files, git config, optional browser E2E |
| `/sparkle:ignite e2e` | Interview-driven E2E config setup |
| `/sparkle:ignite ux` | Scaffold ux-patterns.md |
| `/sparkle:task` | Fix a bug or make a change — Scout sizes it first, and a small one runs straight through |
| `/sparkle:roadmap` | Track what you're building and when — features, versions, releases |
| `/sparkle:spec` | Write one spec task's specification — its acceptance criteria, tests and phases — and get it approved. No-spec tasks skip this and go straight to `/sparkle:task` |
| `/sparkle:research` | Settle an open question with graded evidence before you commit to an approach. For choosing between approaches, not for recording a decision already made — use `/sparkle:design` for that |
| `/sparkle:design` | Explore a flagged design decision and record which option you chose, and why. For design tasks Scout split out, or a question a plan flagged; for settling an open technical question with outside evidence first, use `/sparkle:research` instead |
| `/sparkle:build` | Write the failing tests, then the code that passes them — one phase per run. For spec tasks; a no-spec task runs through `/sparkle:task` instead |
| `/sparkle:reflect` | Look back at finished work and record what the next task should do differently |
| `/sparkle:close` | Close out the finished task, promote what it taught, and open the PR |
| `/sparkle:verify` | Run the finished work the way a user would — a browser for a web app, the real command for anything else |
| `/sparkle:doctor` | Check git and config health, with a one-line fix for each problem found |
| `/sparkle:c4` | Map the codebase as C4 architecture docs, built up from the code. Safe to re-run. |
| `/sparkle:rules-index` | Rebuild your agent-rules index so dispatched agents pick up recent edits |
