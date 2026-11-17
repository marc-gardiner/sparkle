---
description: Run the finished work the way a user would — a browser for a web app, the real command for anything else
argument-hint: <slug | journey-id> [--sections csv] [--skip-ux-check]
---

# VERIFY - Run It Like a User

Prove the finished work holds up for a real user. `/sparkle:verify` runs the thing the way a
user would and reports what it found: a browser run through the task's documented user
journey for a web app, the project's real command or request for anything else. It is the
third stage: `spec -> build -> verify -> close`.

It does one job: run the finished work the way a user would. The checks that read the code —
lint, types, build, and the tests the phase affects — run inside `/sparkle:build` (the verifier), as the
code is written, and the taxonomy lint runs at the end of `/sparkle:spec`. Verify does not repeat
either. The one test run it does own is the **full suite**, once, before it starts the app
(§ Run the full suite): build runs only the affected tests each phase.

## Entry

Flags: --sections csv, --skip-ux-check, --max-tabs N, --persona-override role=email,...

**Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md` up to its phase gate,
choose the mode (§ Choose the mode below), then run the phase gate that mode names.** Verify writes a
report, so it is a mutating invocation, and the deltas are:

- Discovery follows the mutating-command policy (cache-eligible, `--fresh` forces a fetch).
- The clean-tree check runs for real.
- Slug resolution accepts **either** a task slug or a journey id, and the resolution order
  is specific to this command — see `context/verify/e2e.md § Parse Args + Resolve Journey`. In `journey` mode
  there is no work item, so slug resolution, the branch sync and the checkout do not apply.
- The phase gate depends on the mode. A browser run executes
  `${CLAUDE_PLUGIN_ROOT}/context/phase-gates/e2e-gate.md`. An entry-point run has no
  `phase-gates.md` section; `context/verify/entry-point.md § Where to run` checks what it needs. A
  dropped verify (below) needs no gate.

Verify works on both v1 and v2 Sparkle structures — no v1 guard.

## Check arguments

**Arguments provided**: `$ARGUMENTS`

Classify by argument parsing alone — no bash, no tool call.

| `$ARGUMENTS` | Action |
|---|---|
| contains `--taxonomy` | Print the text below and **stop**. Do not run the preflight. |
| first token is `e2e` | Print the one-line notice below, drop the `e2e` token, and carry on with the rest. |
| anything else (including empty) | Carry on. |

`--taxonomy` text:

```
/sparkle:verify --taxonomy has been retired. The taxonomy lint runs at the end of
/sparkle:spec and again before /sparkle:build starts. [retired flag]
Fix: run the lint by hand:
  Q=$(mktemp "${TMPDIR:-/tmp}/sparkle-quality.XXXXXX")
  bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q" &&
  bash ${CLAUDE_PLUGIN_ROOT}/scripts/taxonomy-lint.sh --quality "$Q" .sparkle/tasks/<slug>.md
