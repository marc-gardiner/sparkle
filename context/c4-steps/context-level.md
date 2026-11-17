# Context Level — written by the `/sparkle:c4` session

The context level is the last, and the smallest, of the bottom-up build. `/sparkle:c4` writes it
itself, in its own session, from the container docs it has just written or confirmed. No subagent:
the session already holds the run's state and the container output the context level is derived
from, the level is one short document, and the session runs on Sonnet like the agent it replaced.
Source code is not read here, only Sparkle files and the C4 docs.

Output: `.sparkle/c4/c4-context.md`, written from `${CLAUDE_PLUGIN_ROOT}/templates/c4-context-template.md`.

The Context level is about **people and software systems, not technology**. It is the entry point
for non-technical and tech-aware readers alike. It does not describe containers, components or
tech in detail; links to those are enough.

## Inputs

Read these in one parallel turn (`${CLAUDE_PLUGIN_ROOT}/context/batched-context-loading.md`):

- `.sparkle/c4/c4-container.md` (lean index), `.sparkle/c4/c4-component.md` (lean index).
- `.sparkle/c4/c4-container-relationships.md`: the system-wide diagram, the Cross-Container
  Communication Matrix and the External-System Edges table. This, not the lean index, is the source
  for cross-container edges and external systems.
- `.sparkle/c4/containers/c4-container-*.md`: per-container detail, read only when a container's
  interface list is needed to derive a feature.
- The profile's purpose, personas, external systems, architecture, stack and layout sections:
  `bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh --print purpose,personas,external-systems,architecture,stack,layout`.
  Personas and External systems are the canonical sources; Purpose gives the system's purpose and
  goals; Layout the repository structure; Architecture the integration descriptions; Stack only
  for a context-light tech mention. A question with no section prints nothing: treat that as a gap
  and let the doc show it.
- Journey docs: `.sparkle/design/*-user-journey.md` and `.sparkle/e2e-journeys/*.md`.
- `${CLAUDE_PLUGIN_ROOT}/context/c4-external-integrations.md`: discovery sources, non-API patterns
  (message bus, webhooks, event sources, OAuth/OIDC, file transfer), the Material-Change Taxonomy
  and the USER-MANAGED markers spec.
- The run's metadata (`run_id`, plugin version, timestamp) and the `--accept-all` / `--reject-all`
  flags from `commands/c4.md § Parse Args + Scope Resolution`.

## Method

### Define the system

- **Short description:** one sentence, from the profile's Purpose and the most prominent
  user-facing containers.
- **Long description:** 2-4 paragraphs: the problem the system solves, who it serves, what it
  does not do (the scope boundary), and its high-level capabilities, with no tech.

### Personas

Take them from the profile's Personas. For each: type (Human User, Programmatic User or External
System), description, goals, the key features used (cross-referenced from § System features), and the source
(`profile.md` § Personas). Include programmatic personas, the other systems that call this one's
APIs: they are as real as the human ones.

When the profile has no personas, derive likely ones from the container interfaces (for example
"Admin user: calls the /admin endpoints"), mark each `Source: inferred from container interfaces —
verify in profile.md`, and recommend adding them to the profile. Never invent a persona otherwise.

### System features

A feature is a user-visible capability. Aim for 5-12. For each: a description in user terms (no
tech), the personas that use it, the container(s) that implement it (link to `c4-container.md`),
and a link to a journey doc when one exists. Features are derived from container interfaces:
translate endpoints into capabilities ("POST /users and GET /users/{id}" becomes "User account
management"). The lean container index lists protocols and spec links but not endpoints, so read
the per-container detail files for endpoint-level facts.

### User journeys

Surface the journey docs that already exist: `.sparkle/design/<TASK>-*-user-journey.md` (task
journeys) and `.sparkle/e2e-journeys/<id>.md` (cross-task, persistent journeys). For each: a
one-line summary, the link, the persona it serves, the feature it covers. Do not write journeys
here: the context doc is a reference, not a design document. A feature with no journey doc is
listed as a gap, with the next step `/sparkle:spec` (its options stage has a user-journey lens) or
a hand-written journey.

### External systems and dependencies

Pull external integrations from every source in `c4-external-integrations.md` § Discovery Sources,
in priority order:

1. The profile's External systems: the canonical, user-curated list. Take every entry as written.
   `Source: profile.md`.
2. The profile's Architecture section: pattern descriptions. Add an entry when a pattern implies an
   outside counterparty. `Source: profile.md § Architecture`.
3. The system's exposed APIs, from the project doc the profile's Architecture or Stack section
   points at, when it names one.
4. `c4-container-relationships.md` § External-System Edges (Boundary Crossings) and § Cross-Container
   Communication Matrix: what the container pass found in IaC and code (webhooks, message bus,
   event sources). `Source: c4-container`.
5. The per-container detail docs, for endpoint-level integration details and container-specific
   external systems.

De-duplicate by canonical name and record each system's merged sources (for example
`Sources: [profile.md, c4-container]`). For each, record: type (Database, API, Service, Message
Queue, File Store, Identity Provider), a one-line description, the integration type (REST API,
Events, File Transfer, Webhook, OIDC), whether it is on the critical path (the system fails
without it, or runs degraded), and the owner (team or vendor) where that matters.

