# Verify — the browser walk

**Loaded by** `${CLAUDE_PLUGIN_ROOT}/commands/verify.md`, which is all `/sparkle:verify`
does. Drives a real Chromium instance (via Claude-in-Chrome MCP) through a
documented user journey under a specific persona. Emits a categorized findings report
and, on PASS, a framework-agnostic E2E test specification that `/sparkle:build`
implements.

This is a validation phase, not a phase-completion milestone. It is required: `/sparkle:close`
needs its report, or a human-written reason for dropping it (`phase-gates.md` §
Phase Gate: /sparkle:close, check 2).

`commands/verify.md` has already run the preflight and handled the retired `e2e` word and
`--taxonomy` flag before loading this file; its deltas (slug-or-journey resolution, the
E2E phase gate) are stated there. The gate also does the first-walk setup: with no
`e2e-config.md` it runs the interview in `context/verify/e2e-init.md` (or, when nobody can be
asked, prints what is missing and stops), so a project needs nothing set up beforehand.

## Architecture Overview

```
/sparkle:verify (Orchestrator — Sonnet)
    │
    ├─ Entry     preflight.md — context line, discovery, slug, sync, branch,
    │            phase gate (sets up e2e-config.md itself when it is missing).
    ├─ Step 0    Parse args + resolve journey source
    ├─ Step 0.5  Assign the run id
    ├─ Step 1    Load all inputs (journey, e2e-config, ux-patterns, etc.)
    ├─ Step 2    Bootstrap browser session (tabs_context_mcp, capability probe)
    │
    ├─ Step 3    Dispatch walker agents per section, grouped by persona
    │            ├─ happy:     serial walker
    │            ├─ mobile:    parallel walker (mobile viewport)
    │            ├─ negatives: one walker per negative path (parallel where same-persona)
    │            └─ errors:    one walker per error scenario (parallel where same-persona)
    │
    ├─ Step 3.5  Core Web Vitals: scripts/web-vitals.sh over the walker files
    ├─ Step 3.6  Backend latency: scripts/latency-apdex.sh --verify, when the task changed an API
    ├─ Step 4    Spawn Synthesizer agent — strips walker reasoning,
    │            applies evidence gate, dedupes, severity rubric, ux conformance
    ├─ Step 4.5  First walk with no ux-patterns.md: ux-walker-agent drafts one
    │
    ├─ Step 5    Decision gate
    │            ├─ Blocker > 0 → STOP, direct user to /sparkle:build
    │            └─ Blocker == 0 → proceed to Step 6
    │
    ├─ Step 6    Spawn E2E Spec Writer agent — framework-agnostic spec
    ├─ Step 7    Git commit E2E artifacts
    ├─ Step 8    Report completion (do NOT auto-invoke /sparkle:build)
    └─ Step 9    The capture (context/verify/capture.md), unless the result is FAIL
```

## Sparkle Integration

**Reads from:**
- `.sparkle/tasks/<slug>.md` — task → journey resolution; execution state. Read from the task's branch tip: `git show <type>/<slug>:.sparkle/tasks/<slug>.md`
- `.sparkle/roadmap/<feat-slug>.md` — feature → journey resolution. Resolve the task's `feature:` frontmatter, then `git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md` (`metadata_branch` from `.sparkle/sparkle-config.md`)
- `.sparkle/design/<slug>-*-user-journey.md` — primary journey location (design-user-journey-agent output)
- `.sparkle/e2e-journeys/<journey-id>.md` — secondary journey location (cross-task / persistent journeys)
- `.sparkle/sparkle-config.md` — `## E2E` section (default_sections, default_skip_ux_check, etc.); optional, written by the setup interview (`e2e-init.md`). No section means every key takes its fallback below, with no error
- `.sparkle/e2e-config.md` — base URL, persona map, auth, isolation strategy
- `.sparkle/ux-patterns.md` — UX consistency rules

