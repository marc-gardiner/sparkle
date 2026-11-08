# Sparkle Technical Guide

How Sparkle is built, in pictures. This is an orientation map for anyone reading the
codebase for the first time — a contributor, an integrator, someone deciding whether to
adopt it — not a replacement for the documents it points to. If a diagram here and the
doc it links to ever disagree, the linked doc is correct; open an issue against this one.

**Not this document:**
- **How to use Sparkle day to day** → [`docs/user-guide.md`](user-guide.md) (written for
  non-developers; if you just want to run `/sparkle:build`, start there instead).
- **The standard Sparkle's own code is held to** →
  [`docs/guiding-principles.md`](guiding-principles.md) (context economy, agent-security
  posture, vendor neutrality, reviewer load, agent-facing prose craft — read before a
  non-trivial change to `commands/`, `agents/`, or `context/`).
- **The full rationale behind any one diagram** — each section below names its canonical
  source; that file carries the "why," this one only carries the "what" and the "how it
  connects."

---

## 1. System at a glance

Sparkle is a Claude Code plugin: markdown command definitions, markdown subagent
methodologies, markdown context files loaded on demand, and a
set of deterministic bash gates — no compiled code, no server. It ships once
(`marc-gardiner/claude-marketplace`) and runs inside every project that installs it.

```mermaid
flowchart LR
    subgraph Host["Claude Code (host CLI)"]
        CLI["/sparkle:* slash commands"]
    end

    subgraph Plugin["Sparkle plugin — this repo"]
        Commands["commands/*.md"]
        Agents["agents/*.md<br/>subagent methodologies"]
        Context["context/*.md<br/>progressive context, loaded on demand"]
        Scripts["scripts/*.sh<br/>deterministic Tier 0 gates"]
        Hooks["hooks/hooks.json<br/>PreToolUse / PostToolUse backstops,<br/>PermissionRequest, SessionEnd"]
    end

    subgraph Project["Consumer project"]
        SparkleDir[".sparkle/ folder<br/>tasks, roadmap, standards, architecture..."]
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

Three things worth noticing here before the rest of the guide:

- **The session coordinates; agents do the focused work.** A command runs the shared entry
  prologue (§5), then its own steps in the session, handing each focused job to a subagent
  or a script, where context is fresh and narrow. `/sparkle:build` and `/sparkle:task` run a
  whole pipeline this way (§3).
- **Context is pulled, not pushed.** Nothing loads `context/` wholesale. A command or
  agent reads exactly the files its current step needs — see §5.
- **The `.sparkle/` folder and git are the only shared state.** There is no database and no server-side session.
  Everything Sparkle "remembers" between commands, between tasks, and between
  contributors is a file in `.sparkle/`, committed to git like any other change, or a git
  branch (work in progress, §2).

---

## 2. The lifecycle

Every request starts at **Scout**, which splits it into session-sized tasks and gives each the
steps it keeps. A human approves that plan before any task starts. From there a task starts at
`/sparkle:task` or `/sparkle:spec`, depending on whether it keeps `spec`, and ends at `/sparkle:close`. Canonical source for the split:
[`context/scout.md`](../context/scout.md); each command's own file holds its steps.

```mermaid
flowchart LR
    Req["a request"] --> Scout["Scout<br/>trace, measure, split into tasks"]
    Scout --> Approve{"human approves the task graph<br/>(silent for one task that keeps<br/>every quality step and verify)"}
    Approve --> Route{"does the task keep spec?"}

    Route -->|"no: at most 3 files,<br/>no open design question"| Task["/sparkle:task<br/>TDD, verifier, standards, adversarial (each unless dropped), commit"]
    Route -->|"yes"| Plan["/sparkle:spec<br/>spec, acceptance criteria, tests"]
    Plan --> Design["/sparkle:design<br/>only if a decision is open"]
    Design --> Build
    Plan --> Build["/sparkle:build<br/>one phase per run (§2b)"]
    Build --> Approval{"phase approval<br/>human reviews the phase"}
    Approval -->|"next phase"| Build
    Approval -->|"last phase"| Verify["/sparkle:verify<br/>run it the way a user would,<br/>then write the capture"]

    Task --> Verify
    Task -.->|"--full"| Build
    Verify --> Close["/sparkle:close<br/>close-out, learned rules, PR"]
    Verify -.->|"optional"| Reflect["/sparkle:reflect<br/>deeper look"]
    Reflect -.-> Close
