# Deep Research Pasteback — DRP-00N

<!--
  Human-assist path: paste Claude.ai Deep Research output here, set Status: COMPLETE, signal proceed.
  Agent path (v1.1b): research-deep-research-agent writes the staging evidence brief directly.
  The orchestrator normalizes either into a standard evidence brief (per the shared contract,
  ${CLAUDE_PLUGIN_ROOT}/context/evidence-brief-contract.md) before Phase 2 synthesis.
-->

**Work slug**: `<work-slug>`
**Artifact slug**: `<artifact-slug>`
**Probe ID**: `DRP-00N`
**Run mode**: `human-pasted` | `agent-run`
**Surface**: `claude.ai-deep-research` | `research-deep-research-agent`
**Run date**: `<YYYY-MM-DD>`
**Status**: `PENDING` | `COMPLETE` | `SKIPPED` | `DEGRADED`

## Probe question

> `<Same question as the matching *-prompt.md file>`

## Raw Deep Research Output

<!-- Paste the full Claude.ai Deep Research report below this comment. Leave empty until the chat-product step is done. -->

## Normalized Evidence brief

<!--
  Orchestrator (human-assist) or research-deep-research-agent (v1.1b) fills this block.
  It MUST conform to the shared evidence-brief contract (${CLAUDE_PLUGIN_ROOT}/context/evidence-brief-contract.md),
  including the identity header. Synthesis reads ONLY this section, and only when Status=COMPLETE.
-->

```markdown
## Evidence brief: Deep Research (DRP-00N)
**Work slug**: <work_slug>   |   **Status**: COMPLETE | DEGRADED | EMPTY
**run_id**: <current run_id>
**framing_sha**: <current framing_sha>
**approved_depth**: light | standard | deep
**approved_lanes**: <approved lanes for this run>
**MCP used**: N/A (chat product) | WebSearch/WebFetch chain
**mcp_servers_available**: none
**fallback_used**: yes
**Sources consulted**: <N>

### Findings
| Source | Type | Evidence Grade | Key Finding | Implications |
|--------|------|----------------|-------------|--------------|
| <name + URL/DOI> | paper/product/post/doc — `source_tool: deep-research-human` | A\|B\|C\|D | <one line> | <one line> |

### TRAP Candidates
<!-- disqualifying pitfalls surfaced by this probe — flagged, NOT adjudicated. "none" if none. -->

### Open Questions
<!-- unresolved after deep research. "none" if none. -->
```

## Evidence notes

- **Grade cap for unsourced DR synthesis**: B at best, often C until URLs verified (shared rubric).
- **ADOPT gate unchanged**: ≥1 A-grade or ≥2 independent B-grade sources (enforced at Phase 2 synthesis).
- **Peer-review still required** for academic/novelty ADOPTs — deep research finds prior art; it does not replace peer-review.
- **Identity fields** (`run_id`/`framing_sha`/`approved_depth`/`approved_lanes`) are copied from the current run so the staging card is reuse-safe like any lane card.

## Provenance (required)

| Field | Value |
|-------|-------|
| `deep_research_probes_run` | `DRP-00N` |
| `probe_approval_gate` | Phase 0 Gate #1 — approved / narrowed / skipped |
| `run_mode` | `human-pasted` \| `agent-run` |
| `surface` | `claude.ai-deep-research` \| `research-deep-research-agent` |
| `human_operator` | `<name or "self">` (human-pasted) |
| `agent_steps` | `<count>` (agent-run) |
