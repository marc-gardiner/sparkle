# benchmark/baselines/

Versioned `metrics.py` output, one file per anchor point. `compare.py` diffs
a candidate run against one of these.

## Anchors

**`hello-world-9.3.1.json`** — promoted 2026-10-28. It is run c of three
(`task` → `reflect` → `ship` — before Phase 101 swapped `reflect` for `verify`; Opus 5.5 pinned, ship halting at the PR gate on the
fixture's missing remote). The three runs, each with `gate_passed: true` and
`rates_verified: true`:

| Run | Turns | Cost | Measured against |
|---|---|---|---|
| a (2026-10-23) | 30 | $1.72 | `0dd97e5`-era plugin |
| b (2026-10-28) | 47 | $2.49 | `0dd97e5`-era plugin |
| c (2026-10-28) — the anchor | 33 | $2.07 | `d8cb7d9` (Sparkle 9.3.1 plus benchmark-only fixes) |

Mean $2.09; the three sit between 18% below and 19% above it, inside the ±25–35%
noise range below. Treat a cost difference under about 20% on this fixture as noise.
It is a one-task fixture whose task drops `spec`, so it says nothing about a task that keeps `spec`. It predates Scout, which adds a trace before the task starts. The prior FEAT-013/`ai-portal` anchor ($119.94, referenced in
`docs/orchestrator-cost-findings.md`) is orphaned, not reproduced —
that project isn't reachable from this repo. Do not try to recreate its
exact numbers against the Hello World fixture; they measure different
projects at different scopes and were never comparable to begin with.

## Adding a new anchor

Only promote a run to a baseline once:
1. It completed with `quality_gate.gate_passed: true`.
2. It's been repeated at least once — Part 8 measured ±25–35% single-run
   noise; a single run is not a baseline.
3. `rates_verified: true` in the metrics JSON.

Name it `<fixture>-<sparkle-version>.json` and note it in this file with the
date and the Sparkle commit it was measured against.