```

The four stages are `spec -> build -> verify -> close`; a task that drops `spec` skips it and
`build` and runs through `/sparkle:task`. `/sparkle:verify` is required: it opens a browser for
a web app and runs the project's real command or request for anything else, then writes a short
capture of how the task went (`.sparkle/reflection/<slug>-capture.md`) from records that
already exist. `/sparkle:close` needs that capture, and takes its learned rules from it.
`/sparkle:reflect` is optional, and close reads its reflection too when there is one.

Scout runs once per request, not once per task. Its graph is saved as `tasks:` in
`.sparkle/roadmap/<feat-slug>.md`, and each task is then run in a session of its own. Each task
names the steps it keeps and the steps it drops, with a reason for every drop; the human approves
a dropped quality step, or a dropped `verify`, in its own marked row (`context/scout.md` S5).
`/sparkle:research` can run ahead of any of this when an approach is still open, and
`/sparkle:brainstorm` is the conversational front door to the same graph.

Commands that configure the repo or generate knowledge rather than advance a task
(`/sparkle:c4`, `/sparkle:rules-index`, `/sparkle:ignite`, `/sparkle:doctor`,
`/sparkle:roadmap`) sit outside this flow.

### The plan is the tracker

Sparkle keeps no record of where a half-finished task stopped. The plan view,
`scripts/scout-ready.sh`, reads that from git:

| State | How git says so |
|---|---|
| done | `.sparkle/completed/<slug>-closeout.md` is on the metadata branch (the row also shows the model and tokens used) |
| in progress | a `task/<slug>` or `feature/<slug>` branch exists; the row names the branch, its owner and the step |
| ready | not started, and every task it is blocked by is done |
| blocked | not started, and a task it is blocked by is not done |

`/sparkle:go` shows this view. A command that dies is run again; `/sparkle:build` builds the
first unchecked phase in `## Implementation Roadmap`. A session can also be picked up with
Claude Code's own `/resume`.

Three order checks stayed, as scripts, because they prove quality work happened rather than
record where a task is: `scripts/phase-approval-check.sh` (a phase starts only after the one
before is approved), `scripts/investigation-guard.sh` I9 (fix-loop ceilings), and
`scripts/commit-guard.sh` C6 (the TDD, verifier, standards and adversarial agents ran in this phase, for a no-spec task those it keeps).

### 2b. Inside one build phase — the fix loops

One phase's build is nested retry loops, each with its own budget and its own gate. It is
run by the `/sparkle:build` session — one phase, human reviews after (see §3).

```mermaid
flowchart TD
    Start(["one phase begins"]) --> Build["Step 3: TDD Agent<br/>tests RED, then GREEN"]

    Build --> Aff
    subgraph IntLoop["Step 7: affected tests, then full suite + build + lint (+ spec, opt-in), one ceiling of 2"]
        Aff["7.0: affected tests<br/>one run, no agent"] --> AG{"pass?"}
        AG -->|"fail"| IF["TDD Agent: investigate, then fix"] --> Aff
        AG -->|"pass"| Int["Verifier Agent<br/>+ CI parity report, never a gate"] --> IG{"pass?"}
        IG -->|"fail"| IF
    end

    IG -->|"pass"| Standards
    subgraph ReviewLoop["Step 8a: standards, 8b: adversarial"]
        Standards["Standards Agent<br/>lenses pasted into its prompt;<br/>its report checked against itself"] -->|"findings"| RF["fix"] --> Standards
        Standards -->|"clean"| Adv["Adversarial Verifier<br/>mutation, edge cases, and the<br/>techniques the diff calls for"]
        Adv -->|"real defect"| RF
    end

    Adv -->|"survivor logged / clean"| Docs["Steps 9-10: docs, tick the phase,<br/>Trust Ledger + quality evidence lines"]
    Docs --> Commit["Step 11: commit, then commit-guard<br/>(C6 the agents ran, C7 the lenses were sent,<br/>C8 the standards report agrees with itself,<br/>C9 the rules were sent)"]
    Commit --> Approval(["phase approval — human reviews before the next phase"])
```