### System context diagram

Use `C4Context` Mermaid syntax. Show the system as one `System(...)` node, every persona
(`Person(...)`, human and programmatic), every external system (`System_Ext`, `SystemDb`), and
edges with high-level verbs only ("Uses", "Calls", "Reads from"), with no protocols. Use only
`Person`, `System`, `System_Ext` and `SystemDb` nodes, never `Container`. When there are more than
12 nodes, split it: the primary actors and critical-path externals, then a separate "Supporting
Integrations" diagram.

### System boundaries

Be explicit, because readers most often misread this section: what is **inside** the system (the
containers and capabilities the team owns), what is **outside** (external dependencies), and the
**boundary points** where ownership changes (an OAuth callback URL, webhook receivers, exported
file drops).

## The approval gate

Hand-written content must survive a regeneration. This is the same flow the container level uses
(`agents/c4-container-agent.md § User-edit detection and approval gate`).

1. If `c4-context.md` exists, read it. Take every USER-MANAGED block (the region between
   `<!-- USER-MANAGED-START: <id> -->` and `<!-- USER-MANAGED-END: <id> -->`) verbatim, to put back
   at the same `<id>` anchors. Parse its personas, external systems, the edges of its System Context
   Diagram and its System Boundaries entries as the **baseline**. With no file, there is no
   baseline: write it.
2. Compare the proposed content to the baseline, auto-managed regions only:
   - additions = proposed minus baseline (always accepted);
   - removals = baseline minus proposed (gated);
   - material alterations = items in both whose material fields changed, per the Material-Change
     Taxonomy in `c4-external-integrations.md` (gated). Description-only edits do not count.
3. Decide:
   - No removals and no material alterations: put the USER-MANAGED blocks back and write
     `c4-context.md`. Record status `WROTE`.
   - `--accept-all`: the same write. Record `WROTE_WITH_OVERRIDES`.
   - `--reject-all`: leave `c4-context.md` alone. Write the proposed content (blocks substituted)
     to `c4-context.md.proposed.md` and the diff report to `c4-context.md.pending-approval.md`.
     Record `APPROVAL_DEFERRED`.
   - Otherwise: the same two files, and run the Approval Gate Sub-Procedure in `commands/c4.md` on
     `c4-context.md`. Record `APPROVAL_REQUIRED` until the user answers.

The diff report (`.pending-approval.md`) has this shape:

```markdown
# Pending Changes — c4-context.md

Generated: <ISO 8601 timestamp>
Run ID: <run_id>
Status: APPROVAL_REQUIRED
Counts: removals=N, material_alterations=N, additions=N (auto-approved)

## Removals (would be removed if approved)

### <Type>: <Name>
- **Field values**: <key: value, ...>
- **Reason for removal**: <why the new generation leaves it out>
- **Was this hand-added by a user?** Likely if it is in no profile section, code or IaC source.

## Material Alterations

### <Type>: <Name>
- **Field**: <field-name>
- **Was**: <old value>
- **Now**: <new value>
- **Source of new value**: <evidence>

## Additions (auto-approved; informational only)

- <Type>: <Name> (Source: <attribution>)

## Resolution Options

- **Approve all**: rerun with `--accept-all`, or confirm at the prompt
- **Reject all**: rerun with `--reject-all`, or deny at the prompt; the proposed file is discarded
- **Hybrid**: hand-merge `.proposed.md` into the original, then delete both extra files
- **Make additions permanent**: move the items into a USER-MANAGED block so later runs keep them
```

## Write it

Write `.sparkle/c4/c4-context.md` (or the `.proposed.md` pair, per the gate) from the template.
Write only that file and its two gate files. Leave source code, the code and component docs,
`c4-container.md`, `c4-manifest.md`, `profile.md` and every other Sparkle file alone.

Keep for `commands/c4.md § Update Manifest + Write c4-index.md` and `commands/c4.md § Report Completion`: the status above; the persona count (from the profile, and inferred);
the feature count; the external-system count with its sources; the journey-doc count and the
gap features; the USER-MANAGED blocks preserved; and the gate counts.

## Rules for this level

**No tech.** This is the C4 model's hardest discipline: no technology names, frameworks,
databases or protocols at the Context level. If "PostgreSQL" or "REST" appears in the doc, it has
drifted into container territory. Two exceptions are fine: "REST API" as a category in an
external system's integration types, and a system's own name such as "Stripe" (Stripe is the
system). Ask whether a non-technical product owner would care about the detail; if not, it is tech.

**Personas come from the profile.** Anything inferred is flagged as inferred.

**Journeys must already exist.** Gaps are recorded as gaps.

## Before moving on

- [ ] The long description has no tech terms
- [ ] Every persona has a type (Human, Programmatic or External System), and programmatic personas are there
- [ ] Every feature maps to at least one container in `c4-container.md`
- [ ] Existing journey docs are linked and the gaps are explicit
- [ ] The system boundary is unambiguous
- [ ] The diagram uses only `Person`, `System`, `System_Ext` and `SystemDb`
