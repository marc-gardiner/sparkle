### Step 7: Integration Verification (Tests + Build + Lint + Spec)

The integration loop (run → check → on a failure, fix → run again; ceiling 2,
escalates to a human). It bundles all three checks below into one loop rather than
three, mirroring how `/sparkle:verify` already bundles the same three checks —
matches build ∥ lint actually running concurrently, not sequentially.

It starts with one run of the affected tests (Step 7.0), then the verifier runs the tests, build and lint. **All three must pass** — and, for a project that set `universe_path` in `sparkle-config.md`, so must the spec check (Step 7.4).

**Which suite runs.** Every phase runs the **affected tests**, per
`${CLAUDE_PLUGIN_ROOT}/context/affected-test-selection.md`. The **full suite** runs once per task, at
`/sparkle:verify` (before its browser run or entry-point run), so build does not pay for it in every
phase. The one exception is a task that drops `verify`: nothing later would run it, so Step 7 runs the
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
Step 7 runs a check only when that cadence is `per-phase` (or `per-pr` or `per-push`: nothing stores
those readings anywhere else yet, so they are read here, as per-phase ones are): the tests, build, lint,
spec check, CI parity report, coverage, the API lint and breaking-change checks (Step 7.4d), the SBOM
(Step 7.4b) and the evals (Step 7.4e). One whose cadence is `verify` (latency, Step 7.4c) is not run here,
and one that runs nightly, weekly or at release is not either. Its evidence line, written by
`scripts/quality-evidence.sh` at Step 10, says where it does run (`pending`, or `skipped — runs <cadence>, not
per phase`). Where a script decides whether a check applies, as `scripts/api-spec-lint.sh` or
`scripts/eval-run.sh` does for its own dimension, that script still decides; nothing here re-derives it.
Read the cadence column for `licence-compliance`, `output-accuracy-evals`, `grounding`, `interoperability`
and `api-compatibility`, and put `skip: <steps>` (`sbom`, `evals`, `api`) in the verifier's dispatch for
each whose dimension is on with a cadence of `verify`, `nightly`, `weekly` or `release`.

#### Step 7.0: Affected tests (one run, yours, no agent)

Straight after Step 3, run the tests the TDD agent's change can affect, once, per
`${CLAUDE_PLUGIN_ROOT}/context/affected-test-selection.md`. The changed files are the
source and test files the TDD agent reported. You run this yourself: it is one command, so
no agent is dispatched for it. Tee the full output per
`${CLAUDE_PLUGIN_ROOT}/context/tool-usage-conventions.md`. This is the shape for a task that drops spec
too (`${CLAUDE_PLUGIN_ROOT}/context/build-steps/spec-dropped.md` § Order and dispatch).

- **Green** — go on to Step 7.1.
- **Red** — this is the Step 7 fix loop, not a loop of its own. Re-dispatch the TDD Agent
  with the failing output and `Trigger: Step 7 affected tests`, and tell it to fix the
  code, not the tests, unless its root cause is in a test. Its records go through
  the fix-loop investigation gate below, and its fixes count against Step 7's one
  ceiling of 2, shared with test, build and lint fixes (I9). On its return, run the guard,
  then run the affected tests again, then go on to Step 7.1.

Say which suite ran (`suite: affected`, or `suite: full`) in the phase summary you show the
human at the phase gate (`commands/build.md` Step 12).

#### Step 7.1: Run Tests (the affected tests; the full suite only when verify is dropped)

The verifier runs the phase's tests once more, as the authoritative run. Choose the suite as
§ Step 7 above says, and tell the verifier which one it is in the dispatch (`suite: affected` or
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
`docs/quality-programme-design.md` § 36). Before dispatching, read the dimension's mode:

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
Step 10's evidence script reads it from there (`--kept`), so nothing is copied by hand. The
reading never gates Step 7 and starts no fix loop; under `enforce` a reading below the
threshold reads `fail` on the evidence line, which the human sees at the phase gate. With the
dimension off, or no coverage command recorded, run the plain test command as before.

**If test regressions found:**
1. Spawn the TDD Agent with the failing tests (`Trigger: Step 7 regression`)
2. Agent must fix without breaking other tests
3. Re-run the affected tests, then the suite this phase runs (§ Step 7)
5. Maximum 2 fix iterations across tests, build and lint together (I9), then escalate — or immediately on a same-failure recurrence (context/iron-law.md), regardless of iterations remaining

