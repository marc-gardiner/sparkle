# Sparkle Workflow Graph — Design

**Status**: Design, pre-implementation
**Date**: 2026-08-06
**Roadmap**: `ROADMAP.md` Phase 18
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

`commands/creative.md` runs `0.01 → 0.02 → 0.03 → 0.05 → 0.1 → 0.5` because each new precondition had to be wedged in front of the previous one. These are sedimentary layers, not a taxonomy.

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
  does: Fetch refs and refuse to run over uncommitted memory-bank edits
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
| `skip_when` | guard | a named condition under which this node is provably unnecessary |
| `branches` | fork | map of condition → next id |
| `body` / `until` / `budget` | loop | the repeated subgraph, its exit condition, its ceiling |
| `escalate` | loop | what changes when the budget is hit (model tier, or human) |
| `agent` | work | the subagent dispatched |
| `context` | any | context files this node needs — the unit of loading becomes the node |
| `gate_script` | gate | the Tier 0 script whose exit code decides |

Eleven fields total, six of them kind-specific. The schema is small so that **a node is readable in isolation** — which is what lets the graph answer questions one node at a time. This is not a claim that anyone memorises the graph; it is what makes not memorising it workable.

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
| `-gate` | gate | judges work already done; may route backward | no |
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

**What this replaces**

| Today | Becomes |
|---|---|
| `Step 0.03: Read Task State, Then Enter the Feature Branch Checkout` | `entry.branch-check` |
| `Step 0.2: Phase Gate (MANDATORY)` | `entry.phase-gate` |
| `Step 4B: Consolidate Learned Rules` | `learn.rules-extract` |
| `Step 8: Code Review` | `make.review-gate` |

Note that `learn` and `land` separate cleanly — which independently answers the open question in Phase 17f. `/sparkle:archive` is doing `learn` work and `land` work under a single name taken from neither.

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
- every lane in an `id` exists in the lane list

This is the same class of check as `commit-guard.sh`, and it inherits Phase 16's requirement: **the validator ships with tests.** A structural gate nothing verifies is the defect Phase 16 exists to fix; do not reintroduce it here.

---

## 8. Relationship to the Phase 8 spec graph

These are **two different graphs** and conflating them would be a serious error.

| | Workflow graph (this doc) | Spec graph (Phase 8 / Story Complete) |
|---|---|---|
| Describes | *how Sparkle runs* | *what is being built* |
| Nodes | guards, work, gates, loops | entities, rules, acceptance criteria |
| Owner | Sparkle | Story Complete (`meta.schema.yaml`) |

The interaction is context loading, and there must be exactly one mechanism:

> **The workflow graph says which node is running. The spec graph says what the work is about.**
> **Context = f(node, spec-subgraph).**

Phase 8 seam 1 replaces per-command context loading with a spec-graph traversal pack. The workflow graph's `context:` field supplies the *node* half of that function and must be built as an input to seam 1, never as a second loader. Building both independently produces the duplicate-implementation mistake seam 3 already warns about.

**Also note**: Phase 8 seam 3 derives complexity from blast radius, which **removes the L1–L4 decision entirely**. Do not model `shape.level-fork` as permanent.

---

## 9. Staging

Deliberately incremental. A big-bang rename across 19 commands before the convention survives contact would be exactly the structural mistake this design exists to prevent.

**Staged for earliest navigation, not cheapest first step.** GPS is the point, so the first stage has to produce working guidance — otherwise the design's central claim goes untested while cost accumulates.

| Stage | Scope | Proves | Visible payoff |
|---|---|---|---|
| **1** | Schema + validator + tests. Model the **lifecycle spine at command granularity** (~15 nodes: `shape → make → prove → learn → land`). Point `/sparkle:go` at it and **delete its routing table**. | The schema is sufficient, and the GPS contract (§3b) is answerable | `go` guidance is derived instead of hand-synced — one known-fragile table gone |
| **2** | Model `entry.*`; route the 15 commands sharing the prologue through it; delete the restated prose. | Entry points work; guards and `skip_when` hold up | The **1,552-line deletion**, and resumption stops being a step |
| **3** | Model `make` at node granularity — `batch-each`, `fix-each`, the recovery ladder, explicit failure edges. | Loops-as-declarations survive the hardest case | GPS gets fine-grained: *"4 of 9 in make"* and real re-routing |
| **4** | Remaining lanes. Retire step numbers from the command surface. | — | One vocabulary across the whole workflow |

**Stage 1 is worth doing alone and is cheap to abandon.** If the schema cannot express the lifecycle spine without growing, or if the four GPS questions cannot be answered from it, the design is wrong and should be revised before it spreads. Note that Stage 1 deliberately models the spine *coarsely* — command-granularity nodes — so that the navigation claim is tested before the expensive decomposition work begins.

---

## 10. Open questions

- **Where does node prose live?** Options: stay in command markdown keyed by node id, or move to `graph/nodes/<lane>/<name>.md`. Staying put is cheaper and is the Stage 1–2 assumption; moving is better for reuse and is deferrable until Stage 3 shows whether nodes are genuinely shared.
- **Are eight lanes right?** Derived from reading the command surface, not from a model of the SDLC. Revisable without schema change — deliberately so.
- **Does `entry` stay one path?** It currently assumes every command needs the same prologue. If a command needs three of five guards, `skip_when` may be doing work that a second entry point would express more honestly.
- **How much of the route does a user see at once?** A GPS shows the next turn, not the whole trip. The likely answer is: current node + `does` + distance to the next `end`, with the full path available on request. Worth settling in Stage 1, since it determines how much `go` prints on every invocation.
- **Does position live on the work item or in the graph runtime?** On the work item (`tasks/<slug>.md`) matches the existing git-backed, no-mutable-registry model and survives interruption for free. Recorded here as the assumption rather than a decision, because it is the one choice that is expensive to reverse later.
- **What happens when a developer goes off-graph** — edits by hand, runs commands out of order, or resumes work Sparkle did not start? A GPS has to recover from "you have left the route." Currently `go.md` falls back to team status and says why; the graph should be able to do better, and if it cannot, that fallback needs to stay.
