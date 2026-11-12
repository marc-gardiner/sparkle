# Sparkle

A discipline for building real software with AI coding agents, packaged as a Claude Code plugin. It takes habits good engineers already trust — tests before code, small steps a person reviews, decisions written down, evidence over confidence — and turns them into gates the agent can't skip, instead of instructions it is asked to remember.

If you've run agentic coding sessions before, you already know how they fail: context overflows past a handful of files, tests get skipped when the model is confident, decisions made on day one are gone by day three, and a crashed terminal means retracing work from scratch. Those aren't prompting problems, they're architecture problems, and prompting harder doesn't fix them. It is the difference between a sign that says "please knock" and a lock on the door.

**Why you might care:**
- **Rules that hold.** Committing to a protected branch, committing a credential, and skipping a workflow step are each blocked by a script or hook that exits non-zero — not by a request the model can forget.
- **Evidence, not assurance.** Each phase's tests, mutation score, gate verdicts, and one line for each quality dimension the project chose are written down and rendered into a one-screen trust package in the PR body, so a reviewer checks proof instead of taking "tests pass" on faith.
- **A crash costs one command.** Re-run the command: `/sparkle:build` builds the first phase not yet ticked, and `/sparkle:go` shows which tasks are done, in progress, ready or blocked, read from git.
- **Cheaper where it counts.** Each agent runs on the cheapest model that does its job well: Haiku to run and report, Opus only where the reasoning is hard. Every cost claim comes from a measured run ([how](benchmark/README.md)).
- **It learns, and says how well.** Finished work writes lessons back as rules the next task loads. How much of that learning is checked against real outcomes, rather than the model's own opinion, is stated plainly in [Honest Limits](#honest-limits).