The three setup files (`e2e-config.md`, the `## E2E` section, `ux-patterns.md`) are read from the
first place that has them: the working tree, the `chore/sparkle-admin` tip, then `<metadata_branch>`
(`context/phase-gates/e2e-gate.md`), because setup commits them on the admin PR, not on the task's branch.
- `.sparkle/profile.md` — its Personas section, and its Testing section for the E2E framework the spec writer uses (printed by `profile-check.sh --print`, Step 1)
- `.sparkle/e2e/artifacts/<prior-run-id>/walker-<section>.json` — prior-run selector cache
- `.auth/<persona>.json` — pre-captured auth tokens (token mode)

**Creates:**
- `.sparkle/e2e-config.md`, the `## E2E` section and `.sparkle/ux-patterns.md`, on the first walk only, each on the `chore/sparkle-admin` PR (`e2e-init.md`, `ux-ingest.md`)
- `.sparkle/e2e/e2e-<slug>.md` — E2E report (task-scoped)
- `.sparkle/e2e/e2e-<journey-id>-<YYYYMMDD-HHMM>.md` — E2E report (journey-scoped)
- `.sparkle/e2e/spec-<slug>-e2e.md` — E2E spec (on PASS, task-scoped)
- `.sparkle/e2e/spec-<journey-id>-<YYYYMMDD-HHMM>-e2e.md` — E2E spec (on PASS, journey-scoped)
- `.sparkle/e2e/artifacts/<run-id>/*.png` and `*.gif` — screenshots, GIFs

**Updates:**
- `.sparkle/tasks/<slug>.md` — the report link, committed to the task's feature branch (no separate registry in v2)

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
5. **DO NOT TRIGGER NATIVE BROWSER DIALOGS** — `window.alert/confirm/prompt` lock the MCP session. Walkers must detect these affordances and emit a Blocker finding instead.
6. **SAME-PERSONA-ONLY isolation by default** — walkers under different personas serialize (cookie jar collision risk). Auto-strategy probes for incognito and falls back; full incognito is reserved for a future Claude-in-Chrome release.
7. **STATE TRACKING** — none beyond the run's own files. The report (Step 4) carries the run's result; the run artifacts under `.sparkle/e2e/artifacts/<run-id>/` are its progress record, and unlike a status line they can be checked. A run that stops part-way is not continued: run `/sparkle:verify` again, which starts a fresh run.

## Orchestration Workflow

### Step 0: Parse Args + Resolve Journey

**Arguments**: `$ARGUMENTS`. `commands/verify.md` has already dropped a leading `e2e`
token, if there was one; everything below reads the remainder.

```
IF no argument remains:
    STOP with: "Usage: /sparkle:verify <slug | journey-id> [--sections csv] [--skip-ux-check] [--max-tabs N] [--persona-override role=email,...]"
```

Parse:
- Positional: a task `<slug>` OR a journey-id (e.g., `18-admin-comms-workshops`).
- `--sections csv` — defaults resolved per §4.1 below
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

Validate sections are in the vocabulary; unknown values STOP with usage error.

**Journey resolution order**:
1. `--journey <id>` flag → look in `.sparkle/e2e-journeys/<id>.md` (use **Glob**); else error
2. Positional task `<slug>`:
   a. Read the task file from the task's branch tip: `git show <type>/<slug>:.sparkle/tasks/<slug>.md`; if it references a journey doc by path, use that path
   b. Otherwise, **Glob** `.sparkle/design/<slug>-*-user-journey.md` and drop a match that belongs to a longer task slug (`${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md` § Journey and design files) — if exactly one match is left, use it
   c. Otherwise, resolve the task's `feature:` frontmatter and read `git show <metadata_branch>:.sparkle/roadmap/<feat-slug>.md`, then check `.sparkle/e2e-journeys/<feature-slug>.md` (**Glob**)
   d. Otherwise: STOP with creation instructions (run `/sparkle:spec` for a task-scoped journey, or hand-author one from `${CLAUDE_PLUGIN_ROOT}/templates/journey-template.md` at `.sparkle/e2e-journeys/<id>.md`)
