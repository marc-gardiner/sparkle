# Phase Gates & Reference Integrity

## Overview

Phase gates are **hard blocks** that prevent a command from proceeding without prerequisites. Reference integrity checks are **fail-fast** validations that stop when a broken reference is encountered during normal operation.

**Two sections live in their own files** (ROADMAP.md Phase 11 — they were the largest, and each is reached by only one part of the command surface):

- **`/sparkle:verify e2e` gate** → `${CLAUDE_PLUGIN_ROOT}/context/phase-gates/e2e-gate.md`
- **Reference Integrity Checks (Fail-Fast)** → `${CLAUDE_PLUGIN_ROOT}/context/phase-gates/reference-integrity.md`

**Exempt invocation**: bare `/sparkle:ignite` — it bootstraps state and is exempt from all checks. Its `e2e` and `ux` subcommands are not exempt; each has its own section below.

## How to Use This File

Each command loads this file at its Phase Gate step and executes ONLY the section relevant to that **invocation** — a subcommand has its own section, so classify the subcommand before picking one. Checks on Sparkle state read from branch tips via `git show <branch>:.sparkle/...` (invariant 6 — never from a local working-tree copy); use **Glob** and **Read** only for files outside that source of truth (plugin context files, working-tree artifacts).

`<branch>` below means the task's routed branch from discovery: `feature/<slug>` (route `full`) or `task/<slug>` (route `fast`). `<metadata_branch>` comes from `.sparkle/sparkle-config.md`.

---

## Phase Gate: /sparkle:plan

**Runs at**: `entry.phase-gate` (`${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`)

**Note**: `/sparkle:plan` auto-provisions tasks in Step 0/0.1 when given a feature slug or when the task file is missing. The phase gate runs AFTER auto-provisioning, so the task file should exist by this point.

**Checks:**

