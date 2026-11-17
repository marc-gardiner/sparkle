# Verify — the browser run

**Loaded by** `${CLAUDE_PLUGIN_ROOT}/commands/verify.md`, which is all `/sparkle:verify`
does. Drives a real Chromium instance (via Claude-in-Chrome MCP) through a
documented user journey under a specific persona. Emits a categorized findings report.

This is a validation phase, not a phase-completion milestone. It is required: `/sparkle:close`
needs its report, or a human-written reason for dropping it (`phase-gates.md` §
Phase Gate: /sparkle:close, the verify-ran check).

`commands/verify.md` has already run the preflight and handled the retired `e2e` word and
`--taxonomy` flag before loading this file; its deltas (slug-or-journey resolution, the
E2E phase gate) are stated there. The gate also does the first-run setup: with no
`e2e-config.md` it runs the interview in `context/verify/e2e-init.md` (or, when nobody can be
asked, prints what is missing and stops), so a project needs nothing set up beforehand.

## Architecture Overview

```
/sparkle:verify (Orchestrator — Sonnet)
    │
    ├─ Entry     preflight.md — context line, discovery, slug, sync, branch,
    │            phase gate (sets up e2e-config.md itself when it is missing).
    ├─ Parse Args + Resolve Journey    the journey source
    ├─ Resolve the Run                 assign the run id
    ├─ Load All Inputs                 journey, e2e-config, ux-patterns, etc.
    ├─ Bootstrap Browser Session       tabs_context_mcp, capability probe
    │
    ├─ Dispatch Runner Agents          per section, grouped by persona
    │            ├─ happy:     serial runner
    │            ├─ mobile:    parallel runner (mobile viewport)
    │            ├─ negatives: one runner per negative path (parallel where same-persona)
    │            └─ errors:    one runner per error scenario (parallel where same-persona)
    │
    ├─ Core Web Vitals                 scripts/web-vitals.sh over the runner files
    ├─ Backend latency                 scripts/latency-apdex.sh --verify, when the task changed an API
    ├─ Spawn Synthesizer Agent         strips runner reasoning,
    │                                  applies evidence gate, dedupes, severity rubric, ux conformance
    ├─ Draft ux-patterns.md            first run with no ux-patterns.md: e2e-runner-agent drafts one (draft mode)
    │
    ├─ Decision Gate on Blocker Findings
    │            ├─ Blocker > 0 → STOP, direct user to /sparkle:build
    │            └─ Blocker == 0 → proceed to the commit
    │
    ├─ Git Commit E2E Artifacts
    ├─ Report Completion               (do NOT auto-invoke /sparkle:build)
    └─ The capture                     (context/verify/capture.md), unless the result is FAIL
```

## Sparkle Integration

