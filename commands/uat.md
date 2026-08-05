---
description: Browser-based User Acceptance Testing — walks a documented user journey, emits findings, generates an E2E spec on PASS
---

# SPARKLE-UAT Command — Agentic User Acceptance Testing

Drives a real Chromium instance (via Claude-in-Chrome MCP) through a documented user journey under a specific persona. Emits a categorized findings report and, on PASS, a framework-agnostic E2E test specification that `/sparkle:build` implements.

This is a validation phase, not a phase-completion milestone. UAT is advisory — `/sparkle:archive` proceeds regardless of UAT status (teams that want UAT-as-gate enforce it via external CI).

## Context Line (always first)

Before any other output, print the one-line context header per
`${CLAUDE_PLUGIN_ROOT}/context/context-line.md`:

```
[<repo> · <branch>[ (Phase X/Y)] · → <promotion chain> · <N> in-flight by team]
```

Computing the line must never block the command — on any error, print the
short form `[<repo> · <branch>]` and continue.

---

## Architecture Overview

```
/sparkle:uat (Orchestrator — Sonnet)
    │
    ├─ Step 0    Parse args + resolve journey source
    ├─ Step 0.1  Resumption check (read tasks/<slug>.md Execution State from the task's branch tip)
    ├─ Step 0.2  Phase gates (hard blocks — load phase-gates.md)
    ├─ Step 1    Load all inputs (journey, uat-config, ux-patterns, etc.)
    ├─ Step 2    Bootstrap browser session (tabs_context_mcp, capability probe)
    │
    ├─ Step 3    Dispatch walker agents (Sonnet) per section, grouped by persona
    │            ├─ happy:     serial walker
    │            ├─ mobile:    parallel walker (mobile viewport)
    │            ├─ negatives: one walker per negative path (parallel where same-persona)
    │            └─ errors:    one walker per error scenario (parallel where same-persona)
    │
    ├─ Step 4    Spawn Synthesizer agent (Sonnet) — strips walker reasoning,
    │            applies evidence gate, dedupes, severity rubric, ux conformance
    │
    ├─ Step 5    Decision gate
    │            ├─ Required > 0 → STOP, direct user to /sparkle:build
    │            └─ Required == 0 → proceed to Step 6
    │
    ├─ Step 6    Spawn E2E Spec Writer agent (Haiku) — framework-agnostic spec
    ├─ Step 7    Git commit UAT artifacts
    └─ Step 8    Report completion (do NOT auto-invoke /sparkle:build)
```

## Memory Bank Integration

**Reads from:**
- `memory-bank/tasks/<slug>.md` — task → journey resolution; execution state. Read from the task's branch tip: `git show feature/<slug>:memory-bank/tasks/<slug>.md`
- `memory-bank/roadmap/<feat-slug>.md` — feature → journey resolution. Resolve the task's `feature:` frontmatter, then `git show <metadata_branch>:memory-bank/roadmap/<feat-slug>.md` (`metadata_branch` from `memory-bank/projectConfig.md`)
- `memory-bank/creative/<slug>-*-user-journey.md` — primary journey location (creative-user-journey-agent output)
- `memory-bank/e2e-journeys/<journey-id>.md` — secondary journey location (cross-task / persistent journeys)
- `memory-bank/projectConfig.md` — `## UAT` section (default_sections, default_skip_ux_check, etc.)
- `memory-bank/uat-config.md` — base URL, persona map, auth, isolation strategy
- `memory-bank/ux-patterns.md` — UX consistency rules
- `memory-bank/productBrief.md` — personas, NFRs
- `memory-bank/systemPatterns.md` — architectural context (cross-check only)
- `memory-bank/techContext.md` — detected E2E framework for spec writer
- `memory-bank/uat/artifacts/<prior-run-id>/walker-<section>.json` — prior-run selector cache
- `.auth/<persona>.json` — pre-captured auth tokens (token mode)

