# Product Brief

> Product and project context for teams and agents working on or with Sparkle.

## Project Foundation

- **Project Name**: Sparkle (`marc-gardiner/sparkle`)
- **Objectives**: A repeatable, low-token, quality-enforcing workflow harness that lets a
  solo developer or small team hand Claude Code real, semi-supervised chunks of work and
  trust the output stays organized, tested, and reviewable. The active engineering thrust is
  the **determinism ladder** — replacing model judgment with deterministic checks wherever
  two competent reviewers would always agree, reserving model effort for genuine taste.
- **Scope**:
  - **In scope**: Markdown-defined slash commands for Claude Code; subagent methodologies;
    on-demand context files; one YAML workflow graph; deterministic bash gates; PreToolUse
    hooks; Memory-file templates; a cost/quality benchmark harness; browser UAT via
    Claude-in-Chrome; C4 architecture-doc generation.
  - **Out of scope**: any host other than Claude Code; any git host other than GitHub;
    compiled code or a server; the Anthropic API as an execution path for the benchmark
    harness (subscription/OAuth only); an unattended "run all phases" mode (the former
    `/sparkle:auto-build` was removed in ROADMAP Phase 52 for lacking a blast-radius circuit
    breaker and a benchmark).
- **Repository Structure** (poly-repo, no workspace tooling):
  - `commands/` — one markdown file per slash command (15; `init`/`verify` carry subcommands)
  - `agents/` — ~37 subagent methodology files (build, design, research, c4, uat, reflection, spec)
  - `context/` — progressive context loaded on demand, + `levels/`, `build-steps/`, `init/`, `verify/`, `archive/`
  - `graph/workflow-graph.yaml` — the lifecycle spine
  - `scripts/` — Tier 0 deterministic gates (exit codes, no override flags) + `scripts/lib/`
  - `hooks/hooks.json` — PreToolUse / PermissionRequest / SessionEnd backstops
  - `templates/` — Memory-doc templates scaffolded by `/sparkle:init`, + session-logging scripts
  - `benchmark/` — cost + mechanical-handoff harness (`harness.py`, `metrics.py`, `compare.py`, `smoke.py`, `fixtures/hello-world/`)
  - `skills/` — bundled Claude Code skills (e.g. `benchmark-compare`)
  - `tools/` — opt-in developer tooling (e.g. `context-status-line`)
  - `tests/` — bash + git test suite (`bash tests/run.sh`) + `tests/python/` (pytest)
  - `docs/` — technical guide, user guide, guiding principles, design records
  - `vendor/` — vendored axe-core 4.10.2 (MPL-2.0)
  - `.claude-plugin/plugin.json` — plugin manifest
- **Key Stakeholders**: Marc Gardiner (sole author/owner; "Marc" throughout `ROADMAP.md` is
  the decision-maker). Distributed via the `marc-gardiner/claude-marketplace` marketplace.

## Git Configuration

- **Repository**: Yes
- **Provider**: GitHub (`github.com/marc-gardiner/sparkle`)
- **CLI Available**: `gh` (authenticated)
- **Remote URL**: https://github.com/marc-gardiner/sparkle.git
- **Default Branch**: main
- **Metadata Branch**: main
- **Routing Mode**: classic (single protected branch)
- **Sync Automation**: none
- **Archive Strategy**: push-and-pr

## Product Overview

- **Name**: Sparkle
- **Value Proposition**: Building software with AI agents hits predictable walls — context
  windows overflow, agents lose track of decisions, work gets duplicated, quality is
  inconsistent, and "I'll add tests later" never happens. Sparkle is a structured process
  layered on Claude Code that addresses this through shared persistent Memory (`.sparkle/`)
  every agent reads and writes; enforced test-first development; complexity-matched process
  depth (Levels 1–4); progressive context loading to control token cost; subagent delegation
  with focused context; and crash-resilient state tracking on a workflow graph so an
  interrupted run resumes exactly where it stopped.
- **Product Type**: Claude Code plugin — an agentic dev-workflow harness. No compiled code,
  no server; markdown command/agent/context definitions + one YAML graph + bash gates,
  distributed once through a marketplace and run inside every consuming project.
