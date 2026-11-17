# Sparkle × Story Complete — Integration Design

**Status (2026-11-10, Sparkle 19.30.0).** The verdict stands: layer, don't merge. One seam is
built: the opt-in spec gate (`ROADMAP.md` Phase 18a). The rest is open: Test Continuity (Phase
18b), context packs and authoring through Story Complete's tools (Phase 19), and decision maps
(Phase 81). Sparkle has not yet run end to end on a real project; the first run is planned on
Story Complete itself, with the gate on (Phase 15). § Where things stand says what is built and what changed in
Sparkle since this plan was written.

**Roadmap**: Phases 15, 18, 19 (Story Complete seams), 81 (decision maps).

**Decision driver**: the question is not whether Story Complete is worth building. It is how
the two systems relate, because two of the four ways to answer that quietly destroy the thing
that makes each one worth having.

---

## Where things stand

### Built

| What | Where it lives |
|---|---|
| The opt-in gate: set `universe_path` in `.sparkle/sparkle-config.md` and Sparkle runs `nsm-validate` over that universe. Pass or fail is an exit code, never a model's opinion | `scripts/spec-gate.sh` (Phase 18a, 9.2.0) |
| `/sparkle:build` refuses to start for a project that set the key until the universe exists, holds a node file and `nsm-validate` is installed (`--presence`) | `context/phase-gates.md`, build gate check 3 |
| Every build phase prints a `spec:` line (`n/a`, `PASS`, `FAIL`, `ERROR`). FAIL and ERROR escalate at once, with no fix loop: an agent must never edit the spec until the validator goes green | `context/build-steps/integration-verification.md` § The spec check, `agents/build-verifier-agent.md` |
| `/sparkle:task`'s no-spec path runs the same check (the verifier, or the command itself when Scout dropped the verifier) | `commands/task.md` |
| The PR's trust package has a **Spec** line and, under **Not covered**, says a spec PASS proves the universe is valid, not that tests cover it | `context/close/trust-package.md` |
| `/sparkle:ignite` finds a universes folder (`nsm-context root`, `.story-complete.toml` or `universes/`), asks which universe to gate on, writes `universe_path` and confirms it with `spec-gate.sh --presence` (19.30.0) | `context/ignite/ignite-flow.md` § Story Complete Spec Gate Offer |
| A **Known Failures** list in `profile.md`: tests that already fail on the target branch are reported by the verifier without failing a phase. It came out of the first ignite on Story Complete (19.30.0) and is a Sparkle feature, not a Story Complete one | `context/ignite/ignite-flow.md`, `agents/build-verifier-agent.md` |

The script checks two things itself rather than trusting the validator: that the folder
exists, and that it holds at least one node file. A Story Complete engine built before its
fix for this reported `PASS` over an empty folder. The script also reads a Python traceback as
`ERROR`, because an uncaught exception exits 1, the code `nsm-validate` uses for "the spec has
a problem".

### Open

