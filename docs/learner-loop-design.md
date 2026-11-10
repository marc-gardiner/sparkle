# The Learner Loop — a second learning track, for the human

**Status (2026-11-10, checked against Sparkle 19.30.0):**

- **Built (Phase 71, Step 0, 7.5.2):** the backbone. `/sparkle:ignite` can set up SBOMs, a
  hand-kept toolchain file and a first skill map, all under `.sparkle/.local/learning/`, and its
  refresh pass keeps them current (section 4). Nothing reads the skill map yet.
- **Open (Phase 71, Steps 1 to 4):** the close-time log entry, the learning preview and paired
  mode, `/sparkle:learn`, and measurement (section 7).
- **Open (Phase 72):** the Dreaming Pass (section 9), still a sketch that needs a spike first.
  The spike is still blocked: no project has run Sparkle long enough to hold a real, mature set of
  Sparkle files to read across (ROADMAP Phase 72's own record).

**Roadmap**: `ROADMAP.md` Phase 71 (the Learner Loop) and Phase 72 (the Dreaming Pass)

**Where it came from.** Sections 1 to 8 were promoted from a local, gitignored plan written
against one validating project. That plan also holds a personal skill assessment, which stays out
of a tracked repo (section 6). This record keeps only the mechanism, never one project's content.
Section 9 began as a question while reviewing this design: does Sparkle have any way to check its
own files for redundant, incomplete or misleading content?

---

## 1. The idea, in one page

Sparkle already learns, but only **for the agent**. When a task finishes, `/sparkle:verify` writes
a short capture of how it went, and `/sparkle:close` turns that (and a reflection, if one was
written) into rules under `.sparkle/agent-rules/_learned/` that make the next task go better.
Nobody gets that feedback loop for the **human running Sparkle**.

The Learner Loop is a second track that runs from the same source material:

| | Agent track (built) | Learner track (this design) |
|---|---|---|
| Who learns | The coding agents | The human |
| What gets written | Short rules in `.sparkle/agent-rules/_learned/` | A plain-English log entry per task, plus an updated skill map |
| Who reads it | Every later agent, pasted into its prompt by `scripts/agent-rules-select.sh --inject` | The human, through whatever study tool they use |
| When it is written | `/sparkle:close`, from verify's capture | The same moment, from the same capture |
| Measured by | Whether the rule stops a repeat mistake | Whether a score on the skill map moves, backed by evidence |

Three things make it more than a diary:

1. **A generated bill of materials is the backbone (section 3).** What the project is actually
   built from sets the arms of the skill map. Add a package and an arm appears; remove one and
   the arm is flagged. What gets studied comes from what shipped, not from a guess. A hand-written
   skill list drifts from the real stack, the same way any hand-kept description of a thing
   drifts from the thing (the idea behind `docs/guiding-principles.md`).
2. **The skill map separates judgment from hands.** Each area has two scores: *Steer* (can judge
   and direct the work) and *Hands* (can do the work directly, without an agent). For a leader
   who used to code daily, the gap is nearly always in the second, and the loop is built to
   close it.
3. **Sparkle owns the mechanism; the project supplies the content.** Point Sparkle at another
   project and the same loop teaches that project's stack. Nothing project-specific lives in
   Sparkle's own code or prompts.

**Analogy.** Today Sparkle is a racing team's data engineer: after every race it tunes the car.
The Learner Loop adds a driving coach. Same telemetry, second audience. The coach does not tune
the car, and the engineer does not coach the driver.

---

## 2. Design principles

1. **Agents never read the learning log.** Sparkle writes it and the human reads it. It is never
   fed into an agent's context, so it costs the agent loop nothing. It is also a different file
   for a different reader than the narrative logs Sparkle removed in v2. The one exception is
   the small skill-map file, which the learning preview (section 4) would read.
2. **It is a by-product of the loop, not an extra step.** Every note comes from something the
   loop already produces: a task's graph entry, the Trust Ledger, a survived mutant, the capture.
   Sparkle adds no stage the human waits on.
3. **Scores move only with evidence, and only with the human's confirmation.** Sparkle *proposes*
   a change; the proposal must cite what happened (a commit, a phase result, a confirmed
   *paired* or *drove* mode), and the human ticks it.
4. **The learning mode is recorded per phase:**
   - *watched*: the agent built it, the human reviewed. Moves *Steer* at most.
   - *paired*: the agent wrote the failing test, the human wrote the code. Can move *Hands*.
   - *drove*: the human built it, the agent reviewed. Moves *Hands*.
5. **Content comes from the project; the mechanism belongs to Sparkle.** The skill-area mapping,
   the toolchain file and the log folder live in the project's own gitignored space.

---

## 3. A generated bill of materials is the backbone

### 3.1 Why not a hand-written skill list

A generated list of what a project is built from (packages, runtime, database engine, exact
versions) is usually a security and licensing document, an SBOM. Here it does a second job: it
defines what there is to learn. A list written by hand drifts because nothing forces it to follow
the real dependency graph. An SBOM generated from the build cannot drift from the build.

**Worked example.** On the validating project, the architecture charter named a library for API
documentation that no project in the solution actually referenced; the real OpenAPI contract was
hand-written and checked by a parity test. A skill map built from the charter would have taught a
tool the project does not use. One built from the generated list would not, because the tool was
never in it.

### 3.2 Two layers, not one

| Layer | Covers | Produced by |
|---|---|---|
| **SBOM** (ships in the product) | Every direct and transitive package with versions; the runtime; any database or service version the tests run against | The ecosystem's own CycloneDX tool, run over the project's manifest and lockfile. The tool table is `context/ignite/sbom-init.md`; supported stacks are .NET, TypeScript/JavaScript (Node, Bun, Vue) and Python |
| **Toolchain manifest** (builds the product, never ships) | The editor or IDE, Claude Code and Sparkle, CI, local hooks | A short file kept by hand (`templates/toolchain-template.yaml`). It changes rarely, and it is the one part that stays hand-kept on purpose |

The SBOM answers "what is this project made of?" The toolchain file answers "what do you use to
make it?" Both feed the skill map; only the first has any business being a security or licensing
document too (and it is the same document `scripts/licence-scan.sh` reads for the
licence-compliance quality dimension, so the two share one set of SBOM tools).

### 3.3 From components to skill areas

An SBOM has hundreds of entries once transitive packages count. A skill map needs about a dozen
arms. A small project-owned mapping joins them: each **direct** package belongs to one skill area,
and a transitive package takes the area of the direct package that pulled it in. Making this
mapping is a one-time pass over the manifest, and `/sparkle:ignite` proposes it (section 4).

### 3.4 The three-way link

```mermaid
flowchart LR
    C["SBOM component"] -->|belongs to| A["skill area"]
    A -->|scored in| M["skill map"]
    M -->|read by| P["learning preview<br/>(Spec Writer / Scout)"]
    L["learning-log entry"] -.->|cites both| C
    L -.->|cites| A
```

**Worked example, continued.** A test-only package pulled in a transitive dependency whose default
version had a known flaw, so the project pinned the patched version centrally. That one line is a
small lesson: what a transitive dependency is, what central pinning buys, why a test-only package
still carries security weight, and how to find the next one (a vulnerable-package scan). A log
entry for the task that added the pin would cite the component and the security arm. It would
propose raising *Hands* only if the human ran the scan themselves instead of reading the pin
afterwards.

### 3.5 It runs in both directions

The SBOM teaches the skill map, and the skill map should shape choices about the SBOM:

- **A new dependency is a new thing to learn, and the cost should show when it is chosen.** When
  a task adds a dependency, the plan notes the new arm (or the new component on an existing arm),
  so it does not surface only when the dependency breaks.
- **A project's roadmap can preview arms before they exist.** An approved but unbuilt stack item
  can appear as a grey "future arm" that turns solid the day the SBOM gains it. It is read from
  the project's own roadmap; Sparkle infers nothing.

---

## 4. What is built, and what each command would add

**Open (Steps 1 to 4): what each command would add.** Today's Sparkle has no workflow graph and no `/sparkle:plan` or `/sparkle:ship`. A task is split
by Scout (`context/scout.md`) into a graph of tasks, each keeping or dropping steps, and runs
through `spec` (if kept), `build`, `verify` and `close`. The hooks below attach to that:

| Where | What it would capture for the learner | Cost |
|---|---|---|
| **Scout's graph** (and `/sparkle:spec`, for a task that keeps `spec`) | A **learning preview**: which skill arms the task touches, found by mapping the task's `files` (Scout's graph already lists them) through the skill map. A task that adds a dependency shows a new arm. One suggested **stretch phase** in *paired* or *drove* mode, on the touched arm with the lowest *Hands* score. A no-spec task has no spec, so Scout's entry is the only place it can show | Reads `skill-map.yaml`, which is small. A few lines in the graph or spec |
| `/sparkle:build` Step 3 and `/sparkle:task`'s no-spec path | In *paired* mode, the TDD agent stops after RED and waits for the human to write GREEN (see 4.1). Per phase: the learning mode, and **teachable moments** from the phase result (a trap the tests hit, a non-obvious API, a decision made in code) | A few structured lines per phase; no extra agent |
| The adversarial verifier (Step 8b) | **Survived mutants**, copied as they are into the Trust Ledger: the most direct teaching material the loop produces ("this line could be wrong and no test would notice; here is why") | Already produced; nothing new to generate |
| `/sparkle:verify`'s capture | The capture (`.sparkle/reflection/<slug>-capture.md`) is the one per-task record that always exists. A short **Learner** section there is the natural source for the log entry, since `/sparkle:reflect` is optional | One section in a file already written |
| `/sparkle:close` | Beside its rule extraction, writes the log entry from the capture, applies confirmed score changes to `skill-map.yaml`, and redraws the skill-map chart | One file written, one chart redrawn |
| New: `/sparkle:learn` (optional, later) | On request: a briefing on one arm, a quiz built from past entries, or a bundle of a period's entries for an external study tool | Only when asked |

### 4.0 Built: setup and refresh live in `/sparkle:ignite` (Phase 71 Step 0)

`/sparkle:ignite` is the one place already built to ask "has the ground truth about this project
changed since I last looked?", so SBOM setup and refresh ride its existing first-run and re-run
split:

- **First run, opt-in.** `context/ignite/ignite-flow.md` (§ Optional Learner Loop Setup) loads
  `context/ignite/sbom-init.md`, which asks first and is skipped silently if declined or if no
  package manifest exists. It builds one SBOM per folder of each ecosystem (the folders come from
  `scripts/licence-scan.sh --sources`), interviews the user for the toolchain file, and derives
  the first skill map. Everything lands in `.sparkle/.local/learning/`, which git ignores:
  `sbom/`, `toolchain.yaml`, `skill-map.yaml`, and empty `log/` and `digest/` folders.
- **Re-run, automatic once a skill map exists.** The refresh in `context/ignite/refresh.md`
  (§ Learner Loop — SBOM Refresh) rebuilds the SBOMs and diffs the direct components against the
  skill map:
  - a new component that matches an existing arm is folded in silently;
  - a component that matches no arm is offered to the human as a new arm, or for assignment to an
    existing one (this is also where a `future_arm` turns solid);
  - a component that is gone only flags its arm; retiring an arm changes what the human is
    being taught to justify, so it never happens without them seeing it.

  If any SBOM tool is missing or fails, the refresh leaves the skill map alone rather than diff
  against a partial set.

### 4.1 A paired-mode phase

Paired mode flips the normal TDD phase:

```mermaid
sequenceDiagram
    participant Agent
    participant Human
    Agent->>Agent: writes the failing test (RED)
    Agent-->>Human: hands off
    Human->>Human: writes the code (GREEN)
    Human-->>Agent: hands back
    Agent->>Agent: reviews: standards + mutation check
    Agent->>Log: records mode "paired", evidence = the commit
```

It works because the test is the answer key: the human always knows what "done" means, and the
agent's review catches what they missed without doing the work for them. One phase per task, on
the task's lowest-*Hands* arm, is enough to move the score without slowing delivery much.

**What is different from when this was drawn.** The TDD agent is now one agent that writes RED and
then GREEN in the same warm context ("RED gates GREEN inside the agent"), and the build session
dispatches it once. A pause after RED means the dispatch has to end after RED and a second one
resume, or the session has to stop and wait, with the Trust Ledger and `scripts/commit-guard.sh`
still seeing every step. That is real design work, not a flag (open decision 6).

---

## 5. The files

Inside the project, at `.sparkle/.local/learning/` (written by `/sparkle:ignite` today):

```
.sparkle/.local/learning/
├── sbom/                    # generated, one SBOM per project folder; never hand-edited
├── toolchain.yaml           # hand-kept: the tools that build it (3.2)
├── skill-map.yaml           # arms, component to arm mapping, scores, evidence
├── log/                     # (Step 1) one entry per closed task: <date>-<task-slug>.md
├── digest/                  # (Step 3) periodic roll-up for an external study tool
└── snowflake.png            # (Step 1) redrawn on every confirmed score change
```

`skill-map.yaml` has this shape (the real template is `templates/skill-map-template.yaml`):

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

A log entry (Step 1) would be:

```markdown
---
task: <slug> — <task name>
date: YYYY-MM-DD
arms: [<arm-id>, <arm-id>]
components: [<package>@<version>]
mode: watched | paired | drove
---
## What got built (two lines, plain English)
## Concepts you met: what it is, where it lives (file and function), an analogy
## Traps hit
## Decisions you made, and the technical reason under each
## What the mutation check found: survived mutants, and what they mean
## Try it yourself: one short exercise
## Quiz: three questions (answers at the bottom)
## Score changes proposed: arm, from to, evidence, [ ] confirmed
```

---

## 6. Privacy and publication

- **The learning folder is gitignored, because it records one person's skill gaps.** It sits under
  `.sparkle/.local/`, Sparkle's per-install, gitignored, never-a-source-of-truth space
  (CLAUDE.md, "Sparkle Structure"). A project may point it elsewhere by hand.
- **Whether a project publishes its own SBOM is a separate decision.** It does not block the loop.
- **Anything leaving the machine for an external study tool needs a check first.** The earlier
  version of this design leaned on an existing "stealth/IP" check for external uploads.
  Sparkle has no such check, so there is nothing to reuse (open decision 5).

---

## 7. Build plan (not started past Step 0)

Each step is useful on its own, so the work can stop after any of them.

| Step | What | Sparkle changes |
|---|---|---|
| **0. Baseline** | Done, 7.5.2: the `/sparkle:ignite` setup and refresh in section 4.0 | none left |
| **1. Close-time log entry** | `/sparkle:close` writes one entry from the capture's Learner section and redraws the chart | Small: a capture section, one close step |
| **2. Preview and paired mode** | The learning preview from Scout's graph and the spec; the TDD agent can pause after RED | Medium (see 4.1) |
| **3. `/sparkle:learn`** | Briefings, quizzes, the periodic bundle | A new command. Sparkle is trying to shrink its command list, so this one has to earn it |
| **4. Measurement** | Track how *Hands* scores move per period against tasks closed. North star: time to a *Hands* score of 3 on a new arm | Small |

---

## 8. Open decisions (for Marc)

1. **Default location.** Step 0 built `.sparkle/.local/learning/` (the candidate default). It is
   still unconfirmed against how a real multi-project user wants it.
2. **Paired-mode default.** Suggested automatically on the lowest-*Hands* arm, or only when asked?
3. **Who confirms score changes.** Current recommendation: Sparkle proposes in the log entry and
   the human ticks the box.
4. **Digest cadence** for an external study tool: monthly, or per milestone?
5. **What checks an export?** See section 6. Either build a check, or leave the digest
   local-only.
6. **How does paired mode pause the TDD agent** without breaking the Trust Ledger and the
   commit guard? See 4.1.
7. **Where does the learning preview go for a no-spec task?** In Scout's graph entry (it has
   `files`), or only in `/sparkle:spec` and so only for tasks that keep `spec`?
8. **Story Complete.** A project backed by Story Complete has a `story -> rule -> code -> test`
   chain, which is stronger evidence for a log entry than a bare diff. Worth a citation when the
   project has one; not worth a hard dependency (`docs/story-complete-integration-design.md`).

---

## 9. The Dreaming Pass — keeping Sparkle's other files from going stale, redundant or self-contradictory

A different concern from sections 1 to 8. The Learner Loop keeps a *human's* skill map current.
Nothing keeps *Sparkle's own files* (`product.md`, `standards.md`, `architecture.md`,
`technology.md`) current in the sense of checking them against **each other**: two files that
disagree, a claim stated in two places that will drift apart, or a claim that reads as settled
though nothing backs it any more. Sleep does this for memory: it adds no new experience; it
consolidates the old. Hence the name.

