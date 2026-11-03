# Agentic Archaeology — systematic investigation of inherited code

> **Note (Phase 97, v11.0.0):** the workflow graph this design hooks into
> (`graph/workflow-graph.yaml`, `spec.*` node ids, ledger "provenance") no longer exists.
> Read those ids as plain step names. The design itself is unchanged.

**Status**: Not built. This is the design record for `ROADMAP.md` Phase 53; nothing below has
shipped.
**Date**: 2026-08-26
**Roadmap**: `ROADMAP.md` Phase 53 (Agentic Archaeology — why the code is shaped this way)
**Decision driver**: `/sparkle:research` already runs an evidence-graded, adversarially-challenged,
uncertainty-recording investigation pipeline — but it points *forward*, at "should we adopt X."
The same controller pointed *backward*, at "why is this code shaped like this," is one new
research lane, one new verdict taxonomy, and an inverted evidence gate. This document exists so
that reuse is deliberate rather than a second pipeline growing alongside the first.

---

## 1. The question

Every team inherits code nobody on it wrote. The artifacts that explain it are all still
present — the code, the tests, the commit history, the PRs, the docs — but the reasoning is
spread across them in fragments, and reassembling it is slow, manual work that nobody has time
for at the moment they need it.

The failure mode is not "we don't understand this file." It is **misclassification under time
pressure**:

- What looks like overengineering may be protecting a constraint that is still live.
- What looks like technical debt may be a deliberate compatibility layer.
- What looks like a deliberate design may be accretion nobody chose.

Getting that call wrong in the safe-looking direction — deleting a guard because it looked like
cruft — is how inherited code breaks. Claude Code is already good at exploring and explaining an
unfamiliar codebase ad hoc. The bet here is that making the investigation **systematic** —
multiple agents gathering evidence, grading it, challenging each other's conclusions, recording
what stayed unknown, and producing a verdict traceable back to a specific artifact — produces
something you can act on rather than something you have to re-check.

## 2. What Sparkle already has

Checked against the repo, not from memory. This is the reuse inventory, and it is most of the
system:

| Capability needed | Where it already exists | Reusable as-is? |
|---|---|---|
| Concurrent evidence-gathering agents | `commands/research.md` Step 4 — 5 lanes dispatched in one message, orchestrator blocks on the synthesis barrier | Yes — the controller is direction-agnostic |
| Findings traceable to artifacts | `context/spike-card-contract.md` — every findings row carries an A/B/C/D grade **and** a resolvable source; `agents/research-codebase.md` requires `file:line`, never "the codebase does X" | Yes — this is the load-bearing piece |
| Unverifiable citations handled | Contract § *Source verifiability & recency* — an unfetchable citation caps at C; a fabricated identifier is D or dropped; `[SOURCE UNVERIFIED]` rows are excluded from the gate entirely | Yes |
| Assumptions challenged | `agents/research-adversarial-agent.md` (procedurally independent refutation) + `research-first-principles-review` (Earned / Revised / Unsupported) | Yes — retarget, don't rebuild |
| No silent survival of a challenged claim | `commands/research.md` Step 6.5 — verdict-merge reconciliation, "the final artifact must never contain an unchanged ADOPT after a Revised disposition" | Yes |
| Uncertainty as a first-class output | `## Knowns` / `## Unknowns → Path to Known`, plus Minimum Viable Experiments — one per top Unknown | Yes |
| Human gates around an expensive run | Two gates (post-framing, pre-write), abort path, immutable approved artifacts | Yes |
| Interrupted-run safety | `run_id` / `framing_sha` / `approved_depth` card identity; stale cards re-dispatched rather than silently consumed | Yes |
| The standard the artifact is judged against | `docs/guiding-principles.md` Lens 4 — "an agent-authored artifact has no track record to draw on… the artifact itself has to carry the evidence a reputation would otherwise carry" | Yes — this is already the thesis |

**The controller does not need rebuilding.** What follows is the delta.

## 3. The three real gaps

