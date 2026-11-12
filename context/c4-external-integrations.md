# C4 External Integrations — Discovery Sources & Patterns

This file defines what counts as an **external integration** at the C4 Container and Context levels, where to look for evidence of one, and how to recognize message-bus / webhook / event-source patterns that aren't captured by simple "this code calls an HTTP API" heuristics.

Loaded by:
- **c4-container agent** (master mode) — to assemble the External Systems / Cross-Container Communication Matrix and the External-System Edges table
- **`/sparkle:c4`'s context step** (`context/c4-steps/step6-context.md`) — to surface external systems in the System Context Diagram and the External Systems and Dependencies section

Both apply the same rules so the Container-level and Context-level views agree.

## What Counts As An "External Integration"

An external integration is **any data or control flow that crosses the system's ownership boundary**. Examples:

| Direction | Example | C4 Representation |
|-----------|---------|-------------------|
| Outbound API call | The system calls Stripe's REST API to create a charge | `System_Ext` (Stripe), edge: `Rel(api, stripe, "Calls", "REST")` |
| Inbound webhook | Stripe POSTs delivery events to `/webhooks/stripe` | `System_Ext` (Stripe), edge: `Rel(stripe, api, "Sends events", "Webhook")` |
| Outbound event publish | The system publishes to a Kafka cluster owned by a sister team | `System_Ext` (Sister-Team Kafka), edge: `Rel(api, sisterKafka, "Publishes", "Kafka")` |
| Inbound event subscribe | A Lambda is triggered by an SQS queue receiving messages from an external partner | `System_Ext` (Partner Producer), edge: `Rel(partner, queue, "Sends to")` + the queue is internal |
| Inbound file drop | A nightly SFTP drop from a vendor lands in S3 | `System_Ext` (Vendor SFTP), edge: `Rel(vendor, s3, "Uploads", "SFTP")` |
| Outbound webhook delivery | The system sends webhook events to user-configured URLs | `System_Ext` (User-Configured Endpoints), edge: `Rel(api, userWebhooks, "Delivers", "Webhook")` |
| Federated identity | OIDC/OAuth via a third-party IdP | `System_Ext` (Identity Provider), edge: `Rel(api, idp, "Validates tokens with", "OIDC")` |

**Not external** (handled at Container level, NOT as `System_Ext`):
- Calls to internal containers in the same system (these are `Rel` edges between `Container(...)` nodes, not `System_Ext`)
- The system's own database, cache, queue (`ContainerDb`, `Container_Queue` — internal containers)
- Boundary infrastructure (IAM, VPC, Route53) — never C4 representations

## Discovery Sources (in priority order)

When building or refreshing the external-integration list, look in these places. Earlier sources take precedence on conflicts.

### 1. `.sparkle/profile.md` § External systems

This is **the canonical user-curated list** (`scripts/profile-check.sh --print external-systems`; nothing prints when the profile has no such section). It should already contain external integrations the team intentionally documents. Pull every entry verbatim — name, type, integration type, criticality, owner, and the credential location when it names one.

Schema (template-driven):
- **External system name**
- **Integration type** (consumed | provided | bidirectional)
- **Protocol** (REST, GraphQL, gRPC, Webhook, Events, File transfer, etc.)
- **Owner** (team / vendor)

Treat any entry NOT detected elsewhere as authoritative — the user knows about it; the agents may not have evidence yet. Surface as `Source: profile.md` in the C4 docs.

### 2. `.sparkle/profile.md` § Architecture

Architectural-pattern descriptions of integrations, where the section holds any:
- **Type** (API, Event-driven, Batch)
- **Protocol** (HTTP, gRPC, Message Queue)
- **Direction** (Inbound, Outbound, Bidirectional)
- **Contract** (schema location)

Cross-reference each entry against § External systems. Add to the inventory if the pattern implies an external counterparty.

### 3. `.sparkle/profile.md` § Stack, and the project docs its `## Sources` table points at

The project's exposed APIs (which become INBOUND integration boundaries for external callers — programmatic personas) are described in the project's own docs. When `## Sources` names one for `architecture` or `stack`, read that doc for them.

### 4. Per-component docs (`.sparkle/c4/components/c4-component-<name>.md`) § Dependencies → External Systems

Component-level evidence: code-level imports, env-var usage, package dependencies. Often the most concrete — points at exact code locations.

### 5. IaC (per `c4-iac-adapters.md`)

Detect external integrations from IaC declarations directly:

**Cross-account messaging** (clear external-counterparty signal):
- AWS: `aws_sqs_queue_policy` allowing principals from a foreign account; `aws_sns_topic_policy` with cross-account subscribe; `aws_eventbridge_bus` with external sources or targets
- GCP: `google_pubsub_topic_iam_*` granting external project members; `google_pubsub_subscription` with `push_config.push_endpoint` pointing externally
- Azure: `azurerm_servicebus_namespace_authorization_rule` with shared keys distributed to external parties; `azurerm_eventhub_authorization_rule` with external SAS

**Webhook receivers in IaC**:
- API Gateway / HTTP routes named `/webhooks/*`, `/hooks/*`
- API Gateway integrations with explicit signature-verification authorizers
- Lambda functions with names containing `webhook`, `hook`, `callback`
- API Gateway endpoints with rate limiting tuned for inbound third-party traffic

**Event source mappings** (often internal-to-internal but worth noting):
- `aws_lambda_event_source_mapping` — Kinesis, DynamoDB streams, SQS, MSK
- AWS EventBridge rules with external sources (`event_bus_name = <partner-bus>`)
- Cloud Run / Cloud Functions with Pub/Sub triggers
- Azure Functions with EventGrid/EventHub triggers

**External-DNS / external-CNAME records**:
- `aws_route53_record` with `value` matching an external CNAME (e.g., `cname.partner.example.com`)
- These often represent external-service routing

**Federated identity / external IdP**:
- `aws_cognito_identity_provider` with `provider_type = "OIDC" | "SAML"` and a vendor name
- `azurerm_active_directory_domain_service` federated to a customer tenant
- OIDC issuer configurations pointing to external IdPs

### 6. Code-level patterns (read via per-component docs and CI workflow files)

**Outbound API client libraries** (package dependencies indicate likely external integration):

```
stripe, twilio, sendgrid, mailgun, postmark, resend
@octokit/rest, @octokit/webhooks, octokit, slack-sdk, @slack/web-api
@aws-sdk/client-*, aws-sdk, boto3 (when used for non-system-owned services)
@google-cloud/*, @azure/*
intercom-client, hubspot-api-client, salesforce-jsforce, zendesk-node-api
square, paypal-rest-sdk, braintree, plaid
algolia, elasticsearch (when external endpoint), pinecone-client
openai, anthropic, @anthropic-ai/sdk, @google/generative-ai, cohere-ai
```

A package name like `stripe` strongly implies a Stripe integration. Cross-check by looking for Stripe-specific env vars (`STRIPE_API_KEY`, `STRIPE_WEBHOOK_SECRET`) in the per-component docs' Constants/Configuration sections.

**Env var name patterns** (strong signals):

```
*_API_KEY, *_API_SECRET, *_API_BASE_URL, *_API_HOST
*_WEBHOOK_URL, *_WEBHOOK_SECRET, *_WEBHOOK_SIGNING_KEY
*_OAUTH_CLIENT_ID, *_OAUTH_CLIENT_SECRET, *_OIDC_ISSUER
*_SMTP_*, *_DATABASE_URL (when not the system's own DB), *_REDIS_URL (when shared cluster)
*_BOOTSTRAP_SERVERS, *_KAFKA_BROKERS (when external cluster)
```

The `*` prefix usually identifies the external service (`STRIPE_API_KEY` → Stripe). Map env vars to service names heuristically.

**Webhook handler routes** (code patterns):

```
/webhooks/<provider>          # generic: stripe, github, slack, twilio
/api/v1/webhooks/<provider>
/hooks/<provider>
/callbacks/<provider>          # OAuth callback handlers — often external IdP
```

Plus signature-verification calls:

```
stripe.webhooks.constructEvent(...)
crypto.timingSafeEqual(..., 'x-hub-signature-256')   # GitHub
slack-sign-secret verification
twilio.validateRequest(...)
```

**OAuth/OIDC callback routes**:

```
/auth/callback, /oauth/callback, /sso/callback, /oidc/callback
```

These imply an external IdP integration.

**Outbound webhook delivery code** (the system delivers events to user-configured URLs):
- A `webhooks` table in the schema (subscriptions)
- `delivery_attempts` / `webhook_deliveries` tables (delivery log)
- A worker / queue named `webhook-delivery` or similar

**File-based external integrations**:
- SFTP/FTP client libraries (`ssh2-sftp-client`, `paramiko`, `pysftp`)
- S3 buckets with CORS for external uploads (`aws_s3_bucket_cors_configuration` allowing external origins)
- S3 event notifications routed externally
- File-watcher / inbox-folder patterns

## Detection Algorithm

For each source above, the agents do the following on every run:

