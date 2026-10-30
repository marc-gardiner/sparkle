# Sparkle Workflow Graph — Design

> **Superseded by ROADMAP.md Phase 97 (v11.0.0).** The workflow graph, its ledger
> (`## Workflow Provenance`), the validators and the transition hook this document designs
> were removed. Node ids are now plain step names, and where a task stands is read from git
> by the plan view (`scripts/scout-ready.sh`). Kept as the record of what was decided and why.

> **Node ids and lane names in this document are as-built at each section's own
> date, and are deliberately not swept forward.** Sparkle v6.0.0 (ROADMAP.md
> Phase 52, PR3) renamed the lanes — `shape`→`spec`, `make`→`build`,
> `prove`→`verify` — and eliminated `map` entirely. Every `shape.*`, `make.*`,
> `prove.*` and `map.*` id below therefore names a node that no longer exists
> under that name; `graph/workflow-graph.yaml` is the live truth. They are left
> standing because this file is the design *record*, and a record rewritten to
> match the present cannot show what was decided when. §4's superseding note and
> §9e each carry a dated amendment for what changed.

**Status**: Stages 1 and 2 shipped 2026-08-15, Stage 3 shipped 2026-08-18 — see §9b, §9c, §9d. Stage 4 shipped 2026-08-18 for `map`/`ops` lanes and dispatch; the `/sparkle:archive` → `/sparkle:ship` rename and step-number retirement are the other half — see §9e.
**Date**: 2026-08-06, amended 2026-08-18
**Roadmap**: `ROADMAP.md` Phases 6, 7, 20, 24 (workflow graph I-IV)
**Decision driver**: Sparkle is not yet adopted. **Simplification is the goal, not capability.** Every choice below is resolved toward less surface area, and any new construct must earn its complexity cost explicitly.

**What the graph is for**: it is a **GPS for a work item** — it tells a developer where this piece of work is and what happens next. Nobody is expected to hold the graph in their head; that expectation is the problem being solved, not the goal. The design target is therefore **navigability, not smallness**: at any position, the answer to *"what now?"* must be one line, and the whole map should never need to be read.

---

## 1. The problem

Sparkle's workflow is expressed as numbered steps inside 19 independent command files. That construct has failed in three measurable ways.

### The numbers encode insertion order, not meaning

**73 distinct step labels** exist across the command surface, including **ten different ways to say "before step 1"**:

```
0    0.0    0.01    0.02    0.03    0.05    0.1    0.2    0.3    0.5
```

`commands/design.md` runs `0.01 → 0.02 → 0.03 → 0.05 → 0.1 → 0.5` because each new precondition had to be wedged in front of the previous one. These are sedimentary layers, not a taxonomy.

The same operation carries a different number in every file. **"Phase Gate" is step `0.05`, `0.1`, `0.2`, or `0.3`** depending on which command you are reading. `4a/4b/4c` and `4B/4C/4D/4E` coexist in the same plugin meaning different things.

A step number tells a reader *when someone added it*. It never tells them *what it is*.

### One construct is doing five jobs

A numbered Step is currently used for all of:

| Job | Examples |
|---|---|
| **guard** | resolve slug, sync-before-resume, phase gate, clean-tree check |
| **work** | dispatch an agent, write a document |
| **fork** | complexity level routing, COLLAPSED vs SPLIT, Mode A vs Mode B |
| **loop body** | per phase, per test batch, per component |
| **terminal** | report completion, halt, escalate |

Because a number cannot distinguish these, a reader must read the body to learn the kind — and **an agent cannot skip what it cannot classify.** This is the legibility failure and the token failure in the same defect.

### Seven loops are flattened into one line

`lifecycle` · `phase` (auto-build) · `batch` · `fix` (budget 3, escalates model) · `recover` (artifact ladder) · `remediate` (post-commit findings) · re-entry after interruption.

All seven are expressed as *ordering within a flat list*. Sub-lettering (`4a`, `5b.5`) is what appears when a loop or a fan-out is forced into a linear numbering scheme.

### The navigation that exists is hand-drawn, and admits it

`/sparkle:go` is already the GPS in intent — *"the one command a team member needs to know"* — but its map is a **hand-maintained five-row table** at `commands/go.md:36–42`, and line 47 states the fragility outright:

> *"Every status token in the table above must be one a command actually writes… **If a future command changes a status token, update this table in lockstep.**"*

That is a hand-maintained mirror of machine-readable truth — the same defect the roadmap already flags for `docs/comparison-sparkle.md`, which drifted for exactly this reason. It is also why the guidance is coarse: the table only knows **command-granularity** transitions (`PLANNING_COMPLETE → /sparkle:build`). It can never say *"you are 4 nodes into `make`, next is `make.review-gate`."*

**The navigation is split across three places that are hand-synced rather than derived:**

| Piece | Where | Role |
|---|---|---|
| The map | `commands/go.md:36–42` | 5-row routing table, hand-maintained |
| The position | `Execution State` in `tasks/<slug>.md` | written and read by **29 files** |
| The "you are here" | `context/context-line.md` | renders `Phase X/Y` |

None is derived from the others. Unifying them is most of the value of this design.

### The cost, measured

**1,552 lines of prologue** across 12 commands, doing roughly the same five things under ten numbering schemes. (`archive.md`, `build.md`, `auto-build.md`, and `roadmap.md` use different shapes and are not in that count, so the true figure is higher.)

---

## 2. Principles

1. **The graph is a GPS, not a document.** Its primary consumer is `/sparkle:go` answering *where am I, what's next*. A developer should be able to work without ever reading the graph — the same way you drive without reading the map. **Navigability is the requirement; memorability is not.**
2. **One graph.** Not one graph per lane, not a separate entry graph. Segmentation must earn its complexity cost, and it has not yet.
3. **Machine-readable and developer-legible in the same artifact.** No separate documentation to drift. A developer who *does* open it should be able to follow one path without tooling — that is a property of the path, not of the whole file.
4. **Structure lives in the graph; prose lives in markdown.** No generation step, no build pipeline.
5. **Every construct must delete more than it adds.** A node kind that does not make something skippable, checkable, navigable, or shorter does not belong in the schema.
6. **Nothing that the graph can derive may be hand-maintained.** `go.md`'s routing table is the cautionary case: it exists because there was no graph to ask.
7. **The workflow graph is not the spec graph.** See §8.

---

## 3. Node schema

