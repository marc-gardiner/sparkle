# Research — a stage of `/sparkle:spec`

This stage is a repeatable, evidence-driven R&D flow — an **uncertainty-reduction
pipeline controller**. `/sparkle:spec` loads it when a question needs outside evidence before a
spec can be written. It classifies the ambiguity of a research question *first*, then
routes to the right research lanes, grades every piece of evidence by source quality
(A/B/C/D), synthesizes verdicts (ADOPT / BORROW / TRAP / DEFER), adversarially challenges
high-stakes ADOPTs, and writes a planning-ready artifact to
`.sparkle/research/<work-slug>-<artifact-slug>-options-analysis.md`.

> **Controller rule**: no research fan-out happens before Phase 0 produces an ambiguity
> profile. The profile controls which lanes activate, at what depth, and which deep-research
> probes (if any) run.

**Use this for**: pre-engagement scoping, build-shaping research, architecture/build-vs-buy
questions, evaluating an unfamiliar space. The artifact feeds directly into the task-spec stage of `/sparkle:spec`.

---

## Pipeline Overview

```
Phase 0  Framing      → this session frames the question → HUMAN GATE #1 (proceed / narrow / abort)
Phase 1  Fan-out      → research-lane-agent per web lane + Explore for the codebase, in one message
Phase 1b Deep probes  → 0–3 approved probes (human-assist or agent-run)   [optional]
Phase 2  Synthesis    → verdict tables + Decision Register + Knowns/Unknowns + MVEs
Phase 3  Challenge    → research-challenge-agent: refute high-stakes ADOPTs (≤3), audit assumptions
Phase 4  Artifact     → HUMAN GATE #2 (A/B/C) → write options analysis
```

Three registered agents run this stage: `research-lane-agent` (one dispatch per web lane, or per
deep probe), `research-synthesis-agent` and `research-challenge-agent`. The codebase lane runs on the
built-in `Explore` agent, and this session does the framing itself. The framing brief is a routing
choice you show the human at once, so a separate agent would only add a handoff.

Edge cases are handled below: uninitialized Sparkle (AC-ERROR-3), unknown work slug (AC-ERROR-2),
and partial-run detection that moves a partial run aside before starting fresh, so it is never
silently overwritten (AC-ASYNC-3, `§ Partial-run detection`).

---

## Entry

`/sparkle:spec` has already run the preflight; this stage does not run it again.

`/sparkle:spec` hands this stage one of: a task slug (research scoped to that task), or a topic
slug with `--topic` (ad-hoc research on a free topic). It may also hand `--mode <mode>` (one of
`landscape|architecture|build-vs-buy|evaluation|implementation-scope|deep`), which forces the
depth/lane preset; the classifier still runs. `--topic` and `--mode` mean exactly what they
meant when they were arguments of a separate command.

Slug resolution here resolves either a work slug or, with `--topic`, a free
topic — see `§ Resolve work slug or topic`, which is this stage's own work. Its partial-run detection
(`§ Partial-run detection`) is not a resume: it exists so a half-written options analysis is never
overwritten, and it always starts the run fresh.

---

## Preconditions (REQUIRED)

1. **Sparkle must be initialized.** Use **Glob** for `.sparkle/profile.md` (or the
   `.sparkle/` directory). If absent, **STOP** immediately with:

   ```
   Sparkle is not set up in this project, so there is nowhere to write research. [NOT INITIALIZED]
   Fix: run /sparkle:ignite.
   ```

   No research is attempted. *(Satisfies AC-ERROR-3.)*

2. **Argument required.** If `/sparkle:spec` handed no slug or topic, **STOP** with:

   ```
   Research needs a task slug or a topic. [USAGE]
   Fix: run /sparkle:spec <task-slug> (research for an existing task) or /sparkle:spec <topic-slug> --topic (a free topic).
   ```

---

## Resolve work slug or topic (REQUIRED)

Let `ARG` be the first argument.

```
IF --topic was passed:
    → Treat ARG as an ad-hoc topic slug. No work file is required.
      SET work_slug = ARG, work_file = (none), source = topic
      CONTINUE to problem framing.

ELSE (ARG is interpreted as a work slug):
    IF .sparkle/tasks/<ARG>.md exists (Glob):
        SET work_slug = ARG, work_file = .sparkle/tasks/<ARG>.md, source = work
        CONTINUE to problem framing.
    ELSE:
        STOP immediately (no partial artifact written) with:

        There is no task <ARG> in .sparkle/tasks/ (Scout creates task files when it splits a feature). [TASK NOT FOUND]
        Fix: run /sparkle:spec <ARG> --topic to research it as a free topic.
```

*(Satisfies AC-ERROR-2.)*

Derive `artifact_slug` from the work/topic (kebab-case, ≤60 chars). Re-runs use a new
`artifact_slug` or a `-v2` suffix — approved artifacts are immutable.

