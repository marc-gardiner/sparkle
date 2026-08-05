# `/sparkle:_auto-build` — Autonomous Multi-Phase Build (Design)

> ⚠️ **HISTORICAL DESIGN SNAPSHOT — SUPERSEDED BY THE SHIPPED IMPLEMENTATION.**
> Source of truth is the runtime files (`commands/_auto-build.md`,
> `agents/auto-build-phase-reviewer-agent.md`,
> `agents/auto-build-final-reviewer-agent.md`), not this design doc. Where they
> differ, the runtime files win. Notably, this doc still describes the pre-fix
> per-phase stack as **test-writer → coding agent → batched runner** (the final
> stack is **TDD Agent → Batch Test Agents → Code Reviewer → Documentation**) and a
> clean-tree gate that HALTs on *any* worktree (final: **current checkout only**,
> advisory for others — discovery.md invariant 7).

**Status:** approved design — IMPLEMENTED (see banner above)
**Date:** 2026-06-18
**Command:** `/sparkle:_auto-build <slug> [--offline]` (experimental)

## 1. Summary

`/sparkle:_auto-build` is an **autonomous, multi-phase alternative to `/sparkle:build`**. Where
`/sparkle:build` implements exactly **one** unchecked phase of a task and then stops for a
human, `/sparkle:_auto-build` drives **all remaining** unchecked phases to completion in a
single continuous run — reviewing each phase and proceeding on its own, the way
superpowers' subagent-driven-development executes a plan task-by-task without
pausing.

It is **not** a planner. It consumes an already-planned Sparkle task (a `tasks/<slug>.md`
with a populated Implementation Roadmap, produced by `/sparkle:plan`, `/sparkle:task`, or
`/sparkle:_brainstorm`) and builds it.

Two non-negotiable behaviors, from the request:

1. **No per-phase human pause.** A review agent reviews each phase and the run
   proceeds automatically. The run stops *only* when it hits a situation that
   genuinely needs a human to resolve.
2. **Deviations are surfaced for review.** Anything the build did that departs from
   the plan is collected during the run and presented to the human in a
   "Deviations to Review" report when the build completes.

## 2. Goals / Non-Goals

**Goals**
- Reproduce superpowers' continuous, subagent-driven execution loop over Sparkle phases.
- Keep building behavior **identical** to `/sparkle:build` — same test-first discipline,
  same agents, same quality bar — so output is consistent across the two commands.
- Halt cleanly and resumably when (and only when) a human is needed.
- Capture and report every plan deviation at the end.

**Non-Goals**
- No planning, roadmap creation, or creative exploration (those are upstream commands).
- No new test-writing or coding behavior — those agents are reused verbatim.
- No re-implementation of `/sparkle:build`'s per-phase steps — this command **invokes
  them** so there is a single source of truth for how a phase is built.
- No mid-run conversational check-ins ("should I continue?").

## 3. Building behavior: reuse `/sparkle:build` wholesale

The unit of work is the **Sparkle phase** (one unchecked `[ ]` entry in the task's
Implementation Roadmap). For each phase, `/sparkle:_auto-build` runs the **exact same agent
stack as `/sparkle:build` Steps 3–11**, each agent dispatched as its own subagent with its
own context:

test-writer → coding agent → batched test runner/fixer → code-reviewer →
documentation → memory-bank update → phase commit + push.

This is achieved by **invoking `/sparkle:build`'s own per-phase steps (0.6–11) for the
current phase**, not by duplicating them. Consequence: test-writing and coding behavior,
the glossary/naming loader, the security/observability/12-factor checks, model
selection, and the per-phase commit format are all inherited unchanged. The only
behavior `/sparkle:_auto-build` overrides is `/sparkle:build`'s Step 11 terminal action: instead
of "STOP for human review," it runs the Phase Review Gate (§5) and, on approval,
continues to the next phase.

## 4. Preconditions (identical to `/sparkle:build`)

Run, in order, before any phase work:

1. **Context line** (`context/context-line.md`).
2. **v1-structure guard** — `memory-bank/tasks.md` present → STOP, direct to `/sparkle:upgrade`.
3. **Discovery** (`context/discovery.md`) — synchronous fetch (mutating command).
   `--offline` skips the fetch with the `WARNING: cached refs only` banner.
4. **Clean-tree gate** (invariant 7) — uncommitted `memory-bank/` changes in the
   checkout or any worktree → HALT.
