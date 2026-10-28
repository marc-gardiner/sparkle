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
- **`.sparkle/sparkle-config.md`** - Machine-config only (auto-managed by `/sparkle:ignite`): version stamp and the v2 git keys `metadata_branch`, `protected_branches`, `pr_target`, `archive_strategy`, `worktree_root`, `sync_automation`, plus the team roster and E2E defaults. No prose
- **`.sparkle/product.md`** - Product & project context: project foundation, objectives, repository structure, key functionality, markets, personas, NFRs, and integrations
- **`.sparkle/standards.md`** - How we build and how we test: guiding principles, code organization, testing patterns, and test execution (including the test commands)
- **`.sparkle/architecture.md`** - How the system is shaped: component structure, system architecture, design and integration patterns, C4 architecture
- **`.sparkle/technology.md`** - What we build it with: technology stack, external services, API & communication, and the lint/type-check/build commands
- **`.sparkle/roadmap/<feat-slug>.md`** - One file per roadmap feature (frontmatter: `version`, `linked_tasks`, `status`); required for Level 2-4 tasks
- **`.sparkle/roadmap/versions/<version-slug>.md`** - One file per version; lists the feature slugs assigned to that version
- **`.sparkle/creative/<slug>-[feature].md`** - Design decisions, prefixed with the task slug
- **`.sparkle/reflection/<slug>-reflection.md`** - Task reviews and learnings
- **`.sparkle/completed/`** - Completed task close-out docs (`<slug>-*.md`)
- **`.sparkle/futures-ledger.md`** - One structural reading per archived task (health score plus its components, and the files that task touched). Append-only. Written by `/sparkle:ship`; a threshold crossing opens a roadmap item, never a task
- **`.sparkle/agent-rules/`** - User-authored rule files, loaded contextually by file pattern, path, or topic; `_learned/` under it holds the rules `/sparkle:reflect` extracts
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

### Complexity Levels

Tasks are classified into 4 complexity levels — see `${CLAUDE_PLUGIN_ROOT}/context/complexity-evaluation.md` for the decision tree.

- **Level 1**: `/sparkle:task` → `/sparkle:build` → (optional E2E/reflect) → `/sparkle:ship`. No roadmap feature required.
- **Level 2**: `/sparkle:roadmap feature create` → `/sparkle:plan` → `/sparkle:build` → (recommended E2E) → `/sparkle:ship`.
- **Level 3**: Add `/sparkle:design` before build; **`/sparkle:verify e2e`** between phase builds and E2E implementation.
- **Level 4**: Same as Level 3; mandatory archiving.

The current task's complexity level is documented in `.sparkle/tasks/<slug>.md`.

### Where everything else lives

This file stays short by design; detail loads on demand from the files that already own it.

| Topic | Read |
|---|---|
| Workflow position, interruption recovery | `${CLAUDE_PLUGIN_ROOT}/context/workflow-graph.md` |
| Phase gates & reference integrity | `${CLAUDE_PLUGIN_ROOT}/context/phase-gates.md` (+ `context/phase-gates/` sidecars) |
| 12-Factor & observability requirements | `${CLAUDE_PLUGIN_ROOT}/context/observability-requirements.md` |
| Process management for parallel agents | `${CLAUDE_PLUGIN_ROOT}/context/process-management.md` |
| Bash/file-creation/log-preservation discipline | `${CLAUDE_PLUGIN_ROOT}/context/tool-usage-conventions.md` |
| Model selection strategy | `${CLAUDE_PLUGIN_ROOT}/context/model-selection-strategy.md` |
| Agent-rules format & loading | `${CLAUDE_PLUGIN_ROOT}/context/agent-rules-loading.md` |
| Continuous learning (`_learned/` rules) | `/sparkle:reflect` and `/sparkle:ship` (where it's implemented) |
| Roadmap CLI reference, version lifecycle | `/sparkle:roadmap` (self-documenting) |
| C4 architecture docs, flags | `/sparkle:c4` (self-documenting) |
| E2E setup, severity rubric | `/sparkle:ignite e2e`, `/sparkle:verify e2e` (self-documenting) |

### Commands

| Command | Purpose |
|---------|---------|
| `/sparkle:go` | Entrypoint — infers next action from git state |
| `/sparkle:brainstorm` | Conversational idea → build-ready task |
| `/sparkle:ignite` | Sparkle setup |
| `/sparkle:ignite e2e` | Interview-driven E2E config setup |
| `/sparkle:ignite ux` | Scaffold ux-patterns.md |
| `/sparkle:task` | Quick Level 1 execution |
| `/sparkle:roadmap` | Feature/version management |
| `/sparkle:plan` | Task planning (Level 2-4) |
| `/sparkle:research` | Evidence-driven research for high-ambiguity decisions |
| `/sparkle:design` | Design decisions (Level 3-4) |
| `/sparkle:build` | TDD implementation, one phase at a time |
| `/sparkle:reflect` | Task reflection |
| `/sparkle:ship` | Close-out + PR |
| `/sparkle:verify` | Ad-hoc verification |
| `/sparkle:verify e2e` | Browser-based acceptance testing |
| `/sparkle:doctor` | Git/config health check |
| `/sparkle:c4` | C4 architecture documentation |
| `/sparkle:rules-index` | Regenerate the agent-rules index |