Every fix loop carries a **ceiling** (`investigation-guard.sh` I9) — a loop hitting its
budget with the check still failing is a halt, not silent retries forever. The other
recovery path is the **Recovery Ladder**: when a subagent reports an artifact that turns out
to be missing from the worktree, it fires from any step that dispatches a worker and re-runs the specific
step that lost its artifact. It's documented in `commands/build.md`, and
logged to the task file's `## Guard & Recovery Log`.

---

## 3. Tiered orchestration — cheap glue, expensive where it counts

`/sparkle:build` runs one phase's whole pipeline (§2b) in the session itself and dispatches
the workers: one orchestration level, then leaves, the same shape as `/sparkle:task`'s no-spec
path. The orchestration runs on the session's model; the workers run at their own tiers. Until
v16.4.0 a Sonnet `build-orchestrator-agent` sat between the command and the workers. It was
folded into the command for less surface and one orchestration shape instead of two
([fold record](design-records/2026-11-02-agent-fold-design.md) § 3, § 12).

```mermaid
flowchart TD
    BO(["/sparkle:build &lt;slug&gt; — the session<br/>its own model — runs one phase, Steps 0.4–12"])

    BO --> W1["TDD Agent<br/>Sonnet — RED then GREEN"]
    BO --> W3["Verifier<br/>Haiku — run and report"]
    BO --> W4["Standards Agent<br/>Sonnet — rules + the lenses it is handed"]
    BO --> W6["Adversarial Verifier<br/>Opus — mutation, edge cases and more, evidence not opinion"]
    BO --> W5["Documentation Agent<br/>Haiku — Sparkle file updates"]

    BO --> Done(["Step 12: the human approves the phase, then runs the next"])
```

The phase boundary is where a human approves the phase against its acceptance criteria, using the evidence it produced (its Trust Ledger block), and there is no mode that skips it.
An outer tier that drove every remaining phase back-to-back — `/sparkle:auto-build`, plus its
own phase-review and final-review agents — was removed in ROADMAP Phase 52: it never got the
blast-radius circuit breaker or the benchmarking that would justify running unattended, and
carrying an unproven autonomous tier contradicted this repo's own guiding principles
([`docs/guiding-principles.md`](guiding-principles.md) Lens 2, Principles 6 and 7).

The other multi-agent commands have the same single layer — one dispatcher, several
specialists:

| Command | Fans out to | Model tier(s) |
|---|---|---|
| `/sparkle:design` | Architecture, User Journey, UI/UX, Algorithm design agents | Opus (Architecture, Journey, Algorithm) / Sonnet (UI/UX) |
| `/sparkle:research` | Framing → 5 research lane agents → Synthesis → Adversarial / First-Principles (the session writes the `/sparkle:spec` handoff itself) | Sonnet (framing, lanes) / Opus (synthesis, adversarial) |
| `/sparkle:c4` | code → component → container → context → annotator → backlink → verifier, plus entity/glossary aggregators | Haiku (code, aggregators, annotator, backlink, verifier) / Sonnet (component, container, context) |
| `/sparkle:verify` | Walker (one per journey section) → Synthesizer → E2E Spec Writer | Sonnet (walker, synthesizer) / Haiku (spec writer) |

Full rationale for every tier assignment lives in one place —
[`context/model-selection-strategy.md`](../context/model-selection-strategy.md) — and
every agent's `model:` frontmatter should trace back to a row in that table, not to a
sibling agent it happened to be copied from.

---

## 3a. The capability map — what agents *do*, as opposed to who calls them

§3 answers *who dispatches whom*. It cannot answer *do any two of these do the same job*,
because the roster is named after callers: an agent is `e2e-`something because `/sparkle:verify`
needed it first, not because walking a live app is an E2E-specific act. Sort by owning command
and duplication hides in plain sight — `research` and `c4` own the most agents, and
`go`/`doctor`/`roadmap`/`rules-index` own none, which is a fact you can already get from `ls`.

So the map is keyed on **capability shape**, with the owning command demoted to a column.
Six shapes, closed, defined in
[`context/capability-shapes.md`](../context/capability-shapes.md):

| Shape | What it does | What makes it distinct |
|---|---|---|
| `walk` | Drives a live, running system step by step and records what it observed | The only shape whose input is a **runtime**, not a file |
| `extract` | Reads a corpus it does not control — a source tree, the web, official docs — and emits structured, graded facts | One input domain in, one artifact out; no merging |
| `aggregate` | Fan-in: reads many sibling artifacts and merges them into one | Its inputs are *other agents' outputs* |
| `author` | Writes a new artifact from context and judgment | No corpus to extract from and no siblings to merge |
| `verify` | Re-derives a claim independently and returns a verdict | Changes nothing it inspects |
| `mutate` | Changes the repository — source, tests, docs at declared markers, or the working tree | The only shape that writes **outside `.sparkle/`** |

