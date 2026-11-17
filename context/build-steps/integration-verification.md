### The verifier: integration verification (tests, build, lint and the spec check)

The integration loop (run → check → on a failure, fix → run again; ceiling 2,
escalates to a human). It bundles all three checks below into one loop rather than
three, mirroring how `/sparkle:verify` already bundles the same three checks —
matches build ∥ lint actually running concurrently, not sequentially.

The verifier runs the tests, build and lint; its test run is the one after the TDD agent's. **All three must pass** — and, for a project that set `universe_path` in `sparkle-config.md`, so must the spec check (§ The optional checks; `spec-check.md`).

**Which suite runs.** Every phase runs the **affected tests**, per
`${CLAUDE_PLUGIN_ROOT}/context/affected-test-selection.md`. The **full suite** runs once per task, at
`/sparkle:verify` (before its browser run or entry-point run), so build does not pay for it in every
phase. The one exception is a task that drops `verify`: nothing later would run it, so the verifier runs the
full suite in the task's **last phase** instead (for a task that drops `spec`, its one pass is its last
phase). Ask the script, never the task file:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/step-dropped.sh <repo> <slug> verify
```

Exit 0 (verify dropped) in the task's last phase: `suite: full`. Any other case, including exit 1
(the task keeps verify): `suite: affected`.

**Each check runs only at its effective cadence.** A dimension's cadence is in the topology
(`quality-topology-check.sh --effective "$Q"`, the cadence column, with `$Q` from
`judged-quality.sh` as in the diff-coverage read below), and
the verifier runs a check only when that cadence is `per-phase` (or `per-pr` or `per-push`: nothing stores
those readings anywhere else yet, so they are read here, as per-phase ones are): the tests, build, lint,
spec check, CI parity report, coverage, the API lint and breaking-change checks (the API checks), the SBOM
check and the evals check. One whose cadence is `verify` (§ Latency) is not run here,
and one that runs nightly, weekly or at release is not either. Its evidence line, written by
`scripts/quality-evidence.sh` when you update Sparkle's files, says where it does run (`pending`, or `skipped — runs <cadence>, not
per phase`). Where a script decides whether a check applies, as `scripts/api-spec-lint.sh` or
`scripts/eval-run.sh` does for its own dimension, that script still decides; nothing here re-derives it.
Read the cadence column for `licence-compliance`, `output-accuracy-evals`, `grounding`, `interoperability`
and `api-compatibility`, and put `skip: <steps>` (`sbom`, `evals`, `api`) in the verifier's dispatch for
each whose dimension is on with a cadence of `verify`, `nightly`, `weekly` or `release`.

#### The test run (the affected tests; the full suite only when verify is dropped)

The verifier runs the phase's tests. Choose the suite as
§ The verifier above says, and tell the verifier which one it is in the dispatch (`suite: affected` or
`suite: full`):

- **`suite: affected`** (every phase of a task that keeps `verify`, and every phase before the last
  of one that drops it): give it the affected-test command for the files the phase changed, per
  `${CLAUDE_PLUGIN_ROOT}/context/affected-test-selection.md`. When the stack has no selector, that file's
  fallback applies and the suite that runs is the full one: say `suite: full`.
- **`suite: full`** (the last phase of a task that drops `verify`): the full suite, to catch
  regressions outside the affected set and any false negatives affected-test selection missed.
  Otherwise the full suite runs at `/sparkle:verify`, which stops on a failing one.

**Take the command from `.sparkle/profile.md` § Commands § Test (and its `One test:` line)
when it records one** — that section is the project's own answer and beats inference. Only when
it is absent, discover the command from `package.json` /
`pyproject.toml` / `*.sln` / `*.csproj` / `Makefile` and the patterns below.

Supported stacks are .NET/C#, TypeScript/JavaScript (Node, Bun, Vue) and Python; rows for any other stack are kept but not supported (README.md § Honest Limits).

```bash
# Fallback patterns when profile.md records no test command:
npm run test           # Node.js
bun test               # Bun
dotnet test            # .NET: the solution or project in the current folder (xUnit, NUnit, MSTest)
pytest                 # Python
go test ./...          # Go
cargo test             # Rust
```

Sources: [`bun test`](https://bun.com/docs/test),
[`dotnet test`](https://learn.microsoft.com/en-us/dotnet/core/tools/dotnet-test) (it builds the
solution, then runs its tests).

Integration tests and their prerequisites (services up, database seeded, env vars) are
recorded in `profile.md` § Testing when the project has them; run them per what it says rather
than assuming.

**Known failures.** `.sparkle/profile.md` § Known Failures lists tests that already fail on
the target branch. The verifier reports a listed test that fails as `known_failures:`, and it
does not count against `verdict`: do not send it to the fix loop and do not let a TDD agent
touch it. Show the list at the phase gate. A failing test that is not listed is a failure, as
before, however old it looks. A `known_now_passing:` entry means the row is stale: tell the
human, and remove the row in the same commit when they agree.

**With `diff-coverage` on, the coverage command is the test command** (one run, not two;
`docs/quality-programme-design.md` § Diff coverage per phase). Before dispatching, read the dimension's mode:

```bash
Q=$(mktemp "${TMPDIR:-/tmp}/sparkle-quality.XXXXXX")
bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q" &&
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-topology-check.sh --effective "$Q" | awk -F'\t' '$1 == "diff-coverage" { print $2 }'
```

When it prints `enforce` or `advise` and `.sparkle/profile.md` § Commands §
Coverage records a command and a `Report:` path, pass those two in place of the test command,
on whichever suite this phase runs (narrowed to the affected tests the way the test command is, when
the coverage tool takes the same selection; otherwise the coverage command runs whole and the suite is
`suite: full`).
The verifier runs the command through `scripts/diff-coverage.sh --run`, whose exit code is the
test result, and returns its `coverage:` line. The script keeps that reading for this HEAD, and
the Sparkle-files update's evidence script reads it from there (`--kept`), so nothing is copied by hand. The
reading never gates the verifier and starts no fix loop; under `enforce` a reading below the
threshold reads `fail` on the evidence line, which the human sees at the phase gate. With the
dimension off, or no coverage command recorded, run the plain test command as before.

**If test regressions found:**
1. Spawn the TDD Agent with the failing tests (`Trigger: verifier regression`)
2. Agent must fix without breaking other tests
3. Dispatch the verifier again, on the suite this phase runs (§ The verifier)
5. Maximum 2 fix iterations across tests, build and lint together (`investigation-guard.sh`'s `ceiling` check), then escalate — or immediately on a same-failure recurrence (context/iron-law.md), regardless of iterations remaining

**Build ∥ Lint run CONCURRENTLY:** the build check and the lint check are
independent — only the test run precedes them. Run them in parallel as two
concurrent **bash** invocations with PID-based management (build and lint are
shell commands, not subagents). BOTH must pass; do not serialize lint behind build.
Any fix-loop re-dispatch in this step (always the TDD Agent) passes the
task's `model` and `effort`, as the tests-first step does, carries a fresh Rules block
(`scripts/agent-rules-select.sh --inject` on the files the phase has changed so far, with its
refusal handled as `tdd.md` § The Rules block says), and is a
subagent dispatch whose completion notification you wait for, then act on its structured
return — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`.