3. Positional value matches `^\d+-` → treat as journey-id; **Glob** `.sparkle/e2e-journeys/<id>.md`. Anything else is treated as a task slug per step 2; if no in-flight branch or task file exists for it, fall back to the `e2e-journeys/` lookup before erroring

Set `mode = task | journey` for downstream artifact naming.

---

### Step 0.5: Resolve the Run

Assign a fresh `run_id = <ISO-8601 short uuid>`, in both modes. Every invocation is
a new run; an earlier run's artifacts are left where they are and not reused.

Log `▶️  STARTING E2E RUN <run-id>`.

#### What the phase gate checked before you got here

It has already run — this list is here because these checks are unusually
specific to E2E, not because this step performs them. They live in
`${CLAUDE_PLUGIN_ROOT}/context/phase-gates/e2e-gate.md`.

1. Journey file exists (design or e2e-journeys path resolved)
2. `.sparkle/e2e-config.md` exists, or the setup interview just wrote it (else, when nobody can be asked: the SETUP NEEDED block, and stop)
3. `.sparkle/ux-patterns.md` exists (skipped if `--skip-ux-check`); if it does not, `ux_first_walk` is set: the UX pass is skipped this run and Step 4.5 drafts the file
3.1. ux-patterns.md cross-file duplication soft-warning (non-blocking — injects a Major finding)
4. Claude-in-Chrome MCP reachable (`tabs_context_mcp` ping with 10s timeout)
5. Isolation strategy feasibility (only when `incognito` is the configured strategy)
6. Task readiness (only when a task slug is provided): every phase built and
   approved (`scripts/phase-approval-check.sh --all-built`), or for a task that drops `spec` a
   commit on the branch outside `.sparkle/`

---

### Step 1: Load All Inputs

Read into orchestrator context:
- The resolved journey doc — parse sections (happy / mobile / negatives / errors) and per-section: steps, Verify checklist, Cleanup, Actor (persona role per step)
- `e2e-config.md` — base URL for the resolved environment (default from `sparkle-config.md` `default_environment`, fallback to first env marked `Default: yes`)
- `ux-patterns.md` (skip if `--skip-ux-check` or `ux_first_walk`)
- The profile's Personas and Testing sections, from the metadata branch: `bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh --print personas,testing --ref <metadata_branch>`. A section the project has no answer for prints nothing, and a `STALE` line first means a project doc it digests has changed since ignite (a warning; carry on). The E2E framework is the Testing section's E2E line, for the spec writer
- All of `.sparkle/e2e/artifacts/<prior-run-id>/walker-*.json` for selector cache (when re-running)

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

If unreachable after one retry, emit a Blocker pseudo-finding ("E2E infrastructure failure: base URL unreachable") and STOP.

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
3. `e2e-config.md` persona-map for this role
4. STOP with: "Cannot resolve persona for role=<role>. Add to e2e-config.md or use --persona-override."

**Group walker jobs by resolved persona**. Within a persona group, walkers run in parallel up to `max_parallel_tabs`. Across persona groups, walkers serialize.

**Cookie/storage reset between persona groups** (mandatory):
1. In a persisting tab, `mcp__claude-in-chrome__javascript_tool`: `localStorage.clear(); sessionStorage.clear();`
2. Navigate to base URL + `logout_url` from `e2e-config.md` (or issue `document.cookie` clears for each name in `auth_cookies_to_clear`)
3. Verify logout by re-navigating to a protected route and confirming redirect to login

If reset fails (no logout URL configured AND cookies persist), emit a Blocker finding and STOP.

**Dispatch**:

