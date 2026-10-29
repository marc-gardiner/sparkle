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
methodologies, markdown context files loaded on demand, one YAML workflow graph, and a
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
        Graph["graph/workflow-graph.yaml<br/>the lifecycle spine"]
        Scripts["scripts/*.sh<br/>deterministic Tier 0 gates"]
        Hooks["hooks/hooks.json<br/>PreToolUse backstops"]
    end

    subgraph Project["Consumer project"]
        Memory[".sparkle/ folder<br/>tasks, roadmap, standards, architecture..."]
        Code["Source code"]
    end

    GitHub["GitHub<br/>Pull Requests"]

    CLI --> Commands
    Commands -->|dispatches| Agents
    Commands -->|"Read:"| Context
    Agents -->|"Read:"| Context
    Commands -->|query| Graph
    Commands -->|invoke| Scripts
    Hooks -.->|watches| Commands
    Agents -->|read / write| Memory
    Agents -->|read / write| Code
    Commands -->|open / update| GitHub
```

Three things worth noticing here before the rest of the guide:

- **Commands are thin.** A command file is a dispatcher — it runs the shared `entry.*`
  prologue (§5), then hands off to a subagent or a script. The reasoning happens one
  level down, in `agents/`, where context is fresh and focused.
- **Context is pulled, not pushed.** Nothing loads `context/` wholesale. A command or
  agent reads exactly the files its current branch through the workflow graph needs —
  see §5.
- **The `.sparkle/` folder is the only shared state.** There is no database and no server-side session.
  Everything Sparkle "remembers" between commands, between tasks, and between
  contributors is a file in `.sparkle/`, committed to git like any other change.

---

## 2. The lifecycle spine

Every unit of work — a one-file fix, a multi-task feature — moves through the same five
lifecycle lanes, modelled as a graph so the question *"where is this, and what happens
next"* has one answer instead of nineteen commands each half-implying their own. Canonical
source: [`context/workflow-graph.md`](../context/workflow-graph.md); full design and
rationale: [`docs/workflow-graph-design.md`](workflow-graph-design.md).

```mermaid
flowchart LR
    Entry["entry.*<br/>prologue every command runs first"] --> Spec

    subgraph Spec["spec — decide what to build"]
        SR["spec.research<br/>(optional, also an entry point)"] --> SS["spec.scout<br/>split into session-sized tasks"]
        SS --> SSG{"spec.scout-gate<br/>human approves the graph"}
        SSG --> SI["spec.intake<br/>start one task"]
        SI --> SCF{"spec.route-fork"}
        SCF -->|"fast --full"| SkipToBuild["straight to build"]
        SCF -->|"full"| SP["spec.plan"] --> SPG{"spec.plan-gate"}
        SPG --> SCF2{"spec.design-fork"}
        SCF2 -->|"design decision needed"| SC["spec.design"]
    end

    Spec --> Build

    subgraph Build["build — build it, one phase at a time"]
        MPE["build.phase-each — loop, one iteration per phase<br/>(detail: §2b)"]
        FP["build.fast-path — a fast task: one change,<br/>tested and committed by /sparkle:task"]
    end

    MPE --> Verify

    subgraph Verify["verify — prove it actually works"]
        PVG{"verify.verify-gate"} --> PUF{"verify.e2e-fork"} --> PUG{"verify.e2e-gate"}
    end

    Verify --> Learn

    subgraph Learn["learn — capture what it taught"]
        LR["learn.reflect"] --> LRE["learn.rules-extract"]
    end

    Learn --> Land

    SCF -->|"fast"| FP
    FP --> LR

    subgraph Land["land — ship it"]
        LA["land.archive"] --> LP["land.pr"] --> LWC["land.worktree-clean"] --> LDE(["land.done-end"])
    end
