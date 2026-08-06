# Spec: Entity-Level Documentation in C4 (`c4-entities.md` + Entity Extraction)

**Date**: 2026-05-14
**Owner**: Mike Kazmier
**Status**: Draft (awaiting approval)
**Plugin version target**: next minor

## 1. Problem

The current `/sparkle-c4` pipeline documents functions, classes, constants, and dependencies at the Code level, and inventories stateful resources (RDS, DynamoDB, etc.) at the Container level. There is a gap in the middle: **persisted domain entities and their attributes are not captured anywhere**. Specifically:

- No identification of ORM models, schema definitions, or persistence-bearing classes
- No attribute-level metadata (data type, constraints, validations, defaults, nullability)
- No foreign-key / composite-key / cardinality information
- No relationships graph between entities
- No system-wide ERD
- "Database table" is exposed only through the IaC inventory (e.g., `aws_rds_instance.users`), which describes the *container* of the data but not the *shape* of it

This makes the C4 docs less useful for:
- Onboarding new engineers ("what's our data model?")
- Schema-migration planning
- PII / compliance review
- Cross-container data-flow understanding
- API design (which entities back which endpoints)

## 2. Goals & Non-Goals

### Goals

1. Detect entities at the c4-code level from common ORM and schema patterns
2. Capture **every** attribute per entity (not just keys), with type, constraints, validations, default, nullability
3. Capture attribute roles (PK, FK, composite-key part, index, regular, computed)
4. Capture entity-to-entity relationships and cardinality
5. Roll up into a top-level `c4-entities.md` with a Mermaid `erDiagram`
6. Group entities by their owning container in the rollup
7. Auto-classify PII attributes by heuristic, allow user override
8. Stay idempotent and respect existing approval-gate / USER-MANAGED-marker conventions

### Non-Goals

- Migration history / Alembic / Flyway timeline reconstruction
- Sample data, query patterns, or storage estimates
- Inferred business rules beyond what's literally declared in the source
- Schema diffing across runs (deferred to a future feature)
- Cross-language entity unification when the same domain object is duplicated (e.g., one entity in Go service + one in TS service mapping the same table — they remain two separate entities in v1)
- Full SQL DDL or DDL generation

## 3. Architecture Overview

Two layers of work, mirroring how relationships work today:

```
┌─────────────────────────────────────────────────────────────────┐
│ Layer A — Per-directory Entity extraction (c4-code agent)       │
│                                                                 │
│ The existing c4-code agent gains an "Entities" extraction pass. │
│ Output: new "Entities" section in c4-code-<sanitized>.md        │
└─────────────────────────────────────────────────────────────────┘
        │
        ▼ aggregated by
┌─────────────────────────────────────────────────────────────────┐
│ Layer B — System-wide ERD rollup (NEW c4-entity-aggregator)     │
│                                                                 │
│ Reads all c4-code-*.md Entities sections + component map +      │
│ container inventory. Writes memory-bank/c4/c4-entities.md.      │
│ Per-container detail docs gain a small linked snippet.          │
└─────────────────────────────────────────────────────────────────┘
```

### Pipeline placement

A new entity-aggregation step runs after the master container pass (Step 5b) and before per-container detail dispatch (Step 5c). This sits "after component synthesis" as the user requested while giving the aggregator access to the canonical container inventory produced by 5b — eliminating the need for a second-pass fixup:

```
Step 3   Phase 1 — Code Level         (existing, now emits Entities)
Step 4   Phase 2 — Component          (existing)
Step 5a  IaC glob                     (existing)
Step 5b  Container master synthesis   (existing — produces canonical inventory)
Step 5b.5 Entity Aggregation          (NEW)  ───► writes c4-entities.md
Step 5c  Per-Container Detail         (existing, prompts now include entity
                                        lists filtered from c4-entities.md)
Step 6   Phase 4 — Context            (existing)
...
```

Rationale: Step 5b is a single, fast master-mode dispatch; running Step 5b.5 immediately after it costs little wall-clock time. The aggregator gets canonical container assignments (no heuristic drift), and Step 5c's per-container detail dispatches receive ready-to-use entity lists.

The orchestrator may still refer to this step as "Step 4.5" in conversation / docs for the conceptual mapping; the literal step number in `commands/sparkle-c4.md` is **Step 5b.5**.

## 4. Detailed Design — Layer A (Code-Level Entity Extraction)

### 4.1 Detection patterns

