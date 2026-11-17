# Agentic Archaeology — systematic investigation of inherited code

**Status (2026-11-10, checked against Sparkle 19.30.0):** not built. This is the design record
for `ROADMAP.md` Phase 53, which is open. Nothing in this document has shipped. Two things it
once waited on are done: the command restructure (Phase 52) and the removal of the workflow
graph (Phase 97, 11.0.0), so the plan now attaches to Scout and the four stages instead.
Open: PR1 to PR3 (§ Execution plan) and decisions D1 to D5 (§ Open decisions), all for Marc to settle.

**Roadmap**: `ROADMAP.md` Phase 53 (Agentic Archaeology — why the code is shaped this way)

**Decision driver**: `/sparkle:research` already runs an evidence-graded, adversarially
challenged, uncertainty-recording investigation. It points *forward*, at "should we adopt X."
The same controller pointed *backward*, at "why is this code shaped like this," needs one new
research lane, one new verdict set and an inverted evidence gate. This record exists so that
reuse is deliberate, and a second pipeline does not grow beside the first.

---

## The question

Every team inherits code nobody on it wrote. The things that explain it are all still around:
the code, the tests, the commit history, the PRs and the docs. But the reasoning is spread across
them in fragments, and putting it back together is slow work nobody has time for at the moment
they need it.

The failure is not "we don't understand this file." It is **misclassification under time
pressure**:

- What looks like overengineering may be protecting a constraint that is still live.
- What looks like technical debt may be a deliberate compatibility layer.
- What looks like a deliberate design may be accretion nobody chose.

Getting that call wrong in the safe-looking direction, such as deleting a guard because it looked
like cruft, is how inherited code breaks. Claude Code is already good at exploring an unfamiliar
codebase ad hoc. The bet here is that making the investigation **systematic** gives you something
you can act on instead of something you must re-check. Systematic means several agents gather
evidence, each piece is graded, the agents challenge each other's conclusions, what stayed unknown
is recorded, and every verdict points back to a specific artifact.

## What Sparkle already has

Checked against the repo on 2026-11-10. This is most of the system:

| Need | Where it exists | Reusable as is? |
|---|---|---|
| Concurrent evidence-gathering agents | `context/spec/research.md` § Research fan-out: the activated lanes are dispatched in one message and the session waits for all of them | Yes. The controller does not care about direction |
| Findings traceable to an artifact | `context/evidence-brief-contract.md`: every findings row carries an A/B/C/D grade **and** a resolvable source. `agents/research-codebase.md` requires a file location, never "the codebase does X" | Yes. This is the load-bearing piece |
| Unverifiable citations handled | The contract's "Source verifiability & recency" section: an unfetchable citation caps at C, a fabricated one is D or dropped, and `[SOURCE UNVERIFIED]` rows never count toward a gate | Yes |
| Assumptions challenged | `agents/research-adversarial-agent.md` (independent refutation) and `agents/research-first-principles-review.md` | Yes. Retarget, don't rebuild |
| A challenged claim cannot survive silently | `context/spec/research.md` § Verdict-merge reconciliation: the final artifact never contains an unchanged ADOPT after a Revised ruling | Yes |
| Uncertainty as an output | `## Unknowns → Path to Known`, plus one Minimum Viable Experiment per top unknown | Yes |
| Human gates around an expensive run | The framing gate after framing, the write-up gate before the write, an abort path | Yes |
| Safe to interrupt | `run_id`, `framing_sha` and `approved_depth` stamped on each evidence brief; stale briefs are re-run, never reused | Yes |
| A handoff into the build flow | The option-A handoff writes `.sparkle/research/<slug>-*-handoff.md`; `/sparkle:spec <slug>` pastes it into the Spec Writer's prompt (`commands/spec.md`) | Yes. This is the route for write-back option 3 in § The artifact, and the write-back problem |
| The standard the artifact is judged by | `docs/guiding-principles.md § Reviewer Load`: an agent-written artifact has no track record, so the artifact itself has to carry the evidence | Yes. This is already the thesis |
| A place to keep it | `.sparkle/research/` is listed in `context/sparkle-manifest.md` (an earlier version of this plan found it missing; it is there now) | Add `archaeology/` beside it |

**The controller does not need rebuilding.** The rest of this record is the delta.

## The three real gaps

### Git history is not a graded evidence source

`agents/research-codebase.md` reads files on disk (Glob, Grep, Read, and Bash only when scale
demands it). Its grades cover a documented convention, a pattern observed in code, and an inferred
pattern. It has no grade for "introduced in `a1b2c3d` to fix issue #98, and the commit message
says why." Blame, commit messages, PR bodies, linked issues and the shape of a change over time
are the main evidence for *why*, and none of them can be graded today.

### The verdicts answer the wrong question