- **Stage**: Early / pre-proven. `plugin.json` is at **6.0.1** (SemVer, actively released —
  6.0.0 on 2026-08-26, 6.0.1 on 2026-08-27), so the *command surface* is mature and has been
  through many breaking iterations. But **it has never been run end-to-end**: ROADMAP
  "Phase 15 — Prove it works" is still open. The benchmark harness had its first live partial
  run 2026-08-18 (`task`→`reflect`→`archive`, 91 turns) but is not yet baselined. **Adoption
  is the repeatedly stated primary blocker.** Maturity is split: high design/iteration
  maturity, near-zero field-proven maturity.
  - **As of 2026-08-27 this repo dogfoods Sparkle** (this Memory directory is that step).
    `CLAUDE.md` and `docs/guiding-principles.md` still govern changes to `commands/`,
    `agents/`, `context/`.

## Key Functionality

- **The command lifecycle** — lanes on a workflow graph: `spec → build → verify → learn →
  land`, plus `ops` (task-independent config/knowledge commands with a graph node but no
  ledger entry).
  - `spec` — `/sparkle:research` (optional), `/sparkle:task` or `/sparkle:roadmap` intake, `/sparkle:plan`, `/sparkle:design`
  - `build` — `/sparkle:build`, one phase per invocation
  - `verify` — `/sparkle:verify`, `/sparkle:verify uat`
  - `learn` — `/sparkle:reflect` + pattern extraction into learned rules
  - `land` — `/sparkle:ship` (archive → PR → worktree cleanup)
  - `ops` — `/sparkle:c4`, `/sparkle:rules-index`, `/sparkle:init` (+ `uat`/`ux`), `/sparkle:doctor`, `/sparkle:roadmap`
  - `/sparkle:go` — single entrypoint; infers next action from git + ledger state
  - `/sparkle:brainstorm` — conversational front-end collapsing roadmap + plan + design into one one-question-at-a-time dialogue
- **Complexity routing L1–L4** — every work item is scored before build; L1 (single-file
  bug/typo) skips planning; L2 (2–5 files, clear pattern) gets plan → build; L3 (design
  decisions, multiple components) adds `/sparkle:design`; L4 (system-wide, multi-phase) adds
  mandatory archiving. Re-evaluated mid-flight; can escalate.
- **TDD enforcement** — the TDD Agent writes failing tests (RED), confirms failure, then
  implements to green (GREEN); RED gates GREEN inside the agent; Code Reviewer approves
  before commit. Enforcement rests on the TDD mandate plus human review, deliberately not a
  file-classifying script (that check was removed 2026-08-08 after an orchestrator bypassed it).
- **Progressive context loading** — nothing loads `context/` wholesale; lean commands pull in
  detail only when the current branch through the graph needs it. Inline-vs-pointer test is
  *branching*, not length.
- **Subagent delegation & tiered orchestration** — `/sparkle:build` is a thin dispatcher
  (~2 turns on the session model), handing the per-phase pipeline to a Sonnet
  `build-orchestrator-agent` with a fresh small context per phase, which dispatches
  TDD / batch-test / verifier / code-reviewer / documentation subagents one tier deeper.
  Measured ~55% total cost cut on a Level-3 build vs the old single-loop orchestrator. Other
  multi-agent commands (`design`, `research`, `c4`, `verify uat`) fan out flat.
- **The workflow graph** — `graph/workflow-graph.yaml` is the lifecycle spine; node-id
  suffixes encode kind (`-check` guard, `-fork` branch, `-gate` judge-and-maybe-route-back,
  `-each` bounded loop, `-end` terminal). `scripts/graph-validator.sh` validates structure;
  `scripts/provenance-validator.sh` enforces the per-task itinerary contract, fail-closed.
- **Continuous learning** — after `/sparkle:reflect`, a Pattern Extraction step writes terse
  topic-scoped rules to `.sparkle/agent-rules/_learned/`; auto-rules start at `low` priority
  (never override human rules), consolidate-first (cap 10 files), self-prune after 90 days
  unless reinforced.
- **Interruption recovery** — a work item's position is a node id in an append-only
  `tasks/<slug>.md` § Workflow Provenance entry, committed to its branch. `entered` without
  `completed` *is* the interruption; re-running re-enters that node. Multiple tasks in flight
  at once, each with its own ledger on its own branch.
