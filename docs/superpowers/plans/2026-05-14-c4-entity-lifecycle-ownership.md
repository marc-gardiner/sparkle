# C4 Entity Lifecycle Ownership Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Capture per-component **behavioral state** of the entities each component touches: which component OWNS the lifecycle, which CONTRIBUTES transitions, which only CONSUMES; render state-transition tables, emitted events, and cross-component conflicts; verify ownership consistency in `c4-verifier`. Describe **what is**, not **what should be**.

**Architecture:** Three layers on top of the existing entity rollup:
1. **c4-code agent** detects raw lifecycle signals per entity (state fields, mutation sites, emitted events, FSM-framework markers).
2. **c4-component agent (per-component mode)** synthesizes those signals into an `## Entity Lifecycles` section: ownership claim (initial, code-doc-scoped), per-axis transition table, emitted events, ERD cross-reference, USER-MANAGED notes block.
3. **c4-component agent (master-index mode)** reconciles ownership claims across components: fills the AUTO-MANAGED cross-component-lifecycle-conflicts block in each per-component doc and emits a system-wide conflict table in `c4-component-relationships.md`.
4. **c4-verifier** runs an independent lifecycle pass that surfaces `STATE_OWNERSHIP_CONFLICT`, `STATE_OWNERSHIP_ORPHAN`, `STATE_OWNERSHIP_LEAK` findings.

**Tech Stack:** Markdown methodology + template files only. No executable code. Claude agents follow the markdown methodology when dispatched. End-to-end testing is a manual smoke test against an extended fixture project.

**Spec:** Original feature request inlined in the conversation (PR description).

---

## File Map

**Modified files:**
- `templates/c4-code-template.md` — add `Lifecycle Signals` subsection inside the Entities block
- `templates/c4-component-template.md` — add `## Entity Lifecycles` section with per-entity sub-block, USER-MANAGED notes per entity, AUTO-MANAGED cross-component-conflicts block
- `templates/c4-component-relationships-template.md` — add `## Cross-Component Lifecycle Conflicts` section
- `templates/c4-manifest-template.md` — add lifecycle counters + `lifecycle_hash` column in component-entries table
- `agents/c4-code-agent.md` — add Step 3.8 (Lifecycle Signal extraction), output quality checklist additions
- `agents/c4-component-agent.md` — add per-component Step 5.5 (Entity Lifecycles synthesis), master-index Step 2.5 (cross-component reconciliation + per-component doc edit), output quality checklist additions
- `agents/c4-verifier-agent.md` — add lifecycle pass within `full` mode, new report sections, status-mapping rows, marker integrity check additions
- `commands/sparkle-c4.md` — update dispatch prompts (lifecycle context to component dispatches), update Step 9 report
- `test-fixtures/c4-entities-smoke/app/models/__init__.py` — re-export new lifecycle-bearing models
- `test-fixtures/c4-entities-smoke/app/models/order.py` *(new)* — Order entity with explicit `status` field + state-machine annotations
- `test-fixtures/c4-entities-smoke/app/services/order_review.py` *(new)* — second module that mutates `Order.status` to exercise CONTRIBUTES conflict

**Untouched (verify post-implementation):**
- `agents/c4-entity-aggregator-agent.md`, `agents/c4-container-agent.md`, `agents/c4-context-agent.md`, `agents/c4-backlink-agent.md`, `agents/c4-annotator-agent.md`
- `templates/c4-entities-template.md`, `templates/c4-container-template.md`, `templates/c4-container-master-template.md`, `templates/c4-context-template.md`, `templates/c4-component-master-template.md`
- `context/c4-iac-adapters.md`, `context/c4-external-integrations.md`

---

## Task 1: Extend c4-code-template.md with Lifecycle Signals

**Files:**
- Modify: `templates/c4-code-template.md` — insert inside the existing `## Entities` block, just before the USER-MANAGED `data-classification-overrides` block

- [ ] **Step 1: Insert `Lifecycle Signals` subsection inside each entity scaffold**

Edit immediately after the entity's `**Indexes**:` placeholder line in the entity scaffold:

```markdown
**Lifecycle Signals** (optional — emit ONLY when state-mutation evidence exists in this directory):

- **State fields**: `status`, `account_state` (attribute names that hold lifecycle state for this entity)
- **State-machine framework**: `none | transitions (python) | AASM (ruby) | XState (ts) | statesman (ruby) | django-fsm | finite_machine | <other>`
- **Mutation sites**: each assignment / FSM transition call that writes a state field
  - [`<file>:<line>`](../../../<dir>/<file>#L<line>) — `<assignment or call>` (guard: `<condition>` | none) (event: `<event-name>` | none)
- **Emitted events**: domain events fired in this directory in proximity to a state mutation
  - `<EventName>` — emitted at [`<file>:<line>`](../../../<dir>/<file>#L<line>)
- **Reads-only sites** (optional): files in this directory that only read state without mutating it
  - [`<file>:<line>`](../../../<dir>/<file>#L<line>) — `<read pattern>`
```

The block is **per-entity** — it lives inside the entity's `### EntityName` block, just before the USER-MANAGED data-classification-overrides marker (which remains a single block per c4-code doc, applied to all entities).

---

## Task 2: Extend c4-component-template.md with Entity Lifecycles section

**Files:**
- Modify: `templates/c4-component-template.md` — insert `## Entity Lifecycles` section between `## Dependencies` and `## Component Diagram`

- [ ] **Step 1: Insert the `## Entity Lifecycles` section**