`ADOPT` / `BORROW` / `TRAP` / `DEFER` answer *should we take this approach*. Archaeology asks
*why does this exist, and what does that mean for changing it*. Same card shape, different tokens,
and (§ The gate, and why it inverts) an inverted gate.

### Uncertainty is tied to a decision, not to the code

A research unknown blocks a plan and is settled by an experiment. An archaeological unknown has
to stay attached to the code for whoever reads it next. Otherwise the next nervous person re-runs
the whole investigation.

## Scope, and what this must not become

- **A bounded target, always.** The command takes a file, a directory, a symbol, or a question
  about one of those. Never "the repo." An unbounded sweep is an unbounded bill and an unreadable
  artifact, which fails the reviewer-load lens's *Bound* principle before it starts.
- **Not a code reviewer.** It says why the code is the way it is. It does not say whether that is
  good, and it proposes no changes. Quality belongs to `/sparkle:verify` and the standards step.
- **Not a C4 walker.** `/sparkle:c4` already maps a codebase bottom-up. Archaeology explains
  *specific decisions* and should feed C4's documents, not describe the same system a second time.
- **Not a documentation generator.** The output is one investigation's findings, with their
  evidence and their gaps.

## The design

### Pipeline

```
Problem framing   what are we investigating, what history survives, how deep
                    -> FRAMING GATE (proceed / narrow / abort)
Fan-out           history, code, docs, practitioner lanes (concurrent)
Synthesis         one verdict per finding, plus Knowns / Unknowns -> Path to Known
Adversarial pass  try to refute every verdict that licenses a deletion (see The gate, and why it inverts)
Gate and write-up -> WRITE-UP GATE -> write the findings (and the optional write-back)
```

This is `/sparkle:research`'s own shape. Problem framing, synthesis, the adversarial pass and the write-up are the same controller with a
different token set and template. The fan-out gains one new lane and repurposes three.

### Verdict set

Five tokens, mutually exclusive. Each licenses a different action. A verdict that does not change
what you may safely do is decoration.

| Token | Means | What it licenses |
|---|---|---|
| **CONSTRAINT** | The shape satisfies a requirement that is **still live** | Do not remove without replacing the guarantee. The requirement is named |
| **SCAR** | The shape answers a **specific past failure** | Check the failure is still reachable before removing. The incident is cited |
| **DEBT** | A **deliberate** shortcut, with no live constraint behind it | Safe to change. The reason it was taken is recorded |
| **DRIFT** | **No decision** behind it; it accreted | Safe to change. Nobody chose this shape |
| **UNKNOWN** | Not enough evidence to tell the above apart | Do not change it blind. A Path to Known is recorded |

`CONSTRAINT` and `SCAR` are the "looks like overengineering, isn't" cases. `DEBT` and `DRIFT` are
the "looks deliberate, isn't" cases. `UNKNOWN` is the **default**, not the failure state.

### The gate, and why it inverts

Research gates `ADOPT`, the verdict that licenses spending effort, at one A-grade source or two
independent B-grade sources (`agents/research-synthesis-agent.md`, "ADOPT evidence gate"). Here the
expensive mistake runs the other way. **`DEBT` and `DRIFT` are the verdicts that license
deletion**, so they carry the strong gate:

> A `DEBT` or `DRIFT` verdict needs **positive evidence of absence**: the change's own commit or
> PR calling it temporary, a dated TODO, or a linked issue closing it out. The other way to get it
> is an exhausted search that names each source searched and found empty. Without that, the
> verdict is **UNKNOWN**, never `DEBT`.

You cannot grep for the absence of a reason. You can only record where you looked. An
investigation that returns mostly `UNKNOWN` on a repo with squashed history has succeeded: it told
you the evidence is not there, which is exactly what the person about to delete the code needed
to know. Do not relax this gate for a nicer-looking artifact.

`CONSTRAINT` keeps the research bar (one A or two independent B), because a falsely asserted
constraint freezes code forever and nobody revisits it. The adversarial pass covers both
directions.

### The history lane

One new agent. It is the only genuinely new machinery, and it treats version-control history as a
first-class, gradable source.

**Tools**: `git log`, `git log -S` (the pickaxe: when did this string appear), `git log --follow`,
`git blame`, and `gh pr view` / `gh issue view` where a remote and sign-in exist. Local and
read-only, in the same shape as `research-codebase`'s local-only contract.

