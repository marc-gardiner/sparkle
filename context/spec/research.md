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
Phase 0  Framing      → research-framing-agent → HUMAN GATE #1 (proceed / narrow / abort)
Phase 1  Fan-out      → 5 lane agents in one message (concurrent)
Phase 1b Deep probes  → 0–3 approved probes (human-assist or agent-run)   [optional]
Phase 2  Synthesis    → verdict tables + Decision Register + Knowns/Unknowns + MVEs
Phase 3  Adversarial  → refute high-stakes ADOPTs (≤3)
Phase 4  Artifact     → HUMAN GATE #2 (A/B/C) → write options analysis
```

**Build status of this stage file:** ✅ **Complete — runs end-to-end.**
- Phase 0 + Human Gate #1, Phase 1 lane fan-out, Phase 1b deep-research probes, Phase 2
  synthesis, Phase 3 adversarial / first-principles / peer-review, and Phase 4 artifact write
  are all implemented below with their dispatch contracts and agents authored.
- Edge-case hardening (build Phase 5) is in place: uninitialized Sparkle (AC-ERROR-3),
  unknown work slug (AC-ERROR-2), and partial-run detection that moves a partial run aside
  before starting fresh, so it is never silently overwritten (AC-ASYNC-3, Step 1.5).

---

## Entry

`/sparkle:spec` has already run the preflight; this stage does not run it again.

`/sparkle:spec` hands this stage one of: a task slug (research scoped to that task), or a topic
slug with `--topic` (ad-hoc research on a free topic). It may also hand `--mode <mode>` (one of
`landscape|architecture|build-vs-buy|evaluation|implementation-scope|deep`), which forces the
depth/lane preset; the classifier still runs. `--topic` and `--mode` mean exactly what they
meant when they were arguments of a separate command.

Slug resolution here resolves either a work slug or, with `--topic`, a free
topic — see Step 1, which is this stage's own work. Its partial-run detection
(Step 1.5) is not a resume: it exists so a half-written options analysis is never
overwritten, and it always starts the run fresh.

---

## Step 0: Preconditions (REQUIRED)

1. **Sparkle must be initialized.** Use **Glob** for `.sparkle/profile.md` (or the
   `.sparkle/` directory). If absent, **STOP** immediately with:

   ```
   Sparkle not initialized. Run /sparkle:ignite first.
   ```

   No research is attempted. *(Satisfies AC-ERROR-3.)*

2. **Argument required.** If `/sparkle:spec` handed no slug or topic, **STOP** with:

   ```
   Usage: /sparkle:spec <task-slug>                      # research scoped to an existing task
          /sparkle:spec <topic-slug> --topic             # ad-hoc research on a free topic
   ```

---

## Step 1: Resolve Work Slug or Topic (REQUIRED)

Let `ARG` be the first argument.

```
IF --topic was passed:
    → Treat ARG as an ad-hoc topic slug. No work file is required.
      SET work_slug = ARG, work_file = (none), source = topic
      CONTINUE to Step 2.

ELSE (ARG is interpreted as a work slug):
    IF .sparkle/tasks/<ARG>.md exists (Glob):
        SET work_slug = ARG, work_file = .sparkle/tasks/<ARG>.md, source = work
        CONTINUE to Step 2.
    ELSE:
        STOP immediately (no partial artifact written) with:

        <ARG> not found in .sparkle/tasks/. Create a work file at
        tasks/<ARG>.md (Scout creates it when it splits a feature) or pass a topic
        slug directly: /sparkle:spec <ARG> --topic
```

*(Satisfies AC-ERROR-2.)*

Derive `artifact_slug` from the work/topic (kebab-case, ≤60 chars). Re-runs use a new
`artifact_slug` or a `-v2` suffix — approved artifacts are immutable.

---

## Step 1.5: Partial-Run Detection (REQUIRED — AC-ASYNC-3)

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
        .sparkle/research/<work_slug>-<artifact_slug>-options-analysis.md.
        Approved artifacts are immutable — re-run with a new artifact slug
        or a -v2 suffix (e.g. a re-run for <work_slug>  → derive <artifact_slug>-v2).

      (A different artifact_slug is a fresh re-run — fall through to Step 2.)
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
      the human can recover them. Then CONTINUE to Step 2 as a clean run.
IF S:
    → STOP. Nothing is moved or written.
```

If **no** partial signal exists, this is a normal new run — CONTINUE to Step 2 without
prompting.

*(Satisfies AC-ASYNC-3: partial-run detection by checking `.sparkle/research/`, an explicit
prompt, and no silent overwrite of a partial artifact. Approved-artifact immutability is
enforced here and re-stated at Step 7b.)*

