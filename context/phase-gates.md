# Phase Gates & Reference Integrity

## Overview

Phase gates are **hard blocks** that prevent a command from proceeding without prerequisites. Reference integrity checks are **fail-fast** validations that stop when a broken reference is encountered during normal operation.

**Two sections live in their own files** (they were the largest, and each is reached by only one part of the command surface):

- **`/sparkle:verify` gate** → `${CLAUDE_PLUGIN_ROOT}/context/phase-gates/e2e-gate.md`
- **Reference Integrity Checks (Fail-Fast)** → `${CLAUDE_PLUGIN_ROOT}/context/phase-gates/reference-integrity.md`

**Exempt invocation**: `/sparkle:ignite` — it bootstraps state and is exempt from all checks.

## How to Use This File

Each command loads this file at its Phase Gate step and executes ONLY the section relevant to that **invocation**. Checks on Sparkle state read from branch tips via `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> .sparkle/...` (never from a local working-tree copy); use **Glob** and **Read** only for files outside that source of truth (plugin context files, working-tree artifacts).

`<branch>` below means the task's routed branch from discovery: `<type>/<slug>`, the one branch every task uses. `<metadata_branch>` comes from `.sparkle/sparkle-config.md`.

---

## Phase Gate: /sparkle:spec

**Runs at**: the phase gate (`${CLAUDE_PLUGIN_ROOT}/context/preflight.md`)

**Note**: `/sparkle:spec` runs at two levels, and this gate covers the task spec. A feature spec (an idea, no task slug) and a question (`context/spec/research.md`) have no task file yet and skip these checks. The options stage (`context/spec/design-options.md`) is part of the task spec: it runs inside this gate's pass, ahead of the acceptance criteria, so it needs no gate of its own. `/sparkle:spec` auto-provisions tasks in its routing step when given a feature slug or when the task file is missing. The phase gate runs AFTER auto-provisioning, so the task file should exist by this point.

**Checks:**

1. **Task file exists on the task branch tip**
   - Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> .sparkle/tasks/<slug>.md` (the branch created or used by `/sparkle:spec`'s routing step)
   - If the file does NOT exist on the branch tip:
     ```
     The task file .sparkle/tasks/<slug>.md is not on <branch>, and /sparkle:spec
     should have created it. [PHASE GATE FAILED]
     Fix: run /sparkle:spec <slug> again, or /sparkle:roadmap feature create to set up the feature first.
     ```
     **STOP** — do not proceed.

2. **The task keeps `spec`**
   - Read the task's entry in Scout's approved graph (`scripts/lib/approved-graph.sh`). If its `dropped` list names `spec`:
     ```
     Scout dropped <slug>'s spec step, so there is nothing to specify. [PHASE GATE FAILED]
     Fix: run /sparkle:build <slug> to build it as it is, or re-scout the feature (/sparkle:roadmap feature scout <feat-slug>) if a design question has turned up.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:build

**Runs at**: the phase gate (`${CLAUDE_PLUGIN_ROOT}/context/preflight.md`)

**Checks:**