**Build ∥ Lint run CONCURRENTLY (P1-2):** Steps 7.2 (Build) and 7.3 (Lint) are
independent — only the test gate (7.1) precedes them. Run them in parallel as two
concurrent **bash** invocations with PID-based management (build and lint are
shell commands, not subagents). BOTH must pass; do not serialize lint behind build.
Any fix-loop re-dispatch in this step (always the TDD Agent) passes the
task's `model` and `effort`, as Step 3 does, carries a fresh Rules block
(`scripts/agent-rules-select.sh --inject` on the files the phase has changed so far, with its
refusal handled as `step3-tdd.md` § The Rules block says), and is a
subagent dispatch whose completion notification you wait for, then act on its structured
return — see `${CLAUDE_PLUGIN_ROOT}/context/subagent-dispatch.md`.

#### The fix-loop investigation gate (applies to every TDD-Agent re-dispatch in this step, and in Steps 8a/8b)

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

- **I1–I7 (a missing or evasive field)** — source changed with no diagnosis behind
  it. Re-dispatch once with the guard's output in the prompt, then escalate.
- **I8 (same-failure)** — the identical failure reproduced right after a prior
  iteration claimed to fix it. **Escalate immediately, no re-dispatch first.** The
  agent already produced a complete-looking investigation and it was wrong; a second
  attempt under the same instructions is the masking behaviour
  `context/iron-law.md`'s I8 signal exists to stop, not a second chance.

There is no override flag either way.

When the agent returns an `Escalation Trigger:` of `hypotheses exhausted` or
`root cause outside your scope`, run the rescue in
`${CLAUDE_PLUGIN_ROOT}/context/model-map.md` § The rescue. Any other trigger goes to the human.

**A return that reports source changes but carries no `Fix Loop Logs:` line is the same
failure** — the record was never written, so treat it as exit 1 rather than as an
absence. The one legitimate no-log return is a re-dispatch that only *built something
absent* (a missing acceptance criterion, a review finding naming an unimplemented case);
that is not debugging and the Iron Law does not apply to it.

**The iteration budgets below are ceilings, not targets.** Affected-test, test, build and lint fixes
share one ceiling of 2 fixes per phase, counted by `scripts/investigation-guard.sh` I9 from
the `tdd-<PHASE_SLUG>` logs whose `Trigger:` names Step 7. If the agent reports an Iron
Law escalation signal — the failure will not reproduce, hypotheses are exhausted, the
cause is outside the phase's files, **or the identical failure came back after a claimed
fix** — escalate then, rather than spending the remaining attempts to reach the number.
The hand-off to the human names the assumption the failed fixes shared, as
`${CLAUDE_PLUGIN_ROOT}/context/model-map.md` § The rescue says.

