# benchmark/baselines/

Versioned `metrics.py` output, one file per anchor point. `compare.py` diffs
a candidate run against one of these.

## Anchors

**`hello-world-19.28.0.json`** — promoted 2026-11-09. It is run b of two
(`task` → `verify` → `close`, the sequence since Phase 101; Opus 5.5 pinned, close halting at the PR gate
on the fixture's missing remote, the fixture's "one task that drops `spec`" wording). Both runs
passed the quality gate (`gate_passed: true`) with `rates_verified: true`, and the mechanical check
(`bash scripts/hello-world-check.sh`) printed SMOKE PASS first. Each run has Scout's trace, the TDD,
verifier, standards and adversarial agents, and no reflection agent:

| Run | Turns | Cost | Wall time | Measured against |
|---|---|---|---|---|
| a (2026-11-09) | 86 | $7.18 | 18 min | Sparkle 19.28.0 (`59dcb01`) |
| b (2026-11-09) — the anchor | 88 | $7.39 | 18 min | Sparkle 19.28.0 (`59dcb01`) |

Mean $7.28; the two are within 2% of it. Only two runs were taken (the rule below asks for at least
two); a third run would tighten the noise range, which is still taken from the older ±25–35% figure
below. Treat a cost difference under about 20% on this fixture as noise.
It is a one-task fixture whose task drops `spec`, so it says nothing about a task that keeps `spec`.

**`hello-world-9.3.1.json`** — promoted 2026-10-28, kept as history. It is run c of three
(`task` → `reflect` → `ship`, before Phase 101 swapped `reflect` for `verify` and `ship` for `close`;
$2.07, 33 turns). **Do not compare a new run against it:** it predates Scout (10.0.0) and the
four-stage sequence, so it has no Scout trace, no `verify`, and runs the TDD and
reflection agents only. Its three runs were $1.72, $2.49 and $2.07. A cost comparison from 19.28.0 on
uses `hello-world-19.28.0.json`.

The prior FEAT-013/`ai-portal` anchor ($119.94, referenced in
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