| What | Phase |
|---|---|
| Use the gate on a real run, on Story Complete's own self-model universe | 15 |
| **18b**: call Story Complete's Test Continuity checks, so a phase cannot pass with tests that do not cover its scenes. Must cover the no-spec path (§ The small-change path) | 18 |
| Report to Story Complete: a node whose `"id"` is a number crashes Pass 1 and exits 1, which reads as a spec failure | 18 |
| Seam 1 (context packs), Seam 4 (authoring through Story Complete's tools), vocabulary challenge routed by task type, the C4-versus-`arc.` question, moving the `story-complete-quiz` skill into Sparkle, rule promotion | 19 |
| Decision maps for large, multi-session work | 81 |

### What changed in Sparkle underneath this plan

- **There are no Levels and no workflow graph.** Every request goes through Scout
  (`context/scout.md`), which splits it into a graph of session-sized tasks. Each task lists the
  steps it keeps and drops (`spec`, `design`, `build`, `verify`, `close` and build's quality
  steps), each drop with a reason. The old "Seam 3" (derive the Level from the graph) has no
  Level to derive and is no longer a roadmap item. § Sizing work from the graph says what is left of the idea.
- **`/sparkle:plan` is `/sparkle:spec`**, and a task that drops `spec` goes through
  `/sparkle:task` instead of `/sparkle:build`. Close is `/sparkle:close`, not `ship`.
- **Sparkle's files**: a task's plan lives in `.sparkle/tasks/<slug>.md`, design decisions in
  `design/`, verify's capture and any reflection in `reflection/`, close-outs in `completed/`.
  There is no `creative/` or `archive/`.
- **A quality registry** of 53 dimensions, chosen per project in `.sparkle/quality.md`
  (`docs/quality-programme-design.md`), now decides which checks a phase gets.
- **The adversarial verifier** (the adversarial check) is built. It is the half of § The boundary Continuity does not move that Story Complete
  leaves to Sparkle.

---

## The question

**Would putting Story Complete's truth layer inside Sparkle's process layer create a superior
system?**

Sparkle runs a disciplined build loop (spec, tests first, code, standards, adversarial checks,
verify, close) against a target that is prose. Its gates check that tests pass, the build works
and lint is clean. Nothing in them checks *did we build what was specified*, because nothing
enforceable exists to check it against.

Story Complete is the missing half: a typed graph with a validator that can answer is this
precondition satisfiable, does this scene contradict that one, is this story reachable at all,
for a *product spec* rather than for code. Each system negates the other's central weakness.
The question is what "unify" should mean.

```mermaid
flowchart LR
    subgraph SPEC["Story Complete — the truth layer"]
        U["universe/<br/>typed graph"]
        V["validator<br/>4 passes"]
        C["Test Continuity<br/>(not wired in yet)"]
        U --> V
        U --> C
    end

    subgraph WORK["Sparkle — the work layer"]
        G["spec gate<br/>(built, 18a)"]
        B["TDD build<br/>RED -> GREEN"]
        A["adversarial verifier<br/>are the tests any good?"]
        B --> G --> A
    end

    G -->|"nsm-validate"| V
    G -.->|"18b"| C
```

Close the loop and the gate gains a question it can actually answer: not only *does it work*,
but *is it the thing that was specified*. Today it answers half of that: the spec is valid.
Whether the tests cover the spec is 18b.

---

## Verdict: layer, don't merge

| | What it means | Outcome |
|---|---|---|
| **Merge** | One repo, one product, one ontology. Universe node types replace Sparkle's own files | Collapses two working ontologies into one contested one, couples release cycles, and makes Story Complete Claude-Code-only |
| **Layer** | Two products. Sparkle *calls* a universe and refuses to build a linked task without one. The seam is a contract, not a fusion | The same closed loop, none of the collapse. Story Complete stays cross-agent and separately sellable |

**Recommendation: layer.** A seam to layer across already exists: Story Complete's MCP server
(`tools/mcp_server.py`) exposes validation and serialization over stdio to any MCP client, and
its commands are installed on the PATH. Sparkle does not need to merge codebases to depend on
the universe; it needs to call it. Phase 19's Seam 4 item states the boundary as *"a library of
interfaces it calls, not a schema it internalizes"*. That sentence is this verdict, restated as
an implementation constraint, and `scripts/spec-gate.sh` is its first instance.

**On naming:** name the relationship, not a new thing. The value is legible when it reads as
"the build harness that runs on Story Complete": engine and harness, two names, one seam.

---

## What layering buys

Ranked by how much each changes, with its state today.

### The gate becomes meaningful: Phase 18

The biggest single gain. The verifier's verdict used to cover test, build and lint only. With
the spec check in it, a phase blocks on **spec conformance**: an unsatisfiable precondition, a
contradicted outcome, an orphaned scene. **Built as 18a** (§ Where things stand). 18b adds Story Complete's Test
Continuity (§ Test Continuity) so the gate can also say a scene has no covering test, or its conformance is
unknown. Only then can a phase no longer pass with green tests for the wrong feature. **If
only one seam gets built, it is this one.**

### Learned lessons can be promoted into enforceable rules: Phase 19, "Later"

`.sparkle/agent-rules/_learned/` is persuasion: a prompt an agent reads. Layered, a learned rule
with enough evidence can become a `rule.` node with `applies_to` edges, and the validator
catches its violation instead of a prompt asking nicely. This is the most defensible novel
claim in the combined system, and it only exists because both halves are present. It is also
the most carefully gated item:

- **Blocked on Phase 22.** `evidence_count` still counts how often a reflecting agent called a
  rule relevant. Promoting a self-report to a validator-enforced rule turns an opinion into a
  hard gate. Phase 22 has shipped the git outcome check (`scripts/outcome-git.sh`, 19.24.0) and
  the learned-rules write gate; ranking rules on outcomes is still open.
- **An ADR-style filter on top.** Even well-evidenced rules earn enforcement only when all three
  hold, the test [mattpocock/skills' `domain-modeling`](https://github.com/mattpocock/skills/blob/main/skills/engineering/domain-modeling/SKILL.md)
  uses for an ADR: hard to reverse, surprising without context, and the result of a real
  trade-off with genuine alternatives. A rule that fails stays a suggestion.

### Sizing work from the graph: Seam 3, now mostly moot

The old idea: derive the Level from the graph's blast radius instead of asking for a guess.
Levels are gone. What remains is a smaller version: Scout already measures a task's files,
their dependents and their covering tests (`scripts/scout-measure.sh`). With a universe, it
could also count the nodes a change touches, the rules governing them and whether it crosses an
`arc.` boundary. Nothing in ROADMAP.md plans this. **Open question for Marc:** keep it as an
idea under Phase 19's Seam 1, or drop it.

### Progressive context loading stops being a hand-kept list: Phase 19, Seam 1

Sparkle's per-command context loading is a curated list. A pack compiler would derive the same
thing from the spec's own edges, so it cannot drift from the structure it describes. This
supersedes Phase 11's conditional-loading audit rather than sitting beside it: measure there as
a baseline, then replace the mechanism here. Highest value per hour of the open seams, and
measurable at once in token cost. (An early design figure of about 15K tokens per pack was never
measured.)

### The spec writer gains a schema instead of a word list: Phase 19, Seam 4

`agents/spec-writer-agent.md` enforces a closed set of acceptance-criteria prefixes and halts
with a `TAXONOMY_GAP` block when it cannot map an intent onto the list. The mechanism is a model
checking a markdown list. Story Complete does the same job with `nsm/meta.schema.yaml` and a
validator that does not need persuading. Layered, the spec writer calls Story Complete's MCP
tools to author and validate a node, and gets back a validated reference or a rejection.
`TAXONOMY_GAP` survives as a schema failure the tool call surfaces. **Scoped to `End-User
Feature` tasks only.** `NFR/Infrastructure` tasks never become nodes, so
`context/taxonomy-linter.md`'s prose rules remain their permanent mechanism. Its authoring half
is blocked on Phase 22 (§ Learned lessons can be promoted into enforceable rules).

---

## Where the seams tear

Ranked by severity.

### The determinism boundary: structural, decides the verdict

Story Complete's rule (in `nsm/meta.reasoning-modules.yaml`) is that reasoning modules are the
only components permitted to call Claude; everything else is deterministic. Each registered
module carries an input contract, an output contract, a versioned prompt, an eval reference and
a deterministic fallback. Sparkle is about 35 agents making unbounded Claude calls, with prose
Return Contracts and no prompt versions or evals. Merging forces a choice: register every agent
(a very large project, and not a side effect of unification), or carve an exemption that guts
the rule. **Layering dissolves this.** Sparkle's agents are clients of Story Complete, the same
status Claude Code has. No exemption, no registration project.

### Two ontologies that overlap about 70%

| Sparkle | Story Complete | Fit |
|---|---|---|
| feature (`.sparkle/roadmap/<feat-slug>.md`) | `story.` / `arc.` | close |
| task (`.sparkle/tasks/<slug>.md`) | none | no clean counterpart |
| phase | none: a phase is workflow, not world-state | none |
| acceptance criterion | a scene's expected outcomes (the scene is the fixture) | close, different shape |
| `profile.md` § Principles | `rule.` | good fit |
| `profile.md` § Stack and § Commands | **forbidden in nodes** | direct conflict |
| design document (`.sparkle/design/`) | none; a story's `decision_log` holds design reasoning in a different shape | no clean counterpart |

Keep both without a boundary and there are two names for one thing, the second-source-of-truth
drift both projects have been bitten by. **Layering lets the boundary be honest: the universe
holds what must be true; Sparkle holds how work moves.** A phase never becomes a node. A task
file points at the nodes it implements. Two vocabularies, one direction of reference.

### Technology-agnosticism cuts against a build harness

Story Complete forbids concrete technology in any node. Sparkle's build layer is technology all
the way down: test runners, lint commands, framework patterns. **Universe = what, project
config = how.** Test commands live in `.sparkle/profile.md` § Commands and never in a rule node.

### The small-change path: a decided gap, closed only by 18b

The old worry: does a typo fix need an authored, validated node first? Yes taxes the commonest
work and gets bypassed; no leaves an exemption sized exactly like "small changes", where drift
enters. Today's answer: a task that drops `spec` goes through `/sparkle:task`'s no-spec path,
and the spec check runs there too. When the verifier is kept, the verifier runs it. When Scout
dropped the verifier, the command is *told* to run `spec-gate.sh` before committing, but
nothing enforces acting on the result. Marc decided on 2026-09-27 to leave it so: a commit hook
and stronger wording were both declined, because Test Continuity is what protects a project
from spec drift. Until 18b lands, do not describe that path as enforced. The old idea of
deriving the requirement from blast radius (§ Sizing work from the graph) is the other way to shrink the hole, and it
is not planned.

### Fusing shrinks Story Complete's market

Story Complete is cross-agent: a Python validator, a GitHub Action merge gate, an MCP server any
MCP client can call. Sparkle is Claude Code only. A merge ties the wider-surface asset to one
vendor's plugin format. Layering keeps Story Complete sellable on its own and makes Sparkle the
**reference consumer**.

### The adoption signal

When this was first analysed (2026-08), Sparkle was installed in no project on the analysis
machine, while Story Complete's setup, with far less machinery, carried real daily use in
Marc's Chronium project (his notes then: 18 build sessions and an 8,760-test suite; not
rechecked here). Sparkle has still not run end to end on a real project (Phase 15). Read
through the adoption lens: the universe setup gets used because the cue is unavoidable (a hook
fires on write, the validator blocks the commit) and the reward is immediate. Sparkle's cue is
remembering a slash command, and its reward arrives several steps later. **More machinery did
not produce adoption.** That is the strongest argument against building the biggest version of
this, and for the staged path below.

---

## Staged path

Do not build all the seams at once. Build one, use it on real work, then decide whether the next
is worth it. Each stage is independently useful and independently abandonable.

| Stage | What | Why this order | State |
|---|---|---|---|
| 1 | The spec gate | Small; turns the phase gate from cosmetic to load-bearing | **Built** (18a). Its first real run is Phase 15 |
| 2 | Test Continuity in the gate (§ Test Continuity) | Answers "do the tests cover the spec", which 18a cannot | Open (18b) |
| 3 | Replace curated context loading with the pack compiler | Highest value per hour among the rest; measurable in tokens | Open (Phase 19, Seam 1) |
| 4 | `spec-writer-agent` authors nodes through Story Complete's tools | Largest and most invasive; only worth it once 1 to 3 have proven out | Open (Phase 19, Seam 4; blocked on Phase 22) |
| later | Rule promotion | The novel mechanism, but needs a real evidence corpus first | Open (Phase 19; blocked on Phase 22) |

Phase 19 asks that the seams go one at a time, after the gate has been used on real work.

---

## What real usage and the principles comparison taught

Checked against Marc's Chronium project and against both projects' principles documents
(2026-08). No change to the verdict, but four things sharpened it.

### Throwaway-work risk, checked per phase

- **The taxonomy linter** (`scripts/taxonomy-lint.sh`, shipped) governs a prose task file;
  Story Complete's own taxonomy governs graph nodes. Once Seam 4 turns acceptance criteria into
  nodes there is no `#### AC-…` line left to check, but only for `End-User Feature` tasks. For
  `NFR/Infrastructure` tasks the linter stays permanent, not a stopgap.
- **INVEST and SPIDR criteria on tasks** (ROADMAP.md § Parked, "NFR INVEST criteria"). Sparkle's
  proposed criteria were an independent reinvention of Story Complete's story-level INVEST and
  SPIDR gates. Resolved by routing: for `End-User Feature` tasks, once a task is linked to a
  story, the verifier calls Story Complete's gate instead of Sparkle building a second one;
  `NFR/Infrastructure` tasks get their own task-native criteria, since Story Complete's
  principles disclaim that territory.
- **The glossary** (`scripts/glossary-lint.sh`, shipped). Sparkle's C4 glossary governs terms
  in the software being built; Story Complete states it does not manage code. Not duplicated.

### Human review and the deterministic gate are the same enforcement point

In Chronium, a divergence log records each place the product deliberately differs from the
universe, and a coverage audit refuses to count a rule as covered until a human-approval field
on its row is filled in. The script is not just richer at the moment a human looks: it
guarantees a human looked, by refusing to pass without evidence of the checkpoint. So adding
spec checks to the gate does not push Sparkle toward autonomy. It can require a stop.

### Principles: two overlaps and one live tension

- **Independently arrived at.** Story Complete's principle that a gate resolvable by reading the
  artefacts is a validation pass, not a human gate, and `docs/guiding-principles.md § Checks a script can answer run as a script`
  say the same thing. So do Story Complete's
  injected-structured-context decision and `docs/guiding-principles.md § Tool interfaces are safe by construction` (anything the harness already knows is
  supplied to the model, never requested from it).
- **A live tension.** Story Complete: the spec is the test, and a process that makes a human
  write a second document from the first has failed. Sparkle splits one unit of work across
  `tasks/<slug>.md`, `design/<slug>-*.md`, `reflection/<slug>-capture.md` (and a reflection)
  and `completed/<slug>-closeout.md`: different purposes (plan, decision, how it went, record),
  not a spec regenerated as a test. Worth raising again when Seam 4 decides whether a task
  file persists as prose for `End-User Feature` work.
- **Gaps with no action attached.** Sparkle's Context Economy lens has no counterpart in
  Story Complete's principles. Sparkle's tool-grant principle is a manual audit check today,
  where Story Complete's determinism boundary is validator-enforced.

### Vocabulary routing: three glossaries, not two

A review of `domain-modeling` proposed that `/sparkle:brainstorm` and `/sparkle:spec` push back
on conflicting terminology the moment it is typed, rather than only linting it afterwards. The
first pass scoped that against Sparkle's C4 glossary alone. That is wrong for half of Sparkle's
work: once Seam 4 lands, `spec-writer-agent` gets nodes validated against Story Complete's
versioned `nsm/meta.domain-vocabulary.yaml`, already more rigorous than Sparkle's generated
glossary. A second live-challenge authority would compete with the boundary in § Verdict: layer, don't merge. **Route by task
type:** `End-User Feature` tasks are challenged against Story Complete's vocabulary through the
Seam 4 tool call; `NFR/Infrastructure` tasks, which Story Complete disclaims, use Sparkle's C4
glossary, the only place a Sparkle-native challenge is warranted. Phase 19 also carries the
open question of whether a C4 `bounded context` and a Story Complete `arc.` name the same
partition.

---

## Test Continuity

### Naming

Story Complete renamed "Marionette" to **Continuity** (2026-07-18), with three arms: Test,
Architecture and Experience. Sparkle prose should use the current name.

### Seam 2 should consume the Ledger, not build a parallel check

The first draft of § The gate becomes meaningful proposed a Sparkle-written "citation audit": tests cite rule IDs, and the
gate checks every rule was cited. Story Complete already owns that question as **Test
Continuity**, "does the test suite cover what the spec declares?". It plans what must be tested
per scene, takes a manifest of the tests that exist (extracted from the test runner, never
self-reported), checks one against the other, and records the results as `eval_result` nodes
that go stale honestly: a spec edit flips a claim to "conformance unknown", never silently
green. That is already a better "has this universe been examined enough" signal than a
hand-rolled audit. Per § Verdict: layer, don't merge, **18b consumes it rather than rebuilding it**: the idea was not
wrong, it was redundant.

Constraints for 18b (the tools exist on Story Complete's side; what is open is Sparkle's use):

- Four steps (plan, extract, manifest, check), so Sparkle wraps them in one Tier 0 script
  beside `spec-gate.sh`.
- The extractor reads pytest, so any other stack needs a runner adapter.
- Consume it in its report-only mode first, which blocks nothing, until it has had a first real
  run.
- Fold its warn-only rules into PASS, as 18a does, until Phase 77 builds a WARN state.
- Cover `/sparkle:task`'s no-spec path (§ The small-change path).

### The boundary Continuity does not move: Layer 4 stays Sparkle's

Story Complete deliberately does not judge whether a covering test *meaningfully* exercises its
outcome. In its own words, it says whether the spec is covered, not whether the covering work is
any good, and its report states that the semantic layer was not run. That is the adversarial
verifier's job (the adversarial check: mutation testing and edge-case tests that must prove they catch a
break). Once 18b lands: Test Continuity answers "is there a test for this scene", and
`agents/build-adversarial-verifier-agent.md` answers "is that test any good". Two systems, two
questions, no overlap.

