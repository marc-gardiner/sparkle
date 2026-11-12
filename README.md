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

#### `/sparkle:spec`
The front door for shaping work. What you give it decides what it does:

- **Free text describing something to build** (`/sparkle:spec "<idea>"`) — a feature spec. It turns an idea into an approved design through a guided, one-question-at-a-time conversation, numbers the success criteria, then runs Scout on that design to split it into tasks, each naming the criteria it covers (`context/spec/feature-spec.md`).
- **A question to settle** (`/sparkle:spec "<question>"`, or `<topic-slug> --topic`) — research. `--mode landscape|architecture|build-vs-buy|evaluation|implementation-scope|deep` picks a depth and lane preset (the framing step still runs). See below.
- **A task slug** (`/sparkle:spec <slug>`) — the task spec for a task that keeps `spec`. See below. A feature slug asks whether you want its next ready task or a rework of the feature spec.

The feature spec loads saved knowledge up front (`profile.md`, agent rules including `_learned/`, the roadmap, the c4 glossary, prior tasks/close-outs) to ground its questions and the final design.

On approval — and only on approval — it writes two things through the rolling `chore/sparkle-admin` PR:
- `.sparkle/design/<feat-slug>-design.md` — the agreed design, which the task spec later hands the **Spec Writer Agent** as its approved-design block, so each task's spec does not re-argue it
- `.sparkle/roadmap/<feat-slug>.md` — the feature's `success_criteria:` and Scout's graph of tasks, once you approve it

No task file is written yet; each task's file is written when that task starts. Ends with the next ready task.

**The task spec** (`/sparkle:spec <slug>`) is the first stage of a task that keeps `spec`. When the task has an open decision, an options stage (`context/spec/design-options.md`) runs first: it works through each kind of decision (architecture, user journey, UI/UX, algorithm) in the spec session, shows the options, and records the one you chose in `.sparkle/design/<slug>-<feature>-<type>.md`.
- **Architecture Agent** (Opus) - System design, component boundaries
- **User Journey Agent** (Opus) - End-to-end user experience design
- **UI/UX Agent** (Sonnet) - Interface design, user flows
- **Algorithm Agent** (Opus) - Performance-critical logic design

Then it writes the task file, spawns the **Spec Writer Agent** to draft the specification and its acceptance criteria from the project profile and the codebase, plans the tests and the order of the work, and lints the result against the canonical taxonomy. For each quality dimension `quality.md` raises, the spec needs an acceptance criterion naming what checks it, or `n/a` with a reason. It does not re-scope the task — Scout already sized it to one session. A task that drops `spec` is not specced: run `/sparkle:build <slug>`.

**Research** (a question, or `--topic`) runs a multi-source research run before planning or implementation (`context/spec/research.md`). The session frames ambiguity first, then fans out only the relevant research lanes, grades evidence, synthesizes ADOPT / BORROW / TRAP / DEFER verdicts, challenges high-stakes ADOPTs, and writes planning-ready artifacts to `.sparkle/research/`. On a task slug it feeds that task's spec.

**Subagents:**
- **Research lane agent** (Sonnet) — one lane per dispatch: academic, OSS/production, practitioner discourse, or official docs; a deep-research probe runs the same agent at high effort
- **Explore** (built-in, Sonnet) — the codebase/internal lane
- **Research Synthesis Agent** (Opus) — assigns verdicts, Decision Register entries, Known/Unknown maps, and MVEs
- **Research Challenge Agent** (Opus) — challenges high-stakes ADOPTs and audits assumptions

**Outputs:**
- `.sparkle/research/<work-slug>-<artifact-slug>-options-analysis.md`
- `.sparkle/research/<work-slug>-<artifact-slug>-handoff.md` when the user chooses the planning handoff option: a short summary of the analysis for the task spec, written by the command itself; `/sparkle:spec <work-slug>` hands it to the Spec Writer

#### `/sparkle:ignite`
Sets up Sparkle for a new or existing project. For existing codebases it lists the project's own docs with a script, then sends two explorers: one reads the code (commands, layout, testing, stack), one digests the docs (purpose, principles, architecture). It shows what it found and what it did not, and asks you per gap: point it at a file, tell it, or say it does not exist. Open gaps become one roadmap item (`profile-gaps.md`), and so do the places where your docs disagree with the code (`doc-drift.md`).