1. **Task file exists on the feature/task branch tip**
   - Run `git show <branch>:.sparkle/tasks/<slug>.md` (the branch created/used by Step 0)
   - If the file does NOT exist on the branch tip:
     ```
     PHASE GATE FAILED: .sparkle/tasks/<slug>.md does not exist on <branch>.

     This is unexpected after auto-provisioning. The task file should have been
     created and committed in Step 0.1 of /sparkle:plan.

     Resolution: Re-run /sparkle:plan <slug>, or run /sparkle:roadmap feature create
     to set up the feature first.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:design

**Runs at**: `entry.phase-gate` (`${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`)

**Checks:**

1. **Task has a populated plan**
   - Read the task file from the branch tip: `git show feature/<slug>:.sparkle/tasks/<slug>.md`
   - Check that the `## Implementation Roadmap` section contains at least one phase entry (e.g., `- [ ] Phase 1:`)
   - If Implementation Roadmap is empty or contains only template placeholders:
     ```
     PHASE GATE FAILED: <slug> has no implementation plan.

     The creative phase requires a plan to exist first so design exploration
     is grounded in concrete implementation phases.

     Resolution: Run /sparkle:plan <slug> first.
     ```
     **STOP** — do not proceed.

2. **The task's route supports a design phase**
   - Read the `**Route**` field from the task file header (same branch-tip read)
   - If `fast`:
     ```
     PHASE GATE FAILED: <slug> is a fast task.

     Scout routed it fast because it has no open design question. A design
     question found now means the graph is out of date.

     Resolution: re-scout the feature — /sparkle:roadmap feature scout <feat-slug> —
     so the question becomes its own design task ahead of the work it blocks.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:build

**Runs at**: `entry.phase-gate` (`${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`)

**Checks:**

0. **Taxonomy is clean** *(HARD — a script since ROADMAP.md Phase 8)*
   - The task file is read from the branch tip, so materialize it before linting —
     `scripts/taxonomy-lint.sh` takes a path, not a git ref:
     ```bash
     git show <branch>:.sparkle/tasks/<slug>.md > "${TMPDIR:-/tmp}/<slug>.lint.md"
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/taxonomy-lint.sh "${TMPDIR:-/tmp}/<slug>.lint.md"
     ```
   - Contract: `${CLAUDE_PLUGIN_ROOT}/context/taxonomy-linter.md`. Obey the exit code;
     do not apply the rules by reading them.
   - Exit `2` blocks exactly as exit `1` does — a linter that could not read its
     allow-lists has not found the file clean.
   - If exit `1` (ANY errors, severity = ERROR):
     ```
     PHASE GATE FAILED: <slug> has taxonomy violations.

     A task file with taxonomy errors cannot enter BUILD phase.
     This ensures the TDD Agent works from a canonical spec,
     preventing silent dispatch mismatches.

     Run: /sparkle:verify --taxonomy <slug>
     to see the full violation report and fix instructions.
     ```
     **STOP** — do not proceed.
   - Warnings (severity = WARNING) do NOT block build; surface them in a
     non-blocking notice and continue.

1. **Task has a populated plan**
   - Read the task file from the branch tip: `git show <branch>:.sparkle/tasks/<slug>.md`
   - Check that the `## Implementation Roadmap` section contains at least one phase entry (e.g., `- [ ] Phase 1:` or `- [x] Phase 1:`)
   - If Implementation Roadmap is empty or contains only template placeholders:
     ```
     PHASE GATE FAILED: <slug> has no implementation plan.

     Cannot build without a plan. The Implementation Roadmap must contain
     at least one concrete phase before building can start.

     Resolution: Run /sparkle:plan <slug> first.
     ```
     **STOP** — do not proceed.

2. **Required creative phases are complete**
   - Check the `## Creative Phases` section in the task file
   - If any creative phase is marked as required (listed) but not marked complete (`[x]`):
     - Check whether the corresponding creative doc exists on the branch tip: `git ls-tree <branch> --name-only .sparkle/creative/` filtered for `<slug>-*`
     - If creative doc is missing AND creative phase is not marked `[x]`:
       ```
       PHASE GATE FAILED: <slug> has required creative phases that are not complete.

       Incomplete creative phases:
       - [list incomplete phases]

       Resolution: Run /sparkle:design <slug> to complete design exploration.
       ```
       **STOP** — do not proceed.

3. **A universe exists, for a project that opted in** *(HARD — a script, ROADMAP.md Phase 18a)*
   - Only a project that set `universe_path` in `sparkle-config.md` is affected; for
     every other project the script prints `spec: n/a`, exits 0, and this check is a
     no-op. Materialize the config from the metadata branch tip, then run the script in
     `--presence` mode against the work item's checkout:
     ```bash
     git show <metadata_branch>:.sparkle/sparkle-config.md > "${TMPDIR:-/tmp}/<slug>.sparkle-config.md"
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/spec-gate.sh --presence \
       --config "${TMPDIR:-/tmp}/<slug>.sparkle-config.md" <worktree path>
     ```
   - `--presence` confirms the universe directory exists, holds at least one node file,
     and that `nsm-validate` is installed. It does not validate the spec — Step 7.4 does
     that once the phase's work exists (`${CLAUDE_PLUGIN_ROOT}/context/build-steps/step7-integration-verification.md`).
   - Obey the exit code. On exit 2:
     ```
     PHASE GATE FAILED: <slug> is configured for a Story Complete universe that
     cannot be validated.

     [the script's output — it names the missing directory, the empty universe,
     or the install command for nsm-validate]

     This project set universe_path, so building without its spec is refused.
     Resolution: fix what the message names, or clear universe_path in
     sparkle-config.md to opt out.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:reflect

**Runs at**: `entry.phase-gate` (`${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`)

> Note: `/sparkle:reflect` Step 1 already checks implementation completion. This gate adds reference integrity.

**Checks:**

1. **Task has been through build phase**
   - Ask the ledger whether reflection is even reachable from here:
     ```bash
     bash "${CLAUDE_PLUGIN_ROOT}/scripts/provenance-validator.sh" .sparkle/tasks/<slug>.md --can-enter learn.reflect
     ```
   - Exit 1 → the item has not finished building. Print the validator's own
     refusal (it names the node the item is actually at) followed by:
     ```
     PHASE GATE FAILED: <slug> has not been through the build phase yet.

     Resolution: Run /sparkle:build <slug> to implement the task first.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:ship

**Runs at**: `entry.phase-gate` (`${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`)

**Checks (Task Close-Out / Mode B only):**

1. **Reflection document exists**
   - Check the branch tip: `git show <branch>:.sparkle/reflection/<slug>-reflection.md`
   - If NOT found:
     ```
     PHASE GATE FAILED: No reflection document found for <slug>.

     Expected: .sparkle/reflection/<slug>-reflection.md on <branch>

     Task close-out requires a reflection document.

     Resolution: Run /sparkle:reflect <slug> first.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:ignite e2e

**Runs at**: `entry.phase-gate` (`${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`)

**Checks**: None — always runnable.

**Soft check**: If `.sparkle/e2e-config.md` already exists, prompt the user before overwriting. With `--force`, skip the prompt.

---

## Phase Gate: /sparkle:ignite ux

**Runs at**: `entry.phase-gate` (`${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`)

**Checks**:

1. **Mode-specific input**
   - If `--scaffold` (default when no flag given): no further input required
   - If `--live-walk <url>`: URL must be provided AND `.sparkle/e2e-config.md` must exist (for persona credential resolution)
   - If `--live-walk` provided without `e2e-config.md`:
     ```
     PHASE GATE FAILED: --live-walk requires .sparkle/e2e-config.md for persona resolution.

     Resolution: Run /sparkle:ignite e2e first.
     ```
     **STOP** — do not proceed.

2. **Existing file protection**
   - If `.sparkle/ux-patterns.md` exists AND `--force` not set:
     ```
     PHASE GATE FAILED: .sparkle/ux-patterns.md already exists.

     Resolution options:
       - Pass --force to overwrite
       - Hand-edit the existing file
       - Wait for the full multi-source ingest, which supports incremental merge
     ```
     **STOP** — do not proceed.

3. **(full-ingest only — not enforced by the stub that ships today)** At least one source flag from the full set: `--design-doc`, `--figma`, `--storybook`, `--live-walk`, `--tokens`. Documented here for forward compatibility.

---

## Phase Gate: /sparkle:c4

**Runs at**: `entry.phase-gate` (`${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`)

**Checks** (hard blocks — STOP with the error block if any fail):

1. **Sparkle initialized**
   - Use **Glob** for `.sparkle/sparkle-config.md`
   - If NOT found:
     ```
     PHASE GATE FAILED: .sparkle/sparkle-config.md not found.

     /sparkle:c4 requires an initialized Sparkle.

     Resolution: Run /sparkle:ignite first.
     ```
     **STOP** — do not proceed.

2. **Argument validity**
   - If `--refresh-from <level>` was passed: value MUST be one of `code`, `component`, `container`, `context`. Otherwise STOP with usage error.
   - If `--max-parallel-walkers N` was passed: N MUST be an integer in `[1, 10]`. Otherwise STOP with usage error.
   - If both `--levels` and `--refresh-from` were passed: STOP with: "Use --levels OR --refresh-from, not both."

3. **Scope path exists** (only when `--scope <path>` is passed)
   - Use **Glob** to confirm `<path>` exists in the repo
   - If NOT found:
     ```
     PHASE GATE FAILED: --scope path "<path>" not found.

     Resolution: Pass a path relative to the repo root that contains source files.
     ```
     **STOP** — do not proceed.

4. **Source files exist in scope** (skipped when `--dry-run` is set)
   - Use **Glob** with common source patterns within the scope (or repo root if no `--scope`): `**/*.{ts,tsx,js,jsx,py,go,rs,java,kt,rb,php,cs,swift,scala,clj,ex,erl,c,cpp,h,hpp}`
   - Apply default exclusions: `node_modules/`, `.git/`, `vendor/`, `build/`, `dist/`, `.venv/`, `venv/`, `__pycache__/`, `target/`, `.next/`, `.nuxt/`, `coverage/`, `.cache/`
   - If 0 source files found:
     ```
     PHASE GATE FAILED: No source files found in scope.

     /sparkle:c4 documents source code; there's nothing to walk.

     Resolution options:
       - Use --scope <path> to point at a directory with code
       - Update .sparkle/architecture.md § Component Structure with correct paths
       - Pass --exclude / glob patterns to refine
     ```
     **STOP** — do not proceed.

5. **Manifest integrity** (only when `.sparkle/c4/c4-manifest.md` exists)
   - **Read** the manifest header. It MUST contain `## Run Metadata` and `## Counters` sections.
   - If the manifest is malformed (missing required sections, unparseable):
     ```
     PHASE GATE FAILED: .sparkle/c4/c4-manifest.md is corrupt or malformed.

     Resolution options:
       - Delete .sparkle/c4/ and re-run /sparkle:c4 (full regeneration)
       - Restore manifest from git history if it was hand-edited
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:verify

**Runs at**: `entry.phase-gate` (`${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`)

**Checks (only when neither `--taxonomy` mode nor the `e2e` subcommand is active — `e2e` has its own gate above — and a task slug argument is provided):**

1. **Task file exists and has implementation**
   - Read the task file from the branch tip: `git show <branch>:.sparkle/tasks/<slug>.md`
   - Check that `## Implementation Roadmap` has at least one phase
   - If no implementation content:
     ```
     PHASE GATE FAILED: <slug> has no implementation to verify.

     Resolution: Run /sparkle:plan <slug> and /sparkle:build <slug> first.
     ```
     **STOP** — do not proceed.