- **C4 generation** — `/sparkle:c4` builds bottom-up C4 docs (Code → Component → Container →
  Context) into `.sparkle/c4/`, content-hash-manifest idempotent, IaC-aware, with
  hand-authored-content preservation via marker blocks. Auto-prompted by `/sparkle:init` at
  ≥3 components or ≥50 source files.
- **Browser UAT** — `/sparkle:verify uat` drives real Chromium via the Claude-in-Chrome MCP
  through a documented user journey as a persona, injects bundled axe-core for deterministic
  a11y findings, applies an evidence gate + severity rubric, and on PASS emits a
  framework-agnostic E2E spec.

## Markets Serviced

- **Primary Market**: Solo developers and small teams using Claude Code as their primary AI
  coding environment who want to hand it larger, semi-autonomous units of work with
  engineering discipline retained. Vertical- and stack-agnostic.
- **Secondary Markets**: Teams on enterprise-scale brownfield codebases (the C4 tooling and
  metadata-branch lane target this); non-developers driving Claude Code (the user guide
  assumes no prior code or git knowledge).
- **Geographic Focus**: Global (English-language docs and prompts).
- **Market Size**: [To be determined] — no TAM/SAM/SOM analysis in-repo.
- **Framing**: README/CLAUDE frame this as "building in public / a potential product" — a
  personal tool distributed through a private marketplace, not a commercial offering. MIT
  licensed; no pricing, tiers, or GTM plan documented.

## Competitive Landscape

- **Direct Competitors**: Not analyzed in shipped docs. `docs/research-prompt.md` (a template
  for running the comparison, not a completed one) names the intended set:
  everything-claude-code, GitHub spec-kit, addyosmani/agent-skills, with SWE-agent, OpenHands,
  Aider, and Cursor rules ecosystems as other notables. Sparkle actively borrows from
  `mattpocock/skills` (leading words, writing-for-agents, diagnosing-bugs, tdd) per ROADMAP
  Phases 44–51.
- **Indirect Competitors**: Using Claude Code directly with a hand-rolled `CLAUDE.md` and
  ad-hoc prompting (the "naive approach" the README positions against); IDE-integrated
  assistants (Cursor, Copilot).
- **Key Differentiators**: the determinism ladder (hard gates are code with no override flag,
  not model self-report); crash-resilient state as an append-only git-committed ledger on a
  formal workflow graph (no mutable registry files — git *is* the state); tiered orchestration
  for measured cost reduction; complexity-matched process depth; continuous learning feeding
  the same rules pipeline; explicit vendor-neutrality discipline.
- **Competitive Advantages**: [To be determined] — none field-validated; the benchmark harness
  that would substantiate the cost claims is not yet baselined.

## Key Personas

### Primary Users

| Persona | Role | Goals | Pain Points | Success Metrics |
|---|---|---|---|---|
| The Builder | Solo / small-team dev running `/sparkle:*` | Hand Claude real chunks of work; keep it organized, tested, reviewable; resume tomorrow from full context; predictable token cost | Agents forget decisions; context overflow; duplicated work; no tests; hard to review live edits; unclear what to run next | Task ships as a clean described PR; tests written and passing; resumable after a crash; predictable cost |
| The Non-Developer Operator | Product/founder driving Claude Code, no code/git background | Get a feature built through conversation without learning the toolchain | Doesn't know branches/PRs/slugs; barrage-of-questions planning; fear of breaking `main` | `/sparkle:brainstorm` → approved design → PR link, without touching git directly |

### Secondary Users

| Persona | Role | Goals |
|---|---|---|
| The PR Reviewer | Human reviewing a Sparkle-opened PR | Review a clear diff with an `Intent → Story → Verification` body; concentrate attention where decisions live; trust script-settleable claims were already settled (Lens 4) |
| The Brownfield Onboarder | Dev adopting Sparkle into a large existing codebase | Run `/sparkle:init` + `/sparkle:c4` for accurate ground-truth for planning |

### Administrators/Operators

