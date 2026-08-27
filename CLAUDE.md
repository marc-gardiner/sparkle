# Sparkle

A Claude Code plugin implementing an agentic build workflow with structured task management, TDD enforcement, and progressive context loading.

## Overview

This plugin provides a complete development workflow system for Claude Code with:
- **Slash commands** for task lifecycle management (one `/sparkle:go` entrypoint, one `/sparkle:brainstorm` conversational entrypoint + explicit aliases; `/sparkle:init` and `/sparkle:verify` carry subcommands)
- **Complexity-driven routing** (Levels 1-4) to match workflow to task scope
- **Subagent delegation** to specialized agents, to prevent context window overflow
- **TDD enforcement** with batched test execution
- **Progressive context loading** to minimize token usage
- **Interruption recovery** for crash-resilient workflows
- **Continuous learning** — auto-extracts patterns from reflections into reusable agent rules
- **Spec Writer Agent** — generates feature specifications from product context and codebase

## Installation

### From GitHub (Recommended)

```bash
# Step 1: Add the marketplace (one-time setup)
claude plugin marketplace add marc-gardiner/claude-marketplace

# Step 2: Install the plugin
claude plugin install sparkle@marc-gardiner-plugins

# Step 3: Enable it (install does NOT auto-enable)
claude plugin enable sparkle@marc-gardiner-plugins
```

Restart Claude Code afterwards — commands register at startup. Verify with
`claude plugin list` rather than trusting the `enable` output, which reports success
even when nothing was installed.

**Notes:** `enable` requires the full `sparkle@marc-gardiner-plugins` form; a bare name
fails. Both repositories are private, and access uses your existing git credentials —
but Sparkle is a `github`-source plugin, and those **clone over SSH by default**. If the
install fails with `Permission denied (publickey)` while your `gh` CLI is authenticated
over HTTPS, set `{ "env": { "CLAUDE_CODE_PLUGIN_PREFER_HTTPS": "1" } }` in
`~/.claude/settings.json` and re-run.

### Manual Installation (Development)

```bash
cc --plugin-dir /path/to/sparkle
```

After installation, run `/sparkle:init` to initialize Memory in your project.

## Plugin Structure

