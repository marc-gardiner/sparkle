# Sparkle × Story Complete — Integration Design

**Status**: Verdict reached 2026-08-05, cross-checked against real Chronium usage 2026-08-08,
extended with vocabulary-routing detail 2026-08-23 (see § 6), corrected against Story Complete's
own Continuity mechanism 2026-09-16 (see § 7 — Marc flagged this as high priority given the
clarified impact). A Wayfinder-derived decision-map capability, first tabled 2026-09-17 and put on
the roadmap 2026-09-21 as Phase 81 (see § 9). Seam 2 and Seams 1/4 are `ROADMAP.md` Phases 18 and
19 — not yet built.
**Date**: 2026-08-05, amended 2026-08-08, 2026-08-23, 2026-09-16, 2026-09-17, and 2026-09-21
**Roadmap**: `ROADMAP.md` Phases 18, 19 (Story Complete seams), 81 (decision maps)
**Promoted from**: `.untracked/unification-analysis-2026-08-05.md` and
`.untracked/unification-followup-2026-08-08.md` — both gitignored, local-only files that
`ROADMAP.md` Phase 18 cited as "full reasoning" for one of its largest architectural decisions.
That reasoning was invisible to anyone without Marc's own filesystem, including a fresh Claude
Code session. This document is the fix: the same analysis, promoted somewhere every future
contributor and every future session can actually read it.

**Decision driver**: this is not a question of whether Story Complete is worth building — it
already carries 18 build sessions and an 8,760-test suite in production use (Chronium). The
question this document answers is narrower and harder to get wrong: *how* the two systems relate,
because two of the four ways to answer that question quietly destroy the thing that makes each
one worth having.

---

## 1. The question

**Would putting Story Complete's truth layer inside Sparkle's process layer create a superior
system?**

Sparkle runs a disciplined build loop — plan, phase, TDD, review, commit — against a target that
is prose. Its own phase gate checks *tests pass, build succeeds, lint is clean*. It has never
checked *did we build what was specified*, because nothing enforceable exists to check it against.

Story Complete is the missing half: a typed graph with a validator that can answer exactly that
question — is this precondition satisfiable, does this scene contradict that one, is this story
reachable at all — for a *product spec*, not for code. But today the loop between them is closed
by hand: Marc runs Story Complete's validator, then builds against what it validated, from a
runbook, himself.

Each system genuinely negates the other's central weakness. That part of the thesis holds. The
question is what "unify" should mean.

```mermaid
flowchart LR
    subgraph SPEC["Story Complete — the truth layer"]
        U["universe/<br/>typed graph"]
        V["validator<br/>4 passes"]
        U --> V
    end

    subgraph WORK["Sparkle — the work layer"]
        P["pack compiler<br/>-> ~15K tokens"]
        B["TDD build<br/>RED -> GREEN"]
        G["phase gate"]
        P --> B --> G
    end

    U -->|"traversal supplies context"| P
    B -->|"tests cite rule IDs"| G
    G -->|"validate + citation audit"| V
    V -->|"reflection promotes<br/>a lesson to a rule node"| U
```

*The "citation audit" edge above is this document's first-pass framing (2026-08-05), written before
this project knew Story Complete already ships a purpose-built mechanism for exactly this check.
See § 7 — the gate should consume Story Complete's Test Continuity Ledger, not a Sparkle-authored
substitute.*

The loop is the point. Close it, and the phase gate gains a fourth question it can actually
answer: not just *does it work*, but *is it the thing that was specified*.

---

## 2. Verdict: layer, don't merge

"Unify" has two very different meanings, and they lead to opposite outcomes.

| | What it means | Outcome |
|---|---|---|
| **Merge** | One repo, one product, one ontology. Universe node types replace Sparkle's memory files. | Collapses two working ontologies into one contested one, couples release cycles, and makes Story Complete Claude-Code-only. |
| **Layer** | Two products. Sparkle *requires* a universe and refuses to build a linked task without one. The seam is a contract, not a fusion. | Same closed loop, none of the collapse. Story Complete stays cross-agent and separately sellable. |