```

`e2e` notice (printed once, then the run runs as normal):

```
"/sparkle:verify e2e" is now just "/sparkle:verify". The e2e word is ignored.
```

The lint, type, build and test checks the bare `/sparkle:verify` used to run are not
replaced by anything here: `/sparkle:build` runs them in the verifier of every phase. Empty `$ARGUMENTS`
is a usage error (§ Choose the mode).

## Choose the mode

| Situation | Mode | Load and execute in full |
|---|---|---|
| No argument | none | Print `Verify needs a task or a journey to run. [no argument]` and `Fix: /sparkle:verify <slug | journey-id>`, and stop |
| A task slug whose approved graph drops `verify` (`bash ${CLAUDE_PLUGIN_ROOT}/scripts/step-dropped.sh . <slug> verify "$(git rev-parse <branch>)"` exits 0) | none run; capture only | `${CLAUDE_PLUGIN_ROOT}/context/verify/capture.md` |
| The argument is a journey id (a file in `.sparkle/e2e-journeys/`) | browser run | `${CLAUDE_PLUGIN_ROOT}/context/verify/e2e.md` |
| A task slug whose user-journey document exists, by the resolution order in `context/verify/e2e.md § Parse Args + Resolve Journey` | browser run | `${CLAUDE_PLUGIN_ROOT}/context/verify/e2e.md` |
| A task slug with no user-journey document | entry-point run | `${CLAUDE_PLUGIN_ROOT}/context/verify/entry-point.md` |

A journey document is the signal that the task has a browser flow to run, so a task that
has one gets the browser run even if `e2e-config.md` is missing: the E2E gate then runs the
setup interview itself (`context/verify/e2e-init.md`), writes the file, and the run goes on. When
nobody can be asked (a cloud or `claude -p` run) the gate writes nothing, names the answers
that are missing and stops, ending with `Fix: run /sparkle:verify <slug> in a session where you
can be asked`. Say which mode was chosen, and why, in one line before starting.

A human approved the graph that drops `verify` (the gate prints `approval  required` for it), so
the drop wins over a journey document. Nothing is run and no report is written; the capture says
verify was dropped and gives the reason the script printed.

For a task slug in either run mode, run the full suite first (§ Run the full suite). Then load **one** file for the run. They are two modes, not two chapters. Everything after the load is that
file's own steps; pass it the remaining arguments (the `e2e` token, if there was
one, is already consumed).

## Run the full suite

The full suite runs once per task, here, so build does not pay for it in every phase.
Run it **before** the browser run or the entry-point run, in the modes that
load `e2e.md` or `entry-point.md` for a task slug. A journey id has no task and no code change to
test, and a dropped verify ran the full suite in build's last phase (`integration-verification.md`
§ The verifier), so neither runs it here.

1. Take the command from `.sparkle/profile.md` § Commands, the `### Full Suite` block (the one
   `scripts/flake-scan.sh` reads, through `profile_command`). When the profile has no such block,
   discover the command as `context/build-steps/integration-verification.md § The test run` does.
   Run it from the task's checkout and tee its full output to a log; read back only the summary and
   the failing lines.
2. A failing test listed in `.sparkle/profile.md` § Known Failures does not count, as in the verifier's
   test run: show the list. Any other failing test **stops verify**: show the failures, do not start
   the app, write no report and no capture, and stop with two parts. What happened: `The full
   suite has failing tests, so verify did not start. [full suite: FAIL]` and the failures. Then
   `Fix: /sparkle:build <slug>`, which takes the task back to build.
3. Green: say `full suite: PASS (<passed>/<total>)` in one line and go on to the mode's own steps.

## The last step: the capture

Every verify run ends with the capture (`${CLAUDE_PLUGIN_ROOT}/context/verify/capture.md`): a
short record of how the task went, built from the logs and numbers that already exist.
`e2e.md` and `entry-point.md` load it after their report is committed. A run that ends `FAIL` does not write it; the task is going
back to build.

The capture also fills what build left `pending`: every evidence line of a check whose cadence
is `verify` (`scripts/quality-evidence.sh --verify`). Today that is latency, in two halves. A
browser run reads each page's Core Web Vitals (LCP, INP, CLS) through a fixed snippet,
`context/verify/web-vitals.js`, and `scripts/web-vitals.sh` judges them at the 75th percentile
against web.dev's "good" thresholds. A task that changed an API has its Apdex score taken by
`scripts/latency-apdex.sh --verify` before the capture, in either mode. A line the capture
cannot fill stays `pending`, and close reports it not covered
(`docs/quality-programme-design.md` § Core Web Vitals, read from the browser walk).

## Usage

```
/sparkle:verify <slug>               # Browser run if the task has a journey, else run its real entry point
/sparkle:verify <journey-id>         # Run a journey directly, with no work item
/sparkle:verify <slug> --sections all
```

The browser options (`--sections` and the rest) and their examples are at the end of
`context/verify/e2e.md`. An entry-point run takes only the slug.

## Notes

- `/sparkle:close` requires this report (not FAIL), or a graph that drops `verify` with an
  approved reason — `phase-gates.md` § Phase Gate: /sparkle:close, the verify-ran check.
- A browser run needs `.sparkle/e2e-config.md` and a running app. Nothing is set up beforehand:
  the first run asks for the config and drafts `.sparkle/ux-patterns.md`, and both land on the
  rolling `sparkle/admin` PR (`context/verify/e2e-init.md`, `context/verify/ux-ingest.md`).
  An entry-point run needs a command a user would run, recorded in
  `.sparkle/profile.md` § Commands § Run or discoverable from the project's own files.