```markdown
## Entity Lifecycles

<!--
  Auto-generated by the c4-component agent (per-component mode) when at least
  one constituent c4-code doc emits Lifecycle Signals for at least one entity.
  Skip the section ENTIRELY if no lifecycle signals are detected — do not emit
  an empty stub.

  The c4-component agent records OBSERVED ownership of state transitions, not
  prescribed ownership. It flags inconsistencies as findings (via c4-verifier),
  but does NOT prescribe where state should live — that decision belongs to the
  modernization plan.

  Ownership values:
    OWNS         — this component is the sole writer of state transitions for the entity (within scope of constituent code docs)
    CONTRIBUTES  — this component writes some transitions; other components may also write
    CONSUMES     — this component reads the entity's state but never mutates it

  Final cross-component reconciliation (which other components write the same
  entity) is populated by the c4-component master-index pass into the
  AUTO-MANAGED block at the end of each entity entry.
-->

### `<EntityName>` — Human Name

- **Ownership**: OWNS | CONTRIBUTES | CONSUMES
- **ERD row**: [`<EntityName>`](../c4-entities.md#<entity-anchor>) (or `(entity not present in c4-entities.md — see <c4-code-doc>)`)
- **State field(s)**: `status`, `account_state`
- **State-machine framework**: `none | transitions | AASM | XState | <other>`
- **Mutation sources** (constituent code docs that contribute writes):
  - [`code/c4-code-<dir>.md`](../code/c4-code-<dir>.md) — N mutation sites
- **Emitted events**:
  - `<EventName>` — fired on `<transition>` (emit site: [`code/c4-code-<dir>.md`](../code/c4-code-<dir>.md))

**Transitions (axis: `<state-field-name>`)**:

| Current State | Event | Next State | Guard | Actor |
|---|---|---|---|---|
| `pending` | `approve` | `approved` | `total >= 0` | reviewer |
| `pending` | `reject` | `rejected` | — | reviewer |
| `approved` | `ship` | `shipped` | `inventory_ok` | system |

[Repeat one table per orthogonal axis. Do NOT combine parallel state machines into one table.]

<!-- USER-MANAGED-START: lifecycle-notes-<entity-slug> -->

**Notes (User-Managed)**: hand-authored notes are preserved across regenerations. Use this block to record caveats, deferred decisions, ops history, "why is this CONTRIBUTES" rationale, etc.

(empty by default)

<!-- USER-MANAGED-END: lifecycle-notes-<entity-slug> -->

<!--
  AUTO-MANAGED by the c4-component master-index pass. Do not hand-edit between
  markers — edits will be overwritten on the next /sparkle-c4 run. Populated
  with the list of OTHER components that also write this entity's state,
  along with a severity tag.

  Severity vocabulary:
    OK        — exactly one component writes; this component is the sole writer (or only reader)
    SHARED    — multiple components write, but at least one claims OWNS (typical for entities with explicit owner)
    CONFLICT  — multiple components claim OWNS, OR writers exist but no component claims OWNS

  Source of truth: c4-component master-index pass — builds entity → writers map across
  all per-component docs.
-->

<!-- AUTO-MANAGED: cross-component-lifecycle-conflicts-<entity-slug> -->

- **Severity**: (filled by c4-component master-index pass on next run)
- **Other writers**: (filled by c4-component master-index pass on next run)

<!-- /AUTO-MANAGED: cross-component-lifecycle-conflicts-<entity-slug> -->

[Repeat this entity block per entity touched by this component.]
```

- [ ] **Step 2: Update the Output Quality Checklist comment in the template**

No checklist exists in the template (the checklist lives in the agent methodology). Skip.

---

## Task 3: Extend c4-component-relationships-template.md with Cross-Component Lifecycle Conflicts

**Files:**
- Modify: `templates/c4-component-relationships-template.md` — append new section at the end

- [ ] **Step 1: Read the current template to confirm structure**

Run: `grep -n "^## " /Users/mkazmier/scratch/sparkle/templates/c4-component-relationships-template.md`
Expected: lists the existing sections (Domain Components, Supporting Components, Cross-Component Edges).

- [ ] **Step 2: Append the new section after the last existing section**

```markdown
## Cross-Component Lifecycle Conflicts

<!--
  System-wide view of entities where multiple components write state. Generated
  by the c4-component master-index pass from each per-component doc's Entity
  Lifecycles section.

  This table is the canonical system-wide record. Each per-component doc's
  AUTO-MANAGED cross-component-lifecycle-conflicts block carries the same
  information scoped to that component's perspective.

  Empty when no entity has more than one writer.
-->

| Entity | Owner(s) (OWNS) | Contributors (CONTRIBUTES) | Severity | Notes |
|---|---|---|---|---|
| `Order` | `order-service` | `billing-service`, `inventory-service` | SHARED | Multiple writers; explicit owner declared |
| `User` | (none) | `auth-service`, `profile-service` | CONFLICT | Writers exist but no OWNS claim — ownership unclear |
| `Payment` | `payment-service`, `billing-service` | — | CONFLICT | Two components claim OWNS; reconcile |

(Empty when no cross-component conflicts detected.)
```

---

## Task 4: Add lifecycle counters + hash tracking to c4-manifest-template.md

**Files:**
- Modify: `templates/c4-manifest-template.md` — update Counters table; add lifecycle_hash column to component-entries; add tracked-inputs note

- [ ] **Step 1: Extend the Counters table**

Edit the existing Counters table (around lines 39-58) to append these rows AFTER the `Entities orphan (no container)` row:

```markdown
| Lifecycle entries total | [N] |
| Lifecycle OWNS claims | [N] |
| Lifecycle CONTRIBUTES claims | [N] |
| Lifecycle CONSUMES claims | [N] |
| Lifecycle conflicts (CONFLICT severity) | [N] |
| Lifecycle orphans (writers but no OWNS) | [N] |
| Lifecycle leaks (CONSUMES claim but writes found) | [N] |
```

- [ ] **Step 2: Extend the Component-Level Entries table with a Lifecycle Hash column**

Replace the table header + first row in the `## Component-Level Entries` block:

```markdown
| Component | Constituent Code Docs | Lifecycle Hash | Last Synthesized | Status | Doc |
|-----------|----------------------|---------------|------------------|--------|-----|
| (no entries yet) | | | | | |
```

- [ ] **Step 3: Add a tracked-input note**

In the `## Inputs Tracked for Higher-Level Refresh` section near the bottom, add a row at the end of the input → affects table:

```markdown
| Any constituent c4-code Lifecycle Signals subsection | Component (Entity Lifecycles) | Lifecycle synthesis is regenerated when any source lifecycle signal changes |
```

---

## Task 5: Add Step 3.8 Lifecycle Signal Detection to c4-code-agent.md

**Files:**
- Modify: `agents/c4-code-agent.md` — insert Step 3.8 between existing Step 3.7 (Extract Entities) and Step 4 (Map Dependencies); update Critical Rules + Output Quality Checklist

- [ ] **Step 1: Insert Step 3.8 immediately after Step 3.7's last subsection**