Sparkle is about doing software engineering well, not doing more of it faster. [The Ideas Behind It](#the-ideas-behind-it) explain why it is shaped the way it is; [How It Works](#how-it-works) shows the mechanism behind each claim above.

**New here?**
- The whole pipeline on one page, lane by lane → [`docs/field-guide.html`](docs/field-guide.html) (open it in a browser)
- Using Sparkle, no engineering background assumed → [`docs/user-guide.md`](docs/user-guide.md)
- How it's built, with diagrams → [`docs/technical-guide.md`](docs/technical-guide.md)
- How Sparkle decides work is good, and proves it → [`docs/quality-in-plain-words.md`](docs/quality-in-plain-words.md)
- Contributing to Sparkle itself → [`docs/guiding-principles.md`](docs/guiding-principles.md), and how to write the docs → [`docs/writing-guide.md`](docs/writing-guide.md)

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
| **Agent security** | Is any agent trusted with more than its job needs? | Each agent is granted only the tools its job requires (the standards checker has no Edit or Write tool, though its Bash could still write a file), and a check a script can answer runs as a script that fails closed |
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
- **The whole suite is checked on Linux only.** Before each pull request it runs on Linux (in Docker) and as a subset on Windows (the test harness and the files that broke there before); the whole suite runs on Windows only when started by hand, so a Windows-only break elsewhere can stay invisible until then.
- **It supports three stacks.** They are .NET/C# (NuGet, xUnit, `.sln`/`.csproj`), TypeScript/JavaScript on Node and Bun (Vue 3, Vite, Vitest, Playwright), and Python. The per-language tables (test, build and lint commands, mutation tools, SBOM tools, C4 extraction, LLM SDK patterns) also keep rows for other stacks, such as Go, Rust, Ruby, PHP, Java/Kotlin and Swift, as a starting point. Those rows are not supported: no Sparkle test covers them (a few LLM SDK pattern checks aside), and none has run on a real project. `/sparkle:ignite` says so when the project's main language is one of them.

## How It Works

Each section below is the mechanism behind one of the claims above: a gate, a script, or a piece of state a run can't skip, rather than a convention the model is asked to remember.

### Shared State Across All Agents

Every agent—whether planning, coding, testing, or reviewing—reads from and writes to the same **`.sparkle/` folder**. This persistent knowledge base captures project context, architectural decisions, task progress, and learnings. When a coding agent implements a feature, the test writer already knows the design rationale. When you return tomorrow, where each task stands is read back from git.

```
.sparkle/
├── tasks/<slug>.md    # What we're building and why (one file per task)
├── profile.md         # What the project is and how it is built, tested and run
├── design/            # Design decisions with full reasoning
└── ...
```

### Subagent Swarms with Focused Context

Complex tasks spawn **specialized subagents**, each given only the context its job needs. Instead of one agent juggling architecture, tests, implementation, and review (and forgetting things), dedicated agents handle each concern:

Read this table as **what goes in → what comes back**. That is the contract; the model column is how much thinking it takes.

| Agent | Takes in | Hands back | Model, effort |
|-------|----------|------------|-------|
| Scout | A request + the code it touches | A proposed split into session-sized tasks (scripts measure and gate it) | Opus, medium |
| Spec Writer | The project profile + codebase | A drafted specification, each field confidence-rated | Opus, high |
| Architecture Design | A component and its constraints | 2-4 explored options and a justified decision | Opus, high |
| TDD Agent | One phase's acceptance criteria | Failing tests, then the code that passes them | Sonnet, medium |
| Verifier | A finished phase | Test, build and lint results as one verdict | Haiku, medium |
| Standards Agent | A phase's diff + the lenses pasted into its prompt | One result per lens (security, architecture, error handling, …), Blockers first | Sonnet, low |
| Adversarial Verifier | A phase's diff + its tests | Mutation score, survived-mutant locations, edge-case tests proven to catch a fault (plus fault-injection, contract or characterization tests when the diff calls for them) | Opus, high |
| E2E Walker | One journey section + a live app (or, on a first walk, the app at large) | What happened, with screenshots, console and axe-core findings (or a first draft of `ux-patterns.md` from what it saw) | Sonnet, high |
| E2E Synthesizer | Every walker's raw findings | One deduped report, findings ranked by severity | Sonnet, high |
| C4 Code | One source directory | Its functions and classes, with `file:line` references | Haiku, medium |
| C4 Component | The code-level docs | Those files grouped into logical components | Sonnet, high |
| C4 Container | The components + any IaC | What actually gets deployed, and its tech stack | Sonnet, high |
| C4 Context | The containers + personas | The system boundary, its users, its external systems | Sonnet, high |
| C4 Verifier | The C4 docs + the real source tree | Where they disagree — missing docs, stale hashes | Haiku, medium |

Each agent receives only the context it needs, maximizing the effective use of the context window while preventing cross-contamination of concerns.

### Tiered Orchestration — Cheap Glue, Expensive Where It Counts

`/sparkle:build` runs each phase in your session: the session runs the gates and the steps, and dispatches the TDD, verifier, standards and adversarial-verifier agents, each at its own tier — Haiku for mechanical run-and-report, Opus where the reasoning is hard. The session is routing and gating; the **deep reasoning happens in the specialist agents**. On a multi-phase task, start a fresh session per phase to keep its context small.

**Where the cost goes.** Orchestrator cost ≈ **turns × cached-prefix size**. An old single-loop orchestrator paid Opus rates while dragging the entire plan→design→build history forward, its re-read prefix re-billed on *every* turn; moving orchestration into a per-phase Sonnet subagent cut a pre-10.0.0 Level-3 build's **total cost by ~55%** (measured on that old setup, in a write-up since deleted; `benchmark/README.md` is how Sparkle measures now). Once the work itself moved into the specialist agents, the first measured full-pipeline run put that orchestrator agent at **14.9%** of the run, so v16.4.0 folded it back into the command for less surface and one orchestration shape instead of two (`CHANGELOG.md` 16.4.0). That gave some of the saving back: on a one-phase task the build cost 19% and 26% more than the 9.3.5 run in the fold's two measured runs, because the session's model now does the routing the Sonnet agent did. A multi-phase build has not been re-measured since.

**Trust the work, verify the artifacts.** The build session does *not* re-read code a subagent already wrote, and beyond one affected-test run (Step 7.0) it does not repeat a subagent's test runs — that re-verification was the single biggest cost sink. Instead it mechanically confirms the work *landed*: a **deterministic commit-guard script** (not an LLM judgment) catches anything written to the wrong tree or reported-but-missing from the commit; a **self-healing recovery ladder** re-dispatches the responsible agent on a miss, escalating to a human only as a last resort. (Test coverage itself is enforced by the TDD mandate and human review, not by this script — see [`docs/quality-engineering-strategy.md`](docs/quality-engineering-strategy.md).)

### Deterministic TDD Workflow

The build process follows a **strict, repeatable sequence** that enforces quality:

```
┌─────────────────────────────────────────────────────────────────┐
│                /sparkle:build (one phase per run)               │
├─────────────────────────────────────────────────────────────────┤
│  1. Git Setup       → Create worktree off the PR target         │
│  2. TDD Agent       → Write failing tests FIRST, then implement │
│  3. Verify          → Affected tests, then tests + build + lint │
│  4. Standards Agent → Your rules + the quality lenses you chose │
│  5. Adversarial     → Attacks the tests: mutation, edge cases   │
│  6. Record          → Docs, Trust Ledger, quality evidence lines│
│  7. Git Commit      → Atomic commit, checked by commit-guard.sh │
└─────────────────────────────────────────────────────────────────┘
                              ↓
                    Human reviews, then next phase
```

Tests are written before code. Code review happens before commit. No shortcuts, no "I'll add tests later."

### Quality Dimensions You Choose

Tests passing is one kind of quality. Sparkle knows 53 kinds — security, accessibility, error
handling, latency and so on, in nine families — listed in one registry
(`context/quality-registry.yaml`) with what checks each one and against which standard. A project
says which ones it holds itself to in `.sparkle/quality.md`: `enforce`, `advise` (reported, never
blocks), `off`, or `n/a` with a reason. `/sparkle:ignite` proposes the file from what the project is
(a UI, an API, a model call, package dependencies), recommending every dimension it can check that
fits and can be read now, as `advise` (or `enforce` if you choose), and listing the rest as "needs X first"
(an allow-list, a coverage or eval command, a browser walk). It writes the file only if you say yes. With no file, you get the defaults:
14 dimensions enforced and 3 advised, the checks the build has always run.

```
.sparkle/quality.md ──► spec: an acceptance criterion for each dimension you raised
                    ──► build: the standards agent gets one lens per dimension that applies
                    ──► each phase: one evidence line per dimension (measured, threshold, result)
                    ──► CI: an optional workflow that runs the same test, build and lint commands
                    ──► the sparkle profile: how far each dimension is from its target,
                        in the trust package and /sparkle:go status
```

A dimension nothing checked shows up as "not covered", never as a pass. On an existing codebase,
ignite also notices tools you already have (a coverage config, Dependabot, a linter, an OpenAPI
document), stops proposing those dimensions, and ends by showing your first profile with that list
beside it. One yes-or-no check, `scripts/quality-profile.sh --verdict`, says whether every enforced
dimension meets its target with a fresh reading; it can be run as a CI step.

### Progressive Context Disclosure

Sparkle never loads everything at once. Commands start lean and **pull in context only when needed**:

- **Task that drops spec?** Tests first, then the same checks a spec task gets (verifier, standards, adversarial), in one pass, no planning framework
- **Design task?** Load architecture patterns, design methodologies
- **Test failing?** Load the debugging discipline (`context/iron-law.md`): find the root cause, then fix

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

Rules use frontmatter to declare **when** they apply (file globs, directory paths, or topic keywords) and **how important** they are (priority levels for conflict resolution). When a coding agent starts work, it checks the index, loads only the matching rules, and follows them throughout implementation. The standards agent, the adversarial verifier, and the other subagents do the same.

The system includes safety validation that rejects non-development instructions and prompt injection attempts, plus context load monitoring that warns when too many rules match the same files. See [Agent Rules Examples](docs/agent-rules-examples.md) for ready-to-use templates.

### Agent-Drafted Specifications

Planning a feature shouldn't mean answering a barrage of questions. Sparkle's **Spec Writer Agent** reads the project profile (what it is for, its principles, layout, testing and stack) and the codebase, then drafts a concrete specification — invocation method, success criteria, acceptance criteria, scope boundaries — all in one pass. You review and approve instead of filling in a form.

The agent is **honest about uncertainty**. Each field gets a confidence rating (HIGH/MEDIUM/LOW). When confidence is low — "three possible locations for this button" — the agent flags exactly which questions need design exploration, making the options stage faster and more focused when it does run.

```
Before:  Orchestrator asks "WHERE does the user start?" → you answer → "WHAT do they click?" → you answer → ...
After:   Agent reads context, drafts spec → you review → "looks good" or "change X"
```

Model routing follows Scout's graph: each task carries the `model` it was assigned, and the human approved it with the rest of the graph. That `model` is for the agents that implement the task; the Spec Writer always runs on Opus, its own setting.

### Continuous Learning Across Tasks

Every task teaches something. Sparkle's **continuous learning system** automatically extracts actionable patterns from what each task recorded and stores them as agent rules that improve future work.

At `/sparkle:close`, the learning step reads the capture that `/sparkle:verify` wrote and proposes terse, scoped rules for `.sparkle/agent-rules/_learned/`. `/sparkle:reflect` does the same with its reflection. The rules go on one rolling pull request, `chore/sparkle-learning`, never on the task's own PR. You read them there. A rule takes effect when you merge that PR. After that, it flows through the same pipeline as your own rules: each task picks it up at its next Sparkle command, when the rule's globs, paths or topics match the task.

```
.sparkle/agent-rules/_learned/
├── error-handling.md        # "Validate API response shape before destructuring"
├── testing-patterns.md      # "Mock HTTP at adapter layer, not inside business logic"
└── api-design.md            # "Use cursor-based pagination for endpoints >100 items"
```

**Design principles:**
- **Concise**: Each rule is a 1-line directive. Context links to the reflection document.
- **Consolidate-first**: New learnings amend existing topic files, and overlapping files are merged. A file over 15 bullets is pruned back to 10.
- **Safe**: Auto-generated rules start at `low` priority, so your own rules win a conflict. A learning marked high-stakes starts at `high`. Every rule is reviewed in the learning PR before it reaches an agent.
- **Matched**: every learned rule has a glob, path or topic. `scripts/rules-index.sh` fails on one that has none, because no task would ever get it.
- **Self-pruning**: A bullet seen only once is removed 90 days after its task closed, unless it is marked high-stakes. A rule confirmed 3 times is promoted to `medium`.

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

### The Plan Is the Tracker

Scout's plan is what you track, and every state a task can be in is read from git, so
nothing records it by hand. `/sparkle:go` reads it from `scripts/scout-ready.sh`, one row
per task (columns abridged here):

```
add-auth-login     done          model and tokens from its close-out
add-auth-session   in-progress   feat/add-auth-session · its owner · build phase 2/3
add-auth-badge     closed        PR open, waiting on the merge
add-auth-reset     ready
add-auth-lockout   blocked       blocked_by add-auth-session
```

A task is done when its close-out is on the metadata branch, in progress while its branch
exists, closed once `/sparkle:close` has opened its PR (not done until it merges), ready when every task it is blocked by is done. Sparkle keeps no record of where a
half-finished run stopped: terminal crash, session timeout, network hiccup — run the
command again. `/sparkle:build` builds the first phase not yet ticked, and a phase only
starts once the one before it is approved. Claude Code's own `/resume` also picks a
session up where it left off.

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

# Step 3: Enable it (if the install already did, this prints "already enabled" -- that is fine)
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
> Sparkle is a `github`-source plugin, and Claude Code **clones those over SSH whenever an
> SSH key on your machine signs in to GitHub**, even when your `gh` CLI is authenticated
> over HTTPS ([Claude Code docs](https://code.claude.com/docs/en/plugins/install#add-a-private-marketplace)).

**Notes on the commands above:**

- **Use the full `sparkle@marc-gardiner-plugins` form for `enable`.** A bare
  `claude plugin enable sparkle` has failed with *"not found in any editable settings
  scope"*; the full name always works.
- **`enable` does not verify the plugin is installed.** On Claude Code 2.1.317 it reported
  `✔ Successfully enabled` for a plugin that was never installed, and `✘ Failed … already
  enabled` for one that was fine — so check `claude plugin list`, not the enable output.
- **Scope**: omit `--scope project` for user scope, so `/sparkle:*` works in every
  project. Add it only when you want Sparkle limited to one repo.
- Both repositories are private. Access works through your existing git
  credentials — `gh auth login` or an SSH key in `ssh-agent`.

### Manual Installation (Development)

For local development or testing:

```bash
# Run Claude Code with the plugin directory
claude --plugin-dir /path/to/sparkle
```

### Initialize Your Project

After installation, set up Sparkle in your project:

```bash
# In Claude Code, in your project directory
/sparkle:ignite
```

The `/sparkle:ignite` command will:
- Detect if your project is new or existing
- Discover your tech stack and architecture (for existing projects)
- Write one project profile, `.sparkle/profile.md` (purpose, principles, layout, testing, stack, commands), from what the code and your own docs say, and ask you about each gap instead of guessing
- Add the Sparkle block to your `CLAUDE.md`
- Propose a quality topology (`.sparkle/quality.md`) and a CI workflow, writing each only if you say yes
- Commit them: directly on an unprotected branch, or through a `chore/sparkle-init` PR (labelled `sparkle:ignite`) on a protected one.
  **Merge that PR before your first task** — until then, other commands can't see the Sparkle files.

### First Task

```bash
# Start with your idea — talk it into a spec, and Scout splits it into tasks
/sparkle:spec "a way for users to export their data"

# A quick fix you can say in a sentence — Scout sizes it and builds it
/sparkle:build "Fix the null pointer in user service"
```

---

## Workflow Summary

Every request starts the same way. **Scout** reads the code the request touches, measures it, and
splits the work into a graph of tasks, each sized to finish inside one session. You review the
graph, edit it if you want, and approve it; it is saved in the roadmap feature file so the next
session picks up the next task. A request that comes out as one task with every quality step kept and `verify` kept
has nothing left to approve, so it is saved without a question and you are shown the steps it will run. Each task lists the steps it keeps and the steps it drops, with a
reason for every drop, and a dropped quality step (tests first, verifier, standards, adversarial) or a dropped `verify`
is shown in its own marked row so you cannot approve it by accident. Which command starts a task follows from the steps it keeps:

```
request ──► Scout ──► you approve the graph ──► one task at a time:

  drops spec (small, no open design question): /sparkle:build <slug> → /sparkle:verify → /sparkle:close
  keeps spec:                                  /sparkle:spec <slug> → /sparkle:build
                                               → /sparkle:verify → /sparkle:close

  /sparkle:reflect is an optional deeper look between verify and close.
```

`/sparkle:go` tells you which task is ready next. These two paths are the [ideas above](#the-ideas-behind-it)
applied to scope: the depth of the workflow matches the measured size of the task, not a guess.

A task that drops spec has no phases: `/sparkle:build` runs it in one pass. It runs the quality steps
the task keeps — the TDD agent and one affected-test run, then the verifier (which
also runs the spec check below, when the project set a Story Complete `universe_path`), the
standards agent and the adversarial verifier — then commits. `/sparkle:build "<request>"` goes
further: it runs Scout first, and when the request comes out as one task that drops spec and keeps
every quality step and `verify`, it builds it at once. Scout can drop a quality step for a task, with a
reason you approve with the graph; a step with no reason is run. After the commit,
`scripts/commit-guard.sh` checks that each kept step's agent was dispatched, and the commit does not
count until it passes.

A task that keeps spec starts at `/sparkle:spec <slug>`. When a task has an open decision, `/sparkle:spec`
runs its options stage first: it lays out the options, you choose, and the choice is recorded.

---

## Detailed Workflow

### Scout's Graph

Scout has a model half and a script half. The model (`scout-agent`, Opus, read-only) traces the
request to the files, callers and tests it touches and proposes a split. The scripts do the
counting: `scripts/scout-measure.sh` measures each task's files in tokens, and
`scripts/scout-graph-check.sh` refuses a graph with a missing field, a loop, a task over its
context budget (40% of the window by default), a task with no `type` (`feat`, `fix`, `refactor`, and the rest of the Conventional Commits types, which name its `<type>/<slug>` branch), a number that does not match a fresh
measurement, or a step a task drops without a one-line reason. It also holds the success criteria to account: the
feature's criteria are numbered (`SC-1`, ...), each task names the ones it `covers`, and a criterion no task
covers is refused (rule G17; the rules run G1 to G17). An open design question becomes its own task, ahead
of the tasks that need its answer; that task keeps only `spec` and `close`. `scripts/scout-ready.sh` reads where every task stands from git — done when its
close-out document is on the metadata branch, in progress (with its owner and the step it is at)
when its branch exists — so nothing has to be kept up to date by hand.

### Commands

| Command | Purpose | Tasks |
|---------|---------|-------|
| `/sparkle:go` | Start here. Works out where your work stands and what to run next. | All |
| `/sparkle:ignite` | Set up Sparkle in this project — its files, git config, optional CI | - |
| `/sparkle:roadmap` | Track what you're building and when — features, versions, releases | All |
| `/sparkle:spec` | Shape work before it is built: an idea into a feature spec, a question into graded evidence, or one task into its spec | keep spec |
| `/sparkle:build` | Write the failing tests, then the code that passes them. Takes a task slug, or a request that Scout sizes first | All |
| `/sparkle:c4` | Map the codebase as C4 architecture docs, built up from the code. Safe to re-run. | Optional, in its own session, on large brownfield codebases |
| `/sparkle:verify` | Run the finished work the way a user would — a browser for a web app, the real command for anything else | All |
| `/sparkle:reflect` | Look back at finished work and record what the next task should do differently | All |
| `/sparkle:close` | Close out the finished task, promote what it taught, and open the PR | All |
| `/sparkle:doctor` | Check git and config health, with a one-line fix for each problem found | - |

### Command Details

Each command's steps, flags and an example are in the [user guide, section 8](docs/user-guide.md#8-complete-command-reference). Each command's own file in `commands/` is the exact definition.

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
2. Every command rebuilds the index first if it is stale
3. Subagents load matching rules based on files they touch
4. Higher priority rules win on conflicts

**Index validation:**
- Warns on context overload (too many rules matching same files)
- Lists rules that match the same token (**Pattern Overlaps**), ordered by priority for the reading agent to resolve
- **Rejects unsafe rules** (non-dev instructions, prompt injection)

See `docs/agent-rules-examples.md` for example rules.

### State Management

Sparkle records no position for a task; where it is comes from git (see **The Plan Is
the Tracker** above). Multiple tasks can be in progress at once, each on its own branch.

Every command runs the same prologue first — context line, discovery, version check, clean-tree gate,
slug, sync, branch, phase gate, rules index — written down once in
`context/preflight.md`. A step that does not apply to an invocation (a read-only command
needs no clean-tree check) is simply not run.

---

## Installation Guide

### Prerequisites

- Claude Code CLI installed
- Python 3.x (for the close-out's usage lines)
- Git initialized in your project
- `gh` CLI, authenticated (`gh auth login`) — `/sparkle:ignite` and `/sparkle:close` open PRs with it and stop without it
- `jq` and bash — the hooks read their input with `jq`. Without it, every `git commit` and `git push` you make from Claude Code is blocked until you install it (`/sparkle:doctor` C20 says how)

Sparkle's scripts make a few outbound calls (your git remote, GitHub, and package and vulnerability data). [docs/network-calls.md](docs/network-calls.md) lists each one, what it sends and where.

### Install

Install and set up are in [Quick Start](#quick-start): the three `claude plugin` commands, then `/sparkle:ignite` in your project. If the install fails on `Permission denied (publickey)`, see the note under [Installation from GitHub](#installation-from-github).

### What Gets Created

After running `/sparkle:ignite`, your project will have:

```
your-project/
├── .sparkle/            # Created by /sparkle:ignite
│   ├── tasks/              # Per-task files (plan + live state; slug IS the ID)
│   ├── roadmap/            # Per-feature files
│   │   └── versions/       # Per-version files
│   ├── sparkle-config.md   # Machine-config only: version stamp + v2 git keys
│   ├── profile.md          # The project profile: what it is and how it is built, tested and run
│   ├── quality.md          # Optional: the quality dimensions you hold the project to
│   ├── agent-rules/        # User-supplied + auto-learned rules
│   │   └── _learned/       # Auto-generated rules from captures and reflections, merged from the learning PR (frontmatter carries effectiveness metadata)
│   ├── design/             # Design decision documents (/sparkle:spec)
│   ├── research/           # Options analyses (/sparkle:spec research)
│   ├── reflection/         # Captures (/sparkle:verify) and reflections (/sparkle:reflect)
│   ├── completed/          # Completed task close-out docs (/sparkle:close)
│   └── .local/             # Gitignored advisory cache
└── ...your existing files
```

### Where Worktrees Live

Sparkle keeps each task's worktree under one directory per project (default `~/sparkle-wt/<repo-slug>/`; to put yours elsewhere, write one path in the gitignored `.sparkle/.local/worktree_root`). `git worktree list` shows the paths; remove a finished one with `git worktree remove <path>`.

For an always-on Claude Code status line showing context-window usage (percent, tokens, model), see the opt-in tooling in `tools/context-status-line/`.

### Updating the Plugin

To update to a newer version ([CLI reference](https://code.claude.com/docs/en/plugins/cli-reference#plugin-update)):

```bash
# If installed from GitHub (shell commands, not slash commands)
claude plugin marketplace update marc-gardiner-plugins
claude plugin update sparkle@marc-gardiner-plugins

# If using manual installation
cd /path/to/sparkle
git pull
```

After updating, run `/sparkle:ignite` in your project to refresh Sparkle files and other project-level files. Every command except `/sparkle:ignite` and `/sparkle:doctor` stops when your project's Sparkle files are from an older major version (minor and patch differences, and pre-release stamps, never stop a command); the session-logging scripts stay in the plugin and update with it.

---

## Developer Guide

### Plugin Structure

Every command, agent, script and context file is listed once, in
[`CLAUDE.md`](CLAUDE.md#plugin-structure). It is the single place that lists them, so a second
copy here would go stale.

### Adding commands, context files, agents and rules

[`CLAUDE.md`](CLAUDE.md#development) has the steps for adding a command, a context file or an
agent, for running the tests, and for the version bump a change needs to reach installed copies.
[`docs/writing-guide.md`](docs/writing-guide.md) says how to write the docs.

### Contributing

1. Fork the repository
2. Create a branch named `type/short-description`: `git checkout -b feat/my-feature`
3. Make changes following the style guide
4. Run the test files your change touches with `bash tests/pr-checks.sh --filter <pattern>` (they run in a Linux container; see [`tests/README.md`](tests/README.md)), and test with a real project (see [`CLAUDE.md` § Development](CLAUDE.md#development)
   for the PR body gate and the version-bump rule)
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