```

`spec.scout` runs once per request, not once per task: it writes the feature's graph of tasks
([`context/scout.md`](../context/scout.md)), the human approves it at `spec.scout-gate`, and
each task then enters at `spec.intake` in a session of its own. Scout records no ledger entry,
because no task file exists yet; the graph itself, committed to the roadmap feature file, is
the record.

A node id (`build.phase-each`, `spec.plan-gate`) is not a status label — it is a position
on this graph, and the suffix tells you what kind of node it is: `-check` is a guard,
`-fork` picks one path with no side effects, `-gate` judges finished work and can route
backward, `-each` is a bounded loop, no suffix means real side effects, `-end` means the
run stops there. A work item's position is recorded as an append-only ledger entry in its
own `.sparkle/tasks/<slug>.md`, so interruption recovery is just "re-enter the last
`entered`-with-no-`completed` node" — not a separate recovery mechanism.

One lane sits outside this spine and carries **no ledger entry**, because its commands
generate knowledge or configure the repo rather than advancing a work item: `ops`
(`/sparkle:c4`, `/sparkle:rules-index`, `/sparkle:ignite ux`, `/sparkle:ignite`,
`/sparkle:doctor`, `/sparkle:roadmap`, `/sparkle:ignite e2e`).

`/sparkle:research` is the one command that can go either way. It is a lifecycle node
(`spec.research`, ahead of `spec.intake`) because research is what a task file gets
written from — but `/sparkle:research <topic> --topic` has no work file, so there is no
ledger to append to and it records nothing. The no-provenance rule is stated about the
invocation, not the lane, which is what lets one node cover both modes.

### 2b. Inside `build.phase-each` — the fix loops

This is the part of the graph the design doc calls the hardest case, because one phase's
build is itself nested retry loops, each with its own budget and its own gate. It is
dispatched by `/sparkle:build` — one phase, human reviews after (see §3).

```mermaid
flowchart TD
    Start(["one phase begins"]) --> Build["build.build<br/>TDD Agent: tests RED, then GREEN"]

    Build --> BatchEach["build.batch-each — loop"]
    subgraph BatchLoop["per test batch"]
        BR["build.batch-run"] --> BG{"build.batch-gate"}
        BG -->|"fail"| BF["build.batch-fix"] --> BR
    end

    BatchEach --> IntEach["build.integration-fix-each — loop"]
    subgraph IntLoop["Step 7 — full suite + build + lint (+ spec, opt-in)"]
        IR["build.integration-run"] --> IG{"build.integration-gate"}
        IG -->|"fail"| IF["build.integration-fix"] --> IR
    end

    IntEach --> ReviewGate{"build.review-gate"}
    subgraph ReviewLoop["Step 8a — standards + 8b adversarial"]
        ReviewGate -->|"findings"| RFE["build.review-fix-each — loop"] --> RAF["build.review-apply-fix"] --> ReviewGate
    end

    ReviewGate -->|"clean"| AdvRun["build.adversarial-run<br/>mutation + edge-case tests"]
    AdvRun --> AdvGate{"build.adversarial-gate"}
    AdvGate -->|"real defect"| RFE
    AdvGate -->|"survivor logged / clean"| PhaseGate{"build.phase-gate"}
    PhaseGate --> Commit(["phase committed — human reviews before the next phase"])
```

Every loop here carries a **ceiling** fixed by the itinerary at plan time (the graph
itself can't know, e.g., how many phases a plan needs) — a loop hitting its budget with
the gate still failing is a halt, not silent retries forever. The one loop deliberately
*not* modelled as a graph node is the **Recovery Ladder** (a subagent-reported artifact
that turns out to be missing from the commit): it fires from six different dispatch points
and resumes the specific step that lost its artifact, which doesn't fit a flat
"entered → completed" ledger. It's real, it's documented in
`agents/build-orchestrator-agent.md`, and it's logged to the task file's
`## Guard & Recovery Log` — see `docs/workflow-graph-design.md` §9d for why it stays prose.

---

## 3. Tiered orchestration — cheap glue, expensive where it counts

`/sparkle:build` nests: the command is a thin dispatcher, a `build-orchestrator-agent` owns
one phase's whole pipeline (§2b), and that orchestrator dispatches the workers. Two
orchestration levels, then leaves.

```mermaid
flowchart TD
    User(["/sparkle:build &lt;slug&gt;"]) --> BO["build-orchestrator-agent<br/>Sonnet — owns one phase, Steps 0.5–11"]

    BO --> W1["TDD Agent<br/>Sonnet — RED then GREEN"]
    BO --> W2["Batch-Test Agent<br/>Sonnet, Opus on hard failures"]
    BO --> W3["Verifier<br/>Haiku — run and report"]
    BO --> W4["Standards Agent<br/>Sonnet — rules, security, architecture"]
    BO --> W6["Adversarial Verifier<br/>Opus — mutation + edge-case tests, evidence not opinion"]
    BO --> W5["Documentation Agent<br/>Haiku — Sparkle file updates"]

    BO --> Done(["PHASE_COMPLETE — a human runs the next phase"])
```

