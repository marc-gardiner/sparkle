# Sparkle technical guide

This guide shows how Sparkle is built, in pictures. Read it if you are about to read the code for the first time: a contributor, an integrator, or someone deciding whether to adopt Sparkle. It points to the files that hold the details. If a diagram here and the file it links to disagree, the linked file is right. Open an issue against this guide.

**Not this guide:**
- **How to use Sparkle day to day.** Read [`docs/user-guide.md`](user-guide.md). It assumes no engineering background.
- **The standard Sparkle's own code is held to.** Read [`docs/guiding-principles.md`](guiding-principles.md) before you change `commands/`, `agents/` or `context/`.
- **The full reasoning behind a diagram.** Each section below names its source file. That file says why. This guide says what and how the parts connect.

---

## System at a glance

Sparkle is a Claude Code plugin. It has four kinds of file:

- Markdown commands (`commands/`) that you run as `/sparkle:<name>`.
- Markdown agent files (`agents/`), one per subagent. A subagent is a helper that Claude Code starts with its own fresh context for one job.
- Markdown context files (`context/`) that a command or agent loads only when its current step needs them.
- Bash scripts (`scripts/`) and hooks (`hooks/`) that check things with an exit code.

There is no compiled code and no server. Sparkle ships once through `marc-gardiner/claude-marketplace` and runs inside every project that installs it. The scripts and hooks need `jq` to read Claude Code's JSON. Without it, Sparkle's guards block `git commit` and `git push` and print an install hint. `/sparkle:doctor` check `jq-installed` reports whether `jq` is there.

```mermaid
flowchart LR
    subgraph Host["Claude Code (host CLI)"]
        CLI["/sparkle:* slash commands"]
    end

    subgraph Plugin["Sparkle plugin — this repo"]
        Commands["commands/*.md"]
        Agents["agents/*.md<br/>19 subagent methodologies"]
        Context["context/*.md<br/>progressive context, loaded on demand"]
        Scripts["scripts/*.sh<br/>deterministic Tier 0 gates"]
        Hooks["hooks/hooks.json<br/>PreToolUse / PostToolUse /<br/>PostToolUseFailure backstops,<br/>PermissionRequest"]
    end

    subgraph Project["Consumer project"]
        SparkleDir[".sparkle/ folder<br/>tasks, roadmap, profile, agent rules..."]
        Code["Source code"]
    end

    GitHub["GitHub<br/>Pull Requests"]

    CLI --> Commands
    Commands -->|dispatches| Agents
    Commands -->|"Read:"| Context
    Agents -->|"Read:"| Context
    Commands -->|invoke| Scripts
    Hooks -.->|watches| Commands
    Agents -->|read / write| SparkleDir
    Agents -->|read / write| Code
    Commands -->|open / update| GitHub
```

Three ideas shape the rest of the guide:

- **The session coordinates, and agents do the focused work.** A command runs the shared entry steps (the section on loading context). Then it runs its own steps in your session. It hands each focused job to a subagent or a script, where the context is fresh and narrow. `/sparkle:build` runs a whole pipeline this way (§ Tiered orchestration).
- **Context is pulled, not pushed.** Nothing loads `context/` wholesale. A command or agent reads only the files its current step needs (the section on loading context).
- **The `.sparkle/` folder and git are the only shared state.** There is no database and no server-side session. Everything Sparkle remembers is a file in `.sparkle/`, committed like any other change, or a git branch (§ The lifecycle).

Five of the twelve commands are typed by a person only. These are `/sparkle:ignite`, `/sparkle:c4`, `/sparkle:doctor`, `/sparkle:bug-hunt` and `/sparkle:docs-review`. Their frontmatter (the settings block at the top of the file) sets `disable-model-invocation: true`. Claude never sees them in its skill list and never starts them on its own. The other seven stay open to Claude, because `/sparkle:go` runs the next step's command for you.

Every command also stops on a `--` flag it does not list. It prints a usage message instead of guessing. The rule lives once, in [`context/preflight.md`](../context/preflight.md).

The takeaway: Sparkle is markdown that tells the model what to do, and scripts and hooks that check it did.

---

## The lifecycle

Every request starts at **Scout**. Scout is the helper that reads your request and splits it into tasks small enough for one session. It gives each task the steps it keeps. A human approves that plan before any task starts. A task then starts at `/sparkle:build` or `/sparkle:spec`, depending on whether it keeps `spec`, and ends at `/sparkle:close`. The source for the split is [`context/scout.md`](../context/scout.md). Each command's own file holds its steps.

```mermaid
flowchart LR
    Req["a request"] --> Scout["Scout<br/>trace, measure, split into tasks"]
    Scout --> Approve{"human approves the task graph<br/>(silent for one task that keeps<br/>every quality step and verify)"}
    Approve --> Keeps{"does the task keep spec?"}

    Keeps -->|"no: at most 3 files or a failing repro,<br/>no open design question"| Task["/sparkle:build &lt;slug&gt;<br/>one pass: TDD, verifier, standards, adversarial (each unless dropped), commit"]
    Keeps -->|"yes"| Plan["/sparkle:spec<br/>spec, acceptance criteria, tests;<br/>design options when a decision is open"]
    Plan --> Build["/sparkle:build<br/>one phase per run (§ Inside one build phase)"]
    Build --> Approval{"phase approval<br/>human reviews the phase"}
    Approval -->|"next phase"| Build
    Approval -->|"last phase"| Verify["/sparkle:verify<br/>run it the way a user would,<br/>then write the capture"]

    Task --> Verify
    Verify --> Close["/sparkle:close<br/>close-out, PR, learned rules on the learning PR"]
    Verify -.->|"optional"| Reflect["/sparkle:reflect<br/>deeper look"]
    Reflect -.-> Close
```

The four stages are `spec -> build -> verify -> close`. A task that drops `spec` skips it. It also skips build's phase pipeline and runs its quality steps in one pass inside `/sparkle:build` (`context/build-steps/spec-dropped.md`). A task that is only a decision keeps `spec` and `close`.

`/sparkle:verify` is required. It opens a browser for a web app. For anything else it runs the project's real command or request. The first time in a project, it also asks the end-to-end (E2E) setup questions and drafts `ux-patterns.md`. A run with nobody to ask prints SETUP NEEDED and stops. Then verify writes a short capture of how the task went (`.sparkle/reflection/<slug>-capture.md`) from records that already exist.

`/sparkle:close` needs that capture and takes its learned rules from it. `/sparkle:reflect` is optional. The session writes the reflection itself, with no agent, and runs the same learning step.