**Recommendation: layer.** A seam to layer across already exists — `tools/mcp_server.py` in the
Story Complete repo exposes validation and serialization over stdio to any MCP client. Sparkle
does not need to merge codebases to depend on the universe; it needs to call it. This is why
Phase 19's Seam 4 item states the boundary as *"a library of interfaces it calls, not a schema it
internalizes"* — that sentence is this verdict, restated as an implementation constraint.

**On naming:** name the relationship, not a new thing. The value is legible when it reads as "the
build harness that runs on Story Complete" — engine and harness, two names, one seam — not a
fresh unrelated brand that hides the one claim that is actually differentiated.

---

## 3. What layering genuinely buys

Ranked by how much each one changes, not by how good it sounds. Mapped to the current phase that
carries it.

### 3.1 The phase gate becomes meaningful — Phase 18, Seam 2

This is the biggest single gain, worth more than the other four combined. `build-verifier-agent`
(Step 7) today returns a verdict on test/build/lint only. Adding `nsm validate` and the citation
audit *(see § 7 — read as "Test Continuity's Ledger" throughout this section; the check this
document originally proposed hand-rolling is a check Story Complete already builds and owns)* as
hard exit criteria makes the gate block on **spec conformance** — an unsatisfiable precondition, a
contradicted outcome, an orphaned scene, a scene the Ledger marks unimplemented or
conformance-unknown. A phase can no longer pass by producing green tests for the wrong feature.
**Seam 2 is the one to build if only one thing gets built** — small, and the difference between a
harness that *describes* discipline and one that *enforces* it.

### 3.2 Learned lessons can be promoted into enforceable rules — Phase 19, "Later — rule promotion"

Sparkle's `agent-rules/_learned/` is persuasion: a prompt an agent reads and (hopefully) follows.
Layered, there is a promotion path — a `_learned/` entry with sufficient evidence becomes a
`rule.` node with `applies_to` edges, and from that point the validator catches its violation
instead of the prompt asking nicely. A soft convention hardens into an invariant on evidence. This
is the most defensible **novel** claim in the combined system, and it only exists because both
halves are present — nothing else in either project produces it alone. It is also the item most
carefully gated: blocked on Phase 22 fixing `evidence_count`'s self-report problem, and — per
§ 6 below — further filtered by an ADR-style test before a rule earns enforcement at all.

### 3.3 Complexity routing stops being a guess — Phase 19, Seam 3

Sparkle asks or infers an L1–4 rating to pick a workflow — a judgment call about work not yet
done. With a graph, blast radius is **derived**: how many nodes does this change touch, how many
rules govern them, does it cross an arc boundary. Level becomes a computed property of the
traversal, not an opinion — and it closes what would otherwise be an enforcement hole (§ 4.4).

### 3.4 Progressive context loading stops being heuristic — Phase 19, Seam 1

Sparkle's context loading is a curated list per command, hand-maintained. The pack compiler
*derives* the same thing from the spec's own edges. One is maintained; the other cannot drift,
because it is computed from the structure it describes. **Supersedes Phase 11's conditional-
loading audit** rather than sitting beside it — measure there as a baseline, replace here.

### 3.5 The spec-writer agent gains a schema instead of a word list — Phase 19, Seam 4

Sparkle's `spec-writer-agent` enforces a closed set of acceptance-criteria prefixes and halts with
a `TAXONOMY_GAP` block when it can't map an intent onto the allow-list — the right instinct, but
the mechanism is *asking a model to check a markdown list*. Story Complete does the same job with
`meta.schema.yaml` and a validator that does not need to be persuaded. Layered, the spec writer
authors typed nodes and the validator rejects malformed ones; `TAXONOMY_GAP` stays useful, it just
becomes a schema failure rather than a self-report.

---

## 4. Where the seams tear

Ranked by severity. The first is the one that decides merge vs. layer by itself.

### 4.1 The determinism boundary — structural, decides the verdict

Story Complete's Foundational Rule #1 (`nsm/meta.reasoning-modules.yaml`): *"Reasoning modules are
the only components permitted to call Claude. Everything outside this registry is deterministic.
If a new Claude call is proposed outside a registered module, it must either be registered here or
declined."* Registered modules carry an input contract, an output contract, a versioned prompt, an
eval reference, and a deterministic fallback — a handful of them exist.