**Creates:**
- `memory-bank/uat/uat-<slug>.md` — UAT report (task-scoped)
- `memory-bank/uat/uat-<journey-id>-<YYYYMMDD-HHMM>.md` — UAT report (journey-scoped)
- `memory-bank/uat/spec-<slug>-e2e.md` — E2E spec (on PASS, task-scoped)
- `memory-bank/uat/spec-<journey-id>-<YYYYMMDD-HHMM>-e2e.md` — E2E spec (on PASS, journey-scoped)
- `memory-bank/uat/artifacts/<run-id>/*.png` and `*.gif` — screenshots, GIFs

**Updates:**
- `memory-bank/tasks/<slug>.md` — UAT status + report link; Execution State; resumption markers. Status lives in the task file only, committed to the task's feature branch (no separate registry in v2)

**Never touches:**
- `e2e/` (project E2E test directories) — `/sparkle:build` writes runnable tests
- `agent-rules/_learned/` — UAT findings are not pattern-extraction targets

## Critical Rules

1. **NO PROD UAT** — refuse to run against any environment in `uat-config.md` with `name: prod`. There is no override flag.
2. **EVIDENCE GATE** — every emitted finding must reference at least one of `{screenshot, console_message, network_request, dom_snapshot, axe_violation}`. The synthesizer drops empty-evidence findings.
3. **LOW-CONFIDENCE CAP** — findings with `confidence: low` are capped at `severity: Recommended`. Speculative findings cannot fail UAT.
4. **NO AUTO-INVOCATION** — on PASS, do NOT auto-invoke `/sparkle:build`. Report and exit; the user drives the next step.
5. **DO NOT TRIGGER NATIVE BROWSER DIALOGS** — `window.alert/confirm/prompt` lock the MCP session. Walkers must detect these affordances and emit a Required finding instead.
6. **SAME-PERSONA-ONLY isolation by default** — walkers under different personas serialize (cookie jar collision risk). Auto-strategy probes for incognito and falls back; full incognito is reserved for a future Claude-in-Chrome release.
7. **STATE TRACKING** — update the `## Execution State` section of `tasks/<slug>.md` at the START and END of every step (when a task slug is provided). These edits happen in the active feature-branch checkout and are committed to the task's feature branch.

## Orchestration Workflow

### Step 0: Parse Args + Resolve Journey

**Arguments**: `$ARGUMENTS`

```
IF $ARGUMENTS is empty:
    STOP with: "Usage: /sparkle:uat <slug | journey-id> [--sections csv] [--skip-ux-check] [--max-tabs N] [--persona-override role=email,...]"
```

Parse:
- Positional: a task `<slug>` OR a journey-id (e.g., `18-admin-comms-workshops`).
- `--sections csv` — defaults resolved per §4.1 below
- `--skip-ux-check` flag
- `--max-tabs N` — overrides `uat-config.md` `max_parallel_tabs`
- `--persona-override role=email[,role=email...]` — overrides persona map for this run

**Default sections resolution** (in order of precedence):
1. Explicit `--sections` flag value
2. `memory-bank/projectConfig.md` → `## UAT` → `default_sections`
3. Built-in fallback: `happy,mobile`

**Section vocabulary**:
- `happy` — primary user flow, serial by design
- `mobile` — mobile viewport check (defaults to 375×667 iPhone SE; configurable in `uat-config.md`)
- `negatives` — all "Negative / Access-Denied Paths" from journey
- `errors` — all "Error Scenarios" from journey
- `all` — convenience for `happy,mobile,negatives,errors`

Validate sections are in the vocabulary; unknown values STOP with usage error.

**Journey resolution order**:
1. `--journey <id>` flag → look in `memory-bank/e2e-journeys/<id>.md` (use **Glob**); else error
2. Positional task `<slug>`:
   a. Read the task file from the task's branch tip: `git show feature/<slug>:memory-bank/tasks/<slug>.md`; if it references a journey doc by path, use that path
   b. Otherwise, **Glob** `memory-bank/creative/<slug>-*-user-journey.md` — if exactly one match, use it
   c. Otherwise, resolve the task's `feature:` frontmatter and read `git show <metadata_branch>:memory-bank/roadmap/<feat-slug>.md`, then check `memory-bank/e2e-journeys/<feature-slug>.md` (**Glob**)
   d. Otherwise: STOP with creation instructions (run `/sparkle:creative` for task-scoped journey, or hand-author in `e2e-journeys/`)