The phase boundary is where a human approves the phase against its acceptance criteria, using the evidence it produced (its Trust Ledger block), and there is no mode that skips it.
An outer tier that drove every remaining phase back-to-back — `/sparkle:auto-build`, plus its
own phase-review and final-review agents — was removed in ROADMAP Phase 52: it never got the
blast-radius circuit breaker or the benchmarking that would justify running unattended, and
carrying an unproven autonomous tier contradicted this repo's own guiding principles
([`docs/guiding-principles.md`](guiding-principles.md) Lens 2, Principles 6 and 7).

The other multi-agent commands fan out rather than nest — one dispatcher, several
same-tier specialists, no second orchestration layer:

| Command | Fans out to | Model tier(s) |
|---|---|---|
| `/sparkle:design` | Architecture, User Journey, UI/UX, Algorithm design agents | Opus (Architecture, Journey, Algorithm) / Sonnet (UI/UX) |
| `/sparkle:research` | Framing → 5 research lane agents → Synthesis → Adversarial / First-Principles → Planning Handoff | Sonnet (framing, lanes, handoff) / Opus (synthesis, adversarial) |
| `/sparkle:c4` | code → component → container → context → annotator → backlink → verifier, plus entity/glossary aggregators | Haiku (code, annotator, verifier) / Sonnet (component, container, context) |
| `/sparkle:verify e2e` | Walker (one per journey section) → Synthesizer → E2E Spec Writer | Sonnet (walker, synthesizer) / Haiku (spec writer) |

Full rationale for every tier assignment lives in one place —
[`context/model-selection-strategy.md`](../context/model-selection-strategy.md) — and
every agent's `model:` frontmatter should trace back to a row in that table, not to a
sibling agent it happened to be copied from.

---

## 3a. The capability map — what agents *do*, as opposed to who calls them

§3 answers *who dispatches whom*. It cannot answer *do any two of these do the same job*,
because the roster is named after callers: an agent is `e2e-`something because `/sparkle:verify`
needed it first, not because walking a live app is an E2E-specific act. Sort by owning command
and duplication hides in plain sight — `research` owns 11 agents, `c4` owns 9, and
`go`/`doctor`/`roadmap`/`rules-index` own none, which is a fact you can already get from `ls`.

So the map is keyed on **capability shape**, with the owning command demoted to a column.
Seven shapes, closed, defined in
[`context/capability-shapes.md`](../context/capability-shapes.md):

| Shape | What it does | What makes it distinct |
|---|---|---|
| `walk` | Drives a live, running system step by step and records what it observed | The only shape whose input is a **runtime**, not a file |
| `extract` | Reads a corpus it does not control — a source tree, the web, official docs — and emits structured, graded facts | One input domain in, one artifact out; no merging |
| `aggregate` | Fan-in: reads many sibling artifacts and merges them into one | Its inputs are *other agents' outputs* |
| `author` | Writes a new artifact from context and judgment | No corpus to extract from and no siblings to merge |
| `verify` | Re-derives a claim independently and returns a verdict | Changes nothing it inspects |
| `mutate` | Changes the repository — source, tests, docs at declared markers, or the working tree | The only shape that writes **outside `.sparkle/`** |
| `orchestrate` | Dispatches other agents and assembles their results | Holds no work of its own; the only shape granted `Task` |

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
  both drive a live app in a browser. One writes journey findings for `/sparkle:verify e2e`,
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
prefix names the shape, not the caller — the four `e2e-*` agents are owned by two different
commands (three by `/sparkle:verify`, one by `/sparkle:ignite`), which is already visible in the
map's owning-command column and is not what a prefix is for. `walk` in particular is general
capability: driving a live app and recording what happened is the same act whether the output
is an E2E finding or a UX pattern. The report-writer and spec-writer are weaker cases —
`e2e-synthesizer-agent` sits in `aggregate` beside a research agent and a C4 agent, so it is
general; `e2e-spec-writer-agent` sits in `author` but declares itself "structured
templating," which makes it neither clearly general nor clearly E2E-shaped.

**(b) Does `/sparkle:design` earn its own command?** The map does not settle it, and says so.
Its four agents are the only members of `author` doing open-ended generation at Opus tier, and
they share a grant with each other rather than with anything outside `design` — so by shape
they are a coherent set, which is an argument *for* the command, not against it. What the map
cannot see is invocation: whether the lanes that would nest them (`plan`, `build`) actually
reach for design work often enough to justify the nesting. That is a usage question, and no
usage data exists. Marc's standing call is **no action** on this until the map exists; the map
now exists and hands back a coherent set plus a missing measurement, not a verdict.