---

## Partial-run detection (REQUIRED — AC-ASYNC-3)

A prior research run for `<work_slug>` may have stopped mid-phase (context reset, timeout,
Ctrl-C). Before any framing or fan-out runs, detect a partial run and move it aside —
**never silently overwrite a partial artifact.** There is no resume: the run always starts
fresh at Phase 0.

**1. Scan for partial-run signal files.** Use **Glob** `.sparkle/research/<work_slug>-*`
(for `--topic` runs, the same prefix). Classify each match:

| Signal file | Meaning | Last phase reached |
|-------------|---------|--------------------|
| `<work_slug>-framing.md` | Phase 0 framing brief written | 0 |
| `<work_slug>-*-card.md` | one or more lane cards written | 1 |
| `<work_slug>-staging-DRP-*-evidence-brief.md` | DRP staging card(s) | 1b |
| `<work_slug>-<artifact_slug>-DRP-*-prompt.md` / `-pasteback.md` | human-assist probe in flight | 1b |
| `<work_slug>-decisions-pending.md` | synthesis flagged high-stakes ADOPTs | 2–3 |
| `<work_slug>-<artifact_slug>-options-analysis.md` **with `status:` ≠ `approved`** | artifact draft, not yet approved | 4 (partial) |

**2. Distinguish a completed research run from a partial one.** Read the first lines of any
`<work_slug>-<artifact_slug>-options-analysis.md` match:

```
IF an -options-analysis.md exists with `status: approved`:
    → This is a COMPLETED, IMMUTABLE research run — NOT a partial run. Never move it aside.
      If the human re-invoked with the SAME artifact_slug, STOP with:

        An approved options analysis already exists at
        .sparkle/research/<work_slug>-<artifact_slug>-options-analysis.md, and an
        approved one is never overwritten. [APPROVED ARTIFACT EXISTS]
        Fix: run the research again with a new artifact slug or a -v2 suffix (<artifact_slug>-v2).

      (A different artifact_slug is a fresh re-run — fall through to problem framing.)
```

**3. Prompt — only when partial signals exist:**

```
A previous research run for <work_slug> was not completed.
  Last phase reached: <Phase N — name>   (from the staging files)
  Partial files: <list of matched signal files>

Options:
  [A] Move the partial files aside and start fresh at Phase 0  (recommended)
  [S] Stop — leave the files where they are
```

```
IF A:
    → Move every matched partial signal file to
      .sparkle/research/_interrupted/<work_slug>-<run_date>/ (create if absent) — never delete;
      the human can recover them. Then CONTINUE to problem framing as a clean run.
IF S:
    → STOP with "The partial research files were left where they are. [RESEARCH STOPPED]" and
      "Fix: run /sparkle:spec <work_slug> again and choose A to move them aside and start fresh."
      Nothing is moved or written.
```

If **no** partial signal exists, this is a normal new run — CONTINUE to problem framing without
prompting.

*(Satisfies AC-ASYNC-3: partial-run detection by checking `.sparkle/research/`, an explicit
prompt, and no silent overwrite of a partial artifact. Approved-artifact immutability is
enforced here and re-stated at `§ Write the artifact`.)*

---

## Phase 0 — Problem Framing

You frame the research yourself; no agent is dispatched. This is not research and it produces no
findings. It classifies how uncertain the question is, then decides which lanes are worth running,
how deep, and which deep-research probes (if any) are warranted. Keep it cheap: it is agenda-setting,
and the heavy reading happens in the lanes.

**Reads, in one parallel turn:**

1. The work file `.sparkle/tasks/<work_slug>.md` when `source = work` (requirements, scope, any
   decision inheritance). A topic run has no work file: frame from the topic text.
2. `.sparkle/profile.md`: purpose and personas, the Principles and Architecture the research must
   respect, and the Stack (what "fits our system" means for the integration dimension). Also
   `.sparkle/quality.md` when present, for the quality targets.

A missing file is a gap: carry on and record it as an Unknown input.

**1. Ambiguity classification.** Score the question `HIGH`, `MEDIUM` or `LOW` on each dimension:

| Dimension | Question it answers | Lanes it maps to |
|-----------|---------------------|------------------|
| **Requirements** | "What exactly should we build?" | Academic, Practitioner |
| **Technical feasibility** | "Can this be done?" | Academic, OSS/Production |
| **Existing-solutions** | "What already exists?" | OSS/Production, Official Docs |
| **Architecture** | "How should we structure it?" | Academic, OSS/Production, Codebase |
| **Data/evaluation** | "How do we measure success?" | Academic, Practitioner |
| **Integration/codebase** | "How does it fit our system?" | Codebase, Official Docs |
| **Effort-estimation** | "How long will this take?" | OSS/Production, Practitioner |
| **Safety/compliance** | "What are the risks and constraints?" | Official Docs, Practitioner |