**Reads from:**
- `.sparkle/tasks/<slug>.md` — task → journey resolution; execution state. Read from the task's branch tip: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <type>/<slug> .sparkle/tasks/<slug>.md`
- `.sparkle/roadmap/<feat-slug>.md` — feature → journey resolution. Resolve the task's `feature:` frontmatter, then `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<feat-slug>.md` (`metadata_branch` from `.sparkle/sparkle-config.md`)
- `.sparkle/design/<slug>-*-user-journey.md` — primary journey location (the options stage's user-journey lens output)
- `.sparkle/e2e-journeys/<journey-id>.md` — secondary journey location (cross-task / persistent journeys)
- `.sparkle/sparkle-config.md` — `## E2E` section (default_sections, default_skip_ux_check, etc.); optional, written by the setup interview (`e2e-init.md`). No section means every key takes its fallback below, with no error
- `.sparkle/e2e-config.md` — base URL, persona map, auth, isolation strategy
- `.sparkle/ux-patterns.md` — UX consistency rules

The three setup files (`e2e-config.md`, the `## E2E` section, `ux-patterns.md`) are read from the
first place that has them: the working tree, the `sparkle/admin` tip, then `<metadata_branch>`
(`context/phase-gates/e2e-gate.md`), because setup commits them on the admin PR, not on the task's branch.
- `.sparkle/profile.md` — its Personas section (printed by `profile-check.sh --print`, in § Load All Inputs)
- `.sparkle/e2e/artifacts/<prior-run-id>/runner-<section>.json` — prior-run selector cache
- `.auth/<persona>.json` — pre-captured auth tokens (token mode)

**Creates:**
- `.sparkle/e2e-config.md`, the `## E2E` section and `.sparkle/ux-patterns.md`, on the first run only, each on the `sparkle/admin` PR (`e2e-init.md`, `ux-ingest.md`)
- `.sparkle/e2e/e2e-<slug>.md` — E2E report (task-scoped)
- `.sparkle/e2e/e2e-<journey-id>-<YYYYMMDD-HHMM>.md` — E2E report (journey-scoped)
- `.sparkle/e2e/artifacts/<run-id>/` — each runner's JSON and DOM snapshots. Screenshots and GIFs are saved by the Chrome tools at paths they choose, and the runner JSON records those paths (`agents/e2e-runner-agent.md § Screenshots`)

**Updates:**
- `.sparkle/tasks/<slug>.md` — the report link, committed to the task's task branch (no separate registry in v2)

**Never touches:**
- `e2e/` (project E2E test directories) — `/sparkle:build` writes runnable tests
- `agent-rules/_learned/` — this command writes only its own report; a well-evidenced
  finding reaches `_learned/` through the capture or `/sparkle:reflect` reading the report
  back (`commands/reflect.md` § Sparkle Integration, `context/stages/reflection.md` §
  Extractable Learnings) and the learning PR (`context/learning.md`), the same path every
  other learning takes, not a direct write from here

## Critical Rules

1. **NO PROD E2E** — refuse to run against any environment in `e2e-config.md` with `name: prod`. There is no override flag.
2. **EVIDENCE GATE** — every emitted finding must reference at least one of `{screenshot, console_message, network_request, dom_snapshot, axe_violation}`. The synthesizer drops empty-evidence findings.
3. **LOW-CONFIDENCE CAP** — findings with `confidence: low` are capped at `severity: Major`. Speculative findings cannot fail E2E.
4. **NO AUTO-INVOCATION** — on PASS, do NOT auto-invoke `/sparkle:build`. Report and exit; the user drives the next step.
5. **DO NOT TRIGGER NATIVE BROWSER DIALOGS** — `window.alert/confirm/prompt` lock the MCP session. Runners must detect these affordances and emit a Blocker finding instead.
6. **SAME-PERSONA-ONLY isolation by default** — runners under different personas serialize (cookie jar collision risk). Auto-strategy probes for incognito and falls back; full incognito is reserved for a future Claude-in-Chrome release.
7. **STATE TRACKING** — none beyond the run's own files. The report (written by the synthesizer) carries the run's result; the run artifacts under `.sparkle/e2e/artifacts/<run-id>/` are its progress record, and unlike a status line they can be checked. A run that stops part-way is not continued: run `/sparkle:verify` again, which starts a fresh run.

## Orchestration Workflow

### Parse Args + Resolve Journey

**Arguments**: `$ARGUMENTS`. `commands/verify.md` has already dropped a leading `e2e`
token, if there was one; everything below reads the remainder.

```
IF no argument remains:
    STOP with: "No task or journey was named. [USAGE]" and
    "Fix: run /sparkle:verify <slug | journey-id> [--sections csv] [--skip-ux-check] [--max-tabs N] [--persona-override role=email,...]"
```

Parse:
- Positional: a task `<slug>` OR a journey-id (e.g., `18-admin-comms-workshops`).
- `--sections csv` — defaults resolved by the default sections resolution below
- `--skip-ux-check` flag
- `--max-tabs N` — overrides `e2e-config.md` `max_parallel_tabs`
- `--persona-override role=email[,role=email...]` — overrides persona map for this run

**Default sections resolution** (in order of precedence):
1. Explicit `--sections` flag value
2. `.sparkle/sparkle-config.md` → `## E2E` → `default_sections`
3. Built-in fallback: `happy,mobile`

**Section vocabulary**:
- `happy` — primary user flow, serial by design
- `mobile` — mobile viewport check (defaults to 375×667 iPhone SE; configurable in `e2e-config.md`)
- `negatives` — all "Negative / Access-Denied Paths" from journey
- `errors` — all "Error Scenarios" from journey
- `all` — convenience for `happy,mobile,negatives,errors`

Validate sections are in the vocabulary; an unknown value STOPs with "<value> is not a section name. [USAGE]" and "Fix: use happy, mobile, negatives, errors or all."

**Journey resolution order**:
1. `--journey <id>` flag → look in `.sparkle/e2e-journeys/<id>.md` (use **Glob**); else error
2. Positional task `<slug>`:
   a. Read the task file from the task's branch tip: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <type>/<slug> .sparkle/tasks/<slug>.md`; if it references a journey doc by path, use that path
   b. Otherwise, **Glob** `.sparkle/design/<slug>-*-user-journey.md` and drop a match that belongs to a longer task slug (`${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md` § Journey and design files) — if exactly one match is left, use it
   c. Otherwise, resolve the task's `feature:` frontmatter and read `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/roadmap/<feat-slug>.md`, then check `.sparkle/e2e-journeys/<feature-slug>.md` (**Glob**)
   d. Otherwise: STOP with "There is no user journey for <slug>. [JOURNEY NOT FOUND]" and "Fix: run /sparkle:spec <slug> to write the task's journey" (or hand-write one from `${CLAUDE_PLUGIN_ROOT}/templates/journey-template.md` at `.sparkle/e2e-journeys/<id>.md`)
3. Positional value matches `^\d+-` → treat as journey-id; **Glob** `.sparkle/e2e-journeys/<id>.md`. Anything else is treated as a task slug as in the task-slug lookup above; if no in-flight branch or task file exists for it, fall back to the `e2e-journeys/` lookup before erroring

Set `mode = task | journey` for downstream artifact naming.

---

### Resolve the Run

Assign a fresh `run_id = <ISO-8601 short uuid>`, in both modes. Every invocation is
a new run; an earlier run's artifacts are left where they are and not reused.

Log `▶️  STARTING E2E RUN <run-id>`.

#### What the phase gate checked before you got here

It has already run — this list is here because these checks are unusually
specific to E2E, not because this step performs them. They live in
`${CLAUDE_PLUGIN_ROOT}/context/phase-gates/e2e-gate.md`.

1. Journey file exists (design or e2e-journeys path resolved)
2. `.sparkle/e2e-config.md` exists, or the setup interview just wrote it (else, when nobody can be asked: the SETUP NEEDED block, and stop)
3. `.sparkle/ux-patterns.md` exists (skipped if `--skip-ux-check`); if it does not, `ux_first_run` is set: the UX pass is skipped this run and the ux-patterns draft (§ Draft ux-patterns.md) writes the file
3.1. ux-patterns.md cross-file duplication soft-warning (non-blocking — injects a Major finding)
4. Claude-in-Chrome MCP reachable (`tabs_context_mcp` ping with 10s timeout)
5. Isolation strategy feasibility (only when `incognito` is the configured strategy)
6. Task readiness (only when a task slug is provided): every phase built and
   approved (`scripts/phase-approval-check.sh --all-built`), or for a task that drops `spec` a
   commit on the branch outside `.sparkle/`

---

### Load All Inputs

Read into orchestrator context:
- The resolved journey doc — parse sections (happy / mobile / negatives / errors) and per-section: steps, Verify checklist, Cleanup, Actor (persona role per step)
- `e2e-config.md` — base URL for the resolved environment (default from `sparkle-config.md` `default_environment`, fallback to first env marked `Default: yes`)
- `ux-patterns.md` (skip if `--skip-ux-check` or `ux_first_run`)
- The profile's Personas section, from the metadata branch: `bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh --print personas --ref <metadata_branch>`. A section the project has no answer for prints nothing, and a `STALE` line first means a project doc it digests has changed since ignite (a warning; carry on).
- All of `.sparkle/e2e/artifacts/<prior-run-id>/runner-*.json` for selector cache (when re-running)

---

### Bootstrap Browser Session

Use `mcp__claude-in-chrome__tabs_context_mcp` to inventory current tabs (per the Claude-in-Chrome session-startup rule).

**Capability probe** — once per run:
- Inspect `tabs_create_mcp` schema for an `incognito` parameter
- If absent: `incognito_supported = false`
- Resolve `isolation_strategy`:
  - `auto` → `incognito_supported ? "incognito" : "same-persona-only"`
  - `same-persona-only` → as declared
  - `incognito` → if `incognito_supported == false`, the phase gate already STOPPED — should not reach here

Open a new tab via `tabs_create_mcp`; navigate to the resolved base URL; confirm reachability (200 on `/healthz`, root path, or any URL that does not redirect to a 5xx). Record the warm-up tab id.

If unreachable after one retry, emit a Blocker pseudo-finding ("E2E infrastructure failure: base URL unreachable") and STOP with "The app did not answer at <base URL>. [BASE URL UNREACHABLE]" and "Fix: start the app, or correct the URL in .sparkle/e2e-config.md, then run /sparkle:verify <slug> again."

---

### Dispatch Runner Agents (Persona-Grouped)

**Build the runner plan**:

For each section the user requested, create one runner job:
- `happy` → 1 job, persona resolved from journey's primary actor
- `mobile` → 1 job, persona resolved from journey's primary actor (or whoever the journey's mobile section names)
- `negatives` → N jobs, one per "Negative / Access-Denied Paths" entry; persona per entry
- `errors` → N jobs, one per "Error Scenarios" entry; persona per entry (often shared)