### A related idea, tabled: the quiz is not a coverage check

The `story-complete-quiz` skill spot-checks a *human's* mental model against ten sampled nodes.
It cannot double as the scene-coverage test:

- Pointed at a live system instead of a human, the same predict-then-grade shape becomes
  Continuity's own runtime layer, or an `e2e-runner-agent` run driven by a scene's expected
  outcomes. That is not a new mechanism.
- Kept pointed at a human, it measures whether a person's understanding matches the spec, which
  is orthogonal to whether an implementation does. Its one new, cheap signal is cumulative
  history of which nodes a human has been quizzed on, a human-comprehension coverage metric.

Keep it two metrics if either is ever built. Phase 19 already carries moving the skill into
Sparkle, once 18a has had real use.

---

## Answering the question directly

**Would unification create a superior system?** Yes, a layered one: the thing that generates the
work becomes the same system that judges it, with a deterministic checker in between.

**Would merging?** No. It buys the same gains at the cost of a violated determinism boundary, a
contested ontology, a narrower market for the better asset and a much larger unadopted surface,
when the evidence says surface area was never what was missing.

**The honest risk:** the failure mode was never that the design is wrong. It is building all of
it before any of it has been used. The gate is built; the next job is to use it (Phase 15).

---

## Decision maps: Phase 81