Only `HIGH` and `MEDIUM` dimensions appear in the profile, each with the one key question that makes
it ambiguous. Collapse every `LOW` dimension into one line: `omitted — low ambiguity`.

**2. Research depth.** It follows from the profile; do not pick it freehand:

- 3 or more `HIGH` dimensions: `deep` (all relevant lanes, full depth)
- 1–2 `HIGH`, or 3 or more `MEDIUM`: `standard` (2–4 lanes, normal depth)
- all `MEDIUM` or lower: `light` (1–2 lanes, narrow queries)

An explicit `--mode` overrides the depth, but the classifier still runs because the artifact needs
the Ambiguity Profile.

**3. Objectives and questions.** Research Objectives: 1–3 sentences naming the uncertainty this run
must reduce, in the words of the work file or topic, not generic. Research Questions: 3–5 specific,
answerable questions. They anchor the Knowns/Unknowns map later, so phrase each so it can be marked
answered or unanswered.

**4. Lane map.** Mark each lane `ACTIVATE` or `SKIP`, with a one-line reason traced to a dimension.
Practitioner Discourse and Codebase are on by default unless clearly irrelevant.

| Lane | Activates from dimensions |
|------|---------------------------|
| Academic / SOTA | Requirements, Technical feasibility, Architecture, Data/evaluation |
| OSS / Production | Technical feasibility, Existing-solutions, Architecture, Effort-estimation |
| Practitioner Discourse | Data/evaluation, Effort-estimation, Safety/compliance (default on) |
| Official Docs | Existing-solutions, Integration/codebase, Safety/compliance |
| Internal / Codebase | Architecture, Integration/codebase (default on) |

**5. Deep-research probes (0–3, optional).** Propose `DRP-001` to `DRP-003` only when a slice is hard
enough that the normal lanes may fall short: `existing-solutions` or `architecture` marked `HIGH`,
academic or near-prior-art questions, or thin or contradictory lane coverage. None is valid and
common. Each probe carries:

| Field | Rule |
|-------|------|
| `probe_id` | `DRP-00N`, stable, used for file names and provenance |
| `research_question` | one well-formed question, not a blob |
| `ambiguity_dimension` | which of the 8 it targets |
| `insufficiency_rationale` | why the normal lanes may under-deliver (novelty, cross-domain, sparse connectors, contradictory signal) |
| `expected_output_shape` | prior-art list, build-vs-buy map, failure-mode survey, and so on |
| `recommended_run_mode` | `human-assist`, `agent-run` or `either` |

**6. Tool availability.** Note which optional research connectors you can see in this session
(`arxiv`, GitHub Search, `context7`, and any academic connector). A missing one is never a reason to
stop: it only marks the lane that would have used it as running on its web search fallback.

**Write** the brief to `.sparkle/research/<work_slug>-framing.md` (create `.sparkle/research/` if
absent), in this shape, and keep the run's state in your own context rather than re-reading it:

```markdown
## Research Objectives
[1–3 sentences]

## Research Questions
1. [specific, answerable]
2. …

## Ambiguity Profile
| Dimension          | Level  | Key Question |
|--------------------|--------|--------------|
| [dimension]        | HIGH   | [question]   |
| [dimension]        | MEDIUM | [question]   |
_Omitted (low ambiguity): [comma-separated list]_

## Activated Lanes  (Research Depth: light | standard | deep)
| Lane                   | Status   | Reason                       |
|------------------------|----------|------------------------------|
| Academic / SOTA        | ACTIVATE | Technical feasibility: HIGH  |
| OSS / Production       | ACTIVATE | Existing-solutions: HIGH     |
| Practitioner Discourse | ACTIVATE | (default on)                 |
| Official Docs          | SKIP     | No named technology in scope |
| Internal / Codebase    | ACTIVATE | (default on)                 |

## Deep Research Probes
| probe_id | research_question | ambiguity_dimension | insufficiency_rationale | expected_output_shape | recommended_run_mode |
|----------|-------------------|---------------------|-------------------------|-----------------------|----------------------|
| DRP-001  | …                 | architecture        | …                       | build-vs-buy map      | either               |
_(or: "No deep-research probes proposed.")_

## MCP Availability
| Server        | Status      | Affected lane          |
|---------------|-------------|------------------------|
| arxiv         | available   | Academic / SOTA        |
| github-search | UNAVAILABLE | OSS/Production → WebSearch fallback |
| context7      | UNAVAILABLE | Official Docs → WebFetch fallback |

## Recommendation
[proceed | narrow | abort], with one sentence of why. Default to `proceed` unless ambiguity is
genuinely low (recommend `narrow` at light depth) or the question cannot be framed from what is
available (recommend `abort`).
```

Naming a candidate library or approach as context is fine; assigning a verdict is not. Verdicts
(`ADOPT`, `BORROW`, `TRAP`, `DEFER`) are Phase 2's job.