**(c) Is the command surface cohesive enough for `/sparkle:go` to sit at the top of it?** By
ownership, yes with one visible seam: 11 of 15 commands own no agents at all, and the four
that do (`build`, `c4`, `research`, `design`, plus single-agent `plan`, `reflect`, `verify`,
`init`) are the multi-agent fan-outs of §3. The seam is that `ux-walker-agent` is owned by
`/sparkle:ignite` while its three siblings are owned by `/sparkle:verify` — one capability
reached through two front doors, which is a cohesion cost the naming currently hides.

### Where the vocabulary bent

The review that commissioned this map proposed five shapes — walk, extract, aggregate, author,
verify — to be confirmed against the real roster rather than assumed. Confirming them **added
two**: nine agents write to the repository or dispatch other agents, and neither act is
authoring an artifact from evidence. `mutate` and `orchestrate` exist because filing those
nine under `author` would have erased the one distinction with a security consequence — which
agents can touch source code.

`orchestrate` has exactly one member. A shape of one is a weak row, kept because
`build-orchestrator-agent` is the only agent granted `Task` and that is a real capability
boundary, not a naming accident.

Five agents half-fit their shape. Those are recorded in
[`context/capability-shapes.md`](../context/capability-shapes.md) § Half-fits rather than
rounded off, because a half-fit is evidence about the vocabulary.

---

## 4. Sparkle's files and where writes land

`.sparkle/` is the only shared state (§1). Every path in it falls into exactly one of two
buckets, and the bucket decides which branch a write rides and which branch it's PR'd
against. Canonical source: [`context/branch-routing.md`](../context/branch-routing.md).

```mermaid
flowchart LR
    subgraph Buckets["Every .sparkle/ path is exactly one of these"]
        CS["Core State — global, cross-task<br/>product.md, standards.md, architecture.md,<br/>technology.md, roadmap/, agent-rules/, completed/, c4/"]
        WS["Work-Specific — one task's artifacts<br/>tasks/&lt;slug&gt;.md, creative/, reflection/"]
    end

    CS -->|"chore/sparkle-admin<br/>rolling PR"| MB(("metadata_branch"))
    WS -->|"feature/&lt;slug&gt; or task/&lt;slug&gt;<br/>rides with the code diff"| PT(("pr_target"))
    MB -.->|"collapses to one branch when<br/>pr_target == metadata_branch (the default)"| PT
```

Two things this diagram can't show but matter in practice:

- **Sparkle never commits or merges locally into a protected branch** (invariant 5) —
  every write above lands on a routed branch first; only a merged PR reaches
  `metadata_branch` or `pr_target`. `hooks/protected-branch-guard.sh` is the local
  backstop; it is not a substitute for the consuming repo's own GitHub branch protection.
- **Teams can route Core State through a dedicated `sparkle-metadata` branch** instead of
  the rolling admin PR — bookkeeping pushes directly there and CI auto-syncs it to
  `pr_target`, keeping protected branches free of doc-only churn. See
  [`context/metadata-branch-sync.md`](../context/metadata-branch-sync.md).

---

## 5. Progressive context loading

No command or agent reads `context/` wholesale. The mechanism that keeps that true has two
parts:

- **The `entry.*` prologue is authored once.** Every command used to restate its own
  version of "check preconditions, sync the branch, resolve the slug" in its own numbering
  scheme; that's gone. It's one chain now — context line, discovery, clean-tree gate, slug
  resolution, branch sync, phase gate, agent-rules index — written once in
  [`context/entry-lane.md`](../context/entry-lane.md) and modelled as the graph's `entry`
  lane (§2). Every guard in it declares a `skip_when` — and so does `entry.phase-gate`,
  the one gate, which many commands reach with no precondition to check — so a command
  that doesn't need a node *records the skip* rather than silently omitting it; an
  unrecorded skip reads as an omission, not an optimization.
