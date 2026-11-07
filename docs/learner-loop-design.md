# The Learner Loop — a second learning track, for the human

> **Note (Phase 97, v11.0.0):** `learn.rules-extract` below is a plain step name in
> `/sparkle:ship` now, not a node on a workflow graph (the graph was removed).

> **Note (17.0.0):** `/sparkle:ship` is now `/sparkle:close`; the plan is still open under `ROADMAP.md` Phases 71 and 72.

> **Note (19.26.0):** `/sparkle:reflect`'s Dimension 2, a row of § 9.1's table, was removed: nothing read it.

**Status**: Design only. Nothing below is built. §§ 1-8 (the Learner Loop proper) are promoted
from an external source — see Promoted from, below; § 9 (the Dreaming Pass) is a sketch, not a
committed design, and needs a spike before it's more than that (§ 9.5).
**Date**: 2026-09-11
**Roadmap**: `ROADMAP.md` Phase 71 (the Learner Loop), Phase 72 (the Dreaming Pass)
**Promoted from**: §§ 1-8 — `chronium/.untracked/plans/learning/sparkle-learner-loop.md`
(gitignored, local-only, written against Chronium as the validating target project). That document
also carries a personal skill assessment for Marc — a baseline "snowflake" score per arm, with
calibration probes — which is Chronium-specific and appropriately stays out of a tracked repo, per
§ 6's own privacy rule. This document keeps only what belongs to Sparkle: the mechanism, not any
one project's content. § 9 has no external source — it originated in conversation while reviewing
this design, asking whether Sparkle has any existing mechanism to refresh Sparkle's files or search them for
redundant, incomplete, or misleading content ("this would be, like, dreaming?"), and is written up
here for the same reason the rest of this document exists: so the reasoning is checkable later,
not just recalled.

---

## 1. The idea, in one page

Sparkle already learns — but only **for the agent**. When a task finishes, `/sparkle:reflect`
writes down what went right and wrong, and `/sparkle:ship` turns that into rules under
`agent-rules/_learned/` that make the next task go better. Nobody gets that feedback loop for the
**human running Sparkle**.

The Learner Loop adds a second track that runs next to the first, from the same source material:

| | Agent track (exists today) | Learner track (this design) |
|---|---|---|
| Who learns | The coding agents | The human |
| What gets written | Short rules in `.sparkle/agent-rules/_learned/` | A plain-English log entry per task, plus an updated skill map |
| Who reads it | Every future agent, automatically | The human, through whatever study tool they use |
| When it's written | At `/sparkle:ship` | At the same moment, from the same reflection |
| What it's measured against | Whether the rule stops a repeat mistake | Whether a score on the skill map moves, backed by evidence |

Three things make it more than a diary:

