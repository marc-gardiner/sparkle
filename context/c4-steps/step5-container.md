### Step 5: Phase 3 — Container Level

#### Step 5a: Glob Infrastructure-as-Code (IaC) Files

The container agent will inventory every compute / stateful / messaging IaC resource and treat each one as a C4 container. Glob the repo for ALL supported IaC types per the recognition rules in `${CLAUDE_PLUGIN_ROOT}/context/c4-iac-adapters.md`.

```
# Container/runtime
Dockerfile*
**/Dockerfile*
**/Containerfile
**/docker-compose*.{yml,yaml}
**/compose*.{yml,yaml}

# K8s + overlays
k8s/**/*.{yaml,yml}
**/k8s/**/*.{yaml,yml}
manifests/**/*.{yaml,yml}
**/manifests/**/*.{yaml,yml}
deploy/**/*.{yaml,yml}
**/deploy/**/*.{yaml,yml}
**/Chart.yaml
**/templates/*.{yaml,yml}
**/kustomization.{yaml,yml}

# Cloud IaC
terraform/**/*.tf
**/terraform/**/*.tf
**/*.tf
**/*.tf.json
**/terragrunt.hcl
**/cdk.json
**/cdk.context.json
**/cdk.out/*.template.json
**/Pulumi.{yaml,yml}
**/Pulumi.*.{yaml,yml}
**/*.bicep
**/*.bicepparam
**/template.{yaml,yml,json}
**/sam.{yaml,yml}
**/.aws-sam/build/template.{yaml,yml}
**/cloudformation*.{yml,yaml,json}
**/cfn*.{yml,yaml,json}
**/*-stack.{yml,yaml,json}

# Serverless + PaaS
**/serverless.{yml,yaml,ts,js,json}
**/vercel.json
**/netlify.{toml,json}
**/Procfile
**/app.json
**/fly.toml
**/app.yaml
**/render.yaml
**/railway.{json,toml}
**/amplify.yml
**/amplify/backend/**/*.{json,yaml,yml}

# CI workflows (for image-source cross-reference, NOT containers themselves)
.github/workflows/*.{yml,yaml}
.gitlab-ci.yml
azure-pipelines.yml
buildspec.yml
Jenkinsfile
bitbucket-pipelines.yml
.circleci/config.yml
```

Apply manifest exclusions (no need to scan inside `node_modules/` etc.).

**Group results by adapter type** so the container agent can apply the recognition order from `c4-iac-adapters.md` (CI files first → Dockerfile → PaaS → K8s/Helm/Kustomize → SAM/CDK/CFN/Pulumi → Bicep → Terraform last). The orchestrator passes the grouped list as part of the dispatch context.

If zero IaC matches across all patterns: the c4-container agent falls back to component-deployment-hint inference (legacy mode). The verifier's `iac` mode reports `IaC_NOT_PRESENT` (not a failure).

#### Step 5b: Dispatch c4-container Master Agent

