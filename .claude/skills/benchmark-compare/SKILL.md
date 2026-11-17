---
name: benchmark-compare
description: Use when evaluating whether a change to Sparkle (a new version, a prompt/command tweak, a token-performance optimization) actually improves outcomes — runs the real Hello World fixture through the harness and compares cost / tokens / turns / per-agent metrics against a stored baseline, with a quality gate so a token win can't hide a quality loss. Also covers the fast mechanical smoke check (no cost analysis) for confirming Sparkle's command → agent → worktree → commit → PR-gate handoffs still work.
---

# Benchmark & compare a Sparkle change against a baseline

Use this to answer: **"did my change make Sparkle faster/cheaper *without*
reducing the quality of what it builds?"** — or the cheaper adjacent
question, **"do the mechanical handoffs still work at all?"**

The tooling lives in `benchmark/`; read `benchmark/README.md` for internals,
including what's still unverified (the transcript-location assumption,
and two known gaps in the pricing rates — see its "What's still open"
section before trusting a cost number).

## Which mode

- **Mechanical check, no cost analysis** — fast, cheap, run before a PR
  against this repo that touches `commands/`, `agents/`, or `context/`:
  ```
  bash scripts/hello-world-check.sh
  ```
  Drives `/sparkle:spec` → `/sparkle:build` → `/sparkle:verify` → `/sparkle:close`
  against the Hello World fixture, then checks what the run left in git
  (`benchmark/smoke.py`'s `check_end_state()`, its eight end-state checks): the task branch,
  the task file on it with its specification, a commit that changes code
  outside `.sparkle/`, the approved phase gate, the verify capture, and the
  close-out. `close` halting at the PR step is
  expected (the fixture's `origin` is a local bare repository, not GitHub, so
  there is no PR to open; `docs/automation-notes.md § PR CLI must be authenticated, or Sparkle halts`), but
  the halt is not the pass: a run passes only when all eight end-state checks hold.

- **Cost comparison against a baseline** — see below.

## Inputs you need

1. **A candidate config** (copy `benchmark/config.example.json`): the
   plugin build under test (`plugin_dir`), a settings file
   (`benchmark/settings.template.json`), the SUT fixture (defaults to
   `benchmark/fixtures/hello-world`), and the command sequence to drive
   (defaults to `spec` → `build` → `verify` → `close`).
2. **A baseline** to compare against, from `benchmark/baselines/`. For an
   apples-to-apples result the candidate must run against the **same
   fixture** the baseline did. `hello-world-19.28.0.json` is the current
   anchor, but it was recorded with `task` → `verify` → `close`, and `task`
   is gone in 20.0.0, so a run of today's `spec` → `build` → `verify` → `close` is not
   comparable with it until it is re-baselined. `hello-world-9.3.1.json`
   is history only (`benchmark/README.md`, `benchmark/baselines/README.md`).

## Procedure

1. `python benchmark/harness.py --config <candidate>.json --keep` — stages a
   clean, disposable copy of the fixture (with a local bare `origin.git` and a
   `worktrees/` folder inside the run folder), drives the command sequence via
   `claude -p`/`--resume`, writes `benchmark/.runs/<label>/<label>.harness.log`.
   `--keep` matters: without it a run that succeeds deletes
   `benchmark/.runs/<label>/`, and steps 2 and 3 have nothing to read.
2. `python benchmark/metrics.py --run-dir benchmark/.runs/<label> --label <label> --cwd benchmark/.runs/<label>/sut --out benchmark/.runs/<label>/<label>.metrics.json`
3. `python benchmark/compare.py benchmark/baselines/<baseline>.json benchmark/.runs/<label>/<label>.metrics.json --quality-gate --sut-dir benchmark/.runs/<label>/sut --config <candidate>.json`
   Reports cost / turns / `$/turn` deltas, main-loop turn share, a
   deterministic quality gate (test-suite exit code + a config-driven
   production-vs-test LOC delta — no model judgment in the pass/fail), and
   a verdict.
4. **N=1 is not enough.** Earlier measurements showed ±25–35% single-run variance from planner/topology
   nondeterminism — `compare.py`'s output carries a standing reminder of
   this. Repeat before trusting a small delta; the Hello World fixture is
   deliberately cheap enough to make that affordable.
5. **Verdict:** the change improved outcomes iff cost and/or wall-clock
   fell **and** `quality_gate.gate_passed` is `true`. If it's a new
   reference point, save the metrics JSON into `benchmark/baselines/` per
   that directory's `README.md` (repeat runs + verified rates required
   first).

## Interpreting / where to optimize

- **Cost is dominated by turn count, not prefix size.** The orchestrator's
  context prefix is ~96% `cache_read` (billed at 0.1×) — cheap per turn.
  Real wins come from **fewer turns**: trust subagents, minimal
  narration, phase-boundary-only state writes. **Do NOT** chase a smaller
  cached prefix via finer-grained gathering (targeted reads,
  tee-and-summarize) — it was tried and regressed +125% cost, because
  finer-grained gathering *adds* turns.
- **`main_loop_turn_share_pct`** is the share of all turns taken in the
  main loop rather than in subagents — watch it move on a change that
  touches dispatch structure. It counts turns, not dollars: the ~−55% win
  from moving orchestration into `build-orchestrator-agent` (Sonnet rate +
  fresh per-phase context; the agent was folded back into `/sparkle:build`)
  was measured on total `cost_usd`, not on this.
- **Consolidating agents** speeds up wall-clock but can *raise* cost if it
  adds orchestrator turns — verify with `compare.py`, don't assume.

## Caveats

- **Runs against your Claude subscription, not a metered API key** — see
  `benchmark/README.md` § How it drives Claude Code. `harness.py` refuses to
  run if `ANTHROPIC_API_KEY`/`ANTHROPIC_AUTH_TOKEN` is set, always: there is
  no flag to override it, so unset them. Repeat runs cost nothing in dollars but still consume your
  plan's usage/rate-limit window; a rate-limit hit halts with its own
  distinct message rather than a generic error.
- **`benchmark/metrics.py`'s `RATES` were checked against published
  pricing on 2026-10-23** (`rates_verified: true`). Two known gaps: cache
  writes are priced at the 1-hour rate, and Haiku's higher rate for prompts
  over 100K tokens is not applied. Metrics written before that date carry
  `false`; don't compare against them. Under subscription auth the cost is
  a modeled comparison unit, not a real invoice line.
- Keep conditions identical to the baseline: same model, same fixture,
  same command sequence, sequential execution (no contention with another
  run).
- A `DECISION_NEEDED` mid-run halts the harness rather than guessing an
  answer — see `benchmark/README.md`. Pre-declare a `resolutions` entry in
  the config if the answer is genuinely known ahead of time.