- **Everything past the prologue is branch-scoped.** A build step reads
  `context/build-steps/step<N>.md` only for the step it's currently executing; a C4 agent
  reads `context/c4-term-extraction.md` only if the directory it's walking has
  extractable terms. The test for whether something belongs inline versus behind a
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
| `scripts/graph-validator.sh` | CI, after any graph edit | The workflow graph itself is well-formed |
| `scripts/provenance-validator.sh` | Every node transition | A work item's ledger — can this node be entered next; is the ledger complete at archive |
| `scripts/workflow-position.sh` | `/sparkle:go` and on demand | The GPS query: where a work item is, what's next, what's left |
| `scripts/taxonomy-lint.sh` | `/sparkle:plan`, `/sparkle:build` | A task file's taxonomy fields (rules T-001…T-008) |
| `scripts/investigation-guard.sh` | Build Steps 6, 7, 8a, 8b | A fix loop recorded a real root-cause investigation before editing, not just a re-edit, and stayed under its ceiling of applied fixes (I9) |
| `scripts/phase-approval-check.sh` | `/sparkle:build` Step 2.4 and phase gate; `/sparkle:reflect` phase gate | Every phase already built has its Trust Ledger evidence and a human-approved phase gate |
| `scripts/adversarial-guard.sh` | Build Step 8b | Every test the adversarial verifier keeps carries its recorded clean-pass / variant-fail proof |
| `scripts/commit-guard.sh` | `/sparkle:build` Step 11 | Every file a subagent reported writing is actually in the commit; the working tree is clean after; the TDD, verifier, standards and adversarial agents each ran (C6) |
| `scripts/reference-guard.sh` | CI | Every path the plugin's own prose points at actually exists |
| `scripts/rules-safety-guard.sh` | `/sparkle:rules-index` | A user-supplied agent rule contains no prompt injection, role hijacking, or non-dev content |
| `scripts/pr-body-guard.sh` | Every PR by a contributor; `/sparkle:ship` runs it with `--require-trust-package` | The PR body follows `context/pr-conventions.md` § 1, and (from `/sparkle:ship`) carries a non-empty trust package with a `### Not covered` list |
| `hooks/protected-branch-guard.sh` | `PreToolUse` | Blocks a local commit/merge into a protected branch |
| `hooks/workflow-transition-guard.sh` | `PreToolUse` | Backstop for the same transition check `provenance-validator.sh` runs — catches a *bypass*, not a *deviation* |
| `hooks/secrets-scan-guard.sh` | `PreToolUse` on commit/push | Blocks a commit that would introduce a credential |
| `hooks/dispatch-record.sh` | `PostToolUse` on `Agent` | Records each subagent dispatch that ran; the evidence `commit-guard.sh` C6 checks. Never blocks |

The same line governs work that *builds* something rather than checking it.
`/sparkle:rules-index` used to walk seven prose steps — scan, parse frontmatter, count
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
justification — that's where an agent (the Standards Agent, the Spike Synthesis Agent) is
deliberately doing judgment work a script structurally cannot. Whether code is well
*designed* is left to the human at the phase gate; whether its *tests* have teeth is the
Adversarial Verifier's, which returns evidence (a survived mutant) rather than an opinion.
`docs/quality-engineering-strategy.md` is the fuller argument for where that line sits.

---

## 7. Where to go deeper

This guide only orients. Each of these is the actual source of truth for its topic:

| Topic | Read |
|---|---|
| Using Sparkle day to day, no engineering background assumed | [`docs/user-guide.md`](user-guide.md) |
| The workflow graph — full schema, validation rules, naming | [`docs/workflow-graph-design.md`](workflow-graph-design.md) |
| Branch/PR routing, protected-branch hygiene, the metadata lane | [`context/branch-routing.md`](../context/branch-routing.md), [`context/metadata-branch-sync.md`](../context/metadata-branch-sync.md) |
| Which model tier an agent should run at, and why | [`context/model-selection-strategy.md`](../context/model-selection-strategy.md) |
| Why subagents are dispatched the way they are (no polling, no background) | [`context/subagent-dispatch.md`](../context/subagent-dispatch.md) |
| The prompt-caching trade behind dispatch-prompt layout | [`context/cacheable-prompt-layout.md`](../context/cacheable-prompt-layout.md) |
| Why TDD enforcement isn't a file-classifying script | [`docs/quality-engineering-strategy.md`](quality-engineering-strategy.md) |
| The standard this plugin's own code is held to | [`docs/guiding-principles.md`](guiding-principles.md) |
| Measured cost/performance findings from real builds | [`docs/orchestrator-cost-findings.md`](orchestrator-cost-findings.md) |
| Open questions, known gaps, planned work | [`ROADMAP.md`](../ROADMAP.md) |
| What shipped and when | [`CHANGELOG.md`](../CHANGELOG.md) |
