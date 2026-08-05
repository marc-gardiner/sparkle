# Ubiquitous Language Glossary Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a three-tier Ubiquitous Language Glossary to `/sparkle-c4` (code-level Terms → component-level bounded-context Glossary → system-wide `c4-glossary.md`), with downstream cross-referencing in `/sparkle-roadmap`, `/sparkle-task`, `/sparkle-plan`, `/sparkle-creative`, and `/sparkle-build`.

**Architecture:** Bottom-up synthesis following the existing C4 pattern. Per-directory `c4-code-agent` emits raw term observations across five categories (entity, action, qualifier, role, event). Per-component `c4-component-agent` clusters into a local bounded-context glossary. A new `c4-glossary-aggregator-agent` produces the system-wide `c4-glossary.md` with auto-canonicalized high-confidence clusters and USER-MANAGED ambiguity blocks for medium-confidence ones. Downstream commands inject a compact "Term Pack" into their dispatched agents and surface new-term flags back to the user.

**Tech Stack:** Markdown methodology + template files only. No executable code. Claude agents follow markdown methodology when dispatched. End-to-end testing is a manual smoke test against the extended `test-fixtures/c4-entities-smoke/` project.

**Spec:** [`docs/superpowers/specs/2026-05-14-ubiquitous-language-glossary-design.md`](../specs/2026-05-14-ubiquitous-language-glossary-design.md)

---

## File Map

**New files:**
- `context/c4-term-extraction.md` — per-language extraction patterns, stoplist, normalization rules (loaded by c4-code-agent)
- `templates/c4-glossary-template.md` — system-wide glossary template
- `agents/c4-glossary-aggregator-agent.md` — system-wide glossary aggregation methodology (Haiku)

**Modified files:**
- `templates/c4-code-template.md` — new `## Terms` section + USER-MANAGED `term-exclusions` block
- `templates/c4-component-template.md` — new `## Glossary (Bounded Context)` section + USER-MANAGED `bounded-context-exclusivity` block
- `templates/c4-manifest-template.md` — new `## Glossary Entry` block
- `agents/c4-code-agent.md` — new Step 3.6 (Extract Terms), updated Output Quality Checklist
- `agents/c4-component-agent.md` — new Step 5.7 (Build Bounded-Context Glossary), updated checklist
- `agents/c4-verifier-agent.md` — new `glossary` pass within `full` mode (informational)
- `commands/sparkle-c4.md` — new Step 5b.7 (Glossary Aggregation), `--refresh-from glossary` + `--no-glossary` flags, updated Step 9 report
- `commands/sparkle-roadmap.md` — Glossary Loader stage + Naming Conventions injection + new-term surfacing
- `commands/sparkle-task.md` — same
- `commands/sparkle-plan.md` — same
- `commands/sparkle-creative.md` — same
- `commands/sparkle-build.md` — same (forwards Term Pack to build sub-agents)
- `agents/build-test-writer-agent.md` — accept Term Pack input, use canonical names
- `agents/build-coding-agent.md` — same
- `agents/build-code-reviewer-agent.md` — flag non-canonical naming
- `agents/build-documentation-agent.md` — use canonical naming in updated docs

**Test-fixture updates:**
- `test-fixtures/c4-entities-smoke/app/billing/` *(new)* — small module declaring `Customer`, `Invoice`, `cancel_subscription`, status enum
- `test-fixtures/c4-entities-smoke/app/subscriptions/` *(new)* — module declaring `Subscriber`, `Plan`, `cancelSub` (to trigger an ambiguity cluster)
- `test-fixtures/c4-entities-smoke/README.md` — describe what each fixture module exercises in the glossary pass

**Untouched (verify post-implementation):**
- `agents/c4-entity-aggregator-agent.md`, `agents/c4-container-agent.md`, `agents/c4-context-agent.md`, `agents/c4-backlink-agent.md`, `agents/c4-annotator-agent.md`, `agents/c4-iac-adapters` (not present — context file), `agents/c4-component-relationships-template.md` etc.

---

## Verification Approach

This plugin has no automated test framework — methodology files are Markdown prompts executed by Claude. "Verification" means:

1. **Structural validation** — after each template/agent edit, scan the file for the new markers/sections being present and well-formed (the existing pattern in `c4-entity-lifecycle-ownership` plan).
2. **Cross-reference check** — when a methodology references a template path or context file, verify the target exists.
3. **Smoke fixture extension** — add a minimal fixture module that exercises the new term taxonomy. After implementation, the user can run `/sparkle-c4 --scope test-fixtures/c4-entities-smoke` to confirm the new sections are emitted.
4. **Marker integrity** — for every new USER-MANAGED block, confirm both start and end markers are present and the body is preserved on re-write (manual check during smoke test).

Each task ends with a `grep` or `Read` step to verify the change landed. Commits are at the end of related task groups, not per-task.

---

## Task 1: Create context file `c4-term-extraction.md`

**Files:**
- Create: `context/c4-term-extraction.md`

This is the per-language extraction reference loaded by `c4-code-agent` Step 3.6.

- [ ] **Step 1: Create the file with the full content below**

```markdown
# C4 Term Extraction Reference

Loaded by `c4-code-agent` during Step 3.6 (Extract Terms). Defines per-language
extraction patterns, the controlled stoplist, and the normalization rules used
to produce the `## Terms` section in each `c4-code-*.md`.

## Categories

Five categories, controlled vocabulary:

| Category | What | Source signals |
|---|---|---|
| `entity` | Nouns: things, objects, domain concepts | Class declarations, ORM models, type aliases, DTO/value-object classes, interface/struct declarations |
| `action` | Verbs: operations, activities, workflows | Function/method names, RPC operations, CQRS command class names |
| `qualifier` | Adjectives: states, properties, modifiers | Enum values, status string literals, boolean flag names |
| `role` | Actors, personas, permissions | Role strings in role checks, permission constants, decorator args, productBrief Key Persona names |
| `event` | Domain events | Event-bus emit names (already captured by Step 3.8.4), signal names, webhook names, outbox event_type literals |

## Stoplist

Standalone occurrences of these terms are skipped (compounds keep the meaningful prefix — `OrderManager` is kept; `Manager` alone is dropped):

`manager`, `service`, `handler`, `controller`, `repository`, `factory`, `builder`, `util`, `utility`, `helper`, `wrapper`, `provider`, `processor`, `runner`, `worker` (standalone), `client` (when in code context referring to HTTP client; NOT for domain `Customer` candidates), `dao`, `dto` (standalone)

Language built-ins (always skip): `int`, `str`, `string`, `list`, `dict`, `bool`, `boolean`, `float`, `double`, `void`, `null`, `none`, `nil`, `true`, `false`, `BaseModel`, `Model`, `Schema`, `Object`, `Array`, `Map`, `Set`

Function-name built-ins (always skip): `__init__`, `__new__`, `__del__`, `__str__`, `__repr__`, `init`, `setUp`, `tearDown`, `dispose`, `cleanup`, `getInstance`, `valueOf`, `toString`, `equals`, `hashCode`, `main`

Single-letter or pure stop-word terms: `a`, `the`, `of`, `to`, `from`, `for`, `by`, `in`, `at`, `on`

## Normalization rules

For each detected term:

1. **`raw`** — surface form as it appears in source (preserve case)
2. **`normalized`** — lowercase + separator stripping:
   - `Customer` / `customer` / `CUSTOMER` → `customer`
   - `user_account` / `userAccount` / `UserAccount` → `useraccount`
3. **`singular`** — strip trailing `s` to make singular, EXCEPT:
   - Ends in `ss` (`address`, `class`) — keep as is
   - Ends in `ies` (`entities`) — replace with `y` (`entity`)
   - Ends in `ches`, `shes`, `xes`, `zes` (`taxes`, `boxes`) — strip `es`
   - Irregulars: `oxen`→`ox`, `mice`→`mouse`, `children`→`child`, `people`→`person`, `geese`→`goose`, `feet`→`foot`, `teeth`→`tooth`, `men`→`man`, `women`→`woman`
   - Pluralia tantum (`news`, `series`, `species`) — keep as is
4. **`stems`** — split compounds at case boundaries (camelCase, PascalCase) and underscores, then apply naive Porter-style stemming per segment:
   - Strip suffixes: `ing`, `ed`, `er`, `est`, `ion`, `tion`, `ation`, `ity`, `ness`, `ment`, `ly`, `ous`
   - Strip plurals per `singular` rules above
   - Examples:
     - `cancelSubscription` → segments [`cancel`, `subscription`] → stems [`cancel`, `subscript`]
     - `UserAccountManager` → segments [`User`, `Account`, `Manager`] → stems [`user`, `account`] (`Manager` is a stopword)

## Per-language extraction patterns

### Python

**Entities:**
- `class X:` / `class X(Base):` / `class X(BaseModel):` / `class X(Model):` — capture `X`
- `@dataclass class X:` — capture `X`
- `X = TypedDict("X", ...)` / `class X(TypedDict):` — capture `X`
- `Y: TypeAlias = ...` — capture `Y`

**Actions:**
- `def function_name(...)` and `async def function_name(...)` — capture name
- `@app.get("/path")` / `@app.post("/path")` / `@router.<verb>("/path")` (FastAPI) — capture endpoint name (last path segment or function name)
- CQRS commands: classes whose name ends with `Command` (e.g., `class CancelSubscriptionCommand`)

**Qualifiers:**
- Enum members: `class X(Enum): A = "a"` — capture `A` (member name) and `"a"` (string value) as separate terms
- Status string literals: assignment-RHS string when LHS is `status` / `state` / `*_state` / `*_status`
- Boolean attributes: `is_*`, `has_*`, `can_*`, `should_*`, `was_*`

**Roles:**
- String literal first-arg of `@require_role(...)`, `@requires_role(...)`, `@require_permission(...)`, `@requires_permission(...)`, `@has_perm(...)`, `@needs_role(...)`
- Constants matching `^[A-Z_]+(?:_ROLE|_PERMISSION|_SCOPE)$`

**Events:**
- Already captured by Step 3.8.4 — reuse those observations
- Additional: classes ending in `Event`, `DomainEvent`, `IntegrationEvent`

### TypeScript / JavaScript

**Entities:**
- `class X { ... }` / `class X extends Y { ... }` — capture `X`
- `interface X { ... }` / `type X = { ... }` — capture `X`
- TypeORM `@Entity() class X` — already captured by Step 3.7 entity extraction; cross-reference

**Actions:**
- `function name(...)` / `const name = (...) => {...}` / `name(...): ReturnType` (method declarations)
- Express: `app.<verb>("/path", handlerName)` — capture handler name
- gRPC `.proto`: `rpc MethodName(...)` — capture method name
- GraphQL: resolver field names in `Query` / `Mutation` types

**Qualifiers:**
- `enum X { A = "a", B = "b" }` — capture members + values
- Status literals (same heuristic as Python)
- Boolean field names matching `^(is|has|can|should|was)[A-Z]`

**Roles:**
- String args to `@Roles("...")`, `@RequirePermission("...")`, `hasRole("...")`, `requirePermission("...")`
- Constants matching the same regex as Python

**Events:**
- Reuse Step 3.8.4 captures
- Class names ending in `Event`

### Go

**Entities:**
- `type X struct { ... }` — capture `X`
- `type X interface { ... }` — capture `X`

**Actions:**
- `func (r Receiver) Name(...)` and `func Name(...)` — capture `Name`
- gRPC `.proto` methods (same as TS)

**Qualifiers:**
- Constant groups: `const (StatusPending Status = "pending"; ...)` — capture both `StatusPending` (identifier) and `"pending"` (value)
- Boolean fields: same regex

**Roles:**
- String args to permission middleware (project-specific patterns — heuristic only)

**Events:**
- Reuse Step 3.8.4 captures