Four required fields. Everything else appears only when a node actually needs it.

```yaml
- id: entry.sync-check
  kind: guard
  does: Fetch refs and refuse to run over uncommitted Sparkle edits
  next: entry.resume-check
```

**Required**

| Field | Meaning |
|---|---|
| `id` | `<lane>.<name><kind-suffix>` — see §4 |
| `kind` | one of `guard` `fork` `work` `gate` `loop` `end` |
| `does` | **the GPS instruction.** One line, present tense, addressed to whoever is about to do the work. This is what `/sparkle:go` prints — "turn left in 200m", not "this node is a left turn." Write it to be read aloud at the moment it fires. |
| `next` | the id of the next node (absent only on `fork`, `loop`, and `end`) |

**Optional, by kind**

| Field | Applies to | Meaning |
|---|---|---|
| `halt_on_fail` | guard | failure stops the run rather than routing |
| `skip_when` | guard (and `entry.phase-gate`, the one gate many commands reach with nothing to check) | a named condition under which this node is provably unnecessary |
| `branches` | fork | map of condition → next id |
| `body` / `until` / `budget` | loop | the repeated subgraph, its exit condition, its ceiling |
| `escalate` | loop | what changes when the budget is hit (model tier, or human) |
| `agent` | work | the subagent dispatched |
| `context` | any | context files this node needs — the unit of loading becomes the node |
| `gate_script` | gate | the Tier 0 script whose exit code decides |

Eleven fields total, six of them kind-specific. The schema is small so that **a node is readable in isolation** — which is what lets the graph answer questions one node at a time. This is not a claim that anyone memorises the graph; it is what makes not memorising it workable.

> **As built this table is incomplete — see §9b.** Stage 1 added `decided_by`, `on_fail`, and `command`, and `next` turned out to be required on a `loop` rather than absent. The authoritative field list is the validator, `scripts/lib/graph-validate.awk`.

---

## 3b. The GPS contract

The graph earns its place only if it can answer four questions cheaply, for **one work item at a time**. These are the acceptance criteria for the whole design.

| Question | Answer derived from | Replaces today |
|---|---|---|
| **Where am I?** | the item's stored node id | `Execution State` prose + `Phase X/Y` in the context line |
| **What's next?** | `next` / `branches` from that node, plus its `does` line | `go.md`'s hand-maintained 5-row table |
| **What's left?** | remaining nodes to the nearest `end` | nothing — no current equivalent |
| **I'm off course — where do I go back to?** | the gate's failure edge | recovery-ladder and remediation prose, scattered across agent methodologies |

**Position is a node id.** One field on the work item, replacing the ad-hoc status tokens (`PLANNING_COMPLETE`, `BUILD_COMPLETE`, `REFLECTION_COMPLETE`) that 29 files currently read and write by string match. A node id is strictly more informative — it carries lane, purpose, and place in one value — and it cannot drift from the graph, because the validator rejects an id that is not a node.

```
$ /sparkle:go
  fix-auth-null-pointer  ·  make.batch-each  (4 of 9 in make)
  → Run and fix the next test batch.        [budget 2 of 3 remaining]
```

**What GPS-ness demands that a plain graph does not:**

- **Every node needs a usable `does` line**, because any node may be the one a developer lands on. A node whose `does` is not actionable is a missing road sign, and the validator should be able to flag the obvious cases (empty, or merely restating the id).
- **Failure edges must be explicit.** A GPS that cannot re-route is a map. Today a failed gate routes by prose convention; under this design a `gate` declares where failure goes, which is also what makes the recovery ladder and the fix loop stop drifting apart.
- **`what's left` requires the graph to be traversable forward from any node**, which the validator already guarantees by rejecting unreachable nodes and undeclared cycles.
- **Guidance must never be hand-written twice.** `go.md`'s table is deleted, not updated — it becomes a query.

---

## 3c. Determinism and workflow provenance

**A work item follows a deterministic path.** Nothing about the traversal itself is non-deterministic — but "the only non-determinism is the human" is too narrow, and the difference changes what must be recorded.

**Four classes of input select an edge, and only one is human:**

| Class | Example | Human? |
|---|---|---|
| **Human decision** | phase-gate approval, design fork, escalation response | yes |
| **Observed outcome** | tests green/red, `commit-guard.sh` exit code, review verdict | no |
| **Config** | `pr_target == metadata_branch` → COLLAPSED vs SPLIT; `archive_strategy` | no |
| **Repo state** | worktree exists, tree clean, branch present | no |

If provenance records only human decisions, a path that forked on a test failure cannot be replayed, and **skip detection breaks** — *"the guard ran and passed"* and *"the guard never ran"* both leave no trace. So the governing rule is:

> **The path is a pure function of the graph plus a recorded input at every fork.**
> Determinism is not "no branching." It is **"every branch is explained by a recorded value."**

### Provenance lives with the work item

Position is not a single field — it is the **tail of an append-only provenance list** on the work item, one entry per node entered:

```yaml
provenance:
  - node: entry.phase-gate
    entered: 2026-08-06T14:02:11Z
    completed: 2026-08-06T14:02:12Z
    input: {class: state, gate: build, result: pass}
    next: make.tdd
  - node: make.batch-each
    entered: 2026-08-06T14:09:40Z
    completed: 2026-08-06T14:21:03Z
    input: {class: observed, iterations: 2, result: green}
    next: make.review-gate
```

This satisfies the GPS contract (§3b) — *where am I* is the last entry — while also carrying **why each edge was taken**. It stays on the work item rather than in a runtime store, matching the existing git-backed, no-mutable-registry model: it survives interruption for free, it diffs in a PR, and it needs no new state system.

**The graph validates the provenance; the provenance never overrides the graph.** An id that is not a node, or a transition that is not an edge, is rejected.

### Skip detection — three Tier 0 checks

Deterministic, exit-code decidable, no model judgment. Same class as `commit-guard.sh`.

1. **Adjacency** — every recorded transition is a legal edge. Provenance showing `A → D` where no `A → D` edge exists means a node was skipped.
2. **Justified skip** — `skip_when` allows a guard to legally not run, so this check is what keeps that from becoming a hole: **a skip is legal only if the node declares `skip_when` and the provenance records that condition as true.** An unrecorded skip is an omission, not an optimisation. Without this rule, `skip_when` and skip detection are in direct conflict.
3. **Completeness** — reaching an `end` requires a complete legal path from a declared entry point.

