# Spec: `/sparkle:_brainstorm` — Conversational Front-End for Roadmap + Plan + Creative

> ⚠️ **HISTORICAL DESIGN SNAPSHOT — SUPERSEDED BY THE SHIPPED IMPLEMENTATION.**
> Source of truth is the runtime files (`commands/_brainstorm.md`,
> `context/brainstorming.md`), not this design doc. Where they differ, the runtime
> files win. Notably, this doc still describes (a) bringing the **agent-rules index
> current** before approval — final behavior is **read-only** before approval, with
> `/sparkle:build` Step 0.1 re-establishing currency later; and (b) a concrete-spec gate
> with **hardcoded End-User fields** — final behavior is **Feature-Type aware**
> (End-User invocation/success/persistence *or* NFR Test Method / Success Metrics /
> Observable Location).

**Date**: 2026-06-18
**Owner**: Greg Jednaszewski
**Status**: Draft (awaiting approval) — IMPLEMENTED (see banner above)
**Plugin version target**: next minor

## 1. Problem

The current path from idea to a build-ready task requires three structured commands run in sequence:

1. `/sparkle:roadmap feature create` — name the feature, confirm priority, walk the L1–L4 complexity decision tree.
2. `/sparkle:plan` — auto-provision the task, dispatch the **Spec Writer Agent** to draft a specification from product context, review it, decide whether creative is needed.
3. `/sparkle:creative` — spawn specialized Opus sub-agents (architecture, UI/UX, algorithm, user-journey) that each write a creative doc.

This is rigorous but front-loads a lot of ceremony: the user must pick a complexity level, the spec is drafted by an agent rather than discovered in dialogue, and design exploration is delegated to sub-agents rather than worked out collaboratively. For users who want the **superpowers brainstorming experience** — natural, one-question-at-a-time dialogue that turns an idea into an approved design — there is no entry point that produces Sparkle-conformant artifacts.

## 2. Goals & Non-Goals

### Goals

1. Add a single command, `/sparkle:_brainstorm`, that delivers the superpowers brainstorming UX: explore context, ask one question at a time, propose 2–3 approaches, present the design section by section, get explicit approval before writing anything.
2. Produce artifacts **identical in standard** to running `roadmap create` → `plan` → `creative`: a roadmap feature file, a fully-populated task file, and a creative design doc, on a `feature/<slug>` branch ready for `/sparkle:build`.
3. Drop the L1–L4 complexity prompt and routing from the user-facing experience — complexity is **inferred silently** and recorded for downstream compatibility.
4. Replace the automated Spec Writer Agent Q&A and the specialized creative sub-agents with **conversational** spec and design exploration, run on the active model.
5. **Actively leverage saved memory-bank knowledge** — product.md, standards.md (incl. Guiding Principles), architecture.md, technology.md, agent rules (incl. `_learned/`), existing roadmap, c4 glossary, and prior tasks/archives — to inform the questions, the proposed approaches, and the final design. This is the primary value-add over plain superpowers.
6. Retain **all** of Sparkle's planning-quality gates: concrete-spec validation, Test Strategy population, soft glossary/naming loader, and the taxonomy lint gate.
7. Retain Sparkle's git hygiene: discovery, clean-tree gate, version gate, protected-branch routing.

### Non-Goals

- Mid-conversation resumption. If interrupted before approval, nothing is written — re-run from scratch. After approval, the task exists and the user proceeds with `/sparkle:build`.
- A separate `docs/superpowers/specs/` design doc for the *target* project. The task file is the spec; the creative doc captures the design. (This spec doc is for building the command itself.)
- Spawning the specialized Opus creative sub-agents. Design exploration is conversational.
- A separate admin PR for the new feature. The feature file and the `next.md` backlog edit ride the feature branch (single PR), matching `/sparkle:plan`'s auto-provisioning precedent.
- Changing any existing command or downstream behavior. `/sparkle:build`, `/sparkle:archive`, etc. consume the artifacts unchanged.

## 3. Placement & Shape

- New command file: `commands/_brainstorm.md`. Auto-registered via the existing `"commands": "./commands"` manifest entry. The leading underscore groups it as an alternate entrypoint alongside `sparkle.md`.
- Argument hint: `[idea or feat-slug] [--offline]`.
  - No argument or a free-text idea → start a fresh brainstorm.
  - An existing `feat-slug` → brainstorm to flesh out / plan an already-created roadmap feature.
- Runs on the active session model (no model override). Loads the superpowers brainstorming prompt as its conversational engine.
- Prints the standard Sparkle context line first, like every other command.

## 4. Conversation Flow (superpowers UX)