```
sparkle/
├── .claude-plugin/
│   └── plugin.json         # Plugin manifest
├── commands/               # slash commands
│   ├── brainstorm.md      # Conversational front-end (roadmap+plan+design)
│   ├── build.md           # TDD implementation
│   ├── c4.md              # C4 architecture documentation
│   ├── design.md          # Design decisions (Level 3-4)
│   ├── doctor.md          # Git/config health check (on-demand)
│   ├── go.md              # Single entrypoint (inference, status, cd, cleanup)
│   ├── init.md            # Memory initialization (+ `uat` / `ux` setup subcommands)
│   ├── plan.md            # Task planning (Level 2-4)
│   ├── reflect.md         # Task reflection
│   ├── research.md        # Evidence-driven research spike
│   ├── roadmap.md         # Product roadmap management
│   ├── rules-index.md     # Agent-rules index generation
│   ├── ship.md            # Archive completed task + create pull request
│   ├── task.md            # Quick task execution (Level 1)
│   └── verify.md          # Code verification (+ `uat` subcommand)
├── agents/                 # Subagent methodologies
│   ├── build-orchestrator-agent.md   # runs one /sparkle:build phase pipeline as a subagent
│   ├── build-git-setup-agent.md
│   ├── build-tdd-agent.md            # fused test-writer + coding (RED→GREEN); Iron Law on fix-loop re-entry
│   ├── build-batch-test-agent.md     # investigates then fixes a batch in one warm context
│   ├── build-verifier-agent.md       # Step 7 integration verify (test/build/lint)
│   ├── build-code-reviewer-agent.md
│   ├── build-documentation-agent.md
│   ├── c4-annotator-agent.md
│   ├── c4-backlink-agent.md
│   ├── c4-code-agent.md
│   ├── c4-component-agent.md
│   ├── c4-container-agent.md
│   ├── c4-context-agent.md
│   ├── c4-entity-aggregator-agent.md
│   ├── c4-glossary-aggregator-agent.md
│   ├── c4-verifier-agent.md
│   ├── design-architecture-agent.md
│   ├── design-uiux-agent.md
│   ├── design-algorithm-agent.md
│   ├── design-user-journey-agent.md
│   ├── reflection-agent.md
│   ├── research-academic-research.md
│   ├── research-adversarial-agent.md
│   ├── research-codebase.md
│   ├── research-deep-research-agent.md
│   ├── research-docs.md
│   ├── research-first-principles-review.md
│   ├── research-framing-agent.md
│   ├── research-oss-production.md
│   ├── research-planning-handoff.md
│   ├── research-practitioner-discourse.md
│   ├── research-synthesis-agent.md
│   ├── spec-writer-agent.md
│   ├── uat-e2e-spec-writer-agent.md
│   ├── uat-synthesizer-agent.md
│   ├── uat-ux-walker-agent.md
│   └── uat-walker-agent.md
├── context/                # Progressive context files (loaded on demand, never all at once)
│   ├── levels/                  # Level 1-4 planning / implementation / reflection / archive
│   ├── build-steps/             # Per-step detail for /sparkle:build (step3-tdd … step11-git-completion)
│   ├── init/                    # /sparkle:init sub-flows (default flow, brownfield, permissions, memory refresh, uat-init, ux-ingest)
│   ├── verify/                  # /sparkle:verify sub-flows (code-verification, uat)
│   ├── archive/                 # Superseded context kept for reference — NOT loaded by any command
│   ├── workflow-graph.md        # THE contract for the workflow graph, its ledger, and how to query it
│   ├── entry-lane.md            # THE prologue every command runs — authored once, not restated
│   ├── iron-law.md              # THE debugging discipline every fix loop runs (+ its record)
│   ├── branch-routing.md        # v2 branch routing, auto-branching, rolling admin PR
│   ├── metadata-branch-sync.md  # dedicated sparkle-metadata lane + CI auto-sync contract
│   ├── pr-conventions.md        # PR title prefixes, bodies, labels, CODEOWNERS
│   ├── git-operations.md        # commit/push/worktree mechanics
│   ├── discovery.md             # In-flight work index from git refs
│   ├── memory-manifest.md       # Canonical memory structure + drift classification (doctor C8/--normalize, init)
│   ├── slug-rules.md            # Canonical slug IDs (generation, collisions, immutability)
│   ├── context-line.md          # Persistent context line (printed by every command)
│   ├── complexity-evaluation.md # Level 1-4 scoring, routing, and per-level workflow sequence
│   ├── canonical-taxonomy.md    # Task-type vocabulary the linter enforces
│   ├── taxonomy-linter.md       # Contract for scripts/taxonomy-lint.sh (rules T-001…T-008)
│   ├── acceptance-criteria-requirements.md  # What a testable AC must contain
│   ├── phase-gates.md           # The gate each build phase must clear
│   ├── model-selection-strategy.md          # Which tier + effort each agent runs at
│   ├── subagent-dispatch.md     # Synchronous dispatch discipline (no polling, no agent IDs)
│   ├── batched-context-loading.md           # Collapse an agent's startup reads into one wave
│   ├── cacheable-prompt-layout.md           # Stable-prefix-first dispatch prompts
│   ├── output-token-discipline.md           # Terse mechanical output, delta state-tracking
│   ├── affected-test-selection.md           # Run the tests a change can affect, not the suite
│   ├── agent-rules-loading.md   # How agent-rules/ + agent-rules-index.md reach a subagent
│   ├── process-management.md    # Long-running process handling
│   ├── brainstorming.md         # /sparkle:brainstorm conversational flow
│   ├── spike-card-contract.md   # Spike research-card shape
│   ├── critique-paste-guard.md  # Handling user-pasted external critique
│   ├── observability-requirements.md
│   ├── api-rest-requirements.md
│   ├── api-graphql-requirements.md
│   ├── environment-management.md
│   ├── c4-term-extraction.md    # Per-language term extraction for c4-code
│   ├── c4-external-integrations.md          # External-integration discovery + approval gate
│   └── c4-iac-adapters.md       # IaC → container inventory adapters
├── templates/              # Memory document templates + distributed scripts
│   ├── CLAUDE-template.md
│   ├── c4-code-template.md
│   ├── c4-component-master-template.md
│   ├── c4-component-relationships-template.md
│   ├── c4-component-template.md
│   ├── c4-container-master-template.md
│   ├── c4-container-relationships-template.md
│   ├── c4-container-template.md
│   ├── c4-context-template.md
│   ├── c4-entities-template.md
│   ├── c4-glossary-template.md
│   ├── c4-index-template.md
│   ├── architecture-template.md
│   ├── base-standards-template.md   # scaffolded into agent-rules/ by /sparkle:init
│   ├── c4-manifest-template.md
│   ├── e2e-spec-template.md
│   ├── journey-template.md
│   ├── product-template.md
│   ├── sparkle-config-template.md
│   ├── standards-template.md
│   ├── spike-artifact-template.md
│   ├── spike-deep-research-pasteback-template.md
│   ├── spike-deep-research-probe-prompt-template.md
│   ├── task-template.md
│   ├── technology-template.md
│   ├── uat-config-template.md
│   ├── uat-report-template.md
│   ├── ux-patterns-template.md
│   ├── claude_hook_session_end.sh    # Session logging hook (copied to .agent-logs/ on init)
│   ├── claude_transcript_to_md.py    # Transcript→Markdown converter (copied to .agent-logs/ on init)
│   └── sparkle-probe.sh                  # Consolidated read-only env probe (run once by /sparkle:init discovery)
├── graph/
│   └── workflow-graph.yaml # THE workflow graph — lifecycle spine, validated by scripts/graph-validator.sh
├── scripts/                # Tier 0 gates (exit codes, no override flags)
│   ├── graph-validator.sh       # structural gate on the graph itself
│   ├── provenance-validator.sh  # a work item's ledger + the fail-closed transition check
│   ├── workflow-position.sh     # the GPS query behind /sparkle:go
│   ├── taxonomy-lint.sh         # T-001…T-010 over a task file; gates plan and build
│   ├── placeholder-scan.sh      # how much of a memory file is still its template (advisory)
│   ├── investigation-guard.sh   # I1…I7 over a fix loop's iteration logs; gates build Steps 6, 7, 8
│   ├── lib/taxonomy-sets.sh     # shared reader for canonical-taxonomy.md's closed sets
│   └── lib/*.awk                # shared strict-subset parsers for the graph and the ledger
├── hooks/
│   └── hooks.json          # Hook configuration
└── README.md
```