5. **Version gate** — projectConfig major.minor must match the plugin's.
6. **Slug resolution** — resolve `$ARGUMENTS` to a slug (TASK-XXX via `legacy_id`);
   locate `feature/<slug>` (or `task/<slug>`) in the discovery index; verify the task
   file exists on the branch tip.
7. **Sync-before-resume** — auto-rebase the feature branch onto `origin/<metadata_branch>`
   if behind and conflict-free; HALT on memory-bank conflict (a §6 halt trigger).
8. **Git setup** — verify/create the worktree under `worktree_root`, on the feature branch.
9. **Phase gate** (`/sparkle:build` Step 0.6) — populated Implementation Roadmap; required
   creative phases complete for L3-4; reference integrity.

If there are **no** unchecked phases, the command reports the task is already built and
exits (suggesting `/sparkle:reflect`).

## 5. The autonomous loop

```
Pre-flight plan scan  ──(contradictions?)──► one batched question to human
        │ clean
        ▼
  ┌──► next unchecked phase ?  ──no──► Final whole-branch review ──► Deviation report ──► done
  │           │ yes
  │           ▼
  │    Build phase  =  /sparkle:build Steps 3–11 (minus the human STOP)
  │           │   (commit + push to feature/<slug>)
  │           ▼
  │    Phase Review Gate  (thin compliance reviewer subagent)
  │           │
  │           ├─ Approved ─────────────────────────► (loop)
  │           ├─ Critical/Important ─► fix subagent ─► re-review (budget 3) ─► exhausted ─► HALT
  │           └─ blocking precondition / BLOCKED agent / red tests ─────────► HALT
  └────────────────────────────────────────────────────────────────────────────────────
```

### 5.1 Pre-flight plan scan (the one up-front interaction)

Before the first phase, scan the Implementation Roadmap and acceptance criteria once
for internal contradictions (mutually exclusive requirements, a phase that contradicts
the Specification, anything the plan mandates that the review rubric would call a
defect). Present **everything found as a single batched question** to the human — each
finding beside the plan text — and wait. A clean scan proceeds silently. This mirrors
superpowers SDD's pre-flight review and is the only interaction before the run goes
autonomous.

### 5.2 Phase Review Gate (thin compliance reviewer)

After a phase's stack commits, dispatch a **lean, higher-level compliance reviewer**
subagent. It deliberately does **not** repeat the code-reviewer's deep quality work
(security, observability, complexity, architecture — all already gated pre-commit in
Step 8). Its sole responsibilities:

1. **Spec compliance** against the phase's acceptance criteria, reading the committed
   diff (`base..head` for this phase) adversarially ("don't trust the report"):
   - **Missing** — acceptance criteria for this phase not implemented.
   - **Extra** — work delivered that the phase/spec did not call for.
   - **Misunderstood** — the right requirement built the wrong way.
2. **Proceed / halt decision** — emit one of: `PROCEED` (spec satisfied; minor or
   accepted departures only) or `HALT` (a departure material enough to need a human, or
   Critical/Important spec gap the fix loop can't close).
3. **Deviation capture** — every accepted departure is written to the deviation log
   (§7) with file:line and the reviewer's reasoning.

Model: Sonnet (scaled to diff size), specified explicitly. Findings within the
reviewer's remit that are fixable go to a **fix subagent**, then a re-review, looping up
to a **budget of 3** attempts before escalating to a halt.

### 5.3 Continuous execution

Between phases there are no "should I continue?" prompts and no progress-summary
interruptions. The controller narrates at most one short line per phase; the task file's
Execution State and `git log` on the feature branch are the durable record.

## 6. Halt triggers (the only reasons to stop for a human)

The run halts and waits for a human **only** on:

1. **A build subagent reports BLOCKED or NEEDS_CONTEXT** (architectural ambiguity,
   missing context, in over its head).
2. **Unresolvable Critical/Important after the fix-loop budget** — the Phase Review
   Gate's findings (or `/sparkle:build`'s own code-review escalation) survive 3 fix attempts.
3. **Tests still red after the escalation limit** — a test batch still failing after
   `/sparkle:build`'s existing limit (5 attempts). Note this **diverges** from `/sparkle:build`,
   which proceeds-with-warning; `/sparkle:_auto-build` treats persistent red as a halt.
4. **Broken plan / rebase conflict** — phase-gate reference-integrity failure (missing
   creative doc, malformed roadmap) or a memory-bank rebase conflict during
   sync-before-resume.