Sparkle is ~40 agents making unbounded Claude calls, with no output contracts beyond prose Return
Contract sections, no `prompt_version`, no evals. Merging forces a choice: **register all 40**
(a very large project, and arguably a good one, but not a side effect of unification — it *is*
the unification), or **carve an exemption** ("workflow agents are outside the boundary"), which
guts the rule the same way a green gate that only covers part of its own scope list guts itself.

**Layering dissolves this.** Sparkle as a *consumer* of Story Complete means the boundary still
means exactly what it says inside Story Complete, and Sparkle's agents are clients — the same
status Claude Code itself already has. No exemption, no 40-module registration project.

### 4.2 Two ontologies that overlap about 70%

| Sparkle | Story Complete | Fit |
|---|---|---|
| feature (roadmap) | `story.` / `arc.` | close |
| task | — | no clean counterpart |
| phase | — | none; phases are workflow, not world-state |
| acceptance criterion | `scene.` (Setup = fixture, Expected Outcomes = assertions) | close, different shape |
| `standards.md` | `rule.` | good fit |
| `technology.md` | **forbidden in nodes** | direct conflict |
| creative doc | — | no counterpart |

Keep both without a boundary and you have two names for one thing — the same second-source-of-
truth drift both projects have already been bitten by once. Collapse them and you're rewriting
one of two large, working systems. **Layering lets the boundary be honest: the universe holds
what must be true; Sparkle holds how work moves.** A phase is a workflow artifact and never
becomes a node. A task file points at the nodes it implements. Two vocabularies, one direction of
reference, no merge — this is the exact sentence `ROADMAP.md` Phase 18 states as a boundary to
write down before any of Seam 2 starts.

### 4.3 Technology-agnosticism cuts against a build harness

Story Complete forbids concrete technology in any node. Sparkle's build layer is technology all
the way down — test runners, lint commands, framework patterns. Resolvable, but has to be stated:
**universe = what, project config = how.** Test commands, runners, and framework specifics stay
in project config; Story Complete forbids putting them in a rule node, and that line has to be
explicit before someone tries anyway.

### 4.4 The Level-1 fast path dies, or enforcement gets a hole

Sparkle's promise on a typo fix is task → build → ship, fast. Under a naive reading of
unification, does a typo fix require an authored, validated node first? Yes taxes the most common
work in the system, and gets bypassed. No means enforcement has an exemption sized exactly like
"small changes" — precisely where drift enters. **The answer is neither: derive the requirement
from blast radius** (§ 3.3). A change touching zero rule nodes needs no authoring; one touching a
governed object does. The exemption becomes computed, not declared — the only kind that doesn't
rot.

### 4.5 Fusing shrinks Story Complete's market

Story Complete today is cross-agent: a Python validator, a GitHub Action merge gate, an MCP server
any MCP client can call, multiple universes, a self-model. Sparkle is Claude Code only. Merging
inherits the narrower constraint — binding the asset with the wider surface and the more
differentiated claim to one vendor's plugin format. Layering keeps Story Complete sellable on its
own and makes Sparkle the **reference consumer**, a better demonstration than a merge would be.

### 4.6 The adoption signal already on record

At the time of the original analysis, Sparkle (~32,000 lines, dozens of agents) was installed in
nothing — no project on the analysis machine had a memory-bank directory. The Story Complete
setup, with far less machinery, was already carrying 18 build sessions and an 8,760-test suite in
Chronium. Read through the adoption lens: the universe setup gets used because the cue is
unavoidable (a hook fires on write, the validator blocks the commit) and the reward is immediate
(the pack is cheaper than reading the tree). Sparkle's cue is remembering to type a slash command,
and its reward arrives several steps later. **More machinery did not produce adoption** — the
strongest argument against building the biggest possible version of this, and the strongest
argument for the staged path below.

---

## 5. Staged path

Do not build all four seams at once. Build one, use it on real work, and only then decide the
next is worth it — each stage independently useful and independently abandonable.

