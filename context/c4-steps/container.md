### Container Level

#### Glob Infrastructure-as-Code (IaC) Files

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

#### Dispatch c4-container Master Agent

Skip if:
- No component changes in this run AND
- No deployment-def changes (compare deployment-def file hashes to manifest's tracked-inputs section) AND
- `--refresh-from` is not `container` or earlier.

Otherwise dispatch via Task tool. This single dispatch produces TWO files (lean index + relationships diagram):

- `subagent_type: "sparkle:c4-container-agent"`
- `model: "sonnet"`
- `description: "SH · C4 container master synthesis"`
- the prompt includes (the agent has no other source for these):
  1. **IaC adapter rules**: read `${CLAUDE_PLUGIN_ROOT}/context/c4-iac-adapters.md` (REQUIRED — defines recognition rules, resource taxonomy, image-cross-reference rules)
  2. **External-integration discovery rules**: read `${CLAUDE_PLUGIN_ROOT}/context/c4-external-integrations.md` (REQUIRED — discovery sources including profile.md § External systems and § Architecture, plus non-API patterns: message bus, webhooks, event sources, OAuth/OIDC, file transfer; Material-Change Taxonomy; USER-MANAGED markers spec)
  3. Mode: `master`
  4. All per-component doc paths
  5. **IaC file inventory grouped by adapter type** (from the grouped glob results of Glob Infrastructure-as-Code (IaC) Files — Terraform files, K8s manifests, Dockerfiles, CI workflows, Helm charts, etc.)
  6. The profile sections the agent reads, printed by `scripts/profile-check.sh --print architecture,layout,commands,personas,external-systems,stack` (§ External systems and § Personas highlighted as the canonical sources; a question with no section prints nothing)
  7. Approval flags: `accept_all = <bool>`, `reject_all = <bool>` (from `--accept-all` / `--reject-all` / default-interactive)
  8. Output paths (TWO files):
     - `.sparkle/c4/c4-container.md` (master index — one-line-per-container table with IaC Resource column)
     - `.sparkle/c4/c4-container-relationships.md` (system-wide diagram + cross-container matrix + external-system edges + boundary infrastructure)
  9. Run metadata
  10. Template paths:
     - `${CLAUDE_PLUGIN_ROOT}/templates/c4-container-master-template.md`
     - `${CLAUDE_PLUGIN_ROOT}/templates/c4-container-relationships-template.md`

When its completion notification arrives, parse the `C4-CONTAINER STATUS` line for:
- Status: `COMPLETE | APPROVAL_REQUIRED | APPROVAL_DEFERRED | WROTE_WITH_OVERRIDES`
- Inventory rows (Compute / Stateful / Messaging / Inferred) — used in Per-Container Detail Docs to dispatch one per-container detail per row
- Component → container mapping — used in Per-Container Detail Docs to pass each per-container the right component subset
- Boundary Infrastructure list — used in Update Manifest + Write c4-index.md to persist into the manifest
- Image-trace results — used in Verification to cross-check via the verifier

Capture the inventory and boundary tables from the agent's structured output. The orchestrator persists these to the manifest in Update Manifest + Write c4-index.md (the agent does NOT write to `c4-manifest.md` directly).

**Approval gate handling** (when status is `APPROVAL_REQUIRED`):

The agent has written proposed content to `c4-container.md.proposed.md` and/or `c4-container-relationships.md.proposed.md`, and a diff report to the matching `.pending-approval.md` files. The original files are untouched.

Run the **Approval Gate Sub-Procedure** (defined in §Approval Gate below). When the user approves, rename `.proposed.md` → original; delete `.pending-approval.md`. When the user rejects, delete both `.proposed.md` and `.pending-approval.md` and proceed with the existing originals.

When status is `APPROVAL_DEFERRED` (set by `--reject-all`): the orchestrator does NOT prompt; the proposed and diff files persist. the completion report tells the user where to find them.

When status is `WROTE_WITH_OVERRIDES` (set by `--accept-all`): log to the run report; no prompting.

#### Glossary Aggregation

Pre-dispatch:

Compute the current input hash deterministically — the orchestrator runs
`bash ${CLAUDE_PLUGIN_ROOT}/scripts/glossary-hash.sh <worktree-path>` itself
(the aggregator has no Bash tool and never computes this value). This is the
one canonical hash definition — `/sparkle:doctor`'s `glossary-staleness` check runs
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
- the prompt includes (the agent has no other source for these):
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

When its completion notification arrives, parse the `C4-GLOSSARY-AGGREGATOR STATUS` line for:
- Status: `COMPLETE | PENDING_AMBIGUITY_REVIEW | COMPLETE_WITH_OVERRIDES | ABORTED`
- Input hash (persisted to manifest)
- Counters: per-category counts, canonical total, pending ambiguities, carryover-ratified ambiguities, variants-changed ambiguities, bounded-context exclusions

The orchestrator persists these counters to the manifest's `## Glossary Entry` AUTO-MANAGED block in the Manifest Update.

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

For `[D]Defer`: the file remains in `PENDING_AMBIGUITY_REVIEW` status; the completion report lists the file for follow-up.

**Failure handling**:
- If status is `ABORTED`: log reason; skip the effect of Glossary Aggregation (no glossary file changes); surface in the completion report; continue with the rest of the run.

#### Per-Container Detail Docs (Always-On)

For **every** container in the inventory (including managed/external resources with no source code AND inferred containers), dispatch a per-container c4-container agent in `per-container` mode. There is no minimum-component threshold — even zero-component containers (managed databases, queues, caches) get their own detail file.

Dispatch in parallel batches within a single assistant message (cap at 8 concurrent dispatches), each with `subagent_type: "sparkle:c4-container-agent"`, `model: "sonnet"` and `description: "SH · C4 container detail: <name>"`. Each dispatch's prompt includes the following, since the agent has no other source for them:
1. **External-integration discovery rules**: `${CLAUDE_PLUGIN_ROOT}/context/c4-external-integrations.md` (used by the c4-container agent's per-container User-edit detection and approval gate logic — Material-Change Taxonomy + USER-MANAGED markers spec)
2. Mode: `per-container`
3. Container name (humanized from inventory `resource_id`)
4. Sanitized filename slug
5. Constituent component doc paths (from the master pass's component → container map; may be empty for managed/external)
6. **Backing IaC declarations** — the inventory rows for this container with all secondary attribution:
   - Primary row: `{resource_id, type, class, iac_source.file, iac_source.line, image.string, image.trace, ports, runtime, replicas}`
   - Secondary rows: `{role: dockerfile|helm|kustomize|ci, file, ...}` — Dockerfile path (if image traced), Helm/Kustomize overlay paths (if any), CI workflow line (if image-emitter found)
7. Inferred-flag: `true | false` (carried through from inventory)
8. Approval flags: `accept_all = <bool>`, `reject_all = <bool>`
9. Output path: `.sparkle/c4/containers/c4-container-<sanitized-name>.md`
10. Run metadata
11. Template path: `${CLAUDE_PLUGIN_ROOT}/templates/c4-container-template.md`

All per-container dispatches were issued in one message; once every one's completion notification has arrived, verify each final output exists (either at the canonical path or as `.proposed.md` for any container with `APPROVAL_REQUIRED`).

**Approval gate handling**: aggregate all per-container statuses. For each container reporting `APPROVAL_REQUIRED`, run the Approval Gate Sub-Procedure (consolidated — present all containers' diffs in one prompt to avoid prompt fatigue). For containers reporting `APPROVAL_DEFERRED` or `WROTE_WITH_OVERRIDES`, log to the run report.

Update manifest's container-entries table with one row per container including its primary IaC resource_id and image-trace status. For containers whose final write was deferred, mark Status as `pending-approval` in the manifest until the user resolves.