**The map is generated, not written here.** A table pasted into this file would be a copy, and
copies drift — the same defect `CLAUDE.md` already records against its own Commands table,
which had silently lost two rows before anyone noticed. Print the live one:

```bash
bash scripts/agent-registry-guard.sh --map
```

It reuses the guard's existing A1/A2 resolution, so the roster it prints is the roster that
dispatches. Three fail-closed checks keep the shape table honest against it: an agent with no
shape row (`M1`), a row naming a dead agent (`M2`), a shape outside the closed set (`M3`).
Adding an agent without classifying it turns `tests/scripts/agent-registry-guard.test.sh` red.

### What the map showed

The map's one derived column is a **tool-grant fingerprint** — the agent's `tools:` list
normalized to a set and given a short id. Two agents in the same shape carrying the same
fingerprint have indistinguishable capability *and* indistinguishable permissions, which is
either a merge candidate or a difference that should have shown up in the grant and did not.
That pairing is computed, so it is evidence rather than a reviewer's impression.

Findings from the roster as of 2026-09-03 (the `verify` bullet updated for the Phase 61
reviewer split), all reproducible from the command above:

- **`walk` is two agents that differ only in what they write at the end.**
  `e2e-walker-agent` and `ux-walker-agent` share a 14-entry tool grant, byte for byte, and
  both drive a live app in a browser. One writes journey findings for `/sparkle:verify`,
  the other drafts `ux-patterns.md` for `/sparkle:ignite ux`. The browser-driving half is
  identical; only the output contract differs.
- **Fan-in aggregation ships under four names.** `c4-entity-aggregator-agent`,
  `c4-glossary-aggregator-agent`, `research-synthesis-agent` and `e2e-synthesizer-agent` all
  merge sibling artifacts into one, all on the same four-tool grant. They split cleanly on one
  axis the shape does not capture: the two C4 aggregators declare themselves "mechanical merge,
  no synthesis" and run at Haiku, while synthesis and the E2E synthesizer assign verdicts and
  run at Opus and Sonnet. `aggregate` is currently one word covering two cost profiles.
- **`c4-annotator-agent` and `c4-backlink-agent` are a second identical pair** — same shape,
  same four-tool grant, same model, same command, same pass. Both do marker-scoped edits into
  already-written docs. This one was not in the review that commissioned the map; it fell out
  of the fingerprint.
- **Five research lanes are one agent with five prompts.** `research-academic-research`,
  `research-deep-research-agent`, `research-docs`, `research-oss-production` and
  `research-practitioner-discourse` share a grant and a shape; what differs is which corpus
  each is pointed at. That may well be the right design — but it is a design choice nothing
  had stated.
- **`verify` holds a wide tier spread on one grant.** `build-standards-agent` (Sonnet) and
  `build-verifier-agent` (Haiku) are the same shape on the same four-tool grant at different
  tiers. `build-standards-agent` is the conformance half of the old `build-code-reviewer-agent`,
  which was doing two unrelated jobs; ROADMAP.md Phase 61 split it, moving the *"are the tests
  any good?"* half to `build-adversarial-verifier-agent` — filed `mutate`, not `verify`, because
  it writes tests and drives a mutation tool over source to produce its evidence.

### What the map answered

Three questions were blocked on it. The map answers them as findings; **acting on any of them
is separate work and deliberately not done here.**

**(a) Is the walker / report-writer / spec-writer trio actually E2E-specific?** No. The `e2e-`
prefix names the shape, not the caller — the walker family is owned by two different
commands (the three `e2e-*` agents by `/sparkle:verify`, `ux-walker-agent` by `/sparkle:ignite`), which is already visible in the
map's owning-command column and is not what a prefix is for. `walk` in particular is general
capability: driving a live app and recording what happened is the same act whether the output
is an E2E finding or a UX pattern. The report-writer and spec-writer are weaker cases —
`e2e-synthesizer-agent` sits in `aggregate` beside a research agent and a C4 agent, so it is
general; `e2e-spec-writer-agent` sits in `author` but declares itself "structured
templating," which makes it neither clearly general nor clearly E2E-shaped.