**Grades** (this lane's reading of the shared A/B/C/D scale):

| Grade | This lane means | Example |
|---|---|---|
| **A** | The reason is **stated** in a durable artifact and located at a commit, PR or issue | A commit body saying "adds retry because the vendor API returns 200 on failure"; a linked issue describing the incident |
| **B** | Strongly linked, but not stated | The guard lands in the same commit as its regression test; blame converges on one PR whose title names the bug |
| **C** | Inferred from timing or co-change | "Touched the same week as the migration"; a pattern across neighbouring files |
| **D** | Folklore, an undated TODO, or a stale comment | `// legacy - do not touch` with no author, date or reference |

A `CONSTRAINT` resting only on C is not a constraint; it is an `UNKNOWN` with a hypothesis. That
follows from the gate and needs no rule of its own.

**Squash-merge is the common case.** Where a repo squashes on merge, the per-commit reasoning is
gone and the PR body is the only A-grade source. So `gh` access decides how much this command can
conclude. Problem framing must detect and report that **before** the fan-out.

**The three repurposed lanes.** `research-codebase` runs nearly unchanged. `research-docs`
retargets from vendor API docs to *this repo's* docs, ADRs and comments.
`research-practitioner-discourse` is used only when the shape looks like a workaround for a named
third-party defect; otherwise problem framing skips it.

### The artifact, and the write-back problem

The findings land in `.sparkle/archaeology/<target-slug>-findings.md`, ordered by the reviewer-load lens's *Route*
principle: **highest risk-if-changed-blind first**, not source order.

But a file in `.sparkle/` is read by whoever knows to look, and the next person to touch the code
reads the code. Three ways to close that gap, in rising cost:

1. **Artifact only.** Cheapest, and least likely to be read at the moment it matters.
2. **A code annotation, human-approved.** A one-line comment at the site pointing at the finding.
   High value, but comments drift from the code they describe. An annotation names the finding and
   the function or section it concerns, never a line number, which is the rule
   `scripts/line-cite-check.sh` holds lasting documents to (ROADMAP Phase 82). That rule makes the
   annotation far cheaper than it looked when this plan was written, but the
   drift-detection half is still open: nothing yet checks that an annotation's target still exists
   (open question O1).
3. **Feed the build flow.** The Spec Writer already takes a research handoff. A findings handoff
   in the same shape means a spec that touches archaeologically marked code inherits its
   `CONSTRAINT` rows as constraints, without anyone remembering the investigation happened.

**Option 3 is the payoff**, option 1 is the first release, and option 2 waits on O1. See D4.

### Degradation: when the history is not there

Four conditions cap or kill this command's evidence. All are common, and all can be detected in
problem framing rather than mid-run:

| Condition | Effect | Handling |
|---|---|---|
| Shallow clone (`git rev-parse --is-shallow-repository`) | History is cut short; blame misleads without saying so | Detect, report at the framing gate, offer `--unshallow` or continue capped at C |
| Squash-merge repo | Per-commit reasoning is gone; the PR body is the only A source | Detect from the merge-commit shape; make `gh` access a framing-gate input |
| No `gh`, or no remote sign-in | PR and issue bodies are out of reach, and they are the richest A-grade source | The lane reports `DEGRADED`, capped at B, and says so in the provenance |
| Vendored or imported code | No local history for that path | The lane returns `EMPTY` and explains the gap. That is a valid result |

The research lanes' rule applies: **degrade, never hard-fail**, and record the degradation where it
affects the conclusion, not in a footnote.

## Fit with today's Sparkle

### Where it sits

There is no workflow graph any more (removed in 11.0.0), so there is no node to place and no
fork key to extend. A new command is a file in `commands/` that starts with the shared preflight
(`context/preflight.md`). It writes under `.sparkle/archaeology/`, and it is a sibling of
`/sparkle:research`, not a stage of a task. Adding it means following CLAUDE.md's "Adding
Commands" and "Adding Agents" steps: the command-table rows (checked by
`scripts/command-table-check.sh`), a row in `context/capability-shapes.md` and in the tier table of
`context/model-selection-strategy.md` for the history agent, and the Plugin Structure tree.

### Manifest