**Dispatch convention (P0-3)**: order every agent prompt in this command
stable-prefix-first (output format = byte-stable cacheable prefix — the methodology
is the agent's own system prompt, never a pointer to re-read), variable per-dispatch
data (section, role, run metadata) LAST, per
`${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`.

For each walker job, use the **Task tool** with `subagent_type: "sparkle:e2e-walker-agent"`, `model: "sonnet"`, `run_in_background: false` (synchronous — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`), `description: "SH · E2E walker for <section> as <role>"`. The prompt MUST include:

1. The section subset of the journey doc (parsed step list, Verify checklist, Cleanup)
2. Resolved persona role + test account email + auth reference
3. `e2e-config.md` content snapshot (base URL, viewport for this walker, auth strategy, default timeout)
4. `ux-patterns.md` content (when neither `--skip-ux-check` nor `ux_first_walk` is set)
5. Run-scoped artifact output directory: `.sparkle/e2e/artifacts/<run-id>/`
6. Section name prefix for artifacts (e.g., `happy`, `mobile`, `negatives-ceo`)
7. Prior-run selector cache path when applicable

**Parallelism** (foreground-concurrent — `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`):
- Within a persona group: dispatch all walkers in ONE assistant message with multiple Task calls, **each `run_in_background: false`**. They run concurrently and all return in that turn — read each walker's result directly (no notifications, no polling). Walkers write distinct `walker-<section>.json` artifacts, so their writes don't collide.
- Between persona groups: serialize — the previous group's calls have already returned (they blocked), so run reset, then dispatch group N+1.

A walker is complete iff its `walker-<section>.json` exists. Nothing else records dispatch state — there are no agent IDs to track, because dispatch is synchronous.

**Per walker completion**:
- Verify `walker-<section>.json` exists at the expected path; if missing, mark that walker FAILED (synthesis still runs with available data)
- Strip `walker_reasoning` / `narrative_thoughts` and any free-text "thought" keys before saving stripped copies under `.sparkle/e2e/artifacts/<run-id>/walker-<section>.stripped.json` for the synthesizer

**Walker failure handling**:
- If a walker errors out mid-run, capture the partial JSON it wrote under a name that is NOT `walker-<section>.json` (so the artifact-exists rule does not read it as complete), and continue with the remaining walkers
- If ALL walkers in a section fail, emit a Blocker pseudo-finding ("Walker agent crashed for section: <section>") and continue to synthesis with whatever succeeded

---

### Step 3.5: Core Web Vitals

Every walker ran `context/verify/web-vitals.js` on each page it walked and kept the sealed lines
in its `web_vitals` array (walker Step 4h). Read them with the script, not by eye:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/web-vitals.sh .sparkle/e2e/artifacts/<run-id>/
```

It reads the walkers' own `walker-<section>.json` files (never the `.stripped.json` copies),
checks each line's seal, and prints each metric's p75 against web.dev's "good" threshold, then
the share of the three that are good (`docs/quality-programme-design.md` § 69). Keep every line
it printed, `not covered — <why>` included, for the synthesizer (Step 4, item 7). Run it
whether or not latency is on: it only reads files, and the report shows the numbers either way.
It is not a finding and does not change the result. The evidence line is written later, from
the same files, by the capture (Step 9).

---

### Step 3.6: Backend latency

Latency's cadence is `verify`: build wrote its evidence line `pending`, and both halves are read
now. Step 3.5 was the UI half. The other half is the Apdex score of the project's own latency
command (`.sparkle/profile.md` § Commands § Latency), which starts its own service,
sends its requests and stops it. Run it once for the task, after the walkers have finished, from
the task's worktree (or checkout):

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/latency-apdex.sh --verify --task .sparkle/tasks/<slug>.md .
```

The script decides for itself whether the task is API work, from the files the task changed
since it branched; its first line, `surface: api|ui|api, ui|none`, says what it found. A task with
no API surface prints `skipped` and runs nothing. Keep the lines it printed for the summary. Like
Step 3.5 it is not a finding and does not change the result; it keeps a record
(`<git dir>/sparkle-reports/<slug>/latency.txt`) that the capture's `quality-evidence.sh --verify`
reads, so the number is computed by a script and copied by no model. Run it whether or not latency
is on: with latency off it says so and stops.

---

### Step 4: Spawn Synthesizer Agent

Use **Task tool** with `subagent_type: "sparkle:e2e-synthesizer-agent"`, `model: "sonnet"`, `run_in_background: false` (synchronous), `description: "SH · E2E synthesis for run <run-id>"`. The prompt MUST include:

1. Paths to all `walker-<section>.stripped.json` files (NOT the originals — the stripped variants)
2. The journey doc path
3. `ux-patterns.md` content + a content hash (sha-256 of the file contents at run time, recorded in the report header). With `--skip-ux-check` or `ux_first_walk`, leave it out and tell the synthesizer to skip its conformance pass; with `ux_first_walk` also tell it to write `Skipped: no ux-patterns.md yet. A draft is on the chore/sparkle-admin PR for review.` in the report's UX Pattern Conformance section
4. The profile's Personas section (from Step 1)
5. Run metadata: run_id, journey id, task slug (if applicable), feature slug (if applicable), environment base URL, plugin version, ISO 8601 timestamp, sections walked
6. Output paths:
   - Report: `.sparkle/e2e/e2e-<slug>.md` or `.sparkle/e2e/e2e-<journey-id>-<YYYYMMDD-HHMM>.md`
   - Artifacts directory (read-only for synthesizer): `.sparkle/e2e/artifacts/<run-id>/`
7. The `web-vitals:` lines Step 3.5 printed, verbatim

The dispatch blocks and returns the synthesizer's result — parse its `SYNTHESIZER STATUS` line and counts from that return (no polling).

---

### Step 4.5: Draft `ux-patterns.md` (first walk only)

When `ux_first_walk` is set and `--skip-ux-check` is not, load
`${CLAUDE_PLUGIN_ROOT}/context/verify/ux-ingest.md` and run it: `ux-walker-agent` walks the app
and drafts the file, which goes on the `chore/sparkle-admin` PR for a human to correct. This runs
whether the result is PASS or FAIL. Its hand-review note goes into Step 8's report. A later walk
finds the file and does not do this.

---

### Step 5: Decision Gate on Blocker Findings

```
IF Blocker count > 0:
    ├─> The run FAILS. A journey a user cannot complete is a build problem:
    │     the next step is /sparkle:build (a task that drops `spec` runs it too),
    │     then this command again.
    ├─> Skip Step 6 (no E2E spec on FAIL)
    └─> Proceed to Step 7 (commit) and Step 8 (report)

IF Blocker count == 0:
    └─> Proceed to Step 6
```

---

### Step 6: Spawn E2E Spec Writer Agent (PASS only)

Use **Task tool** with `subagent_type: "sparkle:e2e-spec-writer-agent"`, `model: "haiku"`, `run_in_background: false` (synchronous), `description: "HM · E2E spec writer for run <run-id>"`. The prompt MUST include:

1. The journey doc path
2. Paths to all walker output JSONs (you may pass the unstripped originals here — spec writer needs `confirmed_selectors` and `observed_waits`, not findings)
3. The profile's Testing section (from Step 1, for framework detection)
4. Run metadata
5. Output path:
   - `.sparkle/e2e/spec-<slug>-e2e.md` or `.sparkle/e2e/spec-<journey-id>-<YYYYMMDD-HHMM>-e2e.md`

The dispatch blocks and returns — then verify the spec file exists.

---

### Step 7: Git Commit E2E Artifacts

**Pre-commit checks**:
- Verify `.auth/` is in `.gitignore` (use **Grep**); if not, refuse to commit and warn the user
- Read `sparkle-config.md` `## E2E` `artifact_git_policy` (default: `ignore`)

**Commit composition**:
- Always include: `.sparkle/e2e/e2e-*.md` (the report), `.sparkle/e2e/spec-*-e2e.md` (the spec, if produced)
- When `e2e-init.md` added the vault path to `.gitignore`: include `.gitignore`
- When `mode == task`: include the task file (`.sparkle/tasks/<slug>.md`) report-link update, committed to the task's feature branch
- When `artifact_git_policy: commit`: also include `.sparkle/e2e/artifacts/<run-id>/`
- When `artifact_git_policy: ignore` (default): exclude artifacts; user keeps them locally

Use the project's standard commit message convention. Suggested format:

```
e2e: <slug> run <run-id> — <PASS | PASS_WITH_MAJOR_FINDINGS | FAIL>

Blocker=N Major=N Minor=N
Sections walked: <list>
```

If the project uses a worktree (per `tasks/<slug>.md` `**Worktree**` field), commit there. Otherwise commit at repo root.

Do NOT push. Pushing happens during `/sparkle:close` (or per the team's convention).

---

### Step 8: Report Completion

If this walk set up anything (the E2E config, the `## E2E` section, the `ux-patterns.md` draft),
say so first, in one line each, with the admin PR's link: those files are on the
`chore/sparkle-admin` PR, not on this task's branch. When Step 4.5 ran, add its hand-review note
(`context/verify/ux-ingest.md` § Show the hand-review note).

Display to the user:

**On FAIL (Blocker > 0)**:
```
✗ E2E FAIL — <slug> (run <run-id>)

Counts: Blocker=N Major=N Minor=N
Confidence: high=N medium=N low=N

Blocker findings detected. Do NOT proceed to E2E spec generation yet.

Report: .sparkle/e2e/e2e-<id>.md

Recommended next step:
  /sparkle:build <slug>

Feed this report path to the build cycle:
  .sparkle/e2e/e2e-<id>.md

After the build, re-run /sparkle:verify to validate the fixes.
```

**On PASS / PASS_WITH_MAJOR_FINDINGS**:
```
✓ E2E <PASS | PASS_WITH_MAJOR_FINDINGS> — <slug> (run <run-id>)

Counts: Blocker=0 Major=N Minor=N

Report: .sparkle/e2e/e2e-<id>.md
E2E Spec: .sparkle/e2e/spec-<id>-e2e.md (Target: <framework>)

Recommended next step:
  /sparkle:close

The spec is framework-agnostic; nothing in Sparkle reads it back.

Do NOT auto-invoke /sparkle:build. The user drives the next step.
```

### Step 9: The capture

Unless the result is `FAIL`, load `${CLAUDE_PLUGIN_ROOT}/context/verify/capture.md` and write
the capture. It is the last thing a verify run does, whichever mode ran. Give it this run's
directory, `.sparkle/e2e/artifacts/<run-id>/`: its Step 0 fills every `pending` evidence line a
`verify`-cadence dimension left at build (latency, today) from it and from Step 3.6's record.

---

## Error Handling

| Situation                                                          | Behavior                                                                                                |
|--------------------------------------------------------------------|---------------------------------------------------------------------------------------------------------|
| Claude-in-Chrome MCP unreachable mid-run                           | Emit Blocker finding "E2E infrastructure failure"; pause execution; offer resume after user reconnects |
| Auth token expired in `token` mode                                 | Auto-fallback to `login` if `token+fallback`; else emit Blocker finding and stop                       |
| Journey step references selector that doesn't exist                | Walker emits Blocker finding with actual DOM snapshot; continue to next step                           |
| Walker triggers `window.alert/confirm` (should be prevented)       | Walker session locks — emit Blocker finding, flush partial results, terminate that walker's tab        |
| Parallel walker conflicts (data seeded by walker A visible to B)   | Journey doc must declare data isolation; if not, synthesizer flags as Journey Doc issue                 |
| No Blocker findings but 50+ Major findings                  | Result remains PASS_WITH_MAJOR_FINDINGS; synthesizer surfaces "high noise" warning                     |
| Journey file not found                                             | Phase gate STOPs with creation instructions                                                             |
| `ux-patterns.md` empty / placeholder                               | Synthesizer skips conformance pass, emits Major finding; does NOT block PASS                      |
| `ux-patterns.md` missing (first walk)                              | Gate sets `ux_first_walk`; conformance pass skipped and the report says so; Step 4.5 drafts the file |
| `e2e-config.md` missing, nobody can be asked                       | Gate prints SETUP NEEDED with the missing answers and STOPs; nothing is written                         |
| Multiple journeys for same task                                    | STOP and prompt user; user re-invokes with `--journey <id>` to disambiguate                             |
| Walker JSON missing reasoning fields after orchestrator strip      | Synthesizer logs warning and proceeds (no impact)                                                       |

---

## Security Considerations

- **Credentials**: E2E reads `.auth/*.json` and environment variables. The credential vault MUST be in `.gitignore` (verified at Step 7). The spec must never commit token contents — only paths.
- **Screenshots**: May contain test-account PII. Artifacts are gitignored by default (`artifact_git_policy: ignore`); teams that want them committed opt in explicitly.
- **Persona override**: When the supplied address doesn't match the project's documented test-account pattern, warn the user before proceeding.
- **No prod E2E**: refuse environments where `name: prod` is set. There is no override flag.
- **Console log scraping**: walker `read_console_messages` calls MUST be pattern-filtered. Unfiltered console output can leak unrelated logs into the report.

---

## Observability

Per Sparkle observability standards:

- Each walker emits structured JSON to `.claude-logs/e2e-<run-id>-walker-<section>.log`
- Synthesizer log: `.claude-logs/e2e-<run-id>-synth.log`
- E2E Spec Writer log: `.claude-logs/e2e-<run-id>-spec.log`
- Each entry includes: `runId`, `section`, `stepNumber`, `persona`, `traceId` (W3C)
- `.claude-logs/` is cleaned at the end of `/sparkle:close` (existing Sparkle behavior)

---

## Workflow Integration

Recommended placement, by whether the task keeps `spec`:

| Task | Workflow with E2E                                                                                                                  |
|-------|------------------------------------------------------------------------------------------------------------------------------------|
| drops spec | `/sparkle:build <slug>` → `/sparkle:verify` → `/sparkle:close`                                                        |
| keeps spec | `/sparkle:spec <slug>` → `/sparkle:build` → **`/sparkle:verify`** → `/sparkle:build` (E2E impl) → `/sparkle:close` |

**E2E FAIL → Build**: User invokes `/sparkle:build <slug>`. Build reads the report and treats Blocker findings as task work. Re-run `/sparkle:verify` after build completes.

**E2E PASS → Build (E2E implementation)**: User invokes `/sparkle:build <slug>`. Build reads the spec and implements it as runnable E2E tests using the project's existing test-writer agent + detected framework.

**Neither path is auto-invoked by `/sparkle:verify`.** Report and exit; user drives next.

`/sparkle:close` requires a verify report that is not FAIL, or a graph that drops `verify` with an approved reason (`phase-gates.md` § Phase Gate: /sparkle:close, check 2).

---

## Usage

```
/sparkle:verify add-newsletter-distribution           # task-scoped; resolves journey from task or feature
/sparkle:verify 18-admin-comms-workshops              # journey-id direct
/sparkle:verify add-newsletter-distribution --sections happy,mobile   # explicit sections
/sparkle:verify add-newsletter-distribution --sections all            # full walkthrough (~12-16 min)
/sparkle:verify add-newsletter-distribution --sections errors         # only error scenarios
/sparkle:verify <slug> --skip-ux-check               # no UX-conformance pass and no ux-patterns.md draft
/sparkle:verify add-newsletter-distribution --persona-override admin=test@example.com,ceo=ceo@example.com
```

---

## Where an E2E run leaves the item

There is no E2E-specific status vocabulary in the task file — the run's report
(`.sparkle/e2e/e2e-*.md`, committed in Step 7) carries the result:

| Report result | Meaning | What comes next |
|---|---|---|
| PASS / PASS_WITH_MAJOR_FINDINGS | no Blocker findings; the E2E spec is written | `/sparkle:close` |
| FAIL | Blocker findings; the journey does not work | `/sparkle:build` |
| no report | the run stopped part-way | re-run `/sparkle:verify`; it starts a fresh run |

---

## Next Steps

After `/sparkle:verify`:
- **FAIL**: `/sparkle:build <slug>` to address Blocker findings, then re-run `/sparkle:verify`
- **PASS**: `/sparkle:close`