**Persona resolution per job** (in this order):
1. `--persona-override` flag value matching this job's role
2. Journey's "Test Accounts Used" table (if it maps role → email directly)
3. `e2e-config.md` persona-map for this role
4. STOP with: "No test account is set for role=<role>. [PERSONA NOT RESOLVED]" and "Fix: add that role to .sparkle/e2e-config.md, or pass --persona-override <role>=<email>."

**Group runner jobs by resolved persona**. Within a persona group, runners run in parallel up to `max_parallel_tabs`. Across persona groups, runners serialize.

**Cookie/storage reset between persona groups** (mandatory):
1. In a persisting tab, `mcp__claude-in-chrome__javascript_tool`: `localStorage.clear(); sessionStorage.clear();`
2. Navigate to base URL + `logout_url` from `e2e-config.md` (or issue `document.cookie` clears for each name in `auth_cookies_to_clear`)
3. Verify logout by re-navigating to a protected route and confirming redirect to login

If reset fails (no logout URL configured AND cookies persist), emit a Blocker finding and STOP with "The browser kept the last persona's login. [SESSION RESET FAILED]" and "Fix: set logout_url in .sparkle/e2e-config.md, then run /sparkle:verify <slug> again."

**Dispatch**:

**Dispatch convention**: order every agent prompt in this command
stable-prefix-first (output format = byte-stable cacheable prefix — the methodology
is the agent's own system prompt, never a pointer to re-read), variable per-dispatch
data (section, role, run metadata) LAST, per
`${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`.

For each runner job, use the **Task tool** with `subagent_type: "sparkle:e2e-runner-agent"`, `model: "sonnet"`, `description: "SH · E2E runner for <section> as <role>"`, and wait for its completion notification (`${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`). The prompt includes the following, since the runner has no other source for them:

1. The section subset of the journey doc (parsed step list, Verify checklist, Cleanup)
2. Resolved persona role + test account email + auth reference
3. `e2e-config.md` content snapshot (base URL, viewport for this runner, auth strategy, default timeout)
4. `ux-patterns.md` content (when neither `--skip-ux-check` nor `ux_first_run` is set)
5. Run-scoped artifact output directory: `.sparkle/e2e/artifacts/<run-id>/`
6. Section name prefix for artifacts (e.g., `happy`, `mobile`, `negatives-ceo`)
7. Prior-run selector cache path when applicable

**Parallelism** (`${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md` § Parallelism):
- Within a persona group: dispatch all runners in ONE assistant message with multiple Task calls. They run concurrently; wait until every runner's completion notification has arrived (no polling). Runners write distinct `runner-<section>.json` artifacts, so their writes don't collide.
- Between persona groups: serialize — once every runner of the previous group has finished, run reset, then dispatch group N+1.

A runner is complete iff its `runner-<section>.json` exists. Nothing else records dispatch state — there are no agent IDs to track.

**Per runner completion**:
- Verify `runner-<section>.json` exists at the expected path; if missing, mark that runner FAILED (synthesis still runs with available data)
- Strip `runner_reasoning` / `narrative_thoughts` and any free-text "thought" keys before saving stripped copies under `.sparkle/e2e/artifacts/<run-id>/runner-<section>.stripped.json` for the synthesizer

**Runner failure handling**:
- If a runner errors out mid-run, capture the partial JSON it wrote under a name that is NOT `runner-<section>.json` (so the artifact-exists rule does not read it as complete), and continue with the remaining runners
- If ALL runners in a section fail, emit a Blocker pseudo-finding ("Runner agent crashed for section: <section>") and continue to synthesis with whatever succeeded

---

### Core Web Vitals

Every runner ran `context/verify/web-vitals.js` on each page it run and kept the sealed lines
in its `web_vitals` array (`agents/e2e-runner-agent.md § Core Web Vitals`). Read them with the script, not by eye:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/web-vitals.sh .sparkle/e2e/artifacts/<run-id>/
```

It reads the runners' own `runner-<section>.json` files (never the `.stripped.json` copies),
checks each line's seal, and prints each metric's p75 against web.dev's "good" threshold, then
the share of the three that are good (`docs/quality-programme-design.md` § Core Web Vitals, read from the browser walk). Keep every line
it printed, `not covered — <why>` included, for the synthesizer (§ Spawn Synthesizer Agent, item 7). Run it
whether or not latency is on: it only reads files, and the report shows the numbers either way.
It is not a finding and does not change the result. The evidence line is written later, from
the same files, by the capture (§ The capture).

---

### Backend latency

Latency's cadence is `verify`: build wrote its evidence line `pending`, and both halves are read
now. The web vitals step above was the UI half. The other half is the Apdex score of the project's own latency
command (`.sparkle/profile.md` § Commands § Latency), which starts its own service,
sends its requests and stops it. Run it once for the task, after the runners have finished, from
the task's worktree (or checkout):

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/latency-apdex.sh --verify --task .sparkle/tasks/<slug>.md .
```

The script decides for itself whether the task is API work, from the files the task changed
since it branched; its first line, `surface: api|ui|api, ui|none`, says what it found. A task with
no API surface prints `skipped` and runs nothing. Keep the lines it printed for the summary. Like
the web vitals step it is not a finding and does not change the result; it keeps a record
(`<git dir>/sparkle-reports/<slug>/latency.txt`) that the capture's `quality-evidence.sh --verify`
reads, so the number is computed by a script and copied by no model. Run it whether or not latency
is on: with latency off it says so and stops.

---

### Spawn Synthesizer Agent

Use **Task tool** with `subagent_type: "sparkle:e2e-synthesizer-agent"`, `model: "sonnet"`, `description: "SH · E2E synthesis for run <run-id>"`, and wait for its completion notification. The prompt includes the following, since the synthesizer has no other source for them:

1. Paths to all `runner-<section>.stripped.json` files (NOT the originals — the stripped variants)
2. The journey doc path
3. `ux-patterns.md` content + a content hash (sha-256 of the file contents at run time, recorded in the report header). With `--skip-ux-check` or `ux_first_run`, leave it out and tell the synthesizer to skip its conformance pass; with `ux_first_run` also tell it to write `Skipped: no ux-patterns.md yet. A draft is on the sparkle/admin PR for review.` in the report's UX Pattern Conformance section
4. The profile's Personas section (from § Load All Inputs)
5. Run metadata: run_id, journey id, task slug (if applicable), feature slug (if applicable), environment base URL, plugin version, ISO 8601 timestamp, sections covered
6. Output paths:
   - Report: `.sparkle/e2e/e2e-<slug>.md` or `.sparkle/e2e/e2e-<journey-id>-<YYYYMMDD-HHMM>.md`
   - Artifacts directory (read-only for synthesizer): `.sparkle/e2e/artifacts/<run-id>/`
7. The `web-vitals:` lines the web vitals step printed, verbatim

The dispatch blocks and returns the synthesizer's result — parse its `SYNTHESIZER STATUS` line and counts from that return (no polling).

---

### Draft `ux-patterns.md` (first run only)

When `ux_first_run` is set and `--skip-ux-check` is not, load
`${CLAUDE_PLUGIN_ROOT}/context/verify/ux-ingest.md` and run it: `e2e-runner-agent` runs the app
in its draft mode and drafts the file, which goes on the `sparkle/admin` PR for a human to correct. This runs
whether the result is PASS or FAIL. Its hand-review note goes into the report (§ Report Completion). A later run
finds the file and does not do this.

---

### Decision Gate on Blocker Findings

```
IF Blocker count > 0:
    ├─> The run FAILS. A journey a user cannot complete is a build problem:
    │     the next step is /sparkle:build (a task that drops `spec` runs it too),
    │     then this command again.
    └─> Proceed to the commit and the report

IF Blocker count == 0:
    └─> Proceed to the commit and the report
```

---

### Git Commit E2E Artifacts

**Pre-commit checks**:
- Verify `.auth/` is in `.gitignore` (use **Grep**); if not, refuse to commit and warn the user
- Read `sparkle-config.md` `## E2E` `artifact_git_policy` (default: `ignore`)

**Commit composition**:
- Always include: `.sparkle/e2e/e2e-*.md` (the report)
- When `e2e-init.md` added the vault path to `.gitignore`: include `.gitignore`
- When `mode == task`: include the task file (`.sparkle/tasks/<slug>.md`) report-link update, committed to the task's task branch
- When `artifact_git_policy: commit`: also include `.sparkle/e2e/artifacts/<run-id>/` (the screenshots are not in it: the Chrome tool saved them elsewhere, and only the paths in the runner JSON travel)
- When `artifact_git_policy: ignore` (default): exclude artifacts; user keeps them locally

Use the project's standard commit message convention. Suggested format:

```
e2e: <slug> run <run-id> — <PASS | PASS_WITH_MAJOR_FINDINGS | FAIL>

Blocker=N Major=N Minor=N
Sections covered: <list>
```

If the project uses a worktree (per `tasks/<slug>.md` `**Worktree**` field), commit there. Otherwise commit at repo root.

Do NOT push. Pushing happens during `/sparkle:close` (or per the team's convention).

---

### Report Completion

If this run set up anything (the E2E config, the `## E2E` section, the `ux-patterns.md` draft),
say so first, in one line each, with the admin PR's link: those files are on the
`sparkle/admin` PR, not on this task's branch. When the ux-patterns draft ran (§ Draft ux-patterns.md), add its hand-review note
(`context/verify/ux-ingest.md` § Show the hand-review note).

Display to the user:

**On FAIL (Blocker > 0)**:
```
✗ E2E FAIL — <slug> (run <run-id>)

Counts: Blocker=N Major=N Minor=N
Confidence: high=N medium=N low=N

Blocker findings detected.

Report: .sparkle/e2e/e2e-<id>.md   (the build reads it)
After the build, run /sparkle:verify again to check the fixes.

Next likely: /sparkle:build <slug>   (in a fresh session: earlier steps' context adds cost)
```

**On PASS / PASS_WITH_MAJOR_FINDINGS**:
```
✓ E2E <PASS | PASS_WITH_MAJOR_FINDINGS> — <slug> (run <run-id>)

Counts: Blocker=0 Major=N Minor=N

Report: .sparkle/e2e/e2e-<id>.md

Next likely: /sparkle:close   (in a fresh session: earlier steps' context adds cost)
```

Do not start the next command yourself: the person runs it.

### The capture

Unless the result is `FAIL`, load `${CLAUDE_PLUGIN_ROOT}/context/verify/capture.md` and write
the capture. It is the last thing a verify run does, whichever mode ran. Give it this run's
directory, `.sparkle/e2e/artifacts/<run-id>/`: `capture.md § Fill the lines build left pending` fills every `pending` evidence line a
`verify`-cadence dimension left at build (latency, today) from it and from the record the latency step wrote (§ Backend latency).

---

## Error Handling

| Situation                                                          | Behavior                                                                                                |
|--------------------------------------------------------------------|---------------------------------------------------------------------------------------------------------|
| Claude-in-Chrome MCP unreachable mid-run                           | Emit Blocker finding "E2E infrastructure failure"; pause execution; offer resume after user reconnects |
| Auth token expired in `token` mode                                 | Auto-fallback to `login` if `token+fallback`; else emit Blocker finding and stop                       |
| Journey step references selector that doesn't exist                | Runner emits Blocker finding with actual DOM snapshot; continue to next step                           |
| Runner triggers `window.alert/confirm` (should be prevented)       | Runner session locks — emit Blocker finding, flush partial results, terminate that runner's tab        |
| Parallel runner conflicts (data seeded by runner A visible to B)   | Journey doc must declare data isolation; if not, synthesizer flags as Journey Doc issue                 |
| No Blocker findings but 50+ Major findings                  | Result remains PASS_WITH_MAJOR_FINDINGS; synthesizer surfaces "high noise" warning                     |
| Journey file not found                                             | Phase gate STOPs with creation instructions                                                             |
| `ux-patterns.md` empty / placeholder                               | Synthesizer skips conformance pass, emits Major finding; does NOT block PASS                      |
| `ux-patterns.md` missing (first run)                              | Gate sets `ux_first_run`; conformance pass skipped and the report says so; the ux-patterns draft writes the file |
| `e2e-config.md` missing, nobody can be asked                       | Gate prints SETUP NEEDED with the missing answers and STOPs; nothing is written                         |
| Multiple journeys for same task                                    | STOP: "More than one journey matches <slug>." `Fix: run /sparkle:verify <slug> --journey <id>`        |
| Runner JSON missing reasoning fields after orchestrator strip      | Synthesizer logs warning and proceeds (no impact)                                                       |

---

## Security Considerations

- **Credentials**: E2E reads `.auth/*.json` and environment variables. The credential vault is in `.gitignore` (verified in the commit step, § Git Commit E2E Artifacts), so tokens are never committed. Nothing the run writes may carry token contents — only paths.
- **Screenshots**: May contain test-account PII. Artifacts are gitignored by default (`artifact_git_policy: ignore`); teams that want them committed opt in explicitly.
- **Persona override**: When the supplied address doesn't match the project's documented test-account pattern, warn the user before proceeding.
- **No prod E2E**: refuse environments where `name: prod` is set. There is no override flag.
- **Console log scraping**: runner `read_console_messages` calls are pattern-filtered. Unfiltered console output can leak unrelated logs into the report.

---

## Observability

Per Sparkle observability standards:

- Each runner emits structured JSON to `.claude-logs/e2e-<run-id>-runner-<section>.log`
- Synthesizer log: `.claude-logs/e2e-<run-id>-synth.log`
- Each entry includes: `runId`, `section`, `stepNumber`, `persona`, `traceId` (W3C)
- `.claude-logs/` is cleaned at the end of `/sparkle:close` (existing Sparkle behavior)

---

## Workflow Integration

Recommended placement, by whether the task keeps `spec`:

| Task | Workflow with E2E                                                                                                                  |
|-------|------------------------------------------------------------------------------------------------------------------------------------|
| drops spec | `/sparkle:build <slug>` → `/sparkle:verify` → `/sparkle:close`                                                        |
| keeps spec | `/sparkle:spec <slug>` → `/sparkle:build` → **`/sparkle:verify`** → `/sparkle:close` |

**E2E FAIL → Build**: User invokes `/sparkle:build <slug>`. Build reads the report and treats Blocker findings as task work. Re-run `/sparkle:verify` after build completes.

**E2E PASS → Close**: User invokes `/sparkle:close`.

**Neither path is auto-invoked by `/sparkle:verify`.** Report and exit; user drives next.

`/sparkle:close` requires a verify report that is not FAIL, or a graph that drops `verify` with an approved reason (`phase-gates.md` § Phase Gate: /sparkle:close, the verify-ran check).

---

## Usage

```
/sparkle:verify add-newsletter-distribution           # task-scoped; resolves journey from task or feature
/sparkle:verify 18-admin-comms-workshops              # journey-id direct
/sparkle:verify add-newsletter-distribution --sections happy,mobile   # explicit sections
/sparkle:verify add-newsletter-distribution --sections all            # full full run (~12-16 min)
/sparkle:verify add-newsletter-distribution --sections errors         # only error scenarios
/sparkle:verify <slug> --skip-ux-check               # no UX-conformance pass and no ux-patterns.md draft
/sparkle:verify add-newsletter-distribution --persona-override admin=test@example.com,ceo=ceo@example.com
```

---

## Where an E2E run leaves the item

There is no E2E-specific status vocabulary in the task file — the run's report
(`.sparkle/e2e/e2e-*.md`, committed in the commit step) carries the result:

| Report result | Meaning | What comes next |
|---|---|---|
| PASS / PASS_WITH_MAJOR_FINDINGS | no Blocker findings | `/sparkle:close` |
| FAIL | Blocker findings; the journey does not work | `/sparkle:build` |
| no report | the run stopped part-way | re-run `/sparkle:verify`; it starts a fresh run |

---

## Next Steps

After `/sparkle:verify`:
- **FAIL**: `/sparkle:build <slug>` to address Blocker findings, then re-run `/sparkle:verify`
- **PASS**: `/sparkle:close`