`context/sparkle-manifest.md` lists the canonical `.sparkle/` directories, and drift is judged
against it (`/sparkle:doctor`'s `naming-drift` check). `research/` is in it now. Add `archaeology/` in the same edit
that adds the command.

### Related phases

- **Phase 82** (line numbers out of lasting docs) fixed how an annotation may cite code: by name,
  not line.
- **Phase 31** (reversibility decay, dropped from the roadmap 2026-11-10): a `CONSTRAINT` on a one-way door matters more than one on a
  reversible change. The reversibility field is the natural sort key for the artifact's order.
- **Phase 22** (outcome-based evidence): `scripts/outcome-git.sh` is built. It asks git *did this
  closed task get reverted or fixed again soon after it merged*. This phase asks git *why is the
  code like this*. Same source, different question, and the history agent is a model reading git
  with plain commands, so there is little to share today. Whether a common helper would pay for
  itself once both exist is open question O2.
- **Phase 30** (C4 as the spine): archaeology findings annotate C4 constructs; they are not a
  second description of the architecture.

## Why this earns new surface area

Sparkle's bias is to remove commands. It is at 15 now, after Phase 52 merged 19 down. A new
command has to answer for itself.

**The adoption argument is specific.** Every other command assumes you are building forward with
Sparkle. `/sparkle:task` and `/sparkle:brainstorm` start from a request to build or change
something, `/sparkle:build` needs a spec, `/sparkle:reflect` needs finished work. On a repo that
has never run Sparkle, none of them tells you anything on day one. This one would. It works on
inherited code right after `/sparkle:ignite`, and it answers a question people actually have on
the day they arrive at an unfamiliar codebase. That is a different adoption profile from anything
else in the command list, and it is the case for a distinct command over a flag on `research` (D1).

The counter-argument belongs in the record: the *pipeline* is shared, so two commands mean two
controllers that can drift. D1 is where that gets settled.

## Open decisions (for Marc, before PR1)

Each one changes what gets built, not only what it is called.

**D1. A distinct command, or a mode of `research`?** The pipeline is shared. The lanes, tokens,
gate direction and template are not. *Recommendation: a distinct command sharing the controller*,
because the day-one adoption case in § Why this earns new surface area only works if someone who has never run a research
task can find it. The risk is two controllers drifting apart; the answer is that problem framing, synthesis, the adversarial pass
and the write-up stay one implementation with a token-set parameter, not a fork.

**D2. The name.** `archaeology` is a metaphor, and Sparkle has been removing jargon names
(`creative` became `design`, `spike` became `research`, `ship` became `close`). *Recommendation:
`/sparkle:why <target>`*: plain, short, and it reads right at the call site
(`/sparkle:why src/auth/session.ts`). Alternatives: `investigate` (accurate, longer) and
`explain` (collides with what Claude Code does by default, which sets the wrong expectation).
"Agentic Archaeology" stays the project name; the typed command is judged separately.

**D3. Does `UNKNOWN` count as success?** This decides whether the pipeline stays honest under
pressure. *Recommendation: yes, explicitly.* An all-`UNKNOWN` run on a squashed repo is a correct
result, and the artifact must say so in its first screenful. Any metric added later must not
reward verdict count, or the gate in § The gate, and why it inverts will erode from outside.

**D4. Write-back scope for the first release.** *Recommendation: artifact only (option 1) for
PR1; the Spec Writer handoff (option 3) in PR3; code annotation (option 2) deferred until O1 is
settled.*

**D5. Cost bound.** Blame and log over a large file, across four concurrent lanes, is the cost
risk. *Recommendation: a depth ladder like research's light / standard / deep, a stated bound per
run shown at the framing gate, and a run on the `benchmark/` harness (`benchmark/README.md`) before the
default depth moves past `light`.*

**Open questions that are not yet decisions:**

- **O1.** Should a check confirm an annotation's named target still exists, the way
  `scripts/line-cite-check.sh` checks line citations? Without it, option 2 is a liability.
- **O2.** Once both exist, should this lane and `scripts/outcome-git.sh` share one git-query
  helper? ROADMAP Phase 53 lists this as a bullet to confirm.
- **O3.** Should Scout's trace (`agents/scout-agent.md`) read the findings, so a task whose files
  are marked `CONSTRAINT` lists those rows when Scout proposes the split? Today the only route in
  is the Spec Writer handoff, which a no-spec task never reaches.

## Execution plan

Sliced so each PR is useful alone and can be abandoned alone.

**PR1: the history lane, standalone.** The new agent, its grades, its degradation detection and
its evidence brief. It is dispatchable from the *existing* `/sparkle:research` as a sixth lane.
No new command, no new verdict set. **This is the whole bet in one testable piece**: if git
history does not produce gradable evidence in practice, nothing after it is founded, and the lane
still helps the forward research on its own.

**PR2: the verdicts, the gate and the command.** The five tokens, the inverted gate, the artifact
template, the synthesis agent's second mode, the command file, and the manifest entry
(§ Where it sits and § Manifest).

**PR3: the adversarial retarget and the handoff.** Point the existing adversarial agent at the
verdicts that license deletion, and write the Spec Writer handoff so findings reach the build
flow.

**Prerequisites**: none that are still open. Decide D1 to D5 first.

## What would prove it works

Stated now, so the first run is judged against something it cannot move.

1. **The blind test.** Run it on a piece of *this* repo whose history Marc already knows, ideally
   one that looks like debt and is not. Does it reach the right verdict, and cite the artifact a
   human would have cited?
2. **The honesty test.** Run it on a squash-merged repo with no `gh` access. Does it return
   `UNKNOWN` and say why, or does it build a confident story from C-grade correlation? This is the
   test that matters most, and the one most likely to fail quietly.
3. **The deletion test.** Take a `DEBT` verdict and try to refute it independently. If that is
   easy, the gate in § The gate, and why it inverts is not doing its job.
4. **The cost test.** Run the benchmark harness before the default depth moves past `light`.