| Stage | What | Why this order | Current phase |
|---|---|---|---|
| 1 | Replace Sparkle's curated context loading with the pack compiler | Highest value per hour; proves the seam; measurable immediately in token cost | Phase 19, Seam 1 |
| 2 | Add `nsm validate` + the Test Continuity Ledger (§ 7) to `build-verifier-agent`'s exit criteria | Turns the phase gate from cosmetic to load-bearing — the whole thesis in one change | Phase 18, Seam 2 |
| 3 | Derive complexity level from graph blast radius; make the authoring requirement computed | Removes a guess and closes the Level-1 exemption hole in one move | Phase 19, Seam 3 |
| 4 | Point `spec-writer-agent` at `meta.schema.yaml`; author nodes instead of prose ACs | Largest and most invasive — only worth it once 1–3 have proven out | Phase 19, Seam 4 |
| later | Rule promotion: a `_learned/` entry with sufficient evidence becomes a `rule.` node | The novel mechanism, but needs a real evidence corpus first, which stages 1–3 produce | Phase 19, "Later — rule promotion" |

**Seam 2 is the one to reach for if only one thing gets built.** It is small, and it is the
difference between a harness that describes discipline and one that enforces it. Seam 4's
authoring half stays blocked on Phase 22 (self-reported evidence must not feed a validator) even
once its turn in the queue arrives.

---

## 6. What the 2026-08-08 cross-check against real usage changed

*Follow-up to the 2026-08-05 verdict, checked against 18 build sessions of actual Chronium usage
rather than reasoned from the design alone. No update to the core verdict — layer, don't merge
still holds — but four things sharpened it, and one status note updates them against the current
roadmap.*

### 6.1 Throwaway-work risk, assessed per phase

Building against a spec that Seam 4 might later change the shape of risks wasted work on any
phase whose object Seam 4 could delete or duplicate. Checked three at the time:

- **The taxonomy linter (now Phase 8, shipped).** `context/taxonomy-linter.md` governs a prose
  markdown task file; Story Complete's `nsm/meta.story-taxonomy.yaml` governs typed graph nodes —
  zero vocabulary overlap, genuinely different problems. But real risk existed anyway: once Seam 4
  lands and ACs become nodes, there's no `#### AC-ENTRY-1:` line left for a script to regex
  against. **Resolved, not just noted** — Phase 19's Seam 4 item is explicitly scoped to
  `End-User Feature` tasks only, so `NFR/Infrastructure` tasks never become graph nodes and
  `taxonomy-linter.md`'s prose-AC rules remain the *permanent* enforcement mechanism for that
  slice, not a stopgap waiting on Seam 4. `ROADMAP.md`'s own text records this correction in
  place.