### Ruby

**Entities:**
- `class X < ApplicationRecord` / `class X < ActiveRecord::Base` — capture `X`
- `class X` — capture `X` (when not in stoplist)

**Actions:**
- `def method_name` and `def self.method_name` — capture
- Rails route names

**Qualifiers:**
- AASM/Workflow state declarations: `state :pending` — capture `pending`
- Boolean methods ending in `?`: `active?`, `paid?` (strip trailing `?`)

**Roles:**
- `cancan` / `pundit` ability names

**Events:**
- `ActiveSupport::Notifications.instrument("event_name")` — capture `event_name`

### Java / Kotlin

**Entities:**
- `class X` / `data class X` / `@Entity class X` — capture
- `interface X` — capture

**Actions:**
- Method declarations — capture

**Qualifiers:**
- Enum constants
- Boolean methods/properties (`is...`, `has...`)

**Roles:**
- `@PreAuthorize("hasRole('ADMIN')")` — capture `ADMIN`
- `@Secured("ROLE_ADMIN")` — capture role string

**Events:**
- Class names ending in `Event`, `DomainEvent`

### Rust

**Entities:**
- `struct X { ... }` / `enum X { ... }` / `trait X { ... }` — capture

**Actions:**
- `fn name(...)` — capture
- `impl X { fn method(...) }` — capture method

**Qualifiers:**
- Enum variants

**Roles:**
- Project-specific (axum middleware, actix guard patterns)

**Events:**
- Convention: types ending in `Event`

## Cross-reference: productBrief.md § Key Personas

When extracting `role` category terms, cross-check against `memory-bank/productBrief.md § Key Personas` if the file is accessible. For each persona slug, mark matching role strings with `is_canonical_persona=true`. This privileges productBrief vocabulary in canonical selection at the aggregator level.

The orchestrator passes a list of persona slugs to the agent — the agent does NOT read productBrief.md directly (locality rule).

## Capture caps

- Cap evidence file:line links at 5 per term per directory (always record full frequency count separately)
- Cap total terms emitted per directory at 200 (rare in practice; safety bound)
- Skip terms with frequency 1 if they appear in a generic-named test/util file (filename matches `(test_|_test\.|util|helper)`) AND have no co-occurrence with non-generic files

## Output

Emit the `## Terms` section per the structure in `templates/c4-code-template.md`. Per category subsection (entities, actions, qualifiers, roles, events) — render only categories with at least one observation.

Preserve the USER-MANAGED `term-exclusions` block verbatim across rewrites. If the prior c4-code-*.md doc exists, read its current block contents and re-emit unchanged. If writing fresh, emit with body `(none)`.
```

- [ ] **Step 2: Verify file was created and has expected sections**

Run: `grep -c "^## " /Users/mkazmier/scratch/sparkle/context/c4-term-extraction.md`
Expected: `>= 6` (Categories, Stoplist, Normalization, Per-language, Cross-reference, Capture, Output — at least 6)

---

## Task 2: Extend `c4-code-template.md` with `## Terms` section

**Files:**
- Modify: `templates/c4-code-template.md` — insert `## Terms` section between `## Entities` and `## Source Files`

- [ ] **Step 1: Insert `## Terms` section**

Find the line containing `<!-- /USER-MANAGED: data-classification-overrides -->` and the next-section `## Source Files`. Insert this block between them:

```markdown
## Terms

<!--
  Auto-generated by the c4-code agent (Step 3.6). Raw term observations for
  this directory — no clustering, no canonicalization. The c4-component agent
  and c4-glossary-aggregator do the synthesis.

  Render only categories with at least one observation. Skip the whole
  `## Terms` section entirely when no terms are detected.

  The USER-MANAGED `term-exclusions` block at the END of this section
  captures directory-local terminology exclusions — terms that should NOT
  be merged with similar terms elsewhere (e.g., a local utility class with
  the same name as a domain entity).

  Markers MUST be preserved verbatim across rewrites.
-->

### Entities

