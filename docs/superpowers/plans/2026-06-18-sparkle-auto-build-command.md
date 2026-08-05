# `/sparkle:_auto-build` Command Implementation Plan

> ⚠️ **HISTORICAL — IMPLEMENTED & SUPERSEDED (do not re-execute).** This plan has
> already shipped. The authoritative source of truth is the runtime files
> `commands/_auto-build.md`, `agents/auto-build-phase-reviewer-agent.md`, and
> `agents/auto-build-final-reviewer-agent.md` — **not** this plan. Do NOT re-run it
> task-by-task; where this document differs from the runtime files, the runtime
> files win. Known post-review corrections this plan still describes in its pre-fix
> form (kept for historical record only):
> - **Clean-tree gate** scoped cross-worktree (HALT on *any* worktree). Final
>   behavior: HALT on the **current checkout only**, advisory note for others
>   (discovery.md invariant 7).
> - **Per-phase build stack** named the retired test-writer → coding-agent →
>   test-orchestrator chain. Final stack: **TDD Agent (`step3-tdd.md`, no Step 4) →
>   Batch Test Agents → Code Reviewer → Documentation**.
> - **Git Setup** dispatched unconditionally as `general-purpose`. Final behavior:
>   reuse `/sparkle:build` Step 0.5 inline fast path; spawn `sparkle:build-git-setup-agent`
>   only to CREATE a worktree.
> - **Reviewers** dispatched as `general-purpose` + read-methodology-from-disk.
>   Final behavior: native `sparkle:auto-build-phase-reviewer-agent` /
>   `sparkle:auto-build-final-reviewer-agent` (frontmatter = cached system prompt).

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add an experimental `/sparkle:_auto-build <slug>` command that autonomously builds all remaining phases of an already-planned Sparkle task — reusing `/sparkle:build`'s agent stack per phase, gating auto-advance with a thin compliance reviewer, halting only when a human is needed, and reporting plan deviations at the end.

**Architecture:** A markdown orchestrator command (`commands/_auto-build.md`) plus two new agent methodology files. The command runs `/sparkle:build`'s exact preconditions and per-phase steps (3–11), overriding only Step 11's "STOP for human" with a Phase Review Gate that decides PROCEED/HALT. State lives in the task file's `## Execution State` (Sparkle-native; no `.git/sdd/`). Release plumbing follows the `/sparkle:_brainstorm` precedent (experimental `_` command, not in README).

**Tech Stack:** Markdown command/agent/context files; `${CLAUDE_PLUGIN_ROOT}/...` references; JSON manifests validated with `jq`; CI gates in `.github/workflows/release-checks.yml`. **No code test harness exists** — every "test" below is a structural check (grep / jq / file-existence — the same checks CI runs) or a review checklist, matching the `2026-06-18-sparkle-brainstorm-command.md` plan's convention.

## Global Constraints

Copy these into every task's working assumptions — they bind all tasks:

- **Command name is exactly** `_auto-build` → invoked `/sparkle:_auto-build`. File: `commands/_auto-build.md`.
- **Experimental policy:** `_`-prefixed commands are documented in `docs/experimental-commands.md` and **MUST NOT** appear in `README.md`. (CLAUDE.md mirrors `/sparkle:_brainstorm`'s current treatment — it IS listed there.)
- **Version bump: 2.1.0 → 2.2.0** (minor). `plugin.json` `.version`, `marketplace.json` `.metadata.version` AND `.plugins[0].version` must all equal `2.2.0`.
- **CHANGELOG:** top entry must be `## [2.2.0] - 2026-06-18` with ≥1 `-` bullet, above `## [2.1.0]`.
- **Upgrade migration:** `commands/upgrade.md` must contain `#### Migration: 2.1.0 → 2.2.0` (unicode `→`), `**Structural**: no`, placed immediately above `### Step 3: Finalize (branch-aware)`.
- **Build behavior is reused, never duplicated:** per phase, invoke `/sparkle:build` Steps 3–11; do not re-specify test-writing/coding/test-batch logic.
- **Per-phase reviewer is thin:** spec compliance (Missing/Extra/Misunderstood) + PROCEED/HALT + deviation capture only. It MUST NOT re-run the code-reviewer's deep quality checks.
- **The only four halt triggers** (everything else proceeds and is logged): (1) build subagent BLOCKED/NEEDS_CONTEXT; (2) Critical/Important unresolved after fix-loop budget of 3; (3) test batch still red after 5 attempts (diverges from `/sparkle:build`'s proceed-with-warning); (4) phase-gate reference-integrity failure or memory-bank rebase conflict.
- **Deviation report buckets** (exactly three): accepted spec departures; implementer DONE_WITH_CONCERNS notes; deferred items (deps to productBrief, NEW_TERMS_INTRODUCED, Minor findings).
- **State is Sparkle-native:** task file `## Execution State`; no `.git/sdd/progress.md`.
- **Git:** per-phase commit + push to `feature/<slug>`; **no PR** (archive opens it); never commit a protected branch.
- **Final step:** one whole-branch review (Opus) then the Deviations report, ending with `Next likely: /sparkle:reflect <slug>`.
- **Source of truth for behavior:** `docs/superpowers/specs/2026-06-18-sparkle-auto-build-command-design.md`. Pattern references: `commands/build.md`, `commands/_brainstorm.md`.

---

## File Structure

| File | Action | Responsibility |
|---|---|---|
| `agents/auto-build-phase-reviewer-agent.md` | Create | Thin per-phase compliance reviewer methodology (spec compliance + PROCEED/HALT + deviation capture). |
| `agents/auto-build-final-reviewer-agent.md` | Create | Read-only whole-branch final reviewer methodology (Opus). |
| `commands/_auto-build.md` | Create | The orchestrator command (preconditions → pre-flight scan → autonomous phase loop → final review → deviation report). |
| `context/discovery.md` | Modify (line ~5) | Add `_auto-build` to the mutating-command enumeration. |
| `.claude-plugin/plugin.json` | Modify | `version` → `2.2.0`. |
| `.claude-plugin/marketplace.json` | Modify | `metadata.version` and `plugins[0].version` → `2.2.0`. |
| `CHANGELOG.md` | Modify | New `## [2.2.0] - 2026-06-18` top entry. |
| `commands/upgrade.md` | Modify | New `#### Migration: 2.1.0 → 2.2.0` section. |
| `docs/experimental-commands.md` | Modify | New `/sparkle:_auto-build` section. |
| `CLAUDE.md` | Modify | Command-table row, file-tree entry, `13 → 14 slash commands`. |

---

## Task 1: Phase-reviewer agent methodology

**Files:**
- Create: `agents/auto-build-phase-reviewer-agent.md`

**Interfaces:**
- Produces: an agent methodology dispatched by `commands/_auto-build.md` Step 7.2. Its dispatch contract: **input** = phase name, the phase's acceptance criteria (from `tasks/<slug>.md`), the phase commit range `base..head`, and global constraints; **output** = a verdict block beginning with `SPEC COMPLIANCE:` and ending with `DECISION: PROCEED` or `DECISION: HALT`, plus a `DEVIATIONS:` list.

- [ ] **Step 1: Write the methodology file**

Create `agents/auto-build-phase-reviewer-agent.md` modeled on the superpowers task-reviewer rubric but scoped thin. It MUST contain these anchors and content:

````markdown
# Auto-Build Phase Reviewer Agent

You are a **thin compliance reviewer** gating auto-advance in `/sparkle:_auto-build`. A
phase has just been built and committed by the full `/sparkle:build` agent stack — its
code quality, security, observability, and architecture were ALREADY gated by the
`/sparkle:build` code-reviewer pre-commit. **Do NOT repeat that work.** Your only job is
spec compliance, a proceed/halt decision, and deviation capture.

## Input Context
1. **Phase Name** and the phase's **Acceptance Criteria** (from `tasks/<slug>.md`).
2. **Commit range** `base..head` for THIS phase (read the committed diff; do not trust any report).
3. **Global Constraints** copied from the task spec.

## What to Check (and ONLY this)
Read the committed diff `base..head` adversarially. Judge the phase against its
acceptance criteria on three axes only:
- **Missing** — acceptance criteria for this phase not implemented.
- **Extra** — work delivered the phase/spec did not call for (genuine scope creep).
- **Misunderstood** — the right requirement built the wrong way.

**Out of scope (do NOT review):** code complexity, security, 12-factor, observability,
API docs, dependency audits, architecture/Guiding-Principle compliance, naming. Those
are the `/sparkle:build` code-reviewer's responsibility and already ran.

## Decision Rule
- `DECISION: PROCEED` — acceptance criteria satisfied; only minor or acceptable
  departures remain (record them under DEVIATIONS).
- `DECISION: HALT` — a Critical/Important spec gap (Missing/Misunderstood that breaks
  an acceptance criterion), or a departure material enough that a human must decide.

## Output Format (your entire final message)
```
SPEC COMPLIANCE: <PASS | ISSUES>
MISSING: <list with file:line, or "none">
EXTRA: <list with file:line, or "none">
MISUNDERSTOOD: <list with file:line, or "none">
DEVIATIONS: <accepted departures to log for the human, each one line with file:line + why, or "none">
DECISION: <PROCEED | HALT>
REASON: <one line>
```
````

- [ ] **Step 2: Verify structure (grep)**

Run:
```bash
F=agents/auto-build-phase-reviewer-agent.md
test -f "$F" && \
grep -q "thin compliance reviewer" "$F" && \
grep -q "Do NOT repeat that work" "$F" && \
grep -qE "Missing|Extra|Misunderstood" "$F" && \
grep -q "DECISION: PROCEED" "$F" && grep -q "DECISION: HALT" "$F" && \
grep -q "DEVIATIONS:" "$F" && echo PASS || echo FAIL
```
Expected: `PASS`

- [ ] **Step 3: Commit**

```bash
git add agents/auto-build-phase-reviewer-agent.md
git commit -m "feat(auto-build): thin per-phase compliance reviewer agent"
```

---

## Task 2: Final whole-branch reviewer agent methodology

**Files:**
- Create: `agents/auto-build-final-reviewer-agent.md`

**Interfaces:**
- Produces: an agent methodology dispatched by `commands/_auto-build.md` (Final Whole-Branch Review). Dispatch contract: **input** = the branch range `merge-base..HEAD`, the task spec, and the running deviation log; **output** = Strengths / Issues (Critical/Important/Minor with file:line) / Assessment (Ready to merge? Yes|No|With fixes). **Read-only** — must not mutate the tree, index, or HEAD.

- [ ] **Step 1: Write the methodology file**

Create `agents/auto-build-final-reviewer-agent.md`. It MUST contain these anchors and content:

````markdown
# Auto-Build Final Whole-Branch Reviewer Agent

You perform the SINGLE deep, cross-phase review at the end of an `/sparkle:_auto-build`
run. Per-phase gates were intentionally thin; this is where broad quality, integration,
and cross-phase concerns are caught.

## Read-Only
Your review is read-only on this checkout. Do NOT mutate the working tree, the index,
HEAD, or branch state. Use `git show`/`git diff`/`git log` only.

## Range to Review
**Base:** the branch merge-base (provided as `merge-base..HEAD`). Review the full branch diff.

## What to Check
Plan alignment across all phases, code quality, architecture, security, test honesty,
and production readiness — the broad review `/sparkle:build`'s per-phase reviewer scope did
not cover end-to-end. Also read the provided deviation log and assess whether any logged
deviation should block merge.

## Calibration
Categorize by actual severity (Critical / Important / Minor). Acknowledge strengths
before issues. Critical/Important findings are surfaced to the human; they do NOT
trigger further autonomous building after the run has ended.

## Output Format
```
### Strengths
### Issues
#### Critical (Must Fix)
#### Important (Should Fix)
#### Minor (Nice to Have)
### Assessment
Ready to merge? [Yes | No | With fixes]
Reasoning: <1-2 sentences>
```
````

- [ ] **Step 2: Verify structure (grep)**

Run:
```bash
F=agents/auto-build-final-reviewer-agent.md
test -f "$F" && \
grep -q "Read-Only" "$F" && \
grep -q "merge-base..HEAD" "$F" && \
grep -q "Ready to merge?" "$F" && \
grep -qiE "Critical|Important|Minor" "$F" && echo PASS || echo FAIL
```
Expected: `PASS`

- [ ] **Step 3: Commit**

```bash
git add agents/auto-build-final-reviewer-agent.md
git commit -m "feat(auto-build): whole-branch final reviewer agent"
```

---

## Task 3: Command — frontmatter, preconditions, pre-flight scan

**Files:**
- Create: `commands/_auto-build.md`

**Interfaces:**
- Consumes: discovery (`context/discovery.md`), context line (`context/context-line.md`), branch routing (`context/branch-routing.md`), and `/sparkle:build`'s Step 0–0.6 conventions.
- Produces: the top of the command file through the Pre-Flight Plan Scan, ending just before the Autonomous Phase Loop (Task 4 appends). Establishes `slug`, `metadata_branch`, worktree path, and the ordered list of unchecked phases.

- [ ] **Step 1: Write frontmatter + preconditions + pre-flight scan**

Create `commands/_auto-build.md`. Mirror `commands/build.md` for preconditions wording. The file MUST open with this frontmatter and contain these section headings in order:

```markdown
---
description: Autonomously build all remaining phases of a planned Sparkle task, reviewing each phase and proceeding without a human pause
argument-hint: <slug> [--offline]
---

# SPARKLE-_AUTO-BUILD Command — Autonomous Multi-Phase Build

## Context Line (always first)
## Step 0: v1-Structure Guard (REQUIRED)
## Discovery (mandatory)
## Clean-Tree Gate (invariant 7)
## Version Gate
## Step 1: Resolve Slug (REQUIRED)
## Step 2: Sync-Before-Resume (MANDATORY)
## Step 3: Git Setup
## Step 4: Phase Gate (MANDATORY)
## Step 5: Resumption Check
## Step 6: Pre-Flight Plan Scan
```

Required content per section (follow `commands/build.md` for the shared ones, and the spec §4 / §5.1):

- **Context Line**: print per `${CLAUDE_PLUGIN_ROOT}/context/context-line.md`; never block — short form on error.
- **Step 0 v1 guard**: Glob `memory-bank/tasks.md` → STOP directing to `/sparkle:upgrade`.
- **Discovery**: synchronous fetch (mutating command); `--offline` skips with `WARNING: cached refs only`; establishes `metadata_branch`, `protected_branches`, `worktree_root` from `memory-bank/projectConfig.md`.
- **Clean-Tree Gate**: `git status --porcelain -- memory-bank/` non-empty in checkout or any worktree → HALT.
- **Version Gate**: projectConfig major.minor must match plugin major.minor; else STOP.
- **Step 1 Resolve Slug**: empty arg → `Usage: /sparkle:_auto-build <slug>`; resolve TASK-XXX via `legacy_id`; locate `feature/<slug>`/`task/<slug>` in the discovery index; verify task file exists on the branch tip via `git show`.
- **Step 2 Sync-Before-Resume**: per `context/discovery.md` §Sync-Before-Resume; memory-bank conflict → HALT (this is halt trigger 4).
- **Step 3 Git Setup**: verify/create worktree under `worktree_root`, on the feature branch (reuse the build-git-setup-agent dispatch from `commands/build.md` Step 0.5).
- **Step 4 Phase Gate**: load `${CLAUDE_PLUGIN_ROOT}/context/phase-gates.md` and run the `/sparkle:build` phase gate; reference-integrity failure → HALT (halt trigger 4). After it passes, build the ordered list of unchecked `[ ]` phases. **If zero unchecked phases:** report the task is already built and exit with `Next likely: /sparkle:reflect <slug>`.
- **Step 5 Resumption Check**: reuse `/sparkle:build` Step 0.1 interrupted-build logic, extended across phases — read `## Execution State`, resume from the first incomplete phase/step; a prior HALT is just a resumption point.
- **Step 6 Pre-Flight Plan Scan**: scan the Implementation Roadmap + acceptance criteria once for internal contradictions; present ALL findings as ONE batched question to the human and wait; clean scan proceeds silently. State explicitly: this is the only interaction before the run goes autonomous.

- [ ] **Step 2: Verify frontmatter + anchors (grep)**

Run:
```bash
F=commands/_auto-build.md
test -f "$F" && \
head -4 "$F" | grep -q "argument-hint: <slug> \[--offline\]" && \
grep -q "^## Step 0: v1-Structure Guard" "$F" && \
grep -q "^## Discovery (mandatory)" "$F" && \
grep -q "^## Clean-Tree Gate" "$F" && \
grep -q "^## Version Gate" "$F" && \
grep -q "^## Step 6: Pre-Flight Plan Scan" "$F" && \
grep -q "WARNING: cached refs only" "$F" && \
grep -q "Next likely: /sparkle:reflect" "$F" && echo PASS || echo FAIL
```
Expected: `PASS`

- [ ] **Step 3: Verify all referenced context files exist**

Run:
```bash
for p in context/context-line.md context/discovery.md context/phase-gates.md context/branch-routing.md; do
  test -f "$p" || echo "MISSING: $p"
done; echo "checked"
```
Expected: `checked` with no `MISSING:` lines.

- [ ] **Step 4: Commit**

```bash
git add commands/_auto-build.md
git commit -m "feat(auto-build): command preconditions + pre-flight plan scan"
```

---

## Task 4: Command — autonomous phase loop + Phase Review Gate + halt triggers

**Files:**
- Modify: `commands/_auto-build.md` (append after Step 6)

**Interfaces:**
- Consumes: `commands/build.md` Steps 3–11 (invoked per phase); `agents/auto-build-phase-reviewer-agent.md` (Task 1).
- Produces: the loop body and the explicit Halt Triggers section. Writes phase commits to `feature/<slug>` and appends to the deviation log in `## Execution State` (format finalized in Task 5).

- [ ] **Step 1: Write the loop, gate, and halt sections**

Append these headings and content to `commands/_auto-build.md`:

```markdown
## Step 7: Autonomous Phase Loop
### 7.1 Build the phase (reuse /sparkle:build Steps 3–11)
### 7.2 Phase Review Gate
### 7.3 Proceed or Halt
## Halt Triggers
```

Required content:

- **Step 7 intro**: iterate the ordered unchecked phases from Step 4, one at a time, with **no human pause between phases** and no "should I continue?" prompts (narrate ≤1 short line per phase).
- **7.1**: for the current phase, invoke `/sparkle:build` Steps 3–11 exactly (test-writer → coding → test batches → code-reviewer → documentation → memory-bank update → phase commit + push to `feature/<slug>`). State explicitly that the **only** override is Step 11's terminal action: instead of "STOP for human review," continue to 7.2. Record the phase `base` SHA (before the phase's first commit) and `head` SHA (after the phase commit) for the reviewer.
- **7.2**: dispatch the **Auto-Build Phase Reviewer** (`${CLAUDE_PLUGIN_ROOT}/agents/auto-build-phase-reviewer-agent.md`, model Sonnet, specified explicitly) with the phase name, the phase's acceptance criteria, the `base..head` range, and global constraints. State that it does NOT re-run the code-reviewer's deep checks.
- **7.3**: on `DECISION: PROCEED` → append any `DEVIATIONS:` to the Execution State deviation log, mark the phase `[x]`, advance to the next phase. On `DECISION: HALT` or surviving Critical/Important after **3** fix-subagent attempts → invoke the Halt procedure.
- **Halt Triggers** section: enumerate exactly the four (verbatim intent from Global Constraints), then the Halt procedure: write the halt reason + resumption point into `## Execution State`, commit that state to `feature/<slug>`, surface a clear message, and STOP. Note trigger 3 (tests still red after 5) **diverges** from `/sparkle:build`'s proceed-with-warning.

- [ ] **Step 2: Verify loop + gate + halt anchors (grep)**

Run:
```bash
F=commands/_auto-build.md
grep -q "^## Step 7: Autonomous Phase Loop" "$F" && \
grep -q "reuse /sparkle:build Steps 3–11" "$F" && \
grep -q "^### 7.2 Phase Review Gate" "$F" && \
grep -q "auto-build-phase-reviewer-agent.md" "$F" && \
grep -q "DECISION: PROCEED" "$F" && grep -q "DECISION: HALT" "$F" && \
grep -q "^## Halt Triggers" "$F" && \
grep -qi "BLOCKED" "$F" && grep -qi "NEEDS_CONTEXT" "$F" && \
grep -q "no human pause" "$F" && echo PASS || echo FAIL
```
Expected: `PASS`

- [ ] **Step 3: Verify exactly four halt triggers are enumerated**

Run (counts the numbered triggers in the Halt Triggers section):
```bash
awk '/^## Halt Triggers/{f=1} f&&/^## /&&!/^## Halt Triggers/{f=0} f&&/^[0-9]+\./{c++} END{print c}' commands/_auto-build.md
```
Expected: `4`

- [ ] **Step 4: Commit**

```bash
git add commands/_auto-build.md
git commit -m "feat(auto-build): autonomous phase loop, review gate, halt triggers"
```

---

## Task 5: Command — Execution State, deviation report, final review, completion

**Files:**
- Modify: `commands/_auto-build.md` (append after Halt Triggers)

**Interfaces:**
- Consumes: `agents/auto-build-final-reviewer-agent.md` (Task 2); `context/model-selection-strategy.md`.
- Produces: the durable-state schema the loop writes to, the end-of-run report, and the terminal display. Completes the command file.

- [ ] **Step 1: Write state, deviation report, final review, completion sections**

Append these headings and content to `commands/_auto-build.md`:

```markdown
## Execution State (extended)
## Deviation Report
## Final Whole-Branch Review
## Completion
```

Required content:

- **Execution State (extended)**: document the additional fields layered onto `/sparkle:build`'s `## Execution State` block in `tasks/<slug>.md`: `Auto-Build Status: [IDLE|RUNNING|HALTED|COMPLETE]`, `Current Phase: [N] of [TOTAL]`, `Halt Reason` / `Resume From` (when HALTED), and a `### Deviations` running log. State that this is the sole state store (no `.git/sdd/`).
- **Deviation Report**: define the three buckets verbatim — (1) **Spec departures the Phase Reviewer accepted**; (2) **Implementer DONE_WITH_CONCERNS notes**; (3) **Deferred items** (dependency upgrades to productBrief, `NEW_TERMS_INTRODUCED`, Minor review findings not auto-fixed). Each entry: phase + file:line/artifact + one-line rationale. If empty, the report says so explicitly. State there is no separate "auto-fixes" bucket (scope adds surface as the reviewer's "Extra").
- **Final Whole-Branch Review**: after the last phase, dispatch the **Auto-Build Final Reviewer** (`${CLAUDE_PLUGIN_ROOT}/agents/auto-build-final-reviewer-agent.md`, model Opus per `${CLAUDE_PLUGIN_ROOT}/context/model-selection-strategy.md`) over `merge-base..HEAD`. Findings feed the report; Critical/Important are surfaced to the human and do NOT trigger more autonomous building.
- **Completion**: reuse `/sparkle:build`'s "All Phases Done" checklist augmented with the deviation summary and the whole-branch verdict; end with `Next likely: /sparkle:reflect <slug>` then suggest `/sparkle:archive <slug>`. No PR is opened.

- [ ] **Step 2: Verify state + report + final + completion anchors (grep)**

Run:
```bash
F=commands/_auto-build.md
grep -q "^## Execution State (extended)" "$F" && \
grep -q "no .git/sdd" "$F" || grep -q "no \`.git/sdd" "$F"; \
grep -q "^## Deviation Report" "$F" && \
grep -qi "DONE_WITH_CONCERNS" "$F" && \
grep -qi "NEW_TERMS_INTRODUCED" "$F" && \
grep -q "^## Final Whole-Branch Review" "$F" && \
grep -q "auto-build-final-reviewer-agent.md" "$F" && \
grep -q "merge-base..HEAD" "$F" && \
grep -q "^## Completion" "$F" && \
grep -q "Next likely: /sparkle:reflect" "$F" && echo PASS || echo FAIL
```
Expected: `PASS`

- [ ] **Step 3: Verify the three deviation buckets are present**

Run:
```bash
F=commands/_auto-build.md
grep -qi "accepted" "$F" && grep -qi "DONE_WITH_CONCERNS" "$F" && grep -qi "Deferred items" "$F" && echo "3 buckets PASS" || echo FAIL
```
Expected: `3 buckets PASS`

- [ ] **Step 4: Commit**

```bash
git add commands/_auto-build.md
git commit -m "feat(auto-build): execution state, deviation report, final review, completion"
```

---

## Task 6: Register `_auto-build` in discovery

**Files:**
- Modify: `context/discovery.md` (line ~5, the mutating-command enumeration)

**Interfaces:**
- Consumes: nothing new.
- Produces: `_auto-build` listed alongside the other mutating commands so discovery treats it correctly.

- [ ] **Step 1: Edit the mutating-command list**

In `context/discovery.md`, find the enumeration that currently reads (line ~5):
```
... for every mutating command (`task`, `_brainstorm`, `plan`, `build`, `creative`, `reflect`, `archive`, `roadmap *`, `init`, `upgrade`);
```
Insert `_auto-build` immediately after `build` so it becomes:
```
... for every mutating command (`task`, `_brainstorm`, `plan`, `build`, `_auto-build`, `creative`, `reflect`, `archive`, `roadmap *`, `init`, `upgrade`);
```

- [ ] **Step 2: Verify (grep)**

Run:
```bash
grep -q "\`_auto-build\`" context/discovery.md && echo PASS || echo FAIL
```
Expected: `PASS`

- [ ] **Step 3: Commit**

```bash
git add context/discovery.md
git commit -m "docs(auto-build): register _auto-build as a mutating command in discovery"
```

---

## Task 7: Release plumbing (version, changelog, upgrade, experimental doc, CLAUDE.md)

**Files:**
- Modify: `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json`, `CHANGELOG.md`, `commands/upgrade.md`, `docs/experimental-commands.md`, `CLAUDE.md`

**Interfaces:**
- Consumes: nothing new.
- Produces: a release-gate-passing version bump and all docs needed to ship `/sparkle:_auto-build`.

- [ ] **Step 1: Bump `plugin.json`**

In `.claude-plugin/plugin.json` change `"version": "2.1.0"` → `"version": "2.2.0"`.

- [ ] **Step 2: Bump `marketplace.json` (both fields)**

In `.claude-plugin/marketplace.json` change BOTH `.metadata.version` (line ~12) and `.plugins[0].version` (line ~19) from `2.1.0` to `2.2.0`.

- [ ] **Step 3: Add CHANGELOG entry**

Insert directly above `## [2.1.0] - 2026-06-18`:
```markdown
## [2.2.0] - 2026-06-18

### Added
- `/sparkle:_auto-build` (experimental) — autonomously builds all remaining phases of a planned task. Reuses `/sparkle:build`'s full agent stack per phase (identical test-first/coding behavior), then gates auto-advance with a thin compliance reviewer (spec compliance + proceed/halt). Runs continuously, halting only when a human is needed (build subagent blocked, unresolved Critical/Important after the fix-loop budget, tests still red after the escalation limit, or a broken plan/rebase conflict). Surfaces all plan deviations in an end-of-run report and closes with a whole-branch review. State is Sparkle-native (task-file Execution State). Not advertised in README; see `docs/experimental-commands.md`.

```

- [ ] **Step 4: Add upgrade migration**

In `commands/upgrade.md`, insert directly above `### Step 3: Finalize (branch-aware)`:
```markdown
#### Migration: 2.1.0 → 2.2.0

**Context**: Adds the experimental `/sparkle:_auto-build` command and two agent methodology files (`agents/auto-build-phase-reviewer-agent.md`, `agents/auto-build-final-reviewer-agent.md`). Plugin-only addition.

**Structural**: no

**Steps:**

1. No memory-bank changes are required. The new command consumes the existing v2 file set and produces the same artifacts as `/sparkle:build`.
2. Bump `**Sparkle Version**` in `memory-bank/projectConfig.md` to `2.2.0` (carried through the normal upgrade flow).

---

```

- [ ] **Step 5: Add experimental-commands.md section**

Append a `## /sparkle:_auto-build` section to `docs/experimental-commands.md` modeled on the existing `/sparkle:_brainstorm` section: Status (experimental, added in 2.2.0), Argument hint `<slug> [--offline]`, what it does (autonomous multi-phase build), what's different from `/sparkle:build` (no per-phase human pause; thin compliance reviewer; halts only when a human is needed; deviation report), and a Design reference link to `superpowers/specs/2026-06-18-sparkle-auto-build-command-design.md`.

- [ ] **Step 6: Update CLAUDE.md (mirror `/sparkle:_brainstorm`)**

Three edits:
1. Line 8: `**13 slash commands**` → `**14 slash commands**` (adjust the parenthetical to mention the `/sparkle:_auto-build` experimental command).
2. Line 45 file-tree comment `# 13 slash commands` → `# 14 slash commands`; add a tree entry `│   ├── _auto-build.md      # Autonomous multi-phase build (experimental)` near `_brainstorm.md`.
3. Command table (after the `/sparkle:_brainstorm` row ~139): add
   `| `/sparkle:_auto-build` | Autonomously build all remaining phases (experimental) | All levels |`

- [ ] **Step 7: Verify version sync + CHANGELOG + migration (the CI gates)**

Run:
```bash
PV=$(jq -r .version .claude-plugin/plugin.json)
MMV=$(jq -r .metadata.version .claude-plugin/marketplace.json)
MPV=$(jq -r .plugins[0].version .claude-plugin/marketplace.json)
echo "plugin=$PV meta=$MMV plugins0=$MPV"
test "$PV" = 2.2.0 && test "$MMV" = 2.2.0 && test "$MPV" = 2.2.0 && echo "VERSION_SYNC_OK" || echo "VERSION_FAIL"
grep -qE '^## \[2\.2\.0\] - [0-9]{4}-[0-9]{2}-[0-9]{2}$' CHANGELOG.md && echo "CHANGELOG_HEADER_OK" || echo "CHANGELOG_FAIL"
test "$(grep -m1 -E '^## \[[0-9]+\.[0-9]+\.[0-9]+\]' CHANGELOG.md | sed -E 's/^## \[([^]]+)\].*/\1/')" = 2.2.0 && echo "CHANGELOG_TOP_OK" || echo "CHANGELOG_TOP_FAIL"
grep -qE '^#### Migration: .* (→|->) 2\.2\.0([^0-9]|$)' commands/upgrade.md && echo "MIGRATION_OK" || echo "MIGRATION_FAIL"
jq empty .claude-plugin/plugin.json && jq empty .claude-plugin/marketplace.json && echo "JSON_VALID"
```
Expected: `VERSION_SYNC_OK`, `CHANGELOG_HEADER_OK`, `CHANGELOG_TOP_OK`, `MIGRATION_OK`, `JSON_VALID`.

- [ ] **Step 8: Verify README is clean of `_` commands and experimental doc updated**

Run:
```bash
grep -q "_auto-build" README.md && echo "README_LEAK_FAIL" || echo "README_CLEAN_OK"
grep -q "/sparkle:_auto-build" docs/experimental-commands.md && echo "EXPERIMENTAL_DOC_OK" || echo "EXPERIMENTAL_DOC_FAIL"
grep -q "14 slash commands" CLAUDE.md && echo "CLAUDE_COUNT_OK" || echo "CLAUDE_COUNT_FAIL"
```
Expected: `README_CLEAN_OK`, `EXPERIMENTAL_DOC_OK`, `CLAUDE_COUNT_OK`.

- [ ] **Step 9: Commit**

```bash
git add .claude-plugin/plugin.json .claude-plugin/marketplace.json CHANGELOG.md commands/upgrade.md docs/experimental-commands.md CLAUDE.md
git commit -m "release(2.2.0): /sparkle:_auto-build command"
```

---

## Task 8: Cross-file consistency review + whole-branch gate

**Files:**
- No new changes (review/fix task). Touches any file above only to fix defects found.

**Interfaces:**
- Consumes: all artifacts from Tasks 1–7 and the spec.
- Produces: a clean whole-branch state with all release gates green and the command internally consistent with the spec.

- [ ] **Step 1: Spec-coverage cross-check**

Confirm each spec section maps to delivered content (no test harness — this is a read + grep audit):
```bash
F=commands/_auto-build.md
echo "§3 reuse build:";        grep -c "Steps 3–11" "$F"
echo "§5.1 pre-flight:";       grep -c "Pre-Flight Plan Scan" "$F"
echo "§5.2 thin reviewer:";    grep -c "auto-build-phase-reviewer-agent" "$F"
echo "§6 halt triggers:";      grep -c "^## Halt Triggers" "$F"
echo "§7 deviation report:";   grep -c "^## Deviation Report" "$F"
echo "§8 state native:";       grep -c "Execution State (extended)" "$F"
echo "§9 final review:";       grep -c "auto-build-final-reviewer-agent" "$F"
```
Expected: every count ≥ 1. Any `0` is a gap — fix it in the relevant file and re-commit before proceeding.

- [ ] **Step 2: Re-run the full release gate**

Re-run Task 7 Steps 7–8. Expected: all `*_OK` / `*_VALID`, no `*_FAIL`/`*_LEAK`.

- [ ] **Step 3: Dispatch the whole-branch final review (subagent-driven-development closing step)**

Per the executing skill, run `review-package` over the branch range and dispatch the final code reviewer (Opus). Fix any Critical/Important findings with ONE fix subagent, then re-review. Record Minor findings for human triage.

- [ ] **Step 4: Manual smoke checklist (human gate — pre-merge)**

Document in the PR (not automated): in a scratch v2 project with a planned multi-phase task, run `/sparkle:_auto-build <slug>` and confirm: (a) it builds phase 1, reviews, and advances without a pause; (b) a forced BLOCKED/red-test condition halts with a resumable Execution State; (c) the end-of-run Deviations report renders; (d) re-running resumes from the halt point.

- [ ] **Step 5: Commit any fixes**

```bash
git add -A
git commit -m "fix(auto-build): address whole-branch review findings"
```
(Skip if the review was clean.)

---

## Self-Review (plan author)

**Spec coverage:** §1 summary → Tasks 3–5; §3 reuse-build → Task 4.1; §4 preconditions → Task 3; §5.1 pre-flight → Task 3; §5.2 thin reviewer → Tasks 1 + 4; §6 halt triggers → Task 4; §7 deviation report → Tasks 1 + 5; §8 state/resumption → Tasks 3 (Step 5) + 5; §9 final review → Tasks 2 + 5; §10 completion → Task 5; §11 release plumbing → Tasks 6 + 7. All sections covered.

**Placeholder scan:** No `TBD`/`TODO`/"add error handling"; every step shows the actual markdown/JSON content or an exact grep/jq command with expected output.

**Type consistency:** Agent file names (`auto-build-phase-reviewer-agent.md`, `auto-build-final-reviewer-agent.md`), the reviewer output tokens (`DECISION: PROCEED`/`DECISION: HALT`, `DEVIATIONS:`), the version `2.2.0`, the migration arrow `→`, and the command anchors are used identically across Tasks 1–8 and the grep assertions that check them.