## Commands

| Command | Purpose | Complexity |
|---------|---------|------------|
| `/sparkle:go` | Start here. Works out where your work stands and what to run next. | All levels |
| `/sparkle:task` | Fix a bug or make a small change — the short path, no planning step | Level 1 only |
| `/sparkle:brainstorm` | Talk a rough idea into a task that's ready to build | All levels |
| `/sparkle:research` | Settle an open question with graded evidence before you commit to an approach | Level 2-4 / pre-planning |
| `/sparkle:roadmap` | Track what you're building and when — features, versions, releases | All levels |
| `/sparkle:plan` | Break a task into phases, each with its own acceptance criteria and tests | Level 2-4 |
| `/sparkle:design` | Explore a flagged design decision and record which option you chose, and why | Level 3-4 |
| `/sparkle:build` | Write the failing tests, then the code that passes them — one phase per run | All levels |
| `/sparkle:verify` | Check the work holds up — tests, build and lint; add `uat` to walk the journey in a browser | All levels |
| `/sparkle:reflect` | Look back at finished work and record what the next task should do differently | All levels |
| `/sparkle:ship` | Archive the finished task, promote what it taught, and open the PR | All levels |
| `/sparkle:c4` | Map the codebase as C4 architecture docs, built up from the code. Safe to re-run. | - |
| `/sparkle:rules-index` | Rebuild your agent-rules index so dispatched agents pick up recent edits | - |
| `/sparkle:init` | Set up Sparkle in this project — memory files, git config, optional browser UAT | - |
| `/sparkle:doctor` | Check git and config health, with a one-line fix for each problem found | - |