---

## Human Gate #1 — Proceed / Narrow / Abort  (Phase 0 gate)

Present the framing brief to the human. The gate **must** show the **Ambiguity Profile** and
the **Activated Lanes** (with research depth) side by side, because the profile is what controls
lane activation and depth *(AC-VERIFY-6)*:

```
RESEARCH FRAMING — <work_slug>

## Research Objectives
[objectives]

## Ambiguity Profile
| Dimension | Level | Key Question |
| …         | …     | …            |
(omitted, low ambiguity: …)

## Activated Lanes  (Research Depth: light | standard | deep)
| Lane | Status | Reason |
| …    | …      | …      |

## Deep Research Probes  (0–3 from framing — set a disposition per probe)
[For each DRP-00N row: probe_id · research_question · ambiguity_dimension · recommended_run_mode]
For EACH probe the human sets a `gate_disposition`:
  approve  → runs in Phase 1b (human-assist materializes prompt/pasteback files; agent-run dispatches a lane agent)
  narrow   → rewrite the probe's research_question inline, then re-show this gate
  skip     → probe recorded as SKIPPED in the artifact; no Phase 1b work
(default = the probe's recommended_run_mode; "none proposed" → nothing to disposition)

## MCP Availability
[per-server; lanes degrade to WebSearch/WebFetch where unavailable]

Proceed with these N lane(s) at <depth> depth and the probe dispositions above?
  [proceed]  run the fan-out + any approved probes as shown
  [narrow]   rewrite objectives / lanes / depth, or re-disposition a probe, then re-show this gate
  [abort]    stop now — no research runs, no artifact written
```

```
IF abort:
    → STOP. Write nothing beyond the framing staging file. Log "Research aborted at Phase 0 gate." and tell the human "Research stopped at your request; no artifact was written. [RESEARCH ABORTED]" and "Fix: run /sparkle:spec <work_slug> when you want to start it again."
IF narrow:
    → Apply the human's narrowing (lanes/depth/objectives, or a probe's question/disposition),
      update the framing staging file, and RE-DISPLAY this gate. Loop until proceed or abort.
IF proceed:
    → Hold the approved lane set + depth + per-probe gate_dispositions for the rest of the run, then
      CONTINUE to the fan-out. Approved probes run in the deep probes step (Phase 1b).
```

*(Satisfies AC-ASYNC-1: framing gate with a working abort path.)*

---

## Phase 1 — Research Fan-Out