3. Positional value matches `^\d+-` → treat as journey-id; **Glob** `memory-bank/e2e-journeys/<id>.md`. Anything else is treated as a task slug per step 2; if no in-flight branch or task file exists for it, fall back to the `e2e-journeys/` lookup before erroring

Set `mode = task | journey` for downstream artifact naming.

---

### Step 0.1: Resumption Check

If `mode == task`, read the `memory-bank/tasks/<slug>.md` Execution State section from the task's branch tip (`git show feature/<slug>:memory-bank/tasks/<slug>.md`). Otherwise, **Glob** for the most recent `memory-bank/uat/artifacts/<run-id>/runlog.json` matching the journey id and read it.

**Resumption decision tree**:
```
IF Execution State / runlog shows Build Status: RUNNING AND Current Phase: UAT:
    ├─> READ all artifacts under memory-bank/uat/artifacts/<run-id>/
    ├─> IDENTIFY which walkers completed (walker-<section>.json exists) vs not
    ├─> UPDATE Execution State with "RESUMING" note
    ├─> SKIP completed walkers (re-aggregate their JSON); re-dispatch the incomplete ones
    └─> CONTINUE from first incomplete step
    # Dispatch is synchronous (context/subagent-dispatch.md): no walker/synthesizer/
    # spec-writer is left "RUNNING" across a resume — the crash killed it. Do NOT hold
    # agent IDs or TaskOutput-poll; a walker is done iff its JSON exists, else re-dispatch.
ELSE:
    ├─> NEW run: assign run_id = <ISO-8601 short uuid>
    ├─> INITIALIZE Execution State (when mode == task)
    └─> PROCEED to Step 0.2
```

**If Resuming**:
- Log: `🔄 RESUMING UAT RUN <run-id>`
- Verify completed-walker JSON files exist; if missing, mark that walker incomplete and re-dispatch

**If Starting New**:
- Log: `▶️  STARTING UAT RUN <run-id>`
- Initialize Execution State

---

### Step 0.2: Phase Gates (MANDATORY)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/phase-gates.md` — execute the **Phase Gate: /sparkle:uat** section.

Hard blocks. If any check fails, STOP with the error. The gate covers:

1. Journey file exists (creative or e2e-journeys path resolved)
2. `memory-bank/uat-config.md` exists (else: "Run /sparkle:uat-init")
3. `memory-bank/ux-patterns.md` exists (skipped if `--skip-ux-check`)
3.1. ux-patterns.md cross-file duplication soft-warning (non-blocking — injects a Recommended finding)
4. Claude-in-Chrome MCP reachable (`tabs_context_mcp` ping with 10s timeout)
5. Isolation strategy feasibility (only when `incognito` is the configured strategy)
6. Task readiness (only when a task slug is provided): status must be `BUILD_COMPLETE`, `UAT_FAIL`, `UAT_PASS`, or `REFLECTION_COMPLETE`

---

### Step 1: Load All Inputs

Read into orchestrator context:
- The resolved journey doc — parse sections (happy / mobile / negatives / errors) and per-section: steps, Verify checklist, Cleanup, Actor (persona role per step)
- `uat-config.md` — base URL for the resolved environment (default from `projectConfig.md` `default_environment`, fallback to first env marked `Default: yes`)
- `ux-patterns.md` (skip if `--skip-ux-check`)
- `productBrief.md` Key Personas section
- `systemPatterns.md` (light pass for cross-references)
- `techContext.md` — extract E2E framework for spec writer use
- All of `memory-bank/uat/artifacts/<prior-run-id>/walker-*.json` for selector cache (when re-running)

When `mode == task`, update Execution State: `Build Status: RUNNING, Current Phase: UAT, Current Step: Step 1 - Load Inputs - COMPLETE`.

---

### Step 2: Bootstrap Browser Session