On any halt: write the halt reason and the resumption point into the task file's
Execution State, commit that state to the feature branch, surface a clear message to the
human, and stop. Everything **not** in this list is handled automatically and, where it
represents a plan departure, recorded for the §7 report.

## 7. Deviation report

A **Deviations** subsection accumulates in the task file's Execution State throughout the
run and prints as a **"Deviations to Review"** report at completion. It captures (per the
approved scope):

1. **Spec departures the Phase Reviewer accepted** — Missing/Extra/Misunderstood items
   the reviewer judged acceptable and let the run continue past (genuine scope adds
   surface here as "Extra"; there is no separate auto-fix bucket).
2. **Implementer DONE_WITH_CONCERNS notes** — phases a build subagent completed but
   flagged doubts about (correctness, scope, files growing too large).
3. **Deferred items** — dependency upgrades deferred to productBrief (DEDICATED-TASK),
   `NEW_TERMS_INTRODUCED` glossary terms awaiting ratification, and Minor review findings
   not auto-fixed.

Each entry carries the phase, a file:line or artifact reference, and a one-line
rationale. If the run completes with an empty deviation log, the report says so
explicitly.

## 8. State, resumption, and git

- **Sparkle-native state.** No `.git/sdd/progress.md`. The task file's `## Execution State`
  is extended to track: current phase index, current step within the phase, the running
  deviation log, and resumption notes. This is consistent with v2's "task file +
  `git log`, no mutable registry" principle.
- **Resumption.** Reuses `/sparkle:build`'s interrupted-build logic (Step 0.1), extended
  across phases: on re-run, read Execution State, identify the last completed phase/step,
  and resume from the first incomplete one. A prior halt is just a resumption point.
- **Git.** Each phase commits and pushes to `feature/<slug>` exactly as `/sparkle:build`
  Step 11 (no phase branches, never a protected branch). **No PR is opened** — the work
  rides the feature branch; `/sparkle:archive` opens the PR later.

## 9. Final whole-branch review

After the last phase, run **one broad whole-branch review** (superpowers SDD's closing
step) over the full branch diff (`merge-base..HEAD`), dispatched on the most capable
model (Opus, per `context/model-selection-strategy.md`). This is the single deep,
cross-phase review; per-phase gates were intentionally thin. Its findings feed the
deviation/issues report. Critical/Important findings here are surfaced to the human (they
do not silently trigger more autonomous building after the run has logically ended).

## 10. Completion

On success the command ends with the Deviations report and the breadcrumb
`Next likely: /sparkle:reflect <slug>`, then `/sparkle:archive <slug>`. The completion display
reuses `/sparkle:build`'s "All Phases Done" checklist, augmented with the deviation summary
and the whole-branch review verdict.

## 11. Experimental status & release plumbing

- **Naming.** `_`-prefixed → experimental. Documented in `docs/experimental-commands.md`,
  **not** advertised in `README.md` (same policy as `/sparkle:_brainstorm`).
- **Auto-registration.** Picked up via `commands/` — no `plugin.json` change beyond the
  version bump.
- **Versioning.** 2.1.0 → **2.2.0** (minor). Bump `plugin.json` and both version fields
  in `marketplace.json`; add a `## [2.2.0] - 2026-06-18` CHANGELOG top entry with an
  `### Added` bullet; add an `upgrade.md` migration section `#### Migration: 2.1.0 → 2.2.0`
  (Structural: no) ending at the new version.
- **Discovery.** Add `_auto-build` to the mutating-command enumeration in
  `context/discovery.md`.
- **CLAUDE.md.** Internal guidance (not public). Decision deferred to the user during the
  README/CLAUDE.md consistency discussion; default is to mirror `/sparkle:_brainstorm`'s
  current treatment.

## 12. Open decisions resolved during brainstorming

| Decision | Resolution |
|---|---|
| Per-phase build engine | **Reuse `/sparkle:build`'s full agent stack** (consistent behavior); invoke its steps rather than duplicate. |
| Per-phase reviewer vs Sparkle code-reviewer | **Thin compliance reviewer only** (spec compliance + proceed/halt + deviation capture); no quality re-review. |
| Halt triggers | All four candidates selected (§6). |
| Deviation report scope | Accepted spec departures + DONE_WITH_CONCERNS + deferred items (§7); no separate auto-fix bucket. |
| State store | Sparkle-native task-file Execution State; no `.git/sdd/`. |
| Final review | One whole-branch review (Opus) at the end. |
| Tests-still-red behavior | Halt (diverges from `/sparkle:build`'s proceed-with-warning). |