**Two wrinkles this design must handle explicitly:**

- **Loops break naive adjacency.** A path visits `make.test-run` N times, so declared loop back-edges are legal transitions and the check must permit exactly those. This is a second reason `until` and `budget` are mandatory: an unbounded loop makes *"was this traversal legal?"* unanswerable.
- **Interruption is visible for free** — an entry with `entered` and no `completed`. That is the resumption signal, and it is why resumption stops needing to be a step (§6).

### What determinism does *not* claim

**The graph guarantees the route, not the cargo.** A deterministic path says nothing about the reproducibility of the work product — the same path run twice will produce different code, because the agents doing the work are not deterministic. What is guaranteed is that the *sequence of nodes* is explained, replayable, and auditable. Stating this plainly so the property is not oversold.

### Convergence with Phase 22 (outcome-based evidence)

**Phase 13c item 1 — "capture the human verdict at the phase gate" — is the first entry of this ledger**, not a separate mechanism. It is scheduled ahead of Phase 5 because a first run whose verdicts go uncaptured produces an anecdote instead of a baseline. Build it as `input: {class: human, ...}` on a provenance entry so it is not implemented twice and then reconciled. Nothing records fork inputs today; this is the first thing that will.

---

## 3d. The committed itinerary

§3c makes provenance a **record**. This section makes it a **contract**: a work item declares its path up front, has it confirmed, and then must traverse it. Deviation fails the run rather than being discovered afterwards.

This is the determinism ladder applied to Sparkle's own workflow — the itinerary is the spec, the traversal is checked against it, and no model judgment sits in the check.

**It adds no new ceremony.** Confirmation attaches to the plan-approval gate that already exists at the end of `/sparkle:plan`. Given that adoption is the blocker, a design that invents a new approval step would be paying in the currency that is scarcest.

### The plan is a template; the provenance is its unrolling

**The exact node sequence cannot be computed up front,** and a design that assumes otherwise breaks on the first retry. `make.fix-each` runs one, two, or three times depending on test outcomes — an input not knowable at plan time (§3c, class `observed`). Freezing a fully-unrolled sequence would mark every build with a flaky first run as a deviation.

> **The plan commits to a path *template*. The provenance is its *unrolling*. Conformance means the unrolling is a legal expansion of the template.**

| The template fixes | The template does not fix |
|---|---|
| which nodes are visited | how many times a loop body runs |
| their order | wall-clock or ordering *within* a parallel fan-out |
| which optional nodes are in or out (e.g. `shape.creative` for L3–4) | which specific `observed` value a gate returns |
| every loop's `budget` ceiling | — |

### What is actually guaranteed

Two runs of the same work item **cannot** be guaranteed to take the same path: if the second hits a test failure the first did not, they legitimately differ, and a design that forbids that is wrong rather than strict.

What is guaranteed unconditionally is **conformance**:

- every node entered is permitted next by the itinerary
- every loop stays inside its declared budget
- every optional node included or omitted matches what was confirmed
- any step outside the template **fails the run** rather than being absorbed

Combined with §3c, the property is: *the path is a pure function of the graph, the itinerary, and the recorded inputs* — and any departure is a hard failure, not a drift.

### Enforcement has two layers

**Primary — the transition check.** A node cannot be *entered* unless the itinerary permits it next. Writing the provenance entry **is** the gate; it fails closed. This is where deviation is caught.

**Backstop — a `PreToolUse` hook.** The transition check only fires when something honours the transition. The hook catches work that **bypasses it entirely** — a commit, a Sparkle write, or a subagent dispatch that no node authorised.

Scope the hook to **high-signal tools only** (`Bash(git commit)`, writes under `.sparkle/`, `Task` dispatch). A hook that inspects every `Read` would fire constantly, add latency to the hottest path, and train people to disable it — which costs more than it catches. Sparkle already ships `PermissionRequest` and `SessionEnd` hooks, so the mechanism is proven in this plugin; `PreToolUse` is new but the same shape.

> The hook catches the **bypass**. The transition check catches the **deviation**. Neither substitutes for the other.

### Deviation: amend, replan, or restart

At the end, a work item must have done what it planned — **or carry human approval to have diverged, with the divergence in its provenance.**

Two different discoveries hide under *"we picked the wrong plan,"* and collapsing them is expensive in both directions:

| Event | When | Effect |
|---|---|---|
| `amend` | a **step** was wrong — this phase needs an extra node, an optional node should now be included | nodes ahead are changed; the itinerary is versioned, the prior version retained |
| `replan` | the **plan** was wrong — wrong approach or decomposition | a new itinerary supersedes the old; the prior is closed with a reason |
| `restart` | a replan where prior work has no salvage value | a replan that also discards the branch |

**Restart is one option, not the default.** Discarding six completed phases of eight because phase seven needs a different approach destroys work that conformed to its plan and passed its gates. Crucially, **the lesson is captured in all three cases** — learning does not depend on throwing the work away.

All three are human-approved and recorded as provenance entries (`input: {class: human, …}`), so an item that finished differently than it planned can still prove it did so legitimately.

### Learning from errors, not just from humans

Human judgment is the strongest signal but not the only one. The graph produces **observed** error signals continuously, and today none are recorded:

| Signal | What it says |
|---|---|
| gate failure | `commit-guard` exit 1, review reject, tests red at a gate |
| budget exhaustion | `fix-each` hit 3 and escalated — the fix was not converging |
| recovery-ladder invocation | a subagent reported an artifact it did not write |
| skip violation | a guard was bypassed without justification (§3c) |
| **`replan`** | **the planning stage produced a plan that did not survive contact** |

**This is the signal Phase 22 is waiting for.** It flags that `evidence_count` is currently incremented by the reflecting agent reporting that a rule it was operating under was "relevant" — a self-report — and that promoting a self-report to a validator-enforced invariant is unsound. Everything in the table above is **observed rather than self-reported**: an exit code, a budget counter, a missing file, a human approving a replan. It is the higher-quality evidence base Phase 22 requires, and it is already being generated — just discarded.

**A `replan` is a learning event about the planner, not the builder.** Sparkle extracts learnings at reflection time, after a task completes. A replan is earlier, more specific, and points upstream at `/sparkle:plan` and `spec-writer-agent` rather than at the code. That class of feedback does not exist anywhere in the system today, and mid-flight is exactly when the evidence is freshest.

---

## 4. Naming: position and purpose in one identifier

