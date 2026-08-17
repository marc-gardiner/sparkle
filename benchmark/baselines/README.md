# benchmark/baselines/

Versioned `metrics.py` output, one file per anchor point. `compare.py` diffs
a candidate run against one of these.

## Anchors

None yet. `hello-world-<sparkle-version>.json` will be added here once the
first live run has completed — see `benchmark/README.md` § What's still
open. The prior FEAT-013/`ai-portal` anchor ($119.94, referenced in
`docs/performance-optimization-2.0.md` Part 8) is orphaned, not reproduced —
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
