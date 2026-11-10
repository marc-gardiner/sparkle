# Phase Gates & Reference Integrity

## Overview

Phase gates are **hard blocks** that prevent a command from proceeding without prerequisites. Reference integrity checks are **fail-fast** validations that stop when a broken reference is encountered during normal operation.

**Two sections live in their own files** (ROADMAP.md Phase 11 — they were the largest, and each is reached by only one part of the command surface):

- **`/sparkle:verify` gate** → `${CLAUDE_PLUGIN_ROOT}/context/phase-gates/e2e-gate.md`
- **Reference Integrity Checks (Fail-Fast)** → `${CLAUDE_PLUGIN_ROOT}/context/phase-gates/reference-integrity.md`

**Exempt invocation**: bare `/sparkle:ignite` — it bootstraps state and is exempt from all checks. Its `e2e` and `ux` subcommands are not exempt; each has its own section below.

## How to Use This File

Each command loads this file at its Phase Gate step and executes ONLY the section relevant to that **invocation** — a subcommand has its own section, so classify the subcommand before picking one. Checks on Sparkle state read from branch tips via `git show <branch>:.sparkle/...` (invariant 6 — never from a local working-tree copy); use **Glob** and **Read** only for files outside that source of truth (plugin context files, working-tree artifacts).

`<branch>` below means the task's routed branch from discovery: `feature/<slug>`, the one branch every task uses. `<metadata_branch>` comes from `.sparkle/sparkle-config.md`.

---

## Phase Gate: /sparkle:spec

**Runs at**: the phase gate (`${CLAUDE_PLUGIN_ROOT}/context/preflight.md`)

**Note**: `/sparkle:spec` runs at two levels, and this gate covers the task spec. A feature spec (an idea, no task slug) and a question (`context/spec/research.md`) have no task file yet and skip these checks. The options stage (`context/spec/design-options.md`) is part of the task spec: it runs inside this gate's pass, ahead of the acceptance criteria, so it needs no gate of its own. `/sparkle:spec` auto-provisions tasks in Step 0/0.1 when given a feature slug or when the task file is missing. The phase gate runs AFTER auto-provisioning, so the task file should exist by this point.

**Checks:**

1. **Task file exists on the feature branch tip**
   - Run `git show <branch>:.sparkle/tasks/<slug>.md` (the branch created/used by Step 0)
   - If the file does NOT exist on the branch tip:
     ```
     PHASE GATE FAILED: .sparkle/tasks/<slug>.md does not exist on <branch>.

     This is unexpected after auto-provisioning. The task file should have been
     created and committed in Step 0.1 of /sparkle:spec.

     Resolution: Re-run /sparkle:spec <slug>, or run /sparkle:roadmap feature create
     to set up the feature first.
     ```
     **STOP** — do not proceed.