1. **Pull explicit lists from Sparkle context files first** (profile.md § External systems and § Architecture). These are user-curated and authoritative.
2. **Augment with per-component dependencies** (Dependencies → External Systems sections in each `c4-component-<name>.md`).
3. **Augment with IaC detections** (cross-account policies, webhook routes, event source mappings, external CNAMEs, federated IdPs).
4. **Augment with code-pattern detections** (package deps, env-var patterns, webhook handler routes, OAuth callbacks, outbound delivery code) — sourced from per-component docs.
5. **Deduplicate by canonical name**. When the same external service appears in multiple sources, merge fields and record `sources: [profile, iac, code]`.
6. **Classify each integration** by:
   - Direction (inbound | outbound | bidirectional)
   - Protocol (REST | GraphQL | gRPC | Webhook | Events / Pub-Sub | File transfer | OIDC | SAML)
   - Critical path (Yes — system fails without it | No — degraded mode possible)
7. **Surface inferred entries** (those without a profile.md backstop) with `Source: inferred` and a note inviting the user to add them to profile.md § External systems for canonical curation.

## Hand-Authored Content Preservation

Users may hand-add external integrations directly to C4 docs (most commonly `c4-context.md` and `c4-container-relationships.md`). The agents preserve these additions, because they are the only record of an integration the code does not show.

Two mechanisms work together:

### Mechanism 1: USER-MANAGED Markers (preferred)

Each generated C4 doc reserves a section between explicit markers:

```markdown
<!-- USER-MANAGED-START: additional-external-integrations -->

## Additional External Integrations (User-Managed)

<!--
  Hand-add external integrations the agents missed. Content between the
  USER-MANAGED markers is preserved verbatim across regenerations. The
  agents will NOT remove, alter, or reorder anything in this block.
-->

(empty by default — add hand-curated entries here)

<!-- USER-MANAGED-END: additional-external-integrations -->
```

When an agent regenerates the file, it:
1. Reads the existing file
2. Extracts every USER-MANAGED block by id
3. Substitutes the extracted blocks back into the new generation at the same location
4. Never inspects, dedupes, or alters their content

The marker id (`additional-external-integrations`) is the binding identifier. Each generated doc has 1-3 user-managed sections; the templates declare their ids.

### Mechanism 2: Approval Gate for Existing Auto-Managed Content

For content OUTSIDE user-managed markers, the agent compares the existing file against its proposed new content and identifies:

- **Removals** — entries present in the existing file but absent from the new generation
- **Material alterations** — entries present in both but with major-field changes (per the Material-Change Taxonomy below)

When either set is non-empty, the agent does NOT overwrite the file. Instead it:

1. Writes the proposed content to a sibling path: `<original>.proposed.md`
2. Writes a structured diff report to: `<original>.pending-approval.md`
3. Returns status `APPROVAL_REQUIRED` with summary counts

The orchestrator then prompts the user. On approval, the .proposed.md is renamed over the original; on rejection, both .proposed.md and .pending-approval.md are deleted and the original is preserved.

The `--accept-all` flag bypasses the prompt (CI-friendly); `--reject-all` always preserves the original (most conservative).

## Material-Change Taxonomy

Use this taxonomy to decide whether a field change is "material" (gates approval) or "minor" (proceeds without prompting).

### External System

| Field | Material? |
|-------|-----------|
| Name | Material (canonical id; renames reshape every reference) |
| Type (Database / API / Service / Queue / IdP / etc.) | Material |
| Integration Type / Protocol | Material |
| Direction (inbound / outbound / bidirectional) | Material |
| Critical Path? | Material |
| Source attribution (canonical / inferred) | Minor (informational) |
| Description | **Minor** (free-text edit) |
| Owner / vendor name | Minor |

### Container

| Field | Material? |
|-------|-----------|
| Name | Material |
| Class (Compute / Stateful / Messaging) | Material |
| Type (API / Database / Queue / etc.) | Material |
| Primary IaC Resource | Material |
| Tech (high-level) | Material (changing runtime) |
| Inferred? | Material |
| Image trace status | Material |
| Description | **Minor** |

### Persona

| Field | Material? |
|-------|-----------|
| Name | Material |
| Type (Human / Programmatic / External System) | Material |
| Source (canonical profile / inferred) | Minor (informational) |
| Goals / Description | **Minor** |

### Edge (relationship)

| Field | Material? |
|-------|-----------|
| Endpoints (from / to) | Material (re-wires the diagram) |
| Protocol | Material |
| Direction | Material |
| Pattern (sync / async) | Material |
| Description / Notes | **Minor** |

When in doubt, treat as **material** and let the user disambiguate.

## Cross-Reference Output

Both agents include a one-line provenance entry per external integration in their output:

`Source: profile.md § External systems; reinforced by IaC (terraform/integrations.tf:42)`

When an integration appears in only one source, the entry surfaces a Recommended-tier note inviting the user to canonicalize it in profile.md § External systems.