**(b) Does `/sparkle:design` earn its own command?** The map does not settle it, and says so.
Its four agents all sit in `author`, but neither tier nor grant sets them apart: three run at
Opus and `design-uiux-agent` at Sonnet, `spec-writer-agent` is also an Opus `author`, and three
of the four share grant G5 with `e2e-spec-writer-agent` while `design-user-journey-agent` has
G4. So the shape gives no argument either way. What the map
cannot see is invocation: whether the lanes that would nest them (`spec`, `build`) actually
reach for design work often enough to justify the nesting. That is a usage question, and no
usage data exists. Marc's standing call is **no action** on this until the map exists; the map
now exists and hands back no shape argument plus a missing measurement, not a verdict.

**(c) Is the command surface cohesive enough for `/sparkle:go` to sit at the top of it?** By
ownership, yes with one visible seam: some commands own no agents (`go`, `doctor`, `roadmap`,
`rules-index`, `brainstorm`, `close`). The ones that do are the multi-agent fan-outs of §3
(`build`, `c4`, `research`, `design`, `verify`), `task` (which shares build's verifier,
standards and adversarial agents), and single-agent `spec`, `reflect` and `ignite`.
`scout-agent` declares no owning command; `task`, `brainstorm` and `roadmap` reach it through
`context/scout.md`. The seam is that `ux-walker-agent` is owned by
`/sparkle:ignite` while its three siblings are owned by `/sparkle:verify` — one capability
reached through two front doors, which is a cohesion cost the naming currently hides.

### Where the vocabulary bent

The review that commissioned this map proposed five shapes — walk, extract, aggregate, author,
verify — to be confirmed against the real roster rather than assumed. Confirming them **added
two**: nine agents wrote to the repository or dispatched other agents, and neither act is
authoring an artifact from evidence. `mutate` and `orchestrate` existed because filing those
nine under `author` would have erased the one distinction with a security consequence — which
agents can touch source code.

`orchestrate` had exactly one member, `build-orchestrator-agent`, the only agent granted
`Task`. It was dropped in v16.4.0 when that agent folded into `/sparkle:build`. No agent now
holds `Task` or `Agent`, so no agent can dispatch another; only a command's session does.
`tests/scripts/agent-registry-guard.test.sh` pins that.

Five agents half-fit their shape. Those are recorded in
[`context/capability-shapes.md`](../context/capability-shapes.md) § Half-fits rather than
rounded off, because a half-fit is evidence about the vocabulary.

---

## 4. Sparkle's files and where writes land

`.sparkle/` holds the shared state (§1). Every path in it falls into exactly one of two
buckets, and the bucket decides which branch a write rides and which branch it's PR'd
against. Canonical source: [`context/branch-routing.md`](../context/branch-routing.md).

```mermaid
flowchart LR
    subgraph Buckets["Every .sparkle/ path is exactly one of these"]
        CS["Core State — global, cross-task<br/>product.md, standards.md, architecture.md,<br/>technology.md, roadmap/, agent-rules/, completed/, c4/"]
        WS["Work-Specific — one task's artifacts<br/>tasks/&lt;slug&gt;.md, design/, reflection/"]
    end

    CS -->|"chore/sparkle-admin<br/>rolling PR"| MB(("metadata_branch"))
    WS -->|"feature/&lt;slug&gt; or task/&lt;slug&gt;<br/>rides with the code diff"| PT(("pr_target"))
    MB -.->|"collapses to one branch when<br/>pr_target == metadata_branch (the default)"| PT
```

One thing this diagram can't show but matters in practice: **Sparkle never commits or
merges locally into a protected branch** (invariant 5) — every write above lands on a routed
branch first; only a merged PR reaches `metadata_branch` or `pr_target`.
`hooks/protected-branch-guard.sh` is the local backstop; it is not a substitute for the
consuming repo's own GitHub branch protection.

---

## 5. Progressive context loading

No command or agent reads `context/` wholesale. The mechanism that keeps that true has two
parts:

- **The entry prologue is authored once.** Every command used to restate its own
  version of "check preconditions, sync the branch, resolve the slug" in its own numbering
  scheme; that's gone. It's one chain now — context line, discovery, version check, clean-tree
  check, slug resolution, branch sync, checkout, phase gate, agent-rules index — written once in
  [`context/preflight.md`](../context/preflight.md). A step that doesn't apply to a
  command (a read-only command needs no clean-tree check) is simply not run.
