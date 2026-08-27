# System Architecture

Where the system's components live, how they are wired, and the design and integration
patterns that hold across them.

## Component Structure

Each top-level directory is a "component". "Test location" is where its automated coverage
lives (`—` = no automated tests, human review only).

| Component | Path | Primary language | Responsibility | Test location |
|---|---|---|---|---|
| Command surface | `commands/` | Markdown | 15 thin dispatcher definitions, one slash command per file (`init`/`verify` carry subcommands). Each runs the shared `entry.*` prologue, then hands off to an agent or a script. | — (human review) |
| Subagent roster | `agents/` | Markdown | ~37 methodology files; each *is* an agent's system prompt, framework-loaded on dispatch as `sparkle:<name>`. Categories: build (7), c4 (9), design (4), research (11), uat (4), reflection (1), spec (1). | — |
| Progressive context | `context/` | Markdown | ~74 knowledge/contract files loaded on demand. Root = cross-command contracts; subdirs = branch-scoped detail (`build-steps/`, `levels/`, `init/`, `verify/`, `archive/`). | — |
| Workflow graph | `graph/workflow-graph.yaml` | YAML (strict subset) | The single lifecycle spine — 7 lanes, ~50 nodes, entry points, per-loop budgets. The one canonical map of the whole command surface. | `tests/scripts/graph-validator.test.sh` |
| Tier 0 gates | `scripts/` | Bash + `lib/*.awk` | Deterministic checks — exit 0/1, no override flags. graph / provenance / position / taxonomy / investigation / commit / reference / rules-safety / pr-body / glossary / placeholder / structure guards. | `tests/scripts/*.test.sh` (one per script) |
| Shared parsers | `scripts/lib/` | awk (+ `taxonomy-sets.sh`) | Strict-subset parsers for the graph and the ledger; the single closed-set reader shared by the taxonomy lint and the paste guard. | via the gates that call them |
| Hook backstops | `hooks/` | Bash + `hooks.json` | `PreToolUse` / `PermissionRequest` / `SessionEnd` defense-in-depth: protected-branch guard, secrets scan, workflow-transition guard, plugin-read auto-approve. | `tests/hooks/*.test.sh` |
| Memory templates | `templates/` | Markdown (+ `.sh`, `.py`) | Starter documents scaffolded into a consumer's `.sparkle/` by `/sparkle:init`; plus distributed scripts (`sparkle-probe.sh`, session-end hook, transcript converter, telemetry). | `tests/templates/*.test.sh`, `tests/python/` |
| Docs | `docs/` | Markdown | Technical guide, user guide, guiding principles, design records, quality/cost strategy. | — |
| Benchmark harness | `benchmark/` | Python (+ md/json) | Real cost/quality benchmark — `harness.py` (external per-phase CLI driver), `metrics.py`, `compare.py` (with quality gate), `smoke.py`, `fixtures/hello-world/` SUT, `baselines/`. | `tests/python/test_benchmark_*.py` |
| Test suite | `tests/` | Bash (+ pytest) | Custom shell harness (`run.sh` + `lib/assert.sh`) covering the executable surface; pytest second step for Python. | (self) |
| Dev tooling | `tools/context-status-line/` | Bash | Opt-in shell-prompt context line (repo · branch · phase · in-flight count). | `tests/tools/context-status-line/*.test.sh` |
| Skills | `skills/` | Markdown | Claude Code skills the plugin ships (e.g. `benchmark-compare`). | — |
| Vendored assets | `vendor/` | JS | `axe.min.js` (axe-core 4.10.2, MPL-2.0), bundled at package time, injected by the UAT walker. | UAT smoke |
| Plugin manifest | `.claude-plugin/plugin.json` | JSON | Name, version (SemVer — must bump on any PR meant to reach installed copies), marketplace metadata. | — |

### Shared / Common Code

- **`scripts/lib/`** — `taxonomy-sets.sh` (parses the closed sets from
  `context/canonical-taxonomy.md`, shared by `taxonomy-lint.sh` and `critique-paste-guard.sh`
  so they cannot drift) + five strict-subset awk parsers (`graph-parse`, `graph-validate`,
  `ledger-parse`, `position`, `provenance-validate`).