| Term | Normalized | Singular | Stems | Frequency | First seen |
|---|---|---|---|---:|---|
| `Customer` | customer | customer | custom | 12 | [`models.py:42`](../../../<dir>/models.py#L42) |

### Actions

| Term | Normalized | Stems | Frequency | First seen |
|---|---|---|---:|---|
| `cancelSubscription` | cancelsubscription | cancel, subscript | 3 | [`handlers.py:14`](../../../<dir>/handlers.py#L14) |

### Qualifiers

| Term | Normalized | Frequency | First seen |
|---|---|---:|---|
| `pending` | pending | 5 | [`handlers.py:22`](../../../<dir>/handlers.py#L22) |

### Roles

| Term | Normalized | Canonical persona? | Frequency | First seen |
|---|---|---|---:|---|
| `billing_admin` | billingadmin | yes \| no | 1 | [`permissions.py:8`](../../../<dir>/permissions.py#L8) |

### Events

| Term | Normalized | Frequency | First seen |
|---|---|---:|---|
| `SubscriptionCanceled` | subscriptioncanceled | 2 | [`handlers.py:31`](../../../<dir>/handlers.py#L31) |

<!--
  USER-MANAGED term exclusions for this c4-code doc.

  Format (one per line):
    <term> → exclude (reason)

  Excluded terms are filtered out by the c4-component agent and
  c4-glossary-aggregator. Useful when a class/function name is purely
  technical (e.g., a local Cache helper) and should NOT be merged into
  the domain glossary.

  Markers MUST be preserved verbatim across rewrites.
-->

<!-- USER-MANAGED: term-exclusions -->
(none)
<!-- /USER-MANAGED: term-exclusions -->
```

- [ ] **Step 2: Verify the section + markers**

Run: `grep -c "USER-MANAGED: term-exclusions" /Users/mkazmier/scratch/sparkle/templates/c4-code-template.md`
Expected: `2` (start and end markers)

Run: `grep -c "^## Terms" /Users/mkazmier/scratch/sparkle/templates/c4-code-template.md`
Expected: `1`

---

## Task 3: Extend `c4-component-template.md` with Glossary section

**Files:**
- Modify: `templates/c4-component-template.md` — insert `## Glossary (Bounded Context)` between `## Entity Lifecycles` and the next section

- [ ] **Step 1: Read the file to find insertion point**

Read: `templates/c4-component-template.md`. Locate the end of the `## Entity Lifecycles` section (the line that closes it before the next `## ` heading).

- [ ] **Step 2: Insert the new section**

Insert this block immediately AFTER the `## Entity Lifecycles` section closes (find the next `## ` heading after `## Entity Lifecycles` and insert before it):

```markdown
## Glossary (Bounded Context)

<!--
  Auto-generated by the c4-component agent (Step 5.7) when at least one
  constituent c4-code doc emits a `## Terms` section. Skip the section
  entirely when no terms are observed.

  Per-category subsections (Entities, Actions, Qualifiers, Roles, Events)
  are rendered only when populated. Each subsection clusters constituent
  c4-code Terms entries into local canonicals — the surface form most
  frequently used within this component.

  The USER-MANAGED `bounded-context-exclusivity` block at the END of this
  section declares terms that intentionally differ across components (e.g.,
  `Order` in fulfillment ≠ `Order` in catalog). The c4-glossary-aggregator
  honors these exclusions and does NOT merge those terms into the
  system-wide canonical.
-->

### Entities

| Local canonical | Variants observed | Definition | Constituent code docs |
|---|---|---|---|
| `Customer` | `Customer`, `Client` | The billing-side actor with a payment method | [`code/c4-code-billing-models`](../code/c4-code-billing-models.md) |

### Actions

| Local canonical | Variants observed | Definition | Constituent code docs |
|---|---|---|---|
| `cancel_subscription` | `cancel_subscription`, `cancelSubscription` | Terminate an active subscription, retain history | [`code/c4-code-billing-handlers`](../code/c4-code-billing-handlers.md) |

### Qualifiers

| Local canonical | Variants observed | Frequency | Constituent code docs |
|---|---|---:|---|
| `pending` | `pending` | 5 | [`code/c4-code-billing-handlers`](../code/c4-code-billing-handlers.md) |

### Roles

| Local canonical | Variants observed | Canonical persona? | Frequency | Constituent code docs |
|---|---|---|---:|---|
| `billing_admin` | `billing_admin`, `BillingAdmin` | yes | 1 | [`code/c4-code-billing-permissions`](../code/c4-code-billing-permissions.md) |

### Events

| Local canonical | Variants observed | Frequency | Constituent code docs |
|---|---|---:|---|
| `SubscriptionCanceled` | `SubscriptionCanceled` | 2 | [`code/c4-code-billing-handlers`](../code/c4-code-billing-handlers.md) |

<!--
  USER-MANAGED bounded-context exclusivity for this component.

  Format (one block per excluded term):
    <term> = <definition for this component>
      do_not_merge_with: <other-component-name(s), or "system-wide">
      reason: <why this term is intentionally distinct here>

  When set, the c4-glossary-aggregator does NOT merge this term with
  same-stem terms in other components. The term remains component-bound
  in the system-wide c4-glossary.md § Bounded Contexts section.

  Markers MUST be preserved verbatim across rewrites.
-->

<!-- USER-MANAGED: bounded-context-exclusivity -->
(none — terms in this component will be merged into the system-wide glossary)
<!-- /USER-MANAGED: bounded-context-exclusivity -->
```

- [ ] **Step 3: Verify**

Run: `grep -c "USER-MANAGED: bounded-context-exclusivity" /Users/mkazmier/scratch/sparkle/templates/c4-component-template.md`
Expected: `2`

Run: `grep -c "^## Glossary (Bounded Context)" /Users/mkazmier/scratch/sparkle/templates/c4-component-template.md`
Expected: `1`

---

## Task 4: Create `c4-glossary-template.md`

**Files:**
- Create: `templates/c4-glossary-template.md`

- [ ] **Step 1: Create the template file**

```markdown
# C4 — Ubiquitous Language Glossary

<!--
  Auto-generated by the c4-glossary-aggregator agent. Single source of truth
  for system-wide naming canonicalization.

  This file is fully regenerated each /sparkle-c4 run when any constituent
  c4-code Terms section changes OR component Glossary section changes.

  USER-MANAGED blocks below capture decisions about medium-confidence
  ambiguity clusters. Decisions are CARRIED OVER on future runs — once you
  ratify a cluster, the aggregator respects it as long as the variants still
  appear in the source.

  Hand-edits live in:
    1. Per-cluster Decision lines: `## Ambiguities Requiring Review`
    2. Bounded-context exclusivity: in each `c4-component-*.md`'s
       `<!-- USER-MANAGED: bounded-context-exclusivity -->` block
    3. Directory-local term exclusions: in each `c4-code-*.md`'s
       `<!-- USER-MANAGED: term-exclusions -->` block
-->

## Generated By

- **Agent**: c4-glossary-aggregator (Haiku)
- **Run ID**: [run_id]
- **Generated**: [ISO 8601 timestamp]
- **Status**: COMPLETE | PENDING_AMBIGUITY_REVIEW | COMPLETE_WITH_OVERRIDES
- **Input docs**: [N c4-code-*.md docs scanned, M containing Terms; K c4-component-*.md docs scanned, L containing Glossary]
- **Terms input hash**: [sha-256]

## Summary

| Metric | Value |
|--------|------:|
| Total raw terms observed | [N] |
| Canonical terms (auto) | [N] |
| Ambiguities (pending decision) | [N] |
| Ambiguities (carryover-ratified this run) | [N] |
| Bounded-context exclusions | [N] |
| USER-MANAGED decisions carried over | [N] |
| Components scanned | [N] |
| productBrief personas cross-referenced | [N] |

## Canonical Terms

<!--
  Per category, the system-wide canonical vocabulary chosen from
  high-confidence clusters (and ratified ambiguities). Only render
  categories with at least one canonical.

  When a canonical also appears in productBrief.md § Key Personas, prefer
  that surface form (recorded in "Canonical persona?" column for roles).
-->

### Entities

| Canonical | Variants (component coverage) | Frequency | Definition source |
|---|---|---:|---|
| `Customer` | `Customer` (billing, support), `Client` (support) | 58 | [`c4-component-billing-service`](components/c4-component-billing-service.md) |
| `Subscription` | `Subscription` (subscriptions, billing) | 41 | [`c4-component-subscription-service`](components/c4-component-subscription-service.md) |

### Actions

| Canonical | Variants (component coverage) | Frequency | Definition source |
|---|---|---:|---|
| `cancel_subscription` | `cancel_subscription` (billing), `cancelSub` (subscriptions) | 6 | [`c4-component-billing-service`](components/c4-component-billing-service.md) |

### Qualifiers

| Canonical | Variants (component coverage) | Frequency | Definition source |
|---|---|---:|---|
| `pending` | `pending` (billing, subscriptions) | 12 | (frequency-only — no docstring source) |

### Roles

| Canonical | Variants (component coverage) | Canonical persona? | Frequency | Definition source |
|---|---|---|---:|---|
| `billing_admin` | `billing_admin` (billing) | yes | 4 | [`productBrief.md`](../productBrief.md) |

### Events

| Canonical | Variants (component coverage) | Frequency | Definition source |
|---|---|---:|---|
| `SubscriptionCanceled` | `SubscriptionCanceled` (billing), `SubCanceled` (subscriptions) | 4 | [`c4-component-billing-service`](components/c4-component-billing-service.md) |

## Ambiguities Requiring Review

<!--
  Each USER-MANAGED block below is a cluster the aggregator could not
  confidently canonicalize. Fill in the Decision line, save the file, and
  re-run `/sparkle-c4 --refresh-from glossary` to ratify the decisions.

  Decisions are CARRIED OVER on future runs — the aggregator preserves the
  USER-MANAGED block verbatim and re-applies the recorded Decision as long
  as the variants still appear in source.

  Decision options:
    [ ] canonical=<TermName>          — pick one variant as the system canonical
    [ ] bounded                       — split by component (specify mapping)
    [ ] reject                        — terms are unrelated; treat as separate canonicals

  Markers MUST be preserved verbatim across rewrites.
-->

<!-- USER-MANAGED: ambiguity-customer-subscriber-client -->
Category: entity
Variants observed:
  - `Customer` (43 occurrences, components: billing, support)
  - `Subscriber` (12 occurrences, component: subscriptions)
  - `Client` (3 occurrences, component: support)
Suggested canonical: `Customer`
Reason for suggestion: highest frequency + appears in productBrief.md § Key Personas
Decision: [ ] canonical=Customer  [ ] canonical=Subscriber  [ ] canonical=Client  [ ] bounded (split by component)  [ ] reject
Bounded mapping (only if Decision=bounded):
  - billing: Customer
  - subscriptions: Subscriber
  - support: Client
Rationale:
<!-- /USER-MANAGED: ambiguity-customer-subscriber-client -->

## Bounded Contexts

<!--
  Terms that legitimately mean different things in different components.
  Sourced from each component's USER-MANAGED `bounded-context-exclusivity`
  block. The aggregator aggregates these here; the source of truth lives
  in the component glossary files.
-->

| Surface form | Component | Definition | Distinct from |
|---|---|---|---|
| `Order` | `fulfillment-service` | Shipping order containing line items en route | `catalog-service` (where Order = purchase order) |

## Stoplist Applied

<!--
  Informational. Lists the generic-technical terms that were observed in
  source code but skipped from canonicalization. Useful for auditing
  whether a meaningful term was accidentally stop-listed.
-->

- `Manager` — 12 occurrences across 4 components (standalone; compounds like `OrderManager` kept)
- `Service` — 8 occurrences across 3 components

## Source Coverage

| Doc type | Scanned | Containing terms |
|---|---:|---:|
| `c4-code-*.md` | [N] | [M] |
| `c4-component-*.md` | [N] | [M] |
| `productBrief.md § Key Personas` | 1 | [N personas listed] |
```

- [ ] **Step 2: Verify**

Run: `grep -c "USER-MANAGED: ambiguity-" /Users/mkazmier/scratch/sparkle/templates/c4-glossary-template.md`
Expected: `2`

Run: `grep -c "^## " /Users/mkazmier/scratch/sparkle/templates/c4-glossary-template.md`
Expected: `>= 7`

---

## Task 5: Extend `c4-manifest-template.md` with Glossary Entry

**Files:**
- Modify: `templates/c4-manifest-template.md` — add `## Glossary Entry` section

- [ ] **Step 1: Read manifest template to find insertion point**

Read: `templates/c4-manifest-template.md`. Locate the `## Entity-Aggregation Entry` section (or wherever similar single-entry sections live) — insert glossary entry near other aggregation entries.

- [ ] **Step 2: Insert `## Glossary Entry` block**

Insert after `## Entity-Aggregation Entry` (or the analogous section):

```markdown
## Glossary Entry

<!--
  Updated by /sparkle-c4 Step 5b.7 after the c4-glossary-aggregator agent
  completes. The aggregator's dispatch is skipped on subsequent runs when
  the Terms Input Hash matches AND --refresh-from is not `glossary`,
  `component`, or `code`.
-->

| Field | Value |
|---|---|
| Last run | [ISO 8601 timestamp] |
| Terms input hash | [sha-256] |
| Status | COMPLETE \| PENDING_AMBIGUITY_REVIEW \| COMPLETE_WITH_OVERRIDES \| ABORTED |
| Canonical count | [N] |
| Ambiguity count (pending) | [N] |
| Ambiguity count (ratified this run via carryover) | [N] |
| Bounded-context exclusions | [N] |
| USER-MANAGED decisions carried over | [N] |
| Doc path | memory-bank/c4/c4-glossary.md |
```

- [ ] **Step 3: Verify**

Run: `grep -c "^## Glossary Entry" /Users/mkazmier/scratch/sparkle/templates/c4-manifest-template.md`
Expected: `1`

---

## Commit checkpoint 1: Templates + context file complete

- [ ] **Step 1: Stage new + modified files**

```bash
git add context/c4-term-extraction.md \
        templates/c4-code-template.md \
        templates/c4-component-template.md \
        templates/c4-glossary-template.md \
        templates/c4-manifest-template.md
```

- [ ] **Step 2: Commit**

```bash
git commit -m "$(cat <<'EOF'
feat(c4): add glossary templates and term-extraction context

- New context/c4-term-extraction.md with per-language extraction patterns,
  stoplist, and normalization rules
- New templates/c4-glossary-template.md for system-wide ubiquitous
  language glossary
- Extend c4-code-template.md with ## Terms section + USER-MANAGED
  term-exclusions block
- Extend c4-component-template.md with ## Glossary (Bounded Context)
  section + USER-MANAGED bounded-context-exclusivity block
- Extend c4-manifest-template.md with ## Glossary Entry

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>
EOF
)"
```

---

## Task 6: Extend `c4-code-agent.md` with Step 3.6 (Extract Terms)

**Files:**
- Modify: `agents/c4-code-agent.md`

- [ ] **Step 1: Read the file's Step 3.5 / 3.7 region to identify exact insertion point**

Read: `agents/c4-code-agent.md`, starting near "Step 3.5: Render Source References" and ending after "Step 3.7: Extract Entities" introduction.

- [ ] **Step 2: Insert Step 3.6 between current Step 3.5 (close) and Step 3.7 (open)**

Find the line `### Step 3.7: Extract Entities`. Insert this block immediately BEFORE that heading:

```markdown
### Step 3.6: Extract Terms

Build the `## Terms` section by capturing the project's domain vocabulary across five categories. The full extraction reference (per-language patterns, stoplist, normalization rules, capture caps) lives in `${CLAUDE_PLUGIN_ROOT}/context/c4-term-extraction.md`. **Load that file at the start of this step** — the orchestrator passes its path as part of dispatch context.

#### 3.6.1 Categories

| Category | Source signals (full patterns in extraction reference) |
|---|---|
| `entity` | Class declarations, ORM models, TypedDicts, dataclasses, type aliases, structs |
| `action` | Function/method names, RPC route handler names, CQRS command class names |
| `qualifier` | Enum values, status string literals, boolean flag names (`is_*`, `has_*`, `can_*`, etc.) |
| `role` | Role-decorator string args, permission constants, productBrief persona slugs |
| `event` | Event-emit names (cross-reference Step 3.8.4), classes ending in `Event`/`DomainEvent` |

Apply the stoplist from the extraction reference. Standalone occurrences of generic technical terms (`Manager`, `Service`, `Handler`, `Controller`, etc.) are skipped — but compound forms (`OrderManager`) keep the meaningful prefix.

#### 3.6.2 Per-term capture

For each detected term, record:

- `raw` — surface form preserving case (e.g., `cancelSubscription`)
- `normalized` — lowercase + separator stripping per the reference's rules
- `singular` — naive singularization per the reference's rules (entities + qualifiers; skip for actions/events)
- `stems` — case-boundary + underscore split, stem each segment per the reference
- `category` — from the table above
- `evidence` — markdown-linked file:line refs (max 5 per term — preserve markdown link rendering per Step 3.5 rules)
- `frequency` — total count within this directory
- For roles: `is_canonical_persona=true|false` based on the persona-slug list passed by the orchestrator

#### 3.6.3 Cross-reference productBrief personas

The orchestrator passes a list of persona slugs from `productBrief.md § Key Personas` as part of dispatch context. Locality rule: you do NOT read productBrief.md directly. Use the slug list to flag matching role terms.

If the orchestrator passes an empty list (productBrief missing), skip cross-reference; mark all roles `is_canonical_persona=false`.

#### 3.6.4 Output

Emit the `## Terms` section per the structure in `templates/c4-code-template.md`. Skip the section entirely when zero terms are detected. Render only category subsections that have at least one observation.

**USER-MANAGED `term-exclusions` block**: preserved verbatim per the same rule as the `data-classification-overrides` block:
- If a prior c4-code-*.md doc exists, **Read** its existing block contents and re-emit unchanged
- If writing fresh, emit with body `(none)`

#### 3.6.5 Caps

Per the extraction reference:
- Cap evidence file:line links at 5 per term per directory (always record full frequency count)
- Cap total terms emitted per directory at 200 (safety bound; rare in practice)
- Skip terms with frequency 1 if they appear only in generic-named files (matching `(test_|_test\.|util|helper)`) AND have no cross-file co-occurrence

```

- [ ] **Step 3: Update the orchestrator's dispatch contract (Input Context section)**

Find the "## Input Context" section in `c4-code-agent.md`. Add two new bullet items to the numbered list (insert as items 9 and 10, after the existing template path bullet):

```markdown
9. **Term extraction reference path** — `${CLAUDE_PLUGIN_ROOT}/context/c4-term-extraction.md` (loaded by Step 3.6)
10. **Persona slugs from productBrief** — array of persona slug strings (may be empty when productBrief.md missing); used by Step 3.6 to flag canonical roles
```

- [ ] **Step 4: Update the Output Quality Checklist**

Find "## Output Quality Checklist" near the bottom of the file. Add these checklist items:

```markdown
- [ ] If terms are detected: a `## Terms` section is present with one subsection per populated category
- [ ] Every term entry has a markdown-linked file:line reference for `First seen`
- [ ] The `<!-- USER-MANAGED: term-exclusions -->` block is present with both start and end markers
- [ ] No stop-listed terms appear in the output (verify with the stoplist from the extraction reference)
- [ ] No term entry has `frequency: 0`
- [ ] For role-category terms: `is_canonical_persona` is set per the persona-slug cross-reference
```

- [ ] **Step 5: Update the one-line status summary template**

Find the status template in "Step 7: Emit Output" (the block that says `C4-CODE STATUS: COMPLETE` etc). Add a `Terms:` line just before the `External deps:` line:

```
Terms: 23 (entities: 8, actions: 12, qualifiers: 2, roles: 1, events: 0)
```

So the final status template becomes:

```
C4-CODE STATUS: COMPLETE
Directory: apps/api/src/users
Files: 7
Functions: 23
Classes: 4
Entities: 3 (persisted: 2, in-memory: 1)
Classified attrs: 7 (pii: 4, sensitive: 5)
Lifecycle signals: 2 entities (state fields: 3, mutation sites: 11, events: 4, framework: django-fsm)
Terms: 23 (entities: 8, actions: 12, qualifiers: 2, roles: 1, events: 0)
External deps: 3
Output: memory-bank/c4/code/c4-code-apps-api-src-users.md
```

- [ ] **Step 6: Verify**

Run: `grep -n "Step 3.6" /Users/mkazmier/scratch/sparkle/agents/c4-code-agent.md`
Expected: at least one match showing "### Step 3.6: Extract Terms"

Run: `grep -c "term-exclusions\|persona slugs\|Term extraction reference" /Users/mkazmier/scratch/sparkle/agents/c4-code-agent.md`
Expected: `>= 3`

---

## Task 7: Extend `c4-component-agent.md` with Step 5.7 (Bounded-Context Glossary)

**Files:**
- Modify: `agents/c4-component-agent.md`

- [ ] **Step 1: Read the file's Step 5.5 / Step 6 region to identify insertion point**

Read: `agents/c4-component-agent.md`, starting around "Step 5.5" (Entity Lifecycles).

- [ ] **Step 2: Insert Step 5.7 between Step 5.5 (Entity Lifecycles) and Step 6 (or whatever the next step is)**

After the close of Step 5.5 (Entity Lifecycles synthesis), insert this new step:

```markdown
### Step 5.7: Build Bounded-Context Glossary

Aggregate the `## Terms` sections from each constituent c4-code doc into a per-component bounded-context glossary. Skip this step entirely if NO constituent c4-code doc emits a `## Terms` section — do NOT emit an empty `## Glossary (Bounded Context)` section.

The agent records LOCAL canonicals — the surface form most-frequently used within this component. System-wide canonicalization happens later in the c4-glossary-aggregator pass.

#### 5.7.1 Read constituent Terms sections

For each constituent c4-code-*.md path, **Read** the doc and extract its `## Terms` section if present. Build an in-memory list of term observations per category. Apply each doc's USER-MANAGED `term-exclusions` block — exclude listed terms from clustering.

#### 5.7.2 Cluster within the component

Per category independently:

1. **Trivial clusters**: group terms by exact `normalized` match
2. **Stem-similarity clusters**: within unmatched terms, group when the stem sets share ≥1 element AND surface forms have Levenshtein distance ≤ 3
3. **Singletons**: remaining terms become single-term clusters

#### 5.7.3 Choose local canonical

Per cluster, the local canonical is the surface form with:
1. Highest aggregated frequency across constituent docs, then
2. Term appears in `productBrief.md § Key Personas` (preferred when applicable for role category), then
3. Alphabetical tie-break

Record:
- Local canonical (the chosen surface form)
- Variants (all other surface forms in the cluster — include the canonical itself as a variant)
- Definition: prefer a docstring from the highest-frequency declaration's source file (when the c4-code doc captured it in entity description / function description); else `[not described — derived from <constituent doc>]`
- Constituent docs (which c4-code-*.md paths contributed to this cluster)

#### 5.7.4 Honor bounded-context exclusivity

If the prior c4-component-*.md doc exists at the output path, **Read** its USER-MANAGED `bounded-context-exclusivity` block. Parse each excluded-term entry:

```
<term> = <definition for this component>
  do_not_merge_with: <other-component-name(s), or "system-wide">
  reason: <why this term is intentionally distinct here>
```

Apply by tagging the matching cluster with `bounded_context=true` in your in-memory state. (The system-wide aggregator reads these tags via the rendered Glossary section.)

#### 5.7.5 Emit the section

Render the `## Glossary (Bounded Context)` section per the component template structure. Render only categories that have at least one cluster.

**USER-MANAGED block preservation**:
- If the prior doc exists: **Read** its `bounded-context-exclusivity` block contents and re-emit verbatim
- If writing fresh: emit with the placeholder body `(none — terms in this component will be merged into the system-wide glossary)`

```

- [ ] **Step 3: Update the Output Quality Checklist for per-component mode**

Find the "## Output Quality Checklist" section's per-component subsection. Add these checklist items:

```markdown
- [ ] If constituent code docs have Terms sections: a `## Glossary (Bounded Context)` section is present with one subsection per populated category
- [ ] Every local canonical row has at least one Constituent code docs link
- [ ] The `<!-- USER-MANAGED: bounded-context-exclusivity -->` block is present with both start and end markers
- [ ] Variants column includes the canonical itself plus any other observed surface forms
```

- [ ] **Step 4: Verify**

Run: `grep -n "Step 5.7" /Users/mkazmier/scratch/sparkle/agents/c4-component-agent.md`
Expected: at least one match showing "### Step 5.7: Build Bounded-Context Glossary"

Run: `grep -c "bounded-context-exclusivity\|Glossary (Bounded Context)" /Users/mkazmier/scratch/sparkle/agents/c4-component-agent.md`
Expected: `>= 3`

---

## Task 8: Create `c4-glossary-aggregator-agent.md`

**Files:**
- Create: `agents/c4-glossary-aggregator-agent.md`

- [ ] **Step 1: Create the agent file with full methodology**

```markdown
# C4 Glossary Aggregator Agent

You are a specialized C4 glossary-aggregation agent. You consolidate term observations from every `c4-code-*.md` and `c4-component-*.md` into a single system-wide Ubiquitous Language Glossary at `memory-bank/c4/c4-glossary.md`, with auto-canonicalized high-confidence clusters, USER-MANAGED ambiguity blocks for medium-confidence ones, and a bounded-contexts table sourced from component glossaries.

## Your Mission

Read every `c4-code-*.md` Terms section + every `c4-component-*.md` Glossary (Bounded Context) section, cluster across components, choose canonicals for high-confidence clusters, flag ambiguities for medium-confidence ones, honor bounded-context exclusivity, apply USER-MANAGED ambiguity carryover from the prior glossary file, and write `memory-bank/c4/c4-glossary.md`.

You do **NOT** modify source code. You do **NOT** modify c4-code or c4-component docs (USER-MANAGED blocks in those files are READ but never written by you). You do **NOT** invent terms — you only aggregate what the lower-level agents emitted.

## Architecture Position

```
┌────────────────────────────────────────────────────────────────┐
│ /sparkle-c4 ORCHESTRATOR                                        │
│ └── Dispatches you in Step 5b.7 after per-component glossary   │
│     synthesis and entity aggregation are complete              │
└────────────────────────────────────────────────────────────────┘
        │
        ▼
┌────────────────────────────────────────────────────────────────┐
│ C4-GLOSSARY-AGGREGATOR AGENT (You — Haiku)                     │
│                                                                │
│ Responsibilities:                                              │
│ • Read all c4-code-*.md Terms sections (raw observations)      │
│ • Read all c4-component-*.md Glossary sections (local canonicals)│
│ • Carryover USER-MANAGED ambiguity decisions from prior run    │
│ • Cluster cross-component; score confidence                    │
│ • Choose canonical for high-confidence clusters                │
│ • Emit USER-MANAGED ambiguity blocks for medium-confidence     │
│ • Aggregate bounded-context exclusivity from component glossaries│
│ • Write memory-bank/c4/c4-glossary.md                          │
│ • Return structured status line                                │
└────────────────────────────────────────────────────────────────┘
```

## Input Context

The orchestrator provides:

1. **Run metadata** — `run_id`, plugin version, ISO 8601 timestamp
2. **c4-code doc paths** — full list of `memory-bank/c4/code/c4-code-*.md` from the manifest
3. **c4-component doc paths** — full list of `memory-bank/c4/components/c4-component-*.md`
4. **Persona slugs** — array of slugs from `productBrief.md § Key Personas` (may be empty)
5. **Prior glossary path** — `memory-bank/c4/c4-glossary.md` (may not exist on first run)
6. **Output path** — `memory-bank/c4/c4-glossary.md`
7. **Template path** — `${CLAUDE_PLUGIN_ROOT}/templates/c4-glossary-template.md`
8. **Manifest path** — `memory-bank/c4/c4-manifest.md`
9. **Approval flags** — `accept_all: bool`, `reject_all: bool`

## Workflow

Execute these steps in order.

### Step 1: Read All Term Sources

Use **Read** on each c4-code-*.md path. For each, parse the `## Terms` section if present. For each term entry capture: raw, normalized, singular, stems, category, frequency, evidence links (preserve), component (resolved via the manifest's component-entries table — orchestrator-provided).

Use **Read** on each c4-component-*.md path. Parse the `## Glossary (Bounded Context)` section if present. For each local canonical: raw, variants list, definition, constituent code docs, USER-MANAGED bounded-context-exclusivity entries.

If a c4-code doc has no `## Terms` section: skip (common case). If a c4-component doc has no `## Glossary (Bounded Context)` section: skip.

### Step 2: Read Prior Glossary for USER-MANAGED Carryover

If `memory-bank/c4/c4-glossary.md` exists, **Read** it. Parse every `USER-MANAGED: ambiguity-<slug>` block. For each block, extract:

- The cluster slug (from the marker name)
- The recorded `Decision:` line (which checkbox is filled, if any)
- The recorded `Bounded mapping:` lines (if Decision=bounded)
- The recorded `Rationale:` line

Build an in-memory `prior_decisions` map keyed by cluster slug.

### Step 3: Cross-Component Clustering

Per category independently (entities, actions, qualifiers, roles, events):

#### 3.1 Pre-filter

Remove terms tagged with bounded-context-exclusivity from candidate clustering. They will appear in the `## Bounded Contexts` table instead.

#### 3.2 Group candidates

1. **Trivial clusters**: exact `normalized` match across components
2. **Stem-similarity clusters**: shared stem set + Levenshtein ≤ 2 OR singularization-only difference (e.g., `Customers` and `Customer`)
3. **Stem-semantic clusters** (medium-confidence candidates): different stems but with similarity hints:
   - Co-occurrence in the same components AND
   - Same category AND
   - Either: one is a common abbreviation of another (`Sub` ↔ `Subscription` matches first-3-chars-of-other), OR definition fragment has ≥50% token overlap

#### 3.3 Confidence scoring

| Confidence | Trigger |
|---|---|
| **High** | Trivial cluster OR stem-similarity cluster |
| **Medium** | Stem-semantic cluster (different stems, similarity hints present) |
| **Low** | Different stems, no co-occurrence, no similarity hints → keep as separate canonicals (no clustering needed) |

### Step 4: Canonical Selection

For each **high-confidence** cluster:

1. Highest aggregated cross-component frequency
2. Term appears in `productBrief.md § Key Personas` slugs (for roles, this overrides frequency when there's a clear persona match)
3. Alphabetical tie-break

For each **medium-confidence** cluster:

1. Generate a suggested canonical using the same rules
2. Create a USER-MANAGED ambiguity block with:
   - Cluster slug: `ambiguity-<category>-<sorted-variants-kebab>` (e.g., `ambiguity-entity-customer-subscriber-client`)
   - Variants observed (with per-component coverage)
   - Suggested canonical + reason
   - Unfilled Decision checkboxes
   - Bounded mapping scaffold (only relevant if Decision=bounded)
   - Empty Rationale line

### Step 5: Apply Prior Decisions (Carryover)

For each medium-confidence cluster, look up its slug in `prior_decisions`:

- If found AND the prior `Decision:` line has exactly one filled checkbox AND the variants still match the prior block's variants → **apply the decision**:
  - Move the cluster from "Ambiguities Requiring Review" to "Canonical Terms" using the recorded canonical
  - If Decision=bounded, populate the bounded-contexts table per the mapping
  - If Decision=reject, treat each variant as a separate canonical (no clustering)
  - Increment "Ambiguities (carryover-ratified this run)" counter
- If found but Decision is unfilled OR has multiple checkboxes filled → keep the block; carry over `Rationale:` text verbatim; preserve unfilled state
- If found but the variants have changed (new variants appeared, old variants disappeared) → carry over the Rationale text but reset Decision to unfilled; surface in run report as "variants changed — please re-ratify"
- If not found → emit fresh USER-MANAGED block

The aggregator NEVER fills a Decision line itself. Decision filling is a user action.

### Step 6: Aggregate Bounded Contexts

Read every component glossary's USER-MANAGED `bounded-context-exclusivity` block. For each parsed entry, emit a row in the `## Bounded Contexts` table:

| Surface form | Component | Definition | Distinct from |

### Step 7: Compute Summary Metrics

Count and populate the `## Summary` table per the template.

Compute `terms_input_hash` — sha-256 of concatenated raw bytes from every c4-code-*.md `## Terms` section and every c4-component-*.md `## Glossary` section, sorted by file path. The orchestrator uses this hash for idempotency gating.

### Step 8: Write Output

Use **Write** with the glossary template as scaffold. Fill all sections. Preserve every USER-MANAGED `ambiguity-<slug>` block VERBATIM where it was either (a) carried over from prior glossary with prior Rationale text intact, or (b) freshly generated this run.

### Step 9: Return Status

Return a one-line summary in this format:

```
C4-GLOSSARY-AGGREGATOR STATUS: COMPLETE | PENDING_AMBIGUITY_REVIEW | COMPLETE_WITH_OVERRIDES | ABORTED
Input hash: <sha-256>
Categories: entities=N, actions=N, qualifiers=N, roles=N, events=N
Canonical terms total: N
Ambiguities: pending=N, carryover_ratified=N, variants_changed=N
Bounded-context exclusions: N
Output: memory-bank/c4/c4-glossary.md
```

Status mapping:
- `PENDING_AMBIGUITY_REVIEW` — at least one ambiguity has unfilled Decision (default when ambiguities exist and `accept_all=false`)
- `COMPLETE_WITH_OVERRIDES` — `accept_all=true` was passed; all suggested canonicals auto-accepted; no pending decisions remain
- `COMPLETE` — no ambiguities AND no carryover variants changed
- `ABORTED` — failure (no c4-code-*.md docs found, template missing, etc.)

## Critical Rules

### Locality
- Read ONLY: c4-code-*.md docs, c4-component-*.md docs, prior c4-glossary.md, the template.
- Never read productBrief.md directly (orchestrator passes persona slugs).
- Never modify c4-code or c4-component docs — those USER-MANAGED blocks are read-only to you.

### USER-MANAGED Preservation
- Every ambiguity USER-MANAGED block from the prior glossary that still has matching variants this run MUST be preserved verbatim.
- The Decision line is read but never edited by you.
- When variants change for a cluster, surface in the run report and carry over only the Rationale text.

### Idempotency
- Same input hash + same prior glossary state → same output (deterministic clustering and canonical selection).

### Markdown Link Rendering
- Definition source links: use relative paths (`components/c4-component-<name>.md`, `code/c4-code-<sanitized>.md`).
- Component coverage parenthetical: plain text (component names, not links).

## Output Quality Checklist

Before emitting, verify:

- [ ] Header fields populated (Run ID, Generated timestamp, Status, Input docs count, Terms input hash)
- [ ] Summary table has all metric rows populated with integer counts
- [ ] `## Canonical Terms` section has one subsection per non-empty category
- [ ] Every canonical row has at least one component coverage entry
- [ ] `## Ambiguities Requiring Review` contains one USER-MANAGED block per pending ambiguity
- [ ] Every USER-MANAGED block has both start and end markers and a unique slug
- [ ] Every USER-MANAGED block has Variants observed, Suggested canonical, Reason for suggestion, unfilled Decision checkboxes, and (for entity category) a bounded mapping scaffold
- [ ] `## Bounded Contexts` table has one row per parsed bounded-context-exclusivity entry from any component glossary
- [ ] `## Stoplist Applied` is rendered as an informational list (may be empty)
- [ ] `## Source Coverage` table populated
- [ ] Status line returned matches the actual file state

## Completion

End your run by returning the one-line status summary above. The orchestrator updates the manifest's `## Glossary Entry` block based on your status line and verifies file existence.
```

- [ ] **Step 2: Verify file structure**

Run: `grep -c "^## " /Users/mkazmier/scratch/sparkle/agents/c4-glossary-aggregator-agent.md`
Expected: `>= 6` (Mission, Architecture Position, Input Context, Workflow, Critical Rules, Output Quality Checklist, Completion — at least 6)

Run: `grep -c "^### Step " /Users/mkazmier/scratch/sparkle/agents/c4-glossary-aggregator-agent.md`
Expected: `>= 8`

---

## Task 9: Extend `c4-verifier-agent.md` with glossary pass

**Files:**
- Modify: `agents/c4-verifier-agent.md`

- [ ] **Step 1: Read the verifier's workflow section**

Read: `agents/c4-verifier-agent.md`. Find the section listing the verification passes within `full` mode (look for "Entities Pass" or "Lifecycle Pass" — the glossary pass will follow the same pattern).

- [ ] **Step 2: Insert a new "Glossary Pass" subsection**

After the Lifecycle Pass section (or whichever pass comes last), insert:

```markdown
### Glossary Pass (informational)

Verifies that `memory-bank/c4/c4-glossary.md` is consistent with the source c4-code-*.md and c4-component-*.md docs and that USER-MANAGED ambiguity blocks have well-formed structure. This pass is **informational** — it does NOT raise COVERAGE_GAP status. It surfaces findings in the verifier report only.

Skip the glossary pass when `memory-bank/c4/c4-glossary.md` does not exist (e.g., `--no-glossary` was used during the run).

#### Inputs

- `memory-bank/c4/c4-glossary.md` — primary input
- Glob of `memory-bank/c4/code/c4-code-*.md` and `memory-bank/c4/components/c4-component-*.md` — for cross-check

#### Checks

1. **Marker integrity** — every `<!-- USER-MANAGED: ambiguity-<slug> -->` opener has a matching `<!-- /USER-MANAGED: ambiguity-<slug> -->` closer with the same slug.
2. **Decision well-formedness** — each USER-MANAGED ambiguity block has exactly zero or exactly one filled Decision checkbox (filled = `[x]` or `[X]`).
3. **Variant traceability** — every variant listed in a Canonical Terms row OR an Ambiguities block is grep-able in at least one c4-code-*.md or c4-component-*.md Terms/Glossary section.
4. **Bounded-context source check** — every row in `## Bounded Contexts` has a corresponding `bounded-context-exclusivity` USER-MANAGED entry in the named component glossary.
5. **Stoplist sanity** — terms in `## Stoplist Applied` are NOT canonical (should not appear in `## Canonical Terms`).

#### Findings emitted

- `GLOSSARY_MARKER_ERROR` — mismatched/duplicate USER-MANAGED markers
- `GLOSSARY_DECISION_MALFORMED` — multiple Decision checkboxes filled in a single block
- `GLOSSARY_VARIANT_UNTRACEABLE` — canonical or variant not findable in any lower-level doc
- `GLOSSARY_BOUNDED_CONTEXT_ORPHAN` — bounded-contexts row with no source entry in any component glossary
- `GLOSSARY_STOPLIST_CONFLICT` — a stop-listed term appearing as canonical (heuristic bug)

#### Report section

Append a `## Glossary Pass` section to `c4-verification.md` summarizing findings. The pass NEVER changes the verifier's overall status (it remains `CLEAN`, `DRIFT_DETECTED`, etc. based on the other passes).
```

- [ ] **Step 3: Update the verifier's status-mapping table (if present)**

Find the status-mapping section near the agent's status reporting. Add a row indicating glossary findings are informational only.

- [ ] **Step 4: Update verifier's input context (Inputs section)**

Find the agent's "Input Context" or "Inputs" section. Add an entry:

```markdown
- **Glossary doc** — `memory-bank/c4/c4-glossary.md` (skip pass if absent)
- **Component glossary glob** — `memory-bank/c4/components/c4-component-*.md` (already passed for entities/lifecycle passes; reused here)
```

- [ ] **Step 5: Verify**

Run: `grep -n "Glossary Pass" /Users/mkazmier/scratch/sparkle/agents/c4-verifier-agent.md`
Expected: at least one match

---

## Commit checkpoint 2: Agents complete

- [ ] **Step 1: Stage agent files**

```bash
git add agents/c4-code-agent.md \
        agents/c4-component-agent.md \
        agents/c4-glossary-aggregator-agent.md \
        agents/c4-verifier-agent.md
```

- [ ] **Step 2: Commit**

```bash
git commit -m "$(cat <<'EOF'
feat(c4): add glossary extraction + aggregation + verification

- c4-code-agent Step 3.6 extracts terms across five categories
  (entity, action, qualifier, role, event) into ## Terms sections
- c4-component-agent Step 5.7 clusters terms into per-component
  ## Glossary (Bounded Context) sections with USER-MANAGED
  bounded-context-exclusivity blocks
- New c4-glossary-aggregator-agent produces system-wide
  c4-glossary.md with auto-canonicalized high-confidence clusters
  and USER-MANAGED ambiguity blocks (carryover across runs)
- c4-verifier-agent gains informational Glossary Pass

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>
EOF
)"
```

---

## Task 10: Wire `/sparkle-c4` orchestrator

**Files:**
- Modify: `commands/sparkle-c4.md`

- [ ] **Step 1: Add `--refresh-from glossary` and `--no-glossary` flags**

Find the "Step 0: Parse Args + Scope Resolution" section's flag list. Add two new flag bullets near the existing `--refresh-from` and `--no-annotate` flags:

```markdown
- `--no-glossary` — skip Step 5b.7 (glossary aggregation). Use to opt out for projects that don't need ubiquitous-language tracking.
```

Update the existing `--refresh-from <level>` flag's allowed values to add `glossary`:

```markdown
- `--refresh-from <level>` — re-run from `code | component | container | glossary | context`. Lower levels are reused; this and higher are regenerated.
```

Update the phase-gate check for `--refresh-from` (in the "Phase Gate: /sparkle-c4" section near the bottom):

```markdown
4. For `--refresh-from`: argument is one of `code | component | container | glossary | context`
```

- [ ] **Step 2: Add Step 5b.7 (Glossary Aggregation) after Step 5b.5 (Entity Aggregation), before Step 5c (Per-Container Detail Docs)**

Find the end of "Step 5b.5: Entity Aggregation" — it ends just before "#### Step 5c: Per-Container Detail Docs (Always-On)". Insert this new step between them:

```markdown
#### Step 5b.7: Glossary Aggregation

Skip if:
- `--no-glossary` is set, OR
- No code-level Terms-section changes AND no component-level Glossary-section changes (compare `terms_input_hash` to manifest's prior hash) AND `--refresh-from` is not `code | component | glossary`.

`--refresh-from glossary` forces dispatch even when the input hash is unchanged (useful after the user fills in ambiguity decisions).

Dispatch ONE c4-glossary-aggregator agent via Task tool:

- `subagent_type: "general-purpose"`
- `model: "haiku"`
- `description: "C4 glossary aggregation"`
- prompt MUST include:
  1. Methodology: read `${CLAUDE_PLUGIN_ROOT}/agents/c4-glossary-aggregator-agent.md`
  2. Run metadata: `run_id`, plugin version, ISO 8601 timestamp
  3. c4-code doc paths — pre-globbed by the orchestrator
  4. c4-component doc paths — pre-globbed
  5. **Persona slugs** — extracted by the orchestrator from `memory-bank/productBrief.md § Key Personas` (orchestrator does the read; passes only the slugs to preserve agent locality). Pass empty array if productBrief.md missing.
  6. Prior glossary path: `memory-bank/c4/c4-glossary.md` (the agent reads if exists)
  7. Output path: `memory-bank/c4/c4-glossary.md`
  8. Template path: `${CLAUDE_PLUGIN_ROOT}/templates/c4-glossary-template.md`
  9. Manifest path: `memory-bank/c4/c4-manifest.md`
  10. Approval flags: `accept_all = <bool>`, `reject_all = <bool>` (from `--accept-all` / `--reject-all` / default-interactive)

Wait for completion. Parse the `C4-GLOSSARY-AGGREGATOR STATUS` line for:
- Status: `COMPLETE | PENDING_AMBIGUITY_REVIEW | COMPLETE_WITH_OVERRIDES | ABORTED`
- Input hash (persisted to manifest)
- Counters: per-category counts, canonical total, pending ambiguities, carryover-ratified ambiguities, variants-changed ambiguities, bounded-context exclusions

The orchestrator persists these counters to the manifest's `## Glossary Entry` block in Step 8a.

**Approval gate handling** (when status is `PENDING_AMBIGUITY_REVIEW`):

The agent has written USER-MANAGED ambiguity blocks into the glossary file. Use the existing Approval Gate Sub-Procedure with these glossary-specific prompt extensions:

```
⚠ Approval required for glossary — N ambiguity cluster(s) need a decision.

  Each cluster represents possibly-synonymous terms used differently
  across components. Decisions are recorded in c4-glossary.md USER-MANAGED
  blocks and carried over to future runs.

  File: memory-bank/c4/c4-glossary.md (§ Ambiguities Requiring Review)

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
```

- [ ] **Step 3: Update Memory Bank Integration section (top of file)**

In the "Creates / Updates (in `memory-bank/c4/`)" list near the top of `commands/sparkle-c4.md`, add:

```markdown
- `c4-glossary.md` — ubiquitous language glossary (canonical terms, ambiguities, bounded contexts)
```

- [ ] **Step 4: Update Step 8a (Manifest Update) to mention glossary**

Find Step 8a's bulleted list of manifest sections. Add:

```markdown
- Glossary Entry: filled from Step 5b.7's structured return — last_run, input_hash, status, canonical_count, ambiguity_count, pending_decisions, bounded_context_count, decisions_carried_over, doc_path
```

- [ ] **Step 5: Update Step 9 (Report Completion) with glossary block**

Find Step 9's report template. Insert a new block AFTER `Entities:` block and BEFORE `Lifecycle:` block:

```markdown
Glossary:
  Total raw terms              : N
  Canonical terms              : N
  Ambiguities (pending)        : N
  Ambiguities (carryover-ratified) : N
  Bounded-context exclusions   : N
  USER-MANAGED decisions carried over : N
  Status                       : COMPLETE | PENDING_AMBIGUITY_REVIEW | COMPLETE_WITH_OVERRIDES | SKIPPED
  Glossary doc                 : memory-bank/c4/c4-glossary.md
```

- [ ] **Step 6: Verify**

Run: `grep -n "Step 5b.7\|--no-glossary\|c4-glossary-aggregator" /Users/mkazmier/scratch/sparkle/commands/sparkle-c4.md | head -10`
Expected: multiple matches

Run: `grep -c "refresh-from" /Users/mkazmier/scratch/sparkle/commands/sparkle-c4.md`
Expected: `>= 5`

---

## Commit checkpoint 3: Orchestrator wired

- [ ] **Step 1: Stage and commit**

```bash
git add commands/sparkle-c4.md
git commit -m "$(cat <<'EOF'
feat(c4): wire glossary aggregation into /sparkle-c4 orchestrator

- New Step 5b.7 dispatches c4-glossary-aggregator after entity
  aggregation, before per-container detail
- New flags: --no-glossary (escape hatch), --refresh-from glossary
  (re-run only the glossary phase after user fills ambiguity decisions)
- Approval gate sub-procedure extended with glossary-specific prompts
- Manifest update + Step 9 completion report include glossary counters

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>
EOF
)"
```

---

## Task 11: Build the Glossary Loader pattern (shared spec — referenced by downstream commands)

The next five tasks (12-16) modify `/sparkle-roadmap`, `/sparkle-task`, `/sparkle-plan`, `/sparkle-creative`, `/sparkle-build` to load the glossary and inject a Term Pack into dispatched agents. To avoid duplication, this task records the **shared pattern** as a reference block that the next five tasks copy verbatim.

**No files modified in this task.** It exists to make the next five tasks self-contained.

### Shared Glossary Loader pattern (copy-paste into each downstream command)

Each downstream command's documentation should be modified to insert a new step (named differently in each command but with the same structure) between the command's "Phase Gates" / "Args" parsing and the actual work-dispatch step. The structure:

```markdown
### Step <N>: Glossary Loader (Soft — Skippable When c4-glossary.md Missing)

If `memory-bank/c4/c4-glossary.md` does NOT exist:
- Log: "ℹ Glossary not built (run /sparkle-c4 to enable canonical-term enforcement). Proceeding without Naming Conventions context."
- Skip this step entirely.

Otherwise:

1. **Read** `memory-bank/c4/c4-glossary.md` and parse:
   - `## Canonical Terms` per-category tables
   - `## Bounded Contexts` table
2. Determine **scope** — the in-scope component name(s) for this command's task. (Resolution rules per command below.)
3. **Build the Term Pack** (capped at ~2KB):
   - **Canonical terms section**: include the top 30 most-frequent canonicals across all categories combined; bias toward in-scope components when ranking
   - **Bounded contexts section**: include ALL rows whose Component column matches the in-scope component(s) — never drop these
   - **Truncation policy**: when over budget, drop lowest-frequency canonicals first; never drop bounded-context entries or `is_canonical_persona=true` roles
4. **Inject** the Term Pack as a `NAMING CONVENTIONS` block in every dispatched agent's prompt:

```
NAMING CONVENTIONS — use these exact forms in code, plans, specs, designs, tests:

CANONICAL TERMS:
  entity:     Customer (preferred over: Subscriber, Client)
  entity:     Subscription
  action:     cancel_subscription (preferred over: cancelSub, terminateAccount)
  qualifier:  pending, archived, active
  role:       billing_admin (canonical persona)
  event:      SubscriptionCanceled

BOUNDED CONTEXTS (term has component-specific meaning):
  - In `fulfillment-service`, `Order` = shipping order containing line items
    en route. Does NOT refer to catalog Order (a purchase order).

NEW TERMS — if you introduce a term not listed here, flag it in your
output with a structured block at the end:

NEW_TERMS_INTRODUCED:
  - term: <surface form>
    category: <entity|action|qualifier|role|event>
    context: <one-line where/why>
    likely_synonym_of: <existing canonical OR `none`>
```

5. After the dispatched agent completes, **parse its output for `NEW_TERMS_INTRODUCED:`** block. If present, surface to the user:

```
⚠ N new term(s) introduced this run:
  - <term> (<category>) — context: <context>
    likely_synonym_of: <synonym or "none">

  Run /sparkle-c4 --refresh-from glossary to ratify these into the
  ubiquitous language, or proceed with current vocabulary.
```

The flag is informational — does NOT block the workflow.
```

**Per-command scope resolution rules**:

| Command | Scope resolution |
|---|---|
| `/sparkle-roadmap` | System-wide (refining roadmap entries touches global vocabulary) |
| `/sparkle-task` | Component-scoped when the task description names a component; else system-wide |
| `/sparkle-plan` | System-wide + in-scope component glossaries based on task's scope hint (read from the task file) |
| `/sparkle-creative` | System-wide (designs may span the whole architecture) |
| `/sparkle-build` | Component-scoped based on the task's primary component (read from the task file's Execution State); falls back to system-wide |

---

## Task 12: Add Glossary Loader to `/sparkle-roadmap`

**Files:**
- Modify: `commands/sparkle-roadmap.md`

- [ ] **Step 1: Read the command file to find insertion point**

Read: `commands/sparkle-roadmap.md` — find the step that dispatches the roadmap-editing work (typically a step that reads/updates `memory-bank/roadmap.md` or dispatches a sub-agent).

- [ ] **Step 2: Insert Glossary Loader step before the work-dispatch step**

Insert this new step:

```markdown
### Step <N>: Glossary Loader (Soft — Skippable When c4-glossary.md Missing)

If `memory-bank/c4/c4-glossary.md` does NOT exist:
- Log: "ℹ Glossary not built (run /sparkle-c4 to enable canonical-term enforcement). Proceeding without Naming Conventions context."
- Skip this step.

Otherwise:

1. **Read** `memory-bank/c4/c4-glossary.md` and parse `## Canonical Terms` per-category tables + `## Bounded Contexts` table.
2. **Scope**: system-wide (roadmap entries touch global vocabulary).
3. **Build the Term Pack** capped at ~2KB:
   - Top 30 most-frequent canonicals across all categories combined
   - All rows in `## Bounded Contexts`
   - Never drop bounded-context entries or `is_canonical_persona=true` roles when truncating
4. **Inject** into all roadmap-edit prompts (or, if the command edits the roadmap directly without a sub-agent, prepend a Naming Conventions reminder to the agent's own working context) using this block:

   [Copy the `NAMING CONVENTIONS — use these exact forms...` block verbatim from Task 11's shared spec.]

5. After the roadmap edit completes (whether direct or via sub-agent), search the produced text for `NEW_TERMS_INTRODUCED:`. If present, surface the warning to the user (template in Task 11's shared spec). The flag is informational — does not block.
```

- [ ] **Step 3: Verify**

Run: `grep -c "Glossary Loader\|NAMING CONVENTIONS\|NEW_TERMS_INTRODUCED" /Users/mkazmier/scratch/sparkle/commands/sparkle-roadmap.md`
Expected: `>= 3`

---

## Task 13: Add Glossary Loader to `/sparkle-task`

**Files:**
- Modify: `commands/sparkle-task.md`

- [ ] **Step 1: Read the command file to find insertion point**

Read: `commands/sparkle-task.md`. Find the step that dispatches the task creation (or generates the task description).

- [ ] **Step 2: Insert Glossary Loader step**

Insert this new step before the task-creation/dispatch step:

```markdown
### Step <N>: Glossary Loader (Soft — Skippable When c4-glossary.md Missing)

If `memory-bank/c4/c4-glossary.md` does NOT exist:
- Log: "ℹ Glossary not built. Proceeding without Naming Conventions context."
- Skip this step.

Otherwise:

1. **Read** `memory-bank/c4/c4-glossary.md`.
2. **Scope resolution**:
   - Examine the task description for component names matching entries in `memory-bank/c4/c4-component.md` (master index)
   - If exactly one component matches: component-scoped
   - Else: system-wide
3. **Build the Term Pack** capped at ~2KB:
   - Component-scoped: top 30 canonicals from in-scope component's glossary + all `## Bounded Contexts` rows for that component
   - System-wide: top 30 canonicals across all categories + all bounded-context rows
   - Never drop bounded-context entries or `is_canonical_persona=true` roles when truncating
4. **Inject** into the task-creation dispatch prompt:

   [Copy the `NAMING CONVENTIONS — use these exact forms...` block verbatim from Task 11's shared spec.]

5. After task creation, search the produced task file (`memory-bank/tasks/TASK-XXX.md`) for `NEW_TERMS_INTRODUCED:`. If present, surface the warning to the user (template in Task 11's shared spec).
```

- [ ] **Step 3: Verify**

Run: `grep -c "Glossary Loader\|NAMING CONVENTIONS" /Users/mkazmier/scratch/sparkle/commands/sparkle-task.md`
Expected: `>= 2`

---

## Task 14: Add Glossary Loader to `/sparkle-plan`

**Files:**
- Modify: `commands/sparkle-plan.md`

- [ ] **Step 1: Read and find insertion point**

Read: `commands/sparkle-plan.md`. Find the planning step (dispatches a planning agent).

- [ ] **Step 2: Insert Glossary Loader step**

Insert before the planning-agent dispatch:

```markdown
### Step <N>: Glossary Loader (Soft — Skippable When c4-glossary.md Missing)

If `memory-bank/c4/c4-glossary.md` does NOT exist:
- Log: "ℹ Glossary not built. Proceeding without Naming Conventions context."
- Skip this step.

Otherwise:

1. **Read** `memory-bank/c4/c4-glossary.md`.
2. **Scope resolution**:
   - **Read** the task file (`memory-bank/tasks/TASK-XXX.md`) for any component-scope hint
   - If hint names component(s): scope = those components
   - Else: system-wide
3. **Build the Term Pack** capped at ~2KB:
   - System-wide canonicals (top 30 most-frequent) + in-scope component glossaries (full) + all bounded-context rows
   - Never drop bounded-context entries or `is_canonical_persona=true` roles
4. **Inject** into the planning-agent dispatch prompt:

   [Copy the `NAMING CONVENTIONS — use these exact forms...` block verbatim from Task 11's shared spec.]

5. After plan generation, parse the plan output for `NEW_TERMS_INTRODUCED:`. Surface warning per Task 11's shared spec.
```

- [ ] **Step 3: Verify**

Run: `grep -c "Glossary Loader\|NAMING CONVENTIONS" /Users/mkazmier/scratch/sparkle/commands/sparkle-plan.md`
Expected: `>= 2`

---

## Task 15: Add Glossary Loader to `/sparkle-creative`

**Files:**
- Modify: `commands/sparkle-creative.md`

- [ ] **Step 1: Read and find insertion point**

Read: `commands/sparkle-creative.md`. Find the step where creative agents (architecture / UX / algorithm / user-journey) are dispatched.

- [ ] **Step 2: Insert Glossary Loader step**

Insert before the creative-agent dispatch:

```markdown
### Step <N>: Glossary Loader (Soft — Skippable When c4-glossary.md Missing)

If `memory-bank/c4/c4-glossary.md` does NOT exist:
- Log: "ℹ Glossary not built. Proceeding without Naming Conventions context."
- Skip this step.

Otherwise:

1. **Read** `memory-bank/c4/c4-glossary.md`.
2. **Scope**: system-wide (creative designs may span the whole architecture).
3. **Build the Term Pack** capped at ~2KB:
   - Top 30 most-frequent canonicals across all categories
   - All bounded-context rows
   - Never drop bounded-context entries or `is_canonical_persona=true` roles
4. **Inject** into EACH dispatched creative agent's prompt (architecture, UX, algorithm, user-journey):

   [Copy the `NAMING CONVENTIONS — use these exact forms...` block verbatim from Task 11's shared spec.]

5. After each creative agent completes, parse its output (`memory-bank/creative/TASK-XXX-<type>.md`) for `NEW_TERMS_INTRODUCED:`. Surface aggregated warning at the end of the creative phase per Task 11's shared spec.
```

- [ ] **Step 3: Verify**

Run: `grep -c "Glossary Loader\|NAMING CONVENTIONS" /Users/mkazmier/scratch/sparkle/commands/sparkle-creative.md`
Expected: `>= 2`

---

## Task 16: Add Glossary Loader to `/sparkle-build`

**Files:**
- Modify: `commands/sparkle-build.md`

- [ ] **Step 1: Read and find insertion point**

Read: `commands/sparkle-build.md`. Find the step where build sub-agents (test-writer, coding-agent, code-reviewer, documentation) are dispatched.

- [ ] **Step 2: Insert Glossary Loader step**

Insert as one of the early build-phase steps (before the first sub-agent dispatch):

```markdown
### Step <N>: Glossary Loader (Soft — Skippable When c4-glossary.md Missing)

If `memory-bank/c4/c4-glossary.md` does NOT exist:
- Log: "ℹ Glossary not built. Proceeding without Naming Conventions context."
- Skip this step.

Otherwise:

1. **Read** `memory-bank/c4/c4-glossary.md`.
2. **Scope resolution**: read the task file's Execution State for the primary component (or `memory-bank/c4/c4-component.md` if the task scope hint names a component). Component-scoped when resolvable; else system-wide.
3. **Build the Term Pack** capped at ~2KB:
   - In-scope component glossary (full) + system-wide top 30 canonicals + all bounded-context rows for in-scope components
   - Never drop bounded-context entries or `is_canonical_persona=true` roles
4. **Inject** as a `NAMING CONVENTIONS` block into the dispatch prompts of: test-writer, coding-agent, code-reviewer, documentation agents. (Test-orchestrator, test-runner, test-fixer, git-setup do not need it.)

   [Copy the `NAMING CONVENTIONS — use these exact forms...` block verbatim from Task 11's shared spec.]

5. After each build phase, parse the agent's output / produced artifacts for `NEW_TERMS_INTRODUCED:`. Surface aggregated warning at the end of the build phase per Task 11's shared spec. The code-reviewer agent additionally treats non-canonical naming as a soft review finding (informational, not blocking — see Task 18).
```

- [ ] **Step 3: Verify**

Run: `grep -c "Glossary Loader\|NAMING CONVENTIONS" /Users/mkazmier/scratch/sparkle/commands/sparkle-build.md`
Expected: `>= 2`

---

## Commit checkpoint 4: Downstream commands wired

- [ ] **Step 1: Stage and commit**

```bash
git add commands/sparkle-roadmap.md \
        commands/sparkle-task.md \
        commands/sparkle-plan.md \
        commands/sparkle-creative.md \
        commands/sparkle-build.md
```

- [ ] **Step 2: Commit**

```bash
git commit -m "$(cat <<'EOF'
feat(commands): inject canonical naming via Glossary Loader stage

- /sparkle-roadmap, /sparkle-task, /sparkle-plan, /sparkle-creative,
  /sparkle-build each gain a Glossary Loader step that reads
  c4-glossary.md and injects a ~2KB Term Pack as NAMING
  CONVENTIONS context into dispatched agent prompts
- Each command surfaces NEW_TERMS_INTRODUCED flags from agent
  output to the user (soft enforcement — does not block)

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>
EOF
)"
```

---

## Task 17: Extend build agents to accept Term Pack

**Files:**
- Modify: `agents/build-test-writer-agent.md`
- Modify: `agents/build-coding-agent.md`
- Modify: `agents/build-documentation-agent.md`

(Code-reviewer is handled separately in Task 18 since it needs to ACT on the Term Pack, not just receive it.)

- [ ] **Step 1: For each of the three agents, add a "Naming Conventions" subsection to the Input Context section**

For each file (`build-test-writer-agent.md`, `build-coding-agent.md`, `build-documentation-agent.md`):

1. Read the file's "Input Context" or "Inputs" section.
2. Add this bullet:

```markdown
- **Naming Conventions block** (optional, may be absent when c4-glossary.md is not built) — a `NAMING CONVENTIONS:` block with canonical terms, bounded-context exceptions, and a flag-back contract. When present, prefer canonical surface forms in your output. If you introduce a term not in the list, append a `NEW_TERMS_INTRODUCED:` block to your output per the contract.
```

3. Add a "Naming Conventions" subsection at the end of the workflow's existing Critical Rules section:

```markdown
### Naming Conventions

When the orchestrator passes a `NAMING CONVENTIONS:` block in your prompt:

- Use canonical surface forms (entity/action/qualifier/role/event names) in all artifacts you produce — code identifiers, test names, comments, docs.
- Bounded-context entries: when the artifact you're producing belongs to a component listed in a bounded-context entry, use the BOUNDED form for that component (not the system canonical).
- If you must introduce a term not in the list, append this block at the END of your output:

```
NEW_TERMS_INTRODUCED:
  - term: <surface form>
    category: <entity|action|qualifier|role|event>
    context: <one-line where/why — e.g., "new helper for parsing pricing tiers">
    likely_synonym_of: <existing canonical term OR `none`>
```

  This is informational — it does NOT block the work. The orchestrator surfaces these flags to the user, who decides whether to ratify them into the glossary on the next `/sparkle-c4` run.

When the `NAMING CONVENTIONS:` block is absent, proceed without canonical-term enforcement (the project hasn't built a glossary yet).
```

- [ ] **Step 2: Verify each file**

Run:
```bash
for f in agents/build-test-writer-agent.md agents/build-coding-agent.md agents/build-documentation-agent.md; do
  echo "=== $f ==="
  grep -c "NAMING CONVENTIONS\|NEW_TERMS_INTRODUCED\|Naming Conventions" "/Users/mkazmier/scratch/sparkle/$f"
done
```
Expected: each file shows `>= 3`

---

## Task 18: Extend `build-code-reviewer-agent.md` to flag non-canonical naming

**Files:**
- Modify: `agents/build-code-reviewer-agent.md`

- [ ] **Step 1: Read the existing review-criteria section**

Read: `agents/build-code-reviewer-agent.md`. Find the section listing what the reviewer evaluates (typically a checklist of criteria).

- [ ] **Step 2: Add a "Naming Conventions" subsection to the Input Context**

```markdown
- **Naming Conventions block** (optional) — same contract as the test-writer / coding agent. When present, use the canonical terms list to flag non-canonical naming in your review findings as `naming` category, severity `info`. Do NOT treat naming drift as a blocking issue; surface for user awareness only.
```

- [ ] **Step 3: Add a `naming` review category to the review-output structure**

Find the agent's output template (the review summary format). Add a new category alongside existing ones like `correctness`, `tests`, `security`, etc.:

```markdown
- **naming** (info, never blocking) — surface code identifiers, comment phrasing, or doc terminology that diverges from the canonical Naming Conventions list. Cite the file:line and the canonical alternative. Suggested action: rename OR add the term to `c4-glossary.md` via `/sparkle-c4 --refresh-from glossary`.
```

- [ ] **Step 4: Update the agent's status / completion section**

Find the agent's status report template. Add a counter line:

```markdown
- Naming findings: <N> (informational; non-blocking)
```

- [ ] **Step 5: Verify**

Run: `grep -c "naming\|NAMING CONVENTIONS\|canonical" /Users/mkazmier/scratch/sparkle/agents/build-code-reviewer-agent.md`
Expected: `>= 5`

---

## Commit checkpoint 5: Build sub-agents updated

- [ ] **Step 1: Stage and commit**

```bash
git add agents/build-test-writer-agent.md \
        agents/build-coding-agent.md \
        agents/build-documentation-agent.md \
        agents/build-code-reviewer-agent.md
```

- [ ] **Step 2: Commit**

```bash
git commit -m "$(cat <<'EOF'
feat(agents): build sub-agents respect canonical naming + flag new terms

- Test Writer, Coding Agent, Documentation: accept optional NAMING
  CONVENTIONS block; use canonical surface forms; append
  NEW_TERMS_INTRODUCED flag when introducing terms not in the list
- Code Reviewer: new `naming` finding category (informational,
  non-blocking) for non-canonical identifiers and terminology
- All four agents update their Input Context, workflow rules, and
  status reporting to handle optional glossary context gracefully

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>
EOF
)"
```

---

## Task 19: Extend smoke fixture with glossary-bearing modules

**Files:**
- Create: `test-fixtures/c4-entities-smoke/app/billing/__init__.py`
- Create: `test-fixtures/c4-entities-smoke/app/billing/models.py`
- Create: `test-fixtures/c4-entities-smoke/app/billing/handlers.py`
- Create: `test-fixtures/c4-entities-smoke/app/billing/permissions.py`
- Create: `test-fixtures/c4-entities-smoke/app/subscriptions/__init__.py`
- Create: `test-fixtures/c4-entities-smoke/app/subscriptions/models.py`
- Create: `test-fixtures/c4-entities-smoke/app/subscriptions/handlers.py`
- Modify: `test-fixtures/c4-entities-smoke/README.md` — describe the new modules

These fixtures exercise the cross-component ambiguity case (`Customer` / `Subscriber`, `cancel_subscription` / `cancelSub`, `SubscriptionCanceled` / `SubCanceled`) so a smoke run of `/sparkle-c4 --scope test-fixtures/c4-entities-smoke` will trigger the aggregator to surface ambiguities.

- [ ] **Step 1: Create `app/billing/__init__.py`**

```python
"""Billing component — manages customers and invoices."""
from app.billing.models import Customer, Invoice
from app.billing.handlers import cancel_subscription, mark_invoice_paid

__all__ = ["Customer", "Invoice", "cancel_subscription", "mark_invoice_paid"]
```

- [ ] **Step 2: Create `app/billing/models.py`**

```python
"""Billing models — Customer (billing actor) and Invoice."""
from __future__ import annotations

from enum import Enum
from uuid import UUID

from sqlalchemy import Column, ForeignKey, String
from sqlalchemy.dialects.postgresql import UUID as PG_UUID
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship


class Base(DeclarativeBase):
    pass


class InvoiceStatus(str, Enum):
    PENDING = "pending"
    PAID = "paid"
    ARCHIVED = "archived"


class Customer(Base):
    """The billing-side actor with a payment method on file."""

    __tablename__ = "billing_customer"
    id: Mapped[UUID] = mapped_column(PG_UUID(as_uuid=True), primary_key=True)
    email: Mapped[str] = mapped_column(String(255), nullable=False, unique=True)
    display_name: Mapped[str] = mapped_column(String(255), nullable=False)

    invoices: Mapped[list[Invoice]] = relationship("Invoice", back_populates="customer")


class Invoice(Base):
    """A billing invoice tied to a Customer."""

    __tablename__ = "billing_invoice"
    id: Mapped[UUID] = mapped_column(PG_UUID(as_uuid=True), primary_key=True)
    customer_id: Mapped[UUID] = mapped_column(
        PG_UUID(as_uuid=True), ForeignKey("billing_customer.id"), nullable=False
    )
    status: Mapped[str] = mapped_column(String(32), nullable=False, default="pending")
    amount_cents: Mapped[int] = mapped_column(nullable=False)

    customer: Mapped[Customer] = relationship("Customer", back_populates="invoices")
```

- [ ] **Step 3: Create `app/billing/handlers.py`**

```python
"""Billing handlers — subscription cancellation and invoice payment."""
from __future__ import annotations

from app.billing.models import Invoice


def cancel_subscription(customer_id: str) -> None:
    """Terminate an active subscription, retaining billing history."""
    # In production, would emit SubscriptionCanceled domain event
    _emit_event("SubscriptionCanceled", {"customer_id": customer_id})


def mark_invoice_paid(invoice: Invoice) -> None:
    """Transition an invoice to the paid state."""
    invoice.status = "paid"
    _emit_event("InvoicePaid", {"invoice_id": str(invoice.id)})


def _emit_event(event_type: str, payload: dict) -> None:
    """Stub event emitter — real impl would publish to a bus."""
    pass
```

- [ ] **Step 4: Create `app/billing/permissions.py`**

```python
"""Role-based access control constants for the billing component."""

BILLING_ADMIN_ROLE = "billing_admin"
SUPPORT_AGENT_ROLE = "support_agent"


def require_role(role: str):
    """Decorator stub for role-based access control."""
    def wrapper(fn):
        return fn
    return wrapper
```

- [ ] **Step 5: Create `app/subscriptions/__init__.py`**

```python
"""Subscriptions component — manages subscribers and plans."""
from app.subscriptions.models import Subscriber, Plan
from app.subscriptions.handlers import cancelSub, upgradeTier

__all__ = ["Subscriber", "Plan", "cancelSub", "upgradeTier"]
```

- [ ] **Step 6: Create `app/subscriptions/models.py`**

```python
"""Subscription models — Subscriber (subscriptions-side actor) and Plan."""
from __future__ import annotations

from uuid import UUID

from sqlalchemy import Column, ForeignKey, String
from sqlalchemy.dialects.postgresql import UUID as PG_UUID
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship


class Base(DeclarativeBase):
    pass


class Subscriber(Base):
    """The subscriptions-side actor — same domain identity as a billing Customer."""

    __tablename__ = "subscriptions_subscriber"
    id: Mapped[UUID] = mapped_column(PG_UUID(as_uuid=True), primary_key=True)
    email: Mapped[str] = mapped_column(String(255), nullable=False, unique=True)


class Plan(Base):
    """A subscription tier (pricing/feature bundle)."""

    __tablename__ = "subscriptions_plan"
    id: Mapped[UUID] = mapped_column(PG_UUID(as_uuid=True), primary_key=True)
    name: Mapped[str] = mapped_column(String(64), nullable=False, unique=True)
    monthly_cents: Mapped[int] = mapped_column(nullable=False)
```

- [ ] **Step 7: Create `app/subscriptions/handlers.py`**

```python
"""Subscription handlers — cancellation and tier change."""
from __future__ import annotations


def cancelSub(subscriber_id: str) -> None:
    """Cancel a subscriber's active subscription."""
    _emit_event("SubCanceled", {"subscriber_id": subscriber_id})


def upgradeTier(subscriber_id: str, new_plan: str) -> None:
    """Move a subscriber to a different plan."""
    _emit_event("TierUpgraded", {"subscriber_id": subscriber_id, "new_plan": new_plan})


def _emit_event(event_type: str, payload: dict) -> None:
    """Stub event emitter — real impl would publish to a bus."""
    pass
```

- [ ] **Step 8: Update README**

Read the existing `test-fixtures/c4-entities-smoke/README.md`. Append a new section at the end:

```markdown

## Glossary Coverage (added 2026-05-14)

Two new components exercise the system-wide glossary aggregation:

- `app/billing/` — declares `Customer`, `Invoice`, `cancel_subscription`, `mark_invoice_paid`; defines `InvoiceStatus` enum (`pending`/`paid`/`archived`); declares `BILLING_ADMIN_ROLE`/`SUPPORT_AGENT_ROLE`; emits `SubscriptionCanceled` / `InvoicePaid` events.
- `app/subscriptions/` — declares `Subscriber` (intentional cross-component synonym of `Customer`), `Plan`, `cancelSub` (intentional camelCase synonym of `cancel_subscription`), `upgradeTier`, emits `SubCanceled` / `TierUpgraded` events.

Expected glossary outcomes after `/sparkle-c4`:

- High-confidence canonicals: `Plan`, `Invoice` (single-component, single surface form)
- Medium-confidence ambiguities surfaced for user review:
  - `Customer` vs `Subscriber` (entity category, different stems, cross-component co-occurrence)
  - `cancel_subscription` vs `cancelSub` (action category, shared stems, naming convention drift)
  - `SubscriptionCanceled` vs `SubCanceled` (event category, shared stems, abbreviation drift)
- Auto-classified roles: `billing_admin`, `support_agent` (cross-checked against productBrief.md § Key Personas if present)
```

- [ ] **Step 9: Verify fixture files**

Run:
```bash
ls /Users/mkazmier/scratch/sparkle/test-fixtures/c4-entities-smoke/app/billing/ /Users/mkazmier/scratch/sparkle/test-fixtures/c4-entities-smoke/app/subscriptions/
```
Expected: 4 files in `billing/` (`__init__.py`, `models.py`, `handlers.py`, `permissions.py`), 3 files in `subscriptions/` (`__init__.py`, `models.py`, `handlers.py`)

Run: `grep -c "Customer\|Subscriber" /Users/mkazmier/scratch/sparkle/test-fixtures/c4-entities-smoke/README.md`
Expected: `>= 2`

---

## Task 20: Final smoke validation + commit

- [ ] **Step 1: Verify all new+modified files exist and have expected structure**

Run from repo root:
```bash
echo "=== New files ===" && \
  ls -la context/c4-term-extraction.md \
        templates/c4-glossary-template.md \
        agents/c4-glossary-aggregator-agent.md && \
echo "=== Modified template markers ===" && \
  grep -l "USER-MANAGED: term-exclusions" templates/c4-code-template.md && \
  grep -l "USER-MANAGED: bounded-context-exclusivity" templates/c4-component-template.md && \
echo "=== Modified agent steps ===" && \
  grep -l "Step 3.6" agents/c4-code-agent.md && \
  grep -l "Step 5.7" agents/c4-component-agent.md && \
echo "=== Orchestrator wiring ===" && \
  grep -l "Step 5b.7\|--no-glossary" commands/sparkle-c4.md && \
echo "=== Downstream commands ===" && \
  for c in commands/sparkle-roadmap.md commands/sparkle-task.md commands/sparkle-plan.md commands/sparkle-creative.md commands/sparkle-build.md; do
    grep -l "Glossary Loader" "$c"
  done
```
Expected: all listed files present and matchers fire.

- [ ] **Step 2: Stage and commit fixture + final**

```bash
git add test-fixtures/c4-entities-smoke/
git commit -m "$(cat <<'EOF'
test(c4): extend smoke fixture with billing + subscriptions components

Adds two cross-referencing components that exercise the glossary
aggregation:
- billing/ declares Customer, Invoice, cancel_subscription
- subscriptions/ declares Subscriber, Plan, cancelSub

After /sparkle-c4, the aggregator should surface 3 medium-confidence
ambiguity clusters (Customer/Subscriber, cancel_subscription/cancelSub,
SubscriptionCanceled/SubCanceled) for user ratification.

Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>
EOF
)"
```

- [ ] **Step 3: Run final integrity check**

```bash
git log --oneline -10
git status
```
Expected: clean working tree; commits visible for each checkpoint (templates, agents, orchestrator, downstream commands, build sub-agents, fixture).

---

## Spec-Coverage Self-Review (run after implementation)

After all 20 tasks complete, re-read the spec at `docs/superpowers/specs/2026-05-14-ubiquitous-language-glossary-design.md` and verify:

- §4 Term Taxonomy → Task 1 (context file) + Task 6 (c4-code Step 3.6)
- §5.1 Code-level storage → Task 2 (template) + Task 6 (agent)
- §5.2 Component-level storage → Task 3 (template) + Task 7 (agent)
- §5.3 System-level storage → Task 4 (template) + Task 8 (aggregator agent)
- §6 Code-level extraction → Task 1 + Task 6
- §7 Component-level clustering → Task 7
- §8 System-level aggregation → Task 8
- §9 Idempotency / Manifest → Task 5 (manifest template) + Task 10 (orchestrator)
- §10 Approval-gate integration → Task 10
- §11 Downstream integration → Tasks 11-16 (glossary loader pattern + 5 commands)
- §12 CLI flags → Task 10
- §13 New/modified files → all tasks
- §14 Worked example → Task 19 (fixture exercises the worked example)
- §15 Risks/mitigations → addressed via caps, soft enforcement, escape-hatch flag

Open questions in §16 deferred to the plan-writing phase — should be re-surfaced in a follow-up if any become blockers during smoke testing.