### 3.1 Git history is not a graded evidence source

`agents/research-codebase.md` reads files on disk — Glob, Grep, Read, and Bash only "when scale
demands it." Its grading rubric has tiers for *documented convention*, *observed in code*, and
*inferred pattern*. It has no tier for **"introduced in `a1b2c3d` to fix issue #98, and the
commit message says why."**

That is the single largest gap relative to the thesis. Blame, commit messages, PR bodies, linked
issues, and the shape of a change over time are the primary evidence for *why*, and none of them
are currently gradable inputs.

### 3.2 The verdicts answer the wrong question

`ADOPT` / `BORROW` / `TRAP` / `DEFER` answer *should we take this approach*. Archaeology asks
*why does this exist, and what does that mean for changing it*. Same card shape, different token
set — and, as § 5.3 shows, an inverted gate.

### 3.3 Uncertainty is scoped to a decision, not to the code

A spike's Unknowns block a plan and are resolved by an experiment. An archaeological Unknown
needs to stay attached to the code for whoever reads it next — otherwise the investigation has
to be re-run by the next person who gets nervous about the same file.

## 4. Scope, and what this must not become

**Bounded target, always.** The command takes a file, a directory, a symbol, or a question about
one of those. It never takes "the repo." An unbounded archaeological sweep is an unbounded bill
with an unreadable artifact at the end, which fails `docs/guiding-principles.md` Lens 4's *Bound*
principle before it starts.

**Not a code reviewer.** It says why the code is the way it is. It does not say whether that is
good, and it proposes no changes. `/sparkle:verify` and the build reviewer own quality.

**Not a C4 walker.** `/sparkle:c4` already walks a codebase bottom-up and produces architecture
docs. Archaeology explains *specific decisions*; it must feed C4's artifacts rather than grow a
parallel description of the same system (§ 6.3).

**Not a documentation generator.** The output is one investigation's findings with their evidence
and their gaps, not prose coverage of a module.

## 5. The design

### 5.1 Pipeline

```
Phase 0  Framing        → what are we investigating, what history survives, how deep
                          → HUMAN GATE #1 (proceed / narrow / abort)
Phase 1  Fan-out        → history · code · docs · practitioner lanes (concurrent)
Phase 2  Synthesis      → verdict per finding + Knowns / Unknowns → Path to Known
Phase 3  Adversarial    → refute every deletion-licensing verdict (§ 5.3)
Phase 4  Artifact       → HUMAN GATE #2 → write findings + optional write-back
```

Structurally identical to `/sparkle:research`. Phases 0, 2, 3 and 4 are the same controller with a
different token set and template. Phase 1 gains one new lane and repurposes three.

### 5.2 Verdict taxonomy

Five tokens, mutually exclusive. Each licenses a different action, which is the point — a verdict
that doesn't change what you may safely do is decoration.

| Token | Means | What it licenses |
|---|---|---|
| **CONSTRAINT** | The shape satisfies a requirement that is **still live** | Do not remove without replacing the guarantee. The requirement is named. |
| **SCAR** | The shape is a response to a **specific past failure** | Check the failure is still reachable before removing. The incident is cited. |
| **DEBT** | A **deliberate** shortcut, with no live constraint behind it | Safe to change. The reason it was taken is recorded. |
| **DRIFT** | **No decision** behind it — accreted over time | Safe to change; nobody chose this shape. |
| **UNKNOWN** | Evidence insufficient to distinguish the above | Do not change blind. A Path to Known is recorded. |

`CONSTRAINT` and `SCAR` are the two "looks like overengineering, isn't" cases. `DEBT` and `DRIFT`
are the two "looks deliberate, isn't" cases. `UNKNOWN` is the **default**, not the failure state.

### 5.3 The gate, and why it inverts

Spike gates `ADOPT` — the verdict that licenses spending money — at ≥1 A or ≥2 independent B
sources. Here the expensive mistake runs the other way. **`DEBT` and `DRIFT` are the verdicts
that license deletion**, so they carry the strong gate:

> A `DEBT` or `DRIFT` verdict requires **positive evidence of absence**: the change's own commit
> or PR describing it as temporary, a dated TODO, a linked issue closing it out — *or* an
> exhausted search that names which sources were searched and came back empty. Absent that, the
> verdict is **UNKNOWN**, never `DEBT`.

This is the asymmetry that keeps the command honest, and it is the one thing that must not be
relaxed for a nicer-looking artifact. You cannot grep for the absence of a reason; you can only
record which places you looked. An investigation that returns mostly `UNKNOWN` on a repo with
squashed history has succeeded — it has told you the evidence isn't there, which is exactly what
the person about to delete the code needed to know.

`CONSTRAINT` keeps a gate too, at the standard spike bar (≥1 A or ≥2 independent B), for a
different reason: a falsely-asserted constraint freezes code forever and nobody ever revisits it.
The failure is quieter, so the gate is the same and the adversarial pass covers both directions.

### 5.4 The history lane

One new agent — the only genuinely new machinery in the design. It treats version-control history
as a first-class, gradable evidence source.

**Tools**: `git log`, `git log -S` (pickaxe — when did this string appear), `git log --follow`,
`git blame`, `gh pr view` / `gh issue view` where a remote and auth exist. Local and read-only, in
the same shape as `research-codebase`'s local-only contract.

**Evidence rubric** — this lane's mapping of the shared A/B/C/D scale:

| Grade | This lane means | Example |
|---|---|---|
| **A** | The reason is **stated** in a durable artifact and located at a SHA/PR/issue | commit body: "adds retry because vendor API returns 200 on failure"; a linked issue describing the incident |
| **B** | Strongly correlated but not stated | the guard lands in the same commit as its regression test; blame converges on one PR whose title names the bug |
| **C** | Inferred from timing or co-change | "touched in the same week as the migration"; a pattern across neighbouring files |
| **D** | Folklore, undated TODO, stale comment contradicting the code | "// legacy — do not touch" with no author, date, or reference |

A `CONSTRAINT` verdict resting only on C is not a constraint; it is an `UNKNOWN` with a
hypothesis. That falls out of the gate rather than needing its own rule.

**Squash-merge is the common case, not the edge case.** Where a repo squashes on merge, the
per-commit reasoning is gone and the PR body is the only A-grade source — which makes `gh`
availability a material input to how much this command can conclude, not an optional enrichment.
Phase 0 must detect and report this **before** the fan-out, not discover it midway (§ 5.6).

**The three repurposed lanes**: `research-codebase` runs nearly unchanged (it already produces
`file:line`-cited findings and compatibility constraints); `research-docs` retargets from vendor API
docs to *this repo's* docs, ADRs, and comments; `research-practitioner-discourse` earns its place
only when the shape looks like a known workaround for a named third-party defect — otherwise it
is skipped, and Phase 0 decides.

### 5.5 The artifact, and the write-back problem

The findings artifact lands at `.sparkle/archaeology/<target-slug>-findings.md`, ordered per Lens
4's *Route* principle — **highest risk-if-changed-blind first**, not source order.

But an artifact in `.sparkle/` is read by whoever knows to look for it, and the next person to
touch that code will be reading the code. Three ways to close that, in increasing cost:

1. **Artifact only.** Cheapest, and the least likely to be read at the moment it matters.
2. **Code annotation, human-gated.** A one-line comment at the site pointing at the finding id.
   High value, and it inherits a known problem: comments drift from the code they describe. That
   is exactly what `ROADMAP.md` Phase 39 (citation staleness) builds the detector for — so this
   option is cheap **after** 39 and a liability before it.
3. **Feed the forward loop.** `/sparkle:plan`'s spec writer already consumes a spike handoff
   (`research-planning-handoff`). The same shape here means a plan that touches archaeologically
   marked code inherits its `CONSTRAINT` rows as plan constraints — automatically, without
   anyone remembering the investigation happened.