2. **The task keeps `spec`**
   - Read the task's entry in Scout's approved graph (`scripts/lib/approved-graph.sh`). If its `dropped` list names `spec`:
     ```
     PHASE GATE FAILED: <slug> drops its spec step.

     Scout dropped its spec, so there is nothing to specify. If an open design
     question turned up now, the graph is out of date.

     Resolution: run /sparkle:build <slug> to implement it as it is, or re-scout the
     feature (/sparkle:roadmap feature scout <feat-slug>) so the question becomes its
     own design task ahead of the work it blocks.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:build

**Runs at**: the phase gate (`${CLAUDE_PLUGIN_ROOT}/context/preflight.md`)

**Checks:**

0. **Taxonomy is clean** *(HARD — a script since ROADMAP.md Phase 8)*
   - The task file is read from the branch tip, so materialize it before linting —
     `scripts/taxonomy-lint.sh` takes a path, not a git ref. The quality topology comes from
     `<metadata_branch>`, the copy `/sparkle:spec` linted against (T-005: a criterion for
     every dimension it raises to `enforce`; none there means the registry's defaults):
     ```bash
     git show <branch>:.sparkle/tasks/<slug>.md > "${TMPDIR:-/tmp}/<slug>.lint.md"
     Q="${TMPDIR:-/tmp}/<slug>.quality.md"
     git show <metadata_branch>:.sparkle/quality.md > "$Q" 2>/dev/null || Q=""
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/taxonomy-lint.sh ${Q:+--quality "$Q"} "${TMPDIR:-/tmp}/<slug>.lint.md"
     ```
   - Contract: `${CLAUDE_PLUGIN_ROOT}/context/taxonomy-linter.md`. Obey the exit code;
     do not apply the rules by reading them.
   - Exit `2` blocks exactly as exit `1` does — a linter that could not read its
     allow-lists, or run the topology check, has not found the file clean.
   - If exit `1` (ANY errors, severity = ERROR):
     ```
     PHASE GATE FAILED: <slug> has taxonomy violations.

     A task file with taxonomy errors cannot enter BUILD phase.
     This ensures the TDD Agent works from a canonical spec,
     preventing silent dispatch mismatches.

     Run: bash ${CLAUDE_PLUGIN_ROOT}/scripts/taxonomy-lint.sh <task-file>
     to see the full violation report, then fix it with /sparkle:spec <slug>.
     ```
     **STOP** — do not proceed.
   - Warnings (severity = WARNING) do NOT block build; surface them in a
     non-blocking notice and continue.

1. **Task has a populated plan, or drops `spec`**
   - Read the task file from the branch tip: `git show <branch>:.sparkle/tasks/<slug>.md`
   - Check that the `## Implementation Roadmap` section contains at least one phase entry (e.g., `- [ ] Phase 1:` or `- [x] Phase 1:`)
   - If it has none, read the task's entry in Scout's approved graph (`scripts/lib/approved-graph.sh`, through `scripts/step-dropped.sh`; a commit id, not the branch name, because Git Bash rewrites `feature/x:path`):
     ```bash
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/step-dropped.sh "$(git rev-parse --show-toplevel)" <slug> spec "$(git rev-parse <branch>)"
     ```
     Exit 0 means its `dropped` list names `spec` with a reason: the task has no phases and is built in one pass (`${CLAUDE_PLUGIN_ROOT}/context/build-steps/spec-dropped.md`). The check passes. Any other exit means the task keeps `spec`.
   - If Implementation Roadmap is empty or contains only template placeholders, and the task keeps `spec`:
     ```
     PHASE GATE FAILED: <slug> has no implementation plan.

     Cannot build without a plan. The Implementation Roadmap must contain
     at least one concrete phase before building can start.

     Resolution: Run /sparkle:spec <slug> first.
     ```
     **STOP** — do not proceed.

2. **Required design decisions are complete**
   - Check the `## Design Decisions` section in the task file
   - If any design decision is marked as required (listed) but not marked complete (`[x]`):
     - Check whether the corresponding design doc exists on the branch tip: `git ls-tree <branch> --name-only .sparkle/design/` filtered for `<slug>-*`
     - If design doc is missing AND design decision is not marked `[x]`:
       ```
       PHASE GATE FAILED: <slug> has required design decisions that are not complete.

       Incomplete design decisions:
       - [list incomplete phases]

       Resolution: Run /sparkle:spec <slug> to complete the options stage.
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

4. **Every phase already built has its evidence and a human's approval** *(HARD — a script, ROADMAP.md Phase 97)*
   - Use the task file materialized for check 0:
     ```bash
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/phase-approval-check.sh "${TMPDIR:-/tmp}/<slug>.lint.md"
     ```
   - It fails when a ticked phase has no `## Trust Ledger` block (no record that its
     verifier, standards and adversarial steps ran), or when a block's `phase_gate` is
     not `approved`. Obey the exit code; there is no override flag.
   - `commands/build.md` Step 0.4 runs the same script just before this gate and asks
     the human for a `pending` or `changes-requested` verdict first, so reaching this
     check with one means that step was skipped. On exit 1:
     ```
     PHASE GATE FAILED: <slug> has a built phase that is not approved.

     [the script's output — it names each phase and why]

     Resolution: Run /sparkle:build <slug>; it asks for that phase's verdict first.
     A phase with no Trust Ledger block was built without its evidence; tell the
     human rather than writing one.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:reflect

**Runs at**: the phase gate (`${CLAUDE_PLUGIN_ROOT}/context/preflight.md`)

> Note: `/sparkle:reflect` Step 1 also reads the Implementation Roadmap. This gate is the deterministic version of that check, plus each phase's evidence and approval.

**Checks:**

1. **Task has been through build phase** *(HARD — a script, ROADMAP.md Phase 97)*
   - Every phase built, each with its Trust Ledger evidence and an approved gate:
     ```bash
     git show <branch>:.sparkle/tasks/<slug>.md > "${TMPDIR:-/tmp}/<slug>.reflect.md"
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/phase-approval-check.sh "${TMPDIR:-/tmp}/<slug>.reflect.md" --all-built
     ```
   - A task that dropped `spec` has no Implementation Roadmap, so the script passes it and says so.
     For such a task, the evidence that its change was made is a commit on the branch
     that touches something outside `.sparkle/` (the same test as the benchmark's
     smoke check E3):
     ```bash
     git log --format= --name-only origin/<pr_target>..<branch> -- . ':(exclude).sparkle'
     ```
     Empty output fails this check.
   - On a failure, print the script's output (or "no commit on <branch> changes
     anything outside .sparkle/") followed by:
     ```
     PHASE GATE FAILED: <slug> has not been through the build phase yet.

     Resolution: Run /sparkle:build <slug> to implement it first, and answer each
     phase's gate.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:close

