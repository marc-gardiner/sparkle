# Evidence brief Contract — shared output schema for the research stage of `/sparkle:spec`, Phase 1 lane agents

Every Phase 1 research lane (the web lanes run by `research-lane-agent`: academic, OSS/production,
practitioner discourse and official docs; the codebase lane run by the built-in `Explore` agent) and
the Phase 1b deep-research paths emit an **evidence brief** in this exact shape. The Phase 2 synthesis agent
parses these cards deterministically, so the schema is binding — a lane may *add*
lane-specific sections but must never rename, drop, or reorder the required ones.

> Lanes **retrieve and grade**; they do **not** adjudicate. A lane never assigns a **final verdict** —
> `ADOPT`/`BORROW`/`TRAP`/`DEFER` *as a verdict* belong to Phase 2 synthesis only. A lane surfaces
> evidence (graded), **TRAP *candidates*** (flagged pitfalls in `### TRAP Candidates`), and open
> questions. The phrase "TRAP candidate" is allowed (it is flagged evidence, not a ruling); a bare
> `TRAP` (or `ADOPT`/`BORROW`/`DEFER`) verdict cell is not.

---

## Required card shape

```markdown
## Evidence brief: <Lane Name>
**Work slug**: <work_slug>   |   **Status**: COMPLETE | DEGRADED | EMPTY
**run_id**: <orchestrator-assigned id for this research run>
**framing_sha**: <short hash of the Phase 0 framing brief at fan-out time>
**approved_depth**: light | standard | deep
**approved_lanes**: <comma-separated lanes approved at Gate #1>
**MCP used**: <server-name> | FALLBACK (WebSearch/WebFetch)
**mcp_servers_available**: <comma-separated detected servers, or "none">
**fallback_used**: yes | no
**Sources consulted**: <N>

### Findings
| Source | Type | Evidence Grade | Key Finding | Implications |
|--------|------|----------------|-------------|--------------|
| <name + link/path> | <paper/repo/doc/post/code> | A\|B\|C\|D | <one line> | <one line> |

### TRAP Candidates
<!-- sources/findings suggesting a disqualifying pitfall — one line each; flagged, NOT adjudicated. "none" if none. -->

### Open Questions
<!-- questions this lane raised but could not answer — each becomes a candidate Unknown. "none" if none. -->
```

Lanes append their lane-specific section(s) AFTER `### Open Questions` (e.g. Academic →
`### Papers Found`; OSS → `### Libraries/Repos Evaluated`; Docs → `### API Constraints`;
Practitioner → `### Operational Pitfalls`; Codebase → `### Existing Patterns` + `### Compatibility Constraints`).

---

## Evidence-grade rubric (A/B/C/D) — assign per source row

| Grade | Meaning | Typical sources |
|-------|---------|-----------------|
| **A** | Authoritative / verifiable primary | Peer-reviewed papers, official docs/specs/changelogs, standards |
| **B** | Reputable, maintained, named-attribution | Actively-maintained OSS with adoption signal, named-org engineering blogs, production codebases |
| **C** | Practitioner / anecdotal / single-source | HN/Reddit/forum posts, personal blogs, dev.to/Medium/Substack |
| **D** | Unverified / marketing / hearsay | Vendor marketing, undated/unattributed claims, "various sources" |

Every Findings row carries exactly one grade and a traceable source (name + link or file:line) —
never "various sources suggest." Synthesis cannot weigh a claim it cannot trace. Grade caps the downstream verdict (Phase 2 enforces: ADOPT needs
≥1 A or ≥2 independent B; C alone never ADOPTs; D never supports a verdict alone).

### Source verifiability & recency (evidence-integrity guard)

- **A/B require a real, resolvable source you actually verified.** A citation you could not fetch/open,
  or that does not resolve, is capped at **C**; a future-dated, fabricated, or unresolvable identifier
  (e.g. an arXiv ID dated after today) is **D or dropped** — never A/B. Mark any unconfirmed citation
  `[SOURCE UNVERIFIED]`.
- **Out-of-window sources** (when the research question specifies a date range): record them but mark
  them `OUT-OF-WINDOW` in Implications and route the dependent claim to `### Open Questions`.
- **Excluded from the ADOPT gate**: a row flagged `OUT-OF-WINDOW` or `[SOURCE UNVERIFIED]` can **never**
  be one of the A/B sources that satisfies the ADOPT evidence gate, regardless of its nominal grade.
  Phase 2 synthesis skips such rows when counting A/B sources for the gate.

## Status rule

- **COMPLETE** — the lane ran its tool/fallback chain and produced graded findings.
- **DEGRADED** — primary MCP absent or a step failed; the lane ran on fallback with reduced
  coverage. Set `fallback_used: yes` and note the degradation in Implications.
- **EMPTY** — no relevant sources found (valid result; not a failure). Findings table may be empty;
  Open Questions should explain the gap.

A lane **never hard-fails the research run** — missing tools degrade to fallback or EMPTY (Degrade Gracefully).

## Persistence

Each lane writes its card to `.sparkle/research/<work_slug>-<lane>-card.md` and returns a
distilled summary (status, sources_consulted, #TRAP candidates, fallback_used) to the orchestrator —
not the full card (token efficiency; the orchestrator does not inline card bodies). The one exception
is the codebase lane: it runs on the read-only built-in `Explore` agent, which cannot write files, so it
returns the card and the `/sparkle:spec` session writes it unchanged.

## Card identity & reuse (interrupted-run safety)

The header identity fields make a card safe to reuse across an *interrupted/resumed* run and unsafe
to reuse across a *changed* one:

- `run_id` — assigned by the orchestrator at Gate #1 approval (e.g. `<YYYYMMDD>-<framing_sha>`).
- `framing_sha` — short hash of the Phase 0 framing brief at fan-out time.
- `approved_depth`, `approved_lanes` — the set the human approved at Gate #1.

**Reuse rule (AC-ASYNC-3)**: a previously-written card may be reused **only if** its `framing_sha`,
`approved_depth`, **and** `approved_lanes` all match the current run. Any mismatch (the framing brief
changed, the human re-scoped depth/lanes, or it is a different run) makes the card **stale** — it is
ignored and the lane is re-dispatched. A card with `Status` other than COMPLETE/EMPTY is also never
reused. This prevents a later research run on the same work slug from silently consuming a stale card.

## Provenance fields the orchestrator collects (for the Phase 4 artifact)

`connectors_available`, `connectors_used` (per lane, incl. fallback), `practitioner_sources_queried`,
and per-lane `Status`. Lanes must surface these in the card header so synthesis/provenance can roll them up.