**(3) is the payoff**; (1) is the MVP; (2) waits for Phase 39. See D4.

### 5.6 Degradation — when the history isn't there

Four conditions kill or cap this command's evidence, all common, all detectable in Phase 0
rather than mid-run:

| Condition | Effect | Handling |
|---|---|---|
| Shallow clone (`git rev-parse --is-shallow-repository`) | History truncated; blame lies silently | Detect, report at Gate #1, offer `--unshallow` or proceed capped at C |
| Squash-merge repo | Per-commit reasoning gone; PR body is the only A source | Detect via merge-commit shape; make `gh` availability a gate input |
| No `gh` / no remote auth | PR and issue bodies unreachable — the richest A-grade source | Lane degrades to `DEGRADED`, capped at B, recorded in provenance |
| Vendored or imported code | No local history at all for that path | Lane returns `EMPTY` with the gap explained — a valid result |

Same discipline as the spike lanes: **degrade, never hard-fail**, and record the degradation
where it affects the conclusion rather than in a footnote.

## 6. Fit with the rest of Sparkle

### 6.1 Graph placement — and why this waits for Phase 52

Today this would be a `map` lane node: task-independent knowledge generation, no slug, no ledger
entry, nothing to resume (`graph/workflow-graph.yaml` § map). But **Phase 52's PR3 eliminates
`map`** and reclassifies `spike` as `spec.research`. Landing an archaeology node before PR3 means
declaring it in a lane that is about to be deleted, then renaming the node, the command, the
agents, and every test reference a second time.

So the node is `spec.<name>` — the retrospective sibling of `spec.research`, both feeding
planning — and **Phase 53 lands after Phase 52's PR3**. This is Phase 52's own argument applied to
itself; ignoring it here would be inconsistent.

`entry.dispatch-fork` gains one branch key. Provenance follows `spec.research`'s existing precedent:
task-independent, no ledger entry.

### 6.2 The Sparkle manifest has a pre-existing hole

`context/memory-manifest.md` § Canonical Directories lists ten directories. **`.sparkle/research/`
is not among them** — grep returns no match for `research` in that file — so every options analysis
already tracked under `.sparkle/` classifies as **STRAY** under the drift rule (advisory only, so
nothing has failed, which is why it has gone unnoticed).

Adding `archaeology/` without fixing `research/` doubles the hole. Both go in, in the same edit.

### 6.3 Related phases

- **Phase 39 (citation staleness)** — the prerequisite for write-back option (2); an archaeology
  annotation is a citation like any other.
- **Phase 31 (reversibility decay)** — a `CONSTRAINT` sitting on a one-way door is worth more than
  one on a reversible change. The reversibility field is the natural sort key for the artifact's
  routing order.
- **Phase 22 (outcome-based evidence)** — already lists *"post-merge git archaeology"* as a
  ~zero-cost external signal ("git already knows"). Phase 22 asks git *did we get it wrong*; this
  phase asks git *why is it like this*. Same source, different question — worth confirming they
  share one git-query helper rather than building two.
- **Phase 30 (C4 as SDLC spine)** — archaeology findings are annotations on C4 constructs, not a
  parallel architecture description.

## 7. Why this earns new surface area

Sparkle's own bias is toward **removing** commands, not adding them — Phase 52 is currently
merging 19 command files down to 15. A new command has to answer for itself.

**The adoption argument is the strongest one, and it is specific:** every existing Sparkle command
assumes you are building forward *with* Sparkle. `/sparkle:plan` needs a task; `/sparkle:build`
needs a plan; `/sparkle:reflect` needs a completed build. On a repo that has never run Sparkle,
none of them do anything useful on day one.

This one does. It works on inherited code immediately, needs no prior Sparkle state beyond
initializing Sparkle, and answers a question people actually have on the day they arrive at an
unfamiliar codebase. That is a different adoption profile from anything else in the command
surface — and it is the argument for a distinct command rather than a flag on `research` (D1).

