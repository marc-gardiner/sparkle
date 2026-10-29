# Sparkle

A discipline for building real software with AI coding agents, packaged as a Claude Code plugin. It takes habits good engineers already trust — tests before code, small steps a person reviews, decisions written down, evidence over confidence — and turns them into gates the agent can't skip, instead of instructions it is asked to remember.

If you've run agentic coding sessions before, you already know how they fail: context overflows past a handful of files, tests get skipped when the model is confident, decisions made on day one are gone by day three, and a crashed terminal means retracing work from scratch. Those aren't prompting problems, they're architecture problems, and prompting harder doesn't fix them. It is the difference between a sign that says "please knock" and a lock on the door.

**Why you might care:**
- **Rules that hold.** Committing to a protected branch, committing a credential, and skipping a workflow step are each blocked by a script or hook that exits non-zero — not by a request the model can forget.
- **Evidence, not assurance.** Each phase's tests, mutation score, and gate verdicts are written down and rendered into a one-screen trust package in the PR body, so a reviewer checks proof instead of taking "tests pass" on faith.
- **A crash costs one command.** Position is recorded as it goes; re-run the command and it resumes where it stopped.
- **Cheaper where it counts.** A measured **55% cost reduction** on a multi-phase feature build with no quality drop ([how](docs/orchestrator-cost-findings.md)).
- **It learns, and says how well.** Finished work writes lessons back as rules the next task loads. How much of that learning is checked against real outcomes, rather than the model's own opinion, is stated plainly in [Honest Limits](#honest-limits).