**Runs at**: the phase gate (`${CLAUDE_PLUGIN_ROOT}/context/preflight.md`)

**Checks (Task Close-Out / Mode B only):**

1. **The capture exists** *(ROADMAP.md Phase 101 — it replaces the reflection document)*
   - Check the branch tip: `git show <branch>:.sparkle/reflection/<slug>-capture.md`
   - `/sparkle:verify` writes it as its last step, once verify passed or was dropped with a
     reason (`context/verify/capture.md`), so its presence also means the build was finished
     and approved: verify's own gate ran `phase-approval-check.sh --all-built` first.
   - A reflection document (`<slug>-reflection.md`) is not required and does not stand in for
     the capture. `/sparkle:reflect` stays as an optional deeper look.
   - If NOT found:
     ```
     PHASE GATE FAILED: No capture found for <slug>.

     Expected: .sparkle/reflection/<slug>-capture.md on <branch>

     Task close-out requires the capture, which /sparkle:verify writes when it finishes.

     Resolution: Run /sparkle:verify <slug> first. A FAIL result writes no capture;
     fix what it found with /sparkle:build <slug>, then run verify again.
     ```
     **STOP** — do not proceed.

2. **Verify ran, or Scout's approved graph dropped it with a reason** *(ROADMAP.md Phase 101)*
   - Read the report: `git show <branch>:.sparkle/e2e/e2e-<slug>.md`, and its `**Result**` field.
     It is the same path for a browser walk and an entry-point run.
   - `Result` is `PASS` or `PASS_WITH_MAJOR_FINDINGS` → the check passes.
   - `Result` is `FAIL`:
     ```
     PHASE GATE FAILED: /sparkle:verify found Blocker findings for <slug>.

     Report: .sparkle/e2e/e2e-<slug>.md

     Resolution: Run /sparkle:build <slug> to fix them, then /sparkle:verify <slug> again.
     ```
     **STOP** — do not proceed.
   - No report: ask the script whether the approved graph dropped `verify` for this task:
     `bash ${CLAUDE_PLUGIN_ROOT}/scripts/step-dropped.sh . <slug> verify <branch>`. Exit 0 → the check passes; it printed the reason, so print
     `Verify dropped for <slug>: <reason>` and the close-out shows it. Exit 1 → fall through to
     the failure below, and print any `step-dropped:` line it wrote (no `origin/HEAD`: its fix
     is `git remote set-head origin --auto`). The script reads Scout's graph (the metadata
     branch named on `origin/HEAD`, then the `chore/sparkle-admin` tip), never the branch tip
     or a line in the task file. A dropped `verify`
     makes `scripts/scout-graph-check.sh` print `approval  required`, so a human approved the
     reason; no agent adds one to get past this gate.
   - Neither:
     ```
     PHASE GATE FAILED: <slug> has no verify report.

     Verify is a required stage. Run /sparkle:verify <slug>.
     If the change has nothing to run (a docs-only change, say), have Scout's graph drop it:
     add `verify: <one-line reason>` to the task's `dropped` list in
     .sparkle/roadmap/<feat-slug>.md (and take `verify` out of its `steps`), and get the
     graph approved (context/scout.md S5).
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:ignite e2e

**Runs at**: the phase gate (`${CLAUDE_PLUGIN_ROOT}/context/preflight.md`)

**Checks**: None — always runnable.

**Soft check**: If `.sparkle/e2e-config.md` already exists, prompt the user before overwriting. With `--force`, skip the prompt.

---

## Phase Gate: /sparkle:ignite ux

**Runs at**: the phase gate (`${CLAUDE_PLUGIN_ROOT}/context/preflight.md`)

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

**Runs at**: the phase gate (`${CLAUDE_PLUGIN_ROOT}/context/preflight.md`)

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
