# Phase Gate: /sparkle:verify uat

Extracted from `context/phase-gates.md` (ROADMAP.md Phase 11): the `/sparkle:verify uat`
gate is the single largest section of that file and only one invocation ever needs it,
so it loads on its own. `context/phase-gates.md` § How to Use This File still governs —
each command loads only the gate its invocation runs.

---

## Phase Gate: /sparkle:verify uat

**Runs at**: `entry.phase-gate` (`${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`)

**Checks** (hard blocks — STOP with the error block if any fail):

1. **Journey file exists**
   - If `--journey <id>` passed: use **Glob** for `.sparkle/e2e-journeys/<id>.md`
   - If a task slug passed: per `/sparkle:verify uat` Step 0 resolution order — check `creative/<slug>-*-user-journey.md`, then `e2e-journeys/<feat-slug>.md`
   - If NOT found:
     ```
     PHASE GATE FAILED: No journey file found for [<slug> | journey-id].

     UAT requires a documented user journey to walk. Searched (in order):
       - .sparkle/creative/<slug>-*-user-journey.md
       - .sparkle/e2e-journeys/<feat-slug>.md

     Resolution:
       - For task-scoped journey: run /sparkle:design <slug>
       - For reusable cross-task journey: hand-author .sparkle/e2e-journeys/<id>.md
     ```
     **STOP** — do not proceed.

2. **`uat-config.md` exists**
   - Use **Glob** for `.sparkle/uat-config.md`
   - If NOT found:
     ```
     PHASE GATE FAILED: .sparkle/uat-config.md not found.

     UAT requires a project-specific config (base URL, persona map, auth strategy).

     Resolution: Run /sparkle:init uat
     ```
     **STOP** — do not proceed.

3. **`ux-patterns.md` exists** (skipped when `--skip-ux-check` flag is set)
   - Use **Glob** for `.sparkle/ux-patterns.md`
   - If NOT found AND `--skip-ux-check` not set:
     ```
     PHASE GATE FAILED: .sparkle/ux-patterns.md not found.

     UAT's UX-conformance synthesizer pass requires a patterns file.

     Resolution options:
       - Run /sparkle:init ux (scaffolds the template + an optional live walk)
       - Hand-author from ${CLAUDE_PLUGIN_ROOT}/templates/ux-patterns-template.md
       - Pass --skip-ux-check to bypass (UX-conformance pass will be skipped)
     ```
     **STOP** — do not proceed.

3.1. **`ux-patterns.md` cross-file duplication soft-warning** (non-blocking)
   - When `ux-patterns.md` is present, scan it for content that appears duplicated from `technology.md` or `standards.md`. Heuristic: identical depth-2 headings, OR bulleted lists whose first 3+ items match items in the other file.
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
       - Change isolation_strategy to "auto" or "same-persona-only" in .sparkle/uat-config.md
       - Upgrade Claude-in-Chrome if a newer release adds incognito support
     ```
     **STOP** — do not proceed.
   - **Note**: `isolation_strategy: auto` NEVER fails this gate; it silently degrades to `same-persona-only` if incognito is unavailable.

6. **Task readiness** (only when a task slug provided, not `--journey <id>`)
   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/scripts/provenance-validator.sh" .sparkle/tasks/<slug>.md --can-enter verify.uat-gate
   ```
   - Exit 1 → print the validator's refusal (it names where the item actually is)
     followed by:
     ```
     PHASE GATE FAILED: <slug> has not been built yet.

     UAT requires a working implementation to walk.

     Resolution: Run /sparkle:build <slug> first.
     ```
     **STOP** — do not proceed.
   - A re-run after a UAT failure passes this check, because `verify.uat-gate`'s
     own `on_fail` edge routes back through the build loop and out again.

7. **No prod environment** (always)
   - Read the resolved environment from `uat-config.md` (per `default_environment` in `sparkle-config.md` UAT section, fallback to first env marked Default)
   - If the environment row's `name` is `prod`:
     ```
     PHASE GATE FAILED: /sparkle:verify uat refuses to run against environments named 'prod'.

     There is no override flag — production UAT must be intentionally invoked
     via a separate command (future work).

     Resolution: Run UAT against dev or staging.
     ```
     **STOP** — do not proceed.
