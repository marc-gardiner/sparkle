# Specification: `/sparkle-uat` — Browser-Based User Acceptance Testing

**Status**: Refined Draft for sparkle (Sparkle) plugin
**Date**: 2026-04-27
**Author**: Prototyped in `sparkle-ai-assessment`; intended for upstream Sparkle inclusion
**Target plugin version**: sparkle v1.8.0
**Refinement basis**: Research synthesis 2026-04-24 — see `docs/uat-research-synthesis.md` (forthcoming) for the comparative analysis of Browser-use, Stagehand, Skyvern, Playwright Test Agents, axe-core, Chromatic/Percy, and academic benchmarks (WebVoyager, WAREX, BrowserArena) that informed this revision.

## v1.8.0 Scope (Option B)

This v1.8.0 ships:
- `/sparkle-uat` — full per this spec
- `/sparkle-uat-init` — full per this spec
- `/sparkle-ux-ingest` — **stub only** (scaffolds template + single-source live-walk via UAT walker reuse)

Deferred to v1.9 (see §18 Roadmap Items):
- Robust `/sparkle-ux-ingest` with multi-source ingestion (Figma + Storybook + design docs + live walk), conflict resolution, and a user-interview loop for ambiguity/gap resolution
- Healer companion agent (drift remediation when generated E2E tests fail)
- Visual-diff layer (Chromatic/Percy/Lost Pixel adjacent)
- Playwright Test Agents Generator handoff (when project techContext is Playwright)

**Cross-cutting guardrail (§11.5)**: `ux-patterns.md` MUST NOT duplicate content already documented in `techContext.md`, `systemPatterns.md`, or `productBrief.md` — it must reference them. Applies to v1.8 and forward; enforced by agent prompts, the synthesizer's conformance pass, the `/sparkle-uat` phase gate, and the template scaffolding.

---

## 1. Summary

`/sparkle-uat` is a new Sparkle command that performs **agentic user acceptance testing** by driving a real Chromium instance (via the Claude-in-Chrome MCP plugin) through a documented user journey, taking on the persona of a real user. It produces a categorized findings report and, on PASS, generates a framework-agnostic end-to-end (E2E) test specification that the standard `/sparkle-build` cycle can implement.

This spec also defines two companion commands:

- **`/sparkle-uat-init`** — project-specific interview that populates `memory-bank/uat-config.md` (base URL, auth strategy, credential vault, persona-role → test-account map, viewport presets).
- **`/sparkle-ux-ingest`** — produces and maintains `memory-bank/ux-patterns.md`, the UX-consistency source of truth used by `/sparkle-uat`. **v1.8.0 ships a stub** (template scaffold + single-source live-walk only); the full multi-source design with user-interview disambiguation is a v1.9 roadmap item (see §18).

---

## 2. Motivation

Feature implementations that pass unit + integration tests routinely fail in three ways that only become visible when a human drives the flow:

1. **Acceptance drift** — the journey completes, but a step produces output that doesn't actually satisfy the acceptance criterion (wrong copy, wrong ordering, resolved-token strings that still contain `{{…}}`, etc.).
2. **UX inconsistency** — the feature works but uses patterns that clash with the rest of the app (drawer where the app uses modals, tabs where the app uses sections, non-standard confirmation dialogs).
3. **Visual / flow regressions** — layout breaks at mobile viewport, primary action is below the fold, empty states are missing, loading states flash raw JSON.

Agent logs from `sparkle-ai-assessment` show that we have been catching these issues organically by having Claude log into the dev deployment and walk a journey under a specific persona (see sessions `2026-04-21/1357__97027...`, `2026-04-21/1414__c23b9...`, and TASK-067/069 UAT passes). The tooling is all there — Claude-in-Chrome MCP, pre-captured Cognito tokens in `.auth/`, rigorously structured journey docs in `memory-bank/e2e-journeys/`. What's missing is a first-class command that formalizes the workflow, ensures consistent rigor, and produces durable artifacts.

---

## 3. Scope

### In scope (v1.8.0)
- A new Sparkle command `/sparkle-uat` with `TASK-XXX` or journey-id argument
- Section selector (`--sections happy,mobile,negatives,errors,all`) with `happy,mobile` as default
- Sub-agent decomposition: walker agents (one per parallel section), synthesizer agent, E2E spec writer agent
- UAT report artifact with impact-based severity rubric + confidence field + **mandatory Evidence field**
- E2E test specification artifact (framework-agnostic) for hand-off to `/sparkle-build`
- Companion `/sparkle-uat-init` command for project setup
- Companion `/sparkle-ux-ingest` **stub** — scaffolds `ux-patterns.md` from template; single-source live-walk only (full multi-source ingest is v1.9, see §18)
- Schema definitions for `uat-config.md` and `ux-patterns.md`
- Phase-gate definitions, memory-bank integration, resumption logic
- **axe-core injection** (deterministic a11y floor) per walked page
- **Selector caching** between runs (Stagehand-style action cache)
- Walker output JSON (machine-readable) + UAT report markdown (human-readable)
- Journey resolution from Sparkle's existing `creative-user-journey-agent` output (`memory-bank/creative/[task_id]-*-user-journey.md`) AND the prototype-style `memory-bank/e2e-journeys/<id>.md` location