1. **A generated bill of materials is the backbone (§ 2).** What the target project is actually
   built from sets the arms of the skill map. Add a package, a new arm appears; remove one, the
   arm retires. What gets studied comes from what got shipped, not from a guess — a hand-written
   skill list drifts from the real stack the same way any hand-maintained spec drifts from the
   thing it describes (`docs/guiding-principles.md`'s own grounding-ratio thesis, applied to a
   human curriculum instead of an agent's context).
2. **The skill map separates judgment from hands.** For each area there are two scores: *Steer*
   (can judge and direct the work) and *Hands* (can do the work directly, without an agent). For
   an engineering leader who used to code daily, the gap is almost always concentrated in the
   second, and the loop is built to close specifically that.
3. **Sparkle owns the mechanism; the target project supplies the content.** Point Sparkle at a
   different project and the same loop teaches that project's stack — nothing project-specific
   belongs in Sparkle's own code or prompts.

**Analogy.** Today Sparkle is a racing team's data engineer: after every race it tunes the car.
The Learner Loop adds a driving coach. Same telemetry, second audience. The coach doesn't tune the
car, and the engineer doesn't coach the driver.

---

## 2. Design principles

1. **Agents never read the learning log.** It's written by Sparkle and read by the human, never
   fed back into an agent's context. This is what keeps it compatible with v2's own decision to
   cut the v1 narrative learning-log files (agent-facing, duplicated git history, cost tokens on
   every run) — this is a *different* file for a *different* reader, so it costs the agent loop
   nothing. The one exception is the small skill-map file itself, which `/sparkle:plan` reads to
   build its learning preview (§ 4).
2. **It's a by-product of the loop, not an extra step.** Every note is drawn from something the
   loop already produces — the plan, a phase result, a mutation that survived, the reflection.
   Sparkle adds no new stage the human waits on.
3. **Scores move only with evidence, and only with the human's confirmation.** Sparkle *proposes*
   score changes; a proposal must cite what actually happened (a commit, a phase result, a
   confirmed *paired*/*drove* mode), and the human ticks it off.
4. **Learning mode is recorded per phase:**
   - *watched* — the agent built it, the human reviewed. Moves *Steer* at most.
   - *paired* — the agent wrote the failing test, the human wrote the code. Can move *Hands*.
   - *drove* — the human built it, the agent reviewed. Moves *Hands*.
5. **Content comes from the target project; the mechanism belongs to Sparkle.** The skill-area
   mapping, the toolchain manifest, and the log folder all live in the target project's own
   (gitignored) space — nothing project-specific is hand-coded into Sparkle itself.

---

## 3. A generated bill of materials is the backbone

### 3.1 Why not a hand-written skill list

A generated manifest of what a project is built from — packages, runtime, database engine, with
exact versions — is usually a security and licensing artifact (an SBOM). Here it does a second
job: it defines what there is to learn.

A hand-written list drifts, because nothing forces it to track the real dependency graph as the
project changes. Sparkle already has the general form of this problem on the agent side — trust
what's generated from source over what's hand-maintained about source — and this is the same
principle applied to a study curriculum: an SBOM generated from the build cannot drift from the
build the way a hand-written charter section can.

**Worked example, from Chronium (the validating project).** Its own architecture charter listed a
library for API documentation that, on inspection, no project in the solution actually referenced
— the real OpenAPI contract was hand-written and checked by a parity test instead. A skill map
built from the charter would have pointed at a tool the project doesn't use; one built from the
generated manifest wouldn't have made that mistake, because the tool was never in the manifest to
begin with.

### 3.2 Two layers, not one

| Layer | What it covers | How it's produced |
|---|---|---|
| **SBOM** (ships in the product) | Every direct and transitive package, with versions; the language runtime; any database/service version the tests run against | Generated from the target project's own package manifest and lockfile, via whatever standard tool that ecosystem has (e.g. CycloneDX for .NET, `npm sbom`/`cyclonedx-npm` for Node) |
| **Toolchain manifest** (used to build, never ships) | The IDE, editors, Claude Code + Sparkle itself, CI, the local hooks — whatever the human actually uses to build with | A short hand-kept file. Small, changes rarely, and is the one part of this that stays hand-maintained on purpose |

The SBOM answers *"what is this project made of?"* The toolchain manifest answers *"what do you
use to make it?"* Both feed the skill map; only the first has any business being a security or
licensing document too.

### 3.3 From components to skill areas

An SBOM has hundreds of entries once transitive dependencies are counted; a skill map needs on the
order of a dozen arms. A small, project-owned mapping file joins the two: each **direct** package
is assigned to one skill area, and transitive packages inherit the area of whichever direct
package pulled them in. Building this mapping for a given project is a one-time, mechanical-ish
pass over its manifest — not something Sparkle needs to infer generically.

### 3.4 The three-way link

```mermaid
flowchart LR
    C["SBOM component"] -->|belongs to| A["skill area"]
    A -->|scored in| M["skill map"]
    M -->|read by| P["/sparkle:plan<br/>learning preview"]
    L["learning-log entry"] -.->|cites both| C
    L -.->|cites| A
```

**Worked example, continued.** In Chronium, a test-only package pulled in a transitive dependency
whose default version had a known flaw, so the project pinned the patched version centrally. That
one pinned line is a small, self-contained lesson: what a transitive dependency is, what central
version pinning buys, why a test-only package still carries security weight, and how you'd find
the next one (a vulnerable-package scan). A learning-log entry for the task that added the pin
would cite the component and the security arm, and would only propose raising *Hands* if the human
ran the scan themselves rather than reading the pin after the fact.

### 3.5 It runs in both directions

The SBOM teaches the skill map. The skill map should also shape decisions about the SBOM:

- **A new dependency is a new thing to learn, and the cost should be visible when it's chosen.**
  When `/sparkle:plan` sees a task adding a dependency, it notes the new arm — or the new
  component on an existing arm — directly in the plan, rather than leaving it to surface only when
  the dependency breaks at 2 a.m.
- **A project's own roadmap can preview arms before they exist.** An approved-but-unbuilt stack
  item (observability, a payments integration, a new identity provider) can appear as a grey
  "future arm" that turns solid the day the SBOM actually gains it — sourced from the target
  project's own roadmap, not something Sparkle infers.

---

## 4. What each Sparkle command adds

| Command | What it captures for the learner | Cost |
|---|---|---|
| `/sparkle:ignite` | **SBOM setup and refresh** (§ 4.0) — generates the SBOM, and on re-run diffs it against the existing skill map. Owns both the one-time bootstrap and the ongoing currency problem, since nothing else in the pipeline is positioned to notice the manifest changed | One optional step on first run (greenfield + brownfield); folded into the existing Sparkle Refresh flow on re-run |
| `/sparkle:plan` | A **learning preview**: which skill arms the task touches, from mapping changed files/packages through the SBOM mapping. Any new dependency (a new arm). One suggested **stretch phase** for *paired* or *drove* mode, picked from the arm with the lowest *Hands* score that the task actually touches | Reads `skill-map.yaml` (small). A few lines in the plan |
| `/sparkle:build` | Per phase: the learning mode, and **teachable moments** pulled from the phase result — a trap the tests hit, a non-obvious API, a decision made in code, each with `file:line`. In *paired* mode the TDD agent stops after RED and waits for the human to write GREEN | A few structured lines per phase result; no extra agent dispatched |
| Adversarial verifier (inside build) | **Survived mutations**, copied as-is — the most direct teaching material the loop produces: *"this line could be wrong and no test would notice; here's why."* | Already produced by Step 8b; nothing new to generate |
| `/sparkle:reflect` | A new **Learner** section: what was learned, the evidence, proposed score changes, a few quiz questions | One section in a document already being written |
| `/sparkle:ship` | Promotion runs in parallel with the existing agent-rules promotion. Learner notes become a new log entry; confirmed score changes update `skill-map.yaml` and redraw the skill-map chart. The entry is checked for stealth/IP issues before it's written, same discipline as any other external-upload content (§ 6) | One file written, one chart redrawn |
| New: `/sparkle:learn` (optional, later) | On request: a briefing on one arm, a quiz built from past entries, or a bundle combining a period's entries for an external study tool | Only runs when asked |

### 4.0 SBOM setup and refresh live in `/sparkle:ignite`

**Decided 2026-09-11** (was an open question in the first draft of this design): initializing and
refreshing the SBOM is not a manual pre-step run once and forgotten — it's `/sparkle:ignite`'s job,
because `/sparkle:ignite` is the only place in the pipeline already built to answer *"has the ground
truth about this project changed since I last looked?"* for `technology.md` and the rest of
Sparkle's files. The SBOM is that same question, machine-readable and per-component, so it rides the
existing first-run/re-run split rather than inventing a second one:

- **First run (greenfield or brownfield), opt-in.** A new optional step alongside the existing
  optional UAT setup (`ignite-flow.md` Step 4.5) and C4 recommendation (Step 4.6): if the human opts
  in, run the target ecosystem's own SBOM tool (§ 3.2) against its manifest/lockfile, write
  `sbom.cdx.json`, prompt for `toolchain.yaml`'s handful of entries, and derive the first
  `skill-map.yaml` from the § 3.3 mapping. Skipped silently if declined — the Learner Loop stays
  fully opt-in, same as UAT.
- **Re-run, automatic when the learner files already exist.** `/sparkle:ignite`'s Sparkle Refresh
  flow (`context/ignite/memory-refresh.md`) already re-derives `technology.md` from the manifest on
  every re-run; SBOM regeneration is one more artifact in that same pass, not a new trigger. The
  refresh regenerates `sbom.cdx.json` and diffs it against `skill-map.yaml`'s component list:
  - **new components on an existing arm** — fold in silently, no confirmation needed (mirrors
    memory-refresh's own low-stakes-update handling).
  - **a component with no arm** — surfaces as a candidate new arm for the human to confirm or
    reassign, same "propose, don't silently assert" discipline that governs score changes (§ 2
    principle 3). This is also where a `future_arm` (§ 3.5) turns solid.
  - **a component that's gone** — the arm it fed is flagged, not deleted; retiring an arm changes
    what the human is being taught to justify and shouldn't happen without them seeing it.

This closes the gap the first draft of this design left open (who re-runs the SBOM, and when):
the manifest can now only drift from the skill map for as long as `/sparkle:ignite` goes unrun,
which is the same staleness window every other Sparkle file already accepts.

### 4.1 A paired-mode phase

Paired mode flips Sparkle's normal TDD phase:

```mermaid
sequenceDiagram
    participant Agent
    participant Human
    Agent->>Agent: writes the failing test (RED)
    Agent-->>Human: hands off
    Human->>Human: writes the code (GREEN)
    Human-->>Agent: hands back
    Agent->>Agent: reviews — standards + mutation check
    Agent->>Log: records mode "paired", evidence = the commit
```

It works because the test is the answer key: the human always knows what "done" means, and the
agent's review catches what they missed without doing the work for them. One phase per task, on
the task's lowest-*Hands* arm, is enough to move the score without materially slowing delivery.

---

## 5. The files

Proposed layout inside a target project, location configurable per project:

```
learning/
├── sbom.cdx.json            # generated — never hand-edited
├── toolchain.yaml           # hand-kept — the tools that build it (§ 3.2)
├── skill-map.yaml           # arms, component→arm mapping, scores, evidence
├── snowflake.png            # redrawn on every confirmed score change
├── log/
│   └── <date>-<task-slug>.md   # one entry per shipped task
└── digest/
    └── <period>.md          # periodic roll-up for an external study tool (§ 6)
```

`skill-map.yaml` (shape):

```yaml
as_of: 2026-09-11
arms:
  <arm-id>:
    name: <display name>
    components: [<package>, <package>]
    steer: <1-5>
    hands: <1-5>
    confidence: H | M | L
    evidence:
      - "<date>: <what happened> (<source>)"
future_arms:
  <arm-id>:
    name: <display name>
    arrives_with: "<roadmap item>"
```

Learning-log entry (template):

```markdown
---
task: <slug> — <task name>
date: YYYY-MM-DD
arms: [<arm-id>, <arm-id>]
components: [<package>@<version>]
mode: watched | paired | drove
---
## What got built (two lines, plain English)
## Concepts you met — each: what it is · where it lives (file:line) · an analogy
## Traps hit — link the project's own lessons/issue log when one applies
## Decisions you made, and the technical reason under each
## What the mutation check found — survived mutants, and what they mean
## Try it yourself — one short exercise
## Quiz — three questions (answers at the bottom)
## Score changes proposed — arm · from → to · evidence · ☐ confirmed
```

---

## 6. Privacy and publication

- **The learning folder is gitignored by default, and its location is configurable per project.**
  It holds a running record of a specific person's skill gaps — personal by nature — so Sparkle's
  default must be a location git never tracks. `.sparkle/.local/` is Sparkle's existing convention
  for exactly this kind of per-install, gitignored, non-truth-source state (see Sparkle Structure
  in `CLAUDE.md`); a target project may instead point it at its own gitignored convention.
- **Whether a target project publishes its own SBOM is a separate decision**, independent of this
  loop, and doesn't block it either way.
- **Anything leaving the machine for an external study tool gets the same stealth/IP check as any
  other external upload**, run once at `/sparkle:ship` time so a periodic digest is clean by
  construction and never needs a separate cleanup pass before it goes out.

---

## 7. Build plan (for later — not started)

Each step is useful on its own, so the work can stop after any of them.

| Step | What | Needs Sparkle changes? |
|---|---|---|
| **0. Baseline, per project** | `/sparkle:ignite` gains the optional SBOM/toolchain/skill-map bootstrap (§ 4.0), and its Sparkle Refresh flow gains the SBOM diff | Yes, small: one optional step (mirrors the existing UAT-setup step) plus one addition to an existing refresh pass |
| **1. Ship-time log entry** | `/sparkle:ship` writes one learner entry from the reflection's new Learner section and redraws the skill-map chart | Yes, small: reflection template plus one ship step |
| **2. Plan-time preview + paired mode** | Learning preview in the plan; the TDD agent can pause after RED for a human GREEN | Yes, medium |
| **3. `/sparkle:learn`** | Briefings, quizzes, the periodic external-study bundle | Yes, new command |
| **4. Measurement** | Track how *Hands* scores move per period against tasks shipped — the loop's own north star: time to a *Hands* score of 3 on a new arm | Yes, small |

---

## 8. Open decisions

1. **Default location for learner files.** `.sparkle/.local/learning/` is the candidate default
   (§ 6); needs confirming against how a `.gitignore`-respecting target project actually wants it
   surfaced.
2. **Paired-mode defaults.** Suggested automatically on the task's lowest-*Hands* arm, or only on
   request per phase?
3. **Who confirms score changes.** Current recommendation: Sparkle proposes in the log entry, the
   human ticks the box.
4. **Digest cadence for an external study tool.** Monthly is the natural default; per-milestone is
   the alternative.
5. **How this interacts with a Story Complete–backed project** (`docs/story-complete-integration-design.md`).
   The universe's `story → rule.<id> → code → test` chain is a stronger evidence trail for a
   learning-log entry than a bare diff is — worth a citation from the entry when a linked project
   has one, not worth building a hard dependency on.

---

## 9. The Dreaming Pass — keeping the rest of Sparkle's files from going stale, redundant, or self-contradictory

A different concern from §§ 1-8, surfaced while reviewing them: the Learner Loop keeps a *human's*
skill map current. Nothing keeps *Sparkle's files themselves* current in the same sense — checked for content
that two files disagree about, content restated in two places that will quietly drift apart, or
content that reads as settled but nothing backs it up anymore. Sleep does this for a working
memory: it doesn't add new experience, it consolidates the old — strengthening what still matters,
discarding what turned out not to, resolving what no longer coheres. Hence the name.

### 9.1 What already exists, and where it stops

| Mechanism | Catches | Stops at |
|---|---|---|
| `/sparkle:ignite` Sparkle Refresh (re-run) | The four canonical files drifting from the **codebase** | Doesn't compare files against **each other** |
| `/sparkle:doctor` C12 (`placeholder-scan.sh`) | Unfilled template placeholders | Anything about content once it's filled in |
| `/sparkle:doctor` C13 | Size/bloat, by byte count | Whether the bulk is redundant or legitimately large |
| `/sparkle:doctor` C14 | One specific staleness case — `c4-glossary.md`'s hash vs. its source | Nothing else, by design |
| `rules-index.sh` size heuristics | >500 total lines, or >5 rules sharing a glob/topic, trigger an advisory note | It's a line count, not a read of what the rules actually say |
| `/sparkle:reflect` Dimension 2 | "Any redundant or confusing content?" — asked once, about that task's loaded context | Not a standing or periodic sweep |
| `/sparkle:ship`'s `learn.rules-extract` | **Genuinely does this** — see § 9.2 | Scoped to `agent-rules/_learned/` only |

### 9.2 The one place this already works, and why

`commands/ship.md`'s `learn.rules-extract` step is real consolidation, already built: it merges
rules with >50% topic/glob overlap, expires bullets nobody has reinforced in 90 days (now with a
`high-stakes` exemption — a lesson from a real incident doesn't stop mattering because nobody hit
that exact path again), prunes files that grow past 15 bullets, and promotes rules with enough
evidence. It works for three structural reasons that don't hold anywhere else in Memory:

1. **One writer.** "`/sparkle:ship` is the only command that mutates `_learned/`" (`commands/ship.md`
   § `learn.rules-extract`) — there's exactly one place to put the safety discipline.
2. **A bounded, structured corpus.** Rule files carry `topics`/`globs` frontmatter, so "overlap"
   is a computable set intersection, not a judgment call.
3. **Retirement, never deletion, by default.** A merged-away rule gets `superseded_by` set, not
   removed — the git-history trail survives even when the working content doesn't.

### 9.3 Why the same trick doesn't trivially generalize

- **The four canonical files are free prose**, not structured bullets with topics/globs.
  "Redundant" and "contradictory" aren't a set intersection here — they need an actual read, by
  something that can hold two files in mind at once and judge whether they agree.
- **No single writer.** `/sparkle:ignite`, `/sparkle:plan`, `/sparkle:design`,
  `build-documentation-agent`, `/sparkle:reflect`, `/sparkle:c4`, and a human directly all write
  into Sparkle's files. There's no equivalent to "`/sparkle:ship` is the only command that mutates
  `_learned/`" to anchor the safety discipline to one place.
- **Redundancy crosses files, not just within one.** A testing convention can live correctly in
  `standards.md` and also get restated, slightly differently, in a task plan — the two only ever
  meet if something reads them together.

### 9.4 A route that reuses machinery that already exists, rather than inventing a new one

Fold detection into `/sparkle:ignite`'s Sparkle Refresh, on the **same cadence** as the SBOM refresh
just designed in § 4.0 (re-run, 7-day/explicit/major-change trigger) — one clock for "how fresh is
Sparkle," not two. Shape it like the existing refresh agents (`context/ignite/memory-refresh.md`
R1-R3), but comparing Sparkle's files against *themselves* instead of against the codebase:

- **A new refresh agent (R4: Cross-File Consistency)** reads `product.md`, `standards.md`,
  `architecture.md`, and `technology.md` **together**, not one at a time, and reports candidate
  redundancies (near-identical claims in two files), candidate contradictions (incompatible
  claims), and claims that read as settled but that nothing in the codebase or task history still
  supports.
- **Report-only, exactly like every other check in this design.** Findings render as a numbered
  list the human accepts or declines — the same shape `learn.rules-extract` already uses for
  merges and score changes elsewhere in this document use for skill-map changes. Nothing is
  auto-edited.
- **The `high-stakes` exemption carries over.** A claim touching security, data integrity, or an
  irreversible operation gets flagged for review, never proposed for silent removal — the same
  discipline `commands/ship.md` § Expire Stale Bullets now enforces, generalized to prose instead
  of bullets.
- **`agent-rules/_learned/` stays out of scope.** It already has the better-fitted mechanism in
  § 9.2; R4 would duplicate `learn.rules-extract`, not improve on it.

### 9.5 Open questions this needs a spike to answer, before it's more than a sketch

1. **Is a semantic read across free prose reliable enough to trust?** An over-firing detector
   trains the human to ignore the report, the same failure mode that makes a noisy linter worse
   than no linter. Needs testing against a real, mature project before committing to the
   mechanism — not assumed from the design alone.
2. **Cost.** § 4.0's SBOM diff is cheap and mechanical; a four-file cross-read on every Sparkle
   Refresh is neither. Worth gating behind a longer interval than 7 days, or making on-demand only?
3. **Scope creep risk.** Does this stay at the four canonical files, or extend to `tasks/`,
   `creative/`, `research/` — much larger, much noisier, and not all still live?
4. **Where do declined or pending proposals live between runs?** Without a record, a proposal the
   human hasn't gotten to yet is either silently re-asked every refresh or silently dropped —
   both are wrong.

**Before any of the above**: a manual spike — run one read-across pass, by hand, on a real,
mature project, and check whether it surfaces anything genuinely true and non-obvious. Same
posture `docs/level4-fog-of-war-design.md` takes: confirm the problem is real before designing
the fix, not after.