#### Step 7.2: Run Build Verification (parallel with 7.3 Lint)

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
| Vue 3 (Vite) | `npm run build`, which runs `vite build` ([Vite CLI](https://vite.dev/guide/cli)). Vite does not type-check; that is `vue-tsc` in Step 7.3 ([Vue docs](https://vuejs.org/guide/typescript/overview.html)) |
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
5. Maximum 2 fix iterations across tests, build and lint together (I9), then escalate — or immediately on a same-failure recurrence (context/iron-law.md), regardless of iterations remaining

#### Step 7.3: Run Linting (parallel with 7.2 Build)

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
6. Maximum 2 fix iterations across tests, build and lint together (I9), then escalate — or immediately on a same-failure recurrence (context/iron-law.md), regardless of iterations remaining

#### Step 7.4: Spec Validation (opt-in — projects with a Story Complete universe)

A project that set `universe_path` in `.sparkle/sparkle-config.md`
keeps its specification as a Story Complete universe, and this step runs Story Complete's
validator over it. **The verifier runs it; you decide.**

```bash
CFG=$(mktemp "${TMPDIR:-/tmp}/sparkle-config.XXXXXX")
bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <metadata_branch> .sparkle/sparkle-config.md > "$CFG" || { rm -f "$CFG"; exit 1; }
bash ${CLAUDE_PLUGIN_ROOT}/scripts/spec-gate.sh --config "$CFG" [WORKTREE_PATH]
```

You materialize the config (invariant 6 — config is read from the
metadata branch tip, never the working tree) and passes the file path to the verifier.
`scripts/spec-gate.sh` owns every decision about the result — whether the key is set,
whether `nsm-validate` is installed, whether the universe holds any nodes, and what
each `nsm-validate` exit code means — so nothing here re-derives it. Its last line is
the `spec:` line; its exit code is the result:

| `spec:` | Exit | Meaning | Gate |
|---|---|---|---|
| `n/a` | 0 | No `universe_path` — the project has not opted in | Proceed, exactly as before this step existed |
| `PASS` | 0 | `nsm-validate` exit 0. `PASS with warnings` when its `Overall` was `WARN` | Proceed |
| `FAIL` | 1 | `nsm-validate` exit 1 — **the spec has a problem** | ESCALATE: fix the universe |
| `ERROR` | 2 | **Run wrong, or nothing to validate** — not installed, universe missing or holding no nodes, `nsm-validate` exit 2, or a crash | ESCALATE: fix the setup |

**No fix loop, either way.** A spec FAIL is not something the phase's code caused and
not something a TDD agent may edit its way past: the universe is the human's statement of
what must be true, and an agent rewriting it until the validator goes green is the exact
failure this gate exists to stop. An ERROR is a setup problem the TDD agent cannot fix.
Both escalate at once, with the gate's output, and neither spends the loop's budget.

**Why FAIL and ERROR stay separate.** They send the human to different places. FAIL
means read `nsm-validate`'s `[BLOCK]` lines and correct the spec; ERROR means install the
validator, fix `universe_path`, or author the missing nodes. The script prints which,
and the install command when that is the cause.

**What a PASS does not mean.** `nsm-validate` checks that the universe is present and
internally valid — schema, references, graph, universe assertions. It does **not** check
that this phase's tests exercise the universe's scenes; that is Test Continuity, which Sparkle does not check yet. Known validator gaps are listed in the trust package's `### Not covered`
(`${CLAUDE_PLUGIN_ROOT}/context/close/trust-package.md`).

#### Step 7.4a: CI parity (report-only)

Steps 7.1-7.3 take their commands from `profile.md` and config files, and
never read `.github/workflows/`, so a phase can pass here and fail on the pull request. The
verifier runs `scripts/ci-parity.sh` over the worktree's workflows with the commands it ran,
and returns its `ci:` line and a `ci_not_run:` list: each `run:` command in the workflows that
this step did not run, with its file and line. **`ci:` is report-only.** It never changes the
verdict, never starts a fix loop, and spends none of the loop's budget. Show the `ci_not_run:`
lines to the human with the phase's evidence (`commands/build.md` Step 12), so a check CI runs and
this step does not can be added to `profile.md` § Commands. A failure on the pull
request itself is repaired through `${CLAUDE_PLUGIN_ROOT}/context/ci-repair.md`.

#### Step 7.4b: The SBOM (licence-compliance only, report-only)

A project that turns licence-compliance on (enforce or advise in `quality.md`), with its cadence
`per-phase` (Step 7 runs only a check whose effective cadence is `per-phase`), has its
dependencies' licences read against its allow-list at Step 10, from the CycloneDX SBOMs this step
builds, one per folder that holds an ecosystem's manifest (`docs/quality-programme-design.md` §§ 31 and 42). Materialize the topology beside the config —
`Q=$(mktemp "${TMPDIR:-/tmp}/sparkle-quality.XXXXXX"); bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q"` —
and pass that path to the verifier (the one `mktemp` printed). It runs
`scripts/licence-scan.sh --needs-sbom`, which says whether SBOMs are needed (the dimension is on
and the phase changed a manifest or lockfile) and lists each one and where it goes: one per
folder of each ecosystem (`node.cdx.json` for the repo root, `node/e2e.cdx.json` for `e2e/`), one
per project for .NET, every one rebuilt and not only the one that changed;
only then does it build them, with the tools `${CLAUDE_PLUGIN_ROOT}/context/licence-sbom-tools.md`'s
table names. It returns an `sbom:` line. **It is report-only**: it never changes the verdict
and starts no fix loop. When it reads `not generated — <why>`, Step 10's evidence line reads `not covered`, never a pass, naming
each ecosystem and folder not read; show the human the why at Step 12.

#### Step 7.4c: Latency (not run in build)

Latency is not measured in build. Its cadence is `verify`: a backend's Apdex
and a UI's Core Web Vitals are read at `/sparkle:verify`, against the app it starts, where there is a
running service to measure instead of a phase's half-built one. The verifier runs no latency step
and returns no latency line; Step 10 writes latency's evidence line `pending`, and the verify capture
fills it (`docs/quality-programme-design.md` §§ 35 and 69).

#### Step 7.4d: API design and breaking changes (report-only)

A project that turns `interoperability` or `api-compatibility` on has its OpenAPI documents
checked here. The verifier gets
the same materialized `quality.md` and task file as Step 7.4b, and after build and lint runs:

- `scripts/api-spec-lint.sh`: Spectral lints every OpenAPI document in the repository against
  the project's own `.spectral.yaml` (which `/sparkle:ignite` writes from
  `templates/spectral-template.yaml`). Its `api-lint:` line counts the errors.
- `scripts/api-breaking.sh`: oasdiff compares each OpenAPI document the phase changed with
  HEAD's. Its `api-break:` line counts the ERR-level breaking changes.

Each script decides everything itself: whether its dimension is on, whether the phase is API
work (`scripts/api-surface.sh`), which files are OpenAPI documents (by their root `openapi` or
`swagger` field, not their name), and the run. A missing tool, document or ruleset reads
`not covered — <why>`, never a pass. **Both are report-only**: neither changes the verdict nor
starts a fix loop. Step 10's evidence lines run the same scripts again
(`scripts/quality-evidence.sh`), so the reading is the script's, not a copy. Show the human
both lines at Step 12; a Spectral error or a breaking change in an enforced dimension reads
`fail` there.

#### Step 7.4e: Evals (report-only)

A project that turns `output-accuracy-evals` or `grounding` on (enforce or advise in
`quality.md`) has its eval suite read here (`docs/quality-programme-design.md` §§ 62 and 64).
The verifier gets the same materialized `quality.md` and task file as Step 7.4b, and after build
and lint runs `scripts/eval-run.sh --tag phase`, which decides everything: whether either dimension is on,
whether the phase is LLM work (`scripts/llm-surface.sh`), the command (`profile.md` §
Commands § Evals), and the run itself, from the checkout root with stdin closed and
a 600-second timeout. The command prints one `pass|fail <case-id> [<tag>...] [<key>=<value>...]`
line per case. `--tag phase` counts only the cases tagged `phase`: those are the cases a phase runs, and
the untagged ones run nightly (the nightly job runs the full set, with no `--tag`). A project with no
case tagged `phase` has every case counted, and the `evals:` line says so. The script keeps the lines
and the tag, for HEAD, in `<git common dir>/sparkle-reports/<slug>/evals.txt`, and the verifier returns
its `evals:` line: the share of counted cases that passed, and of those tagged `grounding` within them. **It is report-only**: it
never changes the verdict and starts no fix loop. Step 10's evidence lines recompute each ratio
from that record (`scripts/quality-evidence.sh`); a malformed line, no lines, no command, the
timeout, or a non-zero exit with no lines is `not covered — <why>` there, never a pass. The run
calls the project's model, so it needs the project's API key where Step 7 runs. Show the human
the line at Step 12.

#### Step 7.5: Acceptance Criteria Verification (Tasks With a Spec)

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

Proceed to the Step 8a standards check only once all `MUST` acceptance criteria pass. Passing unit tests alone does not make a feature complete, so a later step would be judging a phase that is not done.

#### Step 7.6: Verification Summary

**ALL of these must pass before proceeding to the Step 8a standards check:**

| Check | Status | Required |
|-------|--------|----------|
| Tests | PASS | ✅ Mandatory (`suite: affected`, or `suite: full` in the last phase of a task that drops verify) |
| Build | PASS | ✅ Mandatory |
| Lint | PASS | ✅ Mandatory |
| Spec | PASS or n/a | ✅ Mandatory when `universe_path` is set (Step 7.4) |
| CI parity | any | Report-only (Step 7.4a) |
| SBOM | any | Report-only (Step 7.4b); read at Step 10 |
| Latency | not run | Read at `/sparkle:verify` (Step 7.4c) |
| API lint, breaking changes | any | Report-only (Step 7.4d); run again at Step 10 |
| Evals | any | Report-only (Step 7.4e); read at Step 10 |
| Coverage | any | Report-only here; Step 10's evidence line (Step 7.1) |
| Acceptance Criteria | PASS | ✅ Mandatory (a task that keeps spec) |

**If any verification fails after max iterations:**
```markdown
### Current Build Step
**Step**: Step 7 - Integration Verification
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
❌ INTEGRATION VERIFICATION FAILED

[Failed Check]: [Error details]
- Iterations attempted: [N]
- Remaining errors: [list]

Human intervention required before proceeding.
```