```
<lane>.<name><kind-suffix>
```

**Kind suffixes** — a closed set, and the suffix must agree with the `kind` field (validated, §7):

| Suffix | Kind | Contract | Skippable |
|---|---|---|---|
| `-check` | guard | no side effects; may halt | **yes**, under `skip_when` |
| `-fork` | fork | selects exactly one outgoing edge; no side effects | no |
| *(none)* | work | has side effects | no |
| `-gate` | gate | judges work already done; may route backward | no (except `entry.phase-gate`, which whole classes of commands reach with no precondition to check) |
| `-each` | loop | a repeated body with an exit condition | no |
| `-end` | end | the run stops here | n/a |

**Lanes** — a starting point, revisable without touching the schema:

```
entry   identity, sync, resumption, gates, routing
shape   roadmap · brainstorm · spike · plan · creative
make    build · tdd · batch-test · review · commit
prove   verify · uat
learn   reflect · rules-extract · futures-ledger
land    pr · archive-docs · worktree-clean
map     c4 · ux-ingest · glossary
ops     init · doctor · rules-index
```

> **As built, this sketch is superseded — see §9b (`shape`/`make`/`prove`/`learn`/`land`)
> and §9e (`map`/`ops`).** Two placements changed on contact: `roadmap` and `spike` were
> sketched under `shape` here but shipped under `ops`/`map` respectively — both are
> task-independent (no work-item lifecycle to advance), which only became the deciding
> test once Stage 4 had to draw the `map`/`ops` boundary for real. `rules-index` moved
> from `ops` (here) to `map` (as built) — indexing agent-rules is knowledge generation
> about the repo's own rule set, the same shape as `c4`/`ux-ingest`, not repo
> configuration. Kept here rather than edited in place: it is the record of the
> question this design started with, and the divergence is itself informative.
>
> **Amended 2026-08-26 (v6.0.0, ROADMAP.md Phase 52 PR3) — this sketch's first
> instinct about `spike` was right, and Phase 24's naming decision is reversed.**
> The lanes are now `entry · spec · build · verify · learn · land · ops`:
> `shape`→`spec`, `make`→`build`, `prove`→`verify`, and **`map` is gone** —
> `c4`, `rules-index` and `ux-ingest` folded into `ops`, because classifying a
> node by whether its output was *knowledge* or *configuration* decided nothing
> the graph acts on. And `spike` — sketched under `shape` here, shipped under
> `map` — is back where this sketch put it, as `spec.research`. The note above
> says the deciding test was task-independence; what that test missed is that
> research is task-independent in only one of its two modes, so the rule now
> reads per-invocation rather than per-lane (see `graph/workflow-graph.yaml`'s
> file header). `roadmap` and `rules-index` stay in `ops`; only `spike` moves.
>
> **What reverses in Phase 24 is narrower than it sounds.** Phase 24 resolved
> `/sparkle:archive` → `/sparkle:ship` by naming commands for *human intent*
> over lane, "structurally rather than by taste." That decision stands for
> command names — Phase 52's D1 declined the `spec-`/`ops-`/`learn-` prefixes
> for exactly the reasons Phase 24 gave. What reverses is the *lane* naming:
> lanes are now named to mirror the commands that run in them
> (`build.build`, `verify.verify-gate`), accepting node-id stutter as the price
> of a reader being able to infer the lane from the command. Commands did not
> move toward lanes; lanes moved toward commands.

**What this replaces**

| Today | Becomes |
|---|---|
| `Step 0.03: Read Task State, Then Enter the Feature Branch Checkout` | `entry.branch-check` |
| `Step 0.2: Phase Gate (MANDATORY)` | `entry.phase-gate` |
| `Step 4B: Consolidate Learned Rules` | `learn.rules-extract` |
| `Step 8: Code Review` | `make.review-gate` |

Note that `learn` and `land` separate cleanly — which independently answers the open question carried into Phase 23. `/sparkle:ship` is doing `learn` work and `land` work under a single name taken from neither.

---

## 5. Loops become first-class

Sub-lettering disappears for **two different reasons**, which is why it never felt consistent:

- **`4B/4C/4D/4E` in `archive.md`** is genuinely sequential work that got appended over time. It flattens to named nodes. There was no hierarchy.
- **`4a/4b/4c` in `c4.md`** is `group → fan out N parallel agents → aggregate`. That was never a sub-step; it is a **loop with a join** wearing a step costume.

```yaml
- id: make.batch-each
  kind: loop
  does: Run and fix one test batch until it passes
  body: [make.test-run, make.test-fix]
  until: batch_green
  budget: 3
  escalate: model
  next: make.verify-gate
```

The seven loops each get a declaration with a body, an exit condition, and a budget. Today those budgets live in prose scattered across agent methodologies, which is why the recovery ladder and the fix loop have drifted into different shapes.

---

## 6. Commands become entry points

This is the change that reduces orchestration overhead, and it follows from "one graph."

**Today**: 19 commands are 19 independent step-lists that happen to repeat the same prologue.

**Under the design**: 19 commands are 19 **entry points into one graph**. A command declares where it enters and what it needs; the shared path is traversed, not restated.

```yaml
commands:
  creative:
    enters: entry.slug-check
    then: shape.creative-dispatch
```

Three consequences, all deletions:

1. **`entry.*` is authored once** instead of fifteen times — the 1,552 lines collapse to one path.
2. **Resumption stops being a step.** It is currently written into every command as "Step 0.1: Resumption Check." In a graph it is a *property*: re-enter at the last incomplete node. The same is true of sync and the phase gate. That entire class of prose stops existing.
3. **Skipping becomes computable.** A `guard` whose `skip_when` holds does not run. Today every command re-executes the discovery prologue because nothing can prove it is redundant.
4. **`/sparkle:go` stops guessing.** Its five-row routing table is deleted and replaced by a graph query. Today it can only route between commands; from the graph it can name the next *node*, which is the difference between "run `/sparkle:build`" and "you are 4 of 9 through `make`, next is the review gate." **This is the GPS, and it is the reason the graph exists** — the other three consequences are what make it cheap to build.

---

## 7. Validation is a Tier 0 gate

The graph is data, so its integrity is a script with an exit code — the determinism ladder applied to Sparkle's own structure:

