# Sparkle Workflow Graph — Design

**Status**: Design, pre-implementation
**Date**: 2026-08-06
**Roadmap**: `ROADMAP.md` Phase 18
**Decision driver**: Sparkle is not yet adopted. **Simplification is the goal, not capability.** Every choice below is resolved toward less surface area, and any new construct must earn its complexity cost explicitly.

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

### The cost, measured

**1,552 lines of prologue** across 12 commands, doing roughly the same five things under ten numbering schemes. (`archive.md`, `build.md`, `auto-build.md`, and `roadmap.md` use different shapes and are not in that count, so the true figure is higher.)

---

## 2. Principles

1. **One graph.** Not one graph per lane, not a separate entry graph. Segmentation must earn its complexity cost, and it has not yet.
2. **The graph is machine-readable and developer-legible in the same artifact.** If a developer needs a tool to understand the workflow, the design has failed its primary goal.
3. **Structure lives in the graph; prose lives in markdown.** No generation step, no build pipeline.
4. **Every construct must delete more than it adds.** A node kind that does not make something skippable, checkable, or shorter does not belong in the schema.
5. **The workflow graph is not the spec graph.** See §8.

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
| `does` | one line, present tense. The whole point is that this is readable without opening anything else. |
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

That is eleven fields total, six of them kind-specific. A developer can hold the whole schema in their head, which is the requirement.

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

| Stage | Scope | Proves |
|---|---|---|
| **1** | Author the schema + validator + tests. Model `entry.*` only. Nothing else changes. | That the schema is sufficient and legible |
| **2** | Route the 15 commands that share the prologue through `entry.*`; delete the restated prose. | The 1,552-line deletion, and that entry points work |
| **3** | Model the `make` lane, including `batch-each`, `fix-each`, and the recovery ladder. | That loops-as-declarations hold up on the hardest case |
| **4** | Remaining lanes. Retire step numbers from the command surface. | — |

Stage 1 is worth doing alone. If the schema cannot express `entry.*` without growing, the design is wrong and should be revised before it spreads.

---

## 10. Open questions

- **Where does node prose live?** Options: stay in command markdown keyed by node id, or move to `graph/nodes/<lane>/<name>.md`. Staying put is cheaper and is the Stage 1–2 assumption; moving is better for reuse and is deferrable until Stage 3 shows whether nodes are genuinely shared.
- **Are eight lanes right?** Derived from reading the command surface, not from a model of the SDLC. Revisable without schema change — deliberately so.
- **Does `entry` stay one path?** It currently assumes every command needs the same prologue. If a command needs three of five guards, `skip_when` may be doing work that a second entry point would express more honestly.
- **What does a user see?** The graph is for developers and the runtime. Whether node ids surface in command output is a separate legibility question, and the answer is probably "only on failure."
