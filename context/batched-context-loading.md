# Batched Context Loading (turn-reduction convention)

Wall-clock in this workflow is dominated by the COUNT of sequential model turns,
not token volume — each turn pays a fresh round-trip (prefill + serial decode +
orchestration overhead), and 30–50% of API latency originates *outside* inference.
Reducing serial round-trips is the highest-leverage latency lever (Anthropic/OpenAI
latency guidance). This convention encodes two rules every orchestrator and subagent
follows.

## Rule 1 — Batch independent reads into ONE turn

When you need several files (or several read-only commands) whose contents do **not**
depend on each other, issue ALL of them in a SINGLE message (parallel tool calls) —
never one read per turn.

- ✅ One message: `Read(a)`, `Read(b)`, `Read(c)` together → 1 round-trip.
- ❌ `Read(a)` → wait → `Read(b)` → wait → `Read(c)` → 3 round-trips.
- **Serialize only when forced:** a read whose *path* is computed from a previous
  read's result (e.g. you must read the methodology + task file before you know
  which `api-*-requirements.md` to load). Batch within each such wave.

This applies inside every subagent AND to the orchestrator's own pre-flight reads.

## Rule 2 — Consume orchestrator-provided context; do NOT re-read its source

When a dispatch prompt already contains a shared-context block (e.g.
`SYSTEM PATTERNS`, `NAMING CONVENTIONS`, a task-section excerpt), the subagent
MUST use that inline copy and MUST NOT re-read the source file.

The orchestrator reads each stable, widely-needed document **once per command** and
injects it into the dispatch prefix of every agent that needs it — so N agents in a
phase do not each pay a cold read of the same `profile.md`. Injected blocks
belong in the **cacheable stable prefix** (`${CLAUDE_PLUGIN_ROOT}/context/cacheable-prompt-layout.md`):
byte-stable, first, cacheable across dispatches; the variable task data stays last.

### What the build session injects (build phase)

| Document | Injected into | Source read once from |
|---|---|---|
| `profile.md` (Principles, Testing, Layout) | TDD, Standards, Adversarial Verifier, Documentation | `bash ${CLAUDE_PLUGIN_ROOT}/scripts/profile-check.sh --print principles,testing,layout --ref <metadata_branch>` |
| `NAMING CONVENTIONS` glossary excerpt | TDD, Standards, Adversarial Verifier, Documentation | glossary loader (already once-per-command) |

Conditional, task-specific docs (user-journey, `api-*-requirements.md`,
`canonical-taxonomy.md`) are NOT pre-injected — the agent loads them itself (batched
per Rule 1) because whether/which one is needed depends on the task.

## Net effect

With Rules 1–2, a build subagent's startup collapses from ~6 serial reads
(methodology → rules → standards → task-strategy → journey → taxonomy) to:
its methodology read + one batched wave of any remaining task-specific docs. The
methodology read is the one mandatory remaining round-trip.

> **Methodology read fully eliminated (implemented).** Each build/plan/design/reflect
> agent in `agents/*.md` now carries frontmatter (`name`/`description`/`model`/`effort`)
> and its body IS the agent's **system prompt** — framework-loaded and cached. Commands
> dispatch by the native `subagent_type: "sparkle:<agent>"` (production namespace; the plugin
> is installed as `sparkle@marc-gardiner-plugins`) and pass ONLY the variable task context in the prompt.
> The "read your methodology from disk" round-trip is gone entirely; the agent begins
> work on its first turn. This also unlocks per-agent reasoning **effort** (lever 1),
> set in each agent's frontmatter. (Dev note: under `--plugin-dir sparkle`
> the namespace surfaces as `sparkle:<agent>`; install via the marketplace
> for the `sparkle:` namespace these dispatch literals assume.) The c4/e2e agents were
> migrated the same way in ROADMAP Phase 3 (2026-08-15) — no agent in `agents/` is
> dispatched as `general-purpose` any more, and `scripts/agent-registry-guard.sh` fails
> the build if one regresses.