| Persona | Role | Responsibilities |
|---|---|---|
| The Team Lead / Repo Configurer | Sets up Sparkle for a team | Configure `sparkle-config.md` git keys; choose branch-routing mode (rolling admin PR vs dedicated `sparkle-metadata` lane + CI sync); run `/sparkle:init uat` / `ux`; keep GitHub branch protection + CODEOWNERS aligned; run `/sparkle:doctor` |
| The Contributor | Any dev on a Sparkle team | Self-registers into the crowd-sourced `team:` roster in `sparkle-config.md` on first memory write |
| The Sparkle Maintainer | Marc Gardiner | Owns ROADMAP sequencing, version bumps, CHANGELOG, guiding-principles standard; governs `commands/`/`agents/`/`context/` changes via `CLAUDE.md` |

## User Flows

- **Primary Flow**: `/sparkle:go` at any point to be told the next step. Per level:
  - **L1**: `/sparkle:task <desc>` → `/sparkle:build` (if multi-step) → `/sparkle:ship`
  - **L2**: `/sparkle:roadmap feature create` → `/sparkle:plan` → `/sparkle:build` → (recommended) `/sparkle:verify uat` → `/sparkle:ship`
  - **L3–4**: add `/sparkle:design` before build; `/sparkle:build` ×N phases with human review between each; `/sparkle:verify uat`; `/sparkle:build` (E2E spec impl); `/sparkle:reflect`; `/sparkle:ship`
  - **Conversational**: `/sparkle:brainstorm <idea>` infers the level and produces the same artifacts on a `feature/<slug>` branch
- **Onboarding**: add marketplace → install → enable (full `sparkle@marc-gardiner-plugins`
  name) → restart → verify with `claude plugin list` → `/sparkle:init` → optional
  `/sparkle:c4`, `/sparkle:init uat`, `/sparkle:init ux` → first task.
- **Key Workflows**: the per-phase build pipeline (git setup → TDD RED→GREEN → batch-test loop
  → integration-fix loop → code-review loop → phase gate → commit-guard → atomic commit →
  human review); interruption recovery (re-run / `/sparkle:go`); the learning loop; memory
  refresh after a plugin update; `/sparkle:doctor` health check.

## Success Metrics & KPIs

### Business Metrics
- [To be determined] — not a commercial product; no revenue/conversion/retention targets.
- Implicit primary KPI: **adoption** ("the blocker" / "the scarce currency"). No adoption
  number is tracked; there are no known external installs.

### Product Metrics
- [To be determined] — no DAU/MAU/feature-adoption tracking. ROADMAP Phase 17 (Telemetry,
  open) would answer which agents ever fire and which context files actually load.

### Technical Metrics
- **Benchmark harness** (`benchmark/`, ROADMAP Phase 14 — built, first live run 2026-08-18,
  not yet baselined): per-run modeled **cost_usd** (token counts × published API rates — a
  comparison yardstick, not an invoice), **total tokens, turn count, per-agent metrics,
  wall-clock time**, against a stored baseline, with a **quality gate** so a token win can't
  hide a quality loss. Open: ≥2 runs for a promoted baseline (±25–35% single-run noise),
  `rates_verified` still `false`, `turns_removed_per_dispatch` / `grounding_ratio` are stubs.
- **Measured to date** (`docs/orchestrator-cost-findings.md`): ~55% total-cost reduction and
  ~2.0× wall-clock gain from per-phase subagent orchestration on one Level-3 build.
- **Determinism-ladder goal**: move every "two reviewers would always agree" check from
  Tier 3 (model judgment) to Tier 0 (shell) / Tier 1 (graph query). ~12 deterministic gates
  ship, none with an override flag.
- **Goal framing**: engineering discipline / craft, **not throughput**. A design that would
  "invent a new approval step" is rejected for spending the scarcest currency (adoption);
  Lens 4 rations the human reviewer's attention.

## Non-Functional Requirements

> The template's NFR groups (Performance, Scalability, Security, Availability, Data/Privacy,
> Accessibility, i18n, Browser support) are all `**Assessed**: no` — template defaults, not
> decisions. The NFRs that genuinely govern Sparkle-the-plugin are architectural and live in
> `docs/guiding-principles.md` (the five Lenses). Summary:

- **Token economy (Lens 1)**: progressive context loading; one canonical source per
  behavioral fact; state on disk/git re-read on demand; subagents return summaries, detail to
  artifacts; a new subagent must remove more parent turns than it adds. Cacheable-prompt
  layout (stable-prefix-first). Output-token discipline (terse, delta state-tracking,
  omit-don't-"N/A").
- **Determinism (Lens 2)**: any "two reviewers agree" check runs as a fail-closed script;
  **no gate ships with a skip/override flag**; human escalation is the only relief.
- **Protected-branch hygiene (invariant 5)**: never commits or merges locally into a
  protected branch; writes land on routed branches, only a merged PR reaches
  `metadata_branch` / `pr_target`. `hooks/protected-branch-guard.sh` is a local backstop.
- **Vendor neutrality (Lens 3)**: Claude Code coupling is confined to named seams
  (`${CLAUDE_PLUGIN_ROOT}`, `hooks/hooks.json`, marketplace + `plugin.json`, subagent-dispatch
  scheduling, prompt-caching trade). Model-tier literals (`sonnet`/`opus`/`haiku`, ~107 refs)
  are a known un-routed dependency.
- **Crash resilience**: every command enters a graph node; an `entered`-without-`completed`
  ledger entry is the resume signal.
- **Reviewer load (Lens 4)**: agent-authored artifacts carry the evidence — computed reading
  order, every claim naming the command that settles it, an explicit "what this does not
  prove", a declared and script-enforced size bound.
- **Agent-facing prose craft (Lens 5)**: pointers judged by wording; three-tier info
  hierarchy chosen by branching; the no-op sentence test; state the positive target not the
  prohibition; leading words.
- **Accessibility (of software Sparkle builds, via UAT)**: bundled axe-core 4.10.2; critical →
  FAIL, serious/moderate → Recommended, minor → Optional. Target WCAG level: [To be determined].
- **Prerequisites**: Claude Code CLI; Python 3.x (session-logging hooks); Git initialized;
  GitHub (`gh` authenticated). Chrome + Claude-in-Chrome for `/sparkle:verify uat`.

## Integration Points

### External Systems

| System | Purpose | Protocol | Direction |
|---|---|---|---|
| Claude Code (host CLI) | Plugin loader (`${CLAUDE_PLUGIN_ROOT}`), command registration, subagent/Task dispatch, hook events, Skills, marketplace packaging | Plugin API / env vars / hooks JSON | Both |
| GitHub | The only supported git host — PRs, branch protection, CODEOWNERS, GitHub Actions (gate CI; optional metadata-branch auto-sync) | `gh` CLI, git over HTTPS/SSH | Outbound (PRs), Both (CI sync) |
| Claude-in-Chrome MCP | Drives real Chromium for `/sparkle:verify uat` — navigate, click, form input, screenshots, console/network capture, axe injection | MCP over stdio | Both |
| Anthropic model API (rates only) | `benchmark/metrics.py` uses published token rates as a modeled comparison yardstick; the harness runs on the subscription/OAuth and refuses to run if `ANTHROPIC_API_KEY`/`ANTHROPIC_AUTH_TOKEN` is set | n/a (rate table) | n/a |

### APIs Provided

| API | Purpose | Consumers |
|---|---|---|
| `/sparkle:*` slash commands (15) | The user-facing surface | Developers in Claude Code |
| Bundled skills (`sparkle:go`, `plan`, `build`, `design`, `reflect`, `ship`, `research`, `rules-index`, `benchmark-compare`) | Skill-invocable entrypoints | Claude Code skill system |
| `.sparkle/` Memory file schema + templates | Shared cross-agent/cross-session state | All Sparkle agents |
| Tier 0 gate scripts (`scripts/*.sh`) | Deterministic checks with stable exit codes | Commands, hooks, CI |

### Planned Integrations

| Integration | Status |
|---|---|
| Story Complete (independent spec-validation engine, `tools/mcp_server.py` over stdio) | ROADMAP Phases 18/19 — "Seam 2, the gate" pulled forward 2026-08-13 as the current driving goal; Seams 1 & 4 staged behind it. Layer-don't-merge. |
| GitHub Issues integration | ROADMAP Phase 37 — adoption-motivated, no dependencies |
| Structurizr (C4 DSL) | ROADMAP Phase 30 — spike |
| Agentic Archaeology (`/sparkle:why`) | ROADMAP Phase 53 — the next new capability |

### Data Sources

| Source | Type | Frequency |
|---|---|---|
| `git ls-tree <metadata_branch> .sparkle/tasks/` | The task registry (no mutable file) | Every command |
| `git log` on metadata branch | Progress timeline | On demand |
| `feature/*` / `task/*` / `chore/*` branch tips | In-flight work discovery | Every command (fetch + index) |
| `.sparkle/agent-rules/` + `_learned/` | Agent rules, loaded by glob/path/topic match | Per subagent, per file touched |
| Session-logging hooks → `.untracked/agent-logs/` | Per-session token/turn/latency records | Every session (SessionEnd hook) |

## Constraints & Assumptions

### Business Constraints
- Single unpaid author; work sequenced strictly by the ROADMAP queue (phase number = position).
- No budget, timeline, or team — "adoption is the scarce currency."
- Distributed only through a private marketplace.

### Technical Constraints
- **Claude Code only** — no other agent harness; a port would need its own distribution,
  hook system, and dispatch model (the coupling is documented, not abstracted away).
- **GitHub only** — no GitLab/Bitbucket; `gh` CLI required.
- **Markdown-defined everything** — commands, agents, context; no compilation, deliberately.
- Python 3.x for session-logging hooks; bash for gates and tests.
- Browser UAT requires the Claude-in-Chrome MCP + Chrome extension with per-site permissions.
- Benchmark harness runs on the Claude subscription only; hard-refuses if API-key env vars
  are present.
- No mutable registry/state files — git carries all durable state.

### Assumptions
- The consuming project uses git and GitHub, has CI, and ideally has GitHub branch protection
  configured (Sparkle's guard is only a backstop).
- The user runs Claude Code interactively and reviews each phase's real code at the human
  gate — there is no unattended full-run mode.
- Design confidence ≠ field confidence — the whole workflow is a hypothesis until Phase 15
  runs. This repo's own dogfooding (from 2026-08-27) is a first step toward that.
- Prompts are per-model artifacts; each new model release is a trigger to re-audit.

## Risks

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| Never run end-to-end — latent integration bugs across the full lifecycle | High | High | ROADMAP Phase 15; the benchmark harness already surfaced and fixed one real bug on its first partial run; this repo's own initialization-with-Sparkle is a mitigation step |
| Low / zero adoption — a workflow nobody runs can't be validated from evidence | High | High | `/sparkle:go` single entrypoint; `/sparkle:brainstorm` on-ramp; non-developer user guide; minimal ceremony; ROADMAP Phases 37 and 53 are adoption-motivated |
| Vendor lock-in to Claude Code | Medium | Medium | Lens 3 discipline; ROADMAP Phases 33/34 audit + annotate; `context/subagent-dispatch.md` is the model seam doc. ~107 un-routed model-tier literals remain a gap |
| Context-window overflow despite progressive loading | Medium | Medium | Branch-scoped context reads; agent-rules context-load monitor; `/sparkle:doctor` C13; ROADMAP Phase 11 largely shipped |
| Cost claims unsubstantiated — the ~55% figure rests on one un-repeated build | Medium | Medium | ROADMAP Phase 14 completion: ≥2 runs, verified rates, quality gate |
| Agent bypasses a prose "gate" or rubber-stamps a boolean | Medium | High | Integrity gates are code, not judgments; no override flags; deterministic commit-guard + recovery ladder + human escalation |
| Single-maintainer bus factor | Medium | High | [To be determined] |
| Stale cross-references after large refactors | Medium | Low | `scripts/reference-guard.sh` in CI; cross-references name the phase, not the line |

## Open Questions

- [ ] Will the full lifecycle complete end-to-end on a real project (Phase 15)?
- [ ] Which agents ever fire and which context files actually load in a real run (Phase 17)?
- [ ] Are the benchmark `RATES` current, and does the ~55% reduction hold across repeat runs (Phase 14)?
- [ ] Which subagents earn their dispatch under measurement (Phase 27)?
- [ ] Does the Story Complete Seam 2 gate deliver the enforceable-spec value it promises (Phases 18/19)?
- [ ] Is there a commercialization path, or does this stay a personal tool built in public?
- [ ] What is the target WCAG level for the UAT UX-conformance pass?

## Document History

| Date | Author | Changes |
|------|--------|---------|
| 2026-08-27 | Claude (`/sparkle:init` brownfield explorers) | Initial creation |

## Last Refreshed

2026-08-27