### Out of scope (v1.8.0)
- **Multi-source `/sparkle-ux-ingest`** with Figma/Storybook/design-doc parsing and user-interview disambiguation — see §18 v1.9 roadmap item
- Writing runnable E2E tests (`/sparkle-build` handles this using the project's existing test-writer agent and detected framework)
- Running E2E tests (`/sparkle-verify` handles this)
- Visual regression baselining against pixel snapshots (Chromatic/Percy-style — see §18 future work)
- Healer companion agent for drift remediation when generated E2E tests fail (see §18 future work)
- Playwright Test Agents Generator handoff (see §18 future work)
- Performance testing, load testing, accessibility auditing beyond what axe-core + a persona walkthrough surface (future: a separate `/sparkle-a11y` command)
- Non-web UAT (native mobile, desktop apps) — the current Claude-in-Chrome plugin is web-only

---

## 4. User-Facing Surface

### 4.1 Invocation

```
/sparkle-uat TASK-074                              # resolves journey from task's roadmap feature or creative docs
/sparkle-uat 18-admin-comms-workshops              # journey-id direct
/sparkle-uat TASK-074 --sections happy,mobile      # explicit sections (overrides project default)
/sparkle-uat TASK-074 --sections all               # full walkthrough
/sparkle-uat TASK-074 --sections errors            # only error scenarios
/sparkle-uat --skip-ux-check                       # allow run without ux-patterns.md (first-time)
```

**Default `--sections` resolution** (in order of precedence):
1. Explicit `--sections` flag value (highest)
2. `memory-bank/projectConfig.md` → `## UAT` → `default_sections:` value
3. Built-in fallback: `happy,mobile` (when neither is set)

This lets each project tune the UAT default to its own risk profile without editing the plugin. A team running mostly mobile-first might set `default_sections: happy,mobile,errors`; a team that wants UAT-as-CI-gate might set `default_sections: all`.

### 4.2 Section vocabulary

| Section    | What it covers                                                     | Runs in parallel with other sections? |
|------------|--------------------------------------------------------------------|---------------------------------------|
| `happy`    | The journey's serial lifecycle (primary user flow, happy path)     | No (serial by design)                 |
| `mobile`   | Mobile viewport check (iPhone SE 375×667 by default; configurable) | Yes                                   |
| `negatives`| All "Negative / Access-Denied Paths" from the journey doc          | Yes (each negative parallel to each other) |
| `errors`   | All "Error Scenarios" from the journey doc                         | Yes (each error parallel to each other, if the journey declares data isolation) |
| `all`      | Convenience for `happy,mobile,negatives,errors`                    | —                                     |

Default when `--sections` is omitted: `happy,mobile`.

### 4.3 Arguments summary

| Argument             | Type      | Default         | Notes |
|----------------------|-----------|-----------------|-------|
| `TASK-XXX` \| journey-id | positional | required     | If `TASK-XXX`, resolves the journey via `tasks/TASK-XXX.md` → roadmap feature → linked journey. If journey-id, walks that journey directly. |
| `--sections`         | csv       | resolved per §4.1 | Resolution: flag → `projectConfig.md` `## UAT` `default_sections:` → built-in `happy,mobile`. See §4.2 for vocabulary. |
| `--skip-ux-check`    | flag      | false           | Bypass the `ux-patterns.md` phase gate (first-time setup only). |
| `--max-tabs`         | int       | from uat-config | Cap on parallel browser tabs. |
| `--persona-override` | csv       | none            | `role=email` pairs that override `uat-config.md` mapping for this run. |

---

## 5. Memory Bank Integration

### 5.1 Reads

| Path                                           | Purpose                                                     |
|------------------------------------------------|-------------------------------------------------------------|
| `memory-bank/tasks/TASK-XXX.md`                | Task → journey resolution; execution state                  |
| `memory-bank/roadmap.md`                       | Feature → journey resolution                                 |
| `memory-bank/creative/[task_id]-*-user-journey.md` | **Primary** journey location — output of Sparkle's existing `creative-user-journey-agent` (Level 2+ tasks) |
| `memory-bank/e2e-journeys/<journey-id>.md`     | **Secondary** journey location — for cross-task / persistent reusable journeys that have "graduated" out of task-scoped creative docs |
| `memory-bank/projectConfig.md`                 | `## UAT` section — `default_sections` and other project-level UAT defaults (see §4.1 resolution and §9.4 schema) |
| `memory-bank/uat-config.md`                    | Base URL, auth strategy, credential vault, viewport presets, persona-role → test-account map |
| `memory-bank/ux-patterns.md`                   | UX consistency rules for synthesizer conformance check      |
| `memory-bank/productBrief.md`                  | Persona roles, NFRs, accessibility targets                  |
| `memory-bank/systemPatterns.md`                | Architectural context (cross-check only)                    |
| `memory-bank/techContext.md`                   | Detected E2E framework for spec-writer output               |
| `memory-bank/uat/artifacts/<prior-run-id>/walker-<section>.json` | Prior-run selector cache (when re-running for the same task) |
| `.auth/<persona>.json`                         | Pre-captured auth tokens for token-mode auth strategy       |

**Journey resolution order (Step 0 of `/sparkle-uat`):**
1. `--journey <id>` flag → look in `memory-bank/e2e-journeys/<id>.md`, else error
2. `TASK-XXX` argument →
   a. Read `memory-bank/tasks/[task_id].md`; if it references a journey doc by path, use that path
   b. Otherwise, glob `memory-bank/creative/[task_id]-*-user-journey.md` — if exactly one match, use it
   c. Otherwise, look up the task's feature in `memory-bank/roadmap.md`, then check `memory-bank/e2e-journeys/<feature-slug>.md`
   d. Otherwise: error with creation instructions (run `/sparkle-creative` for task-scoped journey, or hand-author in `e2e-journeys/`)

### 5.2 Creates

| Path                                                   | Purpose |
|--------------------------------------------------------|---------|
| `memory-bank/uat/uat-TASK-XXX.md`                      | UAT report (task-scoped — when TASK-XXX provided)          |
| `memory-bank/uat/uat-<journey-id>-<YYYYMMDD-HHMM>.md`  | UAT report (journey-scoped — when journey-id provided directly) |
| `memory-bank/uat/spec-TASK-XXX-e2e.md`                 | E2E test spec artifact (on PASS; task-scoped)              |
| `memory-bank/uat/spec-<journey-id>-<YYYYMMDD-HHMM>-e2e.md` | E2E test spec (on PASS; journey-scoped)                |
| `memory-bank/uat/artifacts/<run-id>/*.png` \| `*.gif`  | Screenshots and recorded journey GIFs referenced by the report |

### 5.3 Updates

| Path                              | What changes                                                         |
|-----------------------------------|----------------------------------------------------------------------|
| `memory-bank/tasks/TASK-XXX.md`   | Adds UAT status + report link; updates Execution State; maintains resumption markers |
| `memory-bank/tasks.md`            | Registry row's `Phase` and `Status` during run                       |

### 5.4 Never touches
- `e2e/` (or project E2E test directories) — that's `/sparkle-build`'s job when implementing the spec.
- `progress.md` — UAT is a validation phase, not a phase-completion milestone.
- `agent-rules/_learned/` — UAT findings are not pattern-extraction targets.

---

## 6. Command Specification: `/sparkle-uat`

### 6.1 Orchestration flow

```
/sparkle-uat [TASK-XXX | journey-id] [--sections ...] [--skip-ux-check]
    │
    ├─ Step 0    Parse args + resolve journey source
    │            ├─ TASK-XXX provided → resolve linked journey (via task file or roadmap)
    │            └─ journey-id provided → use directly
    │
    ├─ Step 0.1  Resumption check
    │            Read Execution State of TASK-XXX (or runlog for journey-only runs)
    │            Resume from last incomplete step if interrupted
    │
    ├─ Step 0.2  Phase gates (hard blocks)
    │            - journey file exists
    │            - uat-config.md exists (else: "Run /sparkle-uat-init")
    │            - ux-patterns.md exists unless --skip-ux-check
    │            - if TASK-XXX: task status is BUILD_COMPLETE or later
    │            - Claude-in-Chrome MCP server is reachable (tabs_context_mcp ping)
    │
    ├─ Step 1    Load all inputs (journey, uat-config, ux-patterns,
    │            productBrief personas, techContext E2E framework)
    │
    ├─ Step 2    Bootstrap browser session
    │            - tabs_context_mcp to inventory current tabs
    │            - create new tab
    │            - warm-load base URL, confirm reachable (200 on /healthz or equivalent)
    │
    ├─ Step 3    Dispatch walker agents per section
    │            - happy: serial; single agent, runs steps in order
    │            - mobile: parallel agent; opens second tab at mobile viewport
    │            - negatives: parallel agents, one per negative path
    │            - errors: parallel agents, one per error scenario
    │
    │            Each walker agent receives: section subset of journey, persona
    │            role(s), uat-config, ux-patterns (for in-line UX flagging),
    │            artifact output path.
    │
    │            Each walker returns: per-step result[], findings[],
    │            screenshots[], GIF path (if captured).
    │
    ├─ Step 4    Spawn Synthesizer agent
    │            - Aggregates all walker outputs
    │            - Dedupes findings (same issue spotted in 2+ sections)
    │            - Runs UX-patterns conformance pass against ux-patterns.md
    │            - Applies severity rubric (Required/Recommended/Optional +
    │              confidence)
    │            - Writes UAT report to memory-bank/uat/uat-*.md
    │
    ├─ Step 5    Decision gate on Required findings
    │            ├─ Required count > 0 → write report, update task Execution
    │            │   State, STOP with "Feed findings into /sparkle-build".
    │            └─ Required count == 0 → proceed to Step 6.
    │
    ├─ Step 6    Spawn E2E Spec Writer agent
    │            - Reads journey + walker telemetry (selectors confirmed,
    │              waits observed, steps that passed)
    │            - Detects target test framework from techContext.md
    │            - Emits memory-bank/uat/spec-*-e2e.md in a framework-agnostic
    │              format (see §10.3), with an "Implementation notes for
    │              <framework>" appendix to help /sparkle-build target the
    │              right test harness.
    │
    ├─ Step 7    Git commit UAT artifacts
    │            - memory-bank/uat/ contents
    │            - task file Execution State updates
    │            - Registry updates
    │
    └─ Step 8    Report completion
                 - On Required findings: direct user to /sparkle-build with
                   the findings as input.
                 - On PASS: direct user to /sparkle-build to implement the
                   generated E2E spec. Do NOT auto-invoke.
```

### 6.2 Parallelism rules

- Serial lifecycle (`happy`) runs sequentially — Step N+1 usually depends on Step N seeding data.
- `mobile`, each `negatives` case, and each `errors` case can run in parallel with `happy` and with each other, **subject to the session-isolation constraint in §6.2.1** and **provided** the journey doc declares those sections as self-seeding (honoring the existing "Data Cleanup" / "Setup" per-section structure already present in Sparkle journey docs).
- Hard cap: `max_parallel_tabs` (default 4) from `uat-config.md`. Excess work queues.
- Each walker opens its **own** Chrome tab via `mcp__claude-in-chrome__tabs_create_mcp` — never reuses tabs across walkers. Tab IDs from `tabs_context_mcp` may only be reused for the same walker's subsequent actions.

### 6.2.1 Session isolation across parallel walkers

**Problem**: all tabs created by `tabs_create_mcp` live in a single "MCP tab group" inside a single Chrome window. Tabs in the same window **share cookies per domain**. Two walkers running in parallel against the same base URL as two different personas (e.g., happy-as-admin + negatives-as-ceo) will collide — whichever walker auth'd most recently wins the cookie jar, and the other walker's subsequent actions execute under the wrong identity.

**Capability probe** (run once at Step 2 bootstrap):

| Capability | How probed | Outcome today |
|---|---|---|
| Incognito window via MCP | Inspect `tabs_create_mcp` / `tabs_context_mcp` schemas for incognito parameter | **NOT SUPPORTED** as of Claude-in-Chrome (current release). `tabs_create_mcp` takes no parameters. |
| Multi-browser via MCP | `switch_browser` tool exists | Manual user action — user clicks "Connect" in the target Chrome. Not usable for programmatic parallelism. |
| Browser-profile isolation | None exposed by MCP | Not exposed. |

**Isolation strategy** (configured in `uat-config.md`, see §9.3):

```yaml
execution:
  isolation_strategy: auto        # auto | same-persona-only | incognito
```

**Resolution at runtime:**

1. **`isolation_strategy: auto` (default)** — probe for incognito capability; fall back to `same-persona-only` if unavailable. As of this spec's authoring, the probe **will** fall back.
2. **`isolation_strategy: same-persona-only`** — walkers that share the same resolved persona run in parallel; walkers with different personas serialize. This is the current working default.
3. **`isolation_strategy: incognito`** — reserved for a future Claude-in-Chrome release that exposes incognito tab/window creation. If declared but unsupported, UAT stops with a clear error directing the user to update Claude-in-Chrome or switch to `same-persona-only`.

**Practical impact of `same-persona-only` today:**

| Invocation                                      | Walker plan                                                                     | Wall-clock estimate |
|-------------------------------------------------|----------------------------------------------------------------------------------|---------------------|
| `/sparkle-uat TASK-XXX` (default: happy + mobile) | both admin — run **in parallel** (no isolation issue)                           | ~4–6 min            |
| `/sparkle-uat TASK-XXX --sections negatives`      | 4 different personas — run **serially**, ~30s each + login                      | ~3–4 min            |
| `/sparkle-uat TASK-XXX --sections errors`         | typically same persona across all errors — run **in parallel**                  | ~4–6 min            |
| `/sparkle-uat TASK-XXX --sections all`            | (happy||mobile, both admin) → then negatives serial → then errors parallel      | ~12–16 min          |

**Grouping algorithm** (orchestrator applies at Step 3 dispatch):

```
Group walkers by resolved persona_role.
For each group:
    Dispatch all walkers in the group in parallel (bounded by max_parallel_tabs).
For groups with DIFFERENT personas:
    Dispatch groups sequentially — wait for group N to complete before starting group N+1.
```

**Cookie/storage reset between persona groups** (when serializing across personas):

Between groups, the orchestrator issues, in the persisting tab:
1. `mcp__claude-in-chrome__javascript_tool`: `localStorage.clear(); sessionStorage.clear();`
2. Navigate to base URL + `/logout` (or issue a `document.cookie` clear via `javascript_tool` for each known auth cookie name documented in `uat-config.md`)
3. Verify logout by re-navigating to a protected route and confirming redirect to login

This reset is mandatory before dispatching the next persona group; failing to reset forfeits the run with a Required finding.

**Implication for journey authors:**

Journey docs do not need to change. The walker schedule derives persona grouping from the journey's declared Actor per step. If a journey has a section that mixes personas *within* the section (unusual — would be a section authored badly), the walker for that section runs its persona switches serially in-tab.

### 6.3 Auth & persona switching

- Strategy from `uat-config.md`:
  - `token`: inject localStorage/cookies from `.auth/<persona>.json`, hard-reload. Fastest.
  - `login`: drive the Cognito/IDP UI. Slower but resilient to expired tokens.
  - `token+fallback` (default): try token first; on auth failure or 401, fall back to `login` and cache fresh tokens back to `.auth/<persona>.json`.
- Persona resolution precedence:
  1. `--persona-override` flag
  2. Journey's "Test Accounts Used" table (if journey maps directly by email)
  3. `uat-config.md` `persona-map` (role → account), with role taken from journey "Actor" fields
  4. Error: "Cannot resolve persona for role=<role>. Add to uat-config.md or use --persona-override."

### 6.4 Execution state (task-scoped runs)

The command maintains the standard Sparkle Execution State block in `tasks/TASK-XXX.md`:

```markdown
**Build Status**: RUNNING
**Current Phase**: UAT
**Current Step**: Step 3 - Walker Dispatch - RUNNING
**Step Started**: 2026-04-24T14:32:10Z
**Can Resume**: YES

### Active Sub-Agents
- Walker Agent (happy):     RUNNING, Agent ID: <id>, Started: <ts>
- Walker Agent (mobile):    RUNNING, Agent ID: <id>, Started: <ts>
- Walker Agent (neg-ceo):   COMPLETE, Agent ID: <id>
- Synthesizer Agent:        PENDING
- E2E Spec Writer Agent:    PENDING

### Completed Steps
- Step 2 - Bootstrap:       COMPLETE (<ts>)
```

### 6.5 Resumption behavior

Same pattern as `/sparkle-build` and `/sparkle-reflect`: read Execution State, identify last incomplete step, resume from there. Walker agents that completed before interruption do not re-run. Findings from completed walkers are preserved in per-agent scratch files (`memory-bank/uat/artifacts/<run-id>/walker-<section>.json`) and re-aggregated on resume.

---

## 7. Sub-Agent Specifications

All sub-agent prompts live alongside existing Sparkle agents at `${CLAUDE_PLUGIN_ROOT}/agents/`. Model selections follow Sparkle's standard strategy (Haiku for mechanical work, Sonnet for evaluation/synthesis):

| Sub-Agent | Model | Rationale |
|-----------|-------|-----------|
| `uat-walker-agent` | **Sonnet** | Multi-turn judgment, in-line UX flagging, recovery from unexpected page state |
| `uat-synthesizer-agent` | **Sonnet** | LLM-as-judge with rubric application, deduplication, conformance scoring |
| `uat-e2e-spec-writer-agent` | **Haiku** | Structured templating from walker telemetry — same shape as the existing Documentation Agent (Haiku). ~5x cost savings vs Sonnet |
| `uat-ux-walker-agent` (v1.8 stub) | **Sonnet** | Single-source live-walk reuses walker plumbing |

### 7.1 `uat-walker-agent.md` (Sonnet)

**Responsibility**: Drive a single journey section to completion under a specific persona; emit structured findings.

**Inputs** (via orchestrator prompt):
- Section subset of the journey doc (parsed step list for that section)
- Persona role + resolved test account (email, password or token path)
- `uat-config.md` (base URL, viewport, auth strategy)
- `ux-patterns.md` (for in-line UX flags as patterns are seen)
- Run-scoped artifact output directory

**Tools** (MCP):
- `mcp__claude-in-chrome__tabs_context_mcp`, `tabs_create_mcp`
- `mcp__claude-in-chrome__navigate`
- `mcp__claude-in-chrome__read_page`
- `mcp__claude-in-chrome__find`
- `mcp__claude-in-chrome__form_input`
- `mcp__claude-in-chrome__computer` (click/scroll/hover)
- `mcp__claude-in-chrome__read_console_messages` (pattern-filtered)
- `mcp__claude-in-chrome__javascript_tool` (token injection, storage reads)
- Screenshot capture via the project's canonical Chrome screenshot tool
- `mcp__claude-in-chrome__gif_creator` (whole-section GIF)

**Procedure** (per step):
1. Open section's initial tab at mobile viewport if this is the `mobile` walker, else desktop.
2. Inject auth tokens (token strategy) or walk login (login strategy).
3. **Selector cache load (when resuming or re-running)**: glob `memory-bank/uat/artifacts/*/walker-<section>.json` for the same task or journey id. If found, load `confirmed_selectors` map keyed by step number. On any subsequent action, try cached selector first; only fall back to LLM-driven `find` on miss. Log cache hits for observability.
4. **Per-page axe-core injection**: after each navigation that changes the URL, inject axe-core via `mcp__claude-in-chrome__javascript_tool` (vendor a small inlined `axe.min.js` blob) and run `axe.run()` against the document. Emit any `violations` as candidate findings tagged `source: axe-core`, severity Required (a11y blocker) or Recommended (a11y warning) per axe's `impact` field. axe-core findings carry `confidence: high` automatically (deterministic).
5. For each step in the section:
   a. Navigate / perform actions per journey doc
   b. Screenshot before + after each action that changes state
   c. **Selector preference order when capturing for cache and when emitting in walker output**: `getByRole({name})` > `getByLabel` / `getByText` > `[data-testid="…"]` > structural CSS/XPath. Capture the highest-priority selector that uniquely identifies the element; record fallbacks observed.
   d. Read page + run each verification from the journey's `**Verify**` checklist
   e. Cross-reference UI patterns observed (dialog type, drawer vs modal, tab use) against `ux-patterns.md`; flag deviations
   f. **Evidence capture is mandatory** — every finding must reference at least one of `{screenshot, console_message, network_request, dom_snapshot}`. A finding without evidence MUST NOT be emitted.
   g. Emit finding(s) with per-finding fields (see §10.2 schema)
6. Run any cleanup the journey declares for the section.

**Output**:
- `memory-bank/uat/artifacts/<run-id>/walker-<section>.json` — structured (JSON) for synthesizer ingestion
- `memory-bank/uat/artifacts/<run-id>/*.png` — screenshots
- `memory-bank/uat/artifacts/<run-id>/<section>.gif` — optional GIF

**Dialog safety**: walker MUST NOT trigger browser alerts/confirms/prompts (see Claude-in-Chrome usage notes). If journey requires interacting with a confirmation dialog-style affordance, verify it's an in-app modal (React component), not a browser `window.confirm`. If the latter, stop and emit a Required finding ("Uses native browser dialog — blocks automation; must be replaced with in-app dialog").

### 7.2 `uat-synthesizer-agent.md` (Sonnet)

**Responsibility**: Aggregate walker outputs, dedupe, classify severity, run pattern-conformance pass, write report.

**Inputs**:
- All `walker-<section>.json` files for this run — **stripped of walker reasoning text**; only structured findings + evidence pass through. The orchestrator strips `walker_reasoning` / `narrative_thoughts` keys before handing to the synthesizer to prevent LLM-as-judge self-preference bias.
- Journey doc (for acceptance criteria reference)
- `ux-patterns.md` (for cross-cutting conformance)
- `productBrief.md` (for persona pain-point context when evaluating "is this confusing?")

**Procedure**:
1. Load stripped walker outputs.
2. **Evidence gate**: drop any finding whose `evidence` array is empty. Log dropped findings with reason `no_evidence`. (This auto-filters hallucinated findings — the #1 LLM-as-tester failure mode per WAREX/BrowserArena research.)
3. Normalize findings (same issue in 2+ sections → collapse into one finding with `occurrences` list).
4. For each finding, apply severity rubric (see §8). Assign confidence.
5. **Apply the low-confidence cap**: any finding with `confidence: low` is capped at `severity: Recommended` regardless of rubric outcome. (Prevents speculative persona-empathy findings from blocking PASS.)
6. Run UX-pattern conformance pass: parse `ux-patterns.md` rules into a checklist, mark each as `conforms` | `violates(finding-id)` | `unverified`. **When a rule contains a cross-reference to `techContext.md`, `systemPatterns.md`, or `productBrief.md` (per §11.5 guardrail), follow the reference and apply the content found at the target as the effective rule.** If a reference target is missing or empty, emit a `severity: Recommended, confidence: high, source: ux-pattern` finding ("ux-patterns.md references missing section: <ref>") and treat the rule as `unverified`.
7. Compose report per §10.1 template.
8. Write report to `memory-bank/uat/uat-*.md`.

**Output**:
- UAT report markdown
- Count summary (Required / Recommended / Optional / Confidence-low) for orchestrator decision gate

### 7.3 `uat-e2e-spec-writer-agent.md` (Haiku)

**Responsibility**: On PASS only, produce a framework-agnostic E2E test specification.

**Why Haiku**: This agent is structured templating from already-vetted walker telemetry — the same shape as Sparkle's existing Documentation Agent (Haiku). The judgment work happened in walker + synthesizer; spec-writing is mechanical. ~5x cost win vs Sonnet with no quality loss.

**Inputs**:
- Journey doc
- All walker outputs (confirmed selectors, actual waits, actual assertions that passed)
- `techContext.md` (detected E2E framework)

**Procedure**:
1. Emit framework-agnostic spec per §10.3 template.
2. Append "Implementation Notes for <framework>" section with framework-specific mapping hints (e.g., "Use `page.waitForResponse` before asserting preview in Playwright"; "Use `cy.intercept` equivalent in Cypress").
3. Inject confirmed selectors from walker telemetry into the spec, preferring (in order): `getByRole({name})` with accessible name → `getByLabel`/`getByText` → `[data-testid]` → structural CSS/XPath. This matches Playwright's official locator best practices and Kent C. Dodds' evolved guidance — `data-testid` is the escape hatch when no semantic selector is stable, not the default.

**Output**:
- `memory-bank/uat/spec-*-e2e.md`

**Does NOT**:
- Write runnable test files
- Run any test framework commands
- Touch `e2e/` or any project test directory

---

## 8. Severity Rubric

Impact-based, with confidence and **mandatory evidence**.

### 8.1 Buckets

| Severity    | Rule (a finding is **Required** if any apply) |
|-------------|-----------------------------------------------|
| **Required**| Journey cannot complete under the stated persona; an acceptance criterion in the journey's `**Verify**` checklist fails; accessibility blocker (keyboard trap, missing focus, color-contrast failure on primary action; **any axe-core `impact: critical` violation**); data corruption risk; RBAC bypass or authorization regression; native browser dialog blocks user flow |
| **Recommended**| Journey completes, but: UX pattern violates `ux-patterns.md`; **axe-core `impact: serious` or `moderate` violation**; visual regression vs sibling flows; confusing/inaccurate error messaging; missing empty state; inconsistent primary-action placement; toast/banner style deviation; loading state flashes raw content |
| **Optional**| Polish — copy tweaks, spacing, hover affordance, micro-interactions, non-blocking opportunities surfaced from the persona's perspective; **axe-core `impact: minor` violations** |

### 8.2 Confidence field

Each finding carries `confidence: high | medium | low`.

- **high** — directly observable, screenshot/console/network evidence, deterministic. **All axe-core findings are auto-`high`.**
- **medium** — pattern mismatch or subjective UX judgment with clear rule reference in `ux-patterns.md`
- **low** — speculative persona-empathy finding ("CEO might find this jargon confusing")

**Low-confidence cap (NEW)**: A finding with `confidence: low` is **capped at `severity: Recommended`** regardless of the rubric in §8.1. Speculative findings cannot fail UAT. This prevents persona-empathy hallucinations from blocking PASS — a documented LLM-as-tester failure mode (WAREX 2025, BrowserArena 2025).

Human triage filters on severity first, then uses confidence to dismiss speculative items.

### 8.3 Evidence requirement (NEW)

Every finding MUST carry an `evidence` array containing at least one of:
- `screenshot` (path to a captured PNG in `memory-bank/uat/artifacts/<run-id>/`)
- `console_message` (verbatim console line + `level`)
- `network_request` (method, URL, status, response excerpt ≤ 500 chars)
- `dom_snapshot` (path to a captured HTML excerpt or `outerHTML` of the offending element)
- `axe_violation` (full axe-core violation object including `id`, `impact`, `nodes[]`)

**A finding with an empty `evidence` array is dropped at the synthesizer's evidence gate (§7.2 step 2)** and logged as `dropped: no_evidence`. This is the single most effective mitigation for hallucinated findings — every leader in the AI-testing space (Mabl, Testim, Functionize) requires grounded evidence; rubric-eval methodology literature confirms it.

### 8.4 "PASS" definition

A UAT run is **PASS** iff `Required` count == 0 across all walked sections, after the evidence gate and the low-confidence cap have been applied. Recommended and Optional findings do not gate PASS.

---

## 9. Companion Command: `/sparkle-uat-init`

Interview-driven command that populates `memory-bank/uat-config.md`.

### 9.1 When it runs
- Auto-invoked during `/sparkle-init` on greenfield projects (after `techContext.md` is drafted)
- Invoked via `/sparkle-upgrade` flow for existing projects upgrading to the UAT-capable Sparkle version
- Can be re-run anytime to update config

### 9.2 Interview questions

1. **Base URL(s)**: primary dev URL for UAT runs. Optional: staging URL for pre-prod smoke.
2. **Auth strategy**: `token` | `login` | `token+fallback` (default).
3. **Credential vault path**: default `.auth/`. Must be in `.gitignore`.
4. **Token file naming convention**: default `<persona>.json` (e.g., `admin.json`, `ceo.json`).
5. **Login flow selectors** (only if auth strategy includes `login`): username field selector, password field selector, submit button selector, post-login wait condition.
6. **Persona-role → test-account map**: for each persona role discovered in `productBrief.md`, prompt for test account email + auth reference (token path or password-env-var name).
7. **Viewport presets**: desktop (default 1280×720) + mobile (default 375×667 iPhone SE). Additional breakpoints optional.
8. **Parallelism cap**: default `max_parallel_tabs: 4`.
9. **Isolation strategy**: `auto` (default; probes incognito capability and falls back to same-persona-only) | `same-persona-only` (explicit conservative) | `incognito` (forced; errors if unsupported by the installed Claude-in-Chrome MCP version).
10. **Auth-cookie names** (for cross-persona session reset): list of cookie names the app sets on login (e.g., `CognitoIdentityServiceProvider.<clientId>.LastAuthUser`). Used by the orchestrator to scrub cookies between persona groups. Default: empty list (means localStorage.clear() + /logout navigation only).
11. **Logout URL**: path to hit for forced logout between persona groups (default: `/logout`, or empty to skip).
12. **Screenshot retention**: keep all | keep only findings-related | keep N most recent runs (default: keep 10 most recent runs).

### 9.3 Output: `memory-bank/uat-config.md`

```markdown
# UAT Configuration

**Status**: Configured
**Last Updated**: 2026-04-24

## Environments

| Name     | Base URL                                    | Default |
|----------|---------------------------------------------|---------|
| dev      | https://d2u2ygnmvhdf5h.cloudfront.net       | yes     |
| staging  | https://staging.example.com                  | no      |

## Auth

- **Strategy**: token+fallback
- **Credential vault**: `.auth/` (gitignored)
- **Token file pattern**: `.auth/<persona>.json`
- **Login selectors** (fallback mode):
  - username: `input[name="username"]`
  - password: `input[name="password"]`
  - submit:   `button[type="submit"]`
  - post-login wait: url matches `/` or `/dashboard`

## Persona Map

| Role                    | Test Account                         | Auth Reference                      |
|-------------------------|--------------------------------------|-------------------------------------|
| admin                   | testadmin@sparkletest.com             | .auth/admin.json or $TEST_ADMIN_PW  |
| ceo                     | testceo@sparkletest.com               | .auth/ceo.json                      |
| operating_leader        | testleader@sparkletest.com            | .auth/leader.json                   |
| tech_leader             | testtechleader@sparkletest.com        | .auth/techleader.json               |
| user                    | testuser@sparkletest.com              | .auth/user.json                     |

## Viewports

| Name    | Width | Height | Default For      |
|---------|-------|--------|------------------|
| desktop | 1280  | 720    | all non-mobile   |
| mobile  | 375   | 667    | mobile section   |

## Execution

- **max_parallel_tabs**: 4
- **isolation_strategy**: auto          # auto | same-persona-only | incognito
- **auth_cookies_to_clear**:            # names of cookies to scrub between persona groups
    - CognitoIdentityServiceProvider.<clientId>.LastAuthUser
    - CognitoIdentityServiceProvider.<clientId>.accessToken
- **logout_url**: /logout               # or empty to skip
- **screenshot_retention**: keep 10 most recent runs
- **default_timeout_ms**: 15000
- **ux_pattern_check**: enabled
```

**Isolation strategy notes:**
- `auto` probes for incognito support at each run's Step 2 bootstrap. If the Claude-in-Chrome MCP does not expose incognito tab creation (the current state), `auto` resolves to `same-persona-only` and logs the probe result. No manual intervention required.
- `same-persona-only` skips the probe — walkers with different resolved personas serialize; walkers with the same persona parallelize.
- `incognito` is reserved for a future Claude-in-Chrome release. Selecting it today will produce a phase-gate error directing the user to upgrade Claude-in-Chrome or switch back to `auto`.

### 9.4 Project-level UAT defaults: `memory-bank/projectConfig.md`

Project-wide UAT defaults that end users can edit without touching plugin internals live in Sparkle's existing `projectConfig.md` file under a new `## UAT` section. This separates **per-project ergonomics** (which sections to walk by default, default UAT verbosity) from **per-project secrets/infrastructure** (which is what `uat-config.md` carries).

Schema (added to `templates/projectConfig-template.md`):

```markdown
## UAT

Project-wide defaults for `/sparkle-uat`. Edit freely — these are read at the start of every UAT run.

- **default_sections**: happy,mobile         # Default for `/sparkle-uat` when --sections is not passed.
                                              # Vocabulary: happy | mobile | negatives | errors | all
                                              # Examples:
                                              #   happy,mobile         (default — fastest signal)
                                              #   happy,mobile,errors  (catch error-path regressions)
                                              #   all                  (full coverage; ~12-16 min)
- **default_skip_ux_check**: false           # When true, treat --skip-ux-check as on by default
- **default_environment**: dev                # Which `environments[*].name` from uat-config.md to use
- **artifact_git_policy**: ignore             # ignore | commit
                                              # When "commit", run-scoped artifacts (screenshots, GIFs)
                                              # are added to the feature branch alongside reports.
                                              # When "ignore", only the markdown reports are committed.
- **uat_required_for_archive**: false         # When true, /sparkle-archive blocks unless a PASS report exists.
                                              # Soft enforcement (advisory in v1.8; consider promoting to a
                                              # phase gate in v1.9 once teams have run UAT for a few cycles).
```

**Resolution semantics:**
- All keys are optional. Missing keys fall through to built-in defaults documented in this spec (e.g., §4.1 default `happy,mobile`).
- The `## UAT` block is added by `/sparkle-uat-init` if missing; users can hand-edit at any time.
- A malformed value (e.g., `default_sections: invalid_section_name`) emits a Recommended finding in the next UAT run and falls back to the built-in default — never silently accepted, never hard-fails the run.

---

## 10. Artifact Schemas

### 10.1 UAT Report Template (`memory-bank/uat/uat-*.md`)

```markdown
# UAT Report: <Journey Title>

**Journey**: <journey-id>
**Run Date**: <ISO 8601>
**Run ID**: <uuid-short>
**Task**: <TASK-XXX or n/a>
**Feature**: <FEAT-XXX or n/a>
**Sections Run**: happy, mobile
**Environment**: <base URL>
**UAT Agent Version**: <plugin version>
**Result**: PASS | PASS_WITH_RECOMMENDATIONS | FAIL

**Counts**: Required=N  Recommended=N  Optional=N
**Confidence Distribution**: high=N  medium=N  low=N

**Artifacts**: memory-bank/uat/artifacts/<run-id>/

---

## Summary

<1-paragraph human-readable summary: what was walked, how it went, the top 1-2 issues if any>

---

## Findings

### Required (N)

#### UAT-R-01 — <Short title>
- **Severity**: Required
- **Confidence**: high
- **Section**: happy
- **Step(s)**: Step 5 (Admin inserts variables from catalog at caret)
- **Persona**: admin
- **What happened**: <narrative>
- **Expected**: <from journey Verify checklist / acceptance criterion>
- **Observed**: <what actually occurred>
- **Repro**:
  1. Log in as testadmin@sparkletest.com
  2. Navigate to /admin/communications/compose
  3. Add "Workshop Enrolled" criterion → select Session A
  4. Click Next → Step 2
  5. Click the {{session.name}} row in the catalog
- **Evidence**: artifacts/<run-id>/happy-step5-before.png, happy-step5-after.png
- **Suggested fix**: <1-line recommendation>
- **References**: ux-patterns.md#caret-preservation (if applicable)

### Recommended (N)
<same schema>

### Optional (N)
<same schema>

---

## Journey Coverage

### Section: happy (serial)
- [✓] Step 1: Admin creates workshop — PASS
- [✓] Step 2: Admin enrolls user — PASS
- [✗] Step 5: Insert variable at caret — FAIL (UAT-R-01)
- [✓] Step 6: Preview — PASS
- ...

### Section: mobile
- [✓] Variables toggle visible at 375px — PASS
- [!] Drawer auto-dismiss — DEVIATION (UAT-REC-03)

### Section: negatives (if run)
- [✓] CEO sees Access Denied — PASS
- ...

### Section: errors (if run)
- [✓] Unresolved variable soft-warns — PASS
- ...

---

## UX Pattern Conformance

Checked against `ux-patterns.md` (hash `<commit-sha>`).

| Rule                                | Status                      |
|-------------------------------------|-----------------------------|
| Confirmation dialogs use `AlertDialog` | ✓ conforms                |
| Drawer on mobile width ≤ 640px      | ✓ conforms                  |
| Primary action right-aligned in modal | ✗ violates (UAT-REC-03)   |
| Toasts appear top-right              | — unverified (no toast seen) |

---

## Next Action

**If Required findings > 0**:
Required findings detected. Do NOT proceed to E2E spec generation.

Recommended next step:
```
/sparkle-build TASK-XXX
```
Feed this report path to the build cycle as input:
```
memory-bank/uat/uat-TASK-XXX.md
```

**If Required findings == 0**:
UAT PASS. E2E test specification generated at:
```
memory-bank/uat/spec-TASK-XXX-e2e.md
```

Recommended next step:
```
/sparkle-build TASK-XXX
```
This will implement the E2E spec using the project's test framework (<detected framework from techContext.md>).
```

### 10.2 Walker Output Schema (JSON; internal)

```json
{
  "run_id": "string",
  "section": "happy | mobile | negatives-<slug> | errors-<slug>",
  "persona_role": "string",
  "persona_account": "string",
  "started_at": "ISO-8601",
  "completed_at": "ISO-8601",
  "viewport": { "width": 375, "height": 667 },
  "step_results": [
    {
      "step_number": 5,
      "step_title": "Admin inserts variables from catalog at caret",
      "status": "PASS | FAIL | SKIP",
      "verify_checklist": [
        { "item": "Subject value equals 'Reminder: {{session.name}}'", "status": "PASS" },
        { "item": "Body contains all six session tokens plus {{firstName}} in the expected order", "status": "FAIL" }
      ],
      "confirmed_selectors": {
        "subject_input": {
          "primary": "getByLabel(/subject/i)",
          "fallbacks": ["[data-testid='compose-subject']"],
          "priority": "getByLabel"
        },
        "body_textarea": {
          "primary": "[data-testid='compose-body']",
          "fallbacks": ["textarea.compose-body"],
          "priority": "data-testid",
          "note": "no stable accessible name; data-testid is the right escape hatch here"
        }
      },
      "selector_cache_hits": 3,
      "selector_cache_misses": 1,
      "observed_waits": [
        { "condition": "POST /api/admin/communications/preview resolved", "duration_ms": 430 }
      ],
      "screenshots": ["happy-step5-before.png", "happy-step5-after.png"],
      "axe_results": {
        "passes": 42,
        "violations": [],
        "incomplete": []
      }
    }
  ],
  "findings": [
    {
      "id": "UAT-R-01",
      "severity": "Required",
      "confidence": "high",
      "source": "walker | axe-core | ux-pattern",
      "title": "Caret focus stolen when catalog row clicked",
      "narrative": "...",
      "expected": "...",
      "observed": "...",
      "repro_steps": ["..."],
      "evidence": [
        { "type": "screenshot", "path": "happy-step5-before.png" },
        { "type": "screenshot", "path": "happy-step5-after.png" },
        { "type": "dom_snapshot", "path": "happy-step5-body-textarea.html" }
      ],
      "suggested_fix": "...",
      "references": ["ux-patterns.md#caret-preservation"]
    }
  ],
  "gif_path": "happy.gif | null"
}
```

**Evidence array constraints:**
- MUST be a non-empty array. Empty `evidence` → finding is dropped at synthesizer evidence gate (§7.2 step 2).
- Each entry MUST be an object with `type` ∈ `{screenshot, console_message, network_request, dom_snapshot, axe_violation}` and the type-appropriate payload field.
- `axe_violation` evidence forces `confidence: high` and `source: axe-core`.

**Selector cache constraints:**
- `confirmed_selectors` is a map from semantic element name to a selector object with `primary`, `fallbacks[]`, `priority`, and optional `note`.
- `priority` ∈ `{getByRole, getByLabel, getByText, data-testid, structural}` reflects which strategy was chosen as primary.
- On re-runs, the walker reads prior `walker-<section>.json` from `memory-bank/uat/artifacts/<prior-run-id>/` and tries `primary` first; on miss, tries each `fallbacks[]` entry; on continued miss, calls `mcp__claude-in-chrome__find` to re-resolve and updates the cache.

### 10.3 E2E Spec Template (`memory-bank/uat/spec-*-e2e.md`)

```markdown
# E2E Test Specification: <Journey Title>

**Generated by**: /sparkle-uat (run <run-id>)
**Journey**: <journey-id>
**Target Framework**: <detected from techContext.md, e.g., Playwright>
**Target Location**: <detected convention, e.g., e2e/admin/comms-workshops.spec.ts>
**Status**: Ready for /sparkle-build implementation

---

## Scenarios

### Scenario 1 (Serial): Admin composes, previews, sends a session-reminder
- **Persona**: admin (testadmin@sparkletest.com)
- **Preconditions**:
  - No workshop named "E2E Comms Workshop *" exists (cleanup guarantees this)
  - Admin session valid in storageState `admin.json`
- **Fixtures**: workshop with 2 sessions, one enrolled CEO
- **Steps**: <translated from journey Steps 1–8, with confirmed selectors from walker telemetry>
- **Cleanup**: archive workshop (Step 12 equivalent)

### Scenario 2 (Parallel-safe): Mobile viewport — catalog collapses to drawer
- ...

### Scenarios 3–6 (Negative, each parallel-safe):
- ...

### Scenarios 7–10 (Error, each parallel-safe):
- ...

---

## Selector Registry

Selectors confirmed against live DOM during UAT walk. Prefer these over journey-doc selectors where they differ.

| Element                   | Selector                                                     | Confirmed |
|---------------------------|--------------------------------------------------------------|-----------|
| Compose page heading      | `getByRole('heading', { name: /compose communication/i })`   | yes       |
| Variable catalog panel    | `[data-testid="variable-catalog"]`                            | yes       |
| Variable row (session.name)| `[data-testid="variable-row"][data-path="session.name"]`     | yes       |
| ...                       | ...                                                          | ...       |

---

## Network Waits

| Before asserting...       | Wait for...                                                  |
|---------------------------|--------------------------------------------------------------|
| Step 2 catalog contents   | `POST /api/admin/communications/variables` 200               |
| Step 3 preview contents   | `POST /api/admin/communications/preview` 200                 |
| Send success              | `POST /api/admin/communications` <400                         |

---

## Viewports

- Desktop: 1280×720
- Mobile: 375×667 (Scenario 2 only)

---

## Implementation Notes for <Framework>

<Framework-specific mapping hints. Example for Playwright:>

- Use `test.describe.serial(...)` for the serial lifecycle scenario; parallel scenarios use `test.describe(...)`.
- Use `page.waitForResponse(...)` with the patterns in the Network Waits table.
- Use `test.use({ storageState: '.auth/admin.json' })` for auth injection.
- For the mobile scenario, `page.setViewportSize({ width: 375, height: 667 })` at the top of the describe.

---

## Acceptance for Implementation

- [ ] All scenarios present
- [ ] Selectors from Selector Registry applied
- [ ] Network waits applied where listed
- [ ] Cleanup fires in `test.afterAll` or equivalent
- [ ] Test runs green locally
- [ ] Test runs green in CI
```

---

## 11. Companion Skill: `/sparkle-ux-ingest`

> **v1.8.0 ships a stub. The full multi-source design (Figma + Storybook + design docs + user-interview disambiguation) is the v1.9 roadmap item — see §18 Roadmap Items.**

### 11.0 v1.8.0 stub scope

The v1.8 ship of `/sparkle-ux-ingest` does ONE thing: scaffold and lightly populate `memory-bank/ux-patterns.md`. Specifically:

1. **Template scaffolding** — if `memory-bank/ux-patterns.md` does not exist, copy from `${CLAUDE_PLUGIN_ROOT}/templates/ux-patterns-template.md`. If it exists, refuse without `--force`.
2. **Single-source live-walk** — given `--live-walk <base-url>`, spawn a `uat-ux-walker-agent` (Sonnet) that opens the URL with a representative persona and walks 5–10 navigations, capturing component usage observations. Emits an *initial draft* of the Dialogs / Drawer / Tabs / Forms / Empty-States / Toasts / Loading / Mobile sections.
3. **Hand-edit handoff** — the stub explicitly tells the user to review and edit `ux-patterns.md` by hand. No conflict resolution, no Storybook crawl, no Figma parse, no interview loop. All of those are v1.9.
4. **Cross-File Consistency Guardrail enforcement** — the `uat-ux-walker-agent` prompt embeds the §11.5 canonical-source map and is forbidden from restating content already in `techContext.md`, `systemPatterns.md`, or `productBrief.md`. When the walker observes a pattern whose canonical source is one of those files, it emits a reference line (e.g., `Spacing: see techContext.md → Design Tokens`) rather than a duplicated value.

A hand-written `ux-patterns.md` is a **first-class supported input** to `/sparkle-uat`; teams that prefer to author by hand can skip `/sparkle-ux-ingest` entirely. The §11.5 guardrail applies regardless of how the file is authored — the scaffolded template leads with the rule so human authors see it on first contact.

### 11.1 Inputs — full design (v1.9, see §18)

The original multi-source design below is preserved as the v1.9 reference. **None of this ships in v1.8.0.**

#### Inputs (any combination — v1.9)

| Source        | Description                                                                 |
|---------------|-----------------------------------------------------------------------------|
| Live app walk | URL + persona credentials; skill navigates representative flows and derives patterns via screenshots + DOM analysis |
| Storybook URL | Crawl `/index.json`, capture each story's canvas, derive component usage rules |
| Figma export  | Parse exported JSON or PDF/PNG assets; extract color/spacing/typography tokens |
| Design doc    | Local `.md`/`.pdf`/`.html`; parse directly                                  |

### 11.2 Merge precedence (when multiple sources provided)
1. Explicit design doc (highest — intent of record)
2. Figma / design-token source
3. Storybook (component-library as built)
4. Live app walk (lowest — shows what's shipped, may include drift)

Conflicts between sources are flagged as `CONFLICT` blocks in `ux-patterns.md` for human resolution.

### 11.3 Output: `memory-bank/ux-patterns.md`

```markdown
# UX Patterns

**Last Updated**: 2026-04-24
**Source(s)**: [live-app walk, Storybook]
**Source hashes**: { "storybook": "<commit-sha>", "live-walk": "<run-id>" }

---

## Dialogs & Modals

### Rule: Confirmation dialogs use `AlertDialog` (destructive-action pattern)
- When: deleting, archiving, or anything destructive/irreversible
- Not: plain `Dialog` (no `role="alertdialog"`)
- Reference: live-walk observed `AlertDialog` on archive, `Dialog` on compose-send

### Rule: Modals close on ESC and outside-click
- Exception: in-progress async operation (loading spinner visible)

## Drawer vs Modal

### Rule: Side drawer for contextual detail/inspector panels (≥ 768px)
- Examples: workshop detail inspector, user profile panel
- Anti-pattern: full-screen modal when user needs to reference the list behind it

### Rule: Bottom sheet / drawer for compound forms on mobile (≤ 640px)
- Examples: variable catalog drawer in compose
- Dismissal: tap outside or explicit close button

## Tabs vs Sections

### Rule: Tabs when switching between mutually exclusive views of the same resource
- Examples: Workshop detail (Sessions / Enrollments / History)
- Anti-pattern: tabs for "steps" in a wizard — use step indicators instead

### Rule: Sections (accordion or sectioned scroll) for viewing all related info at once
- Examples: admin user detail page

## Forms

### Layout
- Single column on mobile; 2-column max on desktop with label left, field right
- Required indicator: `*` after label, color not-red-alone
- Field heights: 40px standard

### Validation
- Inline, below field
- Red only on submit attempt or blur after touch
- Do not block typing

### Errors
- Error banner top of form for server errors
- Field-level for client-side validation
- Retry action always available

## Empty States

### Rule: Always provide an empty-state view with one primary CTA
- Examples: `/admin/communications` empty → "New Communication" CTA

## Toasts & Banners

### Rule: Toast top-right, auto-dismiss 4s
### Rule: Banner full-width, persistent until dismissed, only for page-wide state

## Loading States

### Rule: Skeleton for content areas (cards, tables)
### Rule: Spinner for explicit async actions (submit, save)
### Rule: Never show raw JSON or "undefined" during load

## Mobile Adaptation

### Breakpoint: 640px (documented in tailwind config)
### Rule: Tables → card list on mobile
### Rule: Multi-column forms → single column
### Rule: Right-side inspectors → bottom drawers

## Tokens

### Color
- primary: ...
- destructive: ...
- (sourced from Figma / tailwind config)

### Spacing
- (sourced from tailwind config)

### Typography
- (sourced from design doc / Figma)

---

## Conflicts Requiring Resolution

<Populated when /sparkle-ux-ingest detects conflicts between sources>

<!-- Example:
### CONFLICT: Confirmation dialog type
- Storybook: `Dialog`
- Live-walk: `AlertDialog` on destructive actions
- Design doc: silent
- Human decision: <empty until resolved>
-->
```

### 11.5 Cross-File Consistency Guardrail (MANDATORY — v1.8 and beyond)

**Rule**: `ux-patterns.md` MUST NOT duplicate content already documented in other memory-bank files. When a topic is covered elsewhere, `ux-patterns.md` must **reference** the canonical source rather than restate it.

**Why**: Memory-bank files drift independently. Duplicating a fact across `ux-patterns.md`, `systemPatterns.md`, and `techContext.md` guarantees one of three failure modes within a few months:
1. The three files drift out of sync; the synthesizer's conformance pass produces contradictory findings depending on which file it reads first
2. A teammate updates one file and not the others; later runs flag "violations" that are actually stale duplicates
3. The team loses trust in `ux-patterns.md` and starts ignoring `/sparkle-uat` UX-conformance findings entirely

**Canonical-source map** (the rule that resolves where a fact lives):

| Topic | Canonical source | `ux-patterns.md` may |
|-------|------------------|----------------------|
| Tech stack (React/Vue, Tailwind, component library version, E2E framework) | `techContext.md` | Reference only — e.g., "Component library: see techContext.md → UI Framework" |
| Design tokens (color palette, spacing scale, typography scale, breakpoints) | `techContext.md` (if surfaced there) OR a dedicated `tokens.json` / `tailwind.config.*` | Reference only — e.g., "Spacing: 4/8/16/24/32 from `tailwind.config.ts`" |
| Architecture patterns (state management, error-handling conventions, routing) | `systemPatterns.md` | Reference only — e.g., "Error handling: see systemPatterns.md → Error Conventions" |
| Testing patterns (test-file location, framework choice, what's deliberately untested) | `systemPatterns.md` Testing Patterns section | Reference only — UX-conformance does not testify on test conventions |
| Component-usage rules (AlertDialog for destructive, Drawer vs Modal, Tabs vs Sections, when to use Toasts) | **`ux-patterns.md`** | Authoritative — this is what UX patterns is for |
| Behavioral UI rules (form validation timing, empty-state requirements, loading-state choices, mobile breakpoint adaptations) | **`ux-patterns.md`** | Authoritative |
| Persona definitions, user roles, NFRs | `productBrief.md` | Reference only — e.g., "Persona context: see productBrief.md → Key Personas" |

**Reference syntax**: cross-references use plain markdown — `see [techContext.md](./techContext.md#design-tokens)` or `see techContext.md → Design Tokens` — NOT inline copies. The synthesizer follows references when running its conformance pass (§7.2 procedure step 6); a missing reference target is itself a finding (`severity: Recommended`, `confidence: high`, `source: ux-pattern`, title: "ux-patterns.md references missing section").

**Enforcement points**:

1. **`uat-ux-walker-agent` (v1.8 stub) and `ux-ingest-*` workers (v1.9)** — agent prompts MUST include the canonical-source map and explicitly forbid restating content from `techContext.md`, `systemPatterns.md`, or `productBrief.md`. When the agent observes a pattern that the canonical-source map says belongs elsewhere, it emits a reference line in `ux-patterns.md` and (in v1.9) a Recommended finding suggesting the canonical source be updated if the observed pattern is undocumented there.

2. **`uat-synthesizer-agent` conformance pass** — when checking a rule that contains a reference (e.g., "Spacing: 4/8/16/24/32 from `tailwind.config.ts`"), the synthesizer reads the referenced source and applies *that* as the rule. A reference must resolve to actual content, not a 404.

3. **`/sparkle-ux-ingest` interview loop (v1.9)** — the interviewer MUST NOT ask the user to confirm facts that the canonical-source map places in `techContext.md` or `systemPatterns.md`. Instead, it asks "Do you want to add a reference to `techContext.md`'s Design Tokens section?" — the answer is structural (link or no link), not factual.

4. **Phase gate in `/sparkle-uat`** — the gate that checks `ux-patterns.md` exists (§13 check 3) gains a soft-warning subcheck: scan the file for content that *appears* to duplicate `techContext.md` or `systemPatterns.md` (heuristic: identical headings, identical bulleted lists). Soft-warning only — emits a Recommended finding in the run, does not STOP.

5. **Hand-authoring**: the `ux-patterns.md` template (and the v1.8 stub's scaffolded output) leads with a comment block restating this guardrail so human authors see it before they start.

**What this does NOT mean**: `ux-patterns.md` is not allowed to *re-explain* content from other files, but it IS allowed (and expected) to **build on** that content. Example:

- Forbidden: copy-pasting the Tailwind spacing scale into `ux-patterns.md`
- Allowed: writing "**Form field heights**: 40px (≡ `--space-10` from techContext.md → Design Tokens). Not 36px or 44px." — this references the canonical source and adds a UX-specific behavioral rule on top.

The guardrail is "no duplication of facts," not "no domain-specific layering."

### 11.4 Incremental update behavior
Re-running `/sparkle-ux-ingest` diffs against the existing file:
- New rules → appended with source annotation
- Unchanged rules → kept
- Conflicting rules → moved to `Conflicts Requiring Resolution` section
- Removed source (e.g., Figma export deleted) → rules sourced from it are flagged `ORPHAN` for human review

---

## 12. Workflow Integration

### 12.1 Per-complexity recommended placement

| Complexity | Workflow with UAT                                                                                                |
|------------|------------------------------------------------------------------------------------------------------------------|
| Level 1    | `/sparkle-task` → `/sparkle-build` → (optional) `/sparkle-uat` → `/sparkle-archive`                                 |
| Level 2    | `/sparkle-roadmap feature create` → `/sparkle-plan` → `/sparkle-build` → (recommended) `/sparkle-uat` → (optional) `/sparkle-reflect` → `/sparkle-archive` |
| Level 3    | `/sparkle-roadmap` → `/sparkle-plan` → `/sparkle-creative` → `/sparkle-build` (per phase) → **`/sparkle-uat`** → `/sparkle-build` (implement E2E spec) → `/sparkle-reflect` → `/sparkle-archive` |
| Level 4    | Same as Level 3, with UAT **strongly recommended**                                                               |

### 12.2 Hand-offs

**UAT FAIL → Build**:
User invokes `/sparkle-build TASK-XXX`. Build reads `memory-bank/uat/uat-TASK-XXX.md` and treats Required findings as task work. Re-run UAT manually after build completes.

**UAT PASS → Build (E2E implementation)**:
User invokes `/sparkle-build TASK-XXX`. Build reads `memory-bank/uat/spec-TASK-XXX-e2e.md` and implements it as E2E tests using the project's existing build-test-writer-agent + detected framework. Build commits the runnable test file to `e2e/` (or project equivalent).

**Neither path is auto-invoked** by `/sparkle-uat`. UAT reports and exits; user drives the next step.

### 12.3 `/sparkle-archive` does NOT depend on UAT
UAT is advisory. Archive proceeds on `REFLECTION_COMPLETE` regardless of UAT status. Teams that want UAT-as-gate can enforce it via external CI (check that `memory-bank/uat/uat-TASK-XXX.md` exists with `Result: PASS*`).

---

## 13. Phase Gates

These sections are added to `${CLAUDE_PLUGIN_ROOT}/context/phase-gates.md` in the existing file's format (matching the style of the `/sparkle-build`, `/sparkle-creative`, etc. gates already present).

---

### Phase Gate: /sparkle-uat

**Execute after**: Step 0.1 (Resumption Logic), before Step 1 (Load All Inputs)

**Checks** (hard blocks — STOP with the error block if any fail):

1. **Journey file exists**
   - If `--journey <id>`: use **Glob** for `memory-bank/e2e-journeys/<id>.md`
   - If `TASK-XXX`: per §5.1 resolution order — check `creative/[task_id]-*-user-journey.md`, then `e2e-journeys/<feature-slug>.md`
   - If NOT found:
     ```
     PHASE GATE FAILED: No journey file found for [task_id | journey-id].

     UAT requires a documented user journey to walk. Searched (in order):
       - memory-bank/creative/[task_id]-*-user-journey.md
       - memory-bank/e2e-journeys/<feature-slug>.md

     Resolution:
       - For task-scoped journey: run /sparkle-creative [task_id]
       - For reusable cross-task journey: hand-author memory-bank/e2e-journeys/<id>.md
         using ${CLAUDE_PLUGIN_ROOT}/templates/journey-template.md
     ```
     **STOP** — do not proceed.

2. **`uat-config.md` exists**
   - Use **Glob** for `memory-bank/uat-config.md`
   - If NOT found:
     ```
     PHASE GATE FAILED: memory-bank/uat-config.md not found.

     UAT requires a project-specific config (base URL, persona map, auth strategy).

     Resolution: Run /sparkle-uat-init
     ```
     **STOP** — do not proceed.

3. **`ux-patterns.md` exists** (skipped when `--skip-ux-check` flag is set)
   - Use **Glob** for `memory-bank/ux-patterns.md`
   - If NOT found AND `--skip-ux-check` not set:
     ```
     PHASE GATE FAILED: memory-bank/ux-patterns.md not found.

     UAT's UX-conformance synthesizer pass requires a patterns file.

     Resolution options:
       - Run /sparkle-ux-ingest (v1.8 stub: scaffolds template + optional live-walk)
       - Hand-author from ${CLAUDE_PLUGIN_ROOT}/templates/ux-patterns-template.md
       - Pass --skip-ux-check to bypass (UX-conformance pass will be skipped)
     ```
     **STOP** — do not proceed.

3.1. **`ux-patterns.md` cross-file duplication soft-warning** (§11.5 guardrail; non-blocking)
   - When `ux-patterns.md` is present, scan it for content that appears duplicated from `techContext.md` or `systemPatterns.md`. Heuristic: identical headings within the file's first depth-2 subsections, OR bulleted lists whose first 3+ items match items in the other file.
   - If duplication detected:
     - Do NOT STOP — this is a soft-warning subcheck.
     - Inject a finding into the synthesizer queue with `severity: Recommended, confidence: medium, source: ux-pattern, title: "ux-patterns.md duplicates content from <other-file> — replace with reference per §11.5"`.
     - Log the suspected duplicate sections so the user can address them.

4. **Claude-in-Chrome MCP reachable**
   - Call `mcp__claude-in-chrome__tabs_context_mcp`; must succeed within 10s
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

6. **Task readiness** (only when `TASK-XXX` provided, not `--journey <id>`)
   - Read `memory-bank/tasks/[task_id].md` Status field
   - Required values: `BUILD_COMPLETE`, `UAT_FAIL`, `UAT_PASS`, or `REFLECTION_COMPLETE`
   - If status is `INITIALIZED`, `PLANNING_COMPLETE`, `CREATIVE_COMPLETE`, or `IN PROGRESS`:
     ```
     PHASE GATE FAILED: [task_id] has not been built yet (status: [current_status]).

     UAT requires a working implementation to walk.

     Resolution: Run /sparkle-build [task_id] first.
     ```
     **STOP** — do not proceed.

---

### Phase Gate: /sparkle-uat-init

**Execute after**: Step 0 (Parse Args)

**Checks**: None — always runnable.

**Soft check**: If `memory-bank/uat-config.md` already exists, prompt the user before overwriting. With `--force`, skip the prompt.

---

### Phase Gate: /sparkle-ux-ingest (v1.8 stub)

**Execute after**: Step 0 (Parse Args)

**Checks**:

1. **Mode-specific input**
   - If `--scaffold` (default when no flag given): no further input required
   - If `--live-walk <url>`: URL must be provided AND `memory-bank/uat-config.md` must exist (for persona credential resolution)
   - If `--live-walk` provided without `uat-config.md`:
     ```
     PHASE GATE FAILED: --live-walk requires memory-bank/uat-config.md for persona resolution.

     Resolution: Run /sparkle-uat-init first.
     ```
     **STOP** — do not proceed.

2. **Existing file protection**
   - If `memory-bank/ux-patterns.md` exists AND `--force` not set:
     ```
     PHASE GATE FAILED: memory-bank/ux-patterns.md already exists.

     Resolution options:
       - Pass --force to overwrite (will preserve user-edited rules where possible)
       - Hand-edit the existing file
       - Wait for the v1.9 multi-source ingest which supports incremental merge
     ```
     **STOP** — do not proceed.

3. **(v1.9 only — not enforced in v1.8 stub)** At least one source flag from the v1.9 set: `--design-doc`, `--figma`, `--storybook`, `--live-walk`, `--tokens`. Documented here for forward compatibility.

---

## 14. Task File Status Values

Extends the existing Sparkle status vocabulary. Two layers, consistent with how `/sparkle-build` and `/sparkle-reflect` already work:

### 14.1 Registry-level `Status` (in `tasks.md` and the header of `tasks/TASK-XXX.md`)

| Status                | Meaning                                                          |
|-----------------------|------------------------------------------------------------------|
| `BUILD_COMPLETE`      | All implementation phases done, ready for UAT                    |
| `UAT_FAIL`            | UAT completed with Required findings; needs another build cycle  |
| `UAT_PASS`            | UAT completed with no Required findings; E2E spec ready to implement |
| `REFLECTION_COMPLETE` | Reflection doc written; ready for archive                        |
| (all existing values preserved, including `IN PROGRESS`, `INITIALIZED`, etc.) |                      |

### 14.2 In-flight tracking (in `tasks/TASK-XXX.md` Execution State block only)

While a run is active, the Execution State block shows:
```
**Build Status**: RUNNING
**Current Phase**: UAT
**Current Step**: Step 3 - Walker Dispatch - RUNNING
```
Registry `Status` stays at its pre-UAT value (`BUILD_COMPLETE`) until the run finishes. On finish, registry `Status` transitions to `UAT_FAIL` or `UAT_PASS`.

### 14.3 Flow

```
BUILD_COMPLETE
    │
    ▼  /sparkle-uat TASK-XXX
    │  (Execution State: Phase=UAT, Build Status=RUNNING)
    │
    ├─→ UAT_FAIL ──→ /sparkle-build ──→ BUILD_COMPLETE ──→ (re-run /sparkle-uat)
    │
    └─→ UAT_PASS ──→ /sparkle-build (implements E2E spec) ──→ BUILD_COMPLETE
                                                                   │
                                                                   ▼
                                                            /sparkle-reflect
                                                                   │
                                                                   ▼
                                                          REFLECTION_COMPLETE
```

---

## 15. Error Handling & Edge Cases

| Situation                                                          | Behavior                                                                                               |
|--------------------------------------------------------------------|--------------------------------------------------------------------------------------------------------|
| Claude-in-Chrome MCP unreachable mid-run                           | Emit Required finding "UAT infrastructure failure"; pause execution; offer resume after user reconnects |
| Auth token expired in `token` mode                                 | Auto-fallback to `login` if `token+fallback`; else emit Required finding and stop                      |
| Journey step references selector that doesn't exist                | Walker emits Required finding with actual DOM snapshot; continue to next step                          |
| Walker triggers `window.alert/confirm` (should be prevented)       | Session locks — walker emits Required finding, flushes partial results, dispatches `handle_dialog` if accessible, then terminates its tab |
| Parallel walker conflicts (e.g., data seeded by walker A visible to walker B) | Journey doc's "Data Cleanup" section must declare isolation; if not, synthesizer flags this as a Journey Doc issue (not a feature issue) |
| No Required findings but 50+ Recommended findings                   | Result remains PASS_WITH_RECOMMENDATIONS; E2E spec is still generated; report surfaces a "high noise" warning |
| Journey file not found                                              | Phase gate blocks; suggest `memory-bank/e2e-journeys/_template.md` to create one                        |
| `ux-patterns.md` empty / placeholder                                | Synthesizer skips conformance pass, emits a Recommended finding "ux-patterns.md is empty — run /sparkle-ux-ingest to populate"; does NOT block PASS |
| Multiple journeys for same task                                    | Prompt user to pick, or `--journey <id>` flag to disambiguate                                          |

---

## 16. Security Considerations

- **Credentials**: UAT reads `.auth/*.json` and environment variables. Credential vault must be in `.gitignore`. Spec must never commit token contents — only paths.
- **Screenshots**: May contain PII from test accounts. Artifacts directory is recommended for gitignore (decided per-project in `uat-config.md`: `screenshot_git_policy: ignore | commit`).
- **Persona override**: `--persona-override admin=real@user.com` should warn "this appears to be a non-test email" if the address doesn't match the project's documented test-account pattern.
- **No prod UAT**: `/sparkle-uat` refuses to run against URLs listed in `uat-config.md` with `env: prod`. There is no override flag — prod UAT must be intentionally invoked via a separate command (future work).
- **Console log scraping**: `read_console_messages` calls must be pattern-filtered; UAT must not exfiltrate unrelated logs into reports.

---

## 17. Observability

Following Sparkle observability standards:

- Each walker emits structured JSON log lines to `.claude-logs/uat-<run-id>-walker-<section>.log` (per Sparkle's long-running-command preservation rule).
- Synthesizer log: `.claude-logs/uat-<run-id>-synth.log`.
- E2E Spec Writer log: `.claude-logs/uat-<run-id>-spec.log`.
- Each log entry includes: `runId`, `section`, `stepNumber`, `persona`, `traceId` (W3C).
- `.claude-logs/` is cleaned at the end of `/sparkle-archive` (existing Sparkle behavior).

---

## 18. Roadmap Items & Open Questions

### 18.A Roadmap Items (Planned)

These are scoped, prioritized future-work items with enough design detail to spin into discrete specs when their cycle comes up.

---

#### Roadmap Item: v1.9 — Robust `/sparkle-ux-ingest`

**Status**: Planned for sparkle v1.9.0
**Driver**: The v1.8 stub (§11.0) only scaffolds a template + does a single-source live-walk. Real teams need `ux-patterns.md` to stay in sync with multi-source design system inputs (Figma + Storybook + design docs + live app) over time, with ambiguity resolved interactively rather than by silent precedence rules. Without this, `ux-patterns.md` drifts and either becomes noise (false positives in UAT) or gets ignored.

**Goal**: A `/sparkle-ux-ingest` command that ingests from any combination of supported sources, surfaces ambiguities and conflicts, runs a structured user-interview to resolve them, and writes a `ux-patterns.md` with full provenance and freshness tracking.

**Scope**

1. **Multi-source ingestion**, with merge precedence per §11.2 of the original design:
   - **Design doc** (`.md` / `.pdf` / `.html`) — highest precedence, treated as intent-of-record
   - **Figma** — via Figma REST API (`X-Figma-Token` from env / `.auth/figma-token`); extracts Variables (design tokens), Components, Styles, and named Frames; supports both single-file and library/team scopes
   - **Storybook** — crawl `/index.json` and per-story metadata; capture canvas screenshots; derive component-usage rules from story names + args; supports `static-storybook` (built dir) and `live-storybook` (URL)
   - **Live app walk** — reuse the v1.8 `uat-ux-walker-agent`; observe deployed patterns
   - **Token files** — Style Dictionary `tokens.json`, Tokens Studio export, or W3C Design Tokens (`*.tokens.json`) — direct parse

2. **User-interview loop** (the differentiator). After the initial multi-source pass, the command compiles an **open-questions list** and stops to ask the user:
   - **Conflicts**: same rule asserted differently by 2+ sources (e.g., Storybook says `Dialog` for confirmations, live walk shows `AlertDialog`)
   - **Ambiguities**: a rule observed inconsistently in one source (e.g., 4 of 7 destructive actions use `AlertDialog`, 3 use `Dialog` — which is the intended pattern?)
   - **Gaps**: rule categories the schema expects but no source covered (e.g., no toast pattern observed anywhere)
   - **Drift signals**: a rule from a previous `ux-patterns.md` no longer appears in any current source — was it deprecated, or did the source change?
   - **Cross-file reference candidates** (§11.5 guardrail): a topic surfaced by ingestion whose canonical source is `techContext.md` or `systemPatterns.md`. The interviewer asks "This looks like it belongs in `techContext.md` → Design Tokens. Add a reference, or override here?" — the default and recommended answer is "reference."

   The interview uses the same one-question-at-a-time pattern as `/sparkle-uat-init` and `/sparkle-init`. Each answer is recorded in `ux-patterns.md` with provenance (`source: user-interview`, timestamp, question text).

   **Guardrail compliance** (§11.5): the interviewer is forbidden from asking the user to confirm facts whose canonical source per §11.5's canonical-source map is `techContext.md`, `systemPatterns.md`, or `productBrief.md`. Such facts are emitted as reference lines automatically; the only interview question for them is the structural "add reference vs override here" question above.

3. **Resumable interview state** in `memory-bank/ux-ingest-state.md` — questions answered, questions remaining, source hashes when interview started. Re-running:
   - Skips questions already answered (unless `--re-ask` flag)
   - Surfaces *new* questions when source content has changed since last answer (stale-answer detection via source-hash diff)
   - Re-asks any question whose answer references a now-missing source

4. **Conflict block emission** — when a conflict cannot be resolved by interview (user explicitly defers), emit a `## Conflicts Requiring Resolution` block in `ux-patterns.md` per §11.3 of the original design, with all source observations preserved.

5. **Drift detection report** — alongside the patterns file, emit `memory-bank/ux-patterns-drift.md` with a freshness score (days since last full ingest, count of UI-touching commits since), per-source last-ingest timestamps, and a list of orphan rules (sourced from a now-removed source).

6. **`/sparkle-archive` integration** — when archiving a task whose changes touched UI files (heuristic: changes under `components/`, `pages/`, `app/`, `*.tsx`, `*.vue`, `*.scss`, `tailwind.config.*`), the archive step checks `ux-patterns-drift.md` freshness and surfaces a recommendation to re-ingest if stale beyond a threshold (default: 30 days or 50 UI commits).

**Sub-agents** (estimated)

| Agent | Model | Responsibility |
|-------|-------|----------------|
| `ux-ingest-orchestrator` | Sonnet | Drives the multi-source pass, dispatches per-source workers, aggregates |
| `ux-ingest-figma-worker` | Sonnet | Figma API calls, token + component extraction |
| `ux-ingest-storybook-worker` | Sonnet | Storybook crawl, story-args parsing, screenshot capture |
| `ux-ingest-doc-parser` | Haiku | Mechanical parsing of design docs (markdown / HTML); structured PDF text extraction |
| `ux-ingest-live-walker` | Sonnet | Reused from v1.8 — single-source live walk |
| `ux-ingest-synthesizer` | Sonnet | Merge precedence, conflict identification, ambiguity scoring |
| `ux-ingest-interviewer` | Sonnet | Compiles open-questions list, conducts interview, records answers with provenance |

**Schema additions**

`ux-patterns.md` gains:
- Per-rule `provenance` block: `{source, source_hash, captured_at, confidence}` with `source: user-interview` allowed
- `## Drift Signals` section consumed by `ux-patterns-drift.md`
- `## Open Interview Questions` section (when not yet interviewed) — `/sparkle-uat` warns if non-empty

`ux-ingest-state.md` (new file) tracks:
- Open / answered questions
- Source content hashes at last ingest
- Re-ask schedule

**Phase gates**

- At least one source declared (`--design-doc`, `--figma`, `--storybook`, `--live-walk`, `--tokens`)
- For Figma: `FIGMA_TOKEN` env or `.auth/figma-token` file; for Storybook: URL reachable
- If `ux-patterns.md` exists, the orchestrator merges into existing rather than overwriting (incremental update per original §11.4 design preserved)

**Acceptance for v1.9**

- A team can run `/sparkle-ux-ingest --figma <file-key> --storybook https://… --design-doc docs/design.md --live-walk https://app.dev` and end with a `ux-patterns.md` whose rules carry provenance, with all unresolved conflicts surfaced as interview questions.
- Re-running the command after adding a new source merges, not replaces, and re-asks only stale questions.
- A teammate inheriting the `ux-patterns.md` can read the provenance and trust the rules without re-running ingestion.
- `/sparkle-uat` synthesizer conformance pass works identically against hand-written, stub-generated, and full-ingested `ux-patterns.md` — the v1.9 work changes how the file is *populated*, not how it's *consumed*.

**Open design questions for the v1.9 cycle**
- Should the interview run interactively in `/sparkle-ux-ingest`, or be deferred to a separate `/sparkle-ux-resolve` so ingestion can be unattended in CI? Recommended: optional `--interactive` flag, default on for local invocation, default off for CI with conflicts written to file for later human pass.
- Should we vendor a minimal Figma SDK or use raw `WebFetch` against the Figma REST API? (Vendor adds bundle size; raw is fragile to API changes.)
- Storybook crawl: `index.json` static parse vs Playwright-driven canvas capture? Static is cheaper, canvas capture is what enables visual-regression future work.

---

#### Roadmap Item: v1.9 — Healer Companion Agent

**Status**: Planned for v1.9.0
**Driver**: When `/sparkle-verify` runs a `/sparkle-build`-implemented E2E test and it fails, the failure is most often a selector drift, not a regression. The Healer agent observes the failure, replays the failing step in Claude-in-Chrome, captures the actual DOM, suggests a selector patch, and re-emits an updated E2E spec — closing the loop that Playwright Test Agents close natively.

**Scope**: A `uat-healer-agent.md` (Sonnet) invoked from `/sparkle-verify` on E2E failure (opt-in via `--heal` flag). Reads the failing test, reproduces the step in browser, captures DOM, proposes a selector patch with confidence. Does NOT auto-apply — surfaces patch as PR suggestion.

---

#### Roadmap Item: v1.9 — Playwright Test Agents Generator Handoff

**Status**: Planned for v1.9.0
**Driver**: Microsoft Playwright Test Agents v1.56 (Oct 2025) ship their own Generator that produces `.spec.ts` from a markdown plan. Our framework-agnostic spec is exactly the right input shape. When `techContext.md` declares Playwright, `/sparkle-build` should optionally hand the spec to Playwright Agents Generator rather than writing tests from scratch — cheaper, kept fresh by Microsoft, and gives us the Healer for free in those projects.

**Scope**: A `--prefer-native-generator` flag in `/sparkle-build` and detection logic to identify when the project has Playwright Agents installed. Falls back to the existing `build-test-writer-agent` otherwise.

---

#### Roadmap Item: v1.9 (or later) — Visual-Diff Layer

**Status**: Planned for v1.9.0 or v2.0.0 (priority TBD)
**Driver**: Per the UX-research synthesis, pixel diff is semantically blind but mechanically precise; LLM judgment is fuzzy but semantic. They're complements. Once UAT walker artifacts include consistent screenshots, adding a Chromatic/Lost-Pixel-style baseline pass is a `--baseline <run-id>` flag away.

**Scope**: A `--baseline` flag on `/sparkle-uat`; baseline management in `memory-bank/uat/baselines/`; per-step diff with LLM noise filter (Percy Visual Review Agent style); diff findings emit at `severity: Recommended` with `confidence: medium`.

---

### 18.B Open Questions

1. **Performance signals**: Lighthouse audits during walk. Sidecar to UAT or separate `/sparkle-perf` command?
2. **Non-web UAT**: React Native, Electron, native mobile — out of scope until MCP plugins exist for those surfaces.
3. **CI integration**: Headless UAT runs. Would need `login` auth strategy with CI-secret-injected credentials; `uat-config.md` would declare a `ci` environment.
4. **Streaming report updates**: Currently the report is written once at the end. For long runs, a streaming report lets the user tail progress.
5. **Persona fatigue / load balancing**: If a single account is used across many parallel sections, the backend may rate-limit. Auto-create throwaway test accounts per walker?
6. **Cross-journey UAT**: A feature that spans journeys 10 + 11 + 17 — UAT a curated set in one command invocation.
7. **AI-assisted journey authoring**: `/sparkle-journey-draft TASK-XXX` generates a journey doc from a task's acceptance criteria, which UAT then validates. (Note: Sparkle's existing `creative-user-journey-agent` already partially covers this; the open question is whether to specialize it for UAT-walkable output.)
8. **Learning-log integration**: Recurring Required findings (e.g., "native browser dialog" appears across 3 journeys) should surface to `agent-rules/_learned/` during `/sparkle-reflect`.
9. **Incognito support in Claude-in-Chrome MCP**: the current MCP surface does not expose incognito tab or window creation — `tabs_create_mcp` takes no parameters, and all MCP-managed tabs live in a single shared-cookie window. If a future Claude-in-Chrome release adds `tabs_create_mcp({ incognito: true })` or a dedicated `windows_create_mcp` with an incognito flag, the `isolation_strategy: incognito` path becomes viable and should become the new default for `auto`. **Action**: file an upstream feature request with the Claude-in-Chrome maintainers ("Allow MCP-created tabs to be placed in an incognito window so extension-driven automation can run multi-session in parallel"). Identical issue tracked at `ChromeDevTools/chrome-devtools-mcp#926`. Until then, `same-persona-only` is the working default.

---

## 19. Implementation Notes for Plugin Author

If this spec is adopted into sparkle:

**v1.8.0 ship list** (Option B scope):

- **Files to add**:
  - `commands/sparkle-uat.md`
  - `commands/sparkle-uat-init.md`
  - `commands/sparkle-ux-ingest.md` — **stub only** per §11.0 (template scaffold + single-source live-walk)
  - `agents/uat-walker-agent.md` (Sonnet)
  - `agents/uat-synthesizer-agent.md` (Sonnet)
  - `agents/uat-e2e-spec-writer-agent.md` (**Haiku**)
  - `agents/uat-ux-walker-agent.md` (Sonnet) — reused by stub `/sparkle-ux-ingest`
  - `templates/uat-config-template.md`
  - `templates/ux-patterns-template.md`
  - `templates/uat-report-template.md`
  - `templates/e2e-spec-template.md`
  - `vendor/axe-core.min.js` — vendored axe-core for `javascript_tool` injection (or fetched at runtime — decide during implementation; vendor is more reliable, fetch is smaller plugin)

- **Files to update**:
  - `context/phase-gates.md` — add `Phase Gate: /sparkle-uat`, `Phase Gate: /sparkle-uat-init`, `Phase Gate: /sparkle-ux-ingest` sections in the existing format (`**Execute after:**` markers, explicit STOP language matching existing gates)
  - `context/model-selection-strategy.md` — add UAT sub-agent rows: walker=Sonnet, synthesizer=Sonnet, spec-writer=**Haiku** (templating, not synthesis), ux-walker=Sonnet
  - `commands/sparkle-init.md` — add optional UAT-init interview stage for greenfield (only when user opts in)
  - `commands/sparkle-upgrade.md` — add migration step to prompt for UAT setup on version bump from <1.8 → 1.8.x
  - `commands/sparkle-archive.md` — add `ux-patterns.md` freshness check when changeset touches UI files (heuristic: any file under `components/`, `pages/`, `app/`, or matching `*.tsx`, `*.vue`, `*.scss`, `tailwind.config.*`)
  - `templates/CLAUDE-template.md` — document UAT workflow for projects using Sparkle
  - `templates/projectConfig-template.md` — add `## UAT` section per §9.4 (default_sections, default_skip_ux_check, default_environment, artifact_git_policy, uat_required_for_archive)
  - `README.md` — document the new commands and v1.8 scope
  - `CHANGELOG.md` — v1.8.0 entry

- **Files explicitly NOT shipped in v1.8.0** (deferred to v1.9 per §18 roadmap items):
  - Multi-source `/sparkle-ux-ingest` workers (Figma / Storybook / design-doc parser / synthesizer / interviewer)
  - `agents/uat-healer-agent.md`
  - Visual-diff baseline machinery
  - Playwright Test Agents Generator handoff logic

- **Dependencies**:
  - MCP plugin: `claude-in-chrome` — declared as a recommended MCP in `uat-config.md` validation; the command detects absence and explains to the user
  - axe-core (vendored or fetched) — `javascript_tool` injection target
  - No new npm / python deps on the plugin side; the orchestrator drives everything through MCP tools the harness already loads

- **Backward compatibility**:
  - Projects without `uat-config.md` and `ux-patterns.md` are unaffected; UAT is purely additive
  - Existing `creative-user-journey-agent` outputs are walkable by `uat-walker-agent` without modification (journey resolution §5.1 looks there first)
  - Hand-written `ux-patterns.md` is supported with no ingestion step

- **Version**: v1.8.0 — minor bump, additive only, no breaking changes.

---

## 20. Validation of This Spec Against the Repo It Was Prototyped In

The following artifacts in `sparkle-ai-assessment` informed and validate the design:

| Evidence                                                                                    | Supports                                          |
|---------------------------------------------------------------------------------------------|---------------------------------------------------|
| `.agent-logs/claude/2026-04-21/1357__97027a7e-69d1-4792-a22c-8db5a6f026b9.md`               | Token-injection auth pattern; dev-URL default     |
| `.agent-logs/claude/2026-04-21/1414__c23b9fd3-9029-46c1-b066-cc865bd5319c.md`               | Walker tool set (navigate, read_page, find, form_input, take_screenshot, gif_creator) |
| `memory-bank/e2e-journeys/18-admin-comms-workshops.md` (section structure)                  | Section vocabulary (serial/mobile/negatives/errors); Verify checklist format |
| `memory-bank/productBrief.md` Key Personas section                                          | Role → account resolution source                  |
| `memory-bank/feedback_responsive_ui.md`, `feedback_journey_first_e2e.md`                    | Mobile-always-included default; journey-first E2E generation |
| `e2e/playwright.config.ts` and directory structure (`e2e/admin/`, `e2e/assessment/`, etc.) | Framework-agnostic output pointing at existing conventions |

---

**End of Specification.**