- **`context/entry-lane.md`** — the one authoritative copy of the prologue every command runs.
- **`context/canonical-taxonomy.md`** — the task-type vocabulary the linter enforces.

## System Architecture

### The workflow graph as the spine

`graph/workflow-graph.yaml` is the backbone. Every unit of work — a Level 1 fix or a Level 4
feature — moves through the same lanes, modelled as a graph so "where is this, and what
happens next" has one answer instead of nineteen commands each half-implying their own status
scheme.

- **Seven lanes**: `entry` (the prologue every command runs), `spec` (`research` → `intake` →
  `complexity-fork` → `plan` → `plan-gate` → `design-fork` → `design`), `build` (`phase-each`
  loop containing three nested fix loops: `batch-each` budget 3, `integration-fix-each` budget
  2, `review-fix-each` budget 2, each gated), `verify` (`verify-gate` → `uat-fork` →
  `uat-gate`), `learn` (`reflect` → `rules-extract`), `land` (`archive` → `pr` →
  `worktree-clean` → `done-end`), and `ops` (task-independent: `c4`, `rules-index`, `init`,
  `init ux`, `init uat`, `doctor`, `roadmap`).
- **Node ids are positions, not statuses.** Suffix encodes kind: `-check` = guard, `-fork` =
  branch with no side effects, `-gate` = judges finished work and can route backward, `-each`
  = bounded loop, no suffix = real side effects, `-end` = stop.
- **The file is a strict YAML subset** parsed by awk (`scripts/lib/graph-parse.awk`,
  `graph-validate.awk`), rejecting anything outside the subset so the graph cannot mean one
  thing to the validator and another to a reader. `scripts/graph-validator.sh` runs in CI.
- **Loop budgets are set by the plan's committed itinerary**, not the graph. A loop that hits
  its budget with the gate still failing halts and escalates to a human — never silent
  infinite retries.
- **The Recovery Ladder is deliberately not a graph node** — it fires from six dispatch
  points and each firing resumes a specific lost step, which doesn't fit a flat
  entered→completed ledger. It stays prose in `agents/build-orchestrator-agent.md` and is
  logged to the task file's `## Guard & Recovery Log`.

### Interruption recovery / provenance

A work item's position is an append-only ledger entry in its own `.sparkle/tasks/<slug>.md`
§ Workflow Provenance, committed to the task's branch. An entry with `entered` and no
`completed` *is* the interruption — resumption is re-entry at that node, no separate "can
resume" flag. Multiple tasks can be in flight simultaneously, each with its own ledger on its
own branch. The ledger is also a **contract**: `scripts/provenance-validator.sh --can-enter`
refuses a step the plan's itinerary does not permit next (fail-closed). `ops` commands and
`/sparkle:research --topic` enter a real node but write no ledger entry — the rule is a
property of the invocation (has a work item?), not the lane.

### Subagent tiering

Two orchestration modes:

- **`/sparkle:build` nests** — the command spends ~2 turns on the session model, then hands
  the whole per-phase pipeline (Steps 0.5–11) to a Sonnet `build-orchestrator-agent`, which
  dispatches workers one tier deeper: TDD Agent (Sonnet, RED→GREEN), Batch-Test Agent
  (Sonnet → Opus on hard failures), Verifier (Haiku), Code Reviewer (Opus), Documentation
  Agent (Haiku). Rationale: orchestrator cost ≈ turns × cached-prefix size; running
  orchestration in a per-phase subagent gets the Sonnet rate *and* a fresh context that never
  accumulates prior-phase cruft — measured ~55% total-cost cut on a Level-3 build. The
  orchestrator trusts subagent work and only mechanically confirms artifacts landed
  (`scripts/commit-guard.sh`), with a self-healing recovery ladder.
- **`/sparkle:design`, `/sparkle:research`, `/sparkle:c4`, `/sparkle:verify uat` fan out** —
  one dispatcher, several same-tier specialists, no second orchestration layer.
