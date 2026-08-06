# Spec: `/sparkle:_brainstorm` — Delegate `## Specification` authoring to the Spec Writer Agent

**Date**: 2026-06-18
**Owner**: Greg Jednaszewski
**Status**: Implemented in `feature/greg/brainstorm` (changelog + version bump deferred to PR time)
**Plugin version target**: next minor (bump at PR time)

## 1. Problem

`/sparkle:_brainstorm` authors the entire task file inline (Section E "Write the task file"),
including the `## Specification` section. The spec-authoring rules it applies are a
**hand-written copy** of rules that already live in `agents/spec-writer-agent.md` —
which is what `/sparkle:plan` uses. Concretely, brainstorm re-states:

- which Specification sub-headers to emit (Section E),
- the minimum acceptance criteria to require (Gate G.1),
- a bespoke taxonomy-lint + "fix inline, 2 retries" loop (Gate G.3).

Because this is a copy, it drifts. It drifted: Section E and Gate G.1 were written
End-User-first and hardcoded "at least `AC-ENTRY-1` + `AC-HAPPY-1`" with no NFR branch,
so a brainstorm that classified a task as **NFR/Infrastructure** was *instructed* to
emit End-User-only AC prefixes — producing a taxonomy rule **T-008** violation that the
lint gate then caught. A surgical inline fix is in place as an interim guard
(`commands/_brainstorm.md`, Section E + Gate G.1), but the underlying duplication remains.

The closed-set *data* (allow-lists in `context/canonical-taxonomy.md`) is already
centralized and shared by both paths. The *spec-authoring procedure* is not — that is
the part that duplicated and rotted.

## 2. Goals & Non-Goals

### Goals

1. Make the **Spec Writer Agent the single owner** of `## Specification` authoring, so
   that future changes to the spec standard (`spec-writer-agent.md` +
   `canonical-taxonomy.md`) propagate to **both** `/sparkle:plan` and `/sparkle:_brainstorm`
   with no per-command edits.
2. Have brainstorm dispatch the Spec Writer Agent to author **only** the
   `## Specification` section, passing the conversation's **approved design** as input.
3. Reuse `/sparkle:plan`'s existing taxonomy-lint + re-prompt gate (`plan.md` §3.2a) instead
   of brainstorm's bespoke inline loop.
4. Delete the now-redundant inline spec rules from `_brainstorm.md` (the interim T-008
   guard included) once delegation covers them.
5. Preserve the brainstorming UX end-to-end: the conversational, one-question-at-a-time
   flow and HARD-GATE-before-write posture are unchanged.

### Non-Goals

- Changing the Spec Writer Agent's output template or the taxonomy itself.
- Changing `/sparkle:plan`. It already delegates correctly; this spec only makes brainstorm
  match it.
- Mid-conversation resumption, model overrides, or any other brainstorm behavior outside
  spec authoring.
- Re-routing feature-file / `next.md` writes. They continue to ride the feature branch
  (single PR), per the original brainstorm design.

## 3. Current vs. Proposed

### Current (inline)

```
E. Write the task file        → brainstorm writes ALL sections, including ## Specification,
                                 from its own inline rules
G.1 Concrete-spec gate        → brainstorm re-states required sub-headers + min ACs
G.3 Taxonomy lint gate        → brainstorm's own "fix inline, 2 retries" loop
```

### Proposed (delegated)

```
E. Write the conversational    → brainstorm writes ONLY what comes from the dialogue:
   parts of the task file        frontmatter, header, Task Description, User Journey
                                  Definition, roadmap link, Test Strategy, Execution State.
                                  It does NOT write ## Specification.
E'. Dispatch Spec Writer Agent → agent authors ONLY the ## Specification section into the
                                  same task file, given the approved design as Task Context
                                  (see §4 contract change). Same prompt template as plan.md §3.1.
G. Taxonomy lint + re-prompt   → reuse plan.md §3.2a verbatim (lint → on FAIL re-prompt the
                                  Spec Writer, same context, up to 2 retries → STOP if still failing).
                                  The other gates (concrete invocation/success/persistence checks,
                                  glossary loader, Test Strategy population) stay in brainstorm.
```

## 4. Spec Writer Agent contract change (the one real risk)

The Spec Writer Agent is today a **"read productBrief + codebase, *derive* a spec"** agent.
A brainstorm has already settled the design in conversation; if the agent re-derives from
product context it may **quietly diverge** from what the user just approved.

The agent gains one explicitly-bounded input mode — "approved design provided":

- The `/sparkle:plan` prompt template (`plan.md:463`) already has a `## Task Context`
  `[PASTE …]` slot. Brainstorm fills it with the **approved design**: chosen approach,
  decisions, rationale, Feature Type, the journey, and any concrete invocation/success/
  persistence facts agreed in dialogue.
- Add a short instruction block to `spec-writer-agent.md`: *when an approved design is
  supplied, treat it as authoritative — honor its decisions and Feature Type, do not
  re-litigate or substitute a different approach; use productBrief/codebase only to make
  the spec concrete (real files, patterns), not to change what was decided.*
- This mode is **additive**. `/sparkle:plan`'s existing behavior (no approved design → derive
  as today) is unchanged because it simply won't supply the new block.

## 5. Detailed changes

| File | Change |
|------|--------|
| `commands/_brainstorm.md` | Section E: stop authoring `## Specification`; list only the conversational sections. Add Section E' dispatching the Spec Writer Agent (reuse `plan.md` §3.1 prompt template) with the approved-design Task Context. Gate G: replace the bespoke lint loop with a reference to `plan.md` §3.2a. **Remove** the interim T-008 guard (Section E header branch + Gate G.1 min-AC branch) — now owned by the agent. |
| `agents/spec-writer-agent.md` | Add the "approved design provided" instruction block (§4). No template/taxonomy change. |
| `commands/plan.md` | None (reference target only). |
| `context/acceptance-criteria-requirements.md`, `context/canonical-taxonomy.md` | None. |

## 6. Verification

This is an NFR/Infrastructure change (refactor of command/agent prose); verify structurally.

- **AC-VERIFY-1**: After delegation, `_brainstorm.md` contains **no** inline AC-prefix or
  Specification-sub-header rules — `grep` for `AC-ENTRY`/`AC-HAPPY`/`AC-VERIFY`/
  `Invocation Method`/`Verification Method` in `_brainstorm.md` returns only the
  Spec-Writer dispatch context, not authoring rules.
- **AC-VERIFY-2**: A brainstorm run on an **NFR/Infrastructure** idea produces a task file
  whose `## Specification` uses `AC-VERIFY`/`AC-INTEGRATION` and a complete
  `Verification Method` block, and passes the taxonomy linter (T-008 clean) with **no**
  interim guard present. *(This is the regression that motivated the spec.)*
- **AC-VERIFY-3**: A brainstorm run on an **End-User** idea still produces
  `AC-ENTRY`/`AC-HAPPY` and `Invocation Method`/`Success Criteria`, taxonomy-clean.
- **AC-VERIFY-4**: The Spec Writer Agent, given an approved design, produces a spec that
  matches the agreed Feature Type and approach (does not substitute a re-derived one) —
  checked on one End-User and one NFR sample.
- **AC-VERIFY-5**: `/sparkle:plan` is unchanged — a plan run with **no** approved-design block
  behaves exactly as before (spot-check one spec).

## 7. Rollout

1. Land in `feature/greg/brainstorm` before the PR (per owner request).
2. Keep the interim T-008 guard until the delegation edits land, then remove it in the
   same change so brainstorm never has both.
3. Changelog entry + version bump deferred to PR-time polish, consistent with the rest of
   this branch.