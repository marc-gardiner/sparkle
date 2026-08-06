# C4 Manifest

<!--
  This file is the source of truth for /sparkle:c4 idempotency. It tracks every
  source directory the c4-code agent has walked, along with a content hash and
  a pointer to its generated doc. The orchestrator reads this file on every run
  to decide which subtrees to re-walk.

  Hash semantics:
  - `content_hash` is sha-256 of the directory's file inventory line
    (relative file path + size + mtime, sorted) for files matching the include
    patterns. It is NOT a hash of file contents — that would be too expensive
    on large codebases. The included-files signature is sufficient to detect
    add/remove/modify events.
  - When a project is in a git repo with a clean working tree, the orchestrator
    MAY substitute the directory's git tree hash (`git ls-tree -r <commit> -- <dir>`)
    for a more deterministic signature. The chosen strategy is recorded in
    `hash_strategy` for each entry.

  Status semantics:
  - `up-to-date`: hash matches; doc exists; skip on next run
  - `dirty`: hash mismatched; queued for re-walk
  - `new`: directory discovered this run, no prior doc
  - `archived`: directory no longer exists in the source tree; doc moved to
    `archive/` for historical reference
-->

## Run Metadata

- **Plugin Version**: [version]
- **Last Run ID**: [run_id]
- **Last Run At**: [ISO 8601 timestamp]
- **Hash Strategy**: [git-tree | file-signature]
- **Scope**: [full | <path>]
- **Levels Built**: [code,component,container,context]
- **IaC Adapters Used**: [list — terraform, k8s, dockerfile, helm, ci-workflow, etc., or `none` if no IaC found]

## Counters

| Metric | Value |
|--------|-------|
| Directories walked this run | [N] |
| Directories reused from prior run | [N] |
| Directories archived this run | [N] |
| c4-code docs total | [N] |
| Components | [N] |
| Containers | [N] |
| IaC compute resources | [N] |
| IaC stateful resources | [N] |
| IaC messaging resources | [N] |
| IaC inferred containers (no backing) | [N] |
| Boundary resource types | [N] |
| Entities total | [N] |
| Entities persisted | [N] |
| Entities orphan (no container) | [N] |
| Lifecycle entries total | [N] |
| Lifecycle OWNS claims | [N] |
| Lifecycle CONTRIBUTES claims | [N] |
| Lifecycle CONSUMES claims | [N] |
| Lifecycle conflicts (CONFLICT severity) | [N] |
| Lifecycle orphans (writers but no OWNS) | [N] |
| Lifecycle leaks (CONSUMES claim but writes found) | [N] |
| Image-trace: traced | [N] |
| Image-trace: external | [N] |
| Image-trace: untraceable | [N] |

## Excluded Patterns

The following patterns are excluded from C4 walks (configurable via `/sparkle:c4 --exclude <pattern>`):

```
node_modules/
.git/
.venv/
venv/
__pycache__/
build/
dist/
out/
target/
.next/
.nuxt/
coverage/
.cache/
vendor/
```

## Code-Level Entries

<!-- AUTO-MANAGED: code-entries -->

| Directory | Hash Strategy | Content Hash | Last Walked | Status | Doc |
|-----------|--------------|--------------|-------------|--------|-----|
| (no entries yet) | | | | | |

<!-- /AUTO-MANAGED: code-entries -->

## Component-Level Entries

<!-- AUTO-MANAGED: component-entries -->

| Component | Constituent Code Docs | Lifecycle Hash | Last Synthesized | Status | Doc |
|-----------|----------------------|----------------|------------------|--------|-----|
| (no entries yet) | | | | | |

<!--
  Lifecycle Hash = sha256 of the concatenation of every constituent c4-code
  doc's Lifecycle Signals subsections (sorted by doc path), plus the per-entity
  USER-MANAGED `lifecycle-notes-*` block bodies preserved in the per-component
  doc (sorted by entity slug). When this hash is unchanged from the prior run
  AND every constituent code doc is up-to-date, the per-component lifecycle
  synthesis is skipped.
-->

<!-- /AUTO-MANAGED: component-entries -->

## Container-Level Entries

<!-- AUTO-MANAGED: container-entries -->

| Container | Class | Primary IaC Resource | Image Trace | Components | Last Synthesized | Status | Doc |
|-----------|-------|---------------------|-------------|------------|------------------|--------|-----|
| (no entries yet) | | | | | | | |

<!-- /AUTO-MANAGED: container-entries -->

## Entity-Aggregation Entry

<!--
  AUTO-MANAGED by the orchestrator after Step 5b.5 (entity aggregation).
  Records the last run of the c4-entity-aggregator agent and the input
  hash that gates re-dispatch. When the input_hash matches the prior
  run's value AND c4-entities.md exists, Step 5b.5 is skipped.

  input_hash = sha256(
    sorted(c4-code Entities sections) ⊕
    sorted(container inventory rows: resource_id + class) ⊕
    sorted(USER-MANAGED data-classification-overrides blocks)
  )
-->

<!-- AUTO-MANAGED: entity-aggregation-entry -->