- Model tier per agent traces to one table: `context/model-selection-strategy.md` (Haiku =
  routing/structured, Sonnet = coding/orchestration, Opus = planning/architecture/hard
  debugging). The removed `/sparkle:auto-build` outer tier (ROADMAP Phase 52) is the
  cautionary case — an unproven autonomous tier that contradicted Lens 2 Principles 6–7.

### Memory model / data layer

`.sparkle/` is the **only shared state** — no database, no server-side session. Everything
Sparkle remembers between commands, tasks, and contributors is a git-committed file.

- Structure: `tasks/<slug>.md` (slug IS the task id — plan + live execution state + provenance
  ledger), `roadmap/<feat>.md` + `roadmap/versions/`, `creative/` (design decisions),
  `research/` (spike artifacts), `reflection/`, `archive/`, `agent-rules/` +
  `agent-rules/_learned/` (auto-extracted, low-priority, self-pruning after 90 days), the four
  subject-named root files (`product.md`, `standards.md`, `architecture.md`, `technology.md`),
  `sparkle-config.md` (machine config only), `c4/`, `.local/` (gitignored advisory cache,
  never a truth source).
- **Git-as-database — no mutable registry files.** The task registry is
  `git ls-tree <metadata_branch> .sparkle/tasks/`; the progress timeline is `git log` on the
  metadata branch; the learning timeline is `git log -- .sparkle/agent-rules/_learned/`;
  in-flight work is discovered from `feature/*`/`task/*`/`chore/*` branch tips.
- **Branch routing** (`context/branch-routing.md`): every `.sparkle/` path is exactly one of
  **Core State** (global/cross-task — routed via the rolling `chore/sparkle-admin` PR to
  `metadata_branch`) or **Work-Specific** (one task's artifacts — rides `feature/<slug>` with
  the code diff to `pr_target`). This repo's config collapses both to one branch
  (`pr_target == metadata_branch == main`). Sparkle never commits or merges locally into a
  protected branch (invariant 5); `hooks/protected-branch-guard.sh` is the local backstop.
  Teams can route Core State through a dedicated unprotected `sparkle-metadata` branch that
  CI auto-syncs (`context/metadata-branch-sync.md`).

### Deterministic gates vs. model judgment

Anything two competent reviewers would always agree on is a script, not a prose instruction.
Load-bearing gates: `graph-validator` (CI), `provenance-validator` (every node transition),
`workflow-position` (the GPS query behind `/sparkle:go`), `taxonomy-lint` (T-001…T-010, gates
plan + build), `investigation-guard` (I1…I8, gates build Steps 6–8), `commit-guard` (Step 11),
`reference-guard`, `rules-safety-guard`, `pr-body-guard`, `glossary-lint/hash`, plus the three
`PreToolUse` hooks. None ships with an override flag. Where a check can't be a script (is code
well-designed, does a design doc reason soundly) an agent does judgment work a script
structurally cannot.

### High-Level Architecture

```
  Claude Code CLI  ──/sparkle:* command──▶  commands/<name>.md
                                                │  (runs entry-lane.md prologue)
                                                ▼
                                          agent dispatch  or  Tier 0 script
                                                │
                        ┌───────────────────────┼───────────────────────┐
                        ▼                       ▼                        ▼
              build-orchestrator-agent   design/research/c4/uat   scripts/*.sh
                 (nests: TDD, batch,       (fan out: same-tier      (exit 0/1,
                  verifier, reviewer,       specialists)             no override)
                  docs)
                        │                                              │
                        ▼                                              ▼
                  .sparkle/ Memory  ◀───── git (branches, log, ls-tree) ─────▶  GitHub (PRs, Actions)
                  (the only shared state — no DB, no server)
```

## Design & Integration Patterns