It takes no arguments. Browser E2E setup and `ux-patterns.md` are not ignite's job: `/sparkle:verify` asks for them on its first browser walk. Its offers (the quality topology and CI workflow, the Story Complete gate) are each acted on only if you say yes. It does not run C4: on a large brownfield codebase its summary names `/sparkle:c4` as an optional next step, for its own session.

It runs at Sonnet, medium effort whatever model your session uses, and its explorers run there too. It ends by pointing you at `/sparkle:spec "<your idea>"`.

**Creates** (it also adds a Sparkle block to `CLAUDE.md`, `.sparkle/.local/` and `.untracked/` to `.gitignore`; a folder under `.sparkle/` appears when its first file is written):
```
.sparkle/
├── tasks/             # Per-task files (plan + live execution state; slug IS the ID)
├── roadmap/           # Per-feature roadmap files + versions/
├── sparkle-config.md  # Machine-config only: version stamp + v2 git keys
├── profile.md         # The project profile: purpose, personas, principles, architecture, layout, testing, stack, commands, known failures, and where each answer came from
├── quality.md         # Optional: the quality dimensions you hold the project to
└── .local/            # Gitignored advisory cache
```

There is no mutable registry file — the task list is `git ls-tree <metadata_branch> .sparkle/tasks/`, and in-flight work is discovered from `<type>/*` branches.

#### `/sparkle:roadmap [subcommand]`
Manages the product roadmap with versions and features.

```bash
/sparkle:roadmap view                         # View roadmap (view v1.0.0 shows one version)
/sparkle:roadmap feature create [name] [description]   # Create feature (runs Scout)
/sparkle:roadmap feature scout [feat-slug]    # Re-split a feature whose graph is out of date
/sparkle:roadmap feature update [feat-slug] [description]   # Update feature metadata
/sparkle:roadmap feature move add-auth v1.0   # Assign to version
/sparkle:roadmap version create v1.0.0        # Create version
/sparkle:roadmap version activate v1.0.0      # Activate version (freezes its features)
/sparkle:roadmap version release v1.0.0       # Lock version as released
```

#### `/sparkle:build`
TDD implementation. It takes a task slug, or a quoted request (`/sparkle:build "<request>"`, with `--slug <slug>` to name it), which Scout sizes first; a request that is one task, drops spec and needs no approval is built at once. A task that keeps spec runs **one phase at a time**, as below. A task that drops spec runs the quality steps it keeps (tests first, verifier, standards, adversarial) in one pass: no phases and no phase approval.

1. **Git Setup** - Create a worktree and the task's `<type>/<slug>` branch
2. **TDD Agent** - Write tests first (RED), then implement to pass (GREEN)
3. **Affected tests, then the Verifier** - One run of the tests the change can affect; a failure goes back to the TDD Agent's fix loop (at the model and effort Scout set for the task). Then the Verifier runs the tests once more as the authoritative run, plus build and lint (affected tests only: the full suite runs once at `/sparkle:verify`, or here in the last phase when the task drops verify), and lists any command your CI workflows run that it did not (a report, not a gate)
4. **Standards Agent** - Checks the diff against your rules and the lenses your quality topology turns on (security, architecture, error handling and the rest) before commit
5. **Adversarial Verifier** - Mutation-tests the diff and adds edge-case tests it proves catch a fault, plus fault-injection, contract or characterization tests when the diff calls for them; survivors logged to the Trust Ledger
6. **Documentation** - Update Sparkle files
7. **Git Commit** - Commit phase changes