- **INVEST/SPIDR criteria (now § Blocked — NFR INVEST criteria).** The highest-confidence
  throwaway-risk finding: Sparkle's proposed six-letter INVEST criteria on **task** nodes turned
  out to be an independent reinvention of Story Complete's already-shipped `meta.invest-gate.yaml`
  and `meta.spidr-gate.yaml`, running the same six letters and the same P/I/D/R decomposition on
  **story** nodes — including matching language ("a story that takes three sprints to deliver is
  not a story — it is an epic" against Sparkle's own near-identical framing) arrived at
  independently. **Resolved by routing, not by dropping the finding**: for `End-User Feature`
  tasks, `build-verifier-agent` calls Story Complete's already-active gate once a task is linked
  to a story, rather than Sparkle building a second implementation; `NFR/Infrastructure` tasks get
  their own task-native criteria, since Story Complete's principles disclaim that territory
  entirely. `ROADMAP.md` § Blocked records this split explicitly.
- **The glossary (now Phases 16/35, one shipped).** Sparkle's C4 glossary governs source-code
  identifiers and doc terminology in the software being built; Story Complete's own principles
  state plainly it "does not manage code." **Confirmed not duplicated** — safe to build as
  planned. One irony worth keeping on record: Story Complete ships its own
  `canonical-glossary.yaml` per universe, referenced by no validator and no lint script anywhere
  in `nsm/` or `tools/` — the exact "generated, not enforced" shape Sparkle's own Phase 16
  problem statement diagnosed, just sitting unflagged on the other side of the seam.

### 6.2 Human-in-the-loop and the deterministic gate are not merely compatible — Chronium fuses them

**Hypothesis tested:** a deterministic spec-conformance gate is orthogonal to (or reinforces)
human-in-the-loop review — it enriches what a human sees at a checkpoint rather than requiring
autonomy.

**What Chronium's actual usage shows is a stronger claim.** `docs/divergence-log.md` there is
real and heavily used — ~20 dated, evidenced rows, each following universe-says-X →
proposed-divergence → source → Marc-approved (or explicitly deferred/rejected) — and
`tools/audit-coverage.mjs` **requires every divergence row to carry a filled-in "Marc approved"
entry before a rule counts as covered.** The deterministic mechanism and the human checkpoint are
the same enforcement point: the script doesn't just check spec conformance, it mechanically
blocks a rule from counting as covered until the human-approval field is non-empty. The gate isn't
just richer at the moment a human looks — it's the thing that guarantees a human looked at all, by
refusing to pass without evidence of the checkpoint.

**Directly actionable for Phase 18's Seam 2:** adding `nsm validate` and the Test Continuity Ledger
(§ 7) as a hard exit criterion does not push Sparkle toward autonomy. Chronium's own use of the
same validator family is existing proof the same mechanism can be built to *require* a stop, not
skip one.

### 6.3 Principles comparison — concrete overlaps and one live tension

Checked `docs/guiding-principles.md` against Story Complete's `docs/PRINCIPLES.md` for concrete
overlap, not thematic hand-waving:

- **Near-identical, independently arrived at.** Story Complete's Human Experience Principle #2
  ("a gate that can be resolved by reading the artefacts is not a human gate — it is a validation
  pass") and Sparkle's Lens 2 §4 ("if two competent reviewers would always agree on the answer, it
  is not judgment — it is a check that should fail closed as code") state the same claim, in the
  same shape, from two documents that have never read each other.
- **Same constraint on what reaches the model.** Story Complete's Foundational Decision #4 (Pass 4
  "runs with injected structured context... so the reasoning task is constrained rather than
  open-ended") and Sparkle's Lens 2 §3 ("anything the harness already knows or can compute
  deterministically is supplied to the model, never requested from it") point the same direction.
- **A live tension, not a contradiction, worth Marc's eyes.** Story Complete's Foundational
  Decision #1: *"The spec is the test. There is no second document... any process that requires a
  human to generate a second document from the first has already failed."* Sparkle's own memory
  structure deliberately splits one unit of work across `tasks/<slug>.md`, `creative/<slug>-*.md`,
  `reflection/<slug>-reflection.md`, and `archive/<slug>-*.md` — four documents, each a genuinely
  different purpose (plan / design / retrospective / record), not a spec regenerated as a second
  test document. Not the literal pattern PRINCIPLES.md warns against, but the one place the two
  documents' philosophies pull in visibly different directions. Worth surfacing again once Phase
  19's Seam 4 decides whether task files persist as prose documents at all for `End-User Feature`
  work, since that is exactly the question this tension bears on.
- **Gaps recorded without action attached**: Sparkle's Lens 1 (Context Economy) has no counterpart
  in Story Complete's principles at all; Sparkle's tool-grant principle (Lens 2 §2) is a manual
  audit check today where Story Complete's determinism boundary is a working, validator-enforced
  invariant — same principle, different life stage, on opposite sides of the seam.

### 6.4 Vocabulary routing, added 2026-08-23 — three glossaries, not two

A later review (against [mattpocock/skills'
`domain-modeling`](https://github.com/mattpocock/skills/blob/main/skills/engineering/domain-modeling/SKILL.md))
proposed a live-glossary-challenge behavior for `/sparkle:brainstorm` and `/sparkle:plan` — push
back on conflicting terminology the moment the user types it, rather than only linting it after
the fact. The first pass scoped that behavior against Sparkle's own C4 glossary alone. That's
wrong given everything in § 4.2 and § 6.3 above: once Seam 4 lands, `spec-writer-agent` calls
Story Complete's MCP tools for `End-User Feature` tasks and gets back nodes validated against
Story Complete's own `nsm/meta.domain-vocabulary.yaml` — a versioned glossary with
`definition`/`usage`/`do_not_confuse_with`/`review_trigger` fields per term, already more rigorous
than either mattpocock's `CONTEXT.md` convention or Sparkle's own generated C4 glossary. Building
a second live-challenge authority against Sparkle's glossary in isolation would have competed with
§ 2's "library of interfaces it calls, not a schema it internalizes" boundary on the exact seam
this whole document exists to protect.

**Resolution, recorded on `ROADMAP.md` Phase 19:** route the challenge behavior by task type. For
`End-User Feature` tasks, it fires against Story Complete's domain-vocabulary via the same Seam 4
tool call `spec-writer-agent` already makes. For `NFR/Infrastructure` tasks — which Story
Complete's own principles disclaim entirely, the same split § 4.2 and § 6.1 already draw — Sparkle's
C4 glossary stays sole authority, and that is the only place a Sparkle-native live-challenge
discipline is warranted at all. This is also the mechanism, not a separate reconciliation pass,
that would settle the open question below in real time.

**Also relocated to Phase 19 from a C4-design audit**: whether a C4 `bounded context` and a Story
Complete `arc.` boundary name the same partition or two different ones. Unresolved until Seam 4
exists to check it against — tracked on Phase 19's own checklist now, not as a Phase 30
deliverable.

**And filtering rule promotion (§ 3.2).** Once Phase 22 fixes `evidence_count`'s self-report
problem, a further filter applies before a `_learned/` entry earns validator enforcement: the same
three-part test mattpocock's `domain-modeling` uses for when something earns an ADR — hard to
reverse, surprising without context, and the result of a real trade-off with genuine alternatives.
All three, not any one. A rule that's easy to revert, unsurprising, or had no real alternative it
was weighed against doesn't earn enforcement even with sufficient evidence; it stays a suggestion,
not a validator-enforced invariant.

---

## 7. What the Continuity discovery changed (2026-09-16)

*Prompted by a scene-coverage question in an unrelated Sparkle session — "how will Sparkle know a
universe has been sufficiently examined?" Checked against the Story Complete repo directly, not
memory. Marc flagged this as high priority given the clarified impact: it corrects the shape of
Seam 2, not just a detail of it.*

### 7.1 Naming: Marionette is retired

Story Complete permanently renamed "Marionette" to **Continuity** on 2026-07-18 (that repo's
`docs/decisions/0007-continuity-not-marionette.md` — `BR-M1…BR-M7` → `BR-CT1…BR-CT7`; a sibling
checkout, not part of this repo, hence no link). Three arms: **Test Continuity**, **Architecture
Continuity**, **Experience Continuity**. Any Sparkle prose written against "Marionette" (none
currently exists in this repo outside this note) predates the rename and should use the current
name.

### 7.2 Test Continuity already answers this document's open question

§ 3.1 and § 5 Stage 2 proposed a Sparkle-authored "citation audit" — tests cite rule IDs, the gate
checks every rule got cited — as the mechanism for spec-conformance coverage. That was written
2026-08-05, **after** Continuity already existed (2026-07-18) in the Story Complete repo, and
undersells what's actually there. Story Complete already owns exactly this question under the name
**Test Continuity** — "Does the test suite cover what the spec declares?" — and it is not a
proposal: it's Priority 7 in that repo's own roadmap, in progress (currently blocked on a
bug-hunt fix, `docs/ROADMAP.md` item #9 there), not vaporware.

It ships in three parts, in the order a user meets them:

1. **Extrapolate** — a deterministic export of what must be tested/observed per scene.
2. **Ledger** — is the universe implemented at all, per scene, with *honest degradation*: a spec
   edit flips a claim to "conformance unknown," never silently stays green.
3. **Roadmap view** — how a new capability fits the graph incrementally (`--diff`, node lifecycle:
   stub → draft → active → ratified → verified).

The Ledger **is** the project-level "has this universe been sufficiently examined" indicator —
already more thought-through than a hand-rolled citation audit, because it degrades honestly
instead of going silently green on drift. Per this document's own § 2 verdict and Phase 19 Seam
4's already-stated principle ("a library of interfaces it calls, not a schema it internalizes"),
**Seam 2 should consume the Continuity Ledger, not build a parallel mechanism.** Reinventing it
in Sparkle repeats the exact mistake Seam 4 already declined to make for authoring — Sparkle has
no business owning narrative-conformance logic it can call instead.

**Action for `ROADMAP.md` Phase 18, Seam 2:** reframe "add `nsm validate` + citation audit to
`build-verifier-agent`'s exit criteria" as "add `nsm validate` + the Continuity Ledger." The
citation-audit idea isn't wrong, it's redundant — Test Continuity is a more complete version of
the same check, already being built on the other side of the seam.

### 7.3 The boundary this doesn't change: Layer 4 stays Sparkle's

Story Complete has a permanent, deliberate limit here: Layer 4 — does a covering test *meaningfully*
exercise its outcome, or assert emptily — is "deferred indefinitely" (decided 2026-07-21), `BR-CT7`
stays `GAP` on purpose, and the stated reasoning is verbatim: *"Story Complete says whether the
spec is covered, not whether the covering work is any good."* `continuity_check.py` reports
`semantic_layer: not-run` so the absence is stated, never inferred.

That is exactly Sparkle's mutation-testing / adversarial-verification work (Phase 61, absorbing
Phase 25's mutation check). Nothing here changes that scope — this just supplies the actual quote
for why the seam sits where § 2 already put it. Once Seam 2 lands, the natural end state is: Test
Continuity answers "is there a test for this scene," `build-adversarial-verifier-agent` answers "is
that test any good" — two systems, two questions, no overlap.

### 7.4 A related idea, tabled: the quiz mechanism is not a coverage check

A separate question in the same session asked whether `story-complete-quiz` (a Claude-Code-side
skill, spot-checking a human's mental model against sampled universe nodes) could double as the
test suite for scene coverage. It can't, cleanly — it measures a different thing, and collapsing it
into "the tests" would blur two signals that are more useful kept apart:

- Pointed at a **live system** instead of a human, the same predict-then-grade shape collapses
  into Test Continuity's own Layer 3 (or an `e2e-walker-agent` run driven by `scene.expected_
  outcomes` instead of a hand-written journey doc) — not a new mechanism, just Continuity or
  Sparkle's existing E2E walking wearing the quiz's clothes.
- Kept pointed at a **human**, the quiz measures whether a *person's* understanding matches the
  spec — orthogonal to whether an *implementation* does. Its one genuinely new, cheap signal:
  cumulative sampled-node history (which nodes has a human ever been quizzed on) as a
  human-comprehension coverage metric, distinct from Test Continuity's implementation-conformance
  one. Worth keeping as two separate metrics if either is ever built, not merging them.

This is a design note, not a roadmap item — no action taken here beyond recording it so it isn't
re-derived. `story-complete-quiz` itself is tracked separately for eventual migration into Sparkle
once Seam 2+ exists (private memory, not yet in `ROADMAP.md`).

---

## 8. Answering the question directly

**Would unification create a superior system?** Yes — a layered one. The combined loop does
something neither half does alone: it makes the thing that generates the work the same system
that judges it, with a deterministic checker in between.

**Would merging create a superior system?** No. It buys the same five gains (§ 3) at the cost of a
violated determinism boundary, a contested ontology, a narrowed market for the better asset, and a
much larger unadopted surface — when the evidence already on record says surface area was never
what was missing.

**The honest risk, unchanged since 2026-08-05:** the failure mode here was never that the design
is wrong. It is building the whole thing before any of it has been used. Seams 1 and 2 together
are small, and they will tell Sparkle more than the rest of this document.

---

## 9. Decision maps for Level 4 work — planned as Phase 81 (2026-09-21)

*First recorded 2026-09-17 as a tabled idea, prompted by a review of [mattpocock/skills'
`wayfinder`
skill](https://github.com/mattpocock/skills/blob/main/skills/engineering/wayfinder/SKILL.md) in an
unrelated session. Moved onto `ROADMAP.md` as **Phase 81** on 2026-09-21; § 9.3 says why it stopped
being tabled.*

### 9.1 What the idea is

Wayfinder charts large, multi-session efforts as a shared map of **decision tickets**. The map
holds a destination, standing notes, a one-line record of each closed decision, and a list of fog:
things too unclear to ticket yet. Each ticket carries one of four type labels
(research/prototype/grilling/task). A **frontier** of open, unblocked tickets is computed from the
tracker's own native dependency links, and a default rule — "Plan, don't do" — says a ticket
resolves a *decision*, never produces a deliverable (an effort can override it in the map's
Notes). The map is an index, not a store: tickets hold the detail. Things are referred to by name,
never by bare number.

### 9.2 Where it meets this document's boundary

**Where "code" starts, once nodes are authored (relates to § 4.2, § 4.3).** Wayfinder's default of
not writing production code inside a map reads, at first glance, like it would forbid Seam 4's
node-authoring — a `spec-writer-agent` writing typed nodes looks like "doing," not "deciding."
It isn't, under this document's own split: **universe = what, Sparkle = how work moves.** A node
is a declared fact about the spec — the same status a prose acceptance criterion has in
`/sparkle:plan` today — not an implementation. The boundary stays where § 7.2–7.3 already put it: a
node passing `nsm validate` is spec; code is whatever the Continuity Ledger later confirms
*satisfies* that node at runtime. So a Wayfinder-shaped ticket for an `End-User Feature` task could
legitimately resolve by authoring and validating a node — that is "plan, don't do" holding, not an
exception to it.

**Two graphs, two owners (relates to § 2, § 3.3, § 7.2).** Decision tickets and Story Complete
nodes are different things, and each stays with its own owner. Tickets are *how work moves* — which
open decision can be resolved next — so their blocking links belong to Sparkle; the universe has no
notion of a decision nobody has made yet. Nodes are *what the spec declares*: their lifecycle
(stub → draft → active → ratified → verified) and typed edges (a scene's `preconditions` and
`world_change`, an arc's `stories`) belong to Story Complete. Where the two meet, Sparkle calls and
does not copy: a ticket may be blocked on "node X is ratified," answered by querying the universe.
That is § 2's "a library of interfaces it calls, not a schema it internalizes" and § 7.2's "Sparkle
has no business owning narrative-conformance logic it can call instead." It is also a second
instance of § 3.3's move — a graph query replaces a guess; there it was blast radius, here it is
the frontier. Phase 81's first version does not need the universe at all: every blocker can be
another ticket. The universe link is added once Seams 1–2 exist.

### 9.3 Why it is no longer tabled

The 2026-09-17 version tabled this because Sparkle has no map or ticket concept and because
whether it ever needs one looked downstream of Seams 1–2 being used. That treated Level 4 work as
hypothetical. It is not. Level 4 is a defined level in Sparkle's routing (architectural, multi-phase
changes), and Chronium — the project this integration exists for — is already working at that
scale:

- 764 commits, with open work spread across `roadmap/concern-intake.md`,
  `architecture-initiatives.md`, `operational-readiness.md` ("each awaiting schedule, rejection or
  resolution") and `rulings.md`.
- `WORK_INDEX.md`, 300 lines, exists only to say what colliding identifiers mean. In its own
  words, `C2` alone "means four different things," and every kickoff document restarts its open
  questions at `K-1`.
- Nothing there answers "which open decision can I resolve now?" `/sparkle:brainstorm`,
  `/sparkle:research`, `/sparkle:design` and `/sparkle:plan` each resolve one question well. None
  holds the graph of open ones.

§ 4.6's warning still stands and becomes a design constraint: more machinery did not produce
adoption; an unavoidable cue and an immediate reward did. So Phase 81 must surface the map where
people already look (`/sparkle:go`, and the project-status view of Phase 80) and pay off at once by
naming the next open decision and the command to run. It starts on Chronium, where the pain exists
now, rather than shipping as a general feature first. One catch: Chronium does not use Sparkle's
memory yet (no `.sparkle/` directory, checked 2026-09-21), so the pilot needs either
`/sparkle:ignite` there or a map format that lives in Chronium's own `roadmap/` folder. Phase 81
carries that as an open question.