**Run identity (compute once, at fan-out start)**: `framing_sha` = short hash of the framing brief
(`git hash-object <brief>` or `sha256sum | cut -c1-12`); `run_id` = `<YYYYMMDD>-<framing_sha>`. These,
plus the Gate #1 `approved_depth` and `approved_lanes`, go to every lane and are stamped into each
card header (the contract's *Card identity & reuse*).

The approved lanes run now. Dispatch every **ACTIVATED** lane in **one message** (they run at the same
time); you wait for all of them before synthesis. Pass each the `work_slug`, the framing-brief path,
`run_id`, `framing_sha` and the approved `depth` and `lanes`, with the stable text first and the
variable data last per `${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`. Each lane reads the
work file and framing brief, runs its tool chain, writes its evidence brief (stamping the identity
fields) and returns a short summary. You do not paste card bodies into your own context, except the
codebase lane's, below.

**The four web lanes** use one agent. The `lane:` line in the prompt picks the section it follows:

```
- subagent_type: "sparkle:research-lane-agent"
- model: sonnet
- effort: medium
- description: "SM · Research <lane> <work_slug>"
- prompt: |
    lane: <academic | oss-production | practitioner-discourse | docs>
    work_slug: <work_slug>   run_id: <run_id>   framing_sha: <framing_sha>
    approved_depth: <depth>   approved_lanes: <lanes>
    Framing brief: .sparkle/research/<work_slug>-framing.md
    Work file: .sparkle/tasks/<work_slug>.md   (or: ad-hoc topic "<ARG>")
```

| Lane (dispatch only if ACTIVATE) | `lane:` | Card file |
|----------------------------------|---------|-----------|
| Academic / SOTA | `academic` | `…-academic-card.md` |
| OSS / Production | `oss-production` | `…-oss-production-card.md` |
| Practitioner Discourse | `practitioner-discourse` | `…-practitioner-discourse-card.md` |
| Official Docs | `docs` | `…-docs-card.md` |

**The codebase lane** runs on the built-in `Explore` agent. It reads files on disk and never needs the
web, so it is kept out of the web lanes, whose agent reads fetched pages. Explore is read-only: it
cannot write the card (its Write and Edit tools are denied, [Sub-agents, Built-in
subagents](https://code.claude.com/docs/en/sub-agents#built-in-subagents)), so it returns the card
text and you write it. A built-in type has no frontmatter of ours, so the dispatch names its own model
and effort:

```
- subagent_type: "Explore"
- model: "sonnet"
- effort: "medium"
- description: "SM · Research codebase <work_slug>"
- prompt: |
    You are the Internal / Codebase research lane for a research run. Decide how a candidate approach
    fits THIS repository: which existing patterns it can reuse, which conventions it must honor and
    which compatibility constraints could demote an otherwise good option. Retrieve and grade only. Do
    not write the words ADOPT, BORROW, TRAP or DEFER as a verdict; flag a hard mismatch as a TRAP
    candidate instead. Use Glob, Grep and Read on files on disk; never reach the network.

    Read together, first: the work file (or the topic text), the framing brief, and
    .sparkle/profile.md (Principles, Architecture, Layout, Testing, Stack), then
    ${CLAUDE_PLUGIN_ROOT}/context/evidence-brief-contract.md for the card shape and grading rubric.
    A missing file is a gap to list under Open Questions, not a reason to stop.

    Return ONE evidence brief in your final message and nothing else, exactly in the contract's shape.
    Title it `## Evidence brief: Internal / Codebase`. Header: `**MCP used**: n/a (local-only lane)`,
    `**mcp_servers_available**: none`, `**fallback_used**: no`, and copy the run identity below.
    Every Findings row cites `source_tool:` and a `file:line` location. Never write "the codebase
    does X" without one. Grades: A for a convention the profile documents, B for a pattern seen
    directly in code at `file:line`, C for an inferred or sampled pattern, D for a stale claim with no
    current location. Never grade an undocumented convention A. Status EMPTY only when the repo has
    nothing relevant; DEGRADED does not apply. After `### Open Questions`, add:

    ### Existing Patterns
    | Pattern | Location (file:line) | Relevance |
    |---------|----------------------|-----------|

    ### Compatibility Constraints
    (one line each: stack, version, licence or architecture constraints in this repo that would force
    a demotion; "none" if none)

    work_slug: <work_slug>   run_id: <run_id>   framing_sha: <framing_sha>
    approved_depth: <depth>   approved_lanes: <lanes>
    Framing brief: .sparkle/research/<work_slug>-framing.md
    Work file: .sparkle/tasks/<work_slug>.md   (or: ad-hoc topic "<ARG>")
```

Write what Explore returns, unchanged, to `.sparkle/research/<work_slug>-codebase-card.md`. Check only
that the header carries `run_id`, `framing_sha`, `approved_depth` and `approved_lanes`; add any that is
missing, since the contract's reuse rule accepts a card only when they match. Do not regrade it.

- **Evidence grading (AC-VERIFY-7)**: every card carries A/B/C/D grades per source via the shared
  contract `${CLAUDE_PLUGIN_ROOT}/context/evidence-brief-contract.md`.
- **Graceful degradation (AC-ERROR-1)**: each lane owns its MCP-to-WebSearch/WebFetch fallback at the
  point of use; the card header records `mcp_servers_available` and `fallback_used`. With all MCP
  servers absent the fan-out still completes on fallbacks, with no hard failure. SKIP lanes are
  recorded, never dispatched.
- **Fresh cards only (AC-ASYNC-3)**: partial-run detection moved any earlier partial cards aside, so every
  activated lane is dispatched and no run consumes a card from another run.

After all activated lanes return, CONTINUE.

---

## Phase 1b — Deep Research Probes (human-assist and agent-run)

Runs only when Gate #1 approved at least one probe; otherwise skip straight to synthesis. Cap 1–3 probes.
Probes run alongside or just after the fan-out and feed the same synthesis.

For each probe with `gate_disposition: approve` and `run_mode: human-assist`:

1. **Materialize the per-probe files** from templates (substituting `work_slug`, `artifact_slug`,
   `DRP-00N`, the research question, ambiguity dimension, objectives):
   - `.sparkle/research/<work_slug>-<artifact_slug>-DRP-00N-prompt.md`
     ← `${CLAUDE_PLUGIN_ROOT}/templates/deep-research-probe-prompt-template.md`
   - `.sparkle/research/<work_slug>-<artifact_slug>-DRP-00N-pasteback.md`
     ← `${CLAUDE_PLUGIN_ROOT}/templates/deep-research-pasteback-template.md` (empty raw section,
       `Status: PENDING`) — *AC-VERIFY-6B*.
2. **Pause for the human**: "Approved human-assist probe(s) DRP-00N: copy each `-prompt.md` into
   Claude.ai Deep Research, paste the report into the matching `-pasteback.md` under
   `## Raw Deep Research Output`, set `Status: COMPLETE`, then reply `proceed`."
3. **Normalize** each `COMPLETE` pasteback into a staging evidence brief conforming to the shared contract
   (`${CLAUDE_PLUGIN_ROOT}/context/evidence-brief-contract.md`) with `source_tool: deep-research-human`,
   stamping `run_id`/`framing_sha`/`approved_depth`/`approved_lanes` (reuse-safe like a lane card). Write
   `.sparkle/research/<work_slug>-staging-DRP-00N-evidence-brief.md`. DR synthesis is grade-capped at B.
4. **Degrade, never block (AC-ERROR-4)**: if a pasteback is empty, the human skips, or Deep Research is
   unavailable, mark the probe `SKIPPED`/`DEGRADED` in the artifact and provenance
   (`deep_research_probes_run` / `deep_research_probes_skipped` with the reason) and proceed. No probe
   failure blocks Phases 2 to 4.

For each probe with `gate_disposition: approve` and `run_mode: agent-run`:

5. **Dispatch** one lane agent per probe, in the lane fan-out message when safe or just after it. A
   probe is a deeper lane, so the dispatch raises the agent's effort to high for this call; the agent's
   own frontmatter stays at medium ([Sub-agents, Choose an effort
   level](https://code.claude.com/docs/en/sub-agents#choose-an-effort-level)):

   ```
   - subagent_type: "sparkle:research-lane-agent"
   - effort: high
   - description: "SH · Deep research <probe_id> <work_slug>"
   - prompt: |
       lane: deep-probe
       probe_id: <probe_id>   research_question: <research_question>
       ambiguity_dimension: <ambiguity_dimension>   expected_output_shape: <expected_output_shape>
       work_slug: <work_slug>   artifact_slug: <artifact_slug>   run_id: <run_id>   framing_sha: <framing_sha>
       approved_depth: <depth>   approved_lanes: <lanes>
       Framing brief: .sparkle/research/<work_slug>-framing.md
   ```

   The agent runs the academic-then-practitioner chain and writes its staging card to
   `.sparkle/research/<work_slug>-staging-DRP-00N-evidence-brief.md` with `source_tool:
   deep-research-agent` (contract shape; per-source grades; no verdicts; capped at B) — *AC-VERIFY-6C*.
6. **Degrade, never block (AC-ERROR-4)**: if the agent exhausts its budget or its tools fail, it returns a
   `DEGRADED` card with partial findings; a failed probe never blocks Phases 2 to 4. Record the reason in
   provenance (`deep_research_probes_run` / `deep_research_probes_skipped`).

The Phase 4 artifact's `## Activated Lanes` lists each probe's gate disposition and run outcome
(COMPLETE/SKIPPED/DEGRADED/PENDING) — *AC-VERIFY-6A*. Both paths emit the same staging-card shape that
synthesis reads; synthesis does not branch on the probe path, only on card content and grades.

After the fan-out and the deep probes complete, CONTINUE to synthesis.

---

## Phase 2 — Synthesis

Dispatch it (`subagent_type: "sparkle:research-synthesis-agent"`, `description: "OH · Research synthesis <work_slug>"`). If its model is unavailable, **STOP and tell the
user** "Synthesis needs <the agent's model>, which is not available. [MODEL UNAVAILABLE]" and
"Fix: run /sparkle:spec <work_slug> again when that model is back" — do not dispatch it on a weaker one. Synthesis assigns the verdicts the whole
research run is for, and a downgraded run returns verdicts that look identical and are not.
Waiting is cheap; a silently weaker decision surface is not. It reads
all lane cards + DRP staging cards + the framing brief + the shared contract, and writes the decision
surface into the artifact draft: `## Verdict Table` (tokens ∈ {ADOPT,BORROW,TRAP,DEFER} only — AC-VERIFY-2;
each rationale cites findings — AC-INTEGRATION-2), `## Knowns` / `## Unknowns → Path to Known`
(AC-VERIFY-3), `## Decision Register` (≥1 row per ADOPT — AC-VERIFY-9), `## Minimum Viable Experiments`
(≥1 per top-3 Unknown — AC-VERIFY-10); and it flags high-stakes ADOPTs (≤3) to
`.sparkle/research/<work_slug>-decisions-pending.md`. The **ADOPT evidence gate** (≥1 A or ≥2 independent
B — AC-VERIFY-8) is enforced **excluding** `OUT-OF-WINDOW`/`[SOURCE UNVERIFIED]` rows (contract guard).

## Phase 3 — Adversarial + Phase 3b first-principles + peer-review

Run the passes that apply; all are evidence-anchored and **procedurally independent** (they read the
staging file / draft surface, not the synthesis agent's reasoning):

1. **Adversarial (Phase 3)** — for each high-stakes ADOPT in `decisions-pending.md`, dispatch one
   challenger (`subagent_type: "sparkle:research-challenge-agent"`, `description: "OH · Challenge ADOPT <n> <work_slug>"`) with `pass: adversarial` and its entry index in the prompt (≤3; batch if more, noting it), all in one message.
   Each returns **Upheld** / **Revised** and appends a `### Challenge:` block to `## Adversarial Challenges`
   — a refutation exists for **every** high-stakes ADOPT (AC-VERIFY-4); fresh instance + file handoff +
   evidence anchor (AC-VERIFY-4A). **AC-RISK-1**: a `Revised`/hard-reject disposition means that ADOPT
   **cannot** be written unchanged — it becomes BORROW/TRAP/DEFER, or is surfaced at the Phase 4 gate as an
   explicit human override. Skip entirely if 0 high-stakes ADOPTs ("Adversarial: 0 challenges").
2. **First-principles (Phase 3b)** — dispatch one more (`subagent_type: "sparkle:research-challenge-agent"`, `description: "OH · First-principles review <work_slug>"`) with `pass: first-principles` over the recommendation
   surface; it writes `## First-Principles Review` (Earned/Revised/Unsupported). Any **Unsupported**
   assumption under an ADOPT is surfaced at the Phase 4 gate.
3. **Peer-review** — for any **academic ADOPT** (resting on Academic-lane A-grade evidence), apply the
   `peer-review` skill (novelty, method, validity, reproducibility, related-work, overclaiming) before the
   artifact is written. A FATAL/overclaiming finding feeds AC-RISK-1 like an adversarial reject.
   **Graceful degradation** — if the `peer-review` skill is **not installed**, an academic ADOPT cannot be
   ratified: **demote it to DEFER** (Path to Known: "run peer-review on the academic claim") OR hold it as
   an explicit `## Phase 4 Overrides` item the human must accept. Record the missing-skill gap in
   provenance. Never let an unreviewed academic ADOPT stand silently.

### Verdict-merge reconciliation  (HARD — AC-RISK-1)

Before the write-up gate, reconcile every disposition from the passes above into the **draft verdict surface** — this is the
single point that guarantees no review is lost:

- An adversarial **Revised** (or peer-review **FATAL**/overclaiming) disposition has to either **(a)** rewrite
  the verdict cell to its `required_revision` (BORROW/TRAP/DEFER) — the cell stays a **bare canonical
  token**, with the override/status note (e.g. "held as Override OV-2") in the Rationale or the Overrides
  block, never inside the cell — updating the rationale to cite the disqualifier, **or (b)** create a
  visible row in a `## Phase 4 Overrides` block that the human must
  **explicitly accept** at the Phase 4 gate. **The final artifact must never contain an unchanged ADOPT
  after a Revised / hard-reject / FATAL disposition** (no silent ADOPT).
- A first-principles **Unsupported** assumption under an ADOPT is added to `## Phase 4 Overrides` too.
- Hold the reconciliation (verdicts changed; overrides pending) for the write-up gate, then CONTINUE.

## Phase 4 — Human Gate #2 + Artifact write + handoff

### Human Gate #2 (AC-ASYNC-2)

Present a structured summary **before writing anything**:
- Verdict counts by token: `ADOPT: N · BORROW: N · TRAP: N · DEFER: N` (after verdict-merge reconciliation).
- Adversarial: `N challenges · Upheld X · Revised Y`; first-principles `earned/revised/unsupported`; any
  `## Phase 4 Overrides` (OV-IDs) needing an explicit decision.
- Top 3 Recommended Next Steps.

Then offer at least: **(A)** Write artifact and continue to the task spec · **(B)** Write artifact only ·
**(C)** Discard and re-run with different angles. **Do not write the artifact until an option is selected.**

**Override resolution**: for each `## Phase 4 Overrides` item the developer explicitly accepts (keep the
ADOPT-with-residual-risk) or rejects (the demoted verdict stands); record the decision in provenance.

**Structured review contract (AC-ASYNC-5)** — if the developer iterates instead of choosing
A/B/C, accept ONLY a structured contract: `action` ∈ {APPROVE, REVISE, RERUN, DISCARD} + target IDs
(DR-ID / MVE-ID / PC-ID / lane / verdict row) + blocker notes + requested disposition. A malformed or
unknown action triggers a **clarification question** — never an automatic repair.

### Write the artifact (option A or B)

Assemble `${CLAUDE_PLUGIN_ROOT}/templates/options-analysis-template.md` from the **reconciled** decision
surface + the lane/DRP card findings + framing brief:
- **The 14 required `##` sections (AC-VERIFY-1) in order**, plus the additional `## Findings by Angle`
  (15 `##` headers total); none left as `TBD`/`N/A`. Every **Verdict cell is a bare canonical token**
  (AC-VERIFY-2) — annotations belong in the Rationale, not the cell.
- **Provenance preamble** in the first lines carries `work_slug`/`artifact_slug`/`run_date`/`model`/
  `angles_activated`/`mcp_servers_available`/`fallback_used` (AC-VERIFY-5).
- **`## Findings by Angle`**: before writing, **spot-check 3 findings** — each must cite a named primary
  source; any that cannot is marked `[SOURCE UNVERIFIED]`, never stated as fact (AC-INTEGRATION-1).
- Verdicts are the **post-review reconciled** ones — no unchanged ADOPT after a hard reject (AC-RISK-1).

Write to `.sparkle/research/<work_slug>-<artifact_slug>-options-analysis.md`, set `status: approved`, then **remove
the `decisions-pending.md` staging file** (folded into the artifact). Approved artifacts are **immutable** —
re-run uses a new artifact slug or `-v2`.

### Option A handoff (AC-ASYNC-4)

On **option A** only, after the artifact write above, write the handoff yourself — no agent:
you just wrote and reconciled the artifact, so you already hold everything it needs. It is a compact
summary for the Spec Writer: `/sparkle:spec <slug>` finds
`.sparkle/research/<slug>-*-handoff.md` in the checkout and pastes it into the Spec Writer's prompt
(the task-spec stage in `commands/spec.md`). That match is by slug, so it reaches a spec only when this run's
`work_slug` is the task's slug; a `--topic` run's handoff is read by no command, so tell the user
where it is.

Draw only from the written artifact's Verdict Table, Decision Register, Unknowns → Path to Known,
Minimum Viable Experiments and Provenance. Rules:

1. **Distill only.** Everything traces to the approved artifact: no new entities, verdicts or sources.
   Do not re-research, re-verdict or re-grade.
2. **Carry the post-review (reconciled) verdicts verbatim**, including demotions: a DEFER that
   came from an adversarial Revised stays DEFER. Never resurrect an ADOPT the artifact demoted.
3. **Never promote Pattern Candidates.** PC-IDs stay candidates (promotion needs build evidence and
   human approval).
4. **Keep it compact.** It is supplemental context for the Spec Writer, not a second artifact.

Write `.sparkle/research/<work_slug>-<artifact_slug>-handoff.md` in exactly this shape:

```markdown
# Research Handoff → /sparkle:spec — <work-slug> (<artifact-slug>)
**Source artifact**: <work-slug>-<artifact-slug>-options-analysis.md  |  **Run date**: <date>  |  **Research status**: approved

## Narrative (one paragraph)
<≤6 sentences for the Spec Writer: what the research run concluded, the recommended direction, and the biggest
remaining risk/unknown. Plain, decision-oriented prose.>

## Top ADOPTs (carry verbatim from the Verdict Table; ≤3)
| DR-ID | Decision (ADOPT) | Evidence basis (grade) | Reversibility |
|-------|------------------|------------------------|---------------|
<!-- If the reconciled artifact has 0 ADOPTs, state "No ADOPTs — all recommendations are BORROW/DEFER/TRAP" and list the strongest BORROW/DEFER instead. -->

## Top open Unknowns (≤3, each with its Path to Known)
| Unknown | Path to Known |
|---------|---------------|

## Top MVEs to run before committing (≤3)
| MVE-ID | Experiment | Converts which Unknown |
|--------|-----------|------------------------|

## Decision inheritance
DR-IDs carried for planning: <list>. Overrides accepted at the gate: <OV-IDs or none>.
```

Then tell the user, in one line, the handoff path and how many ADOPTs, Unknowns and MVEs it carries.

**Option C** writes nothing and re-enters Phase 0 with narrowed angles.

After the handoff is written, return to `/sparkle:spec`'s task-spec stage in this same run: do not
tell the user to run another command. `/sparkle:spec` carries on to the Spec Writer (or to the options
stage first, when a decision is still open). A `--topic` run has no task to spec, so it ends here
with the handoff path.

This stage runs end-to-end.

---

## Model Routing

| Phase | Runs on | Model and effort |
|-------|---------|------------------|
| 0 Framing | this `/sparkle:spec` session | the session's (Opus) |
| 1 Lanes | `research-lane-agent`, and `Explore` for the codebase | Sonnet, medium |
| 1b Agent-run deep probes | `research-lane-agent`, effort raised in the dispatch | Sonnet, high |
| 2 Synthesis, 3 Challenge | `research-synthesis-agent`, `research-challenge-agent` | Opus, high |

**There is no automatic downgrade.** If a phase's model is unavailable, STOP and tell the
user "<phase> needs <model>, which is not available. [MODEL UNAVAILABLE]" and "Fix: run /sparkle:spec <work_slug> again when that
model is back" (partial-run detection moves the partial run aside). Phases 2 and
3 assign the verdicts and then try to refute them — a weaker model produces output in the
same shape, so a downgrade is invisible at the point where it matters most.

## Usage

```
/sparkle:spec <work-slug>                     # research run scoped to an existing task file
/sparkle:spec <topic-slug> --topic            # ad-hoc research on a free topic
/sparkle:spec <work-slug> --mode architecture # force a mode (depth/lane preset); classifier still runs
```