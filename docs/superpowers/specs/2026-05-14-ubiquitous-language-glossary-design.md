# Spec: Ubiquitous Language Glossary in C4 (`c4-glossary.md` + Term Extraction)

**Date**: 2026-05-14
**Owner**: Mike Kazmier
**Status**: Draft (awaiting approval)
**Plugin version target**: next minor

## 1. Problem

The current `/sparkle-c4` pipeline documents code structure, components, containers, context, and (recently) domain entities — but it does NOT capture the **vocabulary** the codebase uses to describe these things. In brownfield codebases, naming drifts: one component calls something `Customer`, another `Subscriber`, a third `Client`; function names mix `cancelSubscription` with `cancelSub` with `terminateAccount`; status enums use `archived` in one place and `inactive` in another for the same concept.

Without a Ubiquitous Language Glossary the C4 docs (and any downstream workflow that produces new code, plans, or specs) cannot:

- Identify when two surface forms refer to the same domain concept
- Identify when one surface form is used for two different domain concepts in different bounded contexts
- Maintain naming consistency across roadmap entries, task descriptions, plans, designs, tests, and implementation
- Surface ambiguities to the user for ratification (DDD ubiquitous-language alignment)
- Cross-reference downstream commands (`/sparkle-roadmap`, `/sparkle-task`, `/sparkle-plan`, `/sparkle-creative`, `/sparkle-build`) against a single source of truth

The result today: each new task introduces fresh naming drift, and the C4 docs do not push back. The user manually polices vocabulary — or doesn't.

## 2. Goals & Non-Goals

### Goals

1. Extract domain terms at the c4-code level across five categories: `entity`, `action`, `qualifier`, `role`, `event`
2. Cluster terms at the component level into a bounded-context glossary (terms scoped to a component)
3. Aggregate component-level glossaries into a single system-wide `c4-glossary.md` (the "ubiquitous language")
4. Detect deviations: same term → different meanings; different terms → same meaning
5. Surface ambiguities via the existing approval-gate sub-procedure with USER-MANAGED carryover
6. Inject canonical naming as context into downstream commands (`/sparkle-roadmap`, `/sparkle-task`, `/sparkle-plan`, `/sparkle-creative`, `/sparkle-build`) and their dispatched sub-agents
7. Stay idempotent — re-runs only re-aggregate when code-level terms change, and respect prior user decisions
8. Respect bounded contexts — the same surface form can have different definitions in different components when the user explicitly marks it so

### Non-Goals

- NLP / embedding-based semantic clustering (purely lexical heuristics in v1: stems, Levenshtein, co-occurrence)
- Multilingual support (English heuristics only — matches existing PII heuristics)
- Hard-fail enforcement in downstream commands (soft flag only — agents flag new-term introductions, orchestrator surfaces to user)
- Automated source-code renaming / refactoring (deferred — could be a future `/sparkle-rename` or build-time feature)
- Cross-repo / multi-project glossary federation (single repo only)
- Glossary diffing across runs (deferred to a future feature)
- Synonym expansion via external dictionaries / thesauri

## 3. Architecture Overview

Three layers of work, mirroring the existing C4 bottom-up flow:

```
┌────────────────────────────────────────────────────────────────┐
│ c4-code agent (Haiku)  — Step 3.6 (new)                        │
│   Emits raw observations in `## Terms` section per c4-code-*.md│
└────────────────────────────────────────────────────────────────┘
        │
        ▼
┌────────────────────────────────────────────────────────────────┐
│ c4-component agent (Sonnet) — Step 5.7 (new, per-component)    │
│   Clusters local terms; emits `## Glossary (Bounded Context)`  │
│   section per c4-component-*.md                                │
└────────────────────────────────────────────────────────────────┘
        │
        ▼
┌────────────────────────────────────────────────────────────────┐
│ c4-glossary-aggregator agent (Haiku) — NEW                     │
│   Reads all code Terms + component Glossary sections + product │
│   Brief personas; clusters cross-component; chooses canonical  │
│   for high-confidence; flags ambiguities for medium-confidence;│
│   honors bounded-context exclusions; writes c4-glossary.md     │
└────────────────────────────────────────────────────────────────┘
        │
        ▼
