# The Workflow Graph

**Canonical source for everything below.** Commands and agents reference this file
rather than restating what the graph contains or how to query it — the graph exists
precisely because the same navigation facts were being hand-maintained in three
places that could drift apart.

- **The graph**: `graph/workflow-graph.yaml`
- **The design and its rationale**: [`docs/workflow-graph-design.md`](../docs/workflow-graph-design.md)
- **Roadmap**: `ROADMAP.md` Phases 6 / 7 / 20 / 24 (Stages 1-4, all shipped)

---

## What it is

A **GPS for one work item**. It answers where a piece of work is and what happens
next. Nobody is expected to hold the workflow in their head — that expectation is
the problem it solves, not the goal.

**Nothing the graph can derive may be hand-maintained.** If you find yourself
writing a table of "status X → run command Y", the graph already knows; query it.

---

## Position is a node id

A work item's position is a node id such as `build.phase-each`, not a status token.
The id carries lane, purpose, and place in one value, and it cannot drift, because
the validator rejects an id that is not a node.

Ids are `<lane>.<name><kind-suffix>`. The suffix and the `kind` field must agree,
which is checked:

| Suffix | Kind | Contract |
|---|---|---|
| `-check` | guard | no side effects; may halt; skippable under `skip_when` |
| `-fork` | fork | selects exactly one outgoing edge; no side effects |
| *(none)* | work | has side effects |
| `-gate` | gate | judges work already done; may route backward |
| `-each` | loop | a repeated body with an exit condition and a ceiling |
| `-end` | end | the run stops here |

Lanes: `entry` `spec` `build` `verify` `learn` `land` `ops`. Modelled today:
`entry` (the prologue), `spec → build → verify → learn → land` (the lifecycle
spine), and `ops` (the 7 commands that generate knowledge about the codebase or
configure the repo rather than advancing a work item — `ops.c4`,
`ops.rules-index`, `ops.ux-ingest`, `ops.ignite`, `ops.doctor`, `ops.roadmap`,
`ops.e2e-init`). `ops` nodes are entered but never write a provenance entry —
see "Commands with no work item to record against" in `entry-lane.md`.

`spec.research` is the one node outside `ops` that may also record nothing, and
the condition is the invocation's rather than the lane's: `/sparkle:research
<work-slug>` records an entry like any other lifecycle node, while
`/sparkle:research <topic> --topic` has no work file and so has no ledger to
append to. Same rule, applied per-invocation.

`spec.scout` and `spec.scout-gate` never record an entry. Scout runs once per
request, before any task file exists, and what it produces — the feature's graph
of tasks, approved at the gate — is itself committed to
`.sparkle/roadmap/<feat-slug>.md` (`context/scout.md`). Each task's own ledger
starts when the task starts, at `spec.intake`, which is why `spec.intake` stays
an entry point.

---

## The ledger lives on the work item

Each task file carries a `## Workflow Provenance` section holding a fenced `yaml`
block with two things:

- **`itineraries`** — the path template(s) the item committed to. The **active** one
  is in force. See "The itinerary is a template" below.
- **`provenance`** — an append-only list, one entry per node entered, carrying
  `entered` / `completed`, the input that decided the edge, and the edge taken.

It lives with the work item rather than in a runtime store: it survives interruption
for free, it diffs in a PR, and it needs no new state system.

```yaml
provenance:
  - node: build.phase-each
    entered: 2026-08-15T09:44:03Z
    completed: 2026-08-15T09:44:04Z
    input: {class: observed, iteration: 1, result: continue}
    next: build.build
```

**Every fork records the input that decided it**, and there are four classes —
`human`, `observed`, `config`, `state`. Only one is human. Recording only human
decisions would mean a path that forked on a test failure could not be replayed, and
skip detection would break: *"the guard ran and passed"* and *"the guard never ran"*
would both leave no trace.

> **The path is a pure function of the graph plus a recorded input at every fork.**
> Determinism is not "no branching" — it is "every branch is explained by a recorded value."

**An entry with `entered` and no `completed` is an interruption**, and that is the
resumption signal. It is not an error, and it is how re-entry works without
resumption being a step anyone writes.

**The graph validates the provenance; the provenance never overrides the graph.**

---

## The entry lane is per-invocation

Every command runs the same prologue before it does anything: print the context
line, fetch and index branches, refuse over uncommitted Sparkle edits, resolve the
slug, sync the branch, read task state, check preconditions, refresh the rules
index, hand off. That is the `entry.*` lane, authored once in
[`entry-lane.md`](entry-lane.md) and modelled in the graph.