```markdown
### Step 3.8: Extract Lifecycle Signals

For each entity detected in Step 3.7, scan the same source files for evidence of state-transition behavior. Emit a `**Lifecycle Signals**` block inside the entity record ONLY when at least one mutation site is found. Skip the block entirely otherwise.

#### 3.8.1 State-field detection

An attribute is a "state field" candidate when ANY of the following hold:
- Attribute name matches `(?i)^(status|state|stage|phase|step|condition|kind|level|tier|grade|outcome)$` or ends in `_status` / `_state` / `_stage`.
- Attribute is typed as an Enum / Literal-of-strings / `CHECK (col IN ('a', 'b', ...))` constraint with ≥ 2 distinct values.
- Attribute has an `enum` constraint recorded in Step 3.7's per-attribute capture.
- Attribute is annotated with an FSM-framework decorator (see 3.8.3) — `@aasm_state`, `@FSMField`, `@StateField`, etc.

If multiple state fields exist on one entity, treat them as **orthogonal axes** (separate transition tables in the component-level rollup).

#### 3.8.2 Mutation-site detection

Walk every file in the directory. For each occurrence of `<expr>.<state_field> = <rhs>` or `<expr>.<state_field>` assignment-like calls (`setattr`, ORM `update(...)`, framework `transition_to(...)`), record:

- File:line reference (markdown-linked per Step 3.5 rules)
- Source text (one-line trimmed)
- **Guard**: the textual condition wrapping the assignment, when detectable from `if <cond>:` immediately preceding the assignment, OR a `@guard` decorator on a state-machine transition. Otherwise `none`.
- **Event name**: the closest call chain emitting a domain event in the same function body (see 3.8.4), or `none` when no nearby emission is detected.

Treat ORM bulk-update calls (`Session.query(X).update({"status": ...})`, `X.update_one(...)`) as mutation sites too. For sqlalchemy `Session.query(...).update(...)`, capture the dict key as the state field.

#### 3.8.3 State-machine framework markers

Recognize these frameworks and tag the entity's `state_machine_framework` accordingly:

| Language | Framework | Marker |
|---|---|---|
| Python | `transitions` | `Machine(model=...)`, `@machine.transition`, decorator-based `add_transition(...)` |
| Python | `django-fsm` | `FSMField`, `@transition(field=..., source=..., target=...)` |
| Python | `finite_machine` / `pytransitions` | `Machine(...)`, `add_state(...)`, `add_transition(...)` |
| Python | `statesman` | `class X(State): ...`, `@event` |
| Ruby | `AASM` / `acts_as_state_machine` | `aasm column: :status`, `state :pending, initial: true`, `event :approve` |
| Ruby | `Workflow` gem | `workflow do; state :pending ... end` |
| TS/JS | `xstate` | `createMachine({ states: {...}, on: {...} })` |
| TS/JS | `robot3` / `stately` | `createMachine` / `state`/`transition` exports |
| Java/Kotlin | Spring Statemachine | `@StateMachineEntity`, `StateMachineBuilder.builder()` |
| Go | `looplab/fsm` | `fsm.NewFSM(...)` |
| Schema-only | DB CHECK constraint | `CHECK (status IN ('a','b','c'))` |

When a framework marker is found, the framework's state graph is the source of truth — record every declared `from → event → to` triple even when an explicit mutation site for that transition does not appear in this directory's source (the framework synthesizes the assignment at runtime).

#### 3.8.4 Event-emission detection

Recognize event emission via common patterns; record the **event name** and emit site:

- `event_bus.publish(...)`, `events.emit(...)`, `domain_events.fire(...)`, `bus.dispatch(...)`, `EventBus.send(...)` — name is the first positional arg or the kwarg `event=`/`name=`
- ORM-side callbacks (Rails ActiveSupport `ActiveSupport::Notifications.instrument`, Django `signals.post_save.send`, SQLAlchemy `event.listen(...)`)
- Framework hook decorators (`@after_transition`, `@on_event`)
- Outbox pattern writes (`outbox.write({...})`, `OutboxRecord.create(...)`) — capture the recorded `event_type` when the dict literal contains one

Associate each event with the **nearest preceding** mutation site (same function body) so the component-level agent can later attach events to transitions. If association is ambiguous, list the event separately at the entity level without a transition binding.

#### 3.8.5 Reads-only sites (optional)

When an entity's state field is referenced (read) in a directory but NOT mutated, the c4-code agent MAY record a Reads-only Sites bullet list. This is informational — it helps the component agent justify a CONSUMES ownership claim. Cap at 5 reads to avoid bloat; record file:line links only.

#### 3.8.6 Output

Render the `**Lifecycle Signals**` block per the c4-code template inside each affected entity record. Skip the block entirely when no mutation sites are detected (a CONSUMES-only directory may render just a `Reads-only sites` line at the discretion of the agent; both being absent is also acceptable when no state field is found).

The agent does NOT compute ownership claims (OWNS/CONTRIBUTES/CONSUMES). That is the component-level synthesis. The agent only records raw signals.
```

- [ ] **Step 2: Update the Critical Rules section**

Append to the existing `### Entities Section` block (in `## Critical Rules`):

```markdown
- Lifecycle Signals are recorded as **raw evidence**, not as claims about ownership. Do NOT infer OWNS/CONTRIBUTES/CONSUMES at the code level — that's component-level synthesis.
- Always cite mutation sites with `<file>:<line>` markdown links per Step 3.5. Plain-text refs are a regression.
- Do NOT invent state fields or events. Every field, transition, and event you record MUST be grep-able in the source.
- When a state-machine framework is detected, the framework's declared transitions ARE the source of truth — they are recorded even when an explicit assignment is missing from the source body.
```

- [ ] **Step 3: Update Output Quality Checklist**

Append to the existing checklist (after the entities-related items):

```markdown
- [ ] For each entity with a detected state field, a `**Lifecycle Signals**` block is present (or explicitly omitted with the note "No mutation sites detected in this directory")
- [ ] Every mutation site has a markdown-linked `<file>:<line>` reference
- [ ] When a state-machine framework is detected, its name is recorded
- [ ] Every recorded event name is grep-able in the source
```

- [ ] **Step 4: Update the COMPLETE status line example**

In Step 7 (Emit Output) of the c4-code agent, update the example status block to include a lifecycle line:

```
C4-CODE STATUS: COMPLETE
Directory: apps/api/src/users
Files: 7
Functions: 23
Classes: 4
Entities: 3 (persisted: 2, in-memory: 1)
Classified attrs: 7 (pii: 4, sensitive: 5)
Lifecycle signals: 2 entities (state fields: 3, mutation sites: 11, events: 4)
External deps: 3
Output: memory-bank/c4/code/c4-code-apps-api-src-users.md
```

