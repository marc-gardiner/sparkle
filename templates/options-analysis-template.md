---
work_slug: <work-slug>
artifact_slug: <artifact-slug>
run_date: <YYYY-MM-DD>
model: <problem framing and fan-out on Sonnet; synthesis and the adversarial pass on Opus | degraded: Sonnet (<reason>)>
angles_activated: [<lane>, ...]
mcp_servers_available: [<server>, ...]   # [] if none
fallback_used: <true|false>
status: <draft|approved>
---

# Options Analysis: <work title> (<work-slug>)

**Research Mode**: <landscape|architecture|build-vs-buy|evaluation|implementation-scope|deep|auto>  |  **Research Depth**: <light|standard|deep>
**Immutable after approval**: yes — re-run uses a new artifact slug or `-v2` suffix.

<!--
  Canonical options analysis for the research stage of /sparkle:spec. The YAML preamble above is the provenance header:
  the first lines carry work_slug/artifact_slug/run_date/model/angles_activated/mcp_servers_available/
  fallback_used so a future /sparkle:spec can confirm the analysis is current. Do NOT auto-write to
  profile.md — use Pattern Candidates + the promotion gate. The 14 `##` sections below appear in
  the required order; `## Findings by Angle` is an additional evidence section.
-->

## Research Objectives
<!-- Problem framing — 2–4 bullets: what must be true/known for implementation to succeed -->

## Research Questions
<!-- Problem framing — 3–5 specific, answerable questions tied to objectives -->

## Ambiguity Profile

| Dimension | Level | Key Questions |
|-----------|-------|---------------|
| Requirements | | |
| Technical feasibility | | |
| Existing-solutions | | |
| Architecture | | |
| Data/evaluation | | |
| Integration/codebase | | |
| Effort-estimation | | |
| Safety/compliance | | |

## Activated Lanes

| Lane | Status | MCP / Fallback |
|------|--------|----------------|
| Academic / SOTA | ACTIVATE / SKIP | |
| OSS / Production | ACTIVATE / SKIP | |
| Practitioner Discourse | ACTIVATE / SKIP | |
| Official Docs | ACTIVATE / SKIP | |
| Internal / Codebase | ACTIVATE / SKIP | |

### Deep Research Probes (optional, 0–3)

| Probe ID | Question (summary) | Dimension | Gate | Run mode | Status | Source tool |
|----------|-------------------|-----------|------|----------|--------|-------------|
| DRP-001 | | | approve / skip / narrow | human-assist / agent-run / skipped | PENDING / COMPLETE / SKIPPED / DEGRADED | deep-research-human / deep-research-agent |

## Findings by Angle
<!--
  Consolidate each activated lane's + DRP's graded findings here. EVERY finding cites a
  NAMED primary source (URL, paper title+authors, repo path, registry name, doc page) — never "various
  sources" / "common practice". Any finding without a primary source is marked [SOURCE UNVERIFIED].
-->

| Angle | Source (named) | Grade | Finding | Flags |
|-------|----------------|-------|---------|-------|
| <lane/DRP> | <URL / paper / repo / doc> | A/B/C/D | <one line> | OUT-OF-WINDOW / [SOURCE UNVERIFIED] / — |

## Verdict Table

| Entity | Evidence Grade | Verdict | Source Lanes | Rationale (cites findings; pitfall if TRAP) |
|--------|---------------|---------|--------------|---------------------------------------------|
| | A/B/C/D | ADOPT/BORROW/TRAP/DEFER | | |

<!-- The Verdict cell is a BARE canonical token only — no parentheticals / status / override
     notes (e.g. "(held as Override OV-2)"). Put any such annotation in the Rationale or the Provenance
     "Overrides accepted" field, never in the Verdict cell. -->

<!-- Verdicts reflect the post-review reconciled surface (verdict-merge reconciliation): any adversarial Revised / peer-review
     FATAL / first-principles Unsupported-under-ADOPT has already rewritten the cell or been resolved as a
     human override at the write-up gate. No unchanged ADOPT survives a hard-reject disposition. -->

## Decision Register
<!-- One row per ADOPT; BORROW/DEFER only when binding. DR-IDs are stable for downstream traceability. -->

| DR-ID | Decision | Evidence Basis | Grade | Reversibility | Owner | Dependencies | Risks/Caveats |
|-------|----------|---------------|-------|---------------|-------|--------------|---------------|
| DR-001 | | | | one-way / two-way | | | |

## Adversarial Challenges

| Entity | Challenge Summary | Outcome (Upheld/Revised) | Final Verdict |
|--------|------------------|--------------------------|---------------|
| | | | |

## First-Principles Review

| Target | Fragment tags | Reconstruction | Disposition (Earned/Revised/Unsupported) |
|--------|---------------|----------------|------------------------------------------|
| | PROVEN/PROVABLE/STIPULATED/ASSUMED | | |

## Knowns

- <claim> — <named source(s)> [grade] <caveat if any>

## Unknowns → Path to Known

- <unknown> — [RESEARCH|PROTOTYPE|BENCHMARK|DECISION] <one-line action>

## Minimum Viable Experiments

| MVE-ID | Unknown Targeted | Experiment Type | Minimum Setup | Expected Signal | Effort | Converts to Known If |
|--------|-----------------|----------------|---------------|-----------------|--------|---------------------|
| MVE-001 | | code spike / benchmark / user test / literature review / prototype | | | S/M/L | |

## Recommended Next Steps

1. <highest-leverage action grounded in ADOPT/BORROW verdicts>
2. <action to resolve the most critical Unknown>
3. <action — e.g., proceed to /sparkle:spec, or re-run a narrowed question>

## Pattern Candidates
<!-- Reusable ideas surfaced by this research run. NOT promoted to profile.md automatically — see the
     Decision Durability Contract. Leave present; use "None identified" if empty. -->

| PC-ID | Pattern | Evidence | Scope | Confidence | Promotion Condition |
|-------|---------|----------|-------|------------|-------------------|
| PC-001 | | | | high/medium/low | promote after build phase N + human approval |

## Provenance

**Work slug**: <work-slug>  |  **Artifact slug**: <artifact-slug>  |  **Run Date**: <date>  |  **Human gate**: <APPROVE|REVISE|DISCARD> (<A/B/C>)
**Model Tiers**: problem framing and fan-out on Sonnet, synthesis and the adversarial pass on Opus (or: degraded to Sonnet — <reason>)
**MCP Available**: [list or empty]  |  **Fallback Used**: true | false
**Lanes Activated**: [list]  |  **Lanes Skipped**: [list with reasons]
**Deep Research Probes**: [DRP-IDs run/skipped]  |  **DR run mode**: [human-assist / agent-run / none]
**Adversarial**: <N run · Upheld X · Revised Y>  |  **First-principles**: <earned/revised/unsupported counts>  |  **Peer-review**: <run | skipped-skill-absent>
**Review contract**: <none | REVISE with blocker ids | RERUN lanes>  |  **Overrides accepted**: [OV-IDs or none]