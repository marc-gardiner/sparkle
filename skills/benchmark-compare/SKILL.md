---
name: benchmark-compare
description: Use when evaluating whether a change to Sparkle (a new version, a prompt/command tweak, a token-performance optimization) actually improves outcomes — runs the same feature build through the developer-emulating harness and compares cost / tokens / wall-clock / per-agent metrics against an established baseline, with a quality gate so a token win can't hide a quality loss.
---

# Benchmark & compare a Sparkle change against a baseline

Use this to answer: **"did my change make Sparkle faster/cheaper *without* reducing the quality of what it builds?"** It drives the real phased workflow (no shortcut prompts), measures per-phase / per-agent / per-turn cost, and diffs against a stored baseline.

The tooling lives in the repo's `benchmark/` directory; baselines in `benchmark/baselines/`. Read `benchmark/README.md` for harness internals.

## When to use
- You changed a command, agent prompt, model routing, or the context layout and want to know the token-performance impact.
- You're comparing two plugin versions (e.g. 1.8.4 vs 2.0.0) on the same feature.
- You want to confirm an optimization (e.g. orchestrator context-pruning) lowered cost while tests/coverage held.

## Inputs you need
1. **A candidate config** (copy `benchmark/config.example.json`): points at a SUT project clone, the **plugin build under test** (`--plugin-dir`), a settings file (`benchmark/settings.template.json`), the phase list with `repeat_phases: ["build"]`, a **feature brief** (WHAT only — never workflow-spanning text), and `feature_ref`.
2. **A baseline** to compare against, from `benchmark/baselines/` (e.g. `2.0.0-feat013-phased.json`). For an apples-to-apples result the candidate must build the **same feature** the baseline did.

## Procedure

1. **Stage the project** to a clean, identical starting point (same as the baseline used) — e.g. reset the SUT clone to the agreed baseline commit/snapshot, and archive prior Claude transcripts so token accounting is clean. Run **sequentially** with any other version (no contention).

2. **Run the workflow** (developer-emulating, full delegation):
   ```
   python benchmark/harness.py develop --config <candidate>.json
   ```
   It issues `…:plan <brief>` → `…:creative <ref>` → `…:build <ref>` (build re-issued until `BUILD_COMPLETE`), answering the assistant's questions via the Haiku classifier. Watch `<log_dir>/<label>.harness.log` for phase boundaries / `build_iter` / `FINISH`.

3. **Collect metrics:**
   ```
   python benchmark/metrics.py --config <candidate>.json --out runs/<candidate>.metrics.json
   ```
   (If the run drifted past `BUILD_COMPLETE` into reflect/archive, set `final_end_iso` in the config to the BUILD_COMPLETE timestamp so the scope stays plan→creative→build.)

4. **Compare to the baseline:**
   ```
   python benchmark/compare.py benchmark/baselines/<baseline>.json runs/<candidate>.metrics.json
   ```
   Reports cost / output tokens / total billed / active wall-clock deltas, the **build main-loop cost share** (the optimization target — the Opus orchestrator is usually 65–85% of build cost), per-phase cost, and a verdict. Lower cost/wall = better.

5. **Quality gate — REQUIRED before calling it a win.** `compare.py` measures tokens/cost/turns only, *not* correctness or coverage. A cost drop is a real improvement **only if quality held**. Confirm, vs the baseline's deliverable:
   - the feature is **complete** (all phases built; the same surfaces exist — e.g. both the widget and the admin page),
   - **tests pass** (run the suite) and **test/E2E coverage did not shrink** (`git diff --numstat` on the feature branch, categorized — production code + tests should not drop),
   - no convention regressions (e.g. file-extension conventions).
   If quality dropped, a lower cost is a regression, not a win.

6. **Verdict:** the change improved outcomes iff **cost and/or wall-clock fell AND the quality gate passed**. Record the result; if it's a new reference point, save the metrics JSON into `benchmark/baselines/` and note it in `benchmark/baselines/README.md`.

## Interpreting / where to optimize
- **Cost is dominated by the Opus main-loop orchestrator** (cost ≈ `turns` × `cached-prefix`; ~$0.19–0.24/turn vs ~$0.04–0.10 for sub-agents). Watch `build main-loop cost share`, `turns`, and `$/turn` in the compare output.
- **The lever is TURN COUNT, not prefix size.** The prefix is ~96% `cache_read` (billed at 0.1×), so it's cheap *per turn* — shrinking it barely moves `$/turn`. Real wins came from **fewer orchestrator turns** (trust sub-agents, minimal narration, phase-boundary-only state writes: 347→262 turns, −6% cost — shipped) and from the **uncached/static** prefix (command-body size, cache *writes*). **Do NOT** chase a smaller cached prefix via "gather discipline" / context pruning (targeted reads, tee-and-summarize): it was tried and **regressed +125%** because finer-grained gathering *adds* turns (see `docs/performance-optimization-2.0.md` Part 8).
- **Consolidating agents** (e.g. fusing test+code) speeds up wall-clock but can *raise* cost if it adds orchestrator turns — verify with `compare.py`, don't assume.

## Caveats
- **N is small.** A single run carries model nondeterminism; repeat (snapshots make it cheap) before trusting a small delta.
- Keep conditions identical to the baseline: same model, same `settings` (allow-list + plugin isolation), same feature brief, sequential execution.
- Retail cost assumes 5-min cache writes (1.25×); adjust `RATES` in `metrics.py` if pricing changes.