**A work item walks it once per COMMAND, not once per item.** A task that runs
plan, build, reflect and archive walks it four times, so a ledger is not one path
but a series of **segments**, each beginning at `entry.context-check`, with the
lifecycle spine threaded through them. Three consequences the validator encodes:

- **Adjacency is judged on the lifecycle.** `spec.route-fork` recording
  `next: spec.plan` is satisfied by `spec.plan`, however many prologue entries
  sit between them. The prologue's own chain is still checked link by link.
- **A declared entry point may always be entered.** That is what lets the next
  command start. It is not a hole: the first *lifecycle* node on a ledger is held
  to the entry-point list too, and `entry.dispatch-fork` must hand off along an
  edge that is legal from where the item actually is — so the prologue cannot be
  used to reach `land.archive` from `spec.plan`.
- **Conformance ignores the lane.** The itinerary is a template of the lifecycle
  path. The prologue is neither optional nor a planning decision.

**A read-only invocation records nothing.** `/sparkle:go` reporting status,
`/sparkle:doctor`, `/sparkle:verify` without a slug — they walk the same guards
and append no entries. The ledger is evidence that *work* was authorised, and a
query authorises nothing.

**A skip is still an entry.** Every guard in the lane declares `skip_when`; a
guard whose condition holds records
`input: {class: state, result: skipped, skip_when: <the declared condition>}` and
does not run. P4 rejects a skip whose condition is not the one the graph declares.
*"The guard ran and passed"* and *"the guard never ran"* must not look the same
afterwards.

---

## The itinerary is a template, not a script

The plan commits to a path **template**; the provenance is its **unrolling**.

| The template fixes | The template does not fix |
|---|---|
| which nodes are visited | how many times a loop body runs |
| their order | which `observed` value a gate returns |
| which optional nodes are in or out | ordering within a parallel fan-out |
| every loop's budget ceiling | — |

Two runs of the same item cannot be guaranteed the same path — if the second hits a
test failure the first did not, they legitimately differ. What is guaranteed is
**conformance**: every node entered is permitted next, every loop stays inside
budget, every optional node matches what was confirmed, and any step outside the
template fails the run.

A node's `budget` of `plan:<key>` means the ceiling is fixed by the itinerary at plan
time rather than by the graph — `build.phase-each` cannot know the phase count.

---

## Querying it

Four questions, four answers, no prose to keep in step:

```bash
# Where am I, what's next, what's left, where do I go back to — all four at once.
bash "${CLAUDE_PLUGIN_ROOT}/scripts/workflow-position.sh" .sparkle/tasks/<slug>.md

# Scriptable single answers.
… --mode next        # the node id to enter next
… --mode command     # the slash invocation that performs it (empty if a fork decides first)
… --mode remaining   # the full remaining route, on request
… --mode on-fail     # where the current gate routes on failure
```

A GPS shows the next turn, not the whole trip: the default report is the current
node, its `does` line, the loop budget if one is in play, the command to run, and the
distance to the end. `--mode remaining` is the full route when someone asks for it.

At a fork or a loop the report names **what decides it** and lists the ways out,
rather than picking one. That is the `decided_by` field doing its job.

**What `--mode command` prints is an invocation, not a file name.** Several nodes may
be performed by one command file — `ship` performs three, `verify` performs
`verify.verify-gate` and `verify.e2e-gate`, `ignite` performs `ops.ignite`, `ops.e2e-init`
and `ops.ux-ingest` — and those are told apart only by a subcommand. So the node
carries `sparkle:verify e2e`, not `sparkle:verify`; printing the bare command would
route the reader at the wrong branch of the right file.

---

## Enforcement is two layers

**Primary — the transition check.** A node cannot be entered unless the itinerary
permits it next. Writing the provenance entry **is** the gate, and it fails closed.

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/provenance-validator.sh" .sparkle/tasks/<slug>.md --can-enter <node-id>
```

Exit 0 permits, 1 refuses. **Obey the exit code.** Refusal is not advisory, and there
is no override flag. Then append the entry with `entered` set, do the work, and set
`completed` and `next` when it is done.

**Backstop — `hooks/workflow-transition-guard.sh`.** A `PreToolUse` hook scoped to
`git commit`, `.sparkle/` writes, and agent dispatches the graph attributes to a node.
It is deliberately **not** scoped to `Read` — a hook on the hottest path costs more
than it catches and gets disabled.

> The hook catches the **bypass**. The transition check catches the **deviation**.
> Neither substitutes for the other.

**It blocks two things, and they are scoped differently.**

| Check | Applies to |
|---|---|
| the ledger does not validate | every watched tool |
| **no node is open** — nothing authorised this | `.sparkle/` writes and graph-attributed dispatches, **not** `git commit` |

**One file is exempt from the second check: the item's own task file,
`.sparkle/tasks/<slug>.md`.** It holds the ledger, so opening a node *is* a write to it;
refusing that write while nothing is open meant no command could open the first node of an
invocation. The first check still applies to it, so a ledger that does not validate still
blocks the write. Every other `.sparkle/` path, and every dispatch, still needs an open
node. File paths are read with backslashes normalised, so a Windows path is judged the
same as a POSIX one.

The second is the design's actual bypass signal. Commits are excluded because
`PreToolUse` fires *before* the tool runs: a write that *closes* a node still sees it
open and passes correctly, but the **commit of that same closure** sees it closed with
nothing else open — which is how every command ends as it hands off to the next one.
Nothing in the file tells that apart from a real bypass, so enforcing it would fire on
the last commit of every phase of every task.

It is a `PreToolUse` hook, so it fires on the agent's tool calls, not on a human typing
`git commit`. It never stands between a person and their own repository.

Full validation of an item's ledger:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/provenance-validator.sh" .sparkle/tasks/<slug>.md
bash "${CLAUDE_PLUGIN_ROOT}/scripts/provenance-validator.sh" .sparkle/tasks/<slug>.md --require-complete   # at archive
```

---

## When the plan turns out to be wrong

Three shapes, not one. Collapsing them is expensive in both directions.

| Event | When | Effect |
|---|---|---|
| `amend` | a **step** was wrong — this phase needs an extra node, or an optional node should now be included | nodes ahead change; the itinerary is versioned, the prior version retained |
| `replan` | the **plan** was wrong — wrong approach or decomposition | a new itinerary supersedes the old; the prior is closed with a reason |
| `restart` | a replan where prior work has no salvage value | a replan that also discards the branch |

**Restart is one option, not the default.** Discarding six conformant phases of eight
because phase seven needs a different approach destroys work that passed its gates.

All three are recorded as provenance entries, all three are human-approved, and **the
lesson is captured in all three cases** — learning does not depend on throwing the
work away. The validator enforces that: a deviation needs `class: human`, an
`approved_by`, a `reason`, and an itinerary version that exists.

```yaml
  - event: replan
    at: 2026-08-15T16:00:00Z
    input: {class: human, approved_by: marc}
    itinerary: 2
    reason: phase 1 showed the decomposition split the wrong seam
```

**A `replan` is a learning event about the planner, not the builder.** It points
upstream at `/sparkle:plan` and `spec-writer-agent` rather than at the code, and it
fires mid-flight when the evidence is freshest. Reflection only fires after a task
completes, so this class of feedback exists nowhere else in Sparkle.

---

## Observed error signals

These are generated by every run and were previously discarded. They are **observed
rather than self-reported**, which is what makes them usable as evidence later
(ROADMAP Phase 22's objection to `evidence_count` is that a reflecting agent
increments it about itself).

| Signal | Where it shows up |
|---|---|
| gate failure | a `gate` entry whose recorded `result` took the `on_fail` edge |
| budget exhaustion | a loop at its ceiling — the transition check refuses the next iteration |
| skip violation | P4 — a skip with no `skip_when` behind it |
| deviation | an `amend` / `replan` / `restart` event |

---

## Editing the graph

`graph/workflow-graph.yaml` is a **strict YAML subset**, not general YAML — the
parser rejects anything outside it rather than guessing, because a parser that
guesses turns a malformed graph into a wrong graph. The rules are at the top of the
file. After any edit:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/graph-validator.sh"
```

It runs in `tests/run.sh`, so a malformed graph fails CI rather than failing someone
mid-run. There is no override flag.

---

## What this does not claim

**The graph guarantees the route, not the cargo.** A deterministic path says nothing
about the reproducibility of the work product — the same path run twice produces
different code, because the agents doing the work are not deterministic. What is
guaranteed is that the *sequence of nodes* is explained, replayable, and auditable.

**The workflow graph is not the spec graph.** This one describes *how Sparkle runs*.
Story Complete's spec graph describes *what is being built*. Context is a function of
both — `Context = f(node, spec-subgraph)` — and the `context:` field here supplies the
node half. It must be built as an input to that, never as a second loader.