### 9.1 What exists today, and where it stops

| Mechanism | Catches | Stops at |
|---|---|---|
| `/sparkle:ignite` refresh (`context/ignite/refresh.md`, agents R1 to R3) | The four files drifting from the **codebase** | Does not compare the files with **each other** |
| `/sparkle:doctor` C12 (`scripts/placeholder-scan.sh`) | Unfilled template placeholders | Anything about content once filled in |
| `/sparkle:doctor` C13 | Size, by bytes | Whether the bulk is redundant or legitimately large |
| `/sparkle:doctor` C14 | One staleness case: the glossary's hash against its source | Nothing else, by design |
| `scripts/doc-accuracy.sh` (the documentation-accuracy dimension) | Paths, links, anchors and package scripts a project's README, CONTRIBUTING and `docs/` name that no longer resolve | Prose meaning. It reads references, not claims, and not the four Sparkle files |
| `scripts/rules-index.sh` | Heavy rule load (over 300 lines warns, over 500 errors) and more than 5 rules on one token | A line count, not a read of what the rules say |
| `/sparkle:close` rule extraction | **Real consolidation**, see 9.2 | Scoped to `agent-rules/_learned/` |

`/sparkle:reflect` once asked "any redundant or confusing content?" about a task's loaded context.
That question was removed in 19.23.0 because nothing read the answer, so it is no longer a
(weak) standing check.