The c4-code agent recognizes entities from any of the following signals:

| Language / Stack | Signal |
|---|---|
| Python — SQLAlchemy | Class with `Base` ancestor, `__tablename__`, `Column(...)` attrs |
| Python — Django | Class with `models.Model` ancestor |
| Python — Pydantic + ORM mode | Class with `model_config = ConfigDict(from_attributes=True)` AND used as a repository return type |
| Python — Tortoise / Peewee | `Model` ancestor |
| TypeScript — TypeORM | `@Entity()` decorator |
| TypeScript — Sequelize | `Model.init()` calls or `@Table` decorator (sequelize-typescript) |
| TypeScript — Mongoose | `new Schema({...})` |
| TypeScript — Drizzle | `pgTable / mysqlTable / sqliteTable` calls |
| TypeScript — Prisma | `model X { ... }` in `.prisma` files |
| Java/Kotlin — JPA / Hibernate | `@Entity` decorator |
| Go — GORM | Struct with `gorm:` tags or paired with `db.AutoMigrate(&X{})` |
| Go — Ent | Schema files under `ent/schema/` |
| Go — sqlc | Generated structs (skip — they're generated; link the source `.sql` instead) |
| Rust — Diesel | `#[derive(Queryable, Insertable)]` |
| Rust — SeaORM | `#[derive(DeriveEntityModel)]` |
| C# — EF Core | `DbContext.DbSet<T>` registrations + entity config |
| Ruby — ActiveRecord | `class X < ApplicationRecord` |
| Schema-first | `.prisma`, `.graphql` (types marked as DB-backed), `.proto` (when annotated), `.sql` DDL files, JSON Schema files declaring persisted models |

**Heuristic precedence** when multiple signals exist: explicit ORM decorator/base > schema file declaration > `db:` / `sql:` struct tags > naming convention (`*Entity`, `*Model`) used together with a repository pattern.

**Generated code**: skip files marked generated (e.g., `// Code generated by sqlc; DO NOT EDIT.`); link to the originating schema file instead.

### 4.2 Per-entity record (output schema)

```yaml
entities:
  - name: User                              # class/model identifier in source
    human_name: "User"                      # PascalCase split; or override from @description / docstring
    description: "Authenticated end-user of the system."  # from docstring; else "[not described]"
    source: "[apps/api/src/users/model.py:12](../../../apps/api/src/users/model.py#L12)"
    persistence:
      kind: table | collection | view | document | none
      name: "users"                         # __tablename__ or equivalent; null when kind=none
      container_hint: "postgres-primary"    # heuristic mapping to a container resource_id
    aggregate_root: true                    # true if a repository directly loads it
    lifecycle_traits:
      - audited                             # has created_at and/or updated_at
      - soft_delete                         # has deleted_at or is_deleted
      - versioned                           # has version / revision / etag column
      - tenant_scoped                       # has tenant_id / organization_id / account_id
    attributes:
      - name: id
        type: { lang: "UUID", storage: "uuid" }
        nullable: false
        default: "gen_random_uuid()"
        role: pk
        constraints: ["NOT NULL", "PRIMARY KEY"]
        validations: []
        classifications: []                  # see §4.3 for full vocabulary
      - name: email
        type: { lang: "str", storage: "VARCHAR(255)" }
        nullable: false
        default: null
        role: regular
        constraints: ["NOT NULL", "UNIQUE", "length <= 255"]
        validations: ["EmailStr (pydantic)"]
        classifications: ["pii:email"]
      - name: password_hash
        type: { lang: "str", storage: "VARCHAR(255)" }
        nullable: false
        default: null
        role: regular
        constraints: ["NOT NULL"]
        validations: []
        classifications: ["sensitive:credential", "sensitive:auth_secret"]
      - name: ssn
        type: { lang: "str", storage: "VARCHAR(11)" }
        nullable: true
        default: null
        role: regular
        constraints: []
        validations: []
        classifications: ["pii:gov_id", "sensitive:confidential"]   # CCPA + SOC2 confidentiality
      - name: organization_id
        type: { lang: "UUID", storage: "uuid" }
        nullable: false
        default: null
        role: fk
        fk_target: "Organization.id"
        cardinality: "N:1"
        constraints: ["NOT NULL", "REFERENCES organizations(id) ON DELETE CASCADE"]
        validations: []
        classifications: []
    compliance_scope: ["GDPR", "CCPA", "SOC2"]  # derived from classifications
    relationships:
      - kind: belongs_to | has_one | has_many | many_to_many
        target: Organization
        via_attribute: organization_id
        through: null                       # for M:N — name of join entity/table
        cardinality: "N:1"
    indexes:
      - { name: "ix_users_org_email", columns: ["organization_id", "email"], unique: true }
```

### 4.3 Data classification heuristic — PII AND broader sensitive data

A single attribute can carry multiple classification tags from a controlled vocabulary across two orthogonal namespaces:

- **`pii:*`** — *identifying* attributes (who someone IS). Relevant to GDPR, CCPA, state privacy laws.
- **`sensitive:*`** — *sensitivity tier* attributes (regulatory or business confidentiality). Relevant to HIPAA, PCI-DSS, SOC2, GLBA, internal confidentiality policies.

The vocabularies overlap intentionally — an attribute may be both (e.g., `ssn` is `pii:gov_id` AND `sensitive:confidential`). The aggregator (Layer B) derives a per-entity and per-system `compliance_scope` from the union of classifications present.

#### 4.3.1 Controlled vocabulary

**PII namespace** (identifies who someone IS):

| Tag | Substring patterns (name match, case-insensitive) |
|---|---|
| `pii:email` | `email`, `email_address`, `e_mail` |
| `pii:phone` | `phone`, `mobile`, `cell`, `telephone`, `phone_number` |
| `pii:name` | `first_name`, `last_name`, `full_name`, `given_name`, `family_name`, `display_name`, `user_name` (with exclusion list — see below) |
| `pii:address` | `address`, `street`, `zip`, `postal`, `city`, `state` (when grouped with address fields) |
| `pii:gov_id` | `ssn`, `social_security`, `tax_id`, `national_id`, `passport`, `drivers_license`, `tin` |
| `pii:dob` | `birth_date`, `birthdate`, `dob`, `date_of_birth` |
| `pii:ip_address` | `ip`, `ip_address`, `client_ip`, `last_login_ip` |
| `pii:device_id` | `device_id`, `udid`, `imei`, `advertising_id` |
| `pii:biometric` | `fingerprint`, `face_id`, `voice_print`, `iris_scan` |

**Sensitive namespace** (regulatory / business sensitivity tier):

| Tag | Substring patterns + context heuristics |
|---|---|
| `sensitive:phi` | `diagnosis`, `medication`, `medical_record`, `treatment`, `provider_id`, `npi`, `mrn`, `icd_code`, `cpt_code` (HIPAA) |
| `sensitive:pci` | `card_number`, `pan`, `card_pan`, `cvv`, `cvc`, `card_holder`, `expiry`, `cardholder_name` (PCI-DSS cardholder data + sensitive auth data) |
| `sensitive:financial` | `account_number` (with banking context), `iban`, `routing_number`, `bank_account`, `balance`, `salary`, `compensation`, `tax_return`, `wire_instructions` (broader than PCI — GLBA scope) |
| `sensitive:credential` | `password`, `password_hash`, `pwd`, `secret`, `api_key`, `access_token`, `refresh_token`, `private_key`, `client_secret`, `recovery_code`, `mfa_seed`, `totp_secret` |
| `sensitive:auth_secret` | overlap with `sensitive:credential` for fields that are bearer tokens or cryptographic material specifically used for auth |
| `sensitive:session` | `session_token`, `session_id`, `csrf_token`, `cookie_value` |
| `sensitive:confidential` | fields with explicit doc annotations like `@confidential`, `@internal`, comments matching `(?i)confidential\|internal-only\|do-not-export`; also any field with a `pii:gov_id` classification (regulatory passthrough) |
| `sensitive:legal_hold` | fields named like `contract_terms`, `nda_content`, `settlement_amount`, `attorney_notes` (rare; flagged conservatively) |
| `sensitive:trade_secret` | `formula`, `algorithm_weights`, `pricing_model`, `customer_list` (very conservative; usually requires explicit annotation) |

#### 4.3.2 Multi-tag rules

- An attribute receives **all** matching tags, not just the first.
- The PII regulatory passthrough rule: any attribute with `pii:gov_id` automatically also gets `sensitive:confidential` (because government IDs are universally treated as confidential under SOC2 / GLBA / state privacy laws).
- The credential passthrough rule: any attribute with `sensitive:credential` whose name explicitly contains `auth` / `bearer` / `mfa` also gets `sensitive:auth_secret`.

#### 4.3.3 Per-entity derived field: `compliance_scope`

The aggregator computes a per-entity `compliance_scope` set from the union of attribute classifications. Mapping:

| Classification tag present | Adds compliance scope |
|---|---|
| any `pii:*` | `GDPR`, `CCPA` |
| `pii:dob` (when combined with other PII) | `COPPA` (if context suggests minors — heuristic; conservative) |
| any `sensitive:phi` | `HIPAA` |
| any `sensitive:pci` | `PCI-DSS` |
| any `sensitive:financial` (banking subset) | `GLBA` |
| any `sensitive:*` | `SOC2` (Confidentiality criterion) |

If an entity has zero classifications: `compliance_scope: []`.

#### 4.3.4 False-positive guards

- The bare token `name` is **not** auto-classified as `pii:name` (too many false positives: `table_name`, `column_name`, `tenant_name`, `feature_name`). Only the explicit `*_name` patterns from the table match.
- `account_number` only flags `sensitive:financial` when adjacent to `routing_number` / `iban` / `bank` / `swift` fields in the same entity. Otherwise it's classified `none` (could be an internal account ID).
- `state` only flags `pii:address` when accompanied by `city` / `zip` / `street` in the same entity.
- `expiry` only flags `sensitive:pci` when accompanied by `card_number` / `pan` / `cvv` in the same entity.
- Heuristics never look at literal data values — only attribute names, types, and entity-level co-occurrence patterns.

#### 4.3.5 USER-MANAGED override block

Per c4-code doc, near the bottom of the Entities section:

```html
<!-- USER-MANAGED: data-classification-overrides -->
- User.name → []                                  # not personal — refers to product display name
- Account.account_number → [sensitive:financial]  # this IS a bank account number
- Patient.notes → [sensitive:phi, sensitive:confidential]
<!-- /USER-MANAGED: data-classification-overrides -->
```

Syntax: `<EntityName>.<attribute> → [<tag>, <tag>, ...]`. An empty array means "no classifications" (suppresses auto-classification). The aggregator reads these blocks and applies overrides before computing `compliance_scope`.

### 4.4 Updates to `templates/c4-code-template.md`

Add a new section between "Code Elements" and "Source Files":

```markdown
## Entities

<!--
  Optional. Present only when this directory contains ORM models, schema
  definitions, or persistence-bearing classes. Aggregated into
  memory-bank/c4/c4-entities.md by the c4-entity-aggregator agent.

  Per-entity user-managed override block goes inside each entity's record.
-->

### `UserEntity` — User

- **Description**: [one-line purpose]
- **Source**: [`apps/api/src/users/model.py:12`](../../../apps/api/src/users/model.py#L12)
- **Persistence**: table `users` (container hint: `postgres-primary`)
- **Aggregate root**: yes
- **Lifecycle traits**: `audited`, `soft_delete`, `tenant_scoped`

| Attribute | Type | Nullable | Default | Role | FK Target | Constraints | Validations | Classifications |
|-----------|------|----------|---------|------|-----------|-------------|-------------|-----------------|
| `id` | UUID / uuid | no | `gen_random_uuid()` | pk | — | NOT NULL, PK | — | — |
| `email` | str / VARCHAR(255) | no | — | regular | — | NOT NULL, UNIQUE, length≤255 | EmailStr | `pii:email` |
| `password_hash` | str / VARCHAR(255) | no | — | regular | — | NOT NULL | — | `sensitive:credential`, `sensitive:auth_secret` |
| `ssn` | str / VARCHAR(11) | yes | — | regular | — | — | — | `pii:gov_id`, `sensitive:confidential` |
| `organization_id` | UUID / uuid | no | — | fk | `Organization.id` | NOT NULL, FK CASCADE | — | — |

**Compliance scope**: GDPR, CCPA, SOC2

**Relationships**:
- belongs_to `Organization` via `organization_id` (N:1)

**Indexes**:
- `ix_users_org_email` on (`organization_id`, `email`) UNIQUE

<!-- USER-MANAGED: data-classification-overrides -->
(none)
<!-- /USER-MANAGED: data-classification-overrides -->
```

### 4.5 Agent-method updates to `agents/c4-code-agent.md`

Add a new step between Step 3 (Extract Code Elements) and Step 3.5 (Render Source References):

**Step 3.7: Extract Entities**

For each file in the directory:
1. Probe for detection signals from the table in §4.1
2. For each matched entity, extract attributes from declarations (column definitions, struct tags, decorators, schema fields)
3. Resolve attribute types to both `lang` and `storage` form (storage form may be `null` when not declared, e.g., for Pydantic models without ORM mapping)
4. Identify roles from primary-key declarations, FK declarations, composite-unique declarations, index annotations
5. Run the data-classification heuristic from §4.3 (both `pii:*` and `sensitive:*` namespaces; multi-tag)
6. Apply passthrough rules: `pii:gov_id` → adds `sensitive:confidential`; `sensitive:credential` with auth-context → adds `sensitive:auth_secret`
7. Detect lifecycle traits by attribute-name scan over the canonical column set

If a directory contains zero entities, omit the Entities section entirely (don't emit an empty stub).

### 4.6 Critical rules added to `agents/c4-code-agent.md`

- Never invent attributes — every captured attribute must be grepable in the source
- Storage-type column is optional and may be omitted entirely (don't render "unknown")
- Generated entity files (sqlc, ent generated code) are skipped; if the directory has only generated entity code, point the parent component's hint at the schema source directory
- The USER-MANAGED block must be preserved on rewrites (markers verbatim, including placeholder body)

## 5. Detailed Design — Layer B (Entity Aggregation)

### 5.1 New agent: `agents/c4-entity-aggregator-agent.md` (Haiku)

**Inputs**:
- Manifest path (for component → constituent code docs)
- Container inventory from Step 5b (run-state in-memory; not yet on disk when Step 4.5 runs — see §5.4 ordering note)
- All `memory-bank/c4/code/c4-code-*.md` paths (orchestrator pre-globs)

**Process**:
1. **Read** every c4-code doc; parse the Entities section if present
2. **Collect** all entities into an in-memory list with source-doc backreference
3. **Resolve container_hint** to the canonical container name when possible (lookup in the container inventory; otherwise keep the heuristic value)
4. **Group** entities by container_hint → component (component derived from c4-code doc's manifest entry)
5. **Apply USER-MANAGED overrides** for data classifications (per c4-code doc)
6. **Compute per-entity `compliance_scope`** from the union of attribute classifications (mapping in §4.3.3)
7. **Compute system-wide compliance scope**: union of all entity scopes
8. **Detect cross-container FKs**: any FK whose target entity has a different container_hint
9. **Build the ERD** in Mermaid `erDiagram` syntax
10. **Write** `memory-bank/c4/c4-entities.md`

**Output schema** (template):

```markdown
# C4 — Domain Entities

## Generated By
- Agent: c4-entity-aggregator (Haiku)
- Run ID: ...
- Generated: ISO 8601

## Summary
- Total entities: N
- Persisted: M (across K containers)
- In-memory / DTO: P
- Aggregate roots: Q
- Cross-container references: R

## Entities by Container

### Container: `postgres-primary`

| Entity | Table | Attributes | Relationships | Aggregate root | Source |
|--------|-------|-----------:|--------------:|:--------------:|--------|
| User | users | 12 | 3 | yes | [c4-code-apps-api-src-users.md](code/c4-code-apps-api-src-users.md) |
| Organization | organizations | 8 | 5 | yes | ... |

### Container: `dynamodb-events`

...

### Orphans (no persistence container)

| Entity | Kind | Source |
|--------|------|--------|
| LoginRequestDTO | DTO | ... |

## Compliance Scope (System-Wide)

- **Detected scopes**: GDPR, CCPA, HIPAA, SOC2
- **Driver entities**:
  - GDPR / CCPA: User, Customer (contain `pii:*` attributes)
  - HIPAA: Patient, Encounter (contain `sensitive:phi` attributes)
  - SOC2: union of all entities with `sensitive:*` classifications

## System-Wide ERD

```mermaid
erDiagram
    User {
        UUID id PK
        VARCHAR email UK "pii:email"
        VARCHAR password_hash "sensitive:credential"
        VARCHAR ssn "pii:gov_id+sensitive:confidential"
        UUID organization_id FK
    }
    Organization {
        UUID id PK
        VARCHAR name
    }
    User }o--|| Organization : "belongs_to"
```

## Per-Container ERDs

### `postgres-primary`

```mermaid
erDiagram
    ...
```

## Cross-Container References

| Source entity (container) | FK attribute | Target entity (container) | Note |
|---|---|---|---|
| EventRecord (`dynamodb-events`) | user_id | User (`postgres-primary`) | Cross-store — denormalized |

## Data Classification Inventory

One row per classified attribute. Sortable by entity / classification / compliance scope.

| Entity | Attribute | Classifications | Compliance Drivers | Source |
|---|---|---|---|---|
| User | email | `pii:email` | GDPR, CCPA, SOC2 | ... |
| User | password_hash | `sensitive:credential`, `sensitive:auth_secret` | SOC2 | ... |
| User | ssn | `pii:gov_id`, `sensitive:confidential` | GDPR, CCPA, SOC2 | ... |
| Patient | diagnosis | `sensitive:phi` | HIPAA, SOC2 | ... |
| Payment | card_number | `sensitive:pci` | PCI-DSS, SOC2 | ... |

## USER-MANAGED Overrides Applied
- User.name → [] (suppressed — original heuristic: `pii:name`)
- Account.account_number → [`sensitive:financial`] (added — heuristic flagged none due to no banking-context co-occurrence)
```

The output template is added at `templates/c4-entities-template.md`.

### 5.2 Mermaid `erDiagram` notes

Mermaid `erDiagram` syntax supports:
- Entities with attribute list
- PK / FK / UK attribute markers
- Comment string per attribute (used for the classification summary — e.g., `"pii:email"` or `"pii:gov_id+sensitive:confidential"` for multi-tag; join multi-tags with `+` to keep the comment compact)
- Relationships: `}o--||` (many-to-one), `||--||` (one-to-one), `}o--o{` (many-to-many)

The agent uses these consistently. Long attribute lists are wrapped (Mermaid handles ~20 attributes per entity gracefully; beyond that it gets unreadable — the agent caps render to the first 15 attributes per entity in the diagram and notes "(N more — see source)").

### 5.3 Updates to `commands/sparkle-c4.md`

#### 5.3.1 New Step 5b.5

Insert between Step 5b (master container synthesis) and Step 5c (per-container details):

```markdown
### Step 5b.5: Entity Aggregation

Skip if:
- No code-level changes AND no container-level changes in this run, AND
- `--refresh-from` is not `code` | `component` | `container`.

Otherwise dispatch ONE c4-entity-aggregator agent via Task tool:
- subagent_type: "general-purpose"
- model: "haiku"
- description: "C4 entity aggregation"
- prompt MUST include:
  1. Methodology: read ${CLAUDE_PLUGIN_ROOT}/agents/c4-entity-aggregator-agent.md
  2. All c4-code-*.md paths (from manifest)
  3. Component map (from Step 4's manifest entries)
  4. Canonical container inventory (from Step 5b's structured return — Compute / Stateful / Messaging rows with resource_id + maps_to_container)
  5. Output path: memory-bank/c4/c4-entities.md
  6. Template path: ${CLAUDE_PLUGIN_ROOT}/templates/c4-entities-template.md

Wait for completion. Verify the output file exists. Update manifest's entity-aggregation entry.
```

#### 5.3.2 Step 5c per-container snippet

Per-container detail dispatch prompt gains an additional input: the entity list for that container's `resource_id` (filtered from `c4-entities.md`). The container detail template gains a section:

```markdown
## Entities Backed Here

Entities resolved to this container via container_hint:

- [User](../c4-entities.md#user) — 12 attributes
- [Organization](../c4-entities.md#organization) — 8 attributes

See [c4-entities.md](../c4-entities.md) for the full ERD.
```

#### 5.3.3 Step 8 manifest update

Add an entity-aggregation entry to `c4-manifest.md`:
- Last run timestamp
- Entity count (total / persisted / orphan)
- Per-container entity counts
- Cross-container reference count
- USER-MANAGED override count applied

#### 5.3.4 Step 8.5 verification

The c4-verifier agent gains a new `entities` pass (additive — does not change existing passes):
- Confirm every entity in `c4-entities.md` is traceable back to a c4-code doc Entities section
- Confirm every FK target resolves to an existing entity (no dangling references)
- Confirm USER-MANAGED markers in c4-code docs are intact

### 5.4 Ordering & idempotency

Step 5b.5 runs after Step 5b's master container synthesis returns its inventory (canonical container resource_ids available) and before Step 5c (per-container detail dispatch). Because the aggregator has the canonical inventory in hand:

- Each entity's `container_hint` is resolved to a concrete `resource_id` from the inventory (or stays as `orphan` if no match)
- Step 5c's per-container detail prompts pull pre-filtered entity lists from the just-written `c4-entities.md`
- No fixup pass needed — single dispatch per run

**Idempotency**: the aggregator's input hash is computed over (sorted c4-code Entities-section content) ⊕ (sorted container inventory rows) ⊕ (sorted USER-MANAGED override blocks). When the hash is unchanged from the manifest's prior entity-aggregation entry AND `c4-entities.md` exists, the orchestrator skips dispatch.

## 6. Idempotency, USER-MANAGED, and Approval Gates

- **Idempotent**: the aggregator's hash is the SHA-256 of all input Entity sections + the container inventory + USER-MANAGED override blocks. No changes → skip.
- **USER-MANAGED**: PII override blocks are USER-MANAGED at the c4-code doc level (per-entity). The aggregator's own per-section content is fully regenerated each run — no in-place USER-MANAGED markers in `c4-entities.md` itself (everything user-controllable lives in the c4-code docs and is reflected up by the aggregator).
- **Approval gates**: the aggregator does NOT touch existing user-authored content in any other file; therefore it does not need the master-pass-style approval gate. It writes only to `c4-entities.md` (a new file owned entirely by the aggregator) and reads-only from c4-code docs.

## 7. Anti-sprawl guardrails

These are explicitly NOT captured (codified in the agent methodology):

- Sample data, query patterns, execution plans
- Migration history (Alembic / Django migrations / Flyway / Liquibase / Rails) — link to the migrations directory only
- Inferred business meaning beyond what the source declares
- Storage size estimates / row counts
- Schema diffing across runs (could be added later as a separate diff agent)
- Per-attribute access-control rules (separate domain — RBAC modeling)
- Per-entity API endpoint mapping (already at container level via API specs)

If the user asks for any of the above, a follow-up spec is required.

## 8. Open Questions (intentionally deferred to plan)

These are implementation-detail decisions that will be resolved during plan writing, not design:

1. Exact Mermaid syntax for showing the `pii_class` per attribute (comment string vs. separate legend)
2. How to handle entities whose `lang` type changes between layers (e.g., a domain entity in Python that's also a TypeScript interface in the frontend) — for v1, treat as separate entities
3. Whether the verifier's `entities` pass is enabled by default or gated behind a flag (default: enabled, behind `--no-verify` like the rest)
4. Exact attribute-count cutoff for ERD truncation (current proposal: 15 attributes per entity in the diagram, full list in tables)

## 9. Files Touched (preview — actual plan in writing-plans)

**New files**:
- `agents/c4-entity-aggregator-agent.md`
- `templates/c4-entities-template.md`

**Modified files**:
- `agents/c4-code-agent.md` — add Step 3.7, update Critical Rules, update Quality Checklist
- `templates/c4-code-template.md` — add Entities section + USER-MANAGED PII override marker
- `templates/c4-container-template.md` — add "Entities Backed Here" section
- `agents/c4-container-agent.md` — per-container path: accept entity list input, emit reassignment flags
- `agents/c4-verifier-agent.md` — add `entities` pass
- `commands/sparkle-c4.md` — insert Step 4.5; update Step 5c prompt; update Step 8/8.5 reporting
- `templates/c4-manifest-template.md` — add entity-aggregation entry

**Unchanged**:
- `c4-context.md` (entity model stays out of Context — Critical Rule #6)
- `c4-component.md` / `c4-component-relationships.md`
- `c4-container.md` master index
- `c4-container-relationships.md`
- IaC adapter rules

## 10. Success Criteria

- A test project with ~10 ORM-mapped entities across two containers produces a `c4-entities.md` that:
  - Lists every entity with full attributes, types, constraints, FK targets, cardinality
  - Renders a valid Mermaid ERD that GitHub markdown rendering displays correctly
  - Groups entities by container and shows ≥1 cross-container reference
  - Flags ≥1 `pii:*` attribute automatically with the correct tag
  - Flags ≥1 `sensitive:*` attribute (credential, PHI, PCI, or financial) automatically
  - Derives at least the expected compliance scope (e.g., a fixture with `email` + `password_hash` yields `[GDPR, CCPA, SOC2]`)
- Re-running `/sparkle-c4` with no source changes is a no-op (no agent dispatch for Layer B)
- A USER-MANAGED classification override in any c4-code doc is reflected in the next run's `c4-entities.md`
- The c4-verifier passes a clean `entities` check
- No regression in existing C4 outputs (containers, components, context unchanged in shape)