Phase 81 plans a map of open decisions for large, multi-session work, derived from the Wayfinder
skill in [mattpocock/skills](https://github.com/mattpocock/skills/blob/main/skills/engineering/wayfinder/SKILL.md).
It was tabled in this document on 2026-09-17 and scheduled on 2026-09-21; the roadmap entry
holds its design.

### What the idea is

A map holds a destination, standing notes, a one-line record of each closed decision and a list
of fog too unclear to ticket. Each ticket is a *decision*, never a deliverable ("plan, don't
do"), with a type and a `blocked_by` link to other tickets. A **frontier** of open, unblocked
tickets is computed by a script.

### Where it meets this document's boundary

- **Where "code" starts.** A ticket for an `End-User Feature` task can resolve by authoring and
  validating a node, and that is "plan, don't do" holding: a node is a declared fact about the
  spec, the status a prose acceptance criterion has today. A node passing `nsm-validate` is
  spec; code is whatever Continuity later confirms satisfies it.
- **Two graphs, two owners.** Tickets are how work moves, so their blocking links are Sparkle's.
  Nodes are what the spec declares, and their lifecycle (stub, draft, active, ratified,
  verified) and typed edges belong to Story Complete. Where they meet, Sparkle calls and does
  not copy: a ticket may be blocked on "node X is ratified", answered by querying the universe.
  The first version of Phase 81 needs no universe at all.

### What today's Sparkle changes

- **Scout's graph already is a frontier for tasks.** It has `blocked_by` links, and
  `scripts/scout-ready.sh` lists what is ready; design and research tasks already exist in it.
  Phase 81's first item is to decide whether a decision map is a new file type or Scout's graph
  with decision-shaped tasks, before any schema is written.
- **§ The adoption signal still binds.** The map must surface where people already look (`/sparkle:go`) and
  name the next decision and the command to run.
- **The pilot** was planned on Chronium, whose open work (per Marc's notes in 2026-09) spreads
  across several roadmap files and a 300-line index that exists to say what colliding
  identifiers mean. Chronium's local checkout still has no `.sparkle/` directory (checked
  2026-11-10), so the pilot needs `/sparkle:ignite` there or a map format that lives in its own
  `roadmap/` folder. Phase 81 carries that open question. The first real run of Sparkle itself
  has since moved to Story Complete (Phase 15).