**Purpose mirrors each command's own `description:` frontmatter, which is what the slash
menu actually renders — this table is a copy, and copies drift.** It had already lost
`c4` and `rules-index` entirely before v6.0.1 restored them. Change the frontmatter
first, then this table. Removing the duplication outright is tracked in `ROADMAP.md`.

## Complexity Levels

| Level | Characteristics | Workflow |
|-------|-----------------|----------|
| **Level 1** | Bug fixes, typos, single file | `/sparkle:task` -> `/sparkle:build` -> `/sparkle:ship` |
| **Level 2** | Simple enhancements, clear requirements | `/sparkle:roadmap` -> `/sparkle:plan` -> `/sparkle:build` -> `/sparkle:ship` |
| **Level 3** | Design decisions needed, multiple components | Add `/sparkle:design` before build |
| **Level 4** | Architectural changes, multi-phase | Same as L3, mandatory archiving |

## Subagents

The plugin spawns specialized subagents for complex work:

### Build Agents
- **Build Orchestrator** - Runs one `/sparkle:build` phase pipeline (Steps 0.5–11) as a subagent, dispatching the workers below
- **Git Setup** - Worktree management
- **TDD Agent** - Writes tests (RED) then implements (GREEN) in one warm context; on fix-loop re-entry it investigates to a root cause before editing
- **Batch Test Agent** - Runs affected tests per batch in one context, investigates each failure to a root cause before editing, then fixes; observation masking + pre-generation routing
- **Verifier** - Step 7 integration verification (full test suite + build + lint), returns a structured verdict
- **Code Reviewer** - Quality gate
- **Documentation** - Memory updates

### Design Agents
- **Architecture Design** - System design
- **User Journey Design** - End-to-end user experience
- **UI/UX Design** - Design exploration
- **Algorithm Design** - Algorithmic thinking

### Research Agents
- **Research Framing Agent** - Classifies ambiguity and selects research lanes before fan-out
- **Research Lane Agents** - Academic, OSS/production, practitioner discourse, official docs, and codebase evidence gathering
- **Research Synthesis Agent** - Assigns ADOPT / BORROW / TRAP / DEFER verdicts and builds the decision surface
- **Research Adversarial / First-Principles Agents** - Challenge high-stakes ADOPTs and audit assumptions
- **Research Planning Handoff Agent** - Produces concise `/sparkle:plan` handoff context

### Other Agents
- **Reflection Agent** - Task and ecosystem evaluation

## Memory Structure

When initialized, the plugin creates:

```
.sparkle/
├── tasks/                # Per-task files (plan + live execution state)
│   └── <slug>.md         # Slug IS the task ID; full plan, roadmap, and build state
├── roadmap/              # Per-feature roadmap files
│   ├── <feat-slug>.md    # Frontmatter: version, linked_tasks, status
│   └── versions/         # One file per version, listing feature slugs
├── sparkle-config.md      # Machine-config only: version stamp + v2 git keys (metadata_branch, protected_branches, pr_target, worktree_root) + self-populating team roster
├── product.md            # Product & project context (foundation, objectives, repo structure, personas, NFRs)
├── standards.md          # Guiding principles, code organization, testing patterns, test execution
├── architecture.md       # Component structure, system architecture, design/integration patterns, C4
├── technology.md         # Tech stack, external services, API, development commands
├── agent-rules/_learned/ # Auto-learned rules (frontmatter: derived_from, evidence_count, last_validated, superseded_by)
├── creative/             # Design decision documents (<slug>-feature-type.md), written by /sparkle:design
├── research/             # /sparkle:research spike artifacts (<work-slug>-*)
├── reflection/           # Task reflection documents (<slug>-reflection.md)
├── archive/              # Completed task archives (<slug>-*.md)
└── .local/               # Gitignored advisory cache (never a truth source)
```