| Last Run | Input Hash | Entities Total | Persisted | Orphan | Compliance Scope | Status | Doc |
|----------|-----------|---------------:|----------:|-------:|------------------|--------|-----|
| (not yet aggregated) | | | | | | | |

<!-- /AUTO-MANAGED: entity-aggregation-entry -->

## Glossary Entry

<!--
  AUTO-MANAGED by the orchestrator after Step 5b.7 (glossary aggregation).
  Records the last run of the c4-glossary-aggregator agent and the input
  hash that gates re-dispatch. When the terms_input_hash matches the prior
  run's value AND c4-glossary.md exists AND --refresh-from is not
  `glossary | component | code`, Step 5b.7 is skipped.

  terms_input_hash = sha256(
    sorted(c4-code-*.md Terms sections) ⊕
    sorted(c4-component-*.md Glossary sections, including USER-MANAGED
           bounded-context-exclusivity blocks)
  )
-->

<!-- AUTO-MANAGED: glossary-entry -->

| Field | Value |
|---|---|
| Last run | (not yet aggregated) |
| Terms input hash | |
| Status | |
| Canonical count | |
| Ambiguity count (pending) | |
| Ambiguity count (ratified this run via carryover) | |
| Bounded-context exclusions | |
| USER-MANAGED decisions carried over | |
| Doc path | memory-bank/c4/c4-glossary.md |

<!-- /AUTO-MANAGED: glossary-entry -->

## Infrastructure Resources (IaC Inventory)

<!--
  AUTO-MANAGED: produced by the c4-container agent's master pass and persisted
  by the orchestrator. The c4-verifier (iac mode) re-walks IaC files independently
  and cross-checks against this list — discrepancies surface as INVENTORY_DRIFT.

  Compute / Stateful / Messaging classifications follow the taxonomy in
  ${CLAUDE_PLUGIN_ROOT}/context/c4-iac-adapters.md.
-->

<!-- AUTO-MANAGED: iac-inventory -->

| Resource ID | Type | Class | IaC Source | Image / Runtime | Maps to Container | Status |
|-------------|------|-------|-----------|-----------------|-------------------|--------|
| (no entries yet) | | | | | | |

<!-- /AUTO-MANAGED: iac-inventory -->

## Pending Approvals

<!--
  Files where the c4-container or c4-context agent's regeneration would have
  removed or materially altered existing entries, and either (a) the user
  deferred a decision, or (b) /sparkle:c4 ran with --reject-all.

  The .proposed.md and .pending-approval.md files persist on disk until the
  user reconciles them manually (or reruns with --accept-all to override).

  Empty when no approvals are pending.
-->

<!-- AUTO-MANAGED: pending-approvals -->

| File | Proposed Content | Diff Report | Removals | Material Alterations | Reason |
|------|-----------------|-------------|---------:|---------------------:|--------|
| (none yet) | | | | | |

<!-- /AUTO-MANAGED: pending-approvals -->

## Boundary Infrastructure

<!--
  Non-container IaC resources counted at synthesis time. Informational; not
  used for verification gates. Useful for tracking the operational/security
  surface that surrounds the C4 containers.
-->

<!-- AUTO-MANAGED: boundary-infra -->

| Resource Type | Count | IaC Sources | Note |
|---------------|-------|-------------|------|
| (no entries yet) | | | |

<!-- /AUTO-MANAGED: boundary-infra -->

## Context Entry

<!-- AUTO-MANAGED: context-entry -->

| Last Synthesized | Status | Doc |
|------------------|--------|-----|
| (not yet synthesized) | | |

<!-- /AUTO-MANAGED: context-entry -->

## Inputs Tracked for Higher-Level Refresh

When any of the following inputs change, the orchestrator marks the corresponding higher-level doc as `dirty`:

| Input | Affects | Reason |
|-------|---------|--------|
| `memory-bank/productBrief.md` (personas, NFRs) | Context | Personas drive context-level diagrams |
| **All IaC files** (per the adapter glob in `${CLAUDE_PLUGIN_ROOT}/context/c4-iac-adapters.md`) | Container + IaC Inventory | Container topology = IaC inventory; any IaC change can add/remove/rename containers |
| `memory-bank/techContext.md` (component structure) | Container | Tech-stack mapping |
| Any constituent code-level entry | Component | Component is a synthesis of its code docs |
| Any constituent component | Container | Container groups components (and their per-component "Likely deployment" hints feed inferred-container detection) |
| Any constituent c4-code Entities section | Entity-Aggregation Entry | Entity rollup is regenerated when any source entity changes |
| Container inventory (resource_ids) | Entity-Aggregation Entry | Container_hint resolution depends on canonical inventory |
| Any constituent c4-code Lifecycle Signals subsection | Component (Entity Lifecycles) | Per-component lifecycle synthesis is regenerated when any source lifecycle signal changes |
| Any per-component Entity Lifecycles claim | Component master-index (cross-component-lifecycle-conflicts blocks) + verifier (lifecycle pass) | Cross-component reconciliation depends on the union of all per-component claims |