┌────────────────────────────────────────────────────────────────┐
│ Downstream commands (sparkle-roadmap, -task, -plan, -creative,  │
│   -build) load Term Pack from c4-glossary.md + relevant        │
│   component glossaries; inject as Naming Conventions context   │
│   into dispatched agents; surface new-term introductions       │
│   back to the user.                                            │
└────────────────────────────────────────────────────────────────┘
```

This bottom-up flow is added inside `/sparkle-c4` as Step 5b.7 (after entity aggregation in Step 5b.5, before per-container detail in Step 5c). Per-component glossary synthesis happens inside the existing per-component step (Step 4b).

## 4. Term Taxonomy

Controlled vocabulary, five categories:

| Category | What | Source signals |
|---|---|---|
| `entity` | Nouns: things, objects, domain concepts | Class declarations, ORM models, type aliases, DTO/value-object classes, interface/struct declarations |
| `action` | Verbs: operations, activities, workflows | Function/method names (camelCase + snake_case roots), RPC operations (FastAPI route names, Express handler names, gRPC method names), CQRS command class names |
| `qualifier` | Adjectives: properties, states, modifiers | Enum values, status string literals, boolean flag names (`is_active`, `has_paid`) |
| `role` | Actors, personas, permissions | Role strings in role checks (`require_role("admin")`), permission constants, decorator args (`@requires_permission("billing.write")`), persona names from `productBrief.md § Key Personas` |
| `event` | Things that happen (domain events) | Event-bus emit names (per existing c4-code-agent Step 3.8.4), signal names, webhook names, outbox `event_type` literals |

### Stoplist (generic technical terms)

Standalone occurrences of these are skipped (compounds keep the meaningful prefix):
`manager`, `service`, `handler`, `controller`, `repository`, `factory`, `builder`, `util`, `utility`, `helper`, `client` (when in code context referring to HTTP client, not domain customer), `wrapper`, `provider`, `processor`, `runner`, `worker` (when alone).

Language built-ins are skipped (`int`, `str`, `list`, `dict`, `bool`, `string`, `boolean`, framework base classes like `BaseModel`, `Model`, `Schema`).

Single-letter or pure stop-word terms (`a`, `the`, `of`) are skipped.

The full stoplist lives in `context/c4-term-extraction.md` and is editable.

## 5. Storage Layers

### 5.1 Code level (in each `c4-code-*.md`)

New `## Terms` section emitted by `c4-code-agent` Step 3.6. Per category (only categories with at least one observation are rendered — skip empty categories):

```markdown
## Terms

<!--
  Auto-generated by the c4-code agent. Raw term observations for this
  directory — no clustering, no canonicalization. The c4-component agent
  and c4-glossary-aggregator do the synthesis.

  USER-MANAGED block at the end of this section captures directory-local
  terminology exclusions (terms that should NOT be merged with similar
  terms elsewhere).
-->

### Entities

| Term | Normalized | Singular | Stems | Frequency | First seen |
|---|---|---|---|---:|---|
| `Customer` | customer | customer | custom | 12 | [`models.py:42`](../../../apps/api/billing/models.py#L42) |
| `Subscription` | subscription | subscription | subscript | 8 | [`models.py:73`](../../../apps/api/billing/models.py#L73) |

### Actions

| Term | Normalized | Stems | Frequency | First seen |
|---|---|---|---:|---|
| `cancelSubscription` | cancelsubscription | cancel, subscript | 3 | [`handlers.py:14`](../../../apps/api/billing/handlers.py#L14) |

### Qualifiers

| Term | Normalized | Frequency | First seen |
|---|---|---:|---|
| `pending` | pending | 5 | [`handlers.py:22`](../../../apps/api/billing/handlers.py#L22) |
| `archived` | archived | 2 | [`models.py:91`](../../../apps/api/billing/models.py#L91) |

### Roles

| Term | Normalized | Frequency | First seen |
|---|---|---:|---|
| `billing_admin` | billingadmin | 1 | [`permissions.py:8`](../../../apps/api/billing/permissions.py#L8) |

### Events

| Term | Normalized | Frequency | First seen |
|---|---|---:|---|
| `SubscriptionCanceled` | subscriptioncanceled | 2 | [`handlers.py:31`](../../../apps/api/billing/handlers.py#L31) |

<!-- USER-MANAGED: term-exclusions -->
(none)
<!-- /USER-MANAGED: term-exclusions -->
```

USER-MANAGED exclusion syntax (one per line):