| Pattern | How it works | Canonical source |
|---|---|---|
| Progressive context loading | Nothing loads `context/` wholesale. The `entry.*` prologue is authored once (`entry-lane.md`) and modelled as the graph's entry lane; each guard declares `skip_when` and records a skip rather than omitting it. Everything past the prologue is branch-scoped. Test for inline vs pointer is *branching*, not length. | `docs/technical-guide.md` §5; Lens 1 |
| Cacheable prompt layout | Every subagent dispatch prompt is ordered stable-prefix-first: role line, batched-loading directive, tool/output-format defs, run-constant shared blocks (`SYSTEM PATTERNS` injected once per build) — then the variable suffix (task/phase specifics, file lists, iteration number) always last. A deliberate vendor trade: exploits Anthropic's byte-identical-prefix cache keying for a measured 41–80% cost win; forfeited on a provider with different caching. | `context/cacheable-prompt-layout.md`; Lens 3 § Declare |
| Batched context loading | An agent's startup reads are collapsed into one wave rather than sequential read turns. | `context/batched-context-loading.md` |
| Synchronous subagent dispatch | All orchestration is synchronous. Every tier pins `run_in_background: false`; the dispatch call blocks and the child's structured Return Contract comes back as the tool result — that IS the handoff and the only completion signal. Forbidden (each deadlocks silently): background-notification wait, output-file/marker polling, `SendMessage`-by-name, agent-ID + `TaskOutput` polling. Parallelism = multiple `run_in_background: false` dispatches in one assistant message, only for children with disjoint file sets. Resumption never reattaches to a live child — it reads on-disk state and re-dispatches. | `context/subagent-dispatch.md` (the named vendor-coupling seam) |
| The vendor seam / Claude Code coupling | Three mechanics are Claude Code's own, not neutral plumbing: (1) `${CLAUDE_PLUGIN_ROOT}` — env var from the plugin loader, ~455 refs across 87 files, no documented fallback; (2) `hooks/hooks.json` — `PreToolUse`/`PermissionRequest`/`SessionEnd` events; (3) the marketplace install flow + `.claude-plugin/plugin.json`. Largest single seam is dispatch scheduling; the prompt-caching trade is `cacheable-prompt-layout.md`; one layer down, `vendor/axe.min.js` is bundled at package time (not fetched at runtime). | `CLAUDE.md` § Claude Code Coupling; `docs/guiding-principles.md` Lens 3; ROADMAP Phase 33–34 |
| Determinism ladder (integration of checks) | New gates are placed Tier 0 (shell) → Tier 1 (graph query) → Tier 2 (model proposes, script verifies) → Tier 3 (judgment, logged). Every Tier 0/2 gate inherits the no-override rule and human-escalation-only remediation. | `ROADMAP.md` § The organizing principle |
| Tiered orchestration economics | Cheap glue (Sonnet, fresh per-phase context) for high-volume mechanical orchestration; expensive reasoning (Opus) reserved for the specialist leaves. Nesting for `build`, fan-out for `design`/`research`/`c4`/`uat`. | `README.md` § Tiered Orchestration; `docs/orchestrator-cost-findings.md` |

<!-- AUTO-MANAGED: c4-architecture-start -->
## C4 Architecture

<!--
  This section is auto-managed by /sparkle:c4. Run /sparkle:c4 to populate or refresh.
  Do not hand-edit between the AUTO-MANAGED markers — edits will be overwritten.
-->

C4 architecture documentation has not been generated for this project yet. To populate this
section, run `/sparkle:c4`. It builds a bottom-up model (Code → Component → Container →
Context) under `.sparkle/c4/` and is idempotent — re-running only re-walks source directories
whose content has changed.

<!-- AUTO-MANAGED: c4-architecture-end -->

## Recent Architecture Changes

### 2026-08-27 - Repo initialized with Sparkle
- **What Changed**: `.sparkle/` Memory created; this architecture doc authored from brownfield
  exploration.
- **Reason**: begin dogfooding Sparkle on its own repo.
- **Trade-offs**: `/sparkle:*` is now usable here; `CLAUDE.md` + `docs/guiding-principles.md`
  remain the governing documents for `commands/`/`agents/`/`context/` changes.
- **Affected Components**: none (additive — no source moved).

---

## Notes

- Keep this file updated during BUILD when architectural changes occur.
- Link to specific code locations where patterns are implemented.