Sparkle is about doing software engineering well, not doing more of it faster. [The Ideas Behind It](#the-ideas-behind-it) explain why it is shaped the way it is; [How It Works](#how-it-works) shows the mechanism behind each claim above.

**New here?**
- The whole pipeline on one page, lane by lane → [`docs/field-guide.html`](docs/field-guide.html) (open it in a browser)
- Using Sparkle, no engineering background assumed → [`docs/user-guide.md`](docs/user-guide.md)
- How it's built, with diagrams → [`docs/technical-guide.md`](docs/technical-guide.md)
- Contributing to Sparkle itself → [`docs/guiding-principles.md`](docs/guiding-principles.md)

## Contents

- [The Ideas Behind It](#the-ideas-behind-it)
- [Honest Limits](#honest-limits)
- [How It Works](#how-it-works)
- [Quick Start](#quick-start)
- [Workflow Summary](#workflow-summary)
- [Detailed Workflow](#detailed-workflow)
- [Installation Guide](#installation-guide)
- [Developer Guide](#developer-guide)
- [License](#license)
- [Support](#support)

---

## The Ideas Behind It

Building software with AI agents is powerful, but naive approaches hit walls quickly. Sparkle's answer is a small set of ideas, each one a question it keeps asking of its own design. They are written down in full, with how to check each one holds, in [`docs/guiding-principles.md`](docs/guiding-principles.md).

**The shape of the harness follows the work, not the data.** The topography of a harness should be informed by your product ontology, but driven by user workflows and failure modes. The things a product is about tell you what the nouns are. They don't tell you where a command, an agent, or a gate belongs. That comes from how a person actually moves through the work (`spec → build → verify → learn → land`) and where the work actually breaks. A gate earns its place by a failure it prevents.

Six lenses keep that honest:

| Idea | The question it keeps asking | What it means for you |
|------|------------------------------|-----------------------|
| **Context economy** | Does the model hold only what it needs right now? | Commands load small files on demand and work goes to fresh-context subagents, so bills stay lower and agents stay on the problem in front of them |
| **Agent security** | Is any agent trusted with more than its job needs? | Each agent is granted only the tools its job requires (the standards checker can read but not edit), and a check a script can answer runs as a script that fails closed |
| **Vendor neutrality** | Where do we lean on one vendor's quirks, and have we said so? | The Claude Code dependencies are named and kept behind a few seams, so a future change is a read, not a rediscovery |
| **Reviewer load** | What does this make a person check that a script could have checked? | A claim should arrive with the command that settles it, and the PR trust package is held to one screen so it actually gets read |
| **Prose craft** | Does every sentence in a prompt earn its place? | Instructions are shorter and sharper, which is what makes a model follow them (mostly of interest if you contribute) |
| **Compounding** | Does the next run go better, and is that checked against reality? | Lessons flow back into the next task, and the harness says which of its verdicts rest on an observation and which on the model's own opinion |

Four earlier choices sit underneath: commands are markdown rather than code, context loads progressively, work is delegated to subagents, and tests come first. The reasons are in [Founding choices](docs/guiding-principles.md#founding-choices).

## Honest Limits

A discipline that hides where it is weak isn't one. What Sparkle does not do:

- **It works with Claude Code only.** The plugin loader, hooks, and marketplace are Claude Code's own. The dependency is a deliberate trade, named in [`CLAUDE.md`](CLAUDE.md#claude-code-coupling-the-vendor-seam), not an accident.
- **Tests-first doesn't prove the tests are good.** It proves they exist and failed before the code. The adversarial verifier's mutation checks close part of that gap; the rest is in [`docs/quality-engineering-strategy.md`](docs/quality-engineering-strategy.md).
- **Deciding what to build, and whether it worked, leans on model judgment.** The gates around running code (tests fail, then pass; build; lint; commit integrity) rest on something that actually ran. Splitting work into tasks is half script now — Scout's token budgets are measured, not guessed — but judging a spec mostly isn't yet. [Lens 6](docs/guiding-principles.md#lens-6--compounding-ground-close-label) tracks the gap.
- **CI checks POSIX only.** A Windows-only break can stay invisible until someone runs the suite under Git Bash by hand.

## How It Works

Each section below is the mechanism behind one of the claims above: a gate, a script, or a piece of state a run can't skip, rather than a convention the model is asked to remember.

### Shared State Across All Agents

Every agent—whether planning, coding, testing, or reviewing—reads from and writes to the same **`.sparkle/` folder**. This persistent knowledge base captures project context, architectural decisions, task progress, and learnings. When a coding agent implements a feature, the test writer already knows the design rationale. When you return tomorrow, Claude knows exactly where you left off.

```
.sparkle/
├── tasks/<slug>.md    # What we're building and why (one file per task)
├── standards.md       # How we build and how we test
├── architecture.md    # How the system is shaped
├── technology.md      # What we build it with
├── creative/          # Design decisions with full reasoning
└── ...
```

### Subagent Swarms with Focused Context

Complex tasks spawn **specialized subagents** that work in parallel with laser-focused context. Instead of one agent juggling architecture, tests, implementation, and review (and forgetting things), dedicated agents handle each concern:

Read this table as **what goes in → what comes back**. That is the contract; the model column is how much thinking it takes.

| Agent | Takes in | Hands back | Model |
|-------|----------|------------|-------|
| Spec Writer | Product context + codebase | A drafted specification, each field confidence-rated | Sonnet / Opus |
| Architecture Design | A component and its constraints | 2-4 explored options and a justified decision | Opus |
| TDD Agent | One phase's acceptance criteria | Failing tests, then the code that passes them | Sonnet |
| Batch Test Agent | One batch of failing tests | The same tests, passing, plus what the root cause was | Sonnet → Opus |
| Standards Agent | A phase's diff | Blocker rule / security / architecture violations | Sonnet |
| Adversarial Verifier | A phase's diff + its tests | Mutation score, survived-mutant locations, edge-case tests proven to catch a fault | Opus |
| E2E Walker | One journey section + a live app | What happened, with screenshots, console and axe-core findings | Sonnet |
| E2E Synthesizer | Every walker's raw findings | One deduped report, findings ranked by severity | Sonnet |
| E2E Spec Writer | A passing run's confirmed selectors and steps | A framework-agnostic E2E test spec | Haiku |
| UX Walker | A live app URL | A first draft of `ux-patterns.md` from what it saw | Sonnet |
| C4 Code | One source directory | Its functions and classes, with `file:line` references | Haiku |
| C4 Component | The code-level docs | Those files grouped into logical components | Sonnet |
| C4 Container | The components + any IaC | What actually gets deployed, and its tech stack | Sonnet |
| C4 Context | The containers + personas | The system boundary, its users, its external systems | Sonnet |
| C4 Annotator | The finished C4 docs | `architecture.md` and `technology.md`, cross-referenced | Haiku |
| C4 Verifier | The C4 docs + the real source tree | Where they disagree — missing docs, stale hashes | Haiku |

Each agent receives only the context it needs, maximizing the effective use of the context window while preventing cross-contamination of concerns.

### Tiered Orchestration — Cheap Glue, Expensive Where It Counts

`/sparkle:build` is a **thin dispatcher**: it spends only ~2 turns on your session model, then hands the entire per-phase pipeline to a **Sonnet `build-orchestrator-agent`**, which in turn dispatches the TDD, code-review, and integration-verifier subagents one tier deeper (nested subagents). The orchestration — the high-volume *mechanical glue* — runs on Sonnet with a **fresh, small context per phase**, while the expensive top-level model barely participates and the **deep reasoning still happens in the specialist agents** (Opus where it matters, e.g. architecture).

**Why this is dramatically cheaper.** Orchestrator cost ≈ **turns × cached-prefix size**. The old single-loop orchestrator paid Opus rates while dragging the entire plan→creative→build history forward — its re-read prefix ballooned into the hundreds of thousands of tokens, re-billed on *every* turn. Running orchestration in a per-phase subagent attacks both factors at once: the **Sonnet rate (~0.6× Opus)** and a **fresh context** that never accumulates prior-phase cruft. Measured on a Level-3 feature build, this cut **total cost by ~55%** with no loss of quality — see [`docs/orchestrator-cost-findings.md`](docs/orchestrator-cost-findings.md) for the measurement.

**Trust the work, verify the artifacts.** The orchestrator does *not* re-read code or re-run tests a subagent already completed — that re-verification was the single biggest cost sink. Instead it mechanically confirms the work *landed*: a **deterministic commit-guard script** (not an LLM judgment) catches anything written to the wrong tree or reported-but-missing from the commit; a **self-healing recovery ladder** re-dispatches the responsible agent on a miss, escalating to a human only as a last resort. (Test coverage itself is enforced by the TDD mandate and human review, not by this script — see [`docs/quality-engineering-strategy.md`](docs/quality-engineering-strategy.md).)

### Deterministic TDD Workflow

The build process follows a **strict, repeatable sequence** that enforces quality:

```
┌─────────────────────────────────────────────────────────────────┐
│                     /sparkle:build (one iteration/phase)         │
├─────────────────────────────────────────────────────────────────┤
│  1. Git Setup      → Create worktree, branch from main          │
│  2. TDD Agent      → Write failing tests FIRST, then implement   │
│  3. Batch Test Agent → Run affected tests + fix per batch        │
│  4. Standards Agent → Rules / security / architecture gate       │
│  5. Adversarial Verifier → Attacks the tests (mutation + edges)  │
│  6. Documentation  → Update Sparkle files with learnings                │
│  7. Git Commit     → Atomic commit with full context            │
└─────────────────────────────────────────────────────────────────┘
                              ↓
                    Human reviews, then next phase
```

Tests are written before code. Code review happens before commit. No shortcuts, no "I'll add tests later." This isn't bureaucracy—it's how you ship reliable software with AI assistance.

### Progressive Context Disclosure

Sparkle never loads everything at once. Commands start lean and **pull in context only when needed**:

- **Fast task?** One TDD agent and the affected tests, no planning framework
- **Design task?** Load architecture patterns, creative methodologies
- **Test failing?** Escalate to Opus with debugging context

This two-tier system (minimal commands + detailed context files) means faster execution, lower token costs, and agents that stay focused on the current problem.

### Project-Specific Agent Rules

Every team has coding standards, security requirements, and architectural conventions that AI agents should follow. Instead of repeating these instructions every session, Sparkle lets you define them once as **agent rules** that get loaded automatically based on the files being touched:

```
.sparkle/agent-rules/
├── typescript.md         # Loaded when working on .ts/.tsx files
├── testing.md            # Loaded when writing tests
└── auth-module.md        # Loaded when touching src/auth/
```

The directory starts empty — `/sparkle:ignite` scaffolds no default rule file. Add one only for a convention the model keeps getting wrong; see [`docs/agent-rules-examples.md`](docs/agent-rules-examples.md).

Rules use frontmatter to declare **when** they apply (file globs, directory paths, or topic keywords) and **how important** they are (priority levels for conflict resolution). When a coding agent starts work, it checks the index, loads only the matching rules, and follows them throughout implementation. The test writer, code reviewer, and other subagents do the same.

The system includes safety validation that rejects non-development instructions and prompt injection attempts, plus context load monitoring that warns when too many rules match the same files. See [Agent Rules Examples](docs/agent-rules-examples.md) for ready-to-use templates.

### Agent-Drafted Specifications

Planning a feature shouldn't mean answering a barrage of questions. Sparkle's **Spec Writer Agent** reads your product brief, system patterns, tech stack, and codebase, then drafts a concrete specification — invocation method, success criteria, acceptance criteria, scope boundaries — all in one pass. You review and approve instead of filling in a form.

The agent is **honest about uncertainty**. Each field gets a confidence rating (HIGH/MEDIUM/LOW). When confidence is low — "three possible locations for this button" — the agent flags exactly which questions need design exploration, making the creative phase faster and more focused when it does run.

```
Before:  Orchestrator asks "WHERE does the user start?" → you answer → "WHAT do they click?" → you answer → ...
After:   Agent reads context, drafts spec → you review → "looks good" or "change X"
```

Model routing follows Scout's graph: each task carries the `model` it was assigned, and the human approved it with the rest of the graph.

### Continuous Learning Across Tasks

Every task teaches something. Sparkle's **continuous learning system** automatically extracts actionable patterns from task reflections and stores them as agent rules that improve future work.

After `/sparkle:reflect`, the Pattern Extraction step reads the reflection document and writes terse, topic-scoped rules to `.sparkle/agent-rules/_learned/`. These rules flow through the same pipeline that human-authored rules use — no special handling needed. Every subagent picks them up automatically.

```
.sparkle/agent-rules/_learned/
├── error-handling.md        # "Validate API response shape before destructuring"
├── testing-patterns.md      # "Mock HTTP at adapter layer, not inside business logic"
└── api-design.md            # "Use cursor-based pagination for endpoints >100 items"
```

**Design principles:**
- **Concise**: Each rule is a 1-line directive. Context links to the reflection document.
- **Consolidate-first**: New learnings amend existing topic files. Hard cap of 10 files.
- **Safe**: Auto-generated rules start at `low` priority — never override your rules.
- **Self-pruning**: Unreinforced rules expire after 90 days. Validated rules get promoted.

### Multi-Phase Implementation with Human Gates

Large features are broken into **discrete phases with mandatory human review** between each. Each phase is a **vertical slice** — it cuts through every layer the feature touches, so it produces something a person can actually use:

```
Feature: User Authentication
├── Phase 1: One user logs in and reaches a page,
│            against one hardcoded credential       → Review → ✓   ← the steel thread
├── Phase 2: Real credential store, replacing the stub → Review → ✓
├── Phase 3: Sessions and refresh                   → Review → (you are here)
└── Phase 4: Password reset, lockout, remaining paths
```

Phase 1 is deliberately narrow and end-to-end rather than complete-and-horizontal. Go deep before you go wide: a schema-then-service-then-UI split can only be reviewed as scaffolding, and nothing can be run, tested against a real journey, or shown to anyone until the last phase lands.

Each phase produces a working, tested increment and the evidence behind it. You approve each phase against its acceptance criteria using that evidence, not by reading plans. Bad decisions get caught early, not after 2000 lines of generated code.

### Crash-Resilient State Tracking

Every command enters a **node on the workflow graph** — seven lanes cover the whole
command surface, not just the build lifecycle: `spec → build → verify → learn → land`
tracks a work item from intake to shipped PR, and `ops` covers the commands that
generate knowledge about the codebase or configure the repo (`c4`,
`rules-index`, `ignite ux`, `ignite`, `doctor`, `roadmap`, `ignite e2e`). A command that
advances a work item records its node as an append-only entry on that task's file
(`tasks/<slug>.md` § Workflow Provenance, committed to the task's branch). Terminal
crash? Session timeout? Network hiccup? Just run the command again—Sparkle re-enters
the node that never completed and **resumes from exactly where it stopped**.

`ops` commands are task-independent — no slug, no task file — so they enter a
real node but write no ledger entry; there is nothing to resume because there is no
task to resume against. The distinction is *has a work item*, not *read vs. write*:
`/sparkle:c4` and `/sparkle:ignite` both write real files and still record nothing.
`/sparkle:research` sits on either side depending on how it is invoked — with a work
slug it records an entry, with `--topic` it has no work file and records none.

```yaml
provenance:
  - node: build.build
    entered: 2026-08-15T09:44:05Z      # no `completed` — this IS the interruption
```

An entry with `entered` and no `completed` is the resumption signal, so nothing has to
track a separate "can resume" flag and get it wrong. `/sparkle:go` reads it back to you:

```
fix-auth  ·  build.build  (7 of 16)
→ Build this phase — failing tests first, then the code that passes them, then review, then commit.
  (entered but not completed — this is where the run was interrupted; resume here)
```

---

## Quick Start

### Installation from GitHub

Sparkle is distributed through the `marc-gardiner-plugins` marketplace. Add the
marketplace once, then install:

```bash
# Step 1: Add the marketplace (one-time setup)
claude plugin marketplace add marc-gardiner/claude-marketplace

# Step 2: Install the plugin
claude plugin install sparkle@marc-gardiner-plugins

# Step 3: Enable it (install does NOT auto-enable)
claude plugin enable sparkle@marc-gardiner-plugins
```

Then **restart Claude Code** — commands register at startup. Verify with
`claude plugin list`; you want `sparkle@marc-gardiner-plugins` showing `✔ enabled`.

> **If step 2 fails with `git@github.com: Permission denied (publickey)`** — add this
> to `~/.claude/settings.json` and re-run:
>
> ```json
> { "env": { "CLAUDE_CODE_PLUGIN_PREFER_HTTPS": "1" } }
> ```
>
> Sparkle is a `github`-source plugin, and those **clone over SSH by default** even
> when your `gh` CLI is authenticated over HTTPS. The setting is read fresh by each
> `claude` invocation, so no restart is needed for it to take effect.

**Notes on the commands above:**

- **Use the full `sparkle@marc-gardiner-plugins` form for `enable`.** A bare
  `claude plugin enable sparkle` fails with *"not found in any editable settings scope."*
- **`enable` does not verify the plugin is installed.** It reports
  `✔ Successfully enabled` after writing a config flag, whether or not anything is on
  disk — so check `claude plugin list`, not the enable output.
- **Scope**: omit `--scope project` for user scope, so `/sparkle:*` works in every
  project. Add it only when you want Sparkle limited to one repo.
- Both repositories are private. Access works through your existing git
  credentials — `gh auth login` or an SSH key in `ssh-agent`.

### Manual Installation (Development)

For local development or testing:

```bash
# Run Claude Code with the plugin directory
cc --plugin-dir /path/to/sparkle
```

### Initialize Your Project

After installation, set up Sparkle in your project:

```bash
# In Claude Code, in your project directory
/sparkle:ignite
```

**That's it!** The `/sparkle:ignite` command will:
- Detect if your project is new or existing
- Discover your tech stack and architecture (for existing projects)
- Create the `.sparkle/` directory with all tracking files

### First Task

```bash
# Any change, small or large — Scout sizes it and splits it into tasks
/sparkle:task "Fix the null pointer in user service"

# Not sure what you want yet? Talk it through first
/sparkle:brainstorm
```

---

## Workflow Summary

Every request starts the same way. **Scout** reads the code the request touches, measures it, and
splits the work into a graph of tasks, each sized to finish inside one session. You review the
graph, edit it if you want, and approve it; it is saved in the roadmap feature file so the next
session picks up the next task. Each task has a route:

```
request ──► Scout ──► you approve the graph ──► one task at a time:

  fast (≤3 files, no open design question):   /sparkle:task <slug> → /sparkle:ship
  full:                                       /sparkle:plan <slug> → (/sparkle:design) → /sparkle:build
                                              → (/sparkle:verify e2e) → /sparkle:reflect → /sparkle:ship
```

`/sparkle:go` tells you which task is ready next. These routes are the [ideas above](#the-ideas-behind-it)
applied to scope: the depth of the workflow matches the measured size of the task, not a guess.

On the fast route there is no separate build step: `/sparkle:task`'s default fast path runs one
TDD agent and one affected-test run inline — plus the spec check below, when the project
set a Story Complete `universe_path` — so implementation has already happened when the
command returns. `/sparkle:task --full` hands off to `/sparkle:build` instead.

---

## Detailed Workflow

### Scout's Graph

Scout has a model half and a script half. The model (`scout-agent`, Opus, read-only) traces the
request to the files, callers and tests it touches and proposes a split. The scripts do the
counting: `scripts/scout-measure.sh` measures each task's files in tokens, and
`scripts/scout-graph-check.sh` refuses a graph with a missing field, a loop, a task over its
context budget (40% of the window by default), or a number that does not match a fresh
measurement. An open design question becomes its own task, ahead of the tasks that need its
answer. `scripts/scout-ready.sh` reads where every task stands from git — done when its
close-out document is on the metadata branch, in progress (with its owner and the step it is at)
when its branch exists — so nothing has to be kept up to date by hand.

### Commands

| Command | Purpose | Route |
|---------|---------|-------|
| `/sparkle:go` | Entrypoint — infers the next action from git state and names the next ready task; `status`, `continue`, `cd <slug>`, `cleanup` | All |
| `/sparkle:brainstorm` | Talk an idea into an approved design, then a Scout graph | All |
| `/sparkle:ignite` | Set up Sparkle for a project | - |
| `/sparkle:ignite e2e` | E2E configuration setup (one-time) | - |
| `/sparkle:ignite ux` | Scaffold ux-patterns.md (template + optional live walk) | - |
| `/sparkle:task` | Scout a request into tasks, or start a fast task | fast |
| `/sparkle:roadmap` | Manage features, their graphs, and versions | All |
| `/sparkle:plan` | Plan one full task | full |
| `/sparkle:research` | Evidence-driven research for high-ambiguity decisions | full / pre-planning |
| `/sparkle:design` | Design exploration | design tasks |
| `/sparkle:build` | TDD implementation (one phase) | full |
| `/sparkle:c4` | C4 architecture documentation (Code → Component → Container → Context) | Recommended after /sparkle:ignite on large brownfield codebases |
| `/sparkle:reflect` | Task reflection and analysis | All |
| `/sparkle:ship` | Close out task + open PR | All |
| `/sparkle:verify` | Ad-hoc verification; `--taxonomy` lints a task spec | All |
| `/sparkle:verify e2e` | Browser-driven end-to-end verification | full (after build) |
| `/sparkle:rules-index` | Rebuild the agent-rules index so dispatched agents see recent edits | - |
| `/sparkle:doctor` | Git/config health check (on-demand) | - |

### Command Details

#### `/sparkle:brainstorm`
Turns an idea into an approved design through a guided, one-question-at-a-time conversation, then runs Scout on that design to split it into tasks.

It loads saved knowledge up front (`product.md`, `standards.md` incl. Guiding Principles, `technology.md`, agent rules including `_learned/`, the roadmap, the c4 glossary, prior tasks/archives) to ground its questions and the final design.

On approval — and only on approval — it writes two things through the rolling `chore/sparkle-admin` PR:
- `.sparkle/creative/<feat-slug>-design.md` — the agreed design, which `/sparkle:plan` later hands the **Spec Writer Agent** as its approved-design block, so each task's spec does not re-argue it
- `.sparkle/roadmap/<feat-slug>.md` — Scout's graph of tasks, once you approve it

No task file is written yet; each task's file is written when that task starts. Ends with the next ready task.

#### `/sparkle:ignite`
Sets up Sparkle for a new or existing project. For existing codebases, spawns explorer agents to discover tech stack, architecture, and patterns.

**Creates:**
```
.sparkle/
├── tasks/             # Per-task files (plan + live execution state; slug IS the ID)
├── roadmap/           # Per-feature roadmap files + versions/
├── sparkle-config.md  # Machine-config only: version stamp + v2 git keys
├── product.md         # Product & project context (foundation, objectives, personas, NFRs)
├── standards.md       # Guiding principles, code organization, testing, test execution
├── architecture.md    # Component structure, system architecture, patterns, C4
├── technology.md      # Tech stack, external services, API, dev commands
└── .local/            # Gitignored advisory cache
```

There is no mutable registry file — the task list is `git ls-tree <metadata_branch> .sparkle/tasks/`, and in-flight work is discovered from `feature/*`/`task/*` branches.

#### `/sparkle:task ["request" | task-slug]`
With a request, runs Scout and saves the approved graph; if the graph is one fast task, carries straight on and does it. With a task slug, starts that fast task from its graph. A full task starts at `/sparkle:plan <slug>` instead.

#### `/sparkle:roadmap [subcommand]`
Manages the product roadmap with versions and features.

```bash
/sparkle:roadmap                              # View roadmap
/sparkle:roadmap feature create [name]        # Create feature (runs Scout)
/sparkle:roadmap feature scout [feat-slug]    # Re-split a feature whose graph is out of date
/sparkle:roadmap feature move FEAT-001 v1.0   # Assign to version
/sparkle:roadmap version create v1.0.0        # Create version
/sparkle:roadmap version activate v1.0.0      # Start working on version
/sparkle:roadmap version release v1.0.0       # Lock version as released
```

#### `/sparkle:plan`
Plans one full task from a Scout graph. Writes the task file, spawns the **Spec Writer Agent** to draft the specification and its acceptance criteria from product context and the codebase, then plans the tests and the order of the work. It does not re-scope the task — Scout already sized it to one session.

#### `/sparkle:research`
Runs a multi-source research run before planning or implementation. The command frames ambiguity first, fans out only the relevant research lanes, grades evidence, synthesizes ADOPT / BORROW / TRAP / DEFER verdicts, challenges high-stakes ADOPTs, and writes planning-ready artifacts to `.sparkle/research/`.

**Subagents:**
- **Research Framing Agent** (Sonnet) — classifies ambiguity and proposes activated lanes before fan-out
- **Research lane agents** (Sonnet) — academic, OSS/production, practitioner discourse, official docs, and codebase/internal evidence gathering
- **Research Synthesis Agent** (Opus) — assigns verdicts, Decision Register entries, Known/Unknown maps, and MVEs
- **Research Adversarial / First-Principles agents** (Opus) — challenge high-stakes ADOPTs and audit assumptions
- **Research Planning Handoff Agent** (Haiku) — turns an approved options analysis into concise `/sparkle:plan` context

**Outputs:**
- `.sparkle/research/<work-slug>-<artifact-slug>-options-analysis.md`
- `.sparkle/research/<work-slug>-<artifact-slug>-handoff.md` when the user chooses the planning handoff option

#### `/sparkle:design`
Spawns specialized design agents for a design task (Scout splits one out for each open design question) or a question a plan flagged:
- **Architecture Agent** (Opus) - System design, component boundaries
- **User Journey Agent** (Opus) - End-to-end user experience design
- **UI/UX Agent** (Sonnet) - Interface design, user flows
- **Algorithm Agent** (Opus) - Performance-critical logic design

Outputs to `.sparkle/creative/[task_id]-[feature]-[type].md`

#### `/sparkle:build`
TDD implementation workflow executing **one phase at a time**:

1. **Git Setup** - Create worktree and feature branch
2. **TDD Agent** - Write tests first (RED), then implement to pass (GREEN)
3. **Batch Test Agent** - Run affected tests + fix per batch (pre-generation routing to Opus on hard failures)
4. **Standards Agent** - Rules, security, and architecture conformance gate before commit
5. **Adversarial Verifier** - Mutation-tests the diff and adds edge-case tests it proves catch a fault; survivors logged to the Trust Ledger
6. **Documentation** - Update Sparkle files
7. **Git Commit** - Commit phase changes

Each phase's evidence (tests, mutation score, survivors, gate verdicts) is written to the task file's Trust Ledger, and `/sparkle:ship` renders it into a one-screen **trust package** in the PR body.

**Story Complete spec gate (opt-in).** If your project keeps its specification as a [Story Complete](https://github.com/marc-gardiner/story-complete) universe, set `universe_path` in `.sparkle/sparkle-config.md` (`## Story Complete`). Then `/sparkle:build` refuses to start until the universe exists and `nsm-validate` is installed, every phase's integration verification runs `nsm-validate` over the universe, and `/sparkle:task`'s fast path is told to run the same check before it commits — all through `scripts/spec-gate.sh`. The fast-path check is an instruction, not enforced: Test Continuity (Phase 18b) is meant to close that gap. A problem in the spec and a broken setup are reported as different results, and both stop the work. The check proves the universe is present and internally valid, not that the tests cover it (that is Test Continuity, ROADMAP.md Phase 18b). Leave the key empty and nothing changes.

Human review required between phases for multi-phase tasks.

#### `/sparkle:verify e2e`
Drives a real Chromium instance (via the Claude-in-Chrome MCP) through a documented user journey, taking on the persona of a real user. Emits a categorized findings report and, on PASS, generates a framework-agnostic E2E test specification that the next `/sparkle:build` cycle implements.

**Subagents:**
- **E2E Walker** (Sonnet) — drives one section per spawn (`happy`, `mobile`, `negatives-<slug>`, `errors-<slug>`); injects axe-core for deterministic a11y findings; captures screenshots and confirmed selectors
- **E2E Synthesizer** (Sonnet) — applies evidence gate, dedupes, severity rubric (with low-confidence cap), runs UX-pattern conformance pass, writes the report
- **E2E Spec Writer** (Haiku — structured templating from already-vetted telemetry) — emits framework-agnostic spec on PASS

**Severity rubric:** Blocker (acceptance failure / RBAC bypass / axe critical / native dialog) → FAIL; Major (UX violations / axe serious-or-moderate) → does not gate PASS; Minor (polish / axe minor). Every finding carries mandatory evidence (screenshot, console, network, DOM, or axe violation) — empty-evidence findings are dropped at the synthesizer.

**Project-wide E2E defaults** in `.sparkle/sparkle-config.md` `## E2E`: `default_sections`, `default_skip_ux_check`, `default_environment`, `artifact_git_policy`, `e2e_required_for_archive`.

**Setup:** run `/sparkle:ignite e2e` once per project to populate `.sparkle/e2e-config.md` (base URL, persona map, auth strategy). Optionally run `/sparkle:ignite ux --scaffold` (or hand-edit) to set up `.sparkle/ux-patterns.md` for the UX-conformance pass.

**Outputs:**
- `.sparkle/e2e/e2e-[task_id].md` — findings report
- `.sparkle/e2e/spec-[task_id]-e2e.md` — framework-agnostic E2E spec (PASS only)
- `.sparkle/e2e/artifacts/<run-id>/` — screenshots, GIFs, walker JSONs

#### `/sparkle:ignite e2e`
Interview-driven setup for `/sparkle:verify e2e`. Populates `.sparkle/e2e-config.md` (base URLs, auth strategy, credential vault, persona-role → test-account map, viewport presets, parallelism cap, isolation strategy, screenshot retention). Auto-prompted by `/sparkle:ignite` (greenfield).

#### `/sparkle:ignite ux`
Scaffolds `.sparkle/ux-patterns.md` for the `/sparkle:verify e2e` UX-conformance pass. What ships today is deliberately a stub: a template scaffold (default) plus an optional single-source live walk via `--live-walk <base-url>`. Hand-written `ux-patterns.md` is a first-class supported input — teams who prefer to author by hand can skip this subcommand entirely. The full multi-source ingest (Figma + Storybook + design-doc + interview loop) is designed but unbuilt; it lives in [`docs/ux-ingest-roadmap.md`](docs/ux-ingest-roadmap.md), not in `ROADMAP.md`'s queue, so it has no scheduled position.

#### `/sparkle:c4`
Builds robust [C4 model](https://c4model.com/) architecture documentation into `.sparkle/c4/` using a bottom-up approach: walks every source directory (Code level) → synthesizes logical components (Component level) → maps to deployment topology (Container level) → distills system context with personas (Context level). Designed for **enterprise-scale brownfield codebases** where a complete file-level mapping unlocks better planning and creative decisions.

**Subagents:**
- **c4-code** (Haiku) — per-directory function/class extraction with file:line refs (parallel batches of 5)
- **c4-component** (Sonnet) — synthesizes code docs into logical components
- **c4-container** (Sonnet) — maps components to deployment units (Dockerfile / k8s / terraform / serverless), captures tech stacks and links to canonical API specs
- **c4-context** (Sonnet) — top-level personas + external systems (canonical persona source: `product.md`)
- **c4-annotator** (Haiku) — idempotently inserts `## C4 Architecture` and `## C4 References` into `architecture.md` and `technology.md` between AUTO-MANAGED markers
- **c4-verifier** (Haiku) — independent sanity check across three modes: `coverage` (every source dir has a doc), `drift` (no manifest hash drift), and `iac` (re-walks IaC and confirms each compute/stateful/messaging resource has exactly one C4 container, no double-mappings, all images traceable). Dispatched at the end of every `/sparkle:c4` run and from `/sparkle:build`'s Documentation Agent for build-time drift detection

**Idempotent**: a content-hash manifest at `.sparkle/c4/c4-manifest.md` tracks per-directory hashes (preferring `git ls-tree` on clean trees). Reruns only re-walk subtrees with changed hashes. Higher levels regenerate when their inputs change.

**Lean masters + dedicated relationship files**: at enterprise scale, master indexes (`c4-component.md`, `c4-container.md`) stay pure one-line-per-entry tables; system-wide Mermaid diagrams live in separate `c4-*-relationships.md` files and are split into primary + supporting sub-diagrams when dense. Per-container detail is always-on — every container gets its own file in `containers/`.

**Infrastructure-as-Code aware (Container level)**: the c4-container agent walks Terraform/OpenTofu, AWS CDK, Pulumi, Azure Bicep, AWS SAM, CloudFormation, raw K8s manifests, Helm charts, Kustomize overlays, docker-compose, Dockerfile, Serverless Framework, Vercel/Netlify/Fly/Render/Railway/Heroku/GAE/Amplify, plus CI workflows (for image-source cross-reference). Each compute/stateful/messaging IaC resource becomes exactly one C4 container — including managed databases, caches, and queues with no source code in the repo. Master index gains an IaC Resource column; per-container detail captures the full IaC declaration chain (Primary + Dockerfile + Helm + CI). Adapter rules live in `context/c4-iac-adapters.md` and are loaded by both the c4-container agent and the c4-verifier (the verifier does an independent IaC re-walk to cross-check).

**Beyond-API external integration detection**: `context/c4-external-integrations.md` documents discovery sources (product.md's Integration Points section, architecture.md's Integration Patterns section, technology.md's External Services section as authoritative sources) plus non-API recognition patterns: cross-account messaging (foreign-principal SQS/SNS/Pub/Sub policies), webhook receivers (API Gateway `/webhooks/*` routes, signature-verification calls like `stripe.webhooks.constructEvent`), event source mappings (Lambda EventSourceMapping, EventBridge external sources), federated identity (Cognito OIDC/SAML, external IdP issuers), file-based integrations (SFTP/S3 drops), and outbound client library indicators (`stripe`, `twilio`, `@octokit/rest`, AI vendor SDKs).

**Hand-authored content preservation**: each generated C4 doc reserves USER-MANAGED marker blocks (e.g., `<!-- USER-MANAGED-START: additional-external-integrations -->`) where hand-curated entries are preserved verbatim across regenerations. For content outside marker blocks, an approval gate detects when regeneration would remove or materially alter existing entries (per the Material-Change Taxonomy: name, type, class, integration type, direction, critical-path are material; description and source attribution are minor). Agents write proposed content to `<file>.proposed.md` + a structured diff to `<file>.pending-approval.md` and return `APPROVAL_REQUIRED`; the orchestrator prompts the user with options (accept all / reject all / inspect / per-file / defer). `--accept-all` and `--reject-all` flags bypass prompts in CI.

**Build integration**: when C4 docs exist, `/sparkle:build`'s Documentation Agent runs the c4-verifier in `drift` mode (scoped to the changed directories) and surfaces a recommendation in the build's completion signal. The build never auto-runs `/sparkle:c4`; refresh stays a user-driven decision.

**Auto-prompted** by `context/ignite/ignite-flow.md § Optional C4 Architecture Documentation (Brownfield Only)` for large brownfield projects (≥3 components OR ≥50 source files). Can be run anytime with `/sparkle:c4` (incremental refresh, default).

**Outputs:**
- `.sparkle/c4/c4-index.md` — entry point with refresh status and how-to-use guidance
- `.sparkle/c4/c4-context.md`, `c4-container.md`, `c4-component.md` — master docs per level
- `.sparkle/c4/containers/c4-container-<name>.md` — per-container detail (always-on, one file per container)
- `.sparkle/c4/components/c4-component-<name>.md` — per-component
- `.sparkle/c4/code/c4-code-<sanitized-dir>.md` — per-source-directory (the foundation)
- `.sparkle/c4/c4-manifest.md` — idempotency manifest
- `.sparkle/c4/archive/<run-id>/` — old docs for directories no longer in source

#### `/sparkle:reflect`
Post-implementation analysis after all build phases complete:
- Task implementation quality evaluation
- Claude Code ecosystem effectiveness review
- Learnings and improvement suggestions
- Build session metrics from task-scoped agent logs (`.untracked/agent-logs/claude/by-task/[task_id]/`)
- **Pattern Extraction** (continuous learning) — extracts actionable learnings into `agent-rules/_learned/` as topic-scoped rules

Output: `.sparkle/reflection/<slug>-reflection.md` + updated learned rules

#### `/sparkle:ship`
Closes out completed tasks:
- Writes a close-out document to `.sparkle/completed/`
- Consolidates the task's learnings into `agent-rules/_learned/`
- Marks the task COMPLETE
- Opens or extends the feature branch's PR to `pr_target` (never merges locally into a protected branch)

#### `/sparkle:verify`
Ad-hoc verification at any time - runs linting, tests, and validation.

#### `/sparkle:rules-index`
Indexes user-supplied agent rules from `.sparkle/agent-rules/`.

### Project-Specific Agent Rules

Supply custom instructions that agents follow based on file patterns, paths, or topics:

```
.sparkle/
├── agent-rules/                    # Your custom rules (starts empty)
│   ├── typescript.md               # globs: ["*.ts", "*.tsx"]
│   ├── testing.md                  # globs: ["*.test.*"]
│   └── auth-module.md              # paths: ["src/auth/"]
└── agent-rules-index.md            # Auto-generated index
```

**Rule file format:**
```markdown
---
name: TypeScript Standards
globs: ["*.ts", "*.tsx"]
paths: []
topics: ["typescript", "frontend"]
priority: medium  # low | medium | high | critical
---

# Your instructions here...
```

**How it works:**
1. Create rule files in `.sparkle/agent-rules/`
2. Run `/sparkle:rules-index` to generate the index
3. `/sparkle:plan`, `/sparkle:design`, `/sparkle:build` auto-check if reindex needed
4. Subagents load matching rules based on files they touch
5. Higher priority rules win on conflicts

**Index validation:**
- Warns on context overload (too many rules matching same files)
- Lists rules that match the same token (**Pattern Overlaps**), ordered by priority for the reading agent to resolve
- **Rejects unsafe rules** (non-dev instructions, prompt injection)

See `docs/agent-rules-examples.md` for example rules.

### State Management

Position is a node id on the workflow graph, recorded in the task file's append-only
`## Workflow Provenance` ledger — see **Crash-Resilient State Tracking** above for the
shape and why interruption needs no separate flag. Multiple tasks can be in-progress
simultaneously; each carries its own ledger on its own branch.

The ledger is also a *contract*: the plan commits to an itinerary, and
`scripts/provenance-validator.sh --can-enter` refuses a step the itinerary does not
permit next. See `context/workflow-graph.md`.

Every command reaches its node through the same prologue — context line, discovery,
clean-tree gate, slug, sync, branch, phase gate, rules index — modelled as the graph's
`entry.*` lane and written down once in `context/entry-lane.md`. Each guard declares a
`skip_when`, so an invocation that does not need one records the skip and moves on
rather than re-running work it cannot otherwise prove is redundant.

---

## Installation Guide

### Prerequisites

- Claude Code CLI installed
- Python 3.x (for session logging hooks)
- Git initialized in your project

### Option 1: From GitHub (Recommended)

Install the plugin using the Claude Code CLI:

```bash
# Step 1: Add the marketplace (one-time setup)
claude plugin marketplace add marc-gardiner/claude-marketplace

# Step 2: Install the plugin
claude plugin install sparkle@marc-gardiner-plugins

# Step 3: Enable it (install does NOT auto-enable; the full name is required)
claude plugin enable sparkle@marc-gardiner-plugins
```

Restart Claude Code, then confirm with `claude plugin list`. If the install fails on
`Permission denied (publickey)`, see the troubleshooting note in
[Installation from GitHub](#installation-from-github).

Then initialize in your project:

```bash
# Navigate to your project
cd /path/to/your-project

# Start Claude Code and initialize
claude
/sparkle:ignite
```

### Option 2: Manual Installation (Development)

For local development or when you want to customize the plugin:

```bash
# Clone the repository
git clone https://github.com/marc-gardiner/sparkle.git

# Run Claude Code with the plugin
cc --plugin-dir /path/to/sparkle

# Initialize in your project
/sparkle:ignite
```

### What Gets Created

After running `/sparkle:ignite`, your project will have:

```
your-project/
├── .sparkle/            # Created by /sparkle:ignite
│   ├── tasks/              # Per-task files (plan + live state; slug IS the ID)
│   ├── roadmap/            # Per-feature files
│   │   └── versions/       # Per-version files
│   ├── sparkle-config.md   # Machine-config only: version stamp + v2 git keys
│   ├── product.md          # Product & project context (foundation, personas, NFRs)
│   ├── standards.md        # Principles, code organization, testing, test execution
│   ├── architecture.md     # Component structure, architecture, patterns, C4
│   ├── technology.md       # Tech stack, external services, API, dev commands
│   ├── agent-rules/        # User-supplied + auto-learned rules
│   │   └── _learned/       # Auto-generated rules from reflections (frontmatter carries effectiveness metadata)
│   ├── creative/           # Design decision documents (/sparkle:design)
│   ├── research/           # Options analyses (/sparkle:research)
│   ├── reflection/         # Task reflection documents (/sparkle:reflect)
│   ├── completed/          # Completed task close-out docs (/sparkle:ship)
│   └── .local/             # Gitignored advisory cache
└── ...your existing files
```

### Shell Helper: `bcd`

Sparkle keeps feature worktrees under a centralized `worktree_root` (default `~/sparkle-wt/<repo-slug>/`). `/sparkle:go cd <slug>` prints the path, but a slash command can't change your shell's directory — add this helper to `~/.zshrc` / `~/.bashrc` to jump directly:

```bash
# bcd <slug> — cd to the sparkle worktree for a feature slug
bcd() { cd "$(git worktree list | awk -v s="$1" '$0 ~ s {print $1; exit}')" || echo "no worktree for $1"; }
```

For an always-on context line in your shell prompt (repo · branch · phase · in-flight count), see the opt-in tooling in `tools/context-status-line/`.

### Updating the Plugin

To update to a newer version:

```bash
# If installed from GitHub
/plugin update sparkle

# If using manual installation
cd /path/to/sparkle
git pull
```

After updating, run `/sparkle:ignite` in your project to refresh Sparkle files, session logging scripts, and other project-level files. Commands like `/sparkle:roadmap` and `/sparkle:plan` warn you when your project's Sparkle files are out of date; ignite detects outdated scripts by comparing schema versions and upgrades them automatically.

---

## Developer Guide

### Plugin Structure

The full, current breakdown — every command, agent, and context file, kept current
because it's the single place that lists them — lives in
[`CLAUDE.md`](CLAUDE.md#plugin-structure). What follows here is the top-level shape only,
so it can't go stale the way a second full copy would:

```
sparkle/
├── .claude-plugin/plugin.json  # Plugin manifest
├── commands/     # Slash command definitions — one file per command; `ignite` and `verify` carry subcommands
├── agents/       # Subagent methodologies dispatched by commands
├── context/      # Progressive context, loaded on demand — see docs/technical-guide.md §5
├── graph/        # workflow-graph.yaml — the lifecycle spine (docs/technical-guide.md §2)
├── scripts/      # Deterministic Tier 0 gates — exit codes, no override flags
├── hooks/        # PreToolUse / PostToolUse / PermissionRequest / SessionEnd hooks (hooks.json)
├── templates/    # Sparkle document templates, scaffolded by /sparkle:ignite
├── skills/       # Claude Code skills this plugin ships (e.g. benchmark-compare)
├── tools/        # Opt-in developer tooling (e.g. the context-status-line shell prompt)
├── benchmark/    # The cost/quality benchmark harness — `python benchmark/harness.py`
├── tests/        # `bash tests/run.sh` — shell suite (bash + git), then a pytest step
├── docs/         # This guide, the technical guide, the user guide, design records
├── vendor/       # Vendored third-party assets (axe-core, see License below)
├── CLAUDE.md     # Full plugin structure + contributor guidance
└── README.md     # This file
```

### Adding a New Command

1. Create `commands/[name].md`
2. Follow the standard structure:

```markdown
# [NAME] Command - Brief Description

Purpose and when to use.

---

## Entry

Run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`, then enter this
command's first node on the workflow graph. List only the deltas from the shared
prologue that are true of THIS command (a guard that skips here, a value only this
command supplies) — the prologue itself is authored once and lives in entry-lane.md,
not restated per command.

---

## Sparkle Integration

**Reads from:** [list files]
**Updates:** [list files]
**References:** [list context files]

---

## [First Action]

[Instructions]

---

## [Final Action]

[Instructions]

---

## Error Handling

[Error cases and recovery]
```

3. Reference context files with: `Read: ${CLAUDE_PLUGIN_ROOT}/context/[file].md`
4. If the command advances a work item's lifecycle (rather than being an `ops`
   query or config command), add its nodes to `graph/workflow-graph.yaml` and validate
   with `bash scripts/graph-validator.sh` — see `docs/technical-guide.md` §2 and
   `context/workflow-graph.md` before inventing a new status scheme by hand.
5. Update `templates/CLAUDE-template.md` to document the new command

### Adding Context Files

**Shared context** (`context/`):
- Used across multiple commands or agents
- Examples: `scout.md`, `git-operations.md`

**Stage-specific** (`context/stages/`):
- One file per stage of a task: `planning.md`, `reflection.md`, `closeout.md`

**Agent methodologies** (`agents/`):
- Named: `[category]-[role]-agent.md`
- Categories: build, creative, reflection
- Include full methodology, not just prompts

### Adding Subagents

1. Create methodology file in `agents/`
2. Define in orchestrating command (e.g., `/sparkle:build`)
3. Specify model selection in `context/model-selection-strategy.md`

**Model Guidelines:**

| Use Case | Model |
|----------|-------|
| Simple routing, structured tasks | Haiku |
| General coding, orchestration | Sonnet |
| Complex planning, architecture | Opus |

### Creating Agent Rules

Agent rules let you encode project-specific standards that subagents follow automatically. Rules live in `.sparkle/agent-rules/` and are indexed by `/sparkle:rules-index`.

**Rule file format:**

Each rule is a markdown file with YAML frontmatter declaring when it applies:

```markdown
---
name: TypeScript Standards
globs: ["*.ts", "*.tsx"]       # File patterns (glob syntax)
paths: ["src/components/"]     # Directory paths
topics: ["typescript", "react"] # Keywords matched against task descriptions
priority: medium               # low | medium | high | critical
---

# Your instructions here
Concrete coding standards, conventions, and requirements.
```

**Matching:** Rules are loaded when a subagent works on files matching `globs` or `paths`, or when the task description contains any of the `topics`. Multiple matching strategies can be combined in a single rule.

**Priority levels:**

| Priority | Value | Use Case |
|----------|-------|----------|
| `low` | 100 | General suggestions, optional guidelines |
| `medium` | 300 | Language/domain standards (default for most rules) |
| `high` | 500 | Project-specific overrides, base standards |
| `critical` | 900 | Security requirements, compliance, non-negotiable |

When rules conflict, higher priority wins, then the more specific pattern, then the more restrictive instruction. The generated index at `.sparkle/agent-rules-index.md` carries a **Pattern Overlaps** section — which rules match the same token, listed highest-priority-first — and the reading agent applies that resolution rule against the task at hand. The index does not itself judge whether two overlapping rules actually disagree.

**Workflow:**

1. Create `.md` rule files in `.sparkle/agent-rules/`
2. Run `/sparkle:rules-index` to validate and generate the index
3. `/sparkle:plan`, `/sparkle:design`, and `/sparkle:build` auto-reindex when rule files change
4. Subagents (coding, test writer, code reviewer) load matching rules before starting work

**Safety validation:** The indexer rejects rules containing prompt injection attempts, role hijacking, non-development content (marketing, legal, financial), safety bypass instructions, or data exfiltration patterns. Only software development instructions are accepted.

**Context load monitoring:** The indexer warns when total matching rules exceed 300 lines for a file pattern and errors above 500 lines, preventing agents from being overloaded with instructions.

For complete examples covering testing conventions, API design standards, and module-specific rules, see [`docs/agent-rules-examples.md`](docs/agent-rules-examples.md).

### Modifying Templates

Templates in `templates/` are used by `/sparkle:ignite`:

| Template | Purpose |
|----------|---------|
| `CLAUDE-template.md` | Main guidance for projects using the plugin |
| `task-template.md` | Per-task file structure (plan + live execution state) |
| `product-template.md` | Product & project context |
| `sparkle-config-template.md` | Machine-config sparkle reads (version, git keys, team, E2E, glossary, Story Complete universe) |
| `standards-template.md` | Guiding principles, code organization, testing, test execution |
| `architecture-template.md` | Component structure, system architecture, patterns |
| `technology-template.md` | Tech stack, external services, dev commands |

When modifying:
1. Keep placeholders in `[BRACKETS]`
2. Maintain section headers for parsing
3. Test with `/sparkle:ignite` on a fresh project

### Testing Changes

```bash
# 1. Create test project
mkdir /tmp/test-project && cd /tmp/test-project
git init

# 2. Run Claude Code with the plugin
cc --plugin-dir /path/to/sparkle

# 3. Test initialization
/sparkle:ignite

# 4. Test workflow
/sparkle:task Fix test task
```

### Code Style

**Command files:**
- Run the shared prologue via `## Entry` (see § Adding a New Command above) — never
  hand-roll a "Step 0: Check Prerequisites"; that's `context/entry-lane.md`'s job
- **Name the command's own remaining steps** for anything the graph doesn't already
  track as a node — a plain, descriptive heading, never a "Step N.M" prefix. A
  numeric label tells a reader nothing until they've looked it up, and it rots
  silently the moment a step gets inserted or reordered elsewhere — the
  `/sparkle:ignite` family carried this debt until 2026-09-11, when it was replaced
  with named sections. Cross-reference one by name too, in a single backtick span
  with the section sign before the heading text (same-file), or a leading
  repo-relative path before it (cross-file) — see any `§` citation in
  `context/ignite/ignite-flow.md` for the live shape — never a bare number.
  `scripts/reference-guard.sh` (R3) checks these resolve, for files listed in its
  `R3_SCOPE`; widen that list as more of the plugin adopts the convention, rather
  than converting everything in one pass
- Include decision trees as code blocks
- Provide example outputs
- Document error cases

**Context files:**
- Start with purpose statement
- Use tables for reference data
- Include concrete examples
- Keep under 500 lines when possible

### Contributing

1. Fork the repository
2. Create feature branch: `git checkout -b feature/my-feature`
3. Make changes following the style guide
4. Test with a real project
5. Submit pull request with:
   - Description of changes
   - Testing performed
   - Any breaking changes

### Architecture Decisions

Why Sparkle is shaped the way it is — markdown commands, progressive context loading, subagent
delegation, TDD enforcement, and what decides the harness's shape — is recorded in
[`docs/guiding-principles.md` § Founding choices](docs/guiding-principles.md#founding-choices),
alongside the lenses those choices are applied through.

---

## License

Sparkle is released under the [MIT License](LICENSE) — Copyright (c) 2026 Marc Gardiner.

### Third-party components

This distribution bundles one third-party component under a different license:

| Component | Version | License | Location |
|---|---|---|---|
| [axe-core](https://github.com/dequelabs/axe-core) (Deque Systems) | 4.10.2 | [MPL-2.0](https://www.mozilla.org/en-US/MPL/2.0/) | `vendor/axe.min.js` |

MPL-2.0 is file-level copyleft: it governs `vendor/axe.min.js` alone and does not
extend to the rest of Sparkle. The file is redistributed unmodified with its
original copyright notice intact. See [NOTICE](NOTICE) for the full attribution
and [`vendor/README.md`](vendor/README.md) for the refresh procedure.

## Support

- Issues: https://github.com/marc-gardiner/sparkle/issues
- Discussions: https://github.com/marc-gardiner/sparkle/discussions