# Phase Gates & Reference Integrity

## Overview

Phase gates are **hard blocks** that prevent a command from proceeding without prerequisites. Reference integrity checks are **fail-fast** validations that stop when a broken reference is encountered during normal operation.

**Exempt command**: `/sparkle:init` — it bootstraps state and is exempt from all checks.

## How to Use This File

Each command loads this file at its Phase Gate step and executes ONLY the section relevant to that command. Checks on memory-bank state read from branch tips via `git show <branch>:memory-bank/...` (invariant 6 — never from a local working-tree copy); use **Glob** and **Read** only for files outside memory-bank truth (plugin context files, working-tree artifacts).

`<branch>` below means the task's routed branch from discovery: `feature/<slug>` (Level 2-4) or `task/<slug>` (Level 1). `<metadata_branch>` comes from `memory-bank/projectConfig.md`.

---

## Phase Gate: /sparkle:plan

**Execute after**: Step 0.1 (Create Task for Feature, if applicable), before Step 0.5 (Agent Rules Index Check)

**Note**: `/sparkle:plan` auto-provisions tasks in Step 0/0.1 when given a feature slug or when the task file is missing. The phase gate runs AFTER auto-provisioning, so the task file should exist by this point.

**Checks:**

1. **Task file exists on the feature/task branch tip**
   - Run `git show <branch>:memory-bank/tasks/<slug>.md` (the branch created/used by Step 0)
   - If the file does NOT exist on the branch tip:
     ```
     PHASE GATE FAILED: memory-bank/tasks/<slug>.md does not exist on <branch>.

     This is unexpected after auto-provisioning. The task file should have been
     created and committed in Step 0.1.

     Resolution: Re-run /sparkle:plan <slug>, or run /sparkle:roadmap feature create
     to set up the feature first.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:creative

**Execute after**: Step 0 (Parse Task Slug), before Step 0.1 (Resumption Logic)

**Checks:**

1. **Task has a populated plan**
   - Read the task file from the branch tip: `git show feature/<slug>:memory-bank/tasks/<slug>.md`
   - Check that the `## Implementation Roadmap` section contains at least one phase entry (e.g., `- [ ] Phase 1:`)
   - If Implementation Roadmap is empty or contains only template placeholders:
     ```
     PHASE GATE FAILED: <slug> has no implementation plan.

     The creative phase requires a plan to exist first so design exploration
     is grounded in concrete implementation phases.

     Resolution: Run /sparkle:plan <slug> first.
     ```
     **STOP** — do not proceed.

2. **Complexity supports creative phase**
   - Read the `**Complexity**` field from the task file header (same branch-tip read)
   - If Level 1:
     ```
     PHASE GATE FAILED: <slug> is Level 1 complexity.

     Creative design exploration is for Level 3-4 tasks (Level 2 when flagged).
     Level 1 tasks should use /sparkle:task for quick execution.

     Resolution: If this task needs creative exploration, re-evaluate complexity
     with /sparkle:roadmap feature create.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:build

**Execute after**: Step 0.5 (Git Setup), before Step 1 (Read Task Context)

**Checks:**

0. **Taxonomy is clean** *(HARD — added in v1.8.2)*
   - Load `${CLAUDE_PLUGIN_ROOT}/context/taxonomy-linter.md`
   - Run the linter against the task file read from the branch tip: `git show <branch>:memory-bank/tasks/<slug>.md`
   - If ANY errors (severity = ERROR) are found:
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
   - Read the task file from the branch tip: `git show <branch>:memory-bank/tasks/<slug>.md`
   - Check that the `## Implementation Roadmap` section contains at least one phase entry (e.g., `- [ ] Phase 1:` or `- [x] Phase 1:`)
   - If Implementation Roadmap is empty or contains only template placeholders:
     ```
     PHASE GATE FAILED: <slug> has no implementation plan.

     Cannot build without a plan. The Implementation Roadmap must contain
     at least one concrete phase before building can start.

     Resolution: Run /sparkle:plan <slug> first.
     ```
     **STOP** — do not proceed.

2. **Required creative phases are complete** (Level 3-4 only)
   - Check the `## Creative Phases` section in the task file
   - If any creative phase is marked as required (listed) but not marked complete (`[x]`):
     - Check whether the corresponding creative doc exists on the branch tip: `git ls-tree <branch> --name-only memory-bank/creative/` filtered for `<slug>-*`
     - If creative doc is missing AND creative phase is not marked `[x]`:
       ```
       PHASE GATE FAILED: <slug> has required creative phases that are not complete.

       Incomplete creative phases:
       - [list incomplete phases]

       Resolution: Run /sparkle:creative <slug> to complete design exploration.
       ```
       **STOP** — do not proceed.