Skip if:
- No component changes in this run AND
- No deployment-def changes (compare deployment-def file hashes to manifest's tracked-inputs section) AND
- `--refresh-from` is not `container` or earlier.

Otherwise dispatch via Task tool. This single dispatch produces TWO files (lean index + relationships diagram):

- `subagent_type: "sparkle:c4-container-agent"`
- `model: "sonnet"`
- `description: "SH · C4 container master synthesis"`
- `run_in_background: false`
- prompt MUST include:
  1. **IaC adapter rules**: read `${CLAUDE_PLUGIN_ROOT}/context/c4-iac-adapters.md` (REQUIRED — defines recognition rules, resource taxonomy, image-cross-reference rules)
  2. **External-integration discovery rules**: read `${CLAUDE_PLUGIN_ROOT}/context/c4-external-integrations.md` (REQUIRED — discovery sources including profile.md § External systems and § Architecture, plus non-API patterns: message bus, webhooks, event sources, OAuth/OIDC, file transfer; Material-Change Taxonomy; USER-MANAGED markers spec)
  3. Mode: `master`
  4. All per-component doc paths
  5. **IaC file inventory grouped by adapter type** (from Step 5a's grouped glob results — Terraform files, K8s manifests, Dockerfiles, CI workflows, Helm charts, etc.)
  6. The profile sections the agent reads, printed by `scripts/profile-check.sh --print architecture,layout,commands,personas,external-systems,stack` (§ External systems and § Personas highlighted as the canonical sources; a question with no section prints nothing)
  7. Approval flags: `accept_all = <bool>`, `reject_all = <bool>` (from `--accept-all` / `--reject-all` / default-interactive)
  8. Output paths (TWO files):
     - `.sparkle/c4/c4-container.md` (master index — one-line-per-container table with IaC Resource column)
     - `.sparkle/c4/c4-container-relationships.md` (system-wide diagram + cross-container matrix + external-system edges + boundary infrastructure)
  9. Run metadata
  10. Template paths:
     - `${CLAUDE_PLUGIN_ROOT}/templates/c4-container-master-template.md`
     - `${CLAUDE_PLUGIN_ROOT}/templates/c4-container-relationships-template.md`

The dispatch returns synchronously — parse the `C4-CONTAINER STATUS` line for:
- Status: `COMPLETE | APPROVAL_REQUIRED | APPROVAL_DEFERRED | WROTE_WITH_OVERRIDES`
- Inventory rows (Compute / Stateful / Messaging / Inferred) — used in Step 5c to dispatch one per-container detail per row
- Component → container mapping — used in Step 5c to pass each per-container the right component subset
- Boundary Infrastructure list — used in Step 8 to persist into the manifest
- Image-trace results — used in Step 8.5 to cross-check via the verifier

Capture the inventory and boundary tables from the agent's structured output. The orchestrator persists these to the manifest in Step 8 (the agent does NOT write to `c4-manifest.md` directly).

**Approval gate handling** (when status is `APPROVAL_REQUIRED`):

The agent has written proposed content to `c4-container.md.proposed.md` and/or `c4-container-relationships.md.proposed.md`, and a diff report to the matching `.pending-approval.md` files. The original files are untouched.

Run the **Approval Gate Sub-Procedure** (defined in §Approval Gate below). When the user approves, rename `.proposed.md` → original; delete `.pending-approval.md`. When the user rejects, delete both `.proposed.md` and `.pending-approval.md` and proceed with the existing originals.

When status is `APPROVAL_DEFERRED` (set by `--reject-all`): the orchestrator does NOT prompt; the proposed and diff files persist. Step 9's report tells the user where to find them.

When status is `WROTE_WITH_OVERRIDES` (set by `--accept-all`): log to the run report; no prompting.

#### Step 5b.5: Entity Aggregation

Skip if:
- No code-level changes (no Entities-section content changed across c4-code-*.md) AND
- No container-level changes (container inventory rows unchanged from prior manifest) AND
- `--refresh-from` is not `code` | `component` | `container`.

Otherwise dispatch ONE c4-entity-aggregator agent via Task tool:

- `subagent_type: "sparkle:c4-entity-aggregator-agent"`
- `model: "haiku"`
- `description: "HM · C4 entity aggregation"`
- `run_in_background: false`
- prompt MUST include:
  1. All `.sparkle/c4/code/c4-code-*.md` paths (orchestrator pre-globs)
  2. Component map (from Step 4's manifest `component-entries`)
  3. Canonical container inventory (from Step 5b's structured return — list of `{resource_id, type, class, maps_to_container}` rows for Compute / Stateful / Messaging classes)
  4. Output path: `.sparkle/c4/c4-entities.md`
  5. Template path: `${CLAUDE_PLUGIN_ROOT}/templates/c4-entities-template.md`
  6. Manifest path: `.sparkle/c4/c4-manifest.md`
  7. Run metadata: `run_id`, plugin version, ISO 8601 timestamp

The dispatch returns synchronously — parse the `C4-ENTITY-AGGREGATOR STATUS` line for:
- Status: `COMPLETE | ABORTED`
- Input hash (used to gate next-run dispatch)
- Entity counts (total / persisted / orphan)
- Aggregate-root count
- Cross-container reference count
- PII / sensitive attribute counts
- Overrides applied count
- Detected compliance scope

The orchestrator persists these counters to the manifest's entity-aggregation-entry block in Step 8a. If status is `ABORTED`, log the reason in the run report; the per-container detail dispatches in Step 5c proceed with empty entity lists per container.

Verify `.sparkle/c4/c4-entities.md` exists on disk before proceeding.

**Failure handling**:

- If the agent times out: mark the run's entity-aggregation status as `failed` in the manifest; per-container dispatches proceed with empty entity lists; surface the failure in Step 9's report so the user can rerun `/sparkle:c4 --levels container` to retry.

#### Step 5b.7: Glossary Aggregation

Pre-dispatch:

Compute the current input hash deterministically — the orchestrator runs
`bash ${CLAUDE_PLUGIN_ROOT}/scripts/glossary-hash.sh <worktree-path>` itself
(the aggregator has no Bash tool and never computes this value). This is the
one canonical hash definition — `/sparkle:doctor`'s C14 staleness check runs
the identical script, so the two can never independently drift.

Skip if:
- `--no-glossary` is set, OR
- The freshly-computed hash equals the manifest's prior `terms_input_hash` AND `--refresh-from` is not `code | component | glossary`.

`--refresh-from glossary` forces dispatch even when the input hash is unchanged (useful after the user fills in ambiguity decisions).

The orchestrator reads `profile.md § Personas` (`scripts/profile-check.sh --print personas`; nothing prints when the profile has no Personas section) and extracts the slug/identifier of each persona. The orchestrator does this read so the dispatched agent stays locality-bound to `.sparkle/c4/`. Pass `[]` when nothing printed.

Dispatch ONE c4-glossary-aggregator agent via Task tool:

- `subagent_type: "sparkle:c4-glossary-aggregator-agent"`
- `model: "haiku"`
- `description: "HM · C4 glossary aggregation"`
- `run_in_background: false`
- prompt MUST include:
  1. Run metadata: `run_id`, plugin version, ISO 8601 timestamp
  2. c4-code doc paths — pre-globbed by the orchestrator
  3. c4-component doc paths — pre-globbed
  4. **Persona slugs** — extracted by the orchestrator from `profile.md § Personas` (orchestrator does the read; passes only the slugs to preserve agent locality). Pass empty array if the profile has no Personas section.
  5. Prior glossary path: `.sparkle/c4/c4-glossary.md` (the agent reads if exists)
  6. Output path: `.sparkle/c4/c4-glossary.md`
  7. Template path: `${CLAUDE_PLUGIN_ROOT}/templates/c4-glossary-template.md`
  8. Manifest path: `.sparkle/c4/c4-manifest.md`
  9. Approval flags: `accept_all = <bool>`, `reject_all = <bool>` (from `--accept-all` / `--reject-all` / default-interactive)
  10. Terms input hash: the value computed pre-dispatch, above

The dispatch returns synchronously — parse the `C4-GLOSSARY-AGGREGATOR STATUS` line for:
- Status: `COMPLETE | PENDING_AMBIGUITY_REVIEW | COMPLETE_WITH_OVERRIDES | ABORTED`
- Input hash (persisted to manifest)
- Counters: per-category counts, canonical total, pending ambiguities, carryover-ratified ambiguities, variants-changed ambiguities, bounded-context exclusions

The orchestrator persists these counters to the manifest's `## Glossary Entry` AUTO-MANAGED block in Step 8a.

**Approval gate handling** (when status is `PENDING_AMBIGUITY_REVIEW`):

The agent has written USER-MANAGED ambiguity blocks into the glossary file. Use the existing Approval Gate Sub-Procedure with these glossary-specific prompt extensions:

```
⚠ Approval required for glossary — N ambiguity cluster(s) need a decision.

  Each cluster represents possibly-synonymous terms used differently
  across components. Decisions are recorded in c4-glossary.md USER-MANAGED
  blocks and carried over to future runs.

  File: .sparkle/c4/c4-glossary.md (§ Ambiguities Requiring Review)

  Choose:
    [A] Accept all suggested canonicals (write decisions; aggregator re-runs)
    [I] Inspect (display each ambiguity block inline)
    [P] Per-cluster (prompt me for each ambiguity individually)
    [D] Defer (keep PENDING_AMBIGUITY_REVIEW; user resolves manually later)
```

For `[A]Accept all`: the orchestrator fills the Decision line in each USER-MANAGED block with the suggested canonical (`[x] canonical=<Suggested>`), then re-dispatches the aggregator. Final status becomes `COMPLETE_WITH_OVERRIDES`.

For `[P]Per-cluster`: orchestrator iterates each block, prompts user with the suggestion + options, writes the chosen decision into the block, then re-dispatches.

For `[D]Defer`: the file remains in `PENDING_AMBIGUITY_REVIEW` status; Step 9's run report lists the file for follow-up.

**Failure handling**:
- If status is `ABORTED`: log reason; skip Step 5b.7 effect (no glossary file changes); surface in Step 9 report; continue with the rest of the run.

#### Step 5c: Per-Container Detail Docs (Always-On)

For **every** container in the inventory (including managed/external resources with no source code AND inferred containers), dispatch a per-container c4-container agent in `per-container` mode. There is no minimum-component threshold — even zero-component containers (managed databases, queues, caches) get their own detail file.

Dispatch in parallel batches within a single assistant message (cap at 8 concurrent dispatches), each with `subagent_type: "sparkle:c4-container-agent"`, `model: "sonnet"`, `run_in_background: false` and `description: "SH · C4 container detail: <name>"`. Each dispatch's prompt MUST include:
1. **External-integration discovery rules**: `${CLAUDE_PLUGIN_ROOT}/context/c4-external-integrations.md` (used by per-container Step 3.6 approval gate logic — Material-Change Taxonomy + USER-MANAGED markers spec)
2. Mode: `per-container`
3. Container name (humanized from inventory `resource_id`)
4. Sanitized filename slug
5. Constituent component doc paths (from the master pass's component → container map; may be empty for managed/external)
6. **Backing IaC declarations** — the inventory rows for this container with all secondary attribution:
   - Primary row: `{resource_id, type, class, iac_source.file, iac_source.line, image.string, image.trace, ports, runtime, replicas}`
   - Secondary rows: `{role: dockerfile|helm|kustomize|ci, file, ...}` — Dockerfile path (if image traced), Helm/Kustomize overlay paths (if any), CI workflow line (if image-emitter found)
7. Inferred-flag: `true | false` (carried through from inventory)
8. **Entity list for this container** — array of `{ entity_name, attribute_count, aggregate_root, compliance_scope, source_doc_path }` extracted by the orchestrator from `.sparkle/c4/c4-entities.md` for entities whose canonical container_hint resolves to this container's `resource_id`. May be `[]` when none. The orchestrator pre-extracts; do NOT pass the full c4-entities.md content.
9. Approval flags: `accept_all = <bool>`, `reject_all = <bool>`
10. Output path: `.sparkle/c4/containers/c4-container-<sanitized-name>.md`
11. Run metadata
12. Template path: `${CLAUDE_PLUGIN_ROOT}/templates/c4-container-template.md`

All per-container dispatches were issued `run_in_background: false` in one message, so they all return together in that turn — verify each final output exists (either at the canonical path or as `.proposed.md` for any container with `APPROVAL_REQUIRED`).

**Approval gate handling**: aggregate all per-container statuses. For each container reporting `APPROVAL_REQUIRED`, run the Approval Gate Sub-Procedure (consolidated — present all containers' diffs in one prompt to avoid prompt fatigue). For containers reporting `APPROVAL_DEFERRED` or `WROTE_WITH_OVERRIDES`, log to the run report.

Update manifest's container-entries table with one row per container including its primary IaC resource_id and image-trace status. For containers whose final write was deferred, mark Status as `pending-approval` in the manifest until the user resolves.

