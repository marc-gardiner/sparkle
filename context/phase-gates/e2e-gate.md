# Phase Gate: /sparkle:verify

Extracted from `context/phase-gates.md`: the `/sparkle:verify`
gate is the single largest section of that file and only one invocation ever needs it,
so it loads on its own. `context/phase-gates.md` § How to Use This File still governs —
each command loads only the gate its invocation runs.

---

## Phase Gate: /sparkle:verify

**Runs at**: the phase gate (`${CLAUDE_PLUGIN_ROOT}/context/preflight.md`)

**Setup files** are `.sparkle/e2e-config.md`, the `## E2E` section of `.sparkle/sparkle-config.md`
and `.sparkle/ux-patterns.md`. Verify sets them up itself, and the setup commits them on the
rolling `sparkle/admin` PR, not on the task's branch
(`${CLAUDE_PLUGIN_ROOT}/context/branch-routing.md`), so a setup file may not be in the task's
working tree yet. Everywhere verify reads one, it takes the first place that has it:

1. the working tree
2. `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" origin/sparkle/admin .sparkle/<file>` (after the preflight's fetch)
3. `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/<file>`

"Exists" below means found in one of those three.

**Checks** (hard blocks — STOP with the error block if any fail):

1. **Journey file exists**
   - If `--journey <id>` passed: use **Glob** for `.sparkle/e2e-journeys/<id>.md`
   - If a task slug passed: per `/sparkle:verify` Step 0 resolution order — check `design/<slug>-*-user-journey.md` (a match that belongs to a longer task slug is not this task's: `${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md` § Journey and design files), then `e2e-journeys/<feat-slug>.md`
   - If NOT found:
     ```
     PHASE GATE FAILED: No journey file found for [<slug> | journey-id].

     E2E requires a documented user journey to run. Searched (in order):
       - .sparkle/design/<slug>-*-user-journey.md
       - .sparkle/e2e-journeys/<feat-slug>.md

     Resolution:
       - For task-scoped journey: run /sparkle:spec <slug>
       - For reusable cross-task journey: hand-author .sparkle/e2e-journeys/<id>.md
     ```
     **STOP** — do not proceed.

2. **`e2e-config.md` exists, or gets set up now**
   - Look it up as above.
   - If found: carry on.
   - If NOT found and someone can be asked: run the setup interview in
     `${CLAUDE_PLUGIN_ROOT}/context/verify/e2e-init.md` now, in this session. It writes the
     file and the `## E2E` section onto the `sparkle/admin` PR. Then carry on with the checks
     below, which read the new file. Do not stop, and do not tell the user to run another command.
   - If NOT found and nobody can be asked (a non-interactive run: a cloud routine or
     `claude -p`; the same test `context/ignite/ignite-flow.md` § Story Complete Spec Gate Offer
     uses): write nothing and print the block in `e2e-init.md` § When nobody can be asked, which
     names each answer still missing. **STOP** — do not proceed.

3. **`ux-patterns.md` exists** (skipped when `--skip-ux-check` is set, or `default_skip_ux_check` is true)
   - Look it up as above.
   - If found: carry on.
   - If NOT found: this is the first run. Do not stop. Set `ux_first_run`: the UX-conformance
     pass is skipped this run (there is nothing to conform to yet) and the report says so, and after
     the run `${CLAUDE_PLUGIN_ROOT}/context/verify/ux-ingest.md` drafts the file from what the
     browser saw, for a human to correct. A hand-written file from
     `${CLAUDE_PLUGIN_ROOT}/templates/ux-patterns-template.md` is also fine; it is simply found.

3.1. **`ux-patterns.md` cross-file duplication soft-warning** (non-blocking)
   - When `ux-patterns.md` is present, scan it for content that appears duplicated from the project's own token and style files (`tailwind.config.*`, `tokens.json`) or from `.sparkle/profile.md`. Heuristic: identical depth-2 headings, OR bulleted lists whose first 3+ items match items in the other file.
   - If duplication detected:
     - Do NOT STOP — soft-warning subcheck.
     - Inject a finding into the synthesizer queue with `severity: Major, confidence: medium, class: ux-consistency, title: "ux-patterns.md duplicates content from <other-file> — replace with reference per cross-file consistency guardrail"`.
     - Log the suspected duplicate sections so the user can address them.

4. **Claude-in-Chrome MCP reachable**
   - Call `mcp__claude-in-chrome__tabs_context_mcp` (load via `ToolSearch` with `select:mcp__claude-in-chrome__tabs_context_mcp` first); must succeed within 10s
   - If unreachable:
     ```
     PHASE GATE FAILED: Claude-in-Chrome MCP plugin is not responding.

     Confirm the Chrome extension is installed and connected, then retry.
     ```
     **STOP** — do not proceed.

5. **Isolation strategy feasibility** (only when `e2e-config.md` sets `isolation_strategy: incognito`)
   - Probe incognito support: inspect the `tabs_create_mcp` tool schema for an incognito parameter, or attempt a trial incognito-tab creation
   - If unsupported:
     ```
     PHASE GATE FAILED: Claude-in-Chrome does not currently expose incognito tab creation.

     Resolution options:
       - Change isolation_strategy to "auto" or "same-persona-only" in .sparkle/e2e-config.md
       - Upgrade Claude-in-Chrome if a newer release adds incognito support
     ```
     **STOP** — do not proceed.
   - **Note**: `isolation_strategy: auto` does not fail this gate; it silently degrades to `same-persona-only` if incognito is unavailable.

6. **Task readiness** (only when a task slug provided, not `--journey <id>`)
   - The same check as the reflect gate (`${CLAUDE_PLUGIN_ROOT}/context/phase-gates.md`
     § Phase Gate: /sparkle:reflect, check 1): for a spec task, every phase built with
     its evidence and an approved gate —
     ```bash
     TASKDIR=$(mktemp -d "${TMPDIR:-/tmp}/sparkle-e2e.XXXXXX")   # the file is named <slug>.md: scripts read the slug from it
     TASK="$TASKDIR/<slug>.md"
     bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <branch> .sparkle/tasks/<slug>.md > "$TASK" || { rm -f "$TASK"; exit 1; }
     bash "${CLAUDE_PLUGIN_ROOT}/scripts/phase-approval-check.sh" "$TASK" --all-built
     ```
     and for a task that drops `spec` (no Implementation Roadmap), a commit on `<branch>` that
     changes something outside `.sparkle/`.
   - On a failure → print the script's output (or "no commit on <branch> changes
     anything outside .sparkle/") followed by:
     ```
     PHASE GATE FAILED: <slug> has not been built yet.

     E2E requires a working implementation to run.

     Resolution: Run /sparkle:build <slug> first.
     ```
     **STOP** — do not proceed.
   - A re-run after an E2E failure passes this check: the phases stay built and
     approved, and the fix lands as another commit on the branch.

7. **No prod environment** (always)
   - Read the resolved environment from `e2e-config.md` (looked up as above; per `default_environment` in `sparkle-config.md`'s `## E2E` section; no such section or key means the first env marked Default)
   - If the environment row's `name` is `prod`:
     ```
     PHASE GATE FAILED: /sparkle:verify refuses to run against environments named 'prod'.

     There is no override flag — production E2E must be intentionally invoked
     via a separate command (future work).

     Resolution: Run E2E against dev or staging.
     ```
     **STOP** — do not proceed.