### 9.2 The one place this already works, and why

`commands/close.md` § Rule extraction merges rules whose topics or globs overlap by more than 50%,
removes bullets nobody has reinforced in 90 days (a `high-stakes` bullet is exempt, since a lesson
from a real incident does not stop mattering because nobody hit that path again), prunes files that
grow past 15 bullets, and raises a rule's priority once its evidence count reaches the threshold.
Since Phase 88 each rule also carries `kind: checkable | judgment`, and `scripts/learned-rules-ratio.sh`
prints the counts in the close-out. The aim there is that `_learned/` shrinks as real checks
replace its rules. It works for three reasons that hold nowhere else:

1. **One writer.** `/sparkle:close` is the only command that mutates `_learned/`.
2. **A small, structured corpus.** Rule files carry `topics` and `globs`, so "overlap" is a set
   intersection, not a judgment.
3. **Retirement, not deletion.** A merged rule gets `superseded_by` set; the file stays, and git
   keeps the trail.

### 9.3 Why the same trick does not carry over

- **The four files are free prose**, not bullets with topics and globs. "Redundant" and
  "contradictory" need a read by something that can hold two files in mind and judge whether they
  agree.
- **There is no single writer.** `/sparkle:ignite`, `/sparkle:spec`, `/sparkle:design`,
  `build-documentation-agent`, `/sparkle:c4` and a human all write into them.