Other flags: `--ci-repair` repairs a failing pull-request check (up to 3 attempts; `/sparkle:go` offers it when a task's checks fail), `--fresh` forces a fetch.

Each phase's evidence (tests, mutation score, survivors, gate verdicts, and one line per quality dimension) is written to the task file's Trust Ledger, and `/sparkle:close` renders it into a one-screen **trust package** in the PR body.

**Story Complete spec gate (opt-in).** If your project keeps its specification as a [Story Complete](https://github.com/marc-gardiner/story-complete) universe, set `universe_path` in `.sparkle/sparkle-config.md` (`## Story Complete`). Then `/sparkle:build` refuses to start until the universe exists and `nsm-validate` is installed, and every phase's integration verification runs `nsm-validate` over the universe — all through `scripts/spec-gate.sh`. A one-pass build whose graph dropped the verifier is told to run the same check itself before it commits; that instruction is not enforced. A problem in the spec and a broken setup are reported as different results, and both stop the work. The check proves the universe is present and internally valid, not that the tests cover it (that is Test Continuity, ROADMAP.md Phase 18b). Leave the key empty and nothing changes.

Each dimension's evidence is written by its cadence: per-phase, per-pr and per-push checks are read at build; latency (cadence `verify`) is written `pending` and filled at `/sparkle:verify`; nightly, weekly and release checks are written `skipped — runs <cadence>, not per phase`, and their readings come from the scheduled workflows. Eval-based dimensions run only the cases tagged `phase` at build; a nightly job runs the full set.

Human review required between phases for multi-phase tasks.

#### `/sparkle:verify`
The one verify job, and a required stage of every task. It takes a task slug or a journey id; the browser options are `--sections csv`, `--skip-ux-check`, `--max-tabs N` and `--persona-override role=email,...`. Lint, type, build and the tests a phase affects run inside `/sparkle:build`; the taxonomy lint runs in `/sparkle:spec`. Verify owns the **full test suite**, run once before it starts the app. A project with no user-journey document gets its real entry point run instead (the command or request recorded under `### Run` in `profile.md`) and the task's user-visible acceptance criteria checked against what comes back; the same report is written either way. A run that does not FAIL ends by writing a short capture of how the task went (`.sparkle/reflection/<slug>-capture.md`), which `/sparkle:close` needs. For a web app it drives a real Chromium instance (via the Claude-in-Chrome MCP) through a documented user journey, taking on the persona of a real user. Emits a categorized findings report and, on PASS, writes a framework-agnostic E2E test specification; no Sparkle command turns it into tests yet.

**Subagents:**
- **E2E Walker** (Sonnet) — drives one section per spawn (`happy`, `mobile`, `negatives-<slug>`, `errors-<slug>`); injects axe-core for deterministic a11y findings; saves screenshots and records confirmed selectors. On a project's first browser walk, a second dispatch in draft mode walks the app at large and drafts `ux-patterns.md`
- **E2E Synthesizer** (Sonnet) — applies evidence gate, dedupes, severity rubric (with low-confidence cap), runs UX-pattern conformance pass, writes the report

**Severity rubric:** Blocker (acceptance failure / RBAC bypass / axe critical / native dialog) → FAIL; Major (UX violations / axe serious-or-moderate) → does not gate PASS; Minor (polish / axe minor). Every finding carries mandatory evidence (screenshot, console, network, DOM, or axe violation) — empty-evidence findings are dropped at the synthesizer.

**Project-wide E2E defaults** in `.sparkle/sparkle-config.md` `## E2E` (added by verify's first-walk setup; absent until then): `default_sections`, `default_skip_ux_check`, `default_environment`, `artifact_git_policy`.

**Setup:** there is no setup command. The first browser walk in a project with no `.sparkle/e2e-config.md` asks the setup questions itself (base URL, persona map, auth strategy; `context/verify/e2e-init.md`) and writes the file. If there is no `.sparkle/ux-patterns.md`, that walk also sends the E2E Walker through the live app in draft mode and drafts one (`context/verify/ux-ingest.md`) for the UX-conformance pass on the next walk. Hand-write either file first and verify will not ask or draft over it.

**Outputs:**
- `.sparkle/e2e/e2e-<slug>.md` — findings report
- `.sparkle/reflection/<slug>-capture.md` — the capture (not written on FAIL)
- `.sparkle/e2e/artifacts/<run-id>/` — walker JSONs and DOM snapshots (screenshots are saved by the Chrome tool at paths it chooses; the walker JSONs record them)

#### `/sparkle:c4`
Builds [C4 model](https://c4model.com/) architecture documentation into `.sparkle/c4/` using a bottom-up approach: walks every source directory (Code level) → synthesizes logical components (Component level) → maps to deployment topology (Container level) → distills system context with personas (Context level, written by the `/sparkle:c4` session itself from the container docs: top-level personas and external systems, with `profile.md` as the canonical persona source). Designed for **enterprise-scale brownfield codebases** where a complete file-level mapping unlocks better planning and design decisions.

**Subagents:**
- **c4-code** (Haiku) — per-directory function/class extraction with file:line refs (parallel batches of 5)
- **c4-component** (Sonnet) — synthesizes code docs into logical components
- **c4-container** (Sonnet) — maps components to deployment units (Dockerfile / k8s / terraform / serverless), captures tech stacks and links to canonical API specs
- **c4-glossary-aggregator** (Haiku) — merges the terms the code-level docs extracted into `c4-glossary.md`
- **c4-backlink** (Haiku) — writes the parent/child cross-references between the docs
- **c4-verifier** (Haiku) — independent sanity check with six modes: `coverage` (every source dir has a doc), `drift` (no manifest hash drift), `iac` (re-walks IaC and confirms each compute/stateful/messaging resource has exactly one C4 container, no double-mappings, all images traceable), `lifecycle`, `glossary`, and `full` (all of them). Dispatched in `full` mode at the end of every `/sparkle:c4` run.

**Flags**: `--refresh`, `--refresh-from <level>`, `--scope <path>`, `--levels csv`, `--exclude <pattern>`, `--max-parallel-walkers N`, `--no-glossary`, `--no-backlink`, `--dry-run`, `--accept-all`, `--reject-all` (`commands/c4.md` § Step 0).

**Idempotent**: a content-hash manifest at `.sparkle/c4/c4-manifest.md` tracks per-directory hashes (preferring `git ls-tree` on clean trees). Reruns only re-walk subtrees with changed hashes. Higher levels regenerate when their inputs change.

**Lean masters + dedicated relationship files**: at enterprise scale, master indexes (`c4-component.md`, `c4-container.md`) stay pure one-line-per-entry tables; system-wide Mermaid diagrams live in separate `c4-*-relationships.md` files and are split into primary + supporting sub-diagrams when dense. Per-container detail is always-on — every container gets its own file in `containers/`.

**Infrastructure-as-Code aware (Container level)**: the c4-container agent walks Terraform/OpenTofu, AWS CDK, Pulumi, Azure Bicep, AWS SAM, CloudFormation, raw K8s manifests, Helm charts, Kustomize overlays, docker-compose, Dockerfile, Serverless Framework, Vercel/Netlify/Fly/Render/Railway/Heroku/GAE/Amplify, plus CI workflows (for image-source cross-reference). Each compute/stateful/messaging IaC resource becomes exactly one C4 container — including managed databases, caches, and queues with no source code in the repo. Master index gains an IaC Resource column; per-container detail captures the full IaC declaration chain (Primary + Dockerfile + Helm + CI). Adapter rules live in `context/c4-iac-adapters.md` and are loaded by both the c4-container agent and the c4-verifier (the verifier does an independent IaC re-walk to cross-check).

**Beyond-API external integration detection**: `context/c4-external-integrations.md` documents discovery sources (the profile's External systems and Architecture sections as authoritative sources) plus non-API recognition patterns: cross-account messaging (foreign-principal SQS/SNS/Pub/Sub policies), webhook receivers (API Gateway `/webhooks/*` routes, signature-verification calls like `stripe.webhooks.constructEvent`), event source mappings (Lambda EventSourceMapping, EventBridge external sources), federated identity (Cognito OIDC/SAML, external IdP issuers), file-based integrations (SFTP/S3 drops), and outbound client library indicators (`stripe`, `twilio`, `@octokit/rest`, AI vendor SDKs).

**Hand-authored content preservation**: each generated C4 doc reserves USER-MANAGED marker blocks (e.g., `<!-- USER-MANAGED-START: additional-external-integrations -->`) where hand-curated entries are preserved verbatim across regenerations. For content outside marker blocks, an approval gate detects when regeneration would remove or materially alter existing entries (per the Material-Change Taxonomy: name, type, class, integration type, direction, critical-path are material; description and source attribution are minor). Agents write proposed content to `<file>.proposed.md` + a structured diff to `<file>.pending-approval.md` and return `APPROVAL_REQUIRED`; the orchestrator prompts the user with options (accept all / reject all / inspect / per-file / defer). `--accept-all` overwrites without asking; `--reject-all` never overwrites and leaves the `.proposed.md` and `.pending-approval.md` files for you to reconcile (both skip the prompt, for CI).

**Build integration**: none. `/sparkle:build` does not check C4 docs for drift; re-run `/sparkle:c4` when you want them refreshed.

**Run on its own.** `/sparkle:ignite` never runs it. For a large brownfield project (3 or more rows in the profile's `## Layout` table, or 50 or more source files) ignite's summary names it as an optional next step. Run it anytime with `/sparkle:c4` (incremental refresh, default); it runs at Sonnet, medium effort.

**Outputs:**
- `.sparkle/c4/c4-index.md` — entry point with refresh status and how-to-use guidance
- `.sparkle/c4/c4-context.md`, `c4-container.md`, `c4-component.md` — master docs per level
- `.sparkle/c4/containers/c4-container-<name>.md` — per-container detail (always-on, one file per container)
- `.sparkle/c4/components/c4-component-<name>.md` — per-component
- `.sparkle/c4/code/c4-code-<sanitized-dir>.md` — per-source-directory (the foundation)
- `.sparkle/c4/c4-container-relationships.md`, `c4-component-relationships.md` — the system-wide diagrams, kept out of the master indexes
- `.sparkle/c4/c4-glossary.md` — ubiquitous-language glossary
- `.sparkle/c4/c4-manifest.md` — idempotency manifest
- `.sparkle/c4/archive/<run-id>/` — old docs for directories no longer in source

#### `/sparkle:reflect`
Optional deeper look after all build phases complete. `/sparkle:verify` already writes a short capture of how the task went; reflect goes further:
- Task implementation quality evaluation
- Each guardrail miss traced to its cause and a proposed correction (Sparkle Corrections)
- Learnings and structural observations, read from the task file, the E2E report and task-scoped agent logs (`.untracked/agent-logs/claude/by-task/<slug>/`)

Output: `.sparkle/reflection/<slug>-reflection.md`, on the task branch. Then reflect proposes the reflection's learnings as rules on the rolling learning PR, the same one `/sparkle:close` adds to. You can run it before or after close.

#### `/sparkle:close`
Closes out completed tasks. Needs `/sparkle:verify` to have run (its capture is on the branch), or Scout's graph to have dropped `verify` with a reason a human approved:
- Writes a close-out document to `.sparkle/completed/`
- Proposes the capture's learnings as rules on the rolling `chore/sparkle-learning` PR, with the task's Sparkle findings file, and says when they reach other tasks
- Marks the task COMPLETE
- Opens or extends the task branch's PR to `pr_target` (never merges locally into a protected branch), titled `<type>(<slug>): …`, with the trust package and the sparkle profile in its body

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
- Python 3.x (for the optional session logging hook and the close-out's usage lines)
- Git initialized in your project
- `gh` CLI, authenticated (`gh auth login`) — `/sparkle:ignite` and `/sparkle:close` open PRs with it and stop without it
- `jq` and bash — the hooks read their input with `jq`. Without it, every `git commit` and `git push` you make from Claude Code is blocked until you install it (`/sparkle:doctor` C20 says how)

Sparkle's scripts make a few outbound calls (your git remote, GitHub, and package and vulnerability data). [docs/network-calls.md](docs/network-calls.md) lists each one, what it sends and where.

### Option 1: From GitHub (Recommended)

Install the plugin using the Claude Code CLI:

```bash
# Step 1: Add the marketplace (one-time setup)
claude plugin marketplace add marc-gardiner/claude-marketplace

# Step 2: Install the plugin
claude plugin install sparkle@marc-gardiner-plugins

# Step 3: Enable it (if the install already did, this prints "already enabled" -- that is fine)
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
claude --plugin-dir /path/to/sparkle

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

The full, current breakdown — every command, agent, and context file, kept current
because it's the single place that lists them — lives in
[`CLAUDE.md`](CLAUDE.md#plugin-structure). What follows here is the top-level shape only,
so it can't go stale the way a second full copy would:

```
sparkle/
├── .claude-plugin/plugin.json  # Plugin manifest
├── commands/     # Slash command definitions — one file per command
├── agents/       # Subagent methodologies dispatched by commands
├── context/      # Progressive context, loaded on demand — see docs/technical-guide.md §5
├── scripts/      # Deterministic Tier 0 gates — exit codes, no override flags
├── hooks/        # PreToolUse / PostToolUse / PostToolUseFailure / PermissionRequest / SessionEnd hooks (hooks.json)
├── templates/    # Sparkle document templates, scaffolded by /sparkle:ignite
├── tools/        # Opt-in developer tooling (e.g. the context-status-line status line)
├── benchmark/    # The cost/quality benchmark harness — `python benchmark/harness.py` (driven by the repo's own `.claude/skills/benchmark-compare/` skill, not shipped)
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

Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`, then go on to this
command's own first step. List only the deltas from the shared
prologue that are true of THIS command (a guard that skips here, a value only this
command supplies) — the prologue itself is authored once and lives in preflight.md,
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
4. Do not add a status field or a position record for it: where a task is comes from
   git (`scripts/scout-ready.sh`).
5. Add its row to the Commands tables in `CLAUDE.md` and this README, with Purpose equal to its `description:`
   (`scripts/command-table-check.sh` fails otherwise).

### Adding Context Files

**Shared context** (`context/`):
- Used across multiple commands or agents
- Examples: `scout.md`, `git-operations.md`

**Stage-specific** (`context/stages/`):
- One file per stage document: `spec.md`, `closeout.md`, and the optional `reflection.md`

**Agent methodologies** (`agents/`):
- Named: `[category]-[role]-agent.md`
- Categories: build, c4, design, e2e, research, scout, spec, ux, reflection
- Include full methodology, not just prompts

### Adding Subagents

Follow [`CLAUDE.md` § Adding Agents](CLAUDE.md#adding-agents): it lists the steps, and the
scripts that fail when one is missed (a capability shape, a model-tier row). Which tier an agent
runs at, and why, is in `context/model-selection-strategy.md`.

### Creating Agent Rules

Agent rules let you encode project-specific standards that subagents follow automatically. Rules live in `.sparkle/agent-rules/` and are indexed by `scripts/rules-index.sh`.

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

**Matching:** A rule is picked when the work touches files matching `globs` or `paths`, or when the task's title or description contains any of the `topics`. Multiple matching strategies can be combined in a single rule. A script picks the rules (`scripts/agent-rules-select.sh`), and the build session pastes their text into each TDD and standards agent's prompt, so the agent never chooses its own and the dispatch record shows which rules it was given.

**Priority levels:**

| Priority | Value | Use Case |
|----------|-------|----------|
| `low` | 100 | General suggestions, optional guidelines |
| `medium` | 300 | Language/domain standards (default for most rules) |
| `high` | 500 | Project-specific overrides, base standards |
| `critical` | 900 | Security requirements, compliance, non-negotiable |

When rules conflict, higher priority wins, then the more specific pattern, then the more restrictive instruction. The generated index at `.sparkle/agent-rules-index.md` carries a **Pattern Overlaps** section — which rules match the same token, listed highest-priority-first — and the agent applies that resolution rule against the task at hand, from the priority order and matched tokens listed at the top of the rules pasted into its prompt. The index does not itself judge whether two overlapping rules actually disagree.

**Workflow:**

1. Create `.md` rule files in `.sparkle/agent-rules/`
2. Every command rebuilds the index on entry when rule files have changed (`scripts/rules-index.sh` validates and writes it)
3. Subagents (TDD, standards, adversarial verifier and the rest) load matching rules before starting work

**Safety validation:** The indexer rejects rules containing prompt injection attempts, role hijacking, non-development content (marketing, legal, financial), safety bypass instructions, or data exfiltration patterns. Only software development instructions are accepted.

**Context load monitoring:** The indexer warns when total matching rules exceed 300 lines for a file pattern and errors above 500 lines, preventing agents from being overloaded with instructions.

For complete examples covering testing conventions, API design standards, and module-specific rules, see [`docs/agent-rules-examples.md`](docs/agent-rules-examples.md).

### Modifying Templates

Templates in `templates/` are used by `/sparkle:ignite`:

| Template | Purpose |
|----------|---------|
| `CLAUDE-template.md` | The short block (25 lines or fewer) `/sparkle:ignite` adds to a project's `CLAUDE.md` |
| `task-template.md` | Per-task file structure (plan + live execution state) |
| `profile-template.md` | The one project profile: purpose, personas, principles, layout, testing, commands, and where each came from |
| `quality-template.md` | The shape of `.sparkle/quality.md`, the project's quality topology |
| `sparkle-config-template.md` | Machine-config sparkle reads (version, git keys, Scout's context budgets, E2E defaults, glossary policy, Story Complete universe) |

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
claude --plugin-dir /path/to/sparkle

# 3. Test initialization
/sparkle:ignite

# 4. Test workflow
/sparkle:build "Fix test task"
```

### Code Style

**Command files:**
- Run the shared prologue via `## Entry` (see § Adding a New Command above) — never
  hand-roll a "Step 0: Check Prerequisites"; that's `context/preflight.md`'s job
- **Name the command's own remaining steps** with a plain, descriptive heading, never
  a "Step N.M" prefix. A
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