- **Everything past the prologue is branch-scoped.** A build step reads
  `context/build-steps/step<N>-*.md` (for example `step3-tdd.md`) only for the step it's
  currently executing; `/sparkle:verify` loads only one of `context/verify/e2e.md` (a browser
  walk) or `context/verify/entry-point.md` (anything else). The test for whether something belongs inline versus behind a
  pointer is *branching*, not length: inline what every invocation needs, push behind a
  pointer what only some invocations reach.

This is Lens 1 of `docs/guiding-principles.md` ("Reduce, Offload, Isolate") in practice —
that document is the standard this mechanism is held to; this section is only the
mechanism.

---

## 6. Deterministic gates vs. model judgment

A recurring design choice across the plugin: **anything two competent reviewers would
always agree on is a script, not a prose instruction asking the model to notice and
self-report.** A sample of the load-bearing ones — not the complete set, which is
`scripts/*.sh` and `hooks/*.sh` with a header comment on every file:

| Gate | Fires at | Checks |
|---|---|---|
| `scripts/scout-graph-check.sh` | Scout, before the human approves | Scout's task graph: fields, no loops, every task under its context budget, every step kept or dropped with a reason, and the project's `quality.md` passing its own check (G1…G16) |
| `scripts/scout-ready.sh` | `/sparkle:go` and on demand | The plan view: each task is done, in progress, ready or blocked, read from git |
| `scripts/taxonomy-lint.sh` | `/sparkle:spec`, `/sparkle:build` | A task file's taxonomy fields (rules T-001…T-010) |
| `scripts/investigation-guard.sh` | Build Steps 7, 8a, 8b | A fix loop recorded a real root-cause investigation before editing, not just a re-edit, and stayed under its ceiling of applied fixes (I9) |
| `scripts/phase-approval-check.sh` | `/sparkle:build` Step 0.4 and phase gate; `/sparkle:reflect` phase gate | Every phase already built has its Trust Ledger evidence and a human-approved phase gate |
| `scripts/adversarial-guard.sh` | Build Step 8b | Every test the adversarial verifier keeps carries its recorded clean-pass / variant-fail proof |
| `scripts/adversarial-techniques.sh` | Build Step 8b, before dispatch | Not a gate: decides from the diff and the task file which attacks the adversarial verifier runs, and prints why |
| `scripts/commit-guard.sh` | `/sparkle:build` Step 11, and `/sparkle:task`'s no-spec path after its commit | Every file a subagent reported writing is actually in the commit; the working tree is clean after; the TDD, verifier, standards and adversarial agents each ran (C6; on a no-spec task, each one the task keeps); the last standards dispatch carried every lens the loader lists, unedited (C7), and its kept report agrees with itself (C8, `scripts/standards-report-check.sh`); the last TDD and standards dispatches carried every agent rule `scripts/agent-rules-select.sh` selects, unedited (C9) |
| `scripts/reference-guard.sh` | CI | Every path the plugin's own prose points at actually exists |
| `scripts/rules-safety-guard.sh` | `/sparkle:rules-index`, and `hooks/learned-rules-guard.sh` before a commit | A user-supplied agent rule contains no prompt injection, role hijacking, or non-dev content |
| `scripts/pr-body-guard.sh` | Every PR by a contributor; `/sparkle:close` runs it with `--require-trust-package` | The PR body follows `context/pr-conventions.md` § 1; carries a `REVIEW: mutating change` line when the branch's diff merges, retires, expires or prunes a learned rule (B5); and (from `/sparkle:close`) carries a non-empty trust package with a `### Not covered` list |
| `hooks/protected-branch-guard.sh` | `PreToolUse` | Blocks a local commit, merge, revert, cherry-pick, `am`, merge-creating pull, or pull of another branch (`--ff-only` and `--rebase` included) on a protected branch, a rewrite of the rolling branch, and any PR merge |
| `hooks/secrets-scan-guard.sh` | `PreToolUse` on commit/push | Blocks a commit, or a push (a branch's first push included), that would introduce a credential; for `git add … && git commit` it also scans what the add will stage |
| `hooks/learned-rules-guard.sh` | `PreToolUse` on commit | Blocks a commit while a learned rule (`.sparkle/agent-rules/_learned/`) that fails `scripts/rules-safety-guard.sh` is staged or in the working tree, so an unsafe rule is never committed (the index rebuild only leaves it out of the index) |
| `hooks/dispatch-record.sh` | `PostToolUse` on `Agent` | Records each subagent dispatch that ran, and re-hashes each lens and agent-rule block in its prompt, and keeps the standards agent's report; the evidence `commit-guard.sh` C6, C7 and C8 check. Never blocks |

The same line governs work that *builds* something rather than checking it.
`/sparkle:rules-index` used to walk a series of prose steps — scan, parse frontmatter, count
lines, classify, generate, report — every one of them mechanical, all of them run by a
model. `scripts/rules-index.sh` now owns the build and the command is a wrapper.

The step that was genuinely model-shaped got **cut, not ported**: semantic conflict
detection asked a model to compare rule content and publish a resolution table. That is
the ladder's test failing in the other direction — two competent reviewers would *not*
always agree, so the table read as authoritative while being a guess. What replaced it
lists which rules match the same token and in what order they apply, and claims nothing
about whether they agree.

None of these ship with an override flag. Where a check *can't* be reduced to a script —
whether a design document reasons soundly, whether a rule violation has a defensible
justification — that's where an agent (the Standards Agent, the Research Synthesis Agent) is
deliberately doing judgment work a script structurally cannot. Whether code is well
*designed* is left to the human at the phase gate; whether its *tests* have teeth is the
Adversarial Verifier's, which returns evidence (a survived mutant) rather than an opinion.
`docs/quality-engineering-strategy.md` is the fuller argument for where that line sits.

---

## 7. Quality dimensions — from the project's choice to the PR

Tests passing is one quality dimension. The registry,
[`context/quality-registry.yaml`](../context/quality-registry.yaml), lists 53 in nine families:
for each, what it asks, the files that check it, its pinned standard, its default mode and how
often it is read. A project overrides any of them in an optional `.sparkle/quality.md`
(`templates/quality-template.md`). Every reader takes the merged view from one script, so the
merge is written once. Canonical source: [`docs/quality-programme-design.md`](quality-programme-design.md).

```mermaid
flowchart LR
    Reg["context/quality-registry.yaml<br/>53 dimensions, defaults"] --> Eff
    Q[".sparkle/quality.md<br/>enforce / advise / off / n/a"] --> Eff["quality-topology-check.sh<br/>--effective"]
    Probe["sparkle-probe.sh<br/>=== QUALITY === covered: lines"] -.->|"ignite: --propose --covered"| Q

    Eff --> Lint["taxonomy-lint.sh T-005<br/>a spec AC per raised dimension"]
    Eff --> G16["scout-graph-check.sh G16<br/>quality.md passes its own check"]
    Eff --> Lens["quality-lenses.sh --inject<br/>which context/lenses/ the standards agent gets"]
    Eff --> Ev["quality-evidence.sh<br/>one evidence line per dimension per phase"]
    Eff --> CI["quality-ci.sh<br/>.github/workflows/sparkle-quality-per-pr.yml"]
    CI --> CIV["sparkle-verdict job<br/>Sparkle at its release tag runs --verdict"]
    CI --> Sched["sparkle-quality-nightly.yml / -weekly.yml<br/>the scheduled checker, then readings-record.sh"]
    Sched --> Iss["scheduled-issues.sh<br/>a GitHub issue per failing dimension, closed on a pass"]
    Sched --> RB["sparkle-readings branch<br/>readings/&lt;id&gt;.tsv, orphan, append-only"]
    RB --> Prof

    Lens --> C7["commit-guard.sh C7<br/>every lens was sent"]
    Lens --> C8["commit-guard.sh C8<br/>the report agrees with itself"]
    Ev --> TP["trust package<br/>Quality bullet + Not covered"]
    Ev --> Prof["quality-profile.sh<br/>the sparkle profile"]
    Prof --> TP
    Prof --> Go["/sparkle:go status"]
    Prof --> Svg["quality-profile-svg.sh<br/>radar + per-family pictures"]
    Prof --> Verd["--verdict<br/>exit 0 sparkles / exit 1 names what falls short"]
    Prof --> Base["ignite's last step<br/>the first profile, covered list beside it"]
```

| Mode | Effect | Counted by `--verdict` |
|---|---|---|
| `enforce` | Its checker runs and a failure blocks | Yes: fails if below target or hollow (no fresh reading) |
| `advise` | Its checker runs and reports; it never blocks | No |
| `off` | Not checked; its evidence line reads "not covered" | No |
| `n/a — <reason>` | Does not apply to this project; the reason is recorded | No |

With no `quality.md`, the registry's defaults apply: 14 dimensions enforced and 3 advised, the
checks the build ran before the registry existed. `/sparkle:ignite` proposes a `quality.md`,
recommending every off-by-default dimension that has a checker, a target and a per-phase reading, and fits (it applies to every
project, or to a surface it finds), and writes it only on yes, then offers the CI workflow (`quality-ci.sh`),
which runs the same test, build and lint commands as build Step 7. `/sparkle:doctor` C17 checks
`quality.md`, and C18 checks the generated workflow has not drifted. Separately, the verifier
runs `scripts/ci-parity.sh` in Step 7 (7.4a) and reports any command in the project's workflows it
did not run; that is a report, never a gate. When `latency` is on and the phase touches an API,
it also runs `scripts/latency-apdex.sh` (7.4c), which runs the command `technology.md` § Latency
declares and scores its response times by Apdex; Step 10's evidence line recomputes the score
from that run's record. When `output-accuracy-evals` or `grounding` is on and the phase has an
LLM surface, it runs `scripts/eval-run.sh` (7.4e) the same way: the command `technology.md` §
Evals declares prints one `pass|fail <case-id>` line per case, and Step 10 reads the pass ratio,
and the ratio of the cases tagged `grounding`, from that run's record. `quality-profile-svg.sh`
writes its pictures to
`.sparkle/.local/profile/`; no command shows them yet.

On an existing codebase the probe's
`=== QUALITY ===` section lists config files that already cover a dimension (a coverage config,
Dependabot or Renovate, a linter); `--propose --covered` leaves those out of
what ignite proposes. Ignite's last step shows the first profile with that list beside it. A
config file is never a reading, so it marks nothing as met. `quality-profile.sh --verdict` is the one
yes-or-no answer: exit 0 when every counted `enforce` dimension meets its target with a fresh
reading, exit 1 naming each one that does not. A project with no evidence line yet gets exit 0,
"nothing measured yet — verdict not applied". The generated workflow runs it on
every pull request: its `sparkle-verdict` job checks Sparkle out a second time, pinned at the
release tag of the version that wrote the file (`v<version>`, tagged on each release's merge to
main), with the project's `SPARKLE_TOKEN` secret, and `scripts/quality-ci-verdict.sh` lays the pull
request's task file over the metadata branch (`docs/quality-programme-design.md` § 34).

---

## 8. Where to go deeper

This guide only orients. Each of these is the actual source of truth for its topic:

| Topic | Read |
|---|---|
| Using Sparkle day to day, no engineering background assumed | [`docs/user-guide.md`](user-guide.md) |
| How Scout splits a request and how the plan view reads git | [`context/scout.md`](../context/scout.md) |
| Branch/PR routing, protected-branch hygiene, the metadata branch | [`context/branch-routing.md`](../context/branch-routing.md) |
| The quality dimensions, their checkers and defaults, and the decisions behind them | [`context/quality-registry.yaml`](../context/quality-registry.yaml), [`docs/quality-programme-design.md`](quality-programme-design.md) |
| Which model tier an agent should run at, and why | [`context/model-selection-strategy.md`](../context/model-selection-strategy.md) |
| Why subagents are dispatched the way they are (no polling, no background) | [`context/subagent-dispatch.md`](../context/subagent-dispatch.md) |
| The prompt-caching trade behind dispatch-prompt layout | [`context/cacheable-prompt-layout.md`](../context/cacheable-prompt-layout.md) |
| Why TDD enforcement isn't a file-classifying script | [`docs/quality-engineering-strategy.md`](quality-engineering-strategy.md) |
| The standard this plugin's own code is held to | [`docs/guiding-principles.md`](guiding-principles.md) |
| Cost findings measured under the old Level 3 / orchestrator setup (historical, not reproducible) | [`docs/orchestrator-cost-findings.md`](orchestrator-cost-findings.md) |
| Open questions, known gaps, planned work | [`ROADMAP.md`](../ROADMAP.md) |
| What shipped and when | [`CHANGELOG.md`](../CHANGELOG.md) |