---

## Step 2: Phase 0 — Problem Framing

Dispatch the framing agent (its methodology is its system prompt; pass only variable context,
stable-prefix-first per `${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`):

```
- subagent_type: "sparkle:research-framing-agent"
- model: sonnet      # tiered routing default; overridable via sparkle-config § Research
- run_in_background: false   # blocks; consume the return directly (subagent-dispatch.md)
- description: "SM · Frame research: <work_slug>"
- prompt: |
    ## Your Task
    Frame the research problem for: <work_slug>  (source: work | topic)
    Work file: .sparkle/tasks/<work_slug>.md   (or: ad-hoc topic "<ARG>")
    Mode override (if any): --mode <mode>   (else: classifier-driven depth)

    Produce the Phase 0 framing brief per your output contract: ambiguity profile
    (8 dimensions), research depth, research objectives + questions, activated-lane map,
    0–3 deep-research probes, and an MCP-availability probe. Write the brief to
    .sparkle/research/<work_slug>-framing.md and return a distilled summary.
```

The agent writes `.sparkle/research/<work_slug>-framing.md` and returns a distilled
summary. The orchestrator holds the run's state in its own context; it does **not** inline
the full brief.

---

## Step 3: Human Gate #1 — Proceed / Narrow / Abort  (Phase 0 gate)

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
  approve  → runs in Phase 1b (human-assist materializes prompt/pasteback files; agent-run is v1.1b)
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
    → STOP. Write nothing beyond the framing staging file. Log "Research aborted at Phase 0 gate."
IF narrow:
    → Apply the human's narrowing (lanes/depth/objectives, or a probe's question/disposition),
      update the framing staging file, and RE-DISPLAY this gate. Loop until proceed or abort.
IF proceed:
    → Hold the approved lane set + depth + per-probe gate_dispositions for the rest of the run, then
      CONTINUE to Step 4 (Research Fan-Out). Approved probes run in Step 4b (Phase 1b); the lane
      agents ship as of build Phase 2 and the build-status guard now sits before Phase 2 synthesis.