- every `next` and `branches` target resolves to a real node
- no unreachable nodes, and no node without an inbound edge except declared entry points
- no cycles outside declared `loop` bodies
- every `id` matches `<lane>.<name><kind-suffix>`, and the suffix agrees with `kind`
- every `loop` declares `until` **and** `budget` — an unbounded loop fails the build
- every `gate` and `fork` declares its outgoing edges, including the failure edge
- **every `fork`, `gate`, and `loop` exit names the input class that decides it** (`human` / `observed` / `config` / `state`) — an edge with no named decider cannot be recorded, and therefore cannot be replayed or skip-checked (§3c)
- every lane in an `id` exists in the lane list

A second validator runs against a **work item's provenance** rather than the graph: adjacency, justified-skip, and completeness (§3c). Same Tier 0 shape, different input.

This is the same class of check as `commit-guard.sh`, and it inherits Phase 13's requirement: **the validator ships with tests.** A structural gate nothing verifies is the defect Phase 13 exists to fix; do not reintroduce it here.

---

## 8. Relationship to the Story Complete spec graph

These are **two different graphs** and conflating them would be a serious error.

| | Workflow graph (this doc) | Spec graph (Phase 34 / Story Complete) |
|---|---|---|
| Describes | *how Sparkle runs* | *what is being built* |
| Nodes | guards, work, gates, loops | entities, rules, acceptance criteria |
| Owner | Sparkle | Story Complete (`meta.schema.yaml`) |

The interaction is context loading, and there must be exactly one mechanism:

> **The workflow graph says which node is running. The spec graph says what the work is about.**
> **Context = f(node, spec-subgraph).**

Phase 34's seam 1 replaces per-command context loading with a spec-graph traversal pack. The workflow graph's `context:` field supplies the *node* half of that function and must be built as an input to seam 1, never as a second loader. Building both independently produces the duplicate-implementation mistake seam 3 already warns about.

**Also note**: Phase 34's seam 3 derives complexity from blast radius, which **removes the L1–L4 decision entirely**. Do not model `shape.level-fork` as permanent.

---

## 9. Staging

Deliberately incremental. A big-bang rename across 19 commands before the convention survives contact would be exactly the structural mistake this design exists to prevent.

**Staged for earliest navigation, not cheapest first step.** GPS is the point, so the first stage has to produce working guidance — otherwise the design's central claim goes untested while cost accumulates.

| Stage | Scope | Proves | Visible payoff |
|---|---|---|---|
| **1** | Schema + validator + tests. Model the **lifecycle spine at command granularity** (~15 nodes: `shape → make → prove → learn → land`). Point `/sparkle:go` at it and **delete its routing table**. | The schema is sufficient, and the GPS contract (§3b) is answerable | `go` guidance is derived instead of hand-synced — one known-fragile table gone |
| **2** | Model `entry.*`; route the 15 commands sharing the prologue through it; delete the restated prose. | Entry points work; guards and `skip_when` hold up | The prologue deletion (**net −920** as measured, §9c), and resumption stops being a step |
| **3** | Model `make` at node granularity — `batch-each`, `fix-each`, the recovery ladder, explicit failure edges. | Loops-as-declarations survive the hardest case | GPS gets fine-grained: *"4 of 9 in make"* and real re-routing |
| **4** | Remaining lanes. Retire step numbers from the command surface. | — | One vocabulary across the whole workflow |

**Stage 1 shipped 2026-08-15** — `graph/workflow-graph.yaml`, `scripts/graph-validator.sh`, `scripts/provenance-validator.sh`, `scripts/workflow-position.sh`, `hooks/workflow-transition-guard.sh`, and the contract in `context/workflow-graph.md`. See §9b.

**Stage 3 shipped 2026-08-18** — 11 new `make`-lane nodes (`make.batch-each`,
`make.integration-fix-each`, `make.review-gate`/`make.review-fix-each`, and
their run/gate/fix bodies), proving loops-as-declarations against real
budgets pulled from `agents/build-batch-test-agent.md` and the Step 7/8 prose,
and finding the recovery ladder does not fit the schema. See §9d.

**Stage 4 shipped 2026-08-18** — 10 new `map`/`ops` nodes for the 8
previously node-less commands, `entry.dispatch-fork` routed to all of them,
and `/sparkle:archive` renamed to `/sparkle:ship` with its Mode B restructured
around the graph nodes it already walks. See §9e.

**Stage 1 is worth doing alone and is cheap to abandon.** If the schema cannot express the lifecycle spine without growing, or if the four GPS questions cannot be answered from it, the design is wrong and should be revised before it spreads. Note that Stage 1 deliberately models the spine *coarsely* — command-granularity nodes — so that the navigation claim is tested before the expensive decomposition work begins.

---

## 9b. Stage 1 as built — where the implementation departed from this document

Stage 1 shipped 2026-08-15. It held: the spine is expressible, and the four GPS
questions are answerable from it, so the abandon clause was not triggered. Six
things differ from the design as written above, recorded here so the next stage
works from what exists rather than from what was sketched.

**The schema grew by three fields, from eleven to fourteen.** §3's table predates
§7's validation list and did not enumerate everything §7 requires.

| Field | Why | Status |
|---|---|---|
| `decided_by` | §7 already demands that "every `fork`, `gate`, and `loop` exit names the input class that decides it". There was no field to put it in. | required on fork/gate/loop |
| `on_fail` | §7 demands every `gate` declare its failure edge, and §3b makes re-routing the difference between a GPS and a map. `next` carries the pass edge. | required on gate |
| `command` | Without it, deleting `go.md`'s routing table just moves the hand-maintenance into `go.md`'s prose. The graph has to name the command that performs a node, or "nothing the graph can derive may be hand-maintained" is not actually satisfied. | optional, any kind |

The abandon clause in §9 is about the schema growing to express *the spine*. It did
not: the spine needed nothing new. These three are the cost of the validator and the
GPS being real rather than described, and the schema is still small enough that a
node reads in isolation, which is the property §3 was protecting.

**`next` is required on a `loop`, not absent.** §3 says `next` is "absent only on
`fork`, `loop`, and `end`", but §5's own loop example carries `next: make.verify-gate`
— and it has to: the exit edge is what makes "what's left" traversable from inside a
loop. §5 is right and §3's parenthesis was wrong. Only `fork` and `end` omit `next`.