There are **no mutable registry files** — git carries that state: the task registry is `git ls-tree <metadata_branch> .sparkle/tasks/`, the progress timeline is `git log` on the metadata branch, and the learning timeline is `git log -- .sparkle/agent-rules/_learned/`. In-flight work lives on `feature/*`/`task/*`/`chore/*` branch tips; completed/baseline state lives on `metadata_branch`. All memory writes reach protected branches via PR only (see `context/branch-routing.md`).

## Key Features

### Progressive Context Loading
Commands load only the context files needed for the current task, minimizing token usage.

### TDD Enforcement
Tests are written before implementation. The build workflow enforces:
1. TDD Agent writes tests first and confirms they fail (RED), then implements to pass them (GREEN) — RED gates GREEN inside the agent
2. Batch Test Agents run affected tests (and fix) in batches
3. Code Reviewer approves before commit

### One Prologue, Not Fifteen

Every command runs the same entry sequence before it does anything — context line,
discovery, clean-tree gate, slug resolution, branch sync, checkout, phase gate,
agent-rules index. It is the graph's `entry.*` lane and it is authored once in
`context/entry-lane.md`; a command's own file carries only what is true of that command
and not the others. Each guard declares a `skip_when`, so a redundant guard records the
skip and does not run — an unrecorded skip is an omission, not an optimisation.

### Interruption Recovery
A work item's position is a **node id on the workflow graph**, recorded in the append-only ledger in `tasks/<slug>.md` § Workflow Provenance and committed to the task's branch. An entry with `entered` and no `completed` *is* the interruption — resumption is re-entry at that node, not a separate check. Multiple tasks can be in-progress simultaneously. The graph's seven lanes cover the whole command surface, not just work items: `spec → build → verify → learn → land` is the tracked lifecycle, while `ops` (Stage 4) gives the knowledge-generation and repo-configuration commands — `c4`, `rules-index`, `init ux`, `init`, `doctor`, `roadmap`, `init uat` — a real node each without a ledger entry, since they're task-independent and there is nothing to resume. `/sparkle:research` is the one lifecycle node that records conditionally: with a work slug it appends an entry at `spec.research`, with `--topic` it has no work file and records none. See `context/workflow-graph.md`.

### Protected-Branch Hygiene (v2)
Sparkle never commits or merges locally into a protected branch (invariant 5), backed by `hooks/protected-branch-guard.sh` as a local defense-in-depth backstop — not a replacement for GitHub branch protection, which a given consumer repo may or may not have configured. Every command runs discovery (fetch + in-flight branch index) first, refuses to operate over uncommitted memory edits, reads memory state via `git show <branch>:...`, and routes writes per `context/branch-routing.md` — feature work on `feature/<slug>`, admin operations on the rolling `chore/sparkle-admin` PR.

### Dedicated Metadata Lane (teams)
Teams can route memory bookkeeping through a fixed-name, unprotected `sparkle-metadata` branch that CI auto-syncs to the protected `pr_target` — keeping protected branches free of doc-only PR/deploy churn. Mode is derived from config; `/sparkle:init` proposes it and `/sparkle:doctor` verifies it. See `context/metadata-branch-sync.md`.

### Model Selection Strategy
Different models are used for different tasks:
- **Haiku** - Simple routing, structured tasks
- **Sonnet** - General coding, orchestration
- **Opus** - Complex planning, architecture, hard debugging

### Claude Code Coupling (the vendor seam)
Three mechanics below are Claude Code's own, not neutral plumbing — see
`docs/guiding-principles.md` Lens 3 (Isolate/Route/Declare) for the standard this
follows, and `ROADMAP.md` Phase 34 for the audit that named them.

- **`${CLAUDE_PLUGIN_ROOT}`** — an environment variable populated by Claude Code's
  plugin loader at dispatch time, pointing at the installed plugin's root directory.
  Used as a path-resolution primitive throughout `commands/`, `agents/`, and
  `context/` (455 references across 87 files, per a 2026-08-10 grep); there is no
  documented fallback or equivalent for a host without that loader convention.