```

*(Satisfies AC-ASYNC-1: framing gate with a working abort path.)*

---

## Step 4: Phase 1 — Research Fan-Out  (build Phase 2 — IMPLEMENTED)

**Run identity (compute once, at fan-out start)**: `framing_sha` = short hash of the framing brief
(`git hash-object <brief>` or `sha256sum | cut -c1-12`); `run_id` = `<YYYYMMDD>-<framing_sha>`. These,
plus the Gate #1 `approved_depth` and `approved_lanes`, are passed to every lane and stamped into each
card header (the contract's *Card identity & reuse*).

The approved lanes run now. Dispatch the **ACTIVATED** lane agents (from the Phase 0 brief) in
**one message** (concurrent — the Sparkle parallel pattern); the orchestrator blocks until all return
(the Phase 2 synthesis barrier). Pass each: `work_slug`, the framing-brief path, `run_id`, `framing_sha`,
and the approved `depth`/`lanes` (stable-prefix-first per
`${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`). Each agent reads the work file + framing
brief, runs its tool→fallback chain, writes its evidence brief (stamping the identity fields), and returns
a distilled summary (the orchestrator does not inline card bodies).

| Lane (dispatch only if ACTIVATE) | Dispatch | Card file |
|----------------------------------|----------|-----------|
| Academic / SOTA | `subagent_type: "sparkle:research-academic-research"`, `run_in_background: false`, `description: "SM · Research academic <work_slug>"` | `…-academic-card.md` |
| OSS / Production | `subagent_type: "sparkle:research-oss-production"`, `run_in_background: false`, `description: "SM · Research oss <work_slug>"` | `…-oss-production-card.md` |
| Practitioner Discourse | `subagent_type: "sparkle:research-practitioner-discourse"`, `run_in_background: false`, `description: "SM · Research practitioner <work_slug>"` | `…-practitioner-discourse-card.md` |
| Official Docs | `subagent_type: "sparkle:research-docs"`, `run_in_background: false`, `description: "SM · Research docs <work_slug>"` | `…-docs-card.md` |
| Internal / Codebase | `subagent_type: "sparkle:research-codebase"`, `run_in_background: false`, `description: "SM · Research codebase <work_slug>"` | `…-codebase-card.md` |

- **Evidence grading (AC-VERIFY-7)**: every card carries A/B/C/D grades per source via the shared
  contract `${CLAUDE_PLUGIN_ROOT}/context/evidence-brief-contract.md`.
- **Graceful degradation (AC-ERROR-1)**: each lane owns its MCP→WebSearch/WebFetch fallback at
  point of use; the card header records `mcp_servers_available`/`fallback_used`. With **all** MCP
  servers absent the fan-out still completes on fallbacks — no hard failure. SKIP lanes are recorded,
  never dispatched.
- **Fresh cards only (AC-ASYNC-3)**: Step 1.5 moved any earlier partial cards aside, so every activated
  lane is dispatched and no run consumes a card from another run.

After all activated lanes return, CONTINUE.

---

## Step 4b: Phase 1b — Deep Research Probes (human-assist + agent-run)  (build Phases 2a + 2b — IMPLEMENTED)

Runs only when Gate #1 approved ≥1 probe; otherwise skip straight to Step 5 (the synthesis guard). Cap 1–3 probes.
Probes run alongside / just after the Step 4 lane fan-out and feed the same Phase 2 synthesis.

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
   unavailable, mark the probe `SKIPPED`/`DEGRADED` in the artifact + provenance (`deep_research_probes_run`
   / `deep_research_probes_skipped` with the reason) and proceed — no probe failure blocks Phase 2–4.

For each probe with `gate_disposition: approve` and `run_mode: agent-run` (build Phase 2b — IMPLEMENTED):

5. **Dispatch** one agent per agent-run probe (`subagent_type: "sparkle:research-deep-research-agent"`, `run_in_background: false`, `description: "SH · Deep research <probe_id> <work_slug>"`) (in the lane fan-out message when
   safe, or just after it), passing `work_slug`, `artifact_slug`, the probe
   (`probe_id`/`research_question`/`ambiguity_dimension`/`expected_output_shape`), `run_id`, `framing_sha`,
   `approved_depth`, `approved_lanes`, and the framing-brief path. The agent runs the academic→practitioner
   retrieval chain and writes its staging card to
   `.sparkle/research/<work_slug>-staging-DRP-00N-evidence-brief.md` with `source_tool: deep-research-agent`
   (shared-contract shape; per-source grades; no verdicts; DR synthesis capped at B) — *AC-VERIFY-6C*.
6. **Degrade, never block (AC-ERROR-4)**: if the agent exhausts its budget or its tools fail, it returns a
   `DEGRADED` card with partial findings; a failed probe never blocks Phase 2–4 — record the reason in
   provenance (`deep_research_probes_run` / `deep_research_probes_skipped`).

The Phase 4 artifact's `## Activated Lanes` lists each probe's gate disposition + run outcome
(COMPLETE/SKIPPED/DEGRADED/PENDING) — *AC-VERIFY-6A*. Both paths emit the same staging-card shape Phase 2
synthesis consumes; synthesis does not branch on probe path, only on card content + grades.

After Step 4 + Step 4b complete, CONTINUE to Step 5.

---

## Step 5: Phase 2 — Synthesis  (build Phase 3 — IMPLEMENTED)

Dispatch it (`subagent_type: "sparkle:research-synthesis-agent"`, `run_in_background: false`, `description: "OH · Research synthesis <work_slug>"`). If its model is unavailable, **STOP and tell the
user** — do not dispatch it on a weaker one. Synthesis assigns the verdicts the whole
research run is for, and a downgraded run returns verdicts that look identical and are not.
Waiting is cheap; a silently weaker decision surface is not. It reads
all lane cards + DRP staging cards + the framing brief + the shared contract, and writes the decision
surface into the artifact draft: `## Verdict Table` (tokens ∈ {ADOPT,BORROW,TRAP,DEFER} only — AC-VERIFY-2;
each rationale cites findings — AC-INTEGRATION-2), `## Knowns` / `## Unknowns → Path to Known`
(AC-VERIFY-3), `## Decision Register` (≥1 row per ADOPT — AC-VERIFY-9), `## Minimum Viable Experiments`
(≥1 per top-3 Unknown — AC-VERIFY-10); and it flags high-stakes ADOPTs (≤3) to
`.sparkle/research/<work_slug>-decisions-pending.md`. The **ADOPT evidence gate** (≥1 A or ≥2 independent
B — AC-VERIFY-8) is enforced **excluding** `OUT-OF-WINDOW`/`[SOURCE UNVERIFIED]` rows (contract guard).

## Step 6: Phase 3 — Adversarial + Phase 3b first-principles + peer-review  (build Phase 3 — IMPLEMENTED)

Run the passes that apply; all are evidence-anchored and **procedurally independent** (they read the
staging file / draft surface, not the synthesis agent's reasoning):

1. **Adversarial (Phase 3)** — for each high-stakes ADOPT in `decisions-pending.md`, dispatch one
   agent (`subagent_type: "sparkle:research-adversarial-agent"`, `run_in_background: false`, `description: "OH · Challenge ADOPT <n> <work_slug>"`) (≤3; batch if more, noting it), each on its entry index, in one message.
   Each returns **Upheld** / **Revised** and appends a `### Challenge:` block to `## Adversarial Challenges`
   — a refutation exists for **every** high-stakes ADOPT (AC-VERIFY-4); fresh instance + file handoff +
   evidence anchor (AC-VERIFY-4A). **AC-RISK-1**: a `Revised`/hard-reject disposition means that ADOPT
   **cannot** be written unchanged — it becomes BORROW/TRAP/DEFER, or is surfaced at the Phase 4 gate as an
   explicit human override. Skip entirely if 0 high-stakes ADOPTs ("Adversarial: 0 challenges").
2. **First-principles (Phase 3b)** — dispatch it (`subagent_type: "sparkle:research-first-principles-review"`, `run_in_background: false`, `description: "OH · First-principles review <work_slug>"`) over the recommendation
   surface; it writes `## First-Principles Review` (Earned/Revised/Unsupported). Any **Unsupported**
   assumption under an ADOPT is surfaced at the Phase 4 gate.
3. **Peer-review** — for any **academic ADOPT** (resting on Academic-lane A-grade evidence), apply the
   `peer-review` skill (novelty, method, validity, reproducibility, related-work, overclaiming) before the
   artifact is written. A FATAL/overclaiming finding feeds AC-RISK-1 like an adversarial reject.
   **Graceful degradation** — if the `peer-review` skill is **not installed**, an academic ADOPT cannot be
   ratified: **demote it to DEFER** (Path to Known: "run peer-review on the academic claim") OR hold it as
   an explicit `## Phase 4 Overrides` item the human must accept. Record the missing-skill gap in
   provenance. Never let an unreviewed academic ADOPT stand silently.

### Step 6.5 — Verdict-merge reconciliation  (HARD — AC-RISK-1)

Before Step 7, reconcile every pass-1–3 disposition into the **draft verdict surface** — this is the
single point that guarantees no review is lost:

- An adversarial **Revised** (or peer-review **FATAL**/overclaiming) disposition MUST either **(a)** rewrite
  the verdict cell to its `required_revision` (BORROW/TRAP/DEFER) — the cell stays a **bare canonical
  token**, with the override/status note (e.g. "held as Override OV-2") in the Rationale or the Overrides
  block, never inside the cell — updating the rationale to cite the disqualifier, **or (b)** create a
  visible row in a `## Phase 4 Overrides` block that the human must
  **explicitly accept** at the Phase 4 gate. **The final artifact must never contain an unchanged ADOPT
  after a Revised / hard-reject / FATAL disposition** (no silent ADOPT).
- A first-principles **Unsupported** assumption under an ADOPT is added to `## Phase 4 Overrides` too.
- Hold the reconciliation (verdicts changed; overrides pending) for Step 7, then CONTINUE.

## Step 7: Phase 4 — Human Gate #2 + Artifact write + handoff  (build Phase 4 — IMPLEMENTED)

### Step 7a — Human Gate #2 (AC-ASYNC-2)

Present a structured summary **before writing anything**:
- Verdict counts by token: `ADOPT: N · BORROW: N · TRAP: N · DEFER: N` (post-Step-6.5 reconciled).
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

### Step 7b — Write the artifact (option A or B)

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

### Step 7c — Option A handoff (AC-ASYNC-4)

On **option A** only, after Step 7b has written the artifact, write the handoff yourself — no agent:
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
2. **Carry the post-review (Step 6.5 reconciled) verdicts verbatim**, including demotions: a DEFER that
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

## Model Routing (tiered; overridable)

| Phase | Default model | Override |
|-------|---------------|----------|
| 0 Framing, 1 Lenses | Sonnet | `sparkle-config.md` § Research |
| 2 Synthesis, 3 Adversarial | Opus | same |

**There is no automatic downgrade.** If a phase's model is unavailable, STOP and tell the
user, and re-run the research when the model is back (Step 1.5 moves the partial run aside). Phases 2 and
3 assign the verdicts and then try to refute them — a weaker model produces output in the
same shape, so a downgrade is invisible at the point where it matters most. Only an
explicit override in `sparkle-config.md` changes a phase's model.

## Usage

```
/sparkle:spec <work-slug>                     # research run scoped to an existing task file
/sparkle:spec <topic-slug> --topic            # ad-hoc research on a free topic
/sparkle:spec <work-slug> --mode architecture # force a mode (depth/lane preset); classifier still runs
```