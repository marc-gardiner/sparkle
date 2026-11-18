# What Sparkle is not doing

Ideas that came up in research and were turned down, each with the reason. Read this before you
add one to `ROADMAP.md`, so it is not proposed twice. An idea comes off this list only when a real
session shows the failure it would fix.

The bar for anything new is in `ROADMAP.md` (§ The bar for new work): it must describe a failure
seen in a real session, and it must fit the philosophy. If it can be built from what Sparkle
already has, it does not get a new command or agent.

## Rejected from research batches

| Idea | Why not | Where it came from |
|---|---|---|
| Issue-tracker skills (triage, publish tickets, tracker-backed maps, swarm implement) | Sparkle keeps its state in git and Scout's `tasks:` graph. A tracker backend adds a second place for the same truth, and a lot of code to keep them in step. | Batch 4, skills research |
| A teaching or learning workspace | Unrelated to building software with a plugin. | Batch 4, skills research |
| A skill that writes an interactive script for steps only a human can do | `/sparkle:ignite` already walks you through setup. | Batch 4, skills research |
| A second research command | `/sparkle:spec`'s research stage already runs lanes, grades evidence and attacks high-stakes picks. | Batch 4, skills research |
| A separate `intent.md` per feature | The feature spec is the intent. | Batch 4 plan |
| A critical-paths marker | No failure has shown a need for it. | Batch 4 plan |
| Handing work to a model from another vendor, or a router that picks the model per request | `context/model-map.md` already picks the model and effort for each task. | Batch 4 plan |
| Stacked PRs | A stacked PR once landed in a dead branch. One combined PR per batch instead. | Past batch |
| One integration branch per feature | It recreates the large PR that Scout exists to avoid. One `<type>/<slug>` branch and PR per task stays. | Batch 4, git workflow research |
| Hooks that run the tests | A hook that runs a suite on every commit costs minutes and does not prove the tests are the right ones. The verifier and `/sparkle:verify` run them where the result is recorded. | Batch 4, quality research |
| CRAP and duplication tools | They measure function-level shape, which feeds no reading Sparkle acts on. File size counts as context cost, and Scout's budgets already count it. | Batch 4, skills research |
| Compatibility aliases for renamed commands or flags | There is one user. Renames are clean. | Standing rule |
| Folding `/sparkle:reflect` into close, or deleting it | Reflect is how a failed run is salvaged: when a task cannot be finished, it at least pulls out what the run taught. A run that succeeds does not need it, so 'no run has used it' is not a reason to cut it. | Marc, 2026-11-14 |
| A `/sparkle:futures` command | It would print again what `/sparkle:close` already records: Scout measures every task, `scripts/testability-scan.sh` reads test gaps, and `scripts/structure-scan.sh` reads file size and imports. Scout now reads the structure readings close keeps, before it splits. | Whole-repo sweeps design, 2026-11-17 |
| A futures agent, or a per-phase futures step in build | The plain "why this is worth doing" already exists. `/sparkle:reflect` writes structural observations as future costs, close promotes them to proposed roadmap items, and build's `readability-complexity` reading is the per-phase step. | Whole-repo sweeps design, 2026-11-17 |
| A port of the personal skill's `futures-scan.py` (542 lines of Python) | Four of its five outputs exist in Sparkle's own scripts. The fifth, the guardrail against a deleted test, an added skip or an always-pass assertion, waits in `ROADMAP.md` § Ideas not scheduled. | Whole-repo sweeps design, 2026-11-17 |
| Waste detectors: Knip, Vulture, cognitive complexity | Like CRAP and duplication tools, they measure function-level shape, which feeds no reading Sparkle acts on. | Whole-repo sweeps design, 2026-11-17 |
| A 0 to 100 health score | The quality programme allows no composite score (Phase 87). | Whole-repo sweeps design, 2026-11-17 |