#### The fix-loop investigation gate (applies to every TDD-Agent re-dispatch in this step, and in the standards and adversarial checks)

A re-dispatched TDD Agent is debugging, so `${CLAUDE_PLUGIN_ROOT}/context/iron-law.md`
governs it and its iteration records are gated. Pass
the phase slug in the dispatch prompt (`PHASE_SLUG: <slug>`), beside the `slug: <slug>`
line every worker prompt carries, and when the agent
returns:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/investigation-guard.sh \
  [WORKTREE_PATH]/.sparkle/.test-logs/tdd-[PHASE_SLUG]-iter-*.md
```

**You run this, not the agent** — same placement, and same reason, as
`scripts/commit-guard.sh`. Exit 0 proceeds. On exit 1, **read which check failed**:

- **The field checks, fix-declared to reproduced (a missing or evasive field)** — source changed with no diagnosis behind
  it. Re-dispatch once with the guard's output in the prompt, then escalate.
- **`same-failure`** — the identical failure reproduced right after a prior
  iteration claimed to fix it. **Escalate immediately, no re-dispatch first.** The
  agent already produced a complete-looking investigation and it was wrong; a second
  attempt under the same instructions is the masking behaviour
  `context/iron-law.md`'s same-failure signal exists to stop, not a second chance.

There is no override flag either way.

When the agent returns an `Escalation Trigger:` of `hypotheses exhausted` or
`root cause outside your scope`, run the rescue in
`${CLAUDE_PLUGIN_ROOT}/context/model-map.md` § The rescue. Any other trigger goes to the human.

**A return that reports source changes but carries no `Fix Loop Logs:` line is the same
failure** — the record was never written, so treat it as exit 1 rather than as an
absence. The one legitimate no-log return is a re-dispatch that only *built something
absent* (a missing acceptance criterion, a review finding naming an unimplemented case);
that is not debugging and the Iron Law does not apply to it.

**The iteration budgets below are ceilings, not targets.** Test, build and lint fixes
share one ceiling of 2 fixes per phase, counted by `scripts/investigation-guard.sh`'s `ceiling` check from
the `tdd-<PHASE_SLUG>` logs whose `Trigger:` begins with verifier. If the agent reports an Iron
Law escalation signal — the failure will not reproduce, hypotheses are exhausted, the
cause is outside the phase's files, **or the identical failure came back after a claimed
fix** — escalate then, rather than spending the remaining attempts to reach the number.
The hand-off to the human names the assumption the failed fixes shared, as
`${CLAUDE_PLUGIN_ROOT}/context/model-map.md` § The rescue says.

#### The build check (runs beside the lint check)

Code must compile/build successfully. This catches issues that tests may not.

**Take the command from `.sparkle/profile.md` § Commands § Build
when it records one.** Only when that subsection is absent, discover it by checking:
- `package.json` scripts (look for "build", "compile", "tsc")
- a `.sln` / `.slnx` at the root, else a `.csproj` (`dotnet build` takes either)
- `pyproject.toml` / `setup.py` (look for build commands)
- `Makefile` or `taskfile` (look for build targets)
- `Dockerfile` (may contain build steps)
- CI/CD configuration files

**Common build command patterns:**

Supported stacks are .NET/C#, TypeScript/JavaScript (Node, Bun, Vue) and Python; rows for any other stack are kept but not supported (README.md § Honest Limits).

| Language/Framework | Command Example |
|-------------------|-----------------|
| TypeScript | `npm run build` or `npx tsc` |
| JavaScript (Vite/Webpack) | `npm run build` |
| Vue 3 (Vite) | `npm run build`, which runs `vite build` ([Vite CLI](https://vite.dev/guide/cli)). Vite does not type-check; that is `vue-tsc` in the lint check ([Vue docs](https://vuejs.org/guide/typescript/overview.html)) |
| Bun | `bun run build` — runs the `build` script in `package.json` ([docs](https://bun.com/docs/runtime)) |
| .NET (C#) | `dotnet build` — the solution or project in the current folder, or the one named ([docs](https://learn.microsoft.com/en-us/dotnet/core/tools/dotnet-build)) |
| Python | `python -m py_compile src/**/*.py` or `pip install -e .` |
| Go | `go build ./...` |
| Rust | `cargo build` |
| Java (Maven) | `mvn compile` |
| Java (Gradle) | `./gradlew build` |
| Docker | `docker build .` (if Dockerfile exists) |

**If build fails:**
1. Analyze build errors (syntax errors, type errors, missing dependencies)
2. Spawn TDD Agent to fix build issues
3. Re-run tests to ensure fixes don't break functionality
4. Re-run build verification
5. Maximum 2 fix iterations across tests, build and lint together (`investigation-guard.sh`'s `ceiling` check), then escalate — or immediately on a same-failure recurrence (context/iron-law.md), regardless of iterations remaining

#### The lint check (runs beside the build check)

Code must pass linting. This catches style issues, potential bugs, and maintainability problems.

**Take the command from `.sparkle/profile.md` § Commands § Lint
(and § Type Check) when it records one.** Only when those subsections are absent, discover
them by checking:
- `package.json` scripts (look for "lint", "eslint", "prettier")
- `.editorconfig` beside a `.sln` or `.csproj` (`dotnet format` reads it)
- `pyproject.toml` / `setup.cfg` (look for ruff, black, flake8, mypy)
- `Makefile` or `taskfile` (look for lint targets)
- CI/CD configuration files
- `.eslintrc`, `.prettierrc`, `ruff.toml`, etc.

**Common lint command patterns:**

Supported stacks are .NET/C#, TypeScript/JavaScript (Node, Bun, Vue) and Python; rows for any other stack are kept but not supported (README.md § Honest Limits).

| Language | Tool | Command Example |
|----------|------|-----------------|
| JavaScript/TS | ESLint | `npm run lint` or `npx eslint .` |
| JavaScript/TS | Prettier | `npm run format:check` or `npx prettier --check .` |
| TypeScript | tsc (strict) | `npx tsc --noEmit` |
| Vue 3 | vue-tsc | `npx vue-tsc --noEmit` — `tsc` with `.vue` files type-checked too ([docs](https://github.com/vuejs/language-tools/tree/master/packages/tsc)) |
| C# / .NET | dotnet format | `dotnet format --verify-no-changes` — exits non-zero when a file would change; plain `dotnet format` is the auto-fix ([docs](https://learn.microsoft.com/en-us/dotnet/core/tools/dotnet-format)) |
| Python | ruff | `ruff check .` |
| Python | ruff format | `ruff format --check` — exits 1 when a file would be reformatted ([docs](https://docs.astral.sh/ruff/formatter/)) |
| Python | flake8 | `flake8 .` |
| Python | mypy | `mypy .` |
| Python | black | `black --check .` |
| Go | golangci-lint | `golangci-lint run` |
| Go | go vet | `go vet ./...` |
| Rust | clippy | `cargo clippy -- -D warnings` |

**If lint errors found:**
1. Analyze lint errors (categorize as auto-fixable vs manual fix)
2. For auto-fixable: Run auto-fix command (e.g., `npm run lint:fix`, `ruff check --fix`, `dotnet format`)
3. For manual fixes: Spawn TDD Agent to fix lint issues
4. Re-run tests to ensure fixes don't break functionality
5. Re-run lint verification
6. Maximum 2 fix iterations across tests, build and lint together (`investigation-guard.sh`'s `ceiling` check), then escalate — or immediately on a same-failure recurrence (context/iron-law.md), regardless of iterations remaining

#### The optional checks (most projects have them off)

The verifier runs these on every dispatch, and each one's script decides whether its check
applies, so you pass the same two files every phase. The spec config: you materialize it
(config is read from the metadata branch tip, never the working tree) and pass its
path to the verifier.

```bash
CFG=$(mktemp "${TMPDIR:-/tmp}/sparkle-config.XXXXXX")
bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/sparkle-config.md > "$CFG" || { rm -f "$CFG"; exit 1; }
```

The quality file: the `$Q` of the coverage read in § The test run, passed as the verifier's quality
path. What each check's line means, and what you do with it, is on its own page. Read a page only
when its check runs, since most projects never turn these on:

| Check | What it reads | It runs when | Page |
|---|---|---|---|
| the spec check | Spec validation (Story Complete) | the verifier's `spec:` line is not `n/a` (the project set `universe_path`) | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/spec-check.md` |
| the SBOM check | The SBOM | `licence-compliance` is on, at cadence `per-phase` | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/sbom.md` |
| the API checks | API design and breaking changes | `interoperability` or `api-compatibility` is on, at cadence `per-phase` | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/api-checks.md` |
| the evals check | Evals | `output-accuracy-evals` or `grounding` is on, at cadence `per-phase` | `${CLAUDE_PLUGIN_ROOT}/context/build-steps/evals.md` |