---

## Task 6: Add Step 5.5 (Entity Lifecycles) to c4-component-agent.md per-component mode

**Files:**
- Modify: `agents/c4-component-agent.md` — insert Step 5.5 between existing Step 5 (Dependencies) and Step 6 (Component Diagram) in per-component workflow; extend Output Quality Checklist; extend status line

- [ ] **Step 1: Insert Step 5.5 in the per-component workflow**

Place AFTER Step 5 (Document Dependencies) and BEFORE Step 6 (Component Diagram):

```markdown
### Step 5.5: Synthesize Entity Lifecycles

Aggregate the `**Lifecycle Signals**` blocks across all constituent c4-code docs into a per-entity lifecycle record. Skip this step entirely if NO constituent c4-code doc emits any Lifecycle Signals — do NOT emit an empty `## Entity Lifecycles` section.

#### 5.5.1 Build the per-entity lifecycle map

For every entity name that appears with a Lifecycle Signals block in any constituent c4-code doc, build:

- **State fields** — union of state fields declared across constituent docs for this entity
- **State-machine framework** — the framework recorded in any constituent doc (assume one framework per entity; if two distinct frameworks appear, record both and surface a coverage note)
- **Mutation site count** — total across constituent docs
- **Events** — union of emitted events
- **Per-axis transitions** — for each state field, a deduplicated set of `(current_state, event, next_state, guard, actor)` rows. Derive the row from:
  - Framework declarations when present (preferred — framework is the canonical source)
  - Mutation sites whose source-text reveals an enum constant on the RHS and a guard/event in proximity

Each row's **actor** is the function or class enclosing the mutation site, or `system` when no clear actor is detectable. Use a single short token; full file:line links live in the constituent c4-code docs.

#### 5.5.2 Compute self-assessed ownership (initial claim)

For each entity in the lifecycle map:

- If the entity has ≥ 1 mutation site and the component has NO read-only reference to it without writes → **OWNS** (initial claim — to be reconciled by master-index)
- If the entity has ≥ 1 mutation site AND at least one constituent c4-code doc lists reads-only sites for it → **CONTRIBUTES** (still a writer, but also reads — implies partial ownership; reconciler may downgrade if other components also write)
- If the entity has 0 mutation sites but ≥ 1 read of a state field → **CONSUMES**

The claim is **local-knowledge-only**. The master-index pass reconciles across components; the AUTO-MANAGED block at the bottom of each entity entry carries the cross-component conflict view.

#### 5.5.3 Cross-reference the ERD row

For each entity, attempt to construct a link to `memory-bank/c4/c4-entities.md` using a Mermaid-style anchor (lowercased entity name; preserve underscores and hyphens). If `c4-entities.md` does not exist yet (Step 5b.5 will produce it within the same run, but per-component dispatches happen before that), render the link optimistically — the verifier will validate after the run.

If the entity name does not appear in any constituent c4-code Entities section (i.e., the entity exists only in the Lifecycle Signals indirectly, perhaps via a foreign reference), set ERD row to `(entity not present in c4-entities.md — declared in <c4-code-doc>)`.

#### 5.5.4 Preserve USER-MANAGED notes

For each per-entity block, the template includes a `USER-MANAGED-START: lifecycle-notes-<entity-slug>` / `USER-MANAGED-END: lifecycle-notes-<entity-slug>` pair, where `<entity-slug>` is the lowercased entity name with non-word chars replaced by hyphens.

If a prior per-component doc exists at the output path:
- **Read** it
- Extract every USER-MANAGED notes block keyed by `<entity-slug>`
- Re-emit each block verbatim (start marker, body, end marker)

For entities present in the new run but NOT in the prior doc, render a fresh block with body `(empty by default)`.

For entities present in the prior doc but NOT in the new run (entity no longer detected), DROP the orphaned notes block — but list the dropped entity slug in a brief note at the END of the section under a `<!-- Dropped notes blocks: <slug1>, <slug2> -->` HTML comment so users have a chance to recover them via git history if the drop was unintended.

#### 5.5.5 Preserve AUTO-MANAGED cross-component-conflicts block

For each per-entity block, the template ALSO includes an `AUTO-MANAGED: cross-component-lifecycle-conflicts-<entity-slug>` block. The c4-component master-index pass owns this block; in per-component mode, emit it with the placeholder body:

```
- **Severity**: (filled by c4-component master-index pass on next run)
- **Other writers**: (filled by c4-component master-index pass on next run)
```

Do NOT attempt to populate the block — the per-component agent does not have cross-component visibility at synthesis time.

#### 5.5.6 Render

Emit the `## Entity Lifecycles` section per the template. The section appears between `## Dependencies` and `## Component Diagram`.
```

- [ ] **Step 2: Update the Output Quality Checklist (per-component mode)**

Append to the existing checklist:

```markdown
- [ ] If any constituent c4-code doc has Lifecycle Signals, the `## Entity Lifecycles` section is present with one block per entity
- [ ] Each lifecycle block has an Ownership claim (OWNS | CONTRIBUTES | CONSUMES)
- [ ] Each lifecycle block has a markdown-linked ERD row reference (or notes its absence)
- [ ] Each lifecycle block has at least one Transitions table (or a sourced explanation when no axis is detectable)
- [ ] Each lifecycle block has matching `USER-MANAGED-START` and `USER-MANAGED-END` markers with the slug `lifecycle-notes-<entity-slug>`
- [ ] Each lifecycle block has matching `AUTO-MANAGED:` markers with the slug `cross-component-lifecycle-conflicts-<entity-slug>` containing the placeholder body
- [ ] If a prior version of this doc existed, all prior `lifecycle-notes-*` blocks for still-present entities are preserved verbatim
```

- [ ] **Step 3: Update the per-component status line**

Update the example status block to include a lifecycle line:

```
C4-COMPONENT STATUS: COMPLETE
Component: <name>
Constituent code docs: N
Interfaces: N
External deps: N
Entity lifecycles: N (OWNS: A, CONTRIBUTES: B, CONSUMES: C)
Output: memory-bank/c4/components/c4-component-<name>.md
```

---

## Task 7: Add master-index lifecycle reconciliation to c4-component-agent.md

**Files:**
- Modify: `agents/c4-component-agent.md` — extend master-index workflow with Step 2.5 (Reconcile Lifecycle Ownership) and Step 4.5 (Render Cross-Component Lifecycle Conflicts); extend master-index status line; extend `## Memory Bank Scope` to allow per-component doc edits scoped to the AUTO-MANAGED lifecycle block