Use `mcp__claude-in-chrome__tabs_context_mcp` to inventory current tabs (per the Claude-in-Chrome session-startup rule).

**Capability probe** — once per run:
- Inspect `tabs_create_mcp` schema for an `incognito` parameter
- If absent: `incognito_supported = false`
- Resolve `isolation_strategy`:
  - `auto` → `incognito_supported ? "incognito" : "same-persona-only"`
  - `same-persona-only` → as declared
  - `incognito` → if `incognito_supported == false`, the phase gate already STOPPED — should not reach here

Open a new tab via `tabs_create_mcp`; navigate to the resolved base URL; confirm reachability (200 on `/healthz`, root path, or any URL that does not redirect to a 5xx). Record the warm-up tab id.

If unreachable after one retry, emit a Required pseudo-finding ("UAT infrastructure failure: base URL unreachable") and STOP.

---

### Step 3: Dispatch Walker Agents (Persona-Grouped)

**Build the walker plan**:

For each section the user requested, create one walker job:
- `happy` → 1 job, persona resolved from journey's primary actor
- `mobile` → 1 job, persona resolved from journey's primary actor (or whoever the journey's mobile section names)
- `negatives` → N jobs, one per "Negative / Access-Denied Paths" entry; persona per entry
- `errors` → N jobs, one per "Error Scenarios" entry; persona per entry (often shared)

**Persona resolution per job** (precedence per §6.3):
1. `--persona-override` flag value matching this job's role
2. Journey's "Test Accounts Used" table (if it maps role → email directly)
3. `uat-config.md` persona-map for this role
4. STOP with: "Cannot resolve persona for role=<role>. Add to uat-config.md or use --persona-override."

**Group walker jobs by resolved persona**. Within a persona group, walkers run in parallel up to `max_parallel_tabs`. Across persona groups, walkers serialize.

**Cookie/storage reset between persona groups** (mandatory):
1. In a persisting tab, `mcp__claude-in-chrome__javascript_tool`: `localStorage.clear(); sessionStorage.clear();`
2. Navigate to base URL + `logout_url` from `uat-config.md` (or issue `document.cookie` clears for each name in `auth_cookies_to_clear`)
3. Verify logout by re-navigating to a protected route and confirming redirect to login

If reset fails (no logout URL configured AND cookies persist), emit a Required finding and STOP.

**Dispatch**:

**Dispatch convention (P0-3)**: order every agent prompt in this command
stable-prefix-first (methodology pointer + output format = byte-stable cacheable
prefix), variable per-dispatch data (section, role, run metadata) LAST, per
`${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`.