The cadence is the column § The verifier reads for `skip:`. Only the spec check can stop a phase; the
other three are report-only and never change the verdict.

#### CI parity (report-only)

The test run, the build check and the lint check take their commands from `profile.md` and config files, and
never read `.github/workflows/`, so a phase can pass here and fail on the pull request. The
verifier runs `scripts/ci-parity.sh` over the worktree's workflows with the commands it ran,
and returns its `ci:` line and a `ci_not_run:` list: each `run:` command in the workflows that
this step did not run, with its file and line. **`ci:` is report-only.** It never changes the
verdict, never starts a fix loop, and spends none of the loop's budget. Show the `ci_not_run:`
lines to the human with the phase's evidence (`commands/build.md` § The phase gate), so a check CI runs and
this step does not can be added to `profile.md` § Commands. A failure on the pull
request itself is repaired through `${CLAUDE_PLUGIN_ROOT}/context/ci-repair.md`.

#### Latency (not run in build)

Latency is not measured in build. Its cadence is `verify`: a backend's Apdex
and a UI's Core Web Vitals are read at `/sparkle:verify`, against the app it starts, where there is a
running service to measure instead of a phase's half-built one. The verifier runs no latency step
and returns no latency line; the Sparkle-files update writes latency's evidence line `pending`, and the verify capture
fills it (`docs/quality-programme-design.md` § Latency, read from a declared command and
§ Core Web Vitals, read from the browser walk).