- **Redundancy crosses files.** A testing convention can sit correctly in `standards.md` and be
  restated, slightly differently, in a task file. They only meet if something reads them together.

### 9.4 A route that reuses what exists

Add the check to the refresh, on the same schedule as the SBOM refresh in 4.0, so there is one clock
for "how fresh are Sparkle's files," not two:

- **A new refresh agent (R4, cross-file consistency)** reads the four files **together** and
  reports candidate redundancies (near-identical claims in two files), candidate contradictions
  (claims that cannot both be true), and claims that read as settled with nothing in the code or
  task history to back them.
- **Report-only.** Findings are a numbered list the human accepts or declines. Nothing is
  auto-edited.
- **The `high-stakes` exemption carries over.** A claim touching security, data integrity or an
  irreversible operation is flagged for review, never proposed for silent removal.
- **`agent-rules/_learned/` stays out of scope.** Rule extraction (9.2) already does that better.

### 9.5 Open questions: a spike must answer these first

1. **Is a semantic read across free prose reliable enough to trust?** A detector that fires too
   often teaches the human to ignore it, which is how a noisy linter ends up worse than none. Test
   it against a real, mature project before committing to the mechanism.
2. **Cost.** The SBOM diff is cheap and mechanical. A four-file cross-read on every refresh is
   neither. Gate it behind a longer interval, or make it on demand only?
3. **Scope.** Does it stay at the four files, or reach into `tasks/`, `design/` and `research/`,
   which are larger, noisier and not all still live?
4. **Where do declined or pending proposals live between runs?** With no record, a proposal the
   human has not reached is either asked again every refresh or silently dropped. Both are wrong.
5. **Does Sparkle's goal of fewer surfaces argue against it?** Phase 88 is shrinking
   `_learned/` by turning rules into checks. A cross-file prose reader is the opposite direction:
   one more thing to run and read. Whether it earns its place is for Marc to judge once a spike
   has produced something real.

**Before any of that**, do a manual spike: run one read-across pass by hand on a real, mature
project, and see whether it finds anything true and not obvious. Confirm the problem is real
before designing the fix. As of Phase 72's own record, no project qualifies yet, so the spike
stays blocked and is not simulated.