- [ ] **Step 1: Insert Step 2.5 after Step 2 (Verify Cross-References First) in master-index workflow**

```markdown
### Step 2.5: Reconcile Entity Lifecycle Ownership Across Components

For every per-component doc that emits an `## Entity Lifecycles` section, parse:
- The entity name (heading)
- The Ownership claim (OWNS / CONTRIBUTES / CONSUMES)
- The component name (this doc's own name, from `## Overview > Name`)

Build the **system-wide entity → writers map**:

```
entity_name → {
    OWNS:        [list of component names],
    CONTRIBUTES: [list of component names],
    CONSUMES:    [list of component names],
}
```

For each entity, determine severity per these rules (priority order — first match wins):

- `len(OWNS) >= 2`                                        → **CONFLICT** (two or more components claim sole ownership)
- `len(OWNS) == 0 AND len(CONTRIBUTES) >= 1`              → **CONFLICT** (writers exist but no OWNS claim — ownership unclear)
- `len(OWNS) == 1 AND (len(CONTRIBUTES) + len(CONSUMES)) >= 1` → **SHARED** (explicit owner declared; other components touch state)
- `len(OWNS) == 1 AND no other writers/readers`           → **OK**
- `len(OWNS) == 0 AND len(CONTRIBUTES) == 0 AND len(CONSUMES) >= 1` → **OK** (read-only access pattern)

#### 2.5a Fill the AUTO-MANAGED block in each per-component doc

For every (component, entity) pair where the component has a lifecycle block for that entity:

- **Read** the per-component doc
- Locate the `AUTO-MANAGED: cross-component-lifecycle-conflicts-<entity-slug>` block
- Replace its body with:
  ```
  - **Severity**: <OK | SHARED | CONFLICT>
  - **Other writers**: <comma-separated list of (component-name, claim) pairs — empty when no other writers>
  - **Other readers**: <comma-separated list of component-names — empty when no readers, otherwise list>
  - **Notes**: <one-line auto note, e.g., "Sole writer; no conflict." OR "Two OWNS claims — reconcile.">
  ```
- Use **Edit** to perform the replacement (match exact start+end markers; replace only the body between).

Re-write each affected per-component doc exactly once per run; never re-edit the same block twice. If a per-component doc has multiple lifecycle entries, one Edit per entity block.

#### 2.5b Emit Coverage Note when conflicts are detected

Surface the reconciliation result count in the master-index status line (see Step 5). The verifier independently re-runs this analysis and emits findings; this pass just makes the cross-component reality visible in each per-component doc.
```

- [ ] **Step 2: Add Step 4.5 (Render the system-wide conflict table) in `c4-component-relationships.md`**

Place AFTER existing Step 4c (Cross-Component Edges Table):

```markdown
#### 4d: Cross-Component Lifecycle Conflicts Table

Render the `## Cross-Component Lifecycle Conflicts` section per the c4-component-relationships template. Include one row per entity in the entity → writers map that has **SHARED** or **CONFLICT** severity. Empty (with the placeholder "(Empty when no cross-component conflicts detected.)" preserved) when all entities are OK.

For each row:

- **Entity** — entity name (backticked); link to its ERD row in `c4-entities.md` when present
- **Owner(s) (OWNS)** — comma-separated list of component names with OWNS claim, or `(none)`
- **Contributors (CONTRIBUTES)** — comma-separated list, or `—`
- **Severity** — `SHARED` or `CONFLICT`
- **Notes** — one-line summary: `"Multiple writers; explicit owner declared"`, `"Two OWNS claims — reconcile"`, `"Writers exist but no OWNS claim — ownership unclear"`, etc.

CONSUMES-only relationships are NOT listed in the system-wide table (they're not conflicts). The full reader list per entity is in each per-component doc's AUTO-MANAGED block.
```

- [ ] **Step 3: Update Memory Bank Scope in master-index mode**

In the `## Memory Bank Scope` section, add per-component docs to the master-index-mode writable paths:

```markdown
You write only to:
- `memory-bank/c4/components/c4-component-<name>.md` (per-component mode)
- `memory-bank/c4/c4-component.md` AND `memory-bank/c4/c4-component-relationships.md` (master-index mode — both files in one dispatch)
- `memory-bank/c4/components/c4-component-<name>.md` AUTO-MANAGED lifecycle-conflicts blocks ONLY (master-index mode — Step 2.5a; Edit-scoped to the marker pair)
```

- [ ] **Step 4: Update master-index status line**

Update the example status block:

```
C4-COMPONENT STATUS: COMPLETE
Mode: master-index
Components indexed: N (across M containers)
Unmapped components: K
Library / pure-utility components: P
Domain edges: E
Entities with lifecycle blocks: L
Lifecycle conflicts: CONFLICT=X, SHARED=Y, OK=Z
Per-component docs updated (lifecycle-conflicts blocks): U
Outputs:
  memory-bank/c4/c4-component.md
  memory-bank/c4/c4-component-relationships.md
```

- [ ] **Step 5: Update Output Quality Checklist (master-index mode)**

Append:

```markdown
- [ ] Cross-Component Lifecycle Conflicts section is present in c4-component-relationships.md (empty when no conflicts)
- [ ] Every per-component doc with an Entity Lifecycles section has its AUTO-MANAGED lifecycle-conflicts blocks filled in
- [ ] No AUTO-MANAGED block was edited outside its marker pair
```

---

## Task 8: Add lifecycle pass to c4-verifier-agent.md

**Files:**
- Modify: `agents/c4-verifier-agent.md` — add lifecycle pass to `full` mode, extend report template, extend status mapping, extend marker integrity check

- [ ] **Step 1: Extend the Mode list in `## Input Context`**

Add `lifecycle` to the mode enum (it remains a sub-pass of `full`; expose as standalone for ergonomics):

```markdown
1. **Mode** — one of:
   - `coverage` — only check file existence and manifest entries for code-level docs (fast; no hash recomputation)
   - `drift` — only recompute code-level hashes for existing manifest entries and compare
   - `iac` — re-walk IaC files, build an independent inventory, and cross-check against per-container docs' Infrastructure Resources sections
   - `entities` — cross-check `c4-entities.md` against c4-code Entity sections; verify FK target resolution; verify USER-MANAGED markers are intact
   - `lifecycle` — cross-check per-component Entity Lifecycles sections; detect ownership conflicts, orphans, and leaks against c4-code Lifecycle Signals
   - `full` — all five passes (default when called from `/sparkle-c4`)
```

- [ ] **Step 2: Insert a `### Lifecycle Pass (mode `lifecycle` or `full`)` section after the Entities Pass**

```markdown
### Lifecycle Pass (mode `lifecycle` or `full`)

Independent confirmation that per-component `## Entity Lifecycles` sections are consistent with the c4-code Lifecycle Signals AND with each other.

**Step L1: Re-read all per-component Entity Lifecycles sections**

Use **Glob** to list `memory-bank/c4/components/c4-component-*.md`. **Read** each. Parse the `## Entity Lifecycles` section when present. For each entity entry, capture:
- Entity name
- Ownership claim (OWNS | CONTRIBUTES | CONSUMES)
- State fields listed
- Component name (from `## Overview > Name`)
- Constituent c4-code docs (from the Mutation sources bullets)

**Step L2: Re-read all c4-code Lifecycle Signals subsections**

Use **Glob** to list `memory-bank/c4/code/c4-code-*.md`. **Read** each. For each entity's Lifecycle Signals block, capture:
- Entity name
- Mutation site count (count of bullets under Mutation sites)
- Read-only site count
- Doc path

Build a `code_level_writers` map: `entity_name → set of {doc_paths with ≥ 1 mutation site}`.
Build a `code_level_readers` map: `entity_name → set of {doc_paths with reads-only sites}`.

Build a `component_claims` map: `entity_name → list of {component, claim, constituent_doc_paths}`.

**Step L3: Detect findings**

For each entity in the union of code_level_writers and component_claims:

1. **STATE_OWNERSHIP_CONFLICT** — `count(claims where claim == OWNS) >= 2`
2. **STATE_OWNERSHIP_ORPHAN** — `code_level_writers[entity] non-empty AND count(claims where claim == OWNS) == 0`
3. **STATE_OWNERSHIP_LEAK** — for each `(component, claim=CONSUMES)` claim where ANY of `constituent_doc_paths ∩ code_level_writers[entity]` is non-empty (the component claims consume-only, but at least one constituent code doc shows writes)

For each finding, record the affected entity, components involved, and a one-line explanation in the verification report.

**Step L4: Aggregate lifecycle findings**

Count each finding category. Add a `### Lifecycle Pass` section to the report.

Severity:
- `STATE_OWNERSHIP_CONFLICT` → COVERAGE_GAP (hard failure — synthesis or product-side ambiguity to resolve)
- `STATE_OWNERSHIP_ORPHAN` → DRIFT_DETECTED (no owner declared — informational; consider tagging an OWNS)
- `STATE_OWNERSHIP_LEAK` → COVERAGE_GAP (claim is wrong — needs reclassification)
```

- [ ] **Step 3: Extend the recommendation rules in Step 5**

Insert these rules just BEFORE the existing `MISSING > 0` rule (severity priority: lifecycle conflicts trump simple drift):

```markdown
- `STATE_OWNERSHIP_CONFLICT > 0` → "Two or more components claim OWNS for the same entity. Inspect c4-verification.md § Lifecycle Pass and reconcile via either (a) re-running `/sparkle-c4 --refresh-from component` after the source claims are corrected, OR (b) hand-editing the USER-MANAGED lifecycle-notes blocks to clarify shared-ownership semantics."
- `STATE_OWNERSHIP_LEAK > 0` → "A component claims CONSUMES but its source shows writes. The component's claim is incorrect; rerun `/sparkle-c4 --refresh-from component` so the c4-component agent re-derives the claim."
- `STATE_OWNERSHIP_ORPHAN > 0` → "Entities have writers but no OWNS claim. Not necessarily wrong (a true shared lifecycle may have no single owner) — inspect c4-verification.md § Lifecycle Pass and decide whether to record an OWNS in code or document the no-owner reality."
```

- [ ] **Step 4: Extend the report template in Step 6**

In `## Summary`, add a Lifecycle-Level sub-table:

```markdown
### Lifecycle-Level (lifecycle and full modes only; otherwise omitted)

| Status | Count |
|--------|-------|
| Lifecycle entries verified | N |
| STATE_OWNERSHIP_CONFLICT | N |
| STATE_OWNERSHIP_ORPHAN | N |
| STATE_OWNERSHIP_LEAK | N |
```

Append these report sections after the Entities pass section:

```markdown
## State Ownership Conflicts — 2+ components claim OWNS for the same entity

(none)

OR

| Entity | Component A | Component B | Constituent Code Docs (A) | Constituent Code Docs (B) |
|--------|-------------|-------------|---------------------------|---------------------------|
| `Order` | order-service | billing-service | code/c4-code-orders.md | code/c4-code-billing-payments.md |

## State Ownership Orphans — entities have writers but no OWNS claim

(none)

OR

| Entity | Writers (CONTRIBUTES) | Constituent Code Docs |
|--------|----------------------|----------------------|
| `User` | auth-service, profile-service | code/c4-code-auth.md, code/c4-code-profiles.md |

## State Ownership Leaks — component claims CONSUMES but source shows writes

(none)

OR

| Entity | Component | Claim | Constituent Code Docs with Writes |
|--------|-----------|-------|----------------------------------|
| `Payment` | reporting-service | CONSUMES | code/c4-code-reporting-jobs.md |
```

- [ ] **Step 5: Extend the status line + status priority**

Append to the status mapping table:

```markdown
| Finding | Status mapping |
|---|---|
| `STATE_OWNERSHIP_CONFLICT` | `COVERAGE_GAP` |
| `STATE_OWNERSHIP_LEAK` | `COVERAGE_GAP` |
| `STATE_OWNERSHIP_ORPHAN` | `DRIFT_DETECTED` (informational; consider documenting) |
```

Update the example status line:

```
C4-VERIFIER STATUS: <CLEAN | DRIFT_DETECTED | COVERAGE_GAP | ABORTED>
Mode: <coverage | drift | iac | entities | lifecycle | full>
Counts: OK=N MISSING=N ORPHANED=N DRIFTED=N BROKEN_LINK=N STATE_OWNERSHIP_CONFLICT=N STATE_OWNERSHIP_ORPHAN=N STATE_OWNERSHIP_LEAK=N
Recommendation: <one-line recommendation>
Output: memory-bank/c4/c4-verification.md
```

- [ ] **Step 6: Extend the MARKER_INTEGRITY check (Step 4.4)**

Append after the existing marker rules:

```markdown
- Each per-component doc's `USER-MANAGED-START: lifecycle-notes-<entity-slug>` MUST have exactly one matching END marker with the same `<entity-slug>` — unmatched/duplicate markers are recorded as `MARKER_INTEGRITY` with the file path and marker slug.
- Each per-component doc's `AUTO-MANAGED: cross-component-lifecycle-conflicts-<entity-slug>` MUST have exactly one matching closing marker — unmatched/duplicate markers are recorded as `MARKER_INTEGRITY`.
```

---

## Task 9: Wire lifecycle context into /sparkle-c4 orchestrator

**Files:**
- Modify: `commands/sparkle-c4.md` — update Step 4b dispatch (note lifecycle synthesis), update Step 4c dispatch (note master-index lifecycle reconciliation), extend Step 9 report

- [ ] **Step 1: Update Step 4b dispatch prompt requirements**

In the per-component dispatch prompt (Step 4b), append a new prompt requirement (item 8):

```markdown
  - prompt MUST include:
    1. Methodology: read `${CLAUDE_PLUGIN_ROOT}/agents/c4-component-agent.md`
    2. Mode: `per-component`
    3. Component name
    4. List of constituent c4-code doc paths
    5. Output path: `memory-bank/c4/components/c4-component-<name>.md`
    6. Run metadata
    7. Project hints: relevant excerpt from `memory-bank/systemPatterns.md` § Guiding Principles
    8. Lifecycle context: per-component synthesis aggregates Lifecycle Signals from constituent c4-code docs into a new `## Entity Lifecycles` section. Self-assessed ownership (OWNS/CONTRIBUTES/CONSUMES) is the per-component agent's responsibility; cross-component reconciliation happens in the subsequent master-index pass.
    9. Template path: `${CLAUDE_PLUGIN_ROOT}/templates/c4-component-template.md`
```

- [ ] **Step 2: Update Step 4c dispatch prompt requirements**

In the master-index dispatch prompt, after item 7 (template paths), append:

```markdown
    8. Lifecycle reconciliation context: after producing the master-index files, the agent updates the AUTO-MANAGED `cross-component-lifecycle-conflicts-<entity-slug>` blocks in each per-component doc using the entity → writers map built from per-component Entity Lifecycles sections. This is the ONLY case in which the master-index dispatch edits per-component docs; the edits are scoped to the marker pair only.
```

- [ ] **Step 3: Extend Step 9 completion report**

In the Step 9 report template, add a Lifecycle section AFTER the existing Entities section:

```markdown
Lifecycle:
  Components with Entity Lifecycles : N
  OWNS claims                       : N
  CONTRIBUTES claims                : N
  CONSUMES claims                   : N
  Cross-component conflicts         : CONFLICT=N, SHARED=N
  Verifier findings                 : STATE_OWNERSHIP_CONFLICT=N, STATE_OWNERSHIP_ORPHAN=N, STATE_OWNERSHIP_LEAK=N
  Lifecycle report                  : memory-bank/c4/c4-verification.md (in §Lifecycle Pass)
```

---

## Task 10: Extend smoke-test fixture with lifecycle-bearing models

**Files:**
- Modify: `test-fixtures/c4-entities-smoke/app/models/__init__.py` (if it exists; otherwise create)
- Create: `test-fixtures/c4-entities-smoke/app/models/order.py`
- Create: `test-fixtures/c4-entities-smoke/app/services/__init__.py`
- Create: `test-fixtures/c4-entities-smoke/app/services/order_review.py`

- [ ] **Step 1: Add `app/models/order.py` with an explicit `status` state field**

```python
"""Order entity — exercises lifecycle ownership detection.

The order-service module is the canonical owner of state transitions.
A second module (services/order_review.py) writes Order.status too,
exercising the CONTRIBUTES + cross-component conflict path.
"""
from datetime import datetime
from decimal import Decimal
from enum import Enum
from sqlalchemy import Column, ForeignKey, String, DateTime, Numeric, CheckConstraint
from sqlalchemy.dialects.postgresql import UUID

from app.models.user import Base


class OrderStatus(str, Enum):
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"
    SHIPPED = "shipped"
    CANCELLED = "cancelled"


class Order(Base):
    """Customer order — primary lifecycle entity."""

    __tablename__ = "orders"
    __table_args__ = (
        CheckConstraint(
            "status IN ('pending','approved','rejected','shipped','cancelled')",
            name="orders_status_check",
        ),
    )

    id = Column(UUID(as_uuid=True), primary_key=True)
    organization_id = Column(
        UUID(as_uuid=True),
        ForeignKey("organizations.id"),
        nullable=False,
    )
    customer_id = Column(
        UUID(as_uuid=True),
        ForeignKey("users.id"),
        nullable=False,
    )
    status = Column(String(20), nullable=False, default=OrderStatus.PENDING.value)
    total = Column(Numeric(10, 2), nullable=False)
    created_at = Column(DateTime, nullable=False, default=datetime.utcnow)
    updated_at = Column(DateTime, nullable=False, default=datetime.utcnow)


def approve_order(order: Order, total: Decimal) -> None:
    """Approve an order — only allowed from PENDING."""
    if order.status != OrderStatus.PENDING.value:
        raise ValueError("Only pending orders can be approved")
    if total < 0:
        raise ValueError("Negative total")
    order.status = OrderStatus.APPROVED.value
    # Emit domain event
    events.publish("OrderApproved", order_id=order.id)


def reject_order(order: Order, reason: str) -> None:
    """Reject an order — only allowed from PENDING."""
    if order.status != OrderStatus.PENDING.value:
        raise ValueError("Only pending orders can be rejected")
    order.status = OrderStatus.REJECTED.value
    events.publish("OrderRejected", order_id=order.id, reason=reason)


def ship_order(order: Order) -> None:
    """Ship an approved order."""
    if order.status != OrderStatus.APPROVED.value:
        raise ValueError("Only approved orders can be shipped")
    order.status = OrderStatus.SHIPPED.value
    events.publish("OrderShipped", order_id=order.id)


class events:
    """In-fixture stub for domain-event publishing — replaced by a real bus in prod."""

    @staticmethod
    def publish(event_name: str, **payload) -> None:
        return None
```

- [ ] **Step 2: Create `app/services/__init__.py` (empty file)**

```python
```

- [ ] **Step 3: Create `app/services/order_review.py` — second module that writes Order.status**

```python
"""Order review service — exercises the CONTRIBUTES lifecycle path.

This module ALSO writes Order.status, so the c4-component agent should record
it as a second writer. The expected outcome:
  - models/order.py's component claims OWNS (it's where the canonical
    transition functions live)
  - services/order_review.py's component claims CONTRIBUTES
  - c4-verifier reports STATE_OWNERSHIP_CONFLICT only if both end up claiming
    OWNS; with the current code, expected severity is SHARED (one OWNS, one
    CONTRIBUTES)
"""
from app.models.order import Order, OrderStatus, events


def auto_cancel_stale(order: Order) -> None:
    """Auto-cancel orders that have been pending too long."""
    if order.status == OrderStatus.PENDING.value:
        order.status = OrderStatus.CANCELLED.value
        events.publish("OrderAutoCancelled", order_id=order.id)


def force_reject(order: Order, reason: str) -> None:
    """Admin override — reject any non-terminal order."""
    if order.status in {OrderStatus.PENDING.value, OrderStatus.APPROVED.value}:
        order.status = OrderStatus.REJECTED.value
        events.publish("OrderAdminRejected", order_id=order.id, reason=reason)
```

- [ ] **Step 4: Update `app/models/__init__.py` to re-export Order (if the file exists)**

If the file does not exist, create it. Otherwise leave existing contents and only add the line:

```python
from app.models.order import Order, OrderStatus, approve_order, reject_order, ship_order
```

---

## Task 11: Verification + commit

- [ ] **Step 1: Grep for marker pairs to confirm well-formed templates**

Run:

```bash
grep -c "USER-MANAGED-START: lifecycle-notes" templates/c4-component-template.md
grep -c "USER-MANAGED-END: lifecycle-notes" templates/c4-component-template.md
grep -c "AUTO-MANAGED: cross-component-lifecycle-conflicts" templates/c4-component-template.md
grep -c "/AUTO-MANAGED: cross-component-lifecycle-conflicts" templates/c4-component-template.md
```

Expected: each count equals 1 (one example block in the template).

- [ ] **Step 2: Spot-check the touched agent files**

Run:

```bash
grep -n "STATE_OWNERSHIP" agents/c4-verifier-agent.md
grep -n "Lifecycle Signals" agents/c4-code-agent.md
grep -n "Entity Lifecycles" agents/c4-component-agent.md
```

Expected: each search returns multiple hits, demonstrating coverage.

- [ ] **Step 3: Cross-check acceptance criteria**

For each acceptance criterion from the spec, point to the file/section that implements it:

| Acceptance Criterion | File / Section |
|---|---|
| `## Entity Lifecycles` section emitted per component when entities are touched | `templates/c4-component-template.md` + `agents/c4-component-agent.md` Step 5.5 |
| Each entry has `Ownership: OWNS | CONTRIBUTES | CONSUMES` | template scaffold + Step 5.5.2 |
| Transitions captured as markdown state tables with guards and emitting events | template scaffold + Step 5.5.1 |
| c4-verifier detects `STATE_OWNERSHIP_CONFLICT`, `STATE_OWNERSHIP_ORPHAN`, `STATE_OWNERSHIP_LEAK` | `agents/c4-verifier-agent.md` Lifecycle Pass |
| Hand-authored notes preserved via USER-MANAGED markers | template scaffold + Step 5.5.4 |
| Lifecycle entries cross-reference the entity's ERD row (or note its absence) | Step 5.5.3 |
| Idempotency manifest accounts for lifecycle content hashes | `templates/c4-manifest-template.md` lifecycle_hash column + counters |

- [ ] **Step 4: Commit changes in logical chunks**

```bash
git add templates/c4-code-template.md templates/c4-component-template.md \
        templates/c4-component-relationships-template.md templates/c4-manifest-template.md
git commit -m "feat(c4-template): add entity-lifecycle scaffolding to templates"

git add agents/c4-code-agent.md
git commit -m "feat(c4-code-agent): add Step 3.8 lifecycle-signal detection"

git add agents/c4-component-agent.md
git commit -m "feat(c4-component-agent): synthesize per-component lifecycles + master-index reconciliation"

git add agents/c4-verifier-agent.md
git commit -m "feat(c4-verifier): add lifecycle pass with ownership conflict/orphan/leak findings"

git add commands/sparkle-c4.md
git commit -m "feat(c4): wire lifecycle context into /sparkle-c4 dispatches + report"

git add test-fixtures/c4-entities-smoke/app/models/order.py \
        test-fixtures/c4-entities-smoke/app/models/__init__.py \
        test-fixtures/c4-entities-smoke/app/services/__init__.py \
        test-fixtures/c4-entities-smoke/app/services/order_review.py
git commit -m "test(c4): add lifecycle-bearing models to smoke fixture"
```

---

## Self-Review

**Spec coverage:**
- [x] Ownership claim (OWNS/CONTRIBUTES/CONSUMES) — Tasks 2, 5, 6
- [x] Transition table per axis — Tasks 2, 6
- [x] Cross-component conflicts — Tasks 2, 3, 7
- [x] Emitted domain events — Tasks 1, 5, 6
- [x] Verifier finding types — Task 8
- [x] USER-MANAGED notes — Tasks 2, 6
- [x] ERD cross-reference — Tasks 2, 6
- [x] Manifest content hashes — Task 4
- [x] Out of scope (no recommendations, no ERD generation, component-level only) — observed in all tasks

**Placeholder scan:** No "TBD" / "implement later" / unspecified items found.

**Type consistency:** Marker slugs (`lifecycle-notes-<entity-slug>`, `cross-component-lifecycle-conflicts-<entity-slug>`) are consistent across template, per-component agent, master-index agent, and verifier. Ownership tokens (`OWNS`, `CONTRIBUTES`, `CONSUMES`) and severity tokens (`OK`, `SHARED`, `CONFLICT`) are consistent across all files.