#### The acceptance criteria check (a task with a spec)

**For user-facing features (a task that keeps spec)**, verify that acceptance criteria from the user journey document actually pass.

**Check if user journey document exists:**
```
IF .sparkle/design/<slug>-*-user-journey.md exists for this feature (in the task-branch checkout),
   not counting a match that belongs to a longer task slug (${CLAUDE_PLUGIN_ROOT}/context/slug-rules.md § Journey and design files):
    → Load the acceptance criteria section
    → Verify each `MUST` criterion
    → Report which criteria pass/fail
```

**Verification Checklist:**

| AC Category | Verification Method | What to Check |
|-------------|---------------------|---------------|
| AC-ENTRY | Manual/E2E | Entry point exists, is visible, has correct label |
| AC-HAPPY | E2E Test | Complete journey works from entry to success |
| AC-ERROR | E2E Test | Error messages appear, recovery works |
| AC-ASYNC | E2E + Manual | Notification sent/shown, results accessible |
| AC-NAV¹ | E2E Test | State preserved/reset on navigation |

¹ `AC-NAV` only applies if the project's `canonical-taxonomy.md` Project Extension Block
declares it (none do by default) — see `taxonomy://AC_PREFIX`.

**If E2E tests exist for acceptance criteria:**

Supported stacks are .NET/C#, TypeScript/JavaScript (Node, Bun, Vue) and Python; rows for any other stack are kept but not supported (README.md § Honest Limits).