- **`hooks/hooks.json`** — the `PreToolUse`, `PermissionRequest`, and `SessionEnd`
  events are Claude Code's own hook system. No other harness is known to expose an
  equivalent contract.
- **The marketplace install flow** (`claude plugin marketplace add` / `install` /
  `enable`, see Installation above) and `.claude-plugin/plugin.json` — Claude Code's
  packaging and distribution mechanism. A port to another harness needs its own
  distribution story, not a drop-in replacement for this one.

See also `context/subagent-dispatch.md` for the dispatch-scheduling seam (the
largest single one), `context/cacheable-prompt-layout.md` for the deliberate
prompt-caching trade, and `vendor/README.md` for the same class of coupling one
layer down — axe-core is bundled at package time (not fetched at runtime) as a
Claude-Code-plugin-distribution trade, not a dispatch-layer one.

## Development

**This repo dogfoods Sparkle as of 2026-08-27.** Its Memory lives in `.sparkle/` and the `/sparkle:*` workflow is available for work here. That workflow runs *on top of* this `CLAUDE.md` and [`docs/guiding-principles.md`](docs/guiding-principles.md) — they still govern how non-trivial changes to `commands/`, `agents/`, and `context/` are made, and the Git Workflow and PR conventions in this file are unchanged. The one nuance the dogfooding adds: a PR opened *by* a `/sparkle:*` command (this repo's own init and future memory-routed PRs) correctly carries that command's `[sparkle:*]` prefix; a PR you open by hand still takes a Conventional Commits prefix (see § PRs opened against this repo). New to the codebase? [`docs/technical-guide.md`](docs/technical-guide.md) is a diagram-first orientation to the workflow graph, subagent tiering, and memory/branch routing — read it before this file's Plugin Structure tree if you want the "why" before the "where." Read [`docs/guiding-principles.md`](docs/guiding-principles.md) before making non-trivial changes to `commands/`, `agents/`, or `context/`, and before any audit/analysis pass over the plugin itself (context-economy or agent-security review, a `/futures`-style structural pass, etc.). It documents the lenses used to find the issues tracked in `ROADMAP.md` (Lens 1 in Phase 11, Lens 2 in Phases 2-3, Lens 3 in Phase 33), written so they can be re-applied rather than re-derived each time.

### Project Tech Stack
- Markdown-based command definitions
- Python for session logging hooks
- Shell scripts for hook orchestration

### Adding Commands
1. Create new `.md` file in `commands/`
2. Follow existing command structure
3. Reference context files using `${CLAUDE_PLUGIN_ROOT}/context/...`

### Adding Context
1. Add to appropriate subdirectory in `context/`
2. Update commands that should load the context
3. Document in templates/CLAUDE-template.md

### Adding Agents
1. Create methodology file in `agents/`
2. Define in orchestrating command (e.g., `/sparkle:build`)
3. Update `context/model-selection-strategy.md` if needed

### Citing External Documentation

When a claim in `commands/`, `agents/`, `context/`, `docs/`, or `ROADMAP.md` rests on how an external system behaves — Claude Code's own plugin/agent/hook/skill mechanics, a language's tooling, a third-party API or spec — link the authoritative online documentation next to the claim rather than stating it from memory alone. Verify the URL actually resolves to that claim before including it; a fabricated or stale link is worse than no citation. Skip this for claims that are purely about Sparkle's own code, config, or roadmap history — those are verifiable in-repo and don't need an external source.

### Updating the Plugin

Sparkle is distributed as a `github`-source plugin (`marc-gardiner/claude-marketplace`, see Installation above). Claude Code's native update check compares the `version` field in `.claude-plugin/plugin.json` against what's installed — it does **not** diff commits. A merge to `main` is invisible to every installed copy until that field moves.

**Any PR meant to reach an installed copy must bump `version` in `.claude-plugin/plugin.json`**, following SemVer (patch = fix, minor = feature, major = breaking) — and move the change from `CHANGELOG.md`'s `[Unreleased]` section into a new dated `## [x.y.z] - YYYY-MM-DD` section in the same PR. Purely internal changes (docs, roadmap bookkeeping with no shipped behavior change) don't need a bump. Users then pick it up with `claude plugin marketplace update marc-gardiner-plugins` followed by `claude plugin update sparkle@marc-gardiner-plugins`.

### PRs opened against this repo

**Use the body shape in [`context/pr-conventions.md`](context/pr-conventions.md) § 1** — `Intent` → `Story` → `Verification`. Run the gate before publishing:

```bash
gh pr view <n> --json body -q .body > /tmp/body.md   # or the file you are about to publish
bash scripts/pr-body-guard.sh /tmp/body.md
```

Two adaptations for a PR **you** open by hand:

- **No `[sparkle:*]` title prefix** — the prefix names the opening command, so claiming one on a hand-opened PR misattributes it. Use a Conventional Commits prefix matching the lead commit (`refactor:`, `feat:`, `fix:`). A PR opened *by* a `/sparkle:*` command (the repo now dogfoods Sparkle) does carry that command's `[sparkle:*]` prefix — the attribution is then accurate.
- **`Related` names the `ROADMAP.md` phase**, not a task slug — for hand-opened PRs this repo has no task slugs.

**Verify what you published, don't assume it.** Read the body back from the API and compare it to the file you meant to publish. A PR description has already been published from the wrong file once; the "verification" was a character count, which a stale file passes just as easily as the right one.

## Templates

The `templates/` directory contains starter templates for Memory files. These are used by `/sparkle:init` when setting up new projects.

The `CLAUDE-template.md` is the main template that should be copied to a project's `CLAUDE.md` after initialization - it provides guidance to Claude Code for projects using this workflow.

---

# Sparkle Configuration
# (Added by /sparkle:init, 2026-08-27)

Everything above this line is the **plugin-authoring** view of Sparkle — how the plugin is
built, structured, and released. Everything below is the **consumer** view: how this repo's
own Memory and workflow are configured, now that it dogfoods Sparkle. Where a heading repeats
one above (Commands, Complexity Levels, Memory Structure), the version below is the operational
one for running `/sparkle:*` here.

## Memory

This project uses the **Sparkle** system for structured development and task management. All
Memory files live in `.sparkle/` at the project root. `/sparkle:go` is the single entrypoint —
it infers the next action (`status`, `continue`, `cd <slug>`, `cleanup`) from git state and is
the only command a new team member needs to know by heart; every other command documents itself
when read.

### Core Memory Files

- **`.sparkle/tasks/<slug>.md`** - Per-task file: full plan, user journey, implementation roadmap, and live execution state for one task. The slug **is** the task ID (kebab-case, derived from the task title — there are no numeric task IDs)
- **`.sparkle/sparkle-config.md`** - Machine-config only (auto-managed by `/sparkle:init`): version stamp and the v2 git keys `metadata_branch`, `protected_branches`, `pr_target`, `archive_strategy`, `worktree_root`, `sync_automation`, plus the team roster and UAT defaults. No prose
- **`.sparkle/product.md`** - Product & project context: project foundation, objectives, repository structure, key functionality, markets, personas, NFRs, and integrations
- **`.sparkle/standards.md`** - How we build and how we test: guiding principles, code organization, testing patterns, and test execution (including the test commands)
- **`.sparkle/architecture.md`** - How the system is shaped: component structure, system architecture, design and integration patterns, C4 architecture
- **`.sparkle/technology.md`** - What we build it with: technology stack, external services, API & communication, and the lint/type-check/build commands
- **`.sparkle/roadmap/<feat-slug>.md`** - One file per roadmap feature (frontmatter: `version`, `linked_tasks`, `status`); required for Level 2-4 tasks
- **`.sparkle/roadmap/versions/<version-slug>.md`** - One file per version; lists the feature slugs assigned to that version
- **`.sparkle/creative/<slug>-[feature].md`** - Design decisions, prefixed with the task slug
- **`.sparkle/reflection/<slug>-reflection.md`** - Task reviews and learnings
- **`.sparkle/archive/`** - Completed task archives (`<slug>-*.md`)
- **`.sparkle/futures-ledger.md`** - One structural reading per archived task (health score plus its components, and the files that task touched). Append-only. Written by `/sparkle:ship`; a threshold crossing opens a roadmap item, never a task
- **`.sparkle/agent-rules/`** - User-authored rule files, loaded contextually by file pattern, path, or topic; `_learned/` under it holds the rules `/sparkle:reflect` extracts
- **`.sparkle/agent-rules-index.md`** - Generated index of `agent-rules/`, written by `/sparkle:rules-index`. Regenerate it rather than hand-editing
- **`.sparkle/.local/`** - Gitignored advisory cache; never a truth source, safe to delete at any time

There are **no mutable registry files** — git itself carries that state: the task registry is
`git ls-tree <metadata_branch> .sparkle/tasks/`, the progress timeline is `git log` on
`metadata_branch`, the learning timeline is `git log -- .sparkle/agent-rules/_learned/`.
`<metadata_branch>` comes from `.sparkle/sparkle-config.md` (here: `main`).

### Git Rules (v2)

Three invariants govern every memory interaction:

1. **No commits to protected branches.** All memory writes happen on a routed branch (`feature/<slug>`, `task/<slug>`, `chore/sparkle-admin`, ...) and reach a protected branch via PR.
2. **Memory reads use `git show <branch>:...`, never the local working tree.** (Exception: a file the command is itself about to write, inside the active checkout it was routed to.)
3. **Sparkle refuses to run with uncommitted memory edits.** If `git status --porcelain -- .sparkle/` is non-empty, commands HALT until you commit or stash.

Full routing table (which file bucket flows to which branch/PR): `${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`.

**Sparkle-opened PRs here** carry the `[sparkle:*]` prefix that names the opening command
(`[sparkle:init]`, `[sparkle:feature]`, ...). This is the one place it is correct — it is a
real sparkle command doing the opening. PRs a human opens by hand still follow § PRs opened
against this repo above (Conventional Commits prefix, no `[sparkle:*]`).

### Complexity Levels

Tasks are classified into 4 complexity levels — see `${CLAUDE_PLUGIN_ROOT}/context/complexity-evaluation.md` for the decision tree.

- **Level 1**: `/sparkle:task` → `/sparkle:build` → (optional UAT/reflect) → `/sparkle:ship`. No roadmap feature required.
- **Level 2**: `/sparkle:roadmap feature create` → `/sparkle:plan` → `/sparkle:build` → (recommended UAT) → `/sparkle:ship`.
- **Level 3**: Add `/sparkle:design` before build; **`/sparkle:verify uat`** between phase builds and E2E implementation.
- **Level 4**: Same as Level 3; mandatory archiving.

The current task's complexity level is documented in `.sparkle/tasks/<slug>.md`.

### Where everything else lives

Detail loads on demand from the files that already own it.

| Topic | Read |
|---|---|
| Workflow position, interruption recovery | `${CLAUDE_PLUGIN_ROOT}/context/workflow-graph.md` |
| Phase gates & reference integrity | `${CLAUDE_PLUGIN_ROOT}/context/phase-gates.md` |
| 12-Factor & observability requirements | `${CLAUDE_PLUGIN_ROOT}/context/observability-requirements.md` |
| Process management for parallel agents | `${CLAUDE_PLUGIN_ROOT}/context/process-management.md` |
| Model selection strategy | `${CLAUDE_PLUGIN_ROOT}/context/model-selection-strategy.md` |
| Agent-rules format & loading | `${CLAUDE_PLUGIN_ROOT}/context/agent-rules-loading.md` |
| Continuous learning (`_learned/` rules) | `/sparkle:reflect` and `/sparkle:ship` (where it's implemented) |
| Roadmap CLI reference, version lifecycle | `/sparkle:roadmap` (self-documenting) |
| C4 architecture docs, flags | `/sparkle:c4` (self-documenting) |
| UAT setup, severity rubric | `/sparkle:init uat`, `/sparkle:verify uat` (self-documenting) |