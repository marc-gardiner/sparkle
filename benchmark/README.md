# benchmark/ — Sparkle's cost + mechanical-handoff harness

Implements ROADMAP.md Phase 14. Answers one question:
**did a change to Sparkle make it cheaper/faster without reducing the
quality of what it builds?** — and a cheaper adjacent question, **do the
command → agent → worktree → commit → PR-gate handoffs still work at all?**

The repo's own project skill, `.claude/skills/benchmark-compare/SKILL.md`, walks
through running this; Claude Code loads project skills from `.claude/skills/`
([Skills](https://code.claude.com/docs/en/skills)). It is not part of the
shipped plugin, because its paths only exist inside this repo.

## Why Hello World, not the original FEAT-013/`ai-portal` anchor

The original harness (never actually built — see ROADMAP.md Phase 14 for the
audit that found this) was measured against an external `ai-portal` project
this repo has no access to. Rather than block on that, this rebuild is
anchored on a small, disposable fixture checked into this repo:
`benchmark/fixtures/hello-world/` — a one-function CLI with two tests, pinned
at a fixed base commit.

**This orphans the old $119.94 FEAT-013 anchor.** That's a deliberate
trade, not an oversight: a one-task fixture (a small task, two phases) is cheap enough to run *repeatedly*,
which the original design needed and never had — the old setup showed ±25–35% single-run
variance that only repeat runs can resolve. A fixture too expensive to repeat can't
fix that. A heavier fixture, whose Scout graph has several tasks and design tasks, can be added later under
`benchmark/fixtures/` for work the Hello World fixture is too small to
exercise (task ordering with `blocked_by`, a design task, a task that drops `spec`) — swap `commands` in the
config for that fixture's sequence.

## Two consumers, one harness core

- **`smoke.py`** (+ `scripts/hello-world-check.sh`) — fast, no cost
  analysis. Drives `/sparkle:spec` → `/sparkle:build` → `/sparkle:verify` →
  `/sparkle:close`, then checks the fixture's git history for what each step
  must leave behind: the task branch and task file, the specification in it,
  a committed code change, the approved phase gate, the capture, and a commit
  adding the task's close-out (`check_end_state()`, its eight end-state checks). The fixture ships
  Scout's approved graph (`.sparkle/roadmap/hello-world-greeting.md`): one task
  that keeps every step, `spec` included, and whose description asks for two
  phases, so `/sparkle:build` runs twice (one phase per run) and `phase-gates-approved` wants two
  approved phase gates. `spec` and `build` each end by asking
  the human (the specification's review, each phase's approval); a headless run
  prints `DECISION_NEEDED: ...` and the harness answers from `resolutions`.
  A step that stops politely and explains
  why raises no error, so "every step returned" alone once printed SMOKE
  PASS over a run that verified and shipped nothing.
  Meant to run before a PR against this repo that touches `commands/`,
  `agents/`, or `context/` — the surfaces most likely to break a handoff
  silently.
- **`metrics.py` + `compare.py`** — the cost-comparison side. Same drive
  mechanism, plus token/cost accounting and a baseline diff.

Both call `harness.py`'s `run_lifecycle()`.

## How it drives Claude Code

Headless `claude -p`, not the tmux/capture-pane pattern
`docs/automation-notes.md` documents for TUI automation — confirmed via
`claude --help` (and the [CLI reference](https://code.claude.com/docs/en/cli-reference)) that `-p`, `--output-format json`, `--resume`,
`--plugin-dir`, `--session-id`, and `--permission-mode` all exist. This
avoids the ghost-text failure mode `automation-notes.md` warns about, and
gives structured JSON per turn instead of scraped terminal text. Every
command uses the qualified `/sparkle:<command>` form per
`automation-notes.md` § Use the qualified command name — required for scripted/verbatim input.

**One fresh session and one pinned model per command.** Sparkle tells a person to start a
fresh session for each command and to run each on the model it recommends, so the harness
does the same, and a run measures that and not whatever the person's own default is. The
2026-11-14 smoke run drove all five commands through one resumed session on Fable 5.2,
because nothing was passed, so its cost could not be compared with the Opus baselines.

- **Session.** Each command in the sequence gets a new `--session-id` (a new uuid;
  [CLI reference](https://code.claude.com/docs/en/cli-reference): "Use a specific session ID
  for the conversation (must be a valid UUID)"). A session id cannot be used twice: a probe on
  2026-11-15 got `Session ID ... is already in use`. Only a `DECISION_NEEDED` answer uses
  `--resume`, and it resumes the session of the command that asked. `metrics.py` already reads
  every session id in the harness log, so it sums them.
- **Model.** Each turn passes `--model` ([CLI reference](https://code.claude.com/docs/en/cli-reference):
  "Sets the model for the current session with a model alias such as `sonnet`, `opus`, `haiku`,
  or `fable`, or a model's full name"). The rule is the one `hooks/session-notice.sh` warns by:
  `spec` runs on `opus`; `build`, `verify` and `close` run on the `model` Scout's graph gives
  the task, read with `scripts/task-model.sh` from the task's branch (which `spec` creates).
  A command the table does not name, and a task with no usable graph entry, run on `opus`:
  the pin is never empty. A `model` in the config overrides every command. The answer to a
  `DECISION_NEEDED` runs on its command's model.
- **The log records it.** Every `phase_start` and `phase_end` carries `session_id` and
  `model`, and `metrics.py`'s `phases` windows carry the model.

**Runs against your Claude subscription only — the Anthropic API is not,
and will not be, a supported path.** Confirmed via `claude --help`: only
`--bare` mode restricts auth to `ANTHROPIC_API_KEY`/`apiKeyHelper` ("OAuth
and keychain are never read"; [bare mode](https://code.claude.com/docs/en/headless#start-faster-with-bare-mode)) — plain `-p` reads the same OAuth session an
interactive `claude` login uses, and `harness.py` never passes `--bare`.
`harness.py` unconditionally refuses to run if `ANTHROPIC_API_KEY` or
`ANTHROPIC_AUTH_TOKEN` is present in the environment — no config flag or CLI
flag bypasses this, same no-override spirit as `scripts/commit-guard.sh`. If
you hit it, unset the var; there is no other fix. Two consequences:

- **A run costs nothing beyond your plan's usage window.** It counts against
  the same 5-hour/weekly rate limit an interactive session shares, not a
  metered dollar amount. There is no `max_budget_usd` field or
  `--max-budget-usd` flag anywhere in this harness — that's an
  API-billing-specific concept ("maximum dollar amount to spend on **API
  calls**" per `claude --help`) that doesn't apply here.
- **`metrics.py`'s `$` figures are a modeled comparison unit**, not a real
  invoice line. They're computed from token counts against published API
  rates purely so two runs are comparable on a common yardstick — nothing is
  actually billed per-token under a subscription. Treat `cost_usd` as "what
  this would cost on the API," not "what this cost."

**`DECISION_NEEDED` fails closed.** The original design's surviving
`SKILL.md` described "answering the assistant's questions via a Haiku
classifier." This rebuild drops that: for an unattended run, guessing an
answer to a decision point is exactly the kind of self-waived gate
`scripts/commit-guard.sh`'s no-override principle exists to forbid. A
`DECISION_NEEDED` with no pre-declared `resolutions` entry in the config
halts the run visibly instead. The config's `resolutions` answer the two
decisions the Hello World sequence reaches (the specification's review in
`spec`, each phase's approval in `build`), so nothing else should trigger it.

When a resolution *is* declared, the re-dispatch is a first-class turn: it is
parsed, checked for `is_error` and for a halt marker exactly as the turn that
raised the decision was, and logged as its own `<command>:resolution` phase so
it gets a window in the metrics report. Its result used to be discarded
entirely, so a resolution turn that failed left the run reporting the phase as
a success (ROADMAP.md Phase 54, BUG-25). One declared answer buys one
re-dispatch — a second `DECISION_NEEDED` on the resolution turn fails closed
for the same reason the first one does, rather than looping.

## Procedure (cost comparison)

1. `cp benchmark/config.example.json benchmark/config.json` and edit —
   `plugin_dir` should point at the Sparkle build under test.
2. `python benchmark/harness.py --config benchmark/config.json --keep` — stages a
   clean copy of the fixture into `benchmark/.runs/<label>/sut`, with a local bare
   `origin.git` beside it (Sparkle cuts its branches from `origin`) and a `worktrees/`
   folder for the build's worktrees, drives the command sequence, writes
   `<label>.harness.log`. `--keep` matters: without it a run that succeeds deletes
   `benchmark/.runs/<label>/` (SUT, origin, worktrees and log), and steps 3 and 4 have
   nothing to read. A run that fails is always kept.
3. `python benchmark/metrics.py --run-dir benchmark/.runs/<label> --label <label> --cwd benchmark/.runs/<label>/sut --out runs/<label>.metrics.json`
4. `python benchmark/compare.py benchmark/baselines/<baseline>.json runs/<label>.metrics.json --quality-gate --sut-dir benchmark/.runs/<label>/sut --config benchmark/config.json`

`--config` is what supplies the quality gate's `coverage_paths` — which
changed files count as production and which as tests, for the SUT's own
language. Leave it off and the coverage half of the gate reports
`coverage_measured: false` and **fails**, rather than passing on a check it
never ran.

## Procedure (mechanical check)

```
bash scripts/hello-world-check.sh
```

A run that passes removes its folder, and its harness log is copied beside it first, to
`benchmark/.runs/<label>.harness.log`; the script prints the path and the `metrics.py`
command to price it:

```
python benchmark/metrics.py --run-dir benchmark/.runs --label <label> --cwd benchmark/.runs/<label>/sut --out runs/<label>.metrics.json
```

`--cwd` names a folder that is gone by then. That is fine: `metrics.py` finds each transcript by
its session id. A run that fails keeps its whole folder, log included.

## Quality topologies (ROADMAP.md Phase 87, Wave 2 item 7)

The fixture has no `.sparkle/quality.md`, so a default run gets the registry's defaults and
stays comparable with the baselines. `benchmark/topologies/` holds two topologies a run can opt
into: `small-cli.quality.md` (a small command-line tool) and `ui-api.quality.md` (a UI plus an
API). Set `quality_topology` in the config and `harness.py`'s `stage()` copies that file into
the staged fixture as `.sparkle/quality.md`, in the pinned commit, before any command runs.
The path resolves against the repo root, like the config's other paths. Leave it out for the
default run.

After step 1 of the cost procedure, the three runs are:

```
# the default topology: config.json as copied, no quality_topology
python benchmark/harness.py --config benchmark/config.json --keep --label topo-default

# the small CLI: add  "quality_topology": "benchmark/topologies/small-cli.quality.md"  to config.json
python benchmark/harness.py --config benchmark/config.json --keep --label topo-small-cli

# the UI plus an API: set  "quality_topology": "benchmark/topologies/ui-api.quality.md"
python benchmark/harness.py --config benchmark/config.json --keep --label topo-ui-api
```

The metrics and compare commands then take the same `<label>`. Only the default run has a baseline to compare
against. `tests/quality/fixture-topologies.test.sh` checks both topologies without a `claude`
run: an `enforce` dimension with no checker is refused at plan time, and an `off` one reads
"not covered" in the trust package.

## What's still open (see ROADMAP.md Phase 14)

- **`RATES` in `metrics.py` were verified on 2026-11-15** against Anthropic's
  pricing page for Fable 5.2, Opus 5.5, Sonnet 5.5 and Haiku 5.5, so `rates_verified`
  is `true`. Metrics JSON written before that date carries `false` and
  placeholder costs; don't compare against it. Two known gaps, both noted in
  `metrics.py`: cache writes are priced at the 1-hour rate (what Claude Code
  wrote in every local transcript checked), and Haiku 5.5's higher rate for
  prompts over 100K tokens is not applied, so long Haiku prompts are
  under-costed. A model with no row is priced as Sonnet 5.5, and `metrics.py`
  prints a warning naming it, so that is never silent.
- **Every baseline recorded so far ran an earlier sequence: one task that drops `spec`, run by `task`
  (before 20.0.0) or by one `build`. None is comparable with a run of the current one
  (`spec` → `build` → `build` → `verify` → `close`, a task that keeps `spec`, two phases).** Smoke is the only check re-pointed for now; re-recording the baselines waits until the roadmap is clear.
- **Re-baselined 2026-11-09.** `benchmark/baselines/hello-world-19.28.0.json` is run b
  of two on the Hello World fixture, driven `task` → `verify` → `close` (`task` is gone since 20.0.0; `build` replaced it) with Scout in front
  ($7.18 and $7.39, 86 and 88 turns; both gates passed, rates verified; per-run table in
  `benchmark/baselines/README.md`). The two are within 2% of each other, but two runs
  do not settle the ±25–35% noise range, so read a
  cost difference under about 20% on this fixture as noise. It covers only a
  task that drops `spec` (started with `/sparkle:build "<request>"`). The fixture's task now
  keeps `spec`, so the next baseline starts a new series. The older
  `hello-world-9.3.1.json` ($2.07, 33 turns) is kept as history only: it ran
  an older command sequence with no Scout trace, so no run from 10.0.0 on compares with it.
  The first live run
  (2026-08-18, 91 turns) confirmed the command → agent → worktree → commit
  chain and `metrics.py`'s transcript-location assumption work for real.
- **Per-dispatch numbers are an estimate, not a paired measurement.**
  `metrics.py` (schema 2) lists every subagent that ran with its turns, cold
  start, peak context, cost and a `delegation_margin_usd`: what the dispatch
  saved or lost against the parent doing the same work inline. The margin
  counts cache writes only and assumes the parent would have taken in the same
  work, so use it to rank dispatches. A direct measurement still needs a paired
  delegated/non-delegated run. `grounding_ratio` is still a stub, waiting on
  ROADMAP.md Phase 22's machinery.
- **`compare.py`'s quality gate needs `coverage_paths` in the config to say
  anything about coverage.** The globs are no longer hardcoded to Python in
  `main()`, but nothing infers them from the SUT either: a project that does
  not declare them gets `coverage_measured: false` and a failed gate. That is
  deliberate (a gate that cannot measure must fail closed), but it does mean
  a new fixture is one config field away from a red gate.
- **Repeat runs are free of $ but not free of quota.** Running the fixture
  several times to resolve the noise floor still consumes your
  subscription's usage/rate-limit window, same as running that many
  interactive sessions would. `harness.py` detects a rate-limit hit mid-run
  and halts with a distinct message rather than a generic error — if you see
  it, wait for the window to reset rather than treating it as a bug.