Scout runs once per request, not once per task. Its graph is saved as `tasks:` in `.sparkle/roadmap/<feat-slug>.md`. Each task then runs in a session of its own. Each task names three things:

- Its `type`, the kind of change. The type is the first word of its branch and its PR title.
- The steps it keeps.
- The steps it drops, with a reason for each drop.

You approve a dropped quality step, or a dropped `verify`, in its own marked row (`context/scout.md` § Approval).

`/sparkle:spec` is the front door to the same graph. Free text becomes a feature spec (purpose, success criteria, design) that Scout splits. Each task names the success criteria it `covers`. The research modes (`--topic`, `--mode`) can run ahead of all this when an approach is still open. `/sparkle:build "<request>"` sends a request through Scout directly. It builds at once when the graph is one task that drops `spec` and needs no approval.

Six commands sit outside this flow, because they set up the repo, write knowledge or look at the whole repo rather than advance a task: `/sparkle:c4`, `/sparkle:ignite`, `/sparkle:doctor`, `/sparkle:roadmap`, `/sparkle:bug-hunt` and `/sparkle:docs-review`. The last two are in [The whole-repo sweeps](#the-whole-repo-sweeps).

### What Scout reads before it splits

Scout does not split a request from the code alone. `/sparkle:close` keeps two readings of a project's structure, and Scout reads both. The first is the futures ledger, a file with one row per closed task: file sizes, import counts and the files that task changed. The second is a roadmap item with `status: proposed`, which close opens when a trend crosses a threshold or a reflection names a future cost. Until now nothing read either one before the next split.

```mermaid
flowchart LR
    Close["/sparkle:close<br/>a ledger row per task,<br/>proposed items"] --> Ledger["futures-ledger.md<br/>and proposed items<br/>(on the metadata branch)"]
    Ledger --> A["scout-structure.sh, mode A<br/>files in a hotspot streak"]
    A --> Agent["scout-agent<br/>per strained file a task changes:<br/>a make-room task ahead of it,<br/>or one line why not"]
    Agent --> Measure["scout-measure.sh<br/>and scout-structure.sh, mode B<br/>per task's files"]
    Ledger --> Measure
    Measure --> Gate["scout-graph-check.sh<br/>(does not read the structure lines)"]
    Gate --> Approve["approval: the graph, then a<br/>STRUCTURE block, then the question"]
```

`scripts/scout-structure.sh` has two modes. Mode A prints the files in a hotspot streak, with the open proposed items that name them, at the end of the Scout agent's prompt. Mode B runs after measuring. For each of one task's files that is over the line or import limit, or in a streak, it prints one line. Approval copies those lines into a `STRUCTURE` table under the graph. The table also shows the agent's call for each file: `make room first: <task>` or `not split: <reason>`. The limits come from `structure-scan.sh` and `futures-ledger.sh`, so there is no third copy.

It is a reading and never a gate. No graph field records it, `scout-graph-check.sh` does not read it, and it never forces a question on a one-task graph. A project with no ledger gets the prompt and the approval it got before. No `.sparkle/` file changes format.

### The cast: who does each stage

The table follows one task through the stages. Its example is the Hello World fixture, `benchmark/fixtures/hello-world/`: a small Python program with one feature, `hello-world-greeting`, and one task, `hello-world-greeting-arg`, that adds `--shout` and `--times N` to `hello.py`. A command session runs on the model you started with; no command pins one, and `hooks/session-notice.sh` says in one line when the session differs from the command's recommendation. Each agent's model and effort come from its own frontmatter ([`context/model-selection-strategy.md`](../context/model-selection-strategy.md) gives the reasons).

| Stage | Who does it | Model | Job |
|---|---|---|---|
| Scout | The `/sparkle:build`, `/sparkle:spec` or `/sparkle:roadmap` session, with `scout-agent` and two scripts | Your session's model; `scout-agent` Opus, medium | The agent traces the request through the code and proposes a split. `scout-measure.sh` measures each task and `scout-graph-check.sh` gates the graph. The graph is saved as `tasks:` in `.sparkle/roadmap/hello-world-greeting.md` |
| Approval | You | - | You approve the task graph, unless it is one task that drops no quality step and keeps `verify` |
| spec | The `/sparkle:spec` session, with `spec-writer-agent` | Your session's model; `spec-writer-agent` Opus, high | Writes the task's spec, its acceptance criteria and its phase plan. Design options run in the session, with no agent |
| build | The `/sparkle:build` session, one phase per run, with four agents and `commit-guard.sh` | Your session's model; TDD agent at the task's model (Sonnet, medium by default), verifier Haiku medium, standards Sonnet low, adversarial verifier Opus high | Tests go red, then green. The verifier runs the affected tests, build and lint. The standards and adversarial agents check the code and the tests. The script refuses a commit with a missing record |
| verify | The `/sparkle:verify` session; browser runs add `e2e-runner-agent` and `e2e-synthesizer-agent` | Your session's model; both agents Sonnet, high | Runs the full suite, then the work as a user would. For the fixture that is `python hello.py Ada --shout --times 2` |
| close | The `/sparkle:close` session, no agent | Your session's model | Writes the close-out, opens the task PR with its trust package, keeps any doc-versus-code mismatch the build found in `.sparkle/roadmap/doc-drift.md`, and proposes learned rules on the learning PR |
| Merge | You | - | You read the trust package and merge the PR |

### The loop

Sparkle runs as a loop. Every stage commits an artifact that the next stage reads: Scout's graph, the task's spec, the task file with its Trust Ledger (the part where each phase records its evidence), and the close-out. For the fixture those are `.sparkle/roadmap/hello-world-greeting.md`, `.sparkle/tasks/hello-world-greeting-arg.md` and `.sparkle/completed/hello-world-greeting-arg-closeout.md`.

Git holds the state, so the chain of commits is the audit trail. `scripts/scout-ready.sh` reads progress from it, and nothing is recorded by hand. You sit above the loop. You approve the plan before any task starts, and you read the trust package after the task ends.

Two choices keep the loop trustworthy:

- **Advice and lock work together.** A prompt line makes a violation rare, and a script or hook behind it makes the violation close to impossible. The TDD agent is told to go red first, and `commit-guard.sh`'s `tests-proven` check refuses a commit when no failing run came before a passing one. The prompt line keeps the lock from firing often, which saves a retry.
- **Knowledge lives in version control, where a person can review it.** `.sparkle/` is plain files in git. A learned rule arrives on the `sparkle/learning` PR, and it takes effect only after you approve it by merging.

### The plan is the tracker

Sparkle keeps no record of where a half-finished task stopped. The plan view, `scripts/scout-ready.sh`, reads that from git:

| State | How git says so |
|---|---|
| done | `.sparkle/completed/<slug>-closeout.md` is on the metadata branch. The row also shows the model and tokens used |
| closed | A branch exists and its tip holds the close-out. The PR is open and waits only on the merge. Tasks it blocks stay blocked |
| in progress | A `<type>/<slug>` branch exists. The row names the branch, its owner and the step |
| ready | Not started, and every task it is blocked by is done |
| blocked | Not started, and a task it is blocked by is not done |

The metadata branch is the branch that holds Sparkle's shared state. It is usually `main`. The plan view also prints `together` lines. Each line names ready tasks that share no file, so you could build them at the same time.

`/sparkle:go` shows this view. If a command dies, run it again. `/sparkle:build` builds the first unchecked phase in `## Implementation Roadmap`. You can also pick up a session with Claude Code's own `/resume`.

Three order checks stay as scripts, because they prove quality work happened. They do not record where a task is:

- `scripts/phase-approval-check.sh` starts a phase only after the one before it is approved.
- `scripts/investigation-guard.sh`'s `ceiling` check caps the fix loops.
- `scripts/commit-guard.sh`'s `workers-dispatched` check confirms that the TDD, verifier, standards and adversarial agents ran in this phase. A task that drops `spec` is held only to the agents it keeps.

### Inside one build phase: the fix loops

Build's verifier runs the **affected tests** each phase. The **full suite** runs once, at `/sparkle:verify`, before it starts the app. When a task drops `verify`, the full suite runs in build's last phase instead (`scripts/step-dropped.sh`).

One phase's build is nested retry loops. Each has its own budget and its own gate. The `/sparkle:build` session runs one phase, and a human reviews it after (§ Tiered orchestration).

```mermaid
flowchart TD
    Start(["one phase begins"]) --> Build["Tests-first: TDD Agent<br/>tests RED, then GREEN"]

    Build --> Int
    subgraph IntLoop["The verifier: affected tests, build + lint (+ spec, opt-in), one ceiling of 2"]
        Int["Verifier Agent<br/>+ CI parity report, never a gate"] --> IG{"pass?"}
        IG -->|"fail"| IF["TDD Agent: investigate, then fix"] --> Int
    end

    IG -->|"pass"| Standards
    subgraph ReviewLoop["The standards check, then the adversarial check"]
        Standards["Standards Agent<br/>lenses pasted into its prompt;<br/>its report checked against itself"] -->|"findings"| RF["fix"] --> Standards
        Standards -->|"clean"| Adv["Adversarial Verifier<br/>mutation, edge cases, and the<br/>techniques the diff calls for"]
        Adv -->|"real defect"| RF
    end

    Adv -->|"survivor logged / clean"| Docs["Update Sparkle's files: tick the phase, Trust Ledger<br/>+ quality evidence lines"]
    Docs --> Commit["The phase commit: affected tests once more, then commit<br/>(the commit hook runs commit-guard first)<br/>workers-dispatched: the agents ran,<br/>lenses-delivered: the lenses were sent,<br/>report-agrees: the report agrees with itself,<br/>rules-delivered: the rules were sent,<br/>tests-proven: RED then GREEN"]
    Commit --> Approval(["phase approval — human reviews before the next phase"])
```

The Trust Ledger is the section of the task file where each phase records its evidence: test runs, standards findings, results of mutation testing (small deliberate code changes that the tests should catch) and quality lines.

Every fix loop has a **ceiling** (`investigation-guard.sh`'s `ceiling` check). When a loop hits its budget with the check still failing, the build halts. It does not retry forever.

The other recovery path is the **Recovery Ladder**. It handles a subagent that reports a file which turns out to be missing from the worktree. A worktree is a separate folder that holds one branch's files. The ladder fires from any step that dispatches a worker, and re-runs only the step that lost its file. It is documented in `commands/build.md` and logged in the task file's `## Guard & Recovery Log`.

The takeaway: every task runs spec (when it keeps it), build, verify and close. The loop's files, and git, hold where it stands.

---

## The whole-repo sweeps

`/sparkle:bug-hunt` and `/sparkle:docs-review` read a whole repo, where every other command works on one task. A person starts each (`disable-model-invocation: true`), and each runs with no `.sparkle/` folder: the preflight skips the version check, discovery, slug resolution, the branch sync and the phase gate for them (`context/preflight.md`). Each ends in one PR from its own branch, `sparkle/bug-hunt-<date>` or `sparkle/docs-review-<date>`. `sparkle` is not a task type, so no task gate fires on those branches. Both are cut from `pr_target`, never a protected branch. Both load [`context/sweep-findings.md`](../context/sweep-findings.md), so a finding means the same in each. Three rules hold in both:

- It names a file and a place, and carries its evidence.
- It is proven or read, never both.
- A worked-out list says what was not looked at.

```mermaid
flowchart TD
    subgraph Hunt["/sparkle:bug-hunt"]
        H1["Charter, Aim<br/>the session: areas measured<br/>to fit one session, ranked"] --> H2["Hunt<br/>bug-hunt-agent, Opus, one per area,<br/>writes gated failing tests"]
        H2 --> H3["Prove<br/>the session runs the merged tests:<br/>gate on (must fail), gate off (must pass)"]
        H3 --> H4["Check<br/>bug-hunt-guard.sh reads the record"]
        H4 --> H5["Hand off<br/>one PR: the tests and the<br/>remediation document"]
    end
    H5 -->|"the document is a request"| Build["/sparkle:build &quot;the document&quot;<br/>Scout sizes the fixes"]

    subgraph Docs["/sparkle:docs-review"]
        D1["Measure<br/>docs-review-scan.sh"] --> D2["Carry in<br/>doc-drift.md from close"]
        D2 --> D3["Check<br/>docs-review-agent, Sonnet,<br/>read-only, one per doc group"]
        D3 --> D4["Classify and report<br/>the session; --coverage works out<br/>what was not checked"]
        D4 --> D5["Apply<br/>one decision per turn,<br/>one commit each, scan again"]
    end
    D5 -->|"too big for a turn"| Build
```

**Bug hunt.** The hunt finds and proves bugs and never fixes them. The proof is a recorded run, not a helper's word. The session, never the hunter, runs the merged tests twice. The first run sets a gate variable (`<PROJECT>_BUGHUNT=1`), and the new tests must fail. The second run leaves it off, and the suite must pass.

`hooks/test-run-record.sh` records both runs on a `sparkle/bug-hunt-<date>` branch, under the slug `bug-hunt-<date>`. It keeps the leading `NAME=value` word, so a gate-on run can be told from a gate-off one. Then `scripts/bug-hunt-guard.sh` reads that record and checks six things:

| Check | Passes when |
|---|---|
| `verified-proof` | Each verified finding has a recorded failing run with the gate on, then a passing run with it off |
| `code-read-apart` | Findings that were only read carry no proof lines and sit apart |
| `not-swept` | The not-swept list is the chartered areas minus the swept ones |
| `counts` | The counts match the findings, and none is INFO |
| `decision-measured` | Each decision item carries a measured number |
| `tests-only` | The branch changes only test files and the document |

The guard has no override flag, and a missing record is exit 2. It cannot prove the right files were read, that a severity is right, or that a repro asserts the invariant and not one fix.

The aim step reuses what exists. It calls `scripts/mutation-sweep.sh --module <dir>` on at most three areas. It calls `scripts/scout-structure.sh` for the files close-outs marked as strained. It sizes each area with `scripts/scout-measure.sh`.

The remediation document is the record and the fix request in one file. With `.sparkle/` it is committed on the hunt branch under `.sparkle/bug-hunt/`, in the Work-Specific bucket (`context/branch-routing.md`). Without it, it goes in the project's plans folder.

**Docs review.** `scripts/docs-review-scan.sh` is both the measurement and the proof. It reports these:

- doc sizes, and the files loaded every session
- shared runs of 14 or more words, and status marks in forward docs
- stated counts that do not match, over-long index entries and self-disclaiming snapshots
- broken references, by calling `scripts/doc-accuracy.sh --all`

It runs before and after, so a fix that breaks a pointer shows up in the second run. `--coverage <report>` works out the not-checked list: every doc the scan listed must be in the report, as checked or as not checked.

The agent opens the file that decides each claim. It returns `WRONG`, `UNCHECKED`, `CODE SUSPECT` and `CHECKED` lines. It has no `Write` or `Edit`, because each fix is a decision put to a person.

The mismatches that close saves in `doc-drift.md` are the review's first findings. A fixed one gets `dismissed: fixed by /sparkle:docs-review <date>` and keeps its text, so `scripts/doc-drift-check.sh` still reads it as kept. The review report is a working file in the git common directory, never committed.

The design record is [`docs/whole-repo-sweeps-design.md`](whole-repo-sweeps-design.md).

The takeaway: a sweep reads the whole repo and leaves a record a script checks; fixing stays in `/sparkle:build` and edits stay with a person.

---

## Tiered orchestration: cheap glue, expensive where it counts

`/sparkle:build` runs one phase's whole pipeline (§ Inside one build phase) in your session and dispatches the workers. That is one level of orchestration, then the workers. A task that drops `spec` takes the same shape. The session runs on your model, and each worker runs at its own tier.

Until 16.4.0, a Sonnet `build-orchestrator-agent` sat between the command and the workers. It was folded into the command, so there is less to maintain and one shape instead of two (`CHANGELOG.md` 16.4.0). No agent holds the `Task` or `Agent` tool, so no agent can start another. Only a command's session does.

```mermaid
flowchart TD
    BO(["/sparkle:build &lt;slug&gt; — the session<br/>its own model — runs one phase"])

    BO --> Wtdd["TDD Agent<br/>the task's model and effort (Scout sets them);<br/>RED then GREEN"]
    BO --> Wver["Verifier<br/>Haiku — run and report"]
    BO --> Wstd["Standards Agent<br/>Sonnet — rules + the lenses it is handed"]
    BO --> Wadv["Adversarial Verifier<br/>Opus — mutation, edge cases and more, evidence not opinion"]

    BO --> Done(["The phase gate: the human approves the phase, then runs the next"])
```

The TDD Agent is the one worker whose tier is not fixed. Scout sets each task's `model` and `effort` from its measurements (`context/model-map.md`). `scripts/task-model.sh` reads them, and the session passes both on every TDD dispatch. A task with no graph entry runs the agent at its own frontmatter setting, Sonnet at medium effort. Every other agent runs at its frontmatter setting, whatever the task.

At the end of each phase a human approves it against its acceptance criteria. The evidence is the phase's Trust Ledger block. No mode skips this step.

No outer tier drives the remaining phases back to back. `/sparkle:auto-build` was removed (ROADMAP Phase 52). It never got a circuit breaker for runaway changes, and it never got a benchmark that would justify running unattended. An unproven autonomous tier contradicts [`docs/guiding-principles.md`](guiding-principles.md).

Sparkle has 19 agents. The other commands that dispatch agents have the same single layer: one session and several specialists.

| Command | Fans out to | Model tier(s) |
|---|---|---|
| `/sparkle:build "<request>"`, `/sparkle:spec` (free text), `/sparkle:roadmap` | Scout (through `context/scout.md`): a read-only trace of the request that proposes the split. Scripts measure and gate it. A task that drops `spec` also dispatches build's TDD, verifier, standards and adversarial agents, inside `/sparkle:build` | Opus (Scout) |
| `/sparkle:spec` | Spec Writer, the single owner of the spec standard | Opus |
| `/sparkle:spec` (an open design decision) | None. The spec session designs the options itself, with one lens file per kind (architecture, user journey, UI/UX, algorithm) under `context/spec/design-lenses/`. It reads only the kind it needs | Opus (the spec session) |
| `/sparkle:spec` (`--topic`, `--mode`) | The session frames the question. Then three registered agents run: lane agent (academic, OSS/production, practitioner discourse, official docs, and the deep-research probe), synthesis, and challenge (adversarial and first-principles). The built-in `Explore` agent covers the codebase lane (`context/spec/research.md`) | Opus (framing in the session, synthesis, challenge) / Sonnet (lanes, Explore) |
| `/sparkle:verify` | Runner (one per journey section) then Synthesizer, in browser mode only. Entry-point mode dispatches nothing | Sonnet |
| `/sparkle:verify` (first run) | Runner in draft mode, to draft `ux-patterns.md` from a live app | Sonnet |
| `/sparkle:reflect` | None. The session writes the reflection itself | The session's model |
| `/sparkle:bug-hunt` | Bug hunt agent: one per area, three at a time, each in its own worktree. It writes test files and nothing else. The session proves the tests and `scripts/bug-hunt-guard.sh` checks the record | Opus (the hunters) / the session's model |
| `/sparkle:docs-review` | Docs review agent: one per group of docs, up to five at a time, read-only. The session classifies and applies, one decision per turn | Sonnet (the checkers) / the session's model |
| `/sparkle:c4` | Code, component, container, backlink and verifier agents, plus the glossary aggregator. The session writes the context level itself (`context/c4-steps/context-level.md`) | Haiku (code, glossary aggregator, backlink, verifier) / Sonnet (component, container) |

`/sparkle:ignite`, `/sparkle:c4`, `/sparkle:bug-hunt` and `/sparkle:docs-review` are recommended on Sonnet and say so when your session is on another model; a frontmatter pin would last only until the first agent reported back ([`context/subagent-dispatch.md`](../context/subagent-dispatch.md)). Every command runs its session on your model. Each dispatch's description starts with two letters for the model and effort it runs at, such as `SM · …`.

The reasons for every tier live in one place, [`context/model-selection-strategy.md`](../context/model-selection-strategy.md). Every agent's `model:` frontmatter should trace to a row in that table, not to a sibling agent it was copied from.

The takeaway: your session coordinates and each agent does one narrow job at the model that job needs.

---

## The capability map: what agents do

§ Tiered orchestration answers who dispatches whom. It cannot answer whether two agents do the same job. Agents are named after the command that first needed them. An agent is `e2e-` something because `/sparkle:verify` needed it first, not because running a live app is an E2E-only act.

So the map is keyed on **capability shape**, the kind of work an agent does. The owning command is a column. There are six shapes, a closed set. They are defined in [`context/capability-shapes.md`](../context/capability-shapes.md), which also holds the one judgment in the map: each agent's shape.

| Shape | What it does | What makes it distinct |
|---|---|---|
| `walk` | Drives a live, running system step by step and records what it saw | The only shape whose input is a **runtime**, not a file |
| `extract` | Reads a corpus it does not control (a source tree, the web, official docs) and emits structured, graded facts | One input domain in, one artifact out. No merging |
| `aggregate` | Fan-in: reads many sibling artifacts and merges them into one | Its inputs are *other agents' outputs* |
| `author` | Writes a new artifact from context and judgment | No corpus to extract from and no siblings to merge |
| `verify` | Re-derives a claim independently and returns a verdict | Changes nothing it inspects |
| `mutate` | Changes the repository: source, tests, docs at declared markers, or the working tree | The only shape that writes **outside `.sparkle/`** |

**The full map is generated, not written here.** A table pasted into this file would be a copy, and copies drift. Print the live one with this command. It is slow on Windows.

```bash
bash scripts/agent-registry-guard.sh --map
```

The script joins `context/capability-shapes.md` to the live `agents/*.md` roster. It adds each agent's owning command, model and **tool-grant fingerprint**, which is its `tools:` list as a set. It fails closed, meaning any doubt is a failure. It fails on an agent with no shape row (`no-shape-row`), a row naming a dead agent (`stale-shape-row`), and a shape outside the closed set (`unknown-shape`). Adding an agent without classifying it turns `tests/scripts/agent-registry-guard.test.sh` red.

Two agents in one shape with the same fingerprint have the same capability and the same permissions. Either they should merge, or the grant should show a difference and does not. The fingerprints show this today:

- **Fan-in merging has two cost profiles.** `c4-glossary-aggregator-agent` is a mechanical merge with no synthesis, and runs at Haiku. `research-synthesis-agent` and `e2e-synthesizer-agent` assign verdicts, and run at Opus and Sonnet. All three have the same four-tool grant.
- **`c4-backlink-agent` is the one marker-scoped editor.** It is filed `mutate`, and it edits only between declared markers, inside `.sparkle/c4/` docs that already exist.
- **The web research lanes are one agent**, `research-lane-agent`. The dispatch names the lane or a deep probe. The lanes differ only in the corpus they are pointed at, so they share one grant and one file. The codebase lane is the built-in `Explore` agent. It is kept apart so the agent that reads fetched web pages never holds Bash.
- **`build-standards-agent` (Sonnet) and `build-verifier-agent` (Haiku)** have the same shape and the same four-tool grant at different tiers. `build-adversarial-verifier-agent` is filed `mutate`, not `verify`, because it writes tests and drives a mutation tool over source.

These are findings, not decisions. Acting on one is separate work.

**`mutate` is the shape that matters for security.** It lets a reader who asks "which agents can touch source code" find them in one place. The review that opened this work proposed five shapes. Checking them against the real roster added two: `mutate` and `orchestrate`, for the one agent that held `Task`. `orchestrate` left with that agent in 16.4.0, so there are six shapes and **no agent can start another**. `tests/scripts/agent-registry-guard.test.sh` pins that.

Three agents half-fit their shape. They are recorded in `context/capability-shapes.md` under Half-fits, not rounded off. A half-fit is evidence about the vocabulary.

The third is `bug-hunt-agent`. It is filed `mutate` because it holds `Write` and `Edit` to write test files. What it returns is a proof of a defect, which is `verify`'s work. `scripts/bug-hunt-guard.sh` holds it to test files. `docs-review-agent` is filed `verify` and holds neither tool. That difference in grant is why the sweeps use two agents and not one.

---

## Sparkle's files and where writes land

`.sparkle/` holds the shared state (§ System at a glance). Every path in it falls into one of two buckets. The bucket decides which branch a write rides and which branch it is PR'd against. The source is [`context/branch-routing.md`](../context/branch-routing.md).

```mermaid
flowchart LR
    subgraph Buckets["Every .sparkle/ path is exactly one of these"]
        CS["Core State — global, cross-task<br/>sparkle-config.md, profile.md,<br/>roadmap/ (Scout's graphs), agent-rules/, completed/,<br/>c4/, ux-patterns.md, e2e-config.md"]
        WS["Work-Specific — one task's or one hunt's artifacts<br/>tasks/&lt;slug&gt;.md, design/, reflection/,<br/>bug-hunt/"]
    end

    CS -->|"sparkle/admin (rolling PR),<br/>or sparkle/ignite"| MB(("metadata_branch"))
    CS -->|"learned rules, rules index, findings:<br/>sparkle/learning (rolling PR)"| MB
    WS -->|"&lt;type&gt;/&lt;slug&gt;<br/>rides with the code diff"| PT(("pr_target"))
    MB -.->|"collapses to one branch when<br/>pr_target == metadata_branch (the default)"| PT
```

So Sparkle opens up to four kinds of PR:

| PR | Branch | Carries | Goes to |
|---|---|---|---|
| Task | `<type>/<slug>` | The code and the task's Work-Specific files | `pr_target` |
| Admin | `sparkle/admin` (rolling) | Core State bookkeeping: roadmap edits, Scout's graphs, close-outs when the branches are split | `metadata_branch` |
| Learning | `sparkle/learning` (rolling) | Proposed learned rules, the rules index and the task's Sparkle findings | `metadata_branch` |
| Sweep | `sparkle/bug-hunt-<date>` or `sparkle/docs-review-<date>` | A hunt's gated tests and its document, or a review's doc edits, one commit per decision | `pr_target` |

A rolling PR is one long-lived branch that collects many small writes. After it merges, Sparkle recreates the branch. It never rewrites that branch's history.

A learned rule takes effect only when its learning PR merges. Until then a person can read it. A merged rule is pasted into every matching TDD and standards dispatch, in every task. So rules ride their own PR and never a task PR (`context/learning.md`).

One thing the diagram cannot show: **Sparkle never commits or merges locally into a protected branch.** Every write lands on a routed branch first. Only a merged PR reaches `metadata_branch` or `pr_target`. `hooks/protected-branch-guard.sh` is the local backstop. It does not replace your repository's own GitHub branch protection.

Two more mechanics sit beside the routing:

- **Worktrees are for code branches only.** A `<type>/*` branch is worked in a git worktree. `scripts/worktree-setup.sh` creates it, never a hand-typed `git worktree add`. `scripts/worktree-root.sh` is the one place that says where worktrees live. It checks a person's own `.sparkle/.local/worktree_root`, then `sparkle-config.md`'s `worktree_root`, then `~/sparkle-wt/<repo-slug>/`. `sparkle/*` branches skip worktrees and use a stash around the checkout (`context/git-operations.md`, `context/branch-routing.md`).
- **Close-out follows the buckets.** When `pr_target` and `metadata_branch` differ, `/sparkle:close` opens the task's PR and adds a second commit to the rolling admin PR for the Core State bookkeeping. When they are the same branch, the bookkeeping rides the task PR. In both setups the learned rules go on the learning PR.

---

## Progressive context loading

No command or agent reads `context/` wholesale. Two parts keep that true.

- **The entry steps are written once.** Every command used to restate its own version of "check preconditions, sync the branch, resolve the slug". Now one chain does it: context line, discovery, version check, clean-tree check, flag check, slug resolution, branch sync, checkout, phase gate and agent-rules index. It lives in [`context/preflight.md`](../context/preflight.md). A step that does not apply to a command is not run. A read-only command, for example, skips the clean-tree check. A slug is a task's short name, such as `fix-blank-name-greeting`.
- **Everything after those steps is branch-scoped.** A build step reads one file in `context/build-steps/` (for example `tdd.md`) only for the step it is running. `/sparkle:verify` loads one of `context/verify/e2e.md` (a browser run) or `context/verify/entry-point.md` (anything else).

The test for what goes inline and what goes behind a pointer is *branching*, not length. Put inline what every run needs. Put behind a pointer what only some runs reach.

This is the context-economy lens of [`docs/guiding-principles.md`](guiding-principles.md) in practice. A lens is one question that a change is held to. That document sets the standard. This section only shows the mechanism.

---

## Deterministic gates vs. model judgment

One design choice repeats across the plugin: **if two competent reviewers would always agree on an answer, a script gives it. A prose instruction that asks the model to notice and report is not enough.**

The table below is a sample of the load-bearing gates. The full set is `scripts/*.sh` and `hooks/*.sh`, each with a header comment. The hook wiring is `hooks/hooks.json`.

| Gate | Fires at | Checks |
|---|---|---|
| `scripts/scout-graph-check.sh` | Scout, before the human approves | Scout's task graph (one check per rule): fields, no loops, every task under its context budget, every step kept or dropped with a reason, `quality.md` passing its own check, every success criterion covered by a task, and `max_parallel` a positive whole number |
| `scripts/scout-ready.sh` | `/sparkle:go` and on demand | The plan view: each task is done, closed, in progress, ready or blocked, read from git |
| `scripts/taxonomy-lint.sh` | `/sparkle:spec`, `/sparkle:build` | A task file's taxonomy fields (one check per field) |
| `scripts/investigation-guard.sh` | Build's verifier, standards check and adversarial check | A fix loop recorded a real root-cause investigation before editing, and stayed under its ceiling of applied fixes (`ceiling`) |
| `scripts/phase-approval-check.sh` | `/sparkle:build`'s earlier-phases check and phase gate; `/sparkle:reflect`'s phase gate | Every phase already built has its Trust Ledger evidence and a human-approved phase gate |
| `scripts/adversarial-guard.sh` | Build's adversarial check | Every test the adversarial verifier keeps carries its recorded clean-pass and variant-fail proof |
| `scripts/adversarial-techniques.sh` | Build's adversarial check, before dispatch | Not a gate. It decides from the diff and the task file which attacks the adversarial verifier runs, and prints why |
| `scripts/commit-guard.sh` | The commit hook (below), build's phase commit, and after the commit in a pass that drops `spec` | Every file a subagent reported writing is in the commit, and the tree is clean after. Its five checks are listed after this table |
| `scripts/reference-guard.sh` | The PR checks, through its test file | Every path the plugin's own prose points at exists, and every named-section citation finds its heading |
| `scripts/rules-safety-guard.sh` | `scripts/rules-index.sh`, and `hooks/learned-rules-guard.sh` before a commit | A user-supplied agent rule has no prompt injection, role hijacking or non-dev content |
| `scripts/pr-body-guard.sh` | Every PR by a contributor. `/sparkle:close` adds `--require-trust-package` and `--task` | The PR body follows `context/pr-conventions.md` § Universal rules. It has a `REVIEW: learned rules` line when the diff changes a learned rule, a new one too (`learned-review`, in practice the learning PR). From `/sparkle:close` it also needs a non-empty trust package with a `### Not covered` list, and a `## Where it deviated` section that carries the phase counts and gate answers the task file shows (`deviations`) |
| `hooks/protected-branch-guard.sh` | `PreToolUse` | Blocks a local commit, merge, revert, cherry-pick, `am`, merge-creating pull, or pull of another branch on a protected branch. It also blocks a rewrite of a rolling branch, and any PR merge |
| `hooks/secrets-scan-guard.sh` | `PreToolUse` on commit and push | Blocks a commit or push, a branch's first push included, that would add a credential. For `git add … && git commit` it also scans what the add will stage |
| `hooks/powershell-git-guard.sh` | `PreToolUse` on `PowerShell` | Blocks a `git commit` or `git push` run through the PowerShell tool and says to use the Bash tool: the commit guards read Bash commands only |
| `hooks/learned-rules-guard.sh` | `PreToolUse` on commit | Blocks a commit while a learned rule that fails `rules-safety-guard.sh` is staged or in the working tree |
| `hooks/task-commit-guard.sh` | `PreToolUse` on commit | Runs `commit-guard.sh` on a commit of code to a task branch before the commit is made, and blocks it on a failure. Merges, CI repairs and commits of `.sparkle/` files only are left alone |
| `hooks/test-run-record.sh` | `PostToolUse` and `PostToolUseFailure` on `Bash` | Records each test run's result, the agent that ran it and a hash of the code. This is the evidence for `tests-proven`. It never runs a test and never blocks |
| `hooks/dispatch-fill.sh` | `PreToolUse` on `Task` and `Agent` | Replaces a one-line `=== FILL LENSES …` or `=== FILL RULES …` placeholder in a `sparkle:` agent's prompt with the output of `quality-lenses.sh --inject` or `agent-rules-select.sh --inject`, so the session does not type the text. It passes the arguments with no shell, and denies a placeholder it cannot fill (an odd character, a missing directory, a failing loader). If the hook itself fails, the call goes out unfilled and `lenses-delivered` refuses the commit |
| `hooks/dispatch-record.sh` | `PostToolUse` on `Task`, `Agent` and `SubagentHandback`; `SubagentStop` on `sparkle:` agents | Records each subagent dispatch when it finishes (a background launch is parked until its `SubagentStop`), and re-hashes each lens and agent-rule block in its prompt. It keeps the standards agent's report. This is the evidence for `workers-dispatched`, `lenses-delivered`, `report-agrees` and `rules-delivered`. It never blocks |
| `hooks/session-notice.sh` | `UserPromptSubmit`, `PostModelSwitch` | Not a gate. Prints one line when a Sparkle command starts in a session that already ran one, or when the session's model differs from the one recommended for the command. It always exits 0 |
| `hooks/auto-approve-plugin-reads.sh` | `PermissionRequest` on `Read` | Not a gate. It stops the permission prompt for reads of files inside the plugin's own directory |

Every `PreToolUse` guard sets `onFailure: "block"`, so a guard that crashes, cannot start or times out blocks the call ([hooks docs](https://code.claude.com/docs/en/hooks#block-the-action-when-a-hook-fails)). That setting needs Claude Code 2.1.295 or later.

The commit-guard checks are:

- **`workers-dispatched`:** the TDD, verifier, standards and adversarial agents each ran. For a task that drops `spec`, each one the task keeps.
- **`lenses-delivered`:** the last standards dispatch carried every lens the loader lists, unedited.
- **`report-agrees`:** the standards report agrees with itself (`scripts/standards-report-check.sh`).
- **`rules-delivered`:** the last TDD and standards dispatches carried every agent rule `scripts/agent-rules-select.sh` selects, unedited.
- **`tests-proven`:** where the task keeps `tests-first`, a recorded failing test run came before a passing one, and the last run passed on the code you commit. So RED then GREEN is proven from recorded runs, not claimed.

The same line governs work that *builds* something. The rules index was once built by a model walking prose steps: scan, parse, count, classify, generate, report. Every step was mechanical. `scripts/rules-index.sh` now owns the build.

One step was genuinely model-shaped, and it was **cut, not ported**. Semantic conflict detection asked a model to compare rule content and publish a resolution table. Two competent reviewers would *not* always agree on it, so the table read as authoritative while being a guess. What replaced it lists which rules match the same token, and in what order they apply. It does not claim whether they agree.

No gate ships with an override flag. Some checks cannot be a script: whether a design reasons soundly, or whether a rule violation has a defensible reason. There an agent (the Standards Agent, the Research Synthesis Agent) does judgment work on purpose. A human reviews whether code is well *designed* at the phase gate. The Adversarial Verifier checks whether the *tests* have teeth, and returns evidence, such as a surviving mutant, rather than an opinion. [`docs/quality-engineering-strategy.md`](quality-engineering-strategy.md) argues where that line sits.

The takeaway: where the answer is the same for every reviewer, a script or hook decides. A model judges only what a script cannot.

---

## Quality dimensions: from the project's choice to the PR

Passing tests is one quality dimension. The registry is a file, [`context/quality-registry.yaml`](../context/quality-registry.yaml), that lists 53 in nine families. For each one it records what it asks, the files that check it, its pinned standard, its default mode and its cadence. Cadence means how often it is read.

A project can override any of them in an optional `.sparkle/quality.md` (`templates/quality-template.md`). Every reader takes the merged view from one script, so the merge is written once. The source is [`docs/quality-programme-design.md`](quality-programme-design.md).

```mermaid
flowchart LR
    Reg["context/quality-registry.yaml<br/>53 dimensions, defaults"] --> Eff
    Q[".sparkle/quality.md<br/>enforce / advise / off / n/a"] --> Eff["quality-topology-check.sh<br/>--effective"]
    Probe["sparkle-probe.sh<br/>=== QUALITY === covered: lines"] -.->|"ignite: --propose --covered"| Q

    Eff --> Lint["taxonomy-lint.sh verification-method<br/>a spec AC per raised dimension"]
    Eff --> GraphQuality["scout-graph-check.sh quality<br/>quality.md passes its own check"]
    Eff --> Lens["quality-lenses.sh --inject<br/>which context/lenses/ the standards agent gets"]
    Eff --> Ev["quality-evidence.sh<br/>one evidence line per dimension per phase"]
    Eff --> CI["quality-ci.sh<br/>.github/workflows/sparkle-quality-per-pr.yml"]
    CI --> CIV["sparkle-verdict job<br/>Sparkle at its release tag runs --verdict"]
    CI --> Sched["sparkle-quality-nightly.yml / -weekly.yml<br/>readings job (read-only), then record job"]
    Sched --> Iss["scheduled-issues.sh<br/>a GitHub issue per failing dimension, closed on a pass"]
    Sched --> RB["sparkle-readings branch<br/>readings/&lt;id&gt;.tsv, orphan, append-only"]
    RB --> Prof

    Lens --> LensesDelivered["commit-guard.sh lenses-delivered<br/>every lens was sent"]
    Lens --> ReportAgrees["commit-guard.sh report-agrees<br/>the report agrees with itself"]
    Ev --> TP["trust package<br/>Quality bullet + Not covered"]
    Ev --> Prof["quality-profile.sh<br/>the sparkle profile"]
    Prof --> TP
    Prof --> Go["/sparkle:go status"]
    Prof --> Verd["--verdict<br/>exit 0 sparkles / exit 1 names what falls short"]
    Prof --> Base["ignite's last step<br/>the first profile, covered list beside it"]
```

The trust package is the evidence section of a PR, with its `### Not covered` list.

| Mode | Effect | Counted by `--verdict` |
|---|---|---|
| `enforce` | Its checker runs and a failure blocks | Yes. It fails if below target or hollow (no fresh reading) |
| `advise` | Its checker runs and reports, and never blocks | No |
| `off` | Not checked. Its evidence line reads "not covered" | No |
| `n/a — <reason>` | Does not apply to this project. The reason is recorded | No |

With no `quality.md`, the registry's defaults apply: 14 dimensions enforced and 4 advised: `readability-complexity`, `code-smells`, `testability` and `naming-glossary`. Those are the checks the build ran before the registry existed.

`/sparkle:ignite` proposes a `quality.md`. It sorts what fits the project into three groups:

- **Ready:** a checker, a target and a per-phase reading already exist, so ignite recommends it as `advise`.
- **Needs setup:** the dimension needs something first, such as a coverage command. Ignite asks for it. Each one you give no answer for is tracked in `.sparkle/roadmap/quality-gaps.md`.
- **Cannot check yet:** shown as a count only.

Ignite writes the file only if you say yes. It then offers the CI workflow (`quality-ci.sh`), which runs the same test, build and lint commands as build's verifier. The generated workflows pin every GitHub Action by commit SHA, and `quality-ci.sh --check` (its `pins` check) fails any tag pin. `/sparkle:doctor`'s `quality-topology` check checks `quality.md`, and `generated-ci` checks that the generated workflow has not drifted.

The nightly and weekly workflows run as two jobs. A read-only `readings` job runs the project's install and tests. A separate `record` job is the only one with write rights. It records the readings and opens issues.

Separately, the verifier runs `scripts/ci-parity.sh` (the CI parity report). It reports any command in the project's workflows that the build did not run. That is a report, never a gate.

A dimension is read when its **cadence** says so, not always in build:

- Build reads the per-phase, per-pr and per-push ones.
- `latency` has the cadence `verify`. Build writes its evidence line as `pending`. `/sparkle:verify` measures it and fills it in with `quality-evidence.sh --verify`. A backend's Apdex score comes from `scripts/latency-apdex.sh --verify`. A UI's Core Web Vitals come from `scripts/web-vitals.sh`, fed by the lines the browser run keeps. A line still `pending` when the task closes reads "not covered".
- A dimension that runs nightly, weekly or at release reads `skipped — runs <cadence>, not per phase` in build. Its reading lives on the `sparkle-readings` branch.
- `testability` has a checker, `scripts/testability-scan.sh`. It counts a phase's changed source files that no test names. It is advised by default, so it reports and never blocks.
- When `output-accuracy-evals` or `grounding` is on and the phase has an LLM surface, the verifier runs `scripts/eval-run.sh --tag phase` (the evals check). The command in `profile.md` § Commands › Evals prints one `pass|fail <case-id>` line per case. Only cases tagged `phase` count each phase. If no case is tagged, the full set runs. The update of Sparkle's files reads the pass ratio, and the ratio of the cases tagged `grounding`, from that run's record. A nightly job runs the full set through `scripts/eval-nightly.sh`. It has no API key yet, so an eval command that calls a model reads "not covered" there.

On an existing codebase, the probe's `=== QUALITY ===` section lists config files that already cover a dimension, such as a coverage config, Dependabot or a linter. `--propose --covered` shows them as a hint beside the dimension. It never drops a dimension from what ignite proposes. A config file is never a reading, so it marks nothing as met.

`quality-profile.sh --verdict` gives one yes-or-no answer. It exits 0 when every counted `enforce` dimension meets its target with a fresh reading. It exits 1 and names each one that does not. A project with no evidence line yet gets exit 0 and "nothing measured yet — verdict not applied".

The generated workflow runs it on every pull request. Its `sparkle-verdict` job checks Sparkle out a second time, pinned at the release tag of the version that wrote the file. Each release's merge to main gets the tag `v<version>`. It uses the project's `SPARKLE_TOKEN` secret. Then `scripts/quality-ci-verdict.sh` lays the pull request's task file over the metadata branch (`docs/quality-programme-design.md` § Sparkle on the CI runner, and the verdict step).

The takeaway: a project picks each quality dimension's mode in `.sparkle/quality.md`, and the PR shows one evidence line for each.

---

## Where to go deeper

This guide only orients. Each file below is the source of truth for its topic.

| Topic | Read |
|---|---|
| Using Sparkle day to day, no engineering background assumed | [`docs/user-guide.md`](user-guide.md) |
| How Scout splits a request and how the plan view reads git | [`context/scout.md`](../context/scout.md) |
| How a bug hunt and a docs review work, and why they are shaped this way | [`context/sweep-findings.md`](../context/sweep-findings.md), [`docs/whole-repo-sweeps-design.md`](whole-repo-sweeps-design.md) |
| Branch and PR routing, protected-branch hygiene, the metadata branch | [`context/branch-routing.md`](../context/branch-routing.md) |
| The learning step and the rolling learning PR | [`context/learning.md`](../context/learning.md) |
| The quality dimensions, their checkers and defaults, and the decisions behind them | [`context/quality-registry.yaml`](../context/quality-registry.yaml), [`docs/quality-programme-design.md`](quality-programme-design.md) |
| Which model tier an agent should run at, and why | [`context/model-selection-strategy.md`](../context/model-selection-strategy.md) |
| Why subagents are dispatched the way they are (in the background, recorded when they finish) | [`context/subagent-dispatch.md`](../context/subagent-dispatch.md) |
| The prompt-caching trade behind dispatch-prompt layout | [`context/cacheable-prompt-layout.md`](../context/cacheable-prompt-layout.md) |
| Why TDD enforcement is not a file-classifying script | [`docs/quality-engineering-strategy.md`](quality-engineering-strategy.md) |
| How agents are filed by what they do, and the roster's half-fits | [`context/capability-shapes.md`](../context/capability-shapes.md) |
| Every outbound network call, when it runs and what it sends | [`docs/network-calls.md`](network-calls.md) |
| How one phase is built, step by step | [`commands/build.md`](../commands/build.md) and `context/build-steps/` |
| The standard this plugin's own code is held to | [`docs/guiding-principles.md`](guiding-principles.md) |
| Open questions, known gaps, planned work | [`ROADMAP.md`](../ROADMAP.md) |
| What shipped and when | [`CHANGELOG.md`](../CHANGELOG.md) |