For each walker job, use the **Task tool** with `subagent_type: "general-purpose"`, `model: "sonnet"`, `run_in_background: false` (synchronous — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`), `description: "UAT walker for <section> as <role>"`. The prompt MUST include:

1. The walker's full methodology — read from `${CLAUDE_PLUGIN_ROOT}/agents/uat-walker-agent.md`
2. The section subset of the journey doc (parsed step list, Verify checklist, Cleanup)
3. Resolved persona role + test account email + auth reference
4. `uat-config.md` content snapshot (base URL, viewport for this walker, auth strategy, default timeout)
5. `ux-patterns.md` content (when `--skip-ux-check` is not set)
6. Run-scoped artifact output directory: `memory-bank/uat/artifacts/<run-id>/`
7. Section name prefix for artifacts (e.g., `happy`, `mobile`, `negatives-ceo`)
8. Prior-run selector cache path when applicable

**Parallelism** (foreground-concurrent — `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
- Within a persona group: dispatch all walkers in ONE assistant message with multiple Task calls, **each `run_in_background: false`**. They run concurrently and all return in that turn — read each walker's result directly (no notifications, no polling). Walkers write distinct `walker-<section>.json` artifacts, so their writes don't collide.
- Between persona groups: serialize — the previous group's calls have already returned (they blocked), so run reset, then dispatch group N+1.

**Update Execution State** (when `mode == task`) at each dispatch and on each walker completion (no agent IDs to track — dispatch is synchronous).

**Per walker completion**:
- Verify `walker-<section>.json` exists at the expected path; if missing, mark that walker FAILED (synthesis still runs with available data)
- Strip `walker_reasoning` / `narrative_thoughts` and any free-text "thought" keys before saving stripped copies under `memory-bank/uat/artifacts/<run-id>/walker-<section>.stripped.json` for the synthesizer

**Walker failure handling**:
- If a walker errors out mid-run, capture the partial JSON it wrote, mark INCOMPLETE in Execution State, and continue with remaining walkers
- If ALL walkers in a section fail, emit a Required pseudo-finding ("Walker agent crashed for section: <section>") and continue to synthesis with whatever succeeded

---

### Step 4: Spawn Synthesizer Agent

Use **Task tool** with `subagent_type: "general-purpose"`, `model: "sonnet"`, `run_in_background: false` (synchronous), `description: "UAT synthesis for run <run-id>"`. The prompt MUST include:

1. The synthesizer's full methodology — read from `${CLAUDE_PLUGIN_ROOT}/agents/uat-synthesizer-agent.md`
2. Paths to all `walker-<section>.stripped.json` files (NOT the originals — the stripped variants)
3. The journey doc path
4. `ux-patterns.md` content + a content hash (sha-256 of the file contents at run time, recorded in the report header)
5. `productBrief.md` content
6. Run metadata: run_id, journey id, task slug (if applicable), feature slug (if applicable), environment base URL, plugin version, ISO 8601 timestamp, sections walked
7. Output paths:
   - Report: `memory-bank/uat/uat-<slug>.md` or `memory-bank/uat/uat-<journey-id>-<YYYYMMDD-HHMM>.md`
   - Artifacts directory (read-only for synthesizer): `memory-bank/uat/artifacts/<run-id>/`

The dispatch blocks and returns the synthesizer's result — parse its `SYNTHESIZER STATUS` line and counts from that return (no polling).

---

### Step 5: Decision Gate on Required Findings

```
IF Required count > 0:
    ├─> Update Execution State (when mode == task):
    │     Build Status: IDLE
    │     Current Phase: UAT (FAIL)
    │     Can Resume: NO
    ├─> Update tasks/<slug>.md header Status to UAT_FAIL (when mode == task) — status lives in the task file only, committed to the task's feature branch
    ├─> Skip Step 6 (no E2E spec on FAIL)
    └─> Proceed to Step 7 (commit) and Step 8 (report)

IF Required count == 0:
    └─> Proceed to Step 6
```

---

### Step 6: Spawn E2E Spec Writer Agent (PASS only)

Use **Task tool** with `subagent_type: "general-purpose"`, `model: "haiku"`, `run_in_background: false` (synchronous), `description: "E2E spec writer for run <run-id>"`. The prompt MUST include:

1. The spec writer's full methodology — read from `${CLAUDE_PLUGIN_ROOT}/agents/uat-e2e-spec-writer-agent.md`
2. The journey doc path
3. Paths to all walker output JSONs (you may pass the unstripped originals here — spec writer needs `confirmed_selectors` and `observed_waits`, not findings)
4. `techContext.md` content (for framework detection)
5. Run metadata
6. Output path:
   - `memory-bank/uat/spec-<slug>-e2e.md` or `memory-bank/uat/spec-<journey-id>-<YYYYMMDD-HHMM>-e2e.md`

The dispatch blocks and returns — then verify the spec file exists.

When `mode == task`:
- Update tasks/<slug>.md header Status to `UAT_PASS` (status lives in the task file only, committed to the task's feature branch)
- Update Execution State: Build Status IDLE, Current Phase UAT (PASS), Can Resume NO

---

### Step 7: Git Commit UAT Artifacts

**Pre-commit checks**:
- Verify `.auth/` is in `.gitignore` (use **Grep**); if not, refuse to commit and warn the user
- Read `projectConfig.md` `## UAT` `artifact_git_policy` (default: `ignore`)

**Commit composition**:
- Always include: `memory-bank/uat/uat-*.md` (the report), `memory-bank/uat/spec-*-e2e.md` (the spec, if produced)
- When `mode == task`: include the task file (`memory-bank/tasks/<slug>.md`) Execution State + Status updates, committed to the task's feature branch
- When `artifact_git_policy: commit`: also include `memory-bank/uat/artifacts/<run-id>/`
- When `artifact_git_policy: ignore` (default): exclude artifacts; user keeps them locally

Use the project's standard commit message convention. Suggested format:

```
uat: <slug> run <run-id> — <PASS | PASS_WITH_RECOMMENDATIONS | FAIL>

Required=N Recommended=N Optional=N
Sections walked: <list>
```

If the project uses a worktree (per `tasks/<slug>.md` `**Worktree**` field), commit there. Otherwise commit at repo root.

Do NOT push. Pushing happens during `/sparkle:archive` (or per the team's convention).

---

### Step 8: Report Completion

Display to the user:

**On FAIL (Required > 0)**:
```
✗ UAT FAIL — <slug> (run <run-id>)

Counts: Required=N Recommended=N Optional=N
Confidence: high=N medium=N low=N

Required findings detected. Do NOT proceed to E2E spec generation yet.

Report: memory-bank/uat/uat-<id>.md

Recommended next step:
  /sparkle:build <slug>

Feed this report path to the build cycle:
  memory-bank/uat/uat-<id>.md

After the build, re-run /sparkle:uat to validate the fixes.
```

**On PASS / PASS_WITH_RECOMMENDATIONS**:
```
✓ UAT <PASS | PASS_WITH_RECOMMENDATIONS> — <slug> (run <run-id>)

Counts: Required=0 Recommended=N Optional=N

Report: memory-bank/uat/uat-<id>.md
E2E Spec: memory-bank/uat/spec-<id>-e2e.md (Target: <framework>)

Recommended next step:
  /sparkle:build <slug>

This will implement the E2E spec using the project's existing test-writer
agent + the detected framework (<framework>). The spec is framework-agnostic
so the build can target the right harness.

Do NOT auto-invoke /sparkle:build. The user drives the next step.
```

---

## Error Handling

| Situation                                                          | Behavior                                                                                                |
|--------------------------------------------------------------------|---------------------------------------------------------------------------------------------------------|
| Claude-in-Chrome MCP unreachable mid-run                           | Emit Required finding "UAT infrastructure failure"; pause execution; offer resume after user reconnects |
| Auth token expired in `token` mode                                 | Auto-fallback to `login` if `token+fallback`; else emit Required finding and stop                       |
| Journey step references selector that doesn't exist                | Walker emits Required finding with actual DOM snapshot; continue to next step                           |
| Walker triggers `window.alert/confirm` (should be prevented)       | Walker session locks — emit Required finding, flush partial results, terminate that walker's tab        |
| Parallel walker conflicts (data seeded by walker A visible to B)   | Journey doc must declare data isolation; if not, synthesizer flags as Journey Doc issue                 |
| No Required findings but 50+ Recommended findings                  | Result remains PASS_WITH_RECOMMENDATIONS; synthesizer surfaces "high noise" warning                     |
| Journey file not found                                             | Phase gate STOPs with creation instructions                                                             |
| `ux-patterns.md` empty / placeholder                               | Synthesizer skips conformance pass, emits Recommended finding; does NOT block PASS                      |
| Multiple journeys for same task                                    | STOP and prompt user; user re-invokes with `--journey <id>` to disambiguate                             |
| Walker JSON missing reasoning fields after orchestrator strip      | Synthesizer logs warning and proceeds (no impact)                                                       |

---

## Security Considerations

- **Credentials**: UAT reads `.auth/*.json` and environment variables. The credential vault MUST be in `.gitignore` (verified at Step 7). The spec must never commit token contents — only paths.
- **Screenshots**: May contain test-account PII. Artifacts are gitignored by default (`artifact_git_policy: ignore`); teams that want them committed opt in explicitly.
- **Persona override**: When the supplied address doesn't match the project's documented test-account pattern, warn the user before proceeding.
- **No prod UAT**: refuse environments where `name: prod` is set. There is no override flag.
- **Console log scraping**: walker `read_console_messages` calls MUST be pattern-filtered. Unfiltered console output can leak unrelated logs into the report.

---

## Observability

Per Sparkle observability standards:

- Each walker emits structured JSON to `.claude-logs/uat-<run-id>-walker-<section>.log`
- Synthesizer log: `.claude-logs/uat-<run-id>-synth.log`
- E2E Spec Writer log: `.claude-logs/uat-<run-id>-spec.log`
- Each entry includes: `runId`, `section`, `stepNumber`, `persona`, `traceId` (W3C)
- `.claude-logs/` is cleaned at the end of `/sparkle:archive` (existing Sparkle behavior)

---

## Workflow Integration

Per-complexity recommended placement:

| Complexity | Workflow with UAT                                                                                                                  |
|------------|------------------------------------------------------------------------------------------------------------------------------------|
| Level 1    | `/sparkle:task` → `/sparkle:build` → (optional) `/sparkle:uat` → `/sparkle:archive`                                                    |
| Level 2    | `/sparkle:roadmap feature create` → `/sparkle:plan` → `/sparkle:build` → (recommended) `/sparkle:uat` → (optional) `/sparkle:reflect` → `/sparkle:archive` |
| Level 3    | `/sparkle:roadmap` → `/sparkle:plan` → `/sparkle:creative` → `/sparkle:build` → **`/sparkle:uat`** → `/sparkle:build` (E2E impl) → `/sparkle:reflect` → `/sparkle:archive` |
| Level 4    | Same as Level 3, with UAT **strongly recommended**                                                                                 |

**UAT FAIL → Build**: User invokes `/sparkle:build <slug>`. Build reads the report and treats Required findings as task work. Re-run `/sparkle:uat` after build completes.

**UAT PASS → Build (E2E implementation)**: User invokes `/sparkle:build <slug>`. Build reads the spec and implements it as runnable E2E tests using the project's existing test-writer agent + detected framework.

**Neither path is auto-invoked by `/sparkle:uat`.** Report and exit; user drives next.

`/sparkle:archive` does NOT depend on UAT — it proceeds on `REFLECTION_COMPLETE` regardless of UAT status (advisory). Teams that want UAT-as-gate enforce it via external CI or by setting `uat_required_for_archive: true` in `projectConfig.md` (soft warning in v1.8).

---

## Usage

```
/sparkle:uat add-newsletter-distribution           # task-scoped; resolves journey from task or feature
/sparkle:uat 18-admin-comms-workshops              # journey-id direct
/sparkle:uat add-newsletter-distribution --sections happy,mobile   # explicit sections
/sparkle:uat add-newsletter-distribution --sections all            # full walkthrough (~12-16 min)
/sparkle:uat add-newsletter-distribution --sections errors         # only error scenarios
/sparkle:uat --skip-ux-check                       # bypass ux-patterns.md gate (first-time setup)
/sparkle:uat add-newsletter-distribution --persona-override admin=test@example.com,ceo=ceo@example.com
```

---

## Phase Status Values

UAT extends Sparkle's task-status vocabulary:

| Status                | Meaning                                                                |
|-----------------------|------------------------------------------------------------------------|
| `BUILD_COMPLETE`      | All implementation phases done, ready for UAT                          |
| `UAT_FAIL`            | UAT completed with Required findings; needs another build cycle        |
| `UAT_PASS`            | UAT completed with no Required findings; E2E spec ready to implement   |
| `REFLECTION_COMPLETE` | Reflection doc written; ready for archive                              |

In-flight tracking lives in the Execution State block; the task file's header `Status` only flips at run-finish.

---

## Next Steps

After `/sparkle:uat`:
- **FAIL**: `/sparkle:build <slug>` to address Required findings, then re-run `/sparkle:uat`
- **PASS**: `/sparkle:build <slug>` to implement the E2E spec
- Then continue with `/sparkle:reflect` (optional Level 1-3, mandatory Level 4) and `/sparkle:archive`