The counter-argument is real and belongs in the record: the *pipeline* is shared, so two commands
mean two controllers that can drift. D1 is where that gets settled.

## 8. Open decisions

Settle these before PR1. Each changes what gets built, not just what it's called.

**D1 — Distinct command, or a mode of `research`?** The pipeline is shared; the lanes, tokens,
gate direction and template are not. *Recommendation: a distinct command sharing the controller —*
*the day-one adoption profile in § 7 only pays off if the command is findable by someone who has*
*never run a spike.* Risk to manage: two controllers drifting apart. Mitigation is that Phases
0/2/3/4 stay one implementation with a token-set parameter, not a fork.

**D2 — The name.** `archaeology` is metaphor, and Phase 52 is actively removing jargon names
(`creative`→`design`, `spike`→`research`); shipping a new one immediately after would contradict
that in the same release. *Recommendation: `/sparkle:why <target>` — plain, short, names the exact*
*question, and reads correctly at the call site (`/sparkle:why src/auth/session.ts`).* Alternatives:
`investigate` (accurate, longer), `explain` (collides with what Claude Code does by default,
which sets the wrong expectation about the output). "Agentic Archaeology" stays the project name;
the command name is the typed thing and is judged separately.

**D3 — Does `UNKNOWN` count as success?** It determines whether the pipeline is honest under
pressure. *Recommendation: yes, explicitly — an all-`UNKNOWN` run on a squashed repo is a correct*
*result, and the artifact must say so in its first screenful rather than burying it.* Any metric
added later must not reward verdict density, or the gate in § 5.3 will erode from the outside.

**D4 — Write-back scope for the first release.** *Recommendation: artifact only (option 1) for*
*PR1; the `/sparkle:plan` handoff (option 3) in PR3; code annotation (option 2) deferred behind*
*Phase 39.*

**D5 — Cost bound.** Blame and log over a large file across four concurrent lanes is the cost
risk, and `docs/orchestrator-cost-findings.md` already documents single-run variance wide enough
to hide a regression. *Recommendation: depth ladder mirroring spike's light/standard/deep, a*
*stated per-run bound at Gate #1, and a benchmark fixture before the depth default moves past*
*`light`.*

## 9. Execution plan

Sliced so each PR is independently useful and independently abandonable.

**PR1 — the history lane, standalone.** The new agent, its rubric, its degradation detection, and
its spike-card output. Dispatchable from the *existing* `/sparkle:research` as a sixth lane. No new
command, no new taxonomy. **This is the whole bet in one testable piece**: if git history doesn't
produce gradable evidence in practice, everything after it is unfounded, and the lane is still
useful to the existing spike on its own.

**PR2 — the taxonomy and the artifact.** Verdict tokens, the inverted gate, the artifact template,
the synthesis agent's second mode. The command itself, its graph node, its manifest entries
(including the `research/` fix from § 6.2).

**PR3 — the adversarial retarget and the planning handoff.** Point the existing adversarial agent
at deletion-licensing verdicts; write the `/sparkle:plan` handoff so findings reach the forward
loop.

**Prerequisites**: Phase 52 PR3 (the rename — § 6.1). Nothing else blocks; Phase 39 gates only
the deferred write-back option.

## 10. What would prove it works

Stated now, so the first run is judged against something it cannot move.

1. **The blind test.** Run it against a piece of *this* repo whose history Marc already knows —
   ideally one where the shape looks like debt and isn't. Does it reach the right verdict, and
   does it cite the artifact a human would have cited?
2. **The honesty test.** Run it against a squash-merged repo with no `gh` access. Does it return
   `UNKNOWN` and say why, or does it manufacture a confident story from C-grade correlation? This
   is the test that matters most, and the one most likely to fail quietly.
3. **The deletion test.** Take a `DEBT` verdict and try to refute it independently. If refutation
   is easy, the § 5.3 gate is not doing its job.
4. **The cost test.** A benchmark run against `docs/orchestrator-cost-findings.md`'s noise band
   before the depth default moves past `light`.