0. **Taxonomy is clean** *(HARD — a script)*
   - The task file is read from the branch tip, so materialize it before linting —
     `scripts/taxonomy-lint.sh` takes a path, not a git ref. The quality topology comes from
     `<metadata_branch>`, the copy `/sparkle:spec` linted against (`verification-method`: a criterion for
     every dimension it raises to `enforce`; none there means the registry's defaults):
     ```bash
     TASKDIR=$(mktemp -d "${TMPDIR:-/tmp}/sparkle-lint.XXXXXX")   # the file is named <slug>.md: scripts read the slug from it
     LINT="$TASKDIR/<slug>.md"
     bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> .sparkle/tasks/<slug>.md > "$LINT" || { rm -f "$LINT"; exit 1; }
     Q=$(mktemp "${TMPDIR:-/tmp}/sparkle-quality.XXXXXX")
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q" &&
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/taxonomy-lint.sh --quality "$Q" "$LINT"
     ```
     A variable does not last between Bash calls: when a later check needs the task file, use the
     path `mktemp` printed here.
   - Contract: `${CLAUDE_PLUGIN_ROOT}/context/taxonomy-linter.md`. Obey the exit code;
     do not apply the rules by reading them.
   - Exit `2` blocks exactly as exit `1` does — a linter that could not read its
     allow-lists, or run the topology check, has not found the file clean.
   - If exit `1` (ANY errors, severity = ERROR):
     ```
     <slug>'s task file has taxonomy errors, so the build cannot start from it. [PHASE GATE FAILED]
     Fix: run /sparkle:spec <slug>; it shows each error and fixes it.
     ```
     **STOP** — do not proceed.
   - Warnings (severity = WARNING) do NOT block build; surface them in a
     non-blocking notice and continue.

1. **Task has a populated plan, or drops `spec`**
   - Read the task file from the branch tip: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> .sparkle/tasks/<slug>.md`
   - Check that the `## Implementation Roadmap` section contains at least one phase entry (e.g., `- [ ] Phase 1:` or `- [x] Phase 1:`)
   - If it has none, read the task's entry in Scout's approved graph (`scripts/lib/approved-graph.sh`, through `scripts/step-dropped.sh`; a commit id, not the branch name, because Git Bash rewrites `fix/x:path`):
     ```bash
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/step-dropped.sh "$(git rev-parse --show-toplevel)" <slug> spec "$(git rev-parse <branch>)"
     ```
     Exit 0 means its `dropped` list names `spec` with a reason: the task has no phases and is built in one pass (`${CLAUDE_PLUGIN_ROOT}/context/build-steps/spec-dropped.md`). The check passes. Any other exit means the task keeps `spec`.
   - If Implementation Roadmap is empty or contains only template placeholders, and the task keeps `spec`:
     ```
     <slug> has no implementation plan: its Implementation Roadmap has no phase. [PHASE GATE FAILED]
     Fix: run /sparkle:spec <slug>.
     ```
     **STOP** — do not proceed.

2. **Required design decisions are complete**
   - Check the `## Design Decisions` section in the task file
   - If any design decision is marked as required (listed) but not marked complete (`[x]`):
     - Check whether the corresponding design doc exists on the branch tip: `git ls-tree <branch> --name-only .sparkle/design/` filtered for `<slug>-*`
     - If design doc is missing AND design decision is not marked `[x]`:
       ```
       <slug> has design decisions that are not complete yet. [PHASE GATE FAILED]
       Incomplete: [list incomplete phases]
       Fix: run /sparkle:spec <slug> to complete the options stage.
       ```
       **STOP** — do not proceed.

3. **A universe exists, for a project that opted in** *(HARD — a script)*
   - Only a project that set `universe_path` in `sparkle-config.md` is affected; for
     every other project the script prints `spec: n/a`, exits 0, and this check is a
     no-op. Materialize the config from the metadata branch tip, then run the script in
     `--presence` mode against the work item's checkout:
     ```bash
     CFG=$(mktemp "${TMPDIR:-/tmp}/sparkle-config.XXXXXX")
     bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/sparkle-config.md > "$CFG" || { rm -f "$CFG"; exit 1; }
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/spec-gate.sh --presence \
       --config "$CFG" <worktree path>
     ```
   - `--presence` confirms the universe directory exists, holds at least one node file,
     and that `nsm-validate` is installed. It does not validate the spec — build's spec check does
     that once the phase's work exists (`${CLAUDE_PLUGIN_ROOT}/context/build-steps/spec-check.md`).
   - Obey the exit code. On exit 2:
     ```
     This project set universe_path, but its Story Complete universe cannot be validated. [PHASE GATE FAILED]
     [the script's output — it names the missing directory, the empty universe,
     or the install command for nsm-validate]
     Fix: do what the line above names, or clear universe_path in sparkle-config.md to opt out.
     ```
     **STOP** — do not proceed.

4. **Every phase already built has its evidence and a human's approval** *(HARD — a script)*
   - Use the task file materialized for the taxonomy check:
     ```bash
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/phase-approval-check.sh "$LINT"   # the path the taxonomy check's mktemp printed
     ```
   - It fails when a ticked phase has no `## Trust Ledger` block (no record that its
     verifier, standards and adversarial steps ran), or when a block's `phase_gate` is
     not `approved`. Obey the exit code; there is no override flag.
   - `commands/build.md` § Earlier phases are approved runs the same script just before this gate and asks
     the human for a `pending` or `changes-requested` verdict first, so reaching this
     check with one means that step was skipped. A phase with no Trust Ledger block was
     built without its evidence: tell the human, and do not write one. On exit 1:
     ```
     <slug> has a built phase that is not approved. [PHASE GATE FAILED]
     [the script's output — it names each phase and why]
     Fix: run /sparkle:build <slug>; it asks for that phase's verdict first.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:reflect

**Runs at**: the phase gate (`${CLAUDE_PLUGIN_ROOT}/context/preflight.md`)

> Note: `/sparkle:reflect` § Verify Prerequisites also reads the Implementation Roadmap. This gate is the deterministic version of that check, plus each phase's evidence and approval.

**Checks:**

1. **Task has been through build phase** *(HARD — a script)*
   - Every phase built, each with its Trust Ledger evidence and an approved gate:
     ```bash
     TASKDIR=$(mktemp -d "${TMPDIR:-/tmp}/sparkle-reflect.XXXXXX")   # the file is named <slug>.md: scripts read the slug from it
     TASK="$TASKDIR/<slug>.md"
     bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> .sparkle/tasks/<slug>.md > "$TASK" || { rm -f "$TASK"; exit 1; }
     bash ${CLAUDE_PLUGIN_ROOT}/scripts/phase-approval-check.sh "$TASK" --all-built
     ```
   - A task that dropped `spec` has no Implementation Roadmap, so the script passes it and says so.
     For such a task, the evidence that its change was made is a commit on the branch
     that touches something outside `.sparkle/` (the same test as the benchmark's
     smoke check):
     ```bash
     git log --format= --name-only origin/<pr_target>..<branch> -- . ':(exclude).sparkle'
     ```
     Empty output fails this check.
   - On a failure, print the script's output (or "no commit on <branch> changes
     anything outside .sparkle/") followed by:
     ```
     <slug> has not been through the build phase yet. [PHASE GATE FAILED]
     Fix: run /sparkle:build <slug>, and answer each phase's gate.
     ```
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:close

**Runs at**: the phase gate (`${CLAUDE_PLUGIN_ROOT}/context/preflight.md`)

**Checks (Task Close-Out / Mode B only):**

1. **The capture exists** *(it replaces the reflection document)*
   - Check the branch tip: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> .sparkle/reflection/<slug>-capture.md`
   - `/sparkle:verify` writes it as its last step, once verify passed or was dropped with a
     reason (`context/verify/capture.md`), so its presence also means the build was finished
     and approved: verify's own gate ran `phase-approval-check.sh --all-built` first.
   - A reflection document (`<slug>-reflection.md`) is not required and does not stand in for
     the capture. `/sparkle:reflect` stays as an optional deeper look.
   - If NOT found:
     ```
     <slug> has no capture (.sparkle/reflection/<slug>-capture.md on <branch>), and
     /sparkle:verify writes it when it finishes. [PHASE GATE FAILED]
     Fix: run /sparkle:verify <slug> (a FAIL result writes no capture: fix what it found with /sparkle:build <slug>, then run verify again).
     ```
     **STOP** — do not proceed.

2. **Verify ran, or Scout's approved graph dropped it with a reason**
   - Read the report: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> .sparkle/e2e/e2e-<slug>.md`, and its `**Result**` field.
     It is the same path for a browser run and an entry-point run.
   - `Result` is `PASS` or `PASS_WITH_MAJOR_FINDINGS` → the check passes.
   - `Result` is `FAIL`:
     ```
     /sparkle:verify found Blocker findings for <slug>. [PHASE GATE FAILED]
     Report: .sparkle/e2e/e2e-<slug>.md
     Fix: run /sparkle:build <slug> to fix them, then /sparkle:verify <slug> again.
     ```
     **STOP** — do not proceed.
   - No report: ask the script whether the approved graph dropped `verify` for this task:
     `bash ${CLAUDE_PLUGIN_ROOT}/scripts/step-dropped.sh . <slug> verify "$(git rev-parse <branch>)"`. Exit 0 → the check passes; it printed the reason, so print
     `Verify dropped for <slug>: <reason>` and the close-out shows it. Exit 1 → fall through to
     the failure below, and print any `step-dropped:` line it wrote (no `origin/HEAD`: its fix
     is `git remote set-head origin --auto`). The script reads Scout's graph (the metadata
     branch named on `origin/HEAD`, then the `sparkle/admin` tip), never the branch tip
     or a line in the task file. A dropped `verify`
     makes `scripts/scout-graph-check.sh` print `approval  required`, so a human approved the
     reason; no agent adds one to get past this gate.
   - Neither:
     ```
     <slug> has no verify report, and verify is a required step. [PHASE GATE FAILED]
     Fix: run /sparkle:verify <slug>, or have Scout's graph drop verify for this change (a docs-only change has nothing to run).
     ```
     To drop it, add `verify: <one-line reason>` to the task's `dropped` list in
     .sparkle/roadmap/<feat-slug>.md (and take `verify` out of its `steps`), and get the graph
     approved (Scout's approval, `context/scout.md` § Approval).
     **STOP** — do not proceed.

---

## Phase Gate: /sparkle:c4

**Runs at**: the phase gate (`${CLAUDE_PLUGIN_ROOT}/context/preflight.md`)

**Checks** (hard blocks — STOP with the error block if any fail):

1. **Sparkle initialized**
   - Use **Glob** for `.sparkle/sparkle-config.md`
   - If NOT found:
     ```
     /sparkle:c4 needs an initialized Sparkle, and .sparkle/sparkle-config.md is not there. [PHASE GATE FAILED]
     Fix: run /sparkle:ignite.
     ```
     **STOP** — do not proceed.

2. **Argument validity**
   - If `--refresh-from <level>` was passed: value is one of `code`, `component`, `container`, `context`. Otherwise STOP with:
     `--refresh-from takes code, component, container or context. [PHASE GATE FAILED]` and
     `Fix: run /sparkle:c4 --refresh-from <one of those>`.
   - If `--max-parallel-walkers N` was passed: N is an integer in `[1, 10]`. Otherwise STOP with:
     `--max-parallel-walkers takes a whole number from 1 to 10. [PHASE GATE FAILED]` and
     `Fix: run /sparkle:c4 --max-parallel-walkers <1 to 10>`.
   - If both `--levels` and `--refresh-from` were passed: STOP with:
     `--levels and --refresh-from cannot be used together. [PHASE GATE FAILED]` and
     `Fix: run /sparkle:c4 again with only one of them.`

3. **Scope path exists** (only when `--scope <path>` is passed)
   - Use **Glob** to confirm `<path>` exists in the repo
   - If NOT found:
     ```
     The --scope path "<path>" does not exist. [PHASE GATE FAILED]
     Fix: run /sparkle:c4 --scope <a path from the repo root that holds source files>
     ```
     **STOP** — do not proceed.

4. **Source files exist in scope** (skipped when `--dry-run` is set)
   - Use **Glob** with common source patterns within the scope (or repo root if no `--scope`): `**/*.{ts,tsx,js,jsx,py,go,rs,java,kt,rb,php,cs,swift,scala,clj,ex,erl,c,cpp,h,hpp}`
   - Apply default exclusions: `node_modules/`, `.git/`, `vendor/`, `build/`, `dist/`, `.venv/`, `venv/`, `__pycache__/`, `target/`, `.next/`, `.nuxt/`, `coverage/`, `.cache/`
   - If 0 source files found:
     ```
     /sparkle:c4 documents source code, and it found no source files in scope. [PHASE GATE FAILED]
     Fix: run /sparkle:c4 --scope <a directory with code>
     ```
     **STOP** — do not proceed.

5. **Manifest integrity** (only when `.sparkle/c4/c4-manifest.md` exists)
   - **Read** the manifest header. It contains `## Run Metadata` and `## Counters` sections; the later steps read them.
   - If the manifest is malformed (missing required sections, unparseable):
     ```
     .sparkle/c4/c4-manifest.md is corrupt or malformed. [PHASE GATE FAILED]
     Fix: restore it from git history if it was hand-edited, or delete .sparkle/c4/ and run /sparkle:c4 again to rebuild it.
     ```
     **STOP** — do not proceed.
