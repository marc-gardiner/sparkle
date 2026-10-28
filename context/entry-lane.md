# The Entry Lane — the prologue, authored once

**Canonical source for what every `/sparkle:*` command does before it does
anything.** Commands reference this file; they do not restate it. Until Phase 7
each command carried its own copy under its own numbering — `Step 0.01`,
`0.02`, `0.03`, `0.05`, `0.1`, `0.5` in `design.md` alone — and the same
operation had a different number in every file.

The lane is **modelled in the graph**, not just described here:
`graph/workflow-graph.yaml`, ids `entry.*`. This file is that chain in words.
If the two disagree, the graph is right — it is the one a script reads.

---

## The chain

Nine nodes, in order. Each names the file carrying its detail; none of that
detail is repeated here.

| Node | What it does | Detail |
|---|---|---|
| `entry.context-check` | Print the one-line context header. | `context-line.md` |
| `entry.discovery-check` | Fetch refs, index in-flight branches. | `discovery.md` § Discovery Sequence |
| `entry.clean-tree-check` | Refuse to run over uncommitted Sparkle edits. | `discovery.md` § Invariants Enforced (7) |
| `entry.slug-check` | Resolve which work item this is about. | `slug-rules.md` |
| `entry.sync-check` | Rebase the work item branch onto its base ref. | `discovery.md` § Sync-Before-Resume |
| `entry.branch-check` | Read task state from the branch tip; move into the checkout. | `branch-routing.md` § Routing Table + § Auto-Branching Sequence |
| `entry.phase-gate` | Check this command's preconditions. | `phase-gates.md` (+ sidecars `phase-gates/reference-integrity.md`, `phase-gates/e2e-gate.md`) |
| `entry.rules-check` | Rebuild the agent-rules index if it is stale. | `agent-rules-loading.md` |
| `entry.dispatch-fork` | Hand off to the lifecycle node this **invocation** performs — a subcommand routes to its own node, so classify it before running the lane. | the graph |

A failed `entry.phase-gate` routes to `entry.halt-end`: the invocation stops and
the work item has not moved. It is not the end of the item, and the next attempt
starts a fresh prologue.

**Computing the context line must never block the command.** On any error print
the short form `[<repo> · <branch>]` and carry on. It is a road sign, not a gate.

---

## Skipping is computable, and it is the payoff

Every guard in the lane declares `skip_when`, and so does `entry.phase-gate` —
the lane's one gate, which a whole class of commands reaches with no precondition
to check. A command whose condition holds **does not run that node** — which is
the thing no command could do before, because nothing could prove the prologue
was redundant.

| Node | `skip_when` | Holds when |
|---|---|---|
| `entry.context-check` | `header_already_printed_this_invocation` | a command re-enters the lane inside one invocation |
| `entry.discovery-check` | `discovery_ran_this_session` | discovery already ran and its index is still in memory |
| `entry.clean-tree-check` | `command_writes_no_memory` | the invocation only reads — `doctor`, `verify`, bare `go` |
| `entry.slug-check` | `invocation_names_no_work_item` | no slug argument and none inferable — `ignite`, `doctor`, `roadmap` |
| `entry.sync-check` | `branch_not_behind_its_base` | the work item branch is already current |
| `entry.branch-check` | `invocation_names_no_work_item` | as above |
| `entry.phase-gate` | `command_has_no_phase_gate` | the invocation runs a command with no Phase Gate section — `go`, `doctor`, `roadmap`, `research`, `brainstorm`, `rules-index`, `task`, and the `build` dispatcher |
| `entry.rules-check` | `no_agent_rules_configured` | `.sparkle/agent-rules/*.md` is empty |

**A skip is still recorded.** It is a ledger entry like any other, carrying
`input: {class: state, result: skipped, skip_when: <the declared condition>}`.
The validator rejects a skip whose condition is not the one the graph declares,
and rejects a skip on a node that declares none — *an unrecorded skip is an
omission, not an optimisation* (design §3c). "The guard ran and passed" and "the
guard never ran" must not look the same afterwards.

---

## Resumption is not a step

There is no resumption node, and no command should carry a "Step 0.1: Check for
Interrupted Session" any more. **An entry with `entered` and no `completed` is
the interruption**, and re-entry at that node is the resumption:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/workflow-position.sh" .sparkle/tasks/<slug>.md
```

If it reports a node as *entered but not completed*, that is where the run
resumes — regardless of which command left it there, because the prologue's
guards are command-agnostic. The transition check enforces it: while a node is
open, the only node you may enter is that one. Nothing needs a `Can Resume`
flag, a `RESUMING` marker, or a decision tree, and a command that re-derives
resumption from status strings is reading a mirror instead of the truth source.

Dispatch is synchronous (`subagent-dispatch.md`), so no subagent survives an
interruption: an artifact is done if its output file exists, and re-dispatched
otherwise. Never hold agent ids across a resume.

---

## The lane is per-invocation

A work item walks `entry.*` **once per command**, not once per item. A task that
runs plan, build, reflect and archive walks it four times, so the ledger reads as
a series of segments, each beginning at `entry.context-check`, with the lifecycle
spine threaded through them.

That is why:

- `entry.context-check` is a declared entry point — it may always be entered, and
  that is what lets the next command start.
- lifecycle adjacency skips over the lane. `spec.complexity-fork` recording
  `next: spec.plan` is satisfied by `spec.plan`, however many prologue entries
  sit between them.
- the itinerary lists no `entry.*` nodes. It is a template of the **lifecycle**
  path — which phases, which optional nodes, which order — and the prologue is
  neither optional nor a planning decision.

**A read-only invocation records nothing.** `/sparkle:go` reporting status,
`/sparkle:doctor`, and `/sparkle:verify` without a slug walk the same guards and
append no entries: the ledger is evidence that *work* was authorised, and a query
authorises nothing. Recording is for an invocation that goes on to perform a
lifecycle node.

---

## Commands with no work item to record against

`/sparkle:c4`, `:ignite`, `:ignite ux`, `:ignite e2e`, `:doctor`, `:roadmap` and
`:rules-index` honour this contract but record no provenance.
Since Stage 4 (`docs/workflow-graph-design.md` §9e) each has a real `ops.*`
node — `entry.dispatch-fork` routes to it — but entering it still writes
no ledger entry: these commands are task-independent (no slug, no
`.sparkle/tasks/<slug>.md`), so there is no ledger to append to. The same "a
query authorises nothing" reasoning above generalizes from *read-only* to *no
work item exists*. `/sparkle:brainstorm` stays absent from the fork entirely —
it writes a task file and closes `spec.*` nodes itself, so it needs no
`ops` node of its own.

**`/sparkle:research` is on this list only half the time, and that is the rule
working rather than an exception to it.** The condition is *no work item to
record against*, which is a property of the invocation: `/sparkle:research
<work-slug>` has one and records an entry at `spec.research` like any other
lifecycle node; `/sparkle:research <topic> --topic` has no work file, so there
is no ledger to append to and none is written.

---

## What a command still writes for itself

Everything above is shared. A command's own file carries only what is **true of
that command and not of the others**:

- which guards it skips, and why, when the reason is not the table above
- its argument shape and usage error
- which `phase-gates.md` section (or sidecar — `phase-gates/reference-integrity.md`,
  `phase-gates/e2e-gate.md`) its `entry.phase-gate` executes
- the lifecycle node it enters, and the work it does there

If you find yourself writing a fetch sequence, a clean-tree check, a rebase
ladder, or a resumption decision tree into a command, it belongs here instead —
or it is already here.