```bash
# Run E2E tests specifically
npm run test:e2e           # or
npx playwright test        # or
npx cypress run            # or
dotnet test                # .NET: Playwright for .NET runs under dotnet test (the E2E test project)
pytest tests/e2e/          # Python
```

Source: [Playwright for .NET](https://playwright.dev/dotnet/docs/running-tests) runs its tests with
`dotnet test`, under MSTest, NUnit or xUnit.

**If E2E tests don't exist but acceptance criteria do:**
```
⚠️ WARNING: Acceptance criteria defined but no E2E tests found

Missing E2E coverage for:
- AC-ENTRY-1: User can find the feature
- AC-HAPPY-1: User completes the primary journey
- [List all `MUST` criteria without tests]

The TDD Agent should have created E2E tests for these.
Spawning TDD Agent to add missing E2E tests...
```

**If acceptance criteria fail:**
```
❌ ACCEPTANCE CRITERIA FAILED

Failed criteria:
- AC-ENTRY-1: Entry point not found at expected location
- AC-HAPPY-1: Journey fails at step 3 (submit button not wired)

These must pass for the feature to work for users.
Spawning TDD Agent to fix acceptance criteria failures...
```

Proceed to the standards check only once all `MUST` acceptance criteria pass. Passing unit tests alone does not make a feature complete, so a later step would be judging a phase that is not done.

#### The verification summary

**ALL of these must pass before proceeding to the standards check:**

| Check | Status | Required |
|-------|--------|----------|
| Tests | PASS | ✅ Mandatory (`suite: affected`, or `suite: full` in the last phase of a task that drops verify) |
| Build | PASS | ✅ Mandatory |
| Lint | PASS | ✅ Mandatory |
| Spec | PASS or n/a | ✅ Mandatory when `universe_path` is set (the spec check) |
| CI parity | any | Report-only (§ CI parity) |
| SBOM | any | Report-only (the SBOM check); read when you update Sparkle's files |
| Latency | not run | Read at `/sparkle:verify` (§ Latency) |
| API lint, breaking changes | any | Report-only (the API checks); run again when you update Sparkle's files |
| Evals | any | Report-only (the evals check); read when you update Sparkle's files |
| Coverage | any | Report-only here; the Sparkle-files update's evidence line (§ The test run) |
| Acceptance Criteria | PASS | ✅ Mandatory (a task that keeps spec) |

**If any verification fails after max iterations:**
```markdown
### Current Build Step
**Step**: verifier (integration verification)
**Status**: ESCALATE
**Completed**: [timestamp]
**Output**: [Which check failed] - requires human intervention

### Integration Verification Results
- **Tests**: [PASS/FAIL] ([N] failures)
- **Build**: [PASS/FAIL] ([error summary])
- **Lint**: [PASS/FAIL] ([N] errors)
- **Spec**: [PASS/FAIL/ERROR/n/a] ([the spec-gate.sh `spec:` line])
```

Log error to user and STOP build:
```
The verifier still fails after [N] fix attempts: [Failed Check]: [Error details]. [INTEGRATION VERIFICATION FAILED]
Remaining errors: [list]
Fix: fix the remaining errors above (or tell me which one to try), then run /sparkle:build <slug> again.
```