1. **Sparkle State Knowledge Load** (see §5) — read-only, runs up front.
2. **Clarifying questions, one at a time** — multiple-choice preferred; focus on purpose, constraints, success criteria. No complexity prompt, no L1–L4 language. Questions are shaped by loaded knowledge (e.g., reference known personas, existing components, learned rules).
3. **Propose 2–3 approaches** with trade-offs and a lead recommendation, grounded in standards.md, architecture.md and technology.md.
4. **Present the design section by section** (architecture, components, data flow, error handling, testing), asking for approval after each. Scale each section to its complexity.
5. **HARD GATE** — no memory-bank writes, no branch creation, no commits until the user approves the design. (Text-only; no visual companion.)

## 5. Sparkle State Knowledge Load (primary value-add)

Before asking questions, the command loads and *uses* saved knowledge from the metadata branch (via `git show`, never the working tree), and surfaces what it learned so the dialogue is visibly informed:

| Source | What it informs |
|--------|-----------------|
| `product.md` | Personas (Primary Persona for the spec), objectives, NFRs, repo structure |
| `standards.md` | **Guiding Principles** + code/testing conventions — proposed approaches must respect these; deviations flagged with justification |
| `architecture.md` | Architecture, design and integration patterns |
| `technology.md` | Tech stack, components, APIs — grounds approaches in what exists |
| `agent-rules/` + `agent-rules/_learned/` | User-supplied + auto-learned rules injected into the design context; the rules index is brought current first (same check as `/sparkle:plan`/`/sparkle:creative`) |
| `roadmap/` (features + versions) | Avoid duplicating existing features; offer to link/relate; place the new feature in `next` |
| `c4/c4-glossary.md` | Canonical vocabulary via the soft glossary loader (naming conventions block) |
| existing `tasks/` + `archive/` | Surface similar prior work and patterns to reuse |

The load is resilient: any missing file is skipped with an informational note (e.g., no glossary → skip naming conventions), never blocking the conversation.

## 6. Artifacts Produced on Approval

Identical in standard to the three-command output:

- `memory-bank/roadmap/<feat-slug>.md` — frontmatter (`version: next`, `status`, `priority`, `complexity`, `linked_tasks`, `created`) + description + complexity rationale.
- `memory-bank/roadmap/versions/next.md` — `<feat-slug>` added to the `features:` list (created with `status: planning` if absent).
- `memory-bank/tasks/<slug>.md` — fully populated from `task-template.md`: frontmatter + header (Complexity, Status, Roadmap, Branch), Task Description, User Journey Definition, **Specification** (Feature Type, Primary Persona, Invocation Method, Success Criteria, canonical Acceptance Criteria, Scope Boundaries), Test Strategy, Implementation Roadmap (phases), Creative Phases (marked complete), Execution State.
- `memory-bank/creative/<slug>-design.md` — the agreed design captured as the conversational equivalent of a creative doc (approaches considered, decision, rationale).

## 7. Gates Retained (full conformance)

Applied to the conversation's output before artifacts are committed, exactly as `/sparkle:plan` applies them:

1. **Concrete-spec validation gate** — exact invocation location/element, exact success message, exact persistence location, and at least `AC-ENTRY-1` + `AC-HAPPY-1`. If the design is too vague, return to dialogue to resolve.
2. **Test Strategy population** — emphasis, target test count, files to create vs extend, what not to test, per-phase guidance (guided by standards.md testing conventions).
3. **Glossary / naming conventions** — soft loader; canonical terms injected; `NEW_TERMS_INTRODUCED` surfaced. Skipped when no glossary exists.
4. **Taxonomy lint gate** — acceptance-criteria categories forced into canonical prefixes (`AC-ENTRY`, `AC-HAPPY`, `AC-ERROR`, …) with the re-prompt loop, before the task file is committed.

## 8. Complexity — Inferred, Never Prompted

After the design is agreed, derive Level 1–4 from scope, number of components, and design depth. Record it in both the feature and task files with `Complexity rationale: inferred by /sparkle:_brainstorm`. The user never sees the decision tree. Downstream `/sparkle:build` consumes the level unchanged.

## 9. Git Lifecycle

1. **Up front (read-only):** context line → v1-structure guard → discovery (synchronous fetch; `--offline` skips with a warning) → clean-tree gate → version gate.
2. **Slug derivation** happens mid-conversation once the feature is understood, with the creation-time collision policy (resume / different slug / abort) per `slug-rules.md`.
3. **On approval:** create `feature/<slug>` off `origin/<metadata_branch>` per `branch-routing.md`; write all artifacts on that branch (feature file + `next.md` edit ride the feature branch — the §4.1 link exception, single PR); run the gates; commit + push. **No PR is opened** — `/sparkle:archive` opens it. Never touches a protected branch.

## 10. Terminal Handoff

Ends with the Sparkle analog of superpowers' writing-plans hand-off:

```
Next likely: /sparkle:build <slug>
```

## 11. Open Decisions (resolved)

- **Single-PR routing** (feature file rides the feature branch rather than a separate admin PR) — accepted.
- **No mid-conversation resumption** — accepted.