**A gate's failure edge is a legal cycle.** §7 says "no cycles outside declared
`loop` bodies", but §4 also says a gate "may route backward" — and three do in the
shipped spine (`shape.plan-gate → shape.plan`, `make.phase-gate → make.build`,
`prove.verify-gate → make.phase-each`). Taken literally the two rules contradict.
The validator resolves it as: **a cycle is legal only if it contains a declared loop
back-edge or a gate `on_fail` edge**; a cycle made entirely of `next`/`branches`
edges is a bug. Acyclicity is checked over the forward edges alone.

**§10's "how much of the route does a user see at once" is settled.** Default output
is the current node, its `does`, the loop budget when one is in play, the command to
run, and the distance to the nearest `end` — the next turn, not the trip. The full
remaining path is `--mode remaining`, on request. At a fork *or a loop*, the report
names what decides it and lists the ways out rather than picking one; collapsing a
loop to its `next` sent the GPS to the loop's exit while phases remained.

**The `PreToolUse` backstop judges Task dispatches narrowly.** The subagent question
§3d flagged was checked before the hook was relied on, and the answer is yes: "When
a subagent calls a tool, tool events such as `PreToolUse` and `PostToolUse` fire the
same configured hooks as in the main conversation"
([hooks reference](https://code.claude.com/docs/en/hooks)). But enforcing *every*
dispatch would fire on `/sparkle:c4` and `/sparkle:doctor`, which legitimately run
with no node open because the `map` and `ops` lanes are unmodelled at Stage 1 — the
false-positive-on-the-hottest-path failure this design explicitly warns about. So a
dispatch is judged only when the graph names that agent in a node's `agent:` field.
Coverage grows as later stages declare more agents; there is no second list.

**And the backstop's own signal is narrower than §3d's at Stage 1.** §3d's bypass
condition is *no node is open, so nothing authorised this action*. That is right, and it
is not enforced yet: Stage 1 models the graph but does not rewire the commands to enter
nodes, so no node is open almost always — enforcing it would block ordinary commits on
every graph-tracked branch, which is the same fires-constantly failure one paragraph up.
At Stage 1 the hook blocks only a work item whose ledger does not validate, which is
always meaningful and cannot false-positive. The open-node enforcement lands with the
stage that wires the commands, and is deliberately absent until then rather than shipped
inert.

**Still open, deliberately.** §10's provenance-branch question (does the completed
ledger migrate to `metadata_branch` at archive time, or is it copied?) is untouched:
it only bites at archive, and Stage 1 has no run history to fragment yet.

---

## 9c. Stage 2 as built — where the implementation departed from this document

Stage 2 shipped 2026-08-15: `entry.*` is modelled, every command references
`context/entry-lane.md` instead of restating the prologue, resumption is no longer
a step anywhere, and the backstop's open-node enforcement is live. Four things
differ from §6 and §10 as written above.

**§10's "does `entry` stay one path?" is answered: yes, one path, subset by
`skip_when`.** The question was whether a command needing three of five guards
would be better served by a second entry point. It is not — the guards are
genuinely shared, and what varies is which of them are *redundant on this
invocation*, which is exactly what `skip_when` expresses. A second entry point
would have duplicated the chain to encode a fact the first one can already carry.

**The lane is per-invocation, and the ledger had to learn that.** §6 says
"19 commands are 19 entry points into one graph" without saying how often a work
item passes through them. The answer is: once per command. A task that runs plan,
build, reflect and archive walks the entry chain four times, so a ledger is a
series of **segments** rather than one path. Three checks in §3c needed
qualifying, and none of them was a weakening:

| Check | As written | As built |
|---|---|---|
| adjacency | every recorded transition is a legal edge | a *lifecycle* node answers to the last **non-entry** node; the prologue's own chain is checked separately |
| completeness | the path starts at a declared entry point | so does every **segment** — and the first *lifecycle* node is held to the same list, so the prologue cannot be used to enter mid-spine |
| conformance | every node entered is in the itinerary | `entry.*` is exempt: the itinerary is a template of the **lifecycle** path, and the prologue is neither optional nor a planning decision |

Without the first of those, the second command run against any work item would
have failed its own validator. The hole the second and third might open is closed
by `entry.dispatch-fork` having to hand off along an edge that is legal from where
the item actually is — a test pins that arm specifically, using a hand-off that is
both a declared fork branch and an itinerary node, so nothing *else* can catch it.

**`prove.uat` was the wrong `kind`, and Stage 2 is where that showed.** A UAT run
with Required findings means the journey does not work, which is a build problem —
but §3's `work` kind has no failure edge, so a failed run had nowhere legal to go.
It is now `prove.uat-gate` with `on_fail: make.phase-each`. This also retires the
`UAT_PASS` / `UAT_FAIL` / `BUILD_COMPLETE` status vocabulary: the recorded edge
says exactly what the tokens said, in a form the GPS can read. Stage 1 did not
catch it because nothing was entering nodes, so no edge was ever taken.

**The open-node backstop is decidable on writes and undecidable on commits.**
§3d says the hook catches "a commit, a Sparkle write, or an agent dispatch that no
node authorised", treating the three as equivalent. They are not, and the reason
is the hook's own timing: `PreToolUse` fires *before* the tool runs. A write that
*closes* a node still sees it open, so it passes correctly. The **commit of that
same closure** sees it closed with nothing else open — and every command ends
that way, handing off to the next one. Nothing in the file distinguishes that
hand-off from a real bypass. So the open-node check lands on `.sparkle/` writes
and agent dispatches; commits keep the ledger-validates check, which is always
meaningful. This is the same failure mode §9b records for Stage 1, found the same
way — by running the hook rather than reasoning about it — and it is scoped
rather than overridden for the same reason.

**Reachability had to count a gate's failure edge as an arrival.** §7's "no
unreachable nodes" was implemented over forward edges only, which was invisible
while every `on_fail` target happened to sit on the happy path too.
`entry.halt-end` does not: it is where a failed precondition stops the run, and
nothing else leads there. Taken literally, §7 would force every failure edge to
point somewhere the happy path also goes — which is not what a halt is.

**On the 1,552 lines.** The measured deletion is **net −920** across `commands/`,
`agents/`, `context/build-steps/`, `context/levels/` and `templates/`. §1's figure
counted prologue lines; some of what it counted is argument parsing and
slug-resolution logic that is genuinely per-command and stayed, and the reference
blocks that replaced the prose are not free. The deletion is real and the
single-source property is the point; the estimate was optimistic.

---

## 9d. Stage 3 as built — where the implementation departed from this document

Stage 3 shipped 2026-08-18: `make.build`'s opaque interior (Steps 0.5–11, one
work node since Stage 1) now has 11 declared nodes for the batch-test loop, the
bundled integration/build/lint fix loop, and the code-review fix loop. Four
things differ from §5's sketch and from what a literal reading of "the seven
loops" (ROADMAP.md line 443: lifecycle, phase, batch, fix, recover, remediate,
re-entry) would predict.

**Only three of the seven were new work, and the other four turned out to be
either already shipped or out of scope.** *Lifecycle* is the already-shipped
`prove.verify-gate.on_fail → make.phase-each` cycle. *Phase* is the
already-shipped `make.phase-each` itself. *Re-entry* is a documented
**behavior** of `build-tdd-agent` (it reads `context/iron-law.md` and gets
re-dispatched with failure details), not a distinct graph position — it
already happens inside whichever fix node dispatches it, and giving it its own
node would double-count the same event. *Remediate* (auto-build's own
re-open-a-committed-phase loop, its own 3/2 budget, in
`auto-build-orchestrator-agent.md`) is auto-build territory — a fourth
orchestration tier Phase 27 flags as unbenchmarked, same unmodelled bucket as
the `map`/`ops` lanes. That left exactly *batch*, *fix*, and *recover* —
matching Phase 20's own checklist verbatim, not the full seven.

**The loop-closing rule turned out to be structural, inferred from the body
list, not a separately declared field.** §5's example implies the back-edge is
just "part of the body," but the validator (`scripts/lib/graph-validate.awk`)
actually infers it from one specific place: the **last** entry in a loop's
`body:` list must have its own `next` (or a gate's `on_fail`) point at the
loop's id, or the build fails G8 ("must close"). Only the first and last body
entries are mechanically load-bearing — middle entries just have to exist as
real nodes (G5). This is worth stating plainly because it is easy to assume
every body entry is checked for adjacency the way `next`/`branches` are
elsewhere; it isn't.

**Step 7's three independent fix loops (test-regression, build, lint — each
"max 3 iterations" in the old prose) became one loop, `make.integration-fix-each`,
not three.** `prove.verify-gate` already bundles the same three checks into one
outer-lane gate; modelling three sequential loop positions for checks that
literally run build ∥ lint *concurrently* (§ Step 7.2/7.3) would misrepresent
them as ordered, for no navigational benefit — "you are fixing the integration
verification" is the useful GPS answer, not "you are specifically in the lint
sub-loop." The orchestrator's own per-check bookkeeping stays in working
context, the same place `make.build`'s un-modelled sub-steps already lived.

**`make.review-gate` closes its retry loop on the opposite edge from
`make.batch-gate`/`make.integration-gate`, and that asymmetry is deliberate, not
a defect.** The batch and integration gates are only ever reached from inside
their own loop body, so a PASS naturally means "re-evaluate `until` at the loop
head" (`next: <loop id>`), exactly mirroring `make.phase-gate`'s own shipped
shape. `make.review-gate` is reached **two** ways — directly from
`make.integration-fix-each` on the first review, and as `make.review-fix-each`'s
own bodylast on a re-review — so PASS has to skip past the loop unconditionally
(`next: make.phase-gate`) regardless of which way it was entered, and only FAIL
threads through the retry loop (`on_fail: make.review-fix-each`, which is what
satisfies G8's "closes the body" requirement here). A future reader should not
"fix" this to match the other two gates.

**The recovery ladder does not fit the schema, and that is the "hardest case"
result §9 asked Stage 3 to prove against.** Its three rungs
(`agents/build-orchestrator-agent.md` § Recovery Ladder) fire from any of the
new fine-grained dispatch points and each firing must resume the *specific*
node that lost its artifact. The graph's provenance model is a flat sequence of
entered nodes — there is no "return to caller" edge, because nothing in the
design ever needed one before. Forcing a fixed `next` onto a recovery node
would misrepresent it as always leading to one place when it actually has to
resume any of ~6 different ones. Rather than distort the schema to fit
(inventing a call-stack concept for one loop) or distort the ladder to fit the
schema (collapsing its rungs into a single fixed resume point, which would be
wrong), it stays exactly as documented today: prose in
`build-orchestrator-agent.md`, logged to the task file's `## Guard & Recovery
Log`. This is a proof, not a shortfall — Stage 3's abandon clause (§9) was
about the schema failing to express the *spine*; here the schema correctly
tells us one specific loop shape (dynamic, caller-relative resumption) is
outside what a static node graph can express, and that finding is worth having
before Stage 4 tries to model anything shaped like it.

---

> **Amended 2026-09-07 (ROADMAP.md Phase 61, reviewer split): two nodes added
> after `build.review-gate`.** `build.review-gate` keeps its name and is now the
> **standards** gate (`build-standards-agent` — the conformance/security half of the
> old `build-code-reviewer-agent`). Two new nodes follow it: `build.adversarial-run`
> (`work`, `build-adversarial-verifier-agent`) and `build.adversarial-gate` (`gate`).
> `build.review-fix-each` is now the shared fix loop for both gates — its `next` and
> `build.review-gate`'s `next` both point at `build.adversarial-run`, and
> `build.adversarial-gate`'s `on_fail` routes a real defect back into
> `build.review-fix-each` exactly as a standards finding does. `build.adversarial-gate`
> follows `build.review-gate`'s asymmetry, not `build.batch-gate`'s: PASS exits past
> the loop (`next: build.phase-gate`), only a defect threads the retry loop. A
> survived mutant is **recorded to the task file's `## Trust Ledger`, never blocked**
> — equivalent mutants make a zero-survivor gate unshippable, the same reasoning
> `commands/ship.md`'s Futures Ledger uses. The fine-grained `build` chain is now 13
> nodes, not 11.

## 9e. Stage 4 as built — where the implementation departed from this document

> **Amended 2026-08-26 (v6.0.0, ROADMAP.md Phase 52 PR3): the `map`/`ops` split
> this section describes no longer exists.** Everything below is accurate about
> what Stage 4 shipped on 2026-08-18 and is left standing as that record. Since
> v6.0.0: `map` is eliminated and its `c4` / `rules-index` / `ux-ingest` nodes
> live in `ops`, `map.done-end` is deleted with `ops.done-end` absorbing the
> terminal, and `map.spike` is now the lifecycle node `spec.research`. The
> generalisation this section made — from *read-only* to *no work item exists* —
> is what made that last move possible: stated per-invocation rather than
> per-lane, it covers `/sparkle:research --topic` without a lane-shaped
> exception. Read every `map.*` id below as a historical name.

Stage 4 shipped 2026-08-18, and turned out narrower than §9's own summary
("remaining lanes... retire step numbers... one vocabulary across the whole
workflow") suggested. Two findings, both discovered by checking the claim
against the actual command surface rather than assuming it:

**`shape`, `prove`, `learn`, and `land` were already modelled — Stage 1 did
that.** Only `map` and `ops` were genuinely empty. Rereading Phase 24's own
bullet ("Model `shape`, `prove`, `learn`, `land`, `map`, `ops`") against
`graph/workflow-graph.yaml` shows four of those six lanes already carrying
nodes since 2026-08-15; the bullet was written before Stage 1 shipped and
never updated. Stage 4's real scope was the two empty lanes.

**`map`/`ops` nodes are declared but carry no provenance, and that split needed
a decision this document didn't make.** The 8 commands routed here
(`map.c4`, `map.spike`, `map.rules-index`, `map.ux-ingest`, `ops.ignite`,
`ops.doctor`, `ops.roadmap`, `ops.uat-init`) are all task-independent — no
slug, no `.sparkle/tasks/<slug>.md` — so there is no ledger to append an entry
to, regardless of whether they get a graph node. The decision: model them
anyway, for GPS/vocabulary completeness (the graph is now the one canonical
map of the *whole* command surface, not only the work-item lifecycle subset),
but generalize the existing "a read-only invocation records nothing... a query
authorises nothing" carve-out (`context/workflow-graph.md`) from *read-only*
to *no work item exists* — several of these commands write real files
(`map.c4` writes architecture docs, `ops.ignite` sets up Sparkle), so
"read-only" was never the actual reason they were provenance-exempt.
`/sparkle:brainstorm` — the ninth previously-node-less command — got no
`map`/`ops` node: it already writes a task file and closes `shape.*` nodes
itself (see `shape.intake`), so a `map`/`ops` branch for it would compete with
a real entry point rather than fill a gap.

**Each `map`/`ops` work node needed a `next`, and the fix was one shared `-end`
per lane, not a call-stack.** `scripts/lib/graph-validate.awk`'s G2 check
requires every non-fork, non-`end` node to declare `next` — there is no
"terminal work node" shape in the schema. Rather than invent one, `map.done-end`
and `ops.done-end` were added as ordinary end nodes, mirroring `land.done-end`:
every `map`/`ops` command's single node points at its lane's shared end. This
is also what surfaced a genuine, pre-existing validator gap: G13's command-name
regex (`^sparkle:[a-z][a-z-]*$`) rejected `sparkle:c4` outright — no lane
before this one had a `command:` field containing a digit. Fixed to
`^sparkle:[a-z][a-z0-9-]*$`.

**"Retire step numbers from the command surface" only had real
graph-correspondence work in one place: `commands/ship.md`, renamed to
`commands/ship.md`** (resolving 17f — see ROADMAP.md Phase 24). Its Mode B
already conceptually spanned four graph nodes
(`learn.rules-extract` / `land.archive` / `land.pr` / `land.worktree-clean`)
under insertion-order step labels (`Step A`, `0`, `4B`, `4C.5`, `4D`, `4E`...)
— exactly the defect Phase 6 exists to delete, and the one lifecycle command
that never got `build.md`'s Stage-3 treatment (Steps 0.5–11 collapsing to node
references once `make.*` absorbed the detail). The other six lifecycle
commands (`task`, `plan`, `creative`, `verify`, `reflect`, `uat`) each map to
exactly *one* opaque graph node, so their internal `Step N` numbering restates
no graph fact and was left alone — Lens 1's test ("a fact about behavior has
exactly one canonical source") doesn't fire when there's no second source to
restate. That numbering is ordinary command-internal procedure, Phase 26
(prose polish) territory, not a Stage 4 defect.

**Naming `/sparkle:archive` → `/sparkle:ship` was a human decision, not a
derived one — same as every other Tier 3 judgment call in this design.** The
graph's `learn`/`land` split made the mismatch visible (the command's name
describes the bookkeeping side-effect; the reason a human invokes it is "ship
this") but did not resolve which way to go — keeping the name and documenting
the altitude was an equally coherent option. Settled by asking rather than
guessing, given ~174 existing references and no reversibility once consumers
adopt either name.

---

## 10. Open questions

- **Where does node prose live?** Options: stay in command markdown keyed by node id, or move to `graph/nodes/<lane>/<name>.md`. Staying put is cheaper and is the Stage 1–2 assumption; moving is better for reuse and is deferrable until Stage 3 shows whether nodes are genuinely shared.
- **Are eight lanes right?** Derived from reading the command surface, not from a model of the SDLC. Revisable without schema change — deliberately so.
- ~~**Does `entry` stay one path?**~~ **Settled in Stage 2 (§9c): yes, one path, subset by `skip_when`.** The guards are genuinely shared; what varies is which are redundant on a given invocation, which is what `skip_when` says. A second entry point would duplicate the chain to encode a fact the first can already carry.
- **How much of the route does a user see at once?** A GPS shows the next turn, not the whole trip. The likely answer is: current node + `does` + distance to the next `end`, with the full path available on request. Worth settling in Stage 1, since it determines how much `go` prints on every invocation.
- **Which branch carries the provenance?** Settled that it lives on the work item (§3c), but `context/branch-routing.md` splits Sparkle writes into **Work-Specific** (rides `feature/<slug>`) and **Core State** (flows to `metadata_branch`). Provenance is work-specific during the run, but the completed ledger is exactly the kind of history the archive should preserve. Decide whether it migrates at archive time or is copied — fragmenting it across two branches is the outcome to avoid.
- **What happens when a developer goes off-graph** — edits by hand, runs commands out of order, or resumes work Sparkle did not start? Detection is already solved: the adjacency check (§3c) fires on an illegal transition. What is undecided is the **response** — repair the provenance and re-anchor, or refuse and ask. Currently `go.md` falls back to team status and says why; that fallback stays until the graph can do better.
- **How much provenance is too much?** One entry per node entered, on every work item, in git. Cheap per entry, but a long build with a busy fix loop could produce a lot of them. Worth measuring in Stage 3 rather than pre-optimising — and worth remembering that the loop iterations are the entries most worth keeping, since they are the evidence Phase 13b needs.