```
<term> → exclude (reason)
```

An excluded term is filtered out at aggregation — useful when a term is purely technical and not domain-meaningful in this directory (e.g., a `Cache` class that's a local LRU helper, not a domain concept).

### 5.2 Component level (in each `c4-component-*.md`)

New `## Glossary (Bounded Context)` section emitted by `c4-component-agent` Step 5.7:

```markdown
## Glossary (Bounded Context)

<!--
  Auto-generated by the c4-component agent. Local clustering of terms from
  constituent c4-code docs into the component's bounded-context vocabulary.

  USER-MANAGED block declares bounded-context exclusivity — when a term
  legitimately means something different in this component than the
  system-wide canonical, mark it here so the aggregator does NOT merge
  it into the global glossary.
-->

### Entities

| Local canonical | Variants observed | Definition | Constituent docs |
|---|---|---|---|
| `Customer` | `Customer`, `Client` | The billing-side actor with a payment method | [`c4-code-billing-models`](../code/c4-code-apps-api-billing-models.md), [`c4-code-billing-handlers`](../code/c4-code-apps-api-billing-handlers.md) |

### Actions

| Local canonical | Variants observed | Definition | Constituent docs |
|---|---|---|---|
| `cancelSubscription` | `cancelSubscription`, `cancelSub` | Terminate an active subscription, retain history | [`c4-code-billing-handlers`](../code/c4-code-apps-api-billing-handlers.md) |

(Qualifiers, Roles, Events sections rendered with the same per-category structure when observed.)

<!-- USER-MANAGED: bounded-context-exclusivity -->
(none — terms in this component will be merged into the system-wide glossary)
<!-- /USER-MANAGED: bounded-context-exclusivity -->
```

USER-MANAGED bounded-context syntax:

```
<term> = <definition for this component>
  do_not_merge_with: <other-component-name(s), or system-wide>
  reason: <why this term is intentionally distinct here>
```

Example:

```
Order = the shipping order containing line items en route to a customer
  do_not_merge_with: catalog-service
  reason: catalog-service `Order` is a purchase order, distinct concept
```

### 5.3 System level (new file `memory-bank/c4/c4-glossary.md`)

Sections:

1. **Generated By** — agent, run_id, ISO timestamp, terms_input_hash
2. **Summary** — metrics table (total terms, canonical count, ambiguities, bounded-context exclusions, USER-MANAGED decisions carried over)
3. **Canonical Terms** — per category, the system-wide canonical vocabulary
4. **Ambiguities Requiring Review** — USER-MANAGED blocks per cluster requiring user decision
5. **Bounded Contexts** — terms that legitimately differ across components (sourced from component USER-MANAGED blocks)
6. **Stoplist Applied** — informational list of stopped terms (for auditability)
7. **Source Coverage** — count of code docs / component docs scanned

Canonical Terms rendering (per category):

```markdown
## Canonical Terms

### Entities

| Canonical | Variants (component coverage) | Frequency | Definition source |
|---|---|---:|---|
| `Customer` | `Customer` (billing, support), `Client` (support) | 58 | [`c4-component-billing-service`](components/c4-component-billing-service.md) |

### Actions

(similar)
```

Ambiguities Requiring Review rendering:

```markdown
## Ambiguities Requiring Review

<!--
  Each USER-MANAGED block below is a cluster the aggregator could not
  confidently canonicalize. Fill in the Decision line and re-run
  /sparkle-c4 --refresh-from glossary to ratify.

  Decisions are CARRIED OVER on future runs — once you ratify a cluster,
  the aggregator respects it as long as the variants still appear.
-->

<!-- USER-MANAGED: ambiguity-customer-subscriber-client -->
Category: entity
Variants observed:
  - `Customer` (43 occurrences, components: billing, support)
  - `Subscriber` (12 occurrences, component: subscriptions)
  - `Client` (3 occurrences, component: support)
Suggested canonical: `Customer`
Reason for suggestion: highest frequency + appears in productBrief.md § Key Personas
Decision: [ ] canonical=Customer  [ ] canonical=Subscriber  [ ] canonical=Client  [ ] bounded (split by component, specify mapping below)
Bounded mapping (only if Decision=bounded):
  - billing: Customer
  - subscriptions: Subscriber
  - support: Client
Rationale:
<!-- /USER-MANAGED: ambiguity-customer-subscriber-client -->
```

Decisions encoded as USER-MANAGED blocks means the file is **partly auto-managed and partly user-managed** — same pattern as `c4-code-*.md` (entity classifications) and `c4-context.md` (sections protected by markers). The aggregator preserves all USER-MANAGED block contents verbatim on re-runs.

## 6. Code-Level Extraction (`c4-code-agent` Step 3.6)

Inserted between current Step 3.5 (Render Source References) and Step 3.7 (Extract Entities). Reuses readers from Step 2; runs after Step 3 (Extract Code Elements) so functions/classes are already enumerated.

### 6.1 Per-term capture

For each detected term, record:

- `raw` — surface form as it appears in source (preserve case)
- `normalized` — lowercased + separators stripped (`user_account` → `useraccount`)
- `singular` — naive singularization (strip trailing `s` unless: ends in `ss`, `news`, `series`, `species`, irregular `oxen`/`mice`/`children` — list in context file)
- `stems` — basic Porter-stem-style output (split compounds at case boundaries; stem each segment; e.g., `cancelSubscription` → [`cancel`, `subscript`])
- `category` — from §4 taxonomy
- `evidence` — markdown-linked file:line list (cap at 5 per term; record total count separately)
- `frequency` — total occurrences in this directory

### 6.2 Category-specific extraction patterns

**Entities** — building on the existing entity extraction in Step 3.7 (it already detects ORM models, schema files, etc.):

- Every ORM-declared entity → already captured by Step 3.7 → also append to `## Terms` § Entities
- Every PascalCase class declaration that is NOT in the stoplist
- Every named TypeScript `type`/`interface` declaration
- Every named Python `@dataclass`, `pydantic.BaseModel` subclass
- Every Go `type X struct`

**Actions**:
- Every public function/method name (camelCase + snake_case)
- Stop at the stoplist (skip `init`, `setUp`, `tearDown`, `__init__`, `dispose`, etc. — list in context file)
- Split compound names (`cancelSubscription` → record full name AND component stems `cancel`, `subscription`)
- RPC frameworks (per-framework patterns in `context/c4-term-extraction.md`):
  - FastAPI: `@app.<verb>("/path")` → endpoint name from path or function name
  - Express: `app.<verb>("/path", handler)` → handler function name
  - gRPC: `rpc MethodName(...)` in .proto files
  - GraphQL: resolver field names

**Qualifiers**:
- Enum values: every `class X(Enum)` member name (Python), `enum X { ... }` members (TS/Go), `:symbol` enum values (Ruby)
- Status string literals: string assignment to a state field (per existing Step 3.8.1 state-field detection)
- Boolean field/attribute names matching `^(is|has|can|should|was)_?[a-z]`

**Roles**:
- String literals inside permission/role decorator args: `@requires_role("admin")`, `@require_permission("billing.write")` → record `admin`, `billing.write`
- Permission constants: ALL_CAPS or PascalCase constants whose name contains `Role`, `Permission`, `Scope`
- Cross-reference against `productBrief.md § Key Personas` — if a role string matches a persona slug, mark `is_canonical_persona=true`

**Events**:
- Already captured by Step 3.8.4 (event-emission detection) — append to `## Terms` § Events
- Additional: capture domain event class names (`class OrderApproved(DomainEvent):`)

### 6.3 Normalization

- Case stripping: `Customer` / `customer` / `CUSTOMER` all normalize to `customer`
- Separator stripping: `user_account` / `userAccount` / `UserAccount` all normalize to `useraccount`
- Plural collapse: `Customer` / `Customers` normalize to singular `customer`
- Compound stem split: `cancelSubscription` → stems `[cancel, subscript]` (used by the aggregator for cluster matching)

### 6.4 Frequency capping for output

Render up to 5 file:line evidence links per term per directory. Always record total frequency. This keeps the section bounded for large directories without losing the count.

## 7. Component-Level Clustering (`c4-component-agent` Step 5.7)

Inserted after Step 5.6 (Synthesize Entity Lifecycles), before Step 6 (Output). Skip entirely if no constituent code doc emits a `## Terms` section.

### 7.1 Aggregate

Read every constituent `c4-code-*.md`'s `## Terms` section. Apply USER-MANAGED directory-local exclusions (filter excluded terms out).

### 7.2 Cluster within component

For each category independently:

1. Group terms by `(normalized)` exact match → trivial cluster
2. Within unmatched terms, group by `(stem-set-overlap)` → cluster when ≥1 stem is shared AND surface forms have Levenshtein ≤ 3
3. Remaining singletons become single-term clusters

### 7.3 Choose local canonical

Per cluster, the local canonical is the surface form with:
- Highest frequency across constituent docs, then
- Closest match to `productBrief.md` vocabulary (when the term appears in productBrief), then
- Alphabetical tie-break

Record:
- Local canonical (the chosen surface form)
- Variants (all other surface forms in the cluster)
- Definition: prefer the docstring of the highest-frequency declaration if available; else `[not described — derived from <constituent doc>]`
- Constituent docs (which `c4-code-*.md` contain this term)

### 7.4 Emit `## Glossary (Bounded Context)` section

Per the template in §5.2. Honor the existing USER-MANAGED `bounded-context-exclusivity` block verbatim on re-write.

## 8. System-Level Aggregation (new `c4-glossary-aggregator` agent)

New file: `agents/c4-glossary-aggregator-agent.md`. Modeled on `c4-entity-aggregator-agent.md`. Model: Haiku.

### 8.1 Inputs (orchestrator-provided)

1. Run metadata (`run_id`, plugin version, ISO timestamp)
2. List of all `c4-code-*.md` paths (orchestrator pre-globs)
3. List of all `c4-component-*.md` paths
4. `memory-bank/productBrief.md` § Key Personas (for role canonicals)
5. Prior `c4-glossary.md` (for USER-MANAGED decision carryover; may be empty on first run)
6. Output path: `memory-bank/c4/c4-glossary.md`
7. Template path: `${CLAUDE_PLUGIN_ROOT}/templates/c4-glossary-template.md`
8. Manifest path: `memory-bank/c4/c4-manifest.md`
9. Approval flags: `accept_all`, `reject_all`

### 8.2 Workflow

1. **Read all term sources**:
   - Each `c4-code-*.md`'s `## Terms` section → raw observations
   - Each `c4-component-*.md`'s `## Glossary (Bounded Context)` section → component-local canonicals + bounded-context exclusions
   - `productBrief.md § Key Personas` → privileged role canonicals
   - Prior `c4-glossary.md`'s USER-MANAGED blocks → carryover decisions

2. **Build cross-component candidate clusters** per category:
   - Group by `(category, stem-set-overlap)` across all components
   - Pre-filter out component-level bounded-context exclusions (those terms stay component-bound, not merged)

3. **Confidence score per cluster**:

   | Confidence | Trigger |
   |---|---|
   | **High** | Single normalized form across all components OR pluralization-only variants OR same-stem near-duplicates (Levenshtein ≤ 2) |
   | **Medium** | Different stems but co-occur in same components AND have semantic similarity hints (one is a singularization/abbreviation of another, OR shared category + shared definition fragment ≥ 50% token overlap) |
   | **Low** | Different stems with no co-occurrence and no similarity hints — separate canonicals, no clustering needed |

4. **Canonical selection** (high-confidence clusters):
   - Highest cross-component frequency, then
   - Term appears in `productBrief.md` (vocabulary preference), then
   - Alphabetical tie-break

5. **Ambiguity entries** (medium-confidence clusters):
   - Emit USER-MANAGED block per the template in §5.3
   - Suggested canonical = the same selection algorithm as above (a hint, not a decision)
   - Decision line is unchecked
   - On future runs, the aggregator re-reads the USER-MANAGED block; if Decision is filled, treat as ratified canonical

6. **Bounded-context section**:
   - Aggregate all USER-MANAGED `bounded-context-exclusivity` entries from component glossaries
   - Render as a single table in `c4-glossary.md § Bounded Contexts`

7. **USER-MANAGED carryover**:
   - Read prior `c4-glossary.md` (if exists) USER-MANAGED ambiguity blocks
   - For each filled-in Decision, apply it as a ratified canonical (move out of "Ambiguities Requiring Review" into "Canonical Terms")
   - Preserve all USER-MANAGED block contents VERBATIM on re-write (same pattern as data-classification-overrides)

8. **Coverage check**:
   - Count of terms processed; count canonical / ambiguous / bounded
   - Carryover hits (decisions still applicable from prior run)

9. **Write `c4-glossary.md`** using the template

10. **Return status line**:

```
C4-GLOSSARY-AGGREGATOR STATUS: COMPLETE | PENDING_AMBIGUITY_REVIEW | ABORTED
Input hash: <sha-256 of concatenated terms-section bytes from all c4-code-*.md>
Categories: entities=N, actions=N, qualifiers=N, roles=N, events=N
Canonical terms total: N
Ambiguities: N (pending decisions: N, carried-over decisions applied: N)
Bounded-context exclusions: N
Output: memory-bank/c4/c4-glossary.md
```

### 8.3 Failure handling

- If `productBrief.md` is missing or empty: skip persona cross-reference; emit a warning in the run report; proceed with frequency-only canonical selection
- If a prior glossary file is corrupt: archive it to `archive/<run-id>/c4-glossary-corrupt.md`, rebuild from scratch, surface a warning
- If an ambiguity USER-MANAGED block is malformed (e.g., multiple Decision checkboxes filled): treat as unresolved, surface in the run report, do not apply

## 9. Idempotency — Manifest Integration

New manifest section: `## Glossary Entry`. Single row:

```markdown
## Glossary Entry

| Field | Value |
|---|---|
| Last run | <ISO timestamp> |
| Terms input hash | <sha-256> |
| Status | COMPLETE \| PENDING_AMBIGUITY_REVIEW \| ABORTED |
| Canonical count | N |
| Ambiguity count | N |
| Pending decisions | N |
| Bounded-context exclusions | N |
| Doc path | memory-bank/c4/c4-glossary.md |
```

The aggregator's dispatch is skipped on a /sparkle-c4 run when:
- The terms input hash matches the manifest's prior hash AND
- `--refresh-from` is not `glossary` or earlier (i.e., not `code`, `component`, or `glossary`)

`--refresh-from glossary` forces aggregator dispatch even when the input hash is unchanged (useful after the user fills in ambiguity decisions).

## 10. Approval-Gate Integration

The aggregator returns `PENDING_AMBIGUITY_REVIEW` when ambiguity entries exist. The orchestrator's existing Approval Gate sub-procedure is reused with one extension: **the consolidation logic batches glossary ambiguities alongside any container/context approval prompts** so the user sees one prompt at the end of the run, not three.

Prompt extension:

```
⚠ Approval required for glossary — N ambiguity cluster(s) need a decision.

  Each cluster represents possibly-synonymous terms used differently
  across components. Decisions are recorded in c4-glossary.md USER-MANAGED
  blocks and carried over to future runs.

  Diff/decision file:
    memory-bank/c4/c4-glossary.md (§ Ambiguities Requiring Review)

  Choose:
    [A] Accept all suggested canonicals (write decisions; aggregator re-runs)
    [I] Inspect (display ambiguity blocks inline)
    [P] Per-cluster (prompt per ambiguity)
    [D] Defer (keep PENDING_AMBIGUITY_REVIEW; resolve later)
```

`--accept-all` flag (existing) bypasses to status `COMPLETE_WITH_OVERRIDES` (all suggested canonicals accepted).

`--reject-all` flag (existing) keeps PENDING_AMBIGUITY_REVIEW deferred (no prompting).

When the user picks `[A]` or `[P]`, the orchestrator re-dispatches the aggregator with the user's decisions written into the USER-MANAGED blocks (so canonical terms are finalized in the same run).

## 11. Downstream Command Integration

Each command that produces or consumes naming gets a **Glossary Loader stage** in the orchestrating command (NOT pushed into dispatched agents — the agent receives only a compact Term Pack).

### 11.1 Glossary Loader (shared stage)

Inputs: the task's scope hint — component name(s), or "system-wide" when scope is unclear

Steps:

1. Read `memory-bank/c4/c4-glossary.md` if it exists; else skip with a one-line note
2. Filter Canonical Terms to those used by the in-scope component(s) (when scope is known) or include all (system-wide)
3. Read each in-scope `c4-component-*.md`'s `## Glossary (Bounded Context)` section
4. Build the **Term Pack** — capped at ~2KB:
   - System canonical for top 30 most-frequent terms in scope
   - Bounded-context overrides for in-scope components (always included, no cap)
   - Top 10 NEW-TERM-flagged additions from prior runs (so agents don't re-flag the same ones)

### 11.2 Naming Conventions block (injected into agent prompts)

The Term Pack is injected verbatim into the prompt of every dispatched agent that produces user-visible artifacts (test writer, coding agent, planning agent, creative agent):

```
NAMING CONVENTIONS — use these exact forms in code, plans, specs, designs, tests:

CANONICAL TERMS:
  entity:     Customer (preferred over: Subscriber, Client)
  entity:     Subscription
  action:     cancel_subscription (preferred over: cancelSub, terminateAccount)
  action:     approve_order
  qualifier:  pending, archived, active
  role:       billing_admin (canonical persona)
  event:      SubscriptionCanceled (preferred over: SubCanceled)

BOUNDED CONTEXTS (term means something specific in named components):
  - In `fulfillment-service`, `Order` = shipping order containing line items
    en route. Does NOT refer to catalog Order (a purchase order).

NEW TERMS — if you introduce a term not listed here, flag it in your
output with a structured block:

NEW_TERMS_INTRODUCED:
  - term: <surface form>
    category: <entity|action|qualifier|role|event>
    context: <one-line where/why>
    likely_synonym_of: <existing canonical OR `none`>
```

### 11.3 New-term flag surfacing

Each command parses its dispatched agent's output for the `NEW_TERMS_INTRODUCED:` block. If present:

```
⚠ N new term(s) introduced this run:
  - subscription_tier (entity) — context: pricing.tier_calculation.py
    likely_synonym_of: plan_tier
  - markBilled (action) — context: invoice.handlers.markBilled
    likely_synonym_of: mark_billed

  Run /sparkle-c4 --refresh-from glossary to ratify these into the
  ubiquitous language, or proceed with current vocabulary.
```

The flag is informational (does not block). The user decides when to ratify.

### 11.4 Per-command integration

| Command | Loader scope | Injection points | New-term surfacing |
|---|---|---|---|
| `/sparkle-roadmap` | System-wide (refining features touches global vocabulary) | Roadmap-entry refinement step | After roadmap write |
| `/sparkle-task` | Component-scoped (when task scope hint identifies a component) or system-wide | Task creation prompt + dispatched build sub-agents | After task creation |
| `/sparkle-plan` | System + in-scope component glossary | Planning agent prompt | After plan write |
| `/sparkle-creative` | System-wide (designs span the whole architecture) | All creative agents (architecture, UX, algorithm, user-journey) | After each creative doc |
| `/sparkle-build` | In-scope component glossary | Test Writer, Coding Agent, Code Reviewer, Documentation agent | After each build phase commit |

## 12. CLI Flags (new on `/sparkle-c4`)

- `--refresh-from glossary` — re-run aggregator only (after user fills ambiguity decisions); skips earlier phases
- `--no-glossary` — skip the glossary phase entirely (escape hatch for projects that opt out)

Existing `--accept-all` / `--reject-all` already cover non-interactive glossary handling.

## 13. New / Modified Files

### New files

| Path | Purpose |
|---|---|
| `agents/c4-glossary-aggregator-agent.md` | New aggregator methodology (Haiku) |
| `templates/c4-glossary-template.md` | System-wide glossary template |
| `context/c4-term-extraction.md` | Per-language extraction patterns, stoplist, normalization rules |

### Modified files

| Path | Change |
|---|---|
| `commands/sparkle-c4.md` | New Step 5b.7 (Glossary Aggregation), new flags, updated Step 9 report |
| `agents/c4-code-agent.md` | New Step 3.6 (Extract Terms), updated Output Quality Checklist |
| `agents/c4-component-agent.md` | New Step 5.7 (Build Bounded-Context Glossary) |
| `agents/c4-verifier-agent.md` | New `glossary` pass — verifies term coverage and ambiguity status (informational only, not a coverage gap) |
| `templates/c4-code-template.md` | New `## Terms` section + USER-MANAGED `term-exclusions` block |
| `templates/c4-component-template.md` | New `## Glossary (Bounded Context)` section + USER-MANAGED `bounded-context-exclusivity` block |
| `templates/c4-manifest-template.md` | New `## Glossary Entry` block |
| `commands/sparkle-roadmap.md` | Glossary Loader stage + Naming Conventions injection + new-term surfacing |
| `commands/sparkle-task.md` | Same as roadmap |
| `commands/sparkle-plan.md` | Same |
| `commands/sparkle-creative.md` | Same |
| `commands/sparkle-build.md` | Same |
| `agents/build-test-writer-agent.md` | Accept Term Pack input, use canonical names |
| `agents/build-coding-agent.md` | Same |
| `agents/build-code-reviewer-agent.md` | Same |
| `agents/build-documentation-agent.md` | Same |

## 14. Worked Example

A small fictional repo with two components: `billing/` and `subscriptions/`.

**Code-level observations**:
- `billing/models.py` declares `class Customer(Base):` + `class Invoice(Base):` + uses status enum `pending|paid|archived`
- `billing/handlers.py` declares `def cancel_subscription(...)` and `def mark_invoice_paid(...)`; emits `SubscriptionCanceled` event
- `subscriptions/models.py` declares `class Subscriber(Base):` + `class Plan(Base):`
- `subscriptions/handlers.py` declares `def cancelSub(...)` and `def upgradeTier(...)`; emits `SubCanceled` event

**Component-level glossaries**:
- `c4-component-billing-service.md` § Glossary lists `Customer` (entity), `Invoice` (entity), `cancel_subscription` (action), `mark_invoice_paid` (action), `pending|paid|archived` (qualifiers), `SubscriptionCanceled` (event)
- `c4-component-subscription-service.md` § Glossary lists `Subscriber` (entity), `Plan` (entity), `cancelSub` (action), `upgradeTier` (action), `SubCanceled` (event)

**System-level aggregation result**:

Canonical Terms § Entities:
- `Plan` (subscriptions-only, single form, high-confidence)
- `Invoice` (billing-only, single form, high-confidence)

Ambiguities Requiring Review:
- Cluster 1: `Customer` (billing) vs `Subscriber` (subscriptions) — different stems but co-occur conceptually; suggested canonical `Customer` (productBrief mentions Customer persona)
- Cluster 2: `cancel_subscription` (billing) vs `cancelSub` (subscriptions) — high-confidence stem match (`cancel`, `subscript`), normalized identical after singularization → auto-canonical = `cancel_subscription` (highest frequency form)
- Cluster 3: `SubscriptionCanceled` (billing) vs `SubCanceled` (subscriptions) — shared stems (`subscript`, `cancel`) + co-occurrence in lifecycle of the same entity; medium-confidence ambiguity; suggested canonical `SubscriptionCanceled` (longer/more-explicit form; higher frequency)

The user reviews the prompt at end of `/sparkle-c4`, picks `[A]Accept all` (or per-cluster), the aggregator re-runs, finalizes canonicals, and on the next `/sparkle-roadmap` invocation the Term Pack carries `Customer` as the canonical entity (billing's existing usage) and flags `Subscriber` as non-canonical in any new roadmap entries.

## 15. Risks & Mitigations

| Risk | Mitigation |
|---|---|
| Term explosion (thousands of terms in a large codebase) | Frequency-cap evidence at 5 per term; stoplist filtering; Term Pack capped at ~2KB; per-category rendering allows skipping noisy categories |
| User overwhelmed by ambiguity prompts on first run | Existing `--accept-all` flag; consolidated approval prompt at end of run; bounded-context USER-MANAGED escape hatch |
| Lexical heuristics produce wrong canonicals | All decisions are USER-MANAGED with carryover; user can edit decisions; aggregator never overrides USER-MANAGED content |
| Performance cost of cross-component clustering at scale | Aggregator runs on Haiku; idempotency via terms-input-hash skips re-runs; per-category clustering is independent and bounded |
| Naming Conventions block bloats agent prompts | Term Pack capped at ~2KB; per-scope filtering keeps it relevant; lowest-frequency canonicals dropped when budget exceeded |
| Downstream agents ignore the Naming Conventions block | Soft enforcement only — new-term flagging shows the user when an agent introduced drift; user decides when to ratify |

## 16. Open Questions

(Carried for plan-writing phase.)

1. Should the Term Pack be component-aware in `/sparkle-build` based on which file the test writer is writing to (file-level scope), or is component-level scope sufficient?
2. Should the glossary verifier (`c4-verifier-agent` glossary pass) be informational-only or treated as a coverage gap when ambiguities exist?
3. Should we extract qualifier terms from frontend code (UI status labels, button text strings)? Risk of explosion; opt-in via flag is one option.
4. How aggressively should the stoplist match? Currently planned: exact normalized match. Risk: `OrderManager` (good) vs. `Manager` (skipped) — currently the compound is preserved, which is correct.