---

## Phase Gate: /sparkle:reflect

**Execute after**: Step 0.1 (Resumption Logic), before Step 1 (Verify Prerequisites)

> Note: `/sparkle:reflect` Step 1 already checks implementation completion. This gate adds reference integrity.

**Checks:**

1. **Task has been through build phase**
   - Read the `**Status**` field from the task file header on the branch tip: `git show <branch>:memory-bank/tasks/<slug>.md`
   - If status is `INITIALIZED` or `PLANNING_COMPLETE` or `CREATIVE_COMPLETE`:
     ```
     PHASE GATE FAILED: <slug> has not been through the build phase yet.

     Current status: [status]

     Resolution: Run /sparkle:build <slug> to implement the task first.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:archive

**Execute after**: Step 0.1 (Determine Archive Mode), before Mode A/B workflow

**Checks (Task Archive / Mode B only):**

1. **Reflection document exists**
   - Check the branch tip: `git show <branch>:memory-bank/reflection/<slug>-reflection.md`
   - If NOT found:
     ```
     PHASE GATE FAILED: No reflection document found for <slug>.

     Expected: memory-bank/reflection/<slug>-reflection.md on <branch>

     Task archive requires a reflection document.

     Resolution: Run /sparkle:reflect <slug> first.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:uat

**Execute after**: Step 0.1 (Resumption Logic), before Step 1 (Load All Inputs)

**Checks** (hard blocks — STOP with the error block if any fail):

1. **Journey file exists**
   - If `--journey <id>` passed: use **Glob** for `memory-bank/e2e-journeys/<id>.md`
   - If a task slug passed: per `/sparkle:uat` Step 0 resolution order — check `creative/<slug>-*-user-journey.md`, then `e2e-journeys/<feat-slug>.md`
   - If NOT found:
     ```
     PHASE GATE FAILED: No journey file found for [<slug> | journey-id].

     UAT requires a documented user journey to walk. Searched (in order):
       - memory-bank/creative/<slug>-*-user-journey.md
       - memory-bank/e2e-journeys/<feat-slug>.md

     Resolution:
       - For task-scoped journey: run /sparkle:creative <slug>
       - For reusable cross-task journey: hand-author memory-bank/e2e-journeys/<id>.md
     ```
     **STOP** — do not proceed.

2. **`uat-config.md` exists**
   - Use **Glob** for `memory-bank/uat-config.md`
   - If NOT found:
     ```
     PHASE GATE FAILED: memory-bank/uat-config.md not found.

     UAT requires a project-specific config (base URL, persona map, auth strategy).

     Resolution: Run /sparkle:uat-init
     ```
     **STOP** — do not proceed.

3. **`ux-patterns.md` exists** (skipped when `--skip-ux-check` flag is set)
   - Use **Glob** for `memory-bank/ux-patterns.md`
   - If NOT found AND `--skip-ux-check` not set:
     ```
     PHASE GATE FAILED: memory-bank/ux-patterns.md not found.

     UAT's UX-conformance synthesizer pass requires a patterns file.

     Resolution options:
       - Run /sparkle:ux-ingest (v1.8 stub: scaffolds template + optional live-walk)
       - Hand-author from ${CLAUDE_PLUGIN_ROOT}/templates/ux-patterns-template.md
       - Pass --skip-ux-check to bypass (UX-conformance pass will be skipped)
     ```
     **STOP** — do not proceed.

3.1. **`ux-patterns.md` cross-file duplication soft-warning** (non-blocking)
   - When `ux-patterns.md` is present, scan it for content that appears duplicated from `techContext.md` or `systemPatterns.md`. Heuristic: identical depth-2 headings, OR bulleted lists whose first 3+ items match items in the other file.
   - If duplication detected:
     - Do NOT STOP — soft-warning subcheck.
     - Inject a finding into the synthesizer queue with `severity: Recommended, confidence: medium, source: ux-pattern, title: "ux-patterns.md duplicates content from <other-file> — replace with reference per cross-file consistency guardrail"`.
     - Log the suspected duplicate sections so the user can address them.

4. **Claude-in-Chrome MCP reachable**
   - Call `mcp__claude-in-chrome__tabs_context_mcp` (load via `ToolSearch` with `select:mcp__claude-in-chrome__tabs_context_mcp` first); must succeed within 10s
   - If unreachable:
     ```
     PHASE GATE FAILED: Claude-in-Chrome MCP plugin is not responding.

     Confirm the Chrome extension is installed and connected, then retry.
     ```
     **STOP** — do not proceed.

5. **Isolation strategy feasibility** (only when `uat-config.md` sets `isolation_strategy: incognito`)
   - Probe incognito support: inspect the `tabs_create_mcp` tool schema for an incognito parameter, or attempt a trial incognito-tab creation
   - If unsupported:
     ```
     PHASE GATE FAILED: Claude-in-Chrome does not currently expose incognito tab creation.

     Resolution options:
       - Change isolation_strategy to "auto" or "same-persona-only" in memory-bank/uat-config.md
       - Upgrade Claude-in-Chrome if a newer release adds incognito support
     ```
     **STOP** — do not proceed.
   - **Note**: `isolation_strategy: auto` NEVER fails this gate; it silently degrades to `same-persona-only` if incognito is unavailable.

6. **Task readiness** (only when a task slug provided, not `--journey <id>`)
   - Read the Status field from the task file on the branch tip: `git show <branch>:memory-bank/tasks/<slug>.md`
   - Required values: `BUILD_COMPLETE`, `UAT_FAIL`, `UAT_PASS`, or `REFLECTION_COMPLETE`
   - If status is `INITIALIZED`, `PLANNING_COMPLETE`, `CREATIVE_COMPLETE`, or `IN PROGRESS`:
     ```
     PHASE GATE FAILED: <slug> has not been built yet (status: [current_status]).

     UAT requires a working implementation to walk.

     Resolution: Run /sparkle:build <slug> first.
     ```
     **STOP** — do not proceed.

7. **No prod environment** (always)
   - Read the resolved environment from `uat-config.md` (per `default_environment` in `projectConfig.md` UAT section, fallback to first env marked Default)
   - If the environment row's `name` is `prod`:
     ```
     PHASE GATE FAILED: /sparkle:uat refuses to run against environments named 'prod'.

     There is no override flag — production UAT must be intentionally invoked
     via a separate command (future work).

     Resolution: Run UAT against dev or staging.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:uat-init

**Execute after**: Step 0 (Parse Args)

**Checks**: None — always runnable.

**Soft check**: If `memory-bank/uat-config.md` already exists, prompt the user before overwriting. With `--force`, skip the prompt.

---

## Phase Gate: /sparkle:ux-ingest (v1.8 stub)

**Execute after**: Step 0 (Parse Args)

**Checks**:

1. **Mode-specific input**
   - If `--scaffold` (default when no flag given): no further input required
   - If `--live-walk <url>`: URL must be provided AND `memory-bank/uat-config.md` must exist (for persona credential resolution)
   - If `--live-walk` provided without `uat-config.md`:
     ```
     PHASE GATE FAILED: --live-walk requires memory-bank/uat-config.md for persona resolution.

     Resolution: Run /sparkle:uat-init first.
     ```
     **STOP** — do not proceed.

2. **Existing file protection**
   - If `memory-bank/ux-patterns.md` exists AND `--force` not set:
     ```
     PHASE GATE FAILED: memory-bank/ux-patterns.md already exists.

     Resolution options:
       - Pass --force to overwrite
       - Hand-edit the existing file
       - Wait for the v1.9 multi-source ingest which supports incremental merge
     ```
     **STOP** — do not proceed.

3. **(v1.9 only — not enforced in v1.8 stub)** At least one source flag from the v1.9 set: `--design-doc`, `--figma`, `--storybook`, `--live-walk`, `--tokens`. Documented here for forward compatibility.

---

## Phase Gate: /sparkle:c4

**Execute after**: Step 0.1 (Resumption Check), before Step 1 (Discover Source Directories)

**Checks** (hard blocks — STOP with the error block if any fail):

1. **Memory bank initialized**
   - Use **Glob** for `memory-bank/projectConfig.md`
   - If NOT found:
     ```
     PHASE GATE FAILED: memory-bank/projectConfig.md not found.

     /sparkle:c4 requires a Sparkle-initialized memory bank.

     Resolution: Run /sparkle:init first.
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
       - Update memory-bank/techContext.md § Component Structure with correct paths
       - Pass --exclude / glob patterns to refine
     ```
     **STOP** — do not proceed.

5. **Manifest integrity** (only when `memory-bank/c4/c4-manifest.md` exists)
   - **Read** the manifest header. It MUST contain `## Run Metadata` and `## Counters` sections.
   - If the manifest is malformed (missing required sections, unparseable):
     ```
     PHASE GATE FAILED: memory-bank/c4/c4-manifest.md is corrupt or malformed.

     Resolution options:
       - Delete memory-bank/c4/ and re-run /sparkle:c4 (full regeneration)
       - Restore manifest from git history if it was hand-edited
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:verify

**Execute after**: Step 0 (Determine Working Directory)

**Checks (only when `--taxonomy` mode NOT active and a task slug argument is provided):**

1. **Task file exists and has implementation**
   - Read the task file from the branch tip: `git show <branch>:memory-bank/tasks/<slug>.md`
   - Check that `## Implementation Roadmap` has at least one phase
   - If no implementation content:
     ```
     PHASE GATE FAILED: <slug> has no implementation to verify.

     Resolution: Run /sparkle:plan <slug> and /sparkle:build <slug> first.
     ```
     **STOP** — do not proceed.

---

## Reference Integrity Checks (Fail-Fast)

These checks are NOT a separate audit step. They are performed **inline** whenever a command naturally reads a reference to another file. If the reference is broken, STOP immediately with a clear error and suggested fix.

### Discovery → Task File

**When**: Discovery lists an in-flight `feature/<slug>` or `task/<slug>` branch and a command needs its task state.

**Check**: Verify the task file exists on the branch tip: `git show <branch>:memory-bank/tasks/<slug>.md`. (For completed tasks, the registry is `git ls-tree <metadata_branch> memory-bank/tasks/` — verify there instead.)

**If missing**:
```
REFERENCE ERROR: branch <branch> is in flight but carries no task file at
memory-bank/tasks/<slug>.md.

Resolution options:
- Create the task file: /sparkle:plan <slug>
- Delete the orphaned branch if the work was abandoned (/sparkle:go cleanup)
```
**STOP** — do not proceed.

### Task File → Creative Documents

**When**: A command reads a task file and encounters creative phase references marked as complete.

**Check**: For each creative phase marked `[x]` in `## Creative Phases`, verify the corresponding file exists on the branch tip: `git ls-tree <branch> --name-only memory-bank/creative/` filtered for `<slug>-*`.

**If missing**:
```
REFERENCE ERROR: <slug> has creative phase "[phase name]" marked complete,
but no corresponding document found in memory-bank/creative/ on <branch>.

Expected pattern: memory-bank/creative/<slug>-*-[type].md

Resolution options:
- Re-run the creative phase: /sparkle:creative <slug>
- Unmark the phase in the task file if it was not actually completed
```
**STOP** — do not proceed.

### Task File → Reflection Document

**When**: A command reads a task file with status `REFLECTION_COMPLETE` and needs the reflection.

**Check**: Verify the document exists on the branch tip: `git show <branch>:memory-bank/reflection/<slug>-reflection.md`.

**If missing**:
```
REFERENCE ERROR: <slug> status is REFLECTION_COMPLETE but no reflection
document found at memory-bank/reflection/<slug>-reflection.md on <branch>.

Resolution options:
- Re-run reflection: /sparkle:reflect <slug>
- Update task status if reflection was not actually completed
```
**STOP** — do not proceed.

### Roadmap Feature → Task File

**When**: A command reads a roadmap feature file (`git show <metadata_branch>:memory-bank/roadmap/<feat-slug>.md`) and encounters a task slug in its `linked_tasks` frontmatter.

**Check**: Verify the referenced task file exists — either on the metadata branch (`git ls-tree <metadata_branch> memory-bank/tasks/<slug>.md`, completed/baseline) or on an in-flight `feature/<slug>` / `task/<slug>` branch tip from discovery.

**If missing**:
```
REFERENCE ERROR: roadmap/<feat-slug>.md links task <slug> but no task file
exists on <metadata_branch> or any in-flight branch.

Resolution options:
- Create the task: /sparkle:plan <slug>
- Remove the stale slug from linked_tasks in memory-bank/roadmap/<feat-slug>.md
  (via the rolling chore/sparkle-admin branch)
```
**STOP** — do not proceed.