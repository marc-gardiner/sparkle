# Changelog

All notable changes to Sparkle will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [24.8.0] - 2026-11-18

Whole-repo sweeps. Sparkle can now hunt a whole repo for bugs and review its docs, two jobs that
until now lived outside the plugin. `/sparkle:bug-hunt` proves each bug with a failing test, and a
script refuses the hunt's record unless every "verified" bug has a recorded failing run with the
gate on and a passing run with it off. `/sparkle:docs-review` measures the docs, checks their
claims against the code, and fixes them one decision at a time. Both run in a repo with no
`.sparkle/`, and a person starts each one: `/sparkle:go` never does. Scout now also reads the
structure readings close keeps, so a file that keeps showing up strained is seen before a task is
split, not after. There is no `/sparkle:futures`: what it would print, Sparkle already records.
No tracked `.sparkle/` file changes format; `.sparkle/bug-hunt/` is a new folder.

### Added

- **`/sparkle:bug-hunt`**: one Opus `bug-hunt-agent` per measured area writes gated failing
  tests; the session merges them onto `sparkle/bug-hunt-<date>`, runs them gate on and gate off,
  and hands one remediation document to `/sparkle:build`. Flow, defect classes, repro gating,
  tooling and the document template are in `context/bug-hunt/`. The hunt never fixes.
- **`scripts/bug-hunt-guard.sh`** checks the hunt's record: `verified-proof`, `code-read-apart`,
  `not-swept` (worked out, not typed), `counts` (no INFO), `decision-measured`, `tests-only` (the
  hunt branch changes only tests and the document). No override flag; a missing record is exit 2.
- **`/sparkle:docs-review`**: `scripts/docs-review-scan.sh` measures every doc (sizes, files
  loaded every session, shared 14-word runs, status marks, stated counts, snapshots, broken
  references); a read-only Sonnet `docs-review-agent` checks claims against the file that decides
  each one; the session applies one decision per commit on `sparkle/docs-review-<date>`. It carries
  in the mismatches close saved in `doc-drift.md` and marks fixed ones
  `dismissed: fixed by /sparkle:docs-review <date>`. `--coverage <report>` works out the
  not-checked list.
- **Scout's structure report**: `scripts/scout-structure.sh` hands Scout's agent the files the
  futures ledger and proposed roadmap items mark as strained; the agent cuts a make-room task ahead
  of each one a task changes, or says in one line why not. Approval shows a STRUCTURE block. It is a
  reading, never a gate, and a project with no ledger sees no change.
- `context/sweep-findings.md`, the finding rules both commands share; two PR labels; the two
  agents' registry rows; a Blocker line for sweeps in the taxonomy ("fix before the next release").
- `scripts/mutation-sweep.sh --module <dir>` mutates a named module and needs no
  `.sparkle/mutation.md`; `scripts/doc-accuracy.sh --all` checks every doc whole, with no base.
- `docs/whole-repo-sweeps-design.md`, the dated design record with Marc's four rulings.

### Changed

- `hooks/test-run-record.sh` records test runs on `sparkle/bug-hunt-<date>` branches under the
  slug `bug-hunt-<date>`, so the hunt's proof is a record, not the session's word.
  `hooks/session-notice.sh` recommends Sonnet for both new commands.
- `context/preflight.md` exempts both commands from discovery, the version check, slug
  resolution, the branch sync and the phase gate, as `ignite` and `doctor` are.
- `docs/not-doing.md` records why there is no futures command, agent, scanner port, waste
  detector or health score. `ROADMAP.md` moves Phase 78 to finished; Ready when, item 3, now reads
  "no Blocker"; six ideas wait on evidence in § Ideas not scheduled.

## [24.7.0] - 2026-11-17

Names, not numbers. Everything a reader met as a bare number or letter-number code now goes by
its name: "Step 7.4" is "the verifier's spec check", "§ 46" is "§ Scheduled readings get a home",
`C6` is `workers-dispatched`. Nothing runs differently: no step or check was added, dropped,
merged or reordered, and every ceiling and refusal is the same. A named reference can be checked
and a numbered one could not, so the two lints now hold the names in place.

**Upgrading mid-task.** A task in the middle of a fix loop when you upgrade has fix logs (in the
gitignored `.sparkle/.test-logs/`) whose `Trigger:` line starts with `Step 7` or `Step 8`.
investigation-guard now refuses those as an unknown trigger. Finish the loop before upgrading, or
re-run the phase. No tracked `.sparkle/` file changes format.

### Added

- **`history-ref-guard.sh` refuses numbered labels in prompt files**: a capitalised `Step` plus a
  digit, `§` plus a digit, and a numbered `Phase` in c4 and research files. Journey templates keep
  their own numbered steps, and a task's own build phases stay.
- **`reference-guard.sh` checks every `§ Heading` citation** in commands, agents, context,
  templates, `README.md` and `CLAUDE.md`, not only ignite's. Widening it found five citations that
  pointed at nothing; they are fixed.

### Changed

- **Steps are named, and their files lose their numbers.** Build's step files drop the `stepN-`
  prefix (`step3-tdd.md` → `tdd.md`, `step8a-standards-check.md` → `standards-check.md`,
  `step10-memory.md` → `update-sparkle-files.md`), and c4's become `container.md` and
  `context-level.md`. `build.md`, `spec.md` and `c4.md` open with the ordered list of their steps.
  Every heading in spec, research, c4, verify, close, ignite, roadmap, go and doctor is the step's
  name.
- **Checks print their names.** commit-guard prints `tests-proven:` where it printed
  `C10 tests-proven:`, and so do investigation-guard, adversarial-guard, standards-report-check,
  Scout's graph gate, the quality scripts, pr-body-guard, profile-check, taxonomy-lint and the
  repo lints. Checks that had no name got one (Scout's G13 is `quality-reason`, QT10 is
  `apdex-target`, agent-registry-guard's A4 is `dispatch-letters`). Doctor's report lists
  `jq-installed` and the rest, not C1 to C20; c4's stoplist prints `ui-shell` and the rest, not
  P1 to P10; the benchmark smoke run's end-state checks are named, not E0 to E7.
- **Machine-read text changed with its readers**: the fix log's `Trigger:` line starts with
  `verifier`, `review finding` or `CI repair` (ceilings still 2, 2 and 3); ci-parity's last line
  ends "not run by the verifier"; sparkle-findings reads the new guard and trigger text; the
  standards and Scout stop tags read `[REPORT DISAGREES]` and `[QUALITY CHECK FAILS]`.
- **Sections are cited by their words.** The design record, `context/pr-conventions.md` and the
  other numbered documents lost their section numbers, and every `§ 46` is now
  `§ <the heading's words>`. The guiding principles' lenses are named (§ Context Economy, …).
  Research's stages and gates are named, and its write-up heading is
  `## Overrides at the write-up gate`.
- **Tests are named after what they test.** 39 mutant tables named after the batch or bug hunt
  that wrote them were renamed, or had their rows moved to the table of the script they break
  (none dropped). Eight test files were renamed, and mutant row ids lost their old check ids. The
  `<REVERT>` rows that need a `--base` live in `reverted-fixes.tsv` and
  `orchestrate-shape-removed.tsv`.

### Removed

- Sparkle's own old spec ids (`AC-RISK-1`, `AC-ASYNC-3`, `invariant 5`) from the prompts: each
  rule is said in plain words. A project's own `AC-<AREA>-<n>` ids are unchanged.
- Version notes in comments that no longer explain anything.

## [24.6.0] - 2026-11-16

What one real run showed. Sparkle 24.4.0 ran on Chronium, a .NET booking API, on 2026-11-15, to
fix eight bugs from a remediation document that already held a failing repro test for each. The
owner stopped the process after task 1 of 6: too much process. This release removes and shortens.
It adds no command, agent or mode, and no quality step is dropped. No `.sparkle/` file changes
format, and every graph written before still passes the gate.

### Added

- **A second reason to drop `spec`: a failing test defines done.** A task with no open design
  question skips the task spec when it names, in the new optional `repro:` field, an existing test
  that fails today and will pass when the task is done. It keeps all four quality steps: on
  Chronium the task specs found a no-op half of a fix that no repro would have caught.
- **Scout's gate G19** refuses that reason when `repro:` names no test, or when the task drops
  `tests-first`, whose failing-then-passing run is what `commit-guard.sh` C10 checks. A test
  proves C10 takes an existing repro's failing run as the red run, with its twin refused.
- **The TDD agent is handed the `repro:` tests** on a task that drops spec, and runs them first as
  its failing run.
- **A large-file mark.** `scout-measure.sh` flags a file that is more than half a multi-file task's
  measured tokens, and Scout's approval table shows it, so you can lower the model there. On
  Chronium a one-paragraph edit to a 300k-token OpenAPI file put a small task on Opus at high
  effort.

### Changed

- **The TDD agent's own file says to run each test command on its own**, output sent to a log file,
  never piped. On Chronium every run was piped into `tail` or `grep`, so none was recorded, and
  C10 would have refused the commit after about 50 minutes of checks. The rule used to sit only in
  the session's step file.
- **Step 7's opt-in checks load only when they run.** The Story Complete spec check, SBOM, API
  checks and evals each moved to their own page; the Step 7 page went from 29,317 to 22,660
  bytes.
- **Argument hints show the usual call**: the main argument and at most two flags (`/sparkle:c4`
  went from ten to two). Each command lists every flag on one `Flags:` line, which the
  preflight's unknown-flag check reads and prints. An unlisted flag still stops the command.
- **The spec writer sorts its decisions.** Only what needs the owner (a contract, scope, money, or a
  ruling between fixes the tests accept equally) reaches you; its other choices stay in the task
  file for review. On Chronium five task specs raised about 20 questions.
- **Every "in a fresh session" line gives its reason**: earlier steps' context adds cost. After a
  feature spec, the next-step line says what the task's spec run adds, so it no longer reads as
  the same step again.
- **A project's own rule on how to ask** (one question per turn, say) wins over spec's rounds.
- Open rulings in a request go in one design-question task ahead of the fixes. A bug fix is
  `type: fix`, with no other field. Scout says where the shape of `versions/next.md` is.

### Fixed

- The Scout agent finds `context/model-map.md` in the plugin, not in the project.
- The "fall back to the sparkle/admin tip" lines name the command to run on
  `origin/sparkle/admin`, so a session no longer writes its own `git show`, which Git Bash mangles.

### Removed

- **Step 7.0**, the session's own run of the affected tests before the verifier. The same tests ran
  three times in a phase; the verifier's run is now the one run after the TDD agent. The fix loop
  and its ceiling of 2 are unchanged.

## [24.5.0] - 2026-11-15

What one Hello World smoke run cost, and what it wasted. The run cost $23.43 at API rates and
needed a compaction, on the smallest target there is. The session no longer types the lens text
into each standards dispatch (a hook fills it in), the observability and operability lenses load
only for service code, verify runs each case once, and the smoke harness now measures what a user
would run: a fresh session per command, each on the model Sparkle recommends. No `.sparkle/` file
changes format.

### Added

- **`hooks/dispatch-fill.sh`**, a `PreToolUse` hook on the Agent tool. The session writes one line,
  `=== FILL LENSES ...` or `=== FILL RULES ...`, and the hook puts the output of
  `quality-lenses.sh --inject` or `agent-rules-select.sh --inject` in its place, so the session no
  longer types about 40 KB per standards dispatch (16,071 output tokens down to 187 in a measured
  run on a probe project). It passes the arguments with no shell and denies a placeholder it
  cannot fill. A crash lets the call through unfilled, and C7 refuses the commit. C7, C9,
  `dispatch-record.sh` and `quality-evidence.sh` are unchanged; a hand paste still works and is
  still re-hashed. In auto mode the hook approves the filled call, so auto mode's classifier does
  not review that Agent call (deny and ask rules still apply).
- **A `service` surface** (a request handler, a background job or a call to another service), read
  by `scripts/quality-lenses.sh` from the changed files.
- **The smoke harness records the model** on every `phase_start` and `phase_end`. A passing
  `scripts/hello-world-check.sh` run copies its harness log beside the run folder and prints the
  `benchmark/metrics.py` command that prices it.
- **`metrics.py` prices Fable 5.2** and warns, naming the model, when a run used one with no rate
  row. It used to price it as Sonnet 5.5 in silence.

### Changed

- **Observability and operability load only for service code.** A CLI-only change, such as the
  Hello World files, skips both with a reason line (10 lenses and 40,813 characters down to 8 and
  36,824). An unclear surface skips them, as for any non-security dimension. Security lenses do
  not change.
- **The smoke harness starts a fresh session for every command** (an answer to a stop resumes its
  own command's session) and pins each command's model: Opus for `spec`, the task's `model` from
  Scout's graph for `build`, `verify` and `close`, a `model` in the config over all of them. A run
  no longer inherits the person's default model.
- **Verify runs each case once**, with stdout, stderr and the exit code written apart, instead of
  twice.
- **Build steps 3 and 11 and the affected-test note** say what the test-run hook records, so a
  session has no reason to read Sparkle's hook source.
- Step 8a and the spec-dropped page tell the session to write the placeholder line. The standards
  agent stops on a placeholder that was never filled.

### Fixed

- **`.claude-logs/`**, where the verifier agent saves each command's output, is now gitignored:
  ignite adds it, `/sparkle:doctor` C2 checks it, the Hello World fixture ignores it, and build
  step 11 says it needs no action. A project set up earlier gets the line from doctor.
- The smoke harness reads the task's model with the full path to `bash`. On Windows a bare `bash`
  from Python is WSL's launcher, which has no distro, so the lookup returned nothing.

## [24.4.0] - 2026-11-15

What the Chronium ignite run found. Ignite and c4 stop pinning Sonnet, which held only until the
first agent reported back: on Chronium 73% of the cost ran on Opus after that. They now recommend
Sonnet and say so in one line when the session is on another model. The profile check fails a
copied credential and a command that cannot run as written, where before the commit guard was the
first to notice. Ignite's CI question now lists, from a script, each command the workflow runs
and each quality dimension that can fail a pull request. No `.sparkle/` file changes format.

### Added

- **`scripts/quality-ci.sh --summary`** writes nothing and prints one line per check the CI
  files would run: each command of the per-pr job and what fails it, the API steps, every
  dimension the `sparkle-verdict` job gates with the registry's `asks:` question, the advised ones
  it only shows, what no file covers, and what each nightly or weekly file reads.
  `context/ignite/quality-topology.md` § 4e shows it before the CI question, so the question
  names what it would check.
- **profile-check P10 secrets.** A profile line that matches a pattern the secrets guard blocks a
  commit for fails the check when ignite writes the profile. The patterns moved to
  `hooks/lib/secret-patterns.sh`, which the guard and the check both read.

### Changed

- **No command pins a model.** `commands/ignite.md` and `commands/c4.md` drop `model: sonnet` and
  keep `effort: medium`. A command's model holds for the turn it starts, a background agent
  reporting back starts the next one, and no setting a command can carry keeps its agents inside
  the turn (`context/subagent-dispatch.md` § A command's model). `hooks/session-notice.sh`
  recommends Sonnet for both, and both print the same line themselves, because a fresh session's
  first prompt has no model the hook can read. `scripts/model-tier-lint.sh` L6 now fails any
  command with a `model:` field, and ignite or c4 without `effort:`.
- **profile-check P8** also fails a `<placeholder>` in a `## Commands` block, except Test's file
  list, which build fills in. A redirection (`<in.txt >out.txt`) is not a placeholder.
- **The brownfield explorer** writes each command as it runs, names where a credential lives
  instead of copying it, even from a comment, and states a claim about a file only for the files
  in its block's SOURCES, never for files it did not read.

## [24.3.0] - 2026-11-15

What Sparkle shows you gets shorter and plainer: each fact once, one way to say "done" and
"next", and a fix line on every stop. The build gate and the PR's trust package stop repeating
the same evidence, `/sparkle:go` takes a request and shows which PRs to merge first, and a new
plugin major no longer stops a project whose `.sparkle/` files did not change format. Two checks
are new: the PR's "Where it deviated" must carry the task file's own facts, and every fenced stop
must end with a `Fix:` line. No `.sparkle/` file changes format.

### Added

- **`/sparkle:go "<request>"`** sends the request to Scout unread, as `/sparkle:build
  "<request>"` does; `go` still never picks a command from what the words mean. A single word
  that is not `status` stops with the usage line, so a typo does not start a Scout run.
- **Merge next.** `scripts/scout-ready.sh` prints `merge <slug> unblocks <slugs>` for each closed
  task other tasks wait on, most waiting tasks first. `/sparkle:go status` shows them as "Merge
  next", with the learning and admin PRs, above "Pending review", and close's report leads with
  the same lines.
- **"Where it deviated" comes from the task file.** `phase-approval-check.sh --deviations
  <task-file>` prints phases planned, phases built, and each changes-requested gate answer with its
  note. Close pastes those lines at the top of the section, and `pr-body-guard.sh --task
  <task-file>` (B7) fails a body that does not carry them word for word, or carries a different
  phase count or gate answer. Close passes `--task` on every task PR.
- **The verifier quotes the test runner.** `build-verifier-agent` returns the runner's own last
  summary line (`runner_summary`) beside its counts; the Trust Ledger keeps it and the trust package
  quotes it.
- **Two prompt lints** in `tests/context/prompt-hygiene.test.sh`: a footer other than `Next
  likely:` fails, and a fenced stop line (a sentence ending in its `[id]`) with no `Fix:` line after
  it fails. Stops written as prose are not matched: only the fenced form has one shape a check can
  read without guessing.

### Changed

- **The version check stops on a format floor, not on the plugin's major.** A project stops only
  when its Sparkle major is below 22, the last major that changed `.sparkle/` files. The floor
  covers files, not branch names, so 24.0.0's rename still needed its hand step. A release that
  changes `.sparkle/` files raises the floor to its own major.
- **The build phase gate shows each piece of evidence once:** the committed Trust Ledger block,
  "Left for you to judge:" with only the items that exist, the pushed commit, and "The checks above
  passed. What is left is whether the decisions match what you meant." A one-pass task ends the same
  way. Step 11's summaries carry only the branch, commit, push and phases-done facts.
- **The PR states its evidence once.** The trust package drops the hand-written Tests and
  Standards bullets and folds mutation and adversarial tests into one line citing the ledger;
  `Verification` on a Sparkle PR is "See Trust package below" plus anything checked by hand.
- **The Quality lines fold what did not apply** into one line that still names each dimension. A
  skip caused by a dropped step, a scheduled one, and test-effectiveness's skip keep their own lines.
- **Close's report leads with what you do next:** Merge next, then findings, then `Next likely:`.
  The futures-ledger counts and the worktree line move into the close-out file's `## Close`
  section.
- **Every stop says what happened, then one fix.** Stops in `commands/` and `context/` read in two
  parts: what happened in plain words with the internal id in brackets, then one `Fix:` line. When a
  command stops for a missing or old version stamp and a `sparkle/ignite` PR is open, the fix line
  says to merge it first, with its link.
- **One footer and one banner.** Every footer is `Next likely:`, and every completion banner reads
  `<slug> · <step> done` (the repo name for `c4` and `ignite`). `DECISION_NEEDED`, `HALT` and
  `ESCALATION`, which the benchmark reads, are unchanged.
- A command `/sparkle:go` starts counts as the same invocation, so the context line prints once.
- The user guide's typical path starts with `/sparkle:go`, and its samples show the new banners,
  footers and close report.

### Removed

- `context/build-steps/completion-checklists.md`, which repeated the gate's results a third time,
  and `BUILD_COMPLETE` from the benchmark harness's status markers: nothing printed it any more.
- The project-wide Sparkle profile from the task PR's trust package (`/sparkle:go status` shows
  it), which saves close about 6 s plus 0.75 s per task file.
- Close's "Waiting on this merge" line, replaced by Merge next.

## [24.2.0] - 2026-11-14

Fixes from the first real run (Phase 15: one task on Story Complete, from ignite to close, on
24.0.0). Claude Code now starts subagents in the background, so the proof that an agent ran is
recorded when it finishes, not when it starts, and the standards check now fails a changed file
the agent never opened. Two new one-line warnings say when a command starts in a session that
already ran one, or on a model other than the recommended one. Close no longer stops on a field
nothing writes, PR titles take the project's own scope, and the guards stop blocking a
fast-forward of a branch's own remote copy or text inside a heredoc. No `.sparkle/` file changes
format.

### Added

- **The standards check reads what the agent read (SR10).** When the standards agent stops, a
  hook reads its own transcript and files the list of files it opened with the Read tool beside
  its report. SR10 fails a report when a changed file is not on that list; a Grep or `cat` does
  not count, and deleted files, binary files and files under `.sparkle/` need no Read. A
  dispatch with no list on record fails.
- **`hooks/session-notice.sh`** (`UserPromptSubmit`, `PostModelSwitch`). One line when a Sparkle
  command starts in a session that already ran one, and one when the session's model differs from
  the command's recommended model: the task's model in Scout's graph for build, verify and close,
  Opus for spec, Sonnet for reflect and roadmap. It never blocks. A fresh session's first prompt
  carries no model, so the model line can only appear from the second prompt on.
- **`scripts/show-at.sh <ref> <path>`**, a safe `git show <ref>:<path>`: it resolves the commit
  id first, prints the file, and on a miss writes nothing and exits non-zero. Every snippet in
  `commands/`, `agents/` and `context/` that read a file at a ref uses it, and a written copy is
  removed when the read fails. A prompt-hygiene test keeps the old form out.
- **Success criteria and acceptance criteria must agree** (`taxonomy-lint.sh` T-011, T-012). A
  task file lists the criteria it covers on a `**Covers**` line, and each acceptance criterion
  names the ones it delivers; an uncovered criterion, or an acceptance criterion naming none,
  fails. The template, the spec step and the spec writer write the lines; a task file with no
  `**Covers**` line is left alone. The trust package shows them, and the task PR lists them with
  the admin PR that approved them.
- **`scripts/pr-title-scopes.sh`** prints the scopes the project's own commits used for the
  changed files.
- **`scripts/doc-drift-check.sh`** proves every `doc_mismatch` a task found reached
  `roadmap/doc-drift.md`.
- **Checks log their own failures.** The standards report, investigation and adversarial checks
  append to `sparkle-check-failures.log`, and the findings file lists them as `check-fail`. Close
  asks "Anything Sparkle got wrong on this task?" and keeps the answer.

### Changed

- **A background dispatch is recorded when its agent finishes.** The launch is parked, and the
  `SubagentStop` hook writes the dispatch line and files the standards report from the agent's
  hand-back or last message, with no hand edit. Commit-guard C6 and the standards report check
  name an agent that was launched but has no finish on record. Dispatch instructions say to
  dispatch and wait for the completion notification.
- **PR titles take their scope from the project's history, or none, never the task slug.** The
  rolling learning and admin PR titles are rewritten from what they carry, and the admin PR says
  in its title and Intent when it carries a design or success criteria. The admin PR body is now
  Intent, Story, Changes, Verification, checked by the body guard.
- **The protected-branch guard** allows `git merge --ff-only <remote>/<branch>` of a branch's own
  remote-tracking ref, and its block message names that route. A heredoc body is no longer read
  as commands, unless it can run (fed to a shell, or it expands `$(...)`).
- **Scout's graph gate (G2)** refuses an unquoted value that starts with a backtick, `@`, `%`,
  `!`, `&`, `*`, `|` or `>`, which a YAML parser fails on.
- **Scout's measure** counts a test that names a file's own folder (a golden, snapshot or
  approval test), and no longer counts markdown files as dependents. The Scout agent is told to
  look for such tests.
- The model table in `context/model-selection-strategy.md` is named a recommendation, not a pin.
  `Next likely:` lines say "in a fresh session", and the user guide says why. The overrun check
  says "not comparable" when one session ran more than one Sparkle command.
- A defect the adversarial step finds is handed to the TDD agent as a class, not one instance.
  Build rule 10 lets step snippets run as written. Discovery names the `--force-with-lease` push a
  task branch needs after an admin PR merges.
- A project's first futures-ledger reading is a baseline and fires no threshold. The capture's
  mutation line says "not killed" and shows the survivors the ledger lists. Verify's entry point
  reads the task's Invocation Method first.
- The reference-integrity check accepts the feature's design document, or a decision written in
  the task file, as the record of a design decision.
- `commit-guard.sh --expect` reads a relative manifest from the worktree and refuses a manifest
  line that is not a repo path.

### Fixed

- **Close no longer stops** for a Latest Commit field no step writes; it reads the branch tip.
  Its stash check reads only the task branch's stashes.
- `spec-gate.sh` with an empty or unreadable `--config` is `spec: ERROR` (exit 2), not `n/a`.
- Ignite adds `.sparkle/.test-logs/` to `.gitignore` (doctor C2 checks it), passes the project
  root to `spec-gate.sh --presence`, keeps `CLAUDE.md`'s own line endings and finds the Sparkle
  block in a CRLF file instead of adding a second one. On a re-run it shows the saved answers and
  asks once.
- `doc-accuracy.sh` leaves out CHANGELOG and ROADMAP wherever they sit.
- `scout-ready.sh` prints "(no branch commits yet)" only when `--base` is given.

### Removed

- The `run_in_background: false` pin and its lint (agent-registry-guard A5). Claude Code starts
  subagents in the background by default, so the pin did nothing.
- Ignite no longer creates `sparkle/admin`; the first admin write does.
- The admin PR's exception to the Intent and Story body.

## [24.1.0] - 2026-11-14

The 2026-11-13 bug hunt's 65 in-scope defects are fixed. The two that mattered most let a commit
through with red tests: C10 counted `pnpm install` or `python manage.py check` as a passing test
run, and a phase commit could switch C6–C10 off by editing its own task file. A backslash line
break or a git alias could hide a commit from every guard, and the PowerShell tool met no guard
at all. Every reader now judges a change by the same `quality.md`, and readings kept at Step 7
are refused once the code changes after them. A few shapes that used to be misread silently are
now refused with a message saying how to fix them; see Changed.

### Added

- **A guard on the PowerShell tool.** `hooks/powershell-git-guard.sh` blocks `git commit` and
  `git push` run through Claude Code's PowerShell tool and says to use the Bash tool, since every
  commit guard reads Bash commands. Without `jq` it still blocks.
- **`scripts/judged-quality.sh`** writes the `quality.md` a change is judged by, for prose steps
  to pass as `--quality`. `quality-evidence.sh --reads` lists the dimensions it records per task.
- Shared helpers: `scripts/lib/kept-record.sh` (the code hash on a kept reading),
  `scripts/lib/eval-cases.sh` (one eval case parser), `scripts/lib/md-fence.awk` (one Markdown
  fence rule). `api-surface.sh` takes `--root`.

### Changed

- **One `quality.md` judges a change: the metadata branch's** (origin/HEAD's when its config
  names none). Commit-guard C7, the standards report check, Scout's G16, the CI verdict and the
  build, spec, verify, go and close steps all read it through one helper. In a dev/main layout,
  phase commits are no longer refused because the Lenses block and the checks read different
  copies.
- **Refused instead of misread.** A task list, success criteria or `quality.md` list written at
  column 0 is refused with "indent the list two spaces". A glob or absolute path in a task's
  `files` is refused. A graph that drops `close` fails G14: every task ends at close. If an
  existing plan or `quality.md` now fails, the message names the fix.
- **`max_parallel` caps tasks in flight.** Tasks already in progress count against it, and the
  plan view prints a `together` line only for the room left.
- **testability and readability-complexity treat a test file kept beside its code**
  (`app/test_cart.py`, `CartServiceTest.cs`) as a test. Trust Ledger readings for those two move
  toward what the docs already said.
- New task branches, and the `sparkle/*` branches cut in ignite, spec, roadmap and learning, no
  longer track their base branch; the first push uses `-u`. A plain `git push` from a task can no
  longer aim at `main`.
- Discovery says what to do when GitHub cannot be reached: check the local tip, let checkout and
  commit go ahead, and stop push and PR with a clear message. `git ls-remote` is covered like
  `git fetch`, and network calls run under git's low-speed limit.
- Build finds a task's worktree by its branch, so a worktree with a suffixed folder name is found
  on later phases. Step 3 says what to do when C9 selects a rule for a test file Scout did not
  list: dispatch the TDD agent again.

### Fixed

- **Test-run record (C10).** A command of the profile's test program that runs no tests
  (`pnpm install`, `node scripts/seed.js`) is no longer a passing run. A pytest run that ran no
  test (exit 4 or 5) is no longer a RED. `--version`, `--help`, `--collect-only` and
  `--listTests` runs are not recorded.
- **Commit guard.** C6 reads `feature:` and `dropped:` from the commit the phase is built on, and
  fails a task file that names no feature whose graph lists the task. A task Scout's graph lists
  but with no committed task file fails C6.
- **Hooks.** A backslash line break between git's options and `commit`, or a git alias for
  `commit`, no longer hides the commit from the protected-branch, secrets, learned-rules and
  commit guards. The learned-rule safety scan sees an unsafe phrase split by emphasis, a comma or
  a non-breaking space. pr-body-guard B3 sees a breaking change written as one whole bolded
  sentence or with `__`.
- **Git state.** step-dropped and the task reader resolve a branch name to a commit id first, so
  on Windows a verify that Scout's graph dropped is no longer owed; profile-check and
  quality-profile do the same. The frontmatter reader ignores a trailing `# comment` and quotes,
  so the task template's own `feature:` line names its feature. worktree-root finds the main
  checkout of a submodule or a separate git dir.
- **Scout.** A column-0 comment no longer hides the tasks after it. Another feature's task no
  longer closes this task's open design. `./x.md` and `x.md` are one file in the plan view.
- **Quality readings.** Coverage, eval and latency readings kept at Step 7 record the code hash
  and are refused once the code changes. A numbered or emoji-led Blocker heading is a finding.
  QT11 checks a checkout's own workflows against its own `quality.md`. A task with no evidence
  lines (a Scout design task) is not a miss for every dimension. A ratio target written `.8` is a
  number. A dimension no reading can close costs `build`, not "re-run its checker". A tab in a
  checker's evidence line no longer blocks every later reading of that dimension.
- **Profile and docs.** A `[[ -f x ]] && cmd` line in the profile's Commands is a command, not a
  placeholder, so flake-scan runs the whole suite. doc-accuracy no longer counts a footnote as a
  broken link, builds heading anchors the way GitHub does whatever the locale, and reads
  non-ASCII file names at the base. A fence shown inside a longer fence no longer hides the
  headings below it, or reads as prose to docs-style-check.
- **Probe.** It reads the default branch after its fetch (a master repo is no longer `main`),
  skips gitignored files under a non-ASCII folder, and drops a CRLF heading's carriage return.
- **API and dependencies.** An OpenAPI document under any name is found by its root field (also
  with a byte-order mark), so its breaking changes are compared, it is linted, and the adversarial
  verifier fires `contract`. A change to a file the document `$ref`s reads not covered. A root
  lockfile covers a nested `package.json` only when the root declares it a workspace, and a
  `pyproject.toml` with dependencies and no Python lockfile reads not covered.
- **Sweeps and evals.** mutation-sweep finds modules under non-ASCII folders and escapes glob
  characters for StrykerJS. eval-nightly refuses `tokens=` given twice, as eval-run does.
  ci-repair-gate compares the check's owner/repo whole, and outcome-git works under BSD awk.
- Rule frontmatter lists keep their items after a comment line and read a flow list over several
  lines; quoting in an inline list no longer depends on the awk.
- Test helpers `mk_repo` and `mk_repo_spacey` fail with an empty path instead of returning git's
  status text as the repo path.

## [24.0.0] - 2026-11-13

Sparkle's own branches get their own prefix: `chore/sparkle-*` becomes `sparkle/*`, so they no
longer share a namespace with `chore` task branches. A plan can now say how many tasks may run
at once (`max_parallel`), and Scout recommends the number from its risk signals. Spec and Scout
ask what to remove from the old code before adding to it. A fix loop that hits its ceiling names
the assumption its failed fixes shared, and when docs and code disagree the TDD agent follows the
code and the mismatch is kept. `testability` is advised by default, Sparkle stops writing TODO
markers into files later runs read, and the docs use one running example: the Hello World
fixture.

### Breaking

- **Sparkle's own branches now live under `sparkle/`.** `chore/sparkle-admin` is `sparkle/admin`,
  `chore/sparkle-learning` is `sparkle/learning`, `chore/sparkle-init` is `sparkle/ignite` (named
  for the command that makes it), and the PR label `sparkle:chore-admin` is `sparkle:admin`.
  There are no aliases: an open rolling PR on
  `chore/sparkle-admin` or `chore/sparkle-learning` must be moved to the new name before you
  update. `chore` is now only a task type, and `sparkle` is not one, so no task branch can collide
  with Sparkle's own. Discovery, doctor and the ignite probe list `sparkle/*` beside the task
  types.

### Added

- **`max_parallel: N` on Scout's graph,** beside `tasks:`: how many tasks may be built at the
  same time. The graph gate checks it (G18: a positive whole number, absent means 1) and prints
  what it read. Scout recommends N, with its reason, at the approval gate: a task with a
  model-map risk signal or an open design question runs alone. A plan with N above 1 always asks
  for approval.
- **Subtract first.** `/sparkle:spec` asks what existing code a feature lands on and what to
  remove or reshape first. The architecture design lens offers "reshape or remove existing code,
  then add" as one of its options. Scout cuts a preparatory `refactor` task and blocks the feature
  task on it when the change would be bolted onto a shape that resists it.
- **The shared premise at the fix ceiling.** When a fix loop reaches its ceiling, the hand-off to
  the human names, in one sentence, the assumption the failed fixes shared. Written once in
  `context/model-map.md` § The rescue; step 7, step 8a and the one-pass build point to it.
- **`DOC MISMATCH:` lines from build.** When a repository's docs and code disagree, the TDD agent
  reports it. Build keeps the lines in each phase's Trust Ledger block (`doc_mismatch:`), and
  `/sparkle:close` adds them to `.sparkle/roadmap/doc-drift.md`, the list ignite started.
- **Linter advice at ignite.** When ignite finds a linter, its summary suggests turning on the
  marker rule: ESLint `no-warning-comments`, Ruff `FIX001`, `FIX002` and `ERA001`. Advice only;
  ignite does not edit the config.
- **Docs: the cast and the loop.** The technical guide's lifecycle opens with a cast table (stage,
  who does it, model, job) and a passage on the loop: every stage commits what the next one
  reads, git is the audit trail, and Sparkle pairs advice (the prompt) with a lock (the check).
  The writing guide asks long sections to end with a "The takeaway:" line.

### Changed

- **`testability` is advised by default.** A project with no `quality.md` gets 14 dimensions
  enforced and 4 advised. It reports changed source files no test names, and never blocks.
- **Two-task collisions include shared dependency files and migrations.** Two tasks that both list
  a dependency manifest or lockfile, or a file under a `migrations` folder, count as sharing a
  file, for `scout-ready.sh`'s `together` grouping and its warning. A `together` line never lists
  more tasks than `max_parallel`, and there is none at 1.
- **When docs and code disagree, the TDD agent follows the code,** unless the task is a refactor
  of that convention, and leaves the docs unedited.
- **No TODO markers in `.sparkle/ux-patterns.md`.** Verify's first browser run marks a pattern it
  did not see `<!-- not observed -->` and reports "Sections not observed", so later runs do not
  read it as work.
- **One meaning per task type,** written only in the taxonomy's TYPE VALUES block; Scout points to
  it. `build` means dependencies and build tooling; `chore` means housekeeping that changes no
  behaviour, build or CI.
- **One running example in the docs.** Every walkthrough and command example in the README, user
  guide and technical guide uses the Hello World fixture. The user guide gives a reason for more
  of its rules. The quality coverage map rates `testability` partial, since it has a checker.
- **Roadmap.** Phase 112 (trust across the lifecycle, starting with spec) is queued; unscheduled
  ideas added for Scout reading the futures ledger, the review model for parallel runs,
  multi-repo projects, agents skipping unneeded CLAUDE.md files, C7 refusing extra lenses, and
  batch 5's open points. (#322, #323, #324, #325, #326)

### Removed

- **The reserved-slug rule** (`sparkle-admin`, `sparkle-init`, `sparkle-learning`) and its G4
  check: with Sparkle's branches under `sparkle/`, a task slug can no longer collide with them.

## [23.0.0] - 2026-11-12

Sparkle now proves test-first instead of taking the agent's word for it: a hook records every
test run, and the commit is refused unless the tests failed before they passed and the last run
passed on the code being committed. A second hook runs the commit gate before the commit is
made. Learned rules move off the task PR onto their own rolling PR, so a rule takes effect only
when a person merges it. Sparkle also gets smaller: 17 agents instead of 33, no session logging,
no `--offline`, and CLAUDE.md, the README and the context files cut to what is true now. From
the batch 4 review of Sparkle against its own principles.

### Breaking

- **Learned rules arrive on the rolling `chore/sparkle-learning` PR**, not the task PR. A rule
  takes effect when that PR merges into `metadata_branch`. `/sparkle:close` and
  `/sparkle:reflect` share one learning step (`context/learning.md`); the PR carries the label
  `sparkle:learning-consolidation`.
- **Without `jq`, Sparkle's guards block `git commit` and `git push`** with an install hint,
  where before they let everything through. `/sparkle:doctor` C20 and the ignite probe report
  `jq: missing`. Every PreToolUse guard sets `onFailure: "block"` (Claude Code 2.1.295 or later),
  so a guard that crashes blocks too.
- **A task that keeps tests-first needs its test runs on record.** commit-guard C10 refuses the
  commit unless a failing run came before a passing one and the last run passed on the committed
  code. A task branch started before 23.0.0 has no runs on record: finish it on 22.0.0, or update
  and take its next change through RED and GREEN again.
- **`--offline` is gone**, and any `--` flag a command does not list stops it with a usage
  message. A failed fetch already falls back to cached refs with a warning.
- **Session logging is gone**: the SessionEnd hook, its wrapper, the transcript-to-Markdown
  converter and the `SPARKLE_SESSION_LOGS` switch. `/sparkle:reflect` reads verify's capture and
  Claude Code's own transcripts. This also ends the "Hook cancelled" message at session end.
- **18 agents are gone**, folded into the session that dispatched them or into one of two new
  shared agents (Changed, below). A project rule that names one of them needs the new name.
- **The E2E Walker is the Runner**: `e2e-runner-agent`, a "browser run", `runner-<section>.json`,
  and the first-run flag `ux_first_run`.
- **`/sparkle:ignite`, `/sparkle:c4` and `/sparkle:doctor` are started by a person only**
  (`disable-model-invocation: true`). The model no longer sees their descriptions or runs them,
  which keeps the skill list under its budget. Typing them works as before.

### Added

- `hooks/test-run-record.sh` records every test run (agent, pass or fail, code hash) in the git
  common dir; commit-guard C10 reads it (Breaking, above). `scripts/lib/code-hash.sh` is the
  one hash both use.
- `hooks/task-commit-guard.sh` runs `commit-guard.sh --pending` before a code commit on a task
  branch and blocks it on a FAIL. Merges, CI repairs and `.sparkle/`-only commits are left alone.
- Ignite sorts the quality checks that fit a project into ready, needs setup and cannot check
  yet. A needs-setup check with no answer becomes a bullet in `.sparkle/roadmap/quality-gaps.md`.
- `testability` has a checker, `scripts/testability-scan.sh`: changed source files no test
  names (Scout's name match, now shared in `scripts/lib/stem-match.sh`). Off by default.
- The plan view shows a task whose PR is open as `closed`, and prints `together` lines for ready
  tasks that share no file. `/sparkle:close` lists the tasks waiting on its merge. The user guide
  has a "Running Scout's plan" section.
- The spec stage asks every settled question in one numbered round, each with a recommended
  answer, and looks facts up instead of asking. A task spec names its "Seams under test".
- The TDD agent writes literal expected values, throws out a test that passes when every function
  returns nothing, and leaves a stray TODO alone. Scout cuts vertical slices and splits a wide
  change into expand, migrate and contract. PR bodies use the smallest visual that makes the point.
- Generated workflows pin every GitHub Action by commit SHA; `quality-ci.sh --check` QC13 fails a
  tag pin. OSV-Scanner is pinned to v2.7.0.
- `docs/network-calls.md` lists every outbound call. Ignite prints a paste-ready
  `permissions.deny` block for `.env` and `secrets/`; it writes no settings file.
- `docs/writing-guide.md` and `scripts/docs-style-check.sh`, which checks `README.md` and `docs/`
  against it. Filler words and a command with no usage example block; sentence length, jargon,
  walls of text and Title Case headings are counted against `docs/style-baseline.tsv`.
- `docs/not-doing.md`, the ideas turned down and why.
- `scripts/prompt-emphasis-lint.sh` and `scripts/history-ref-guard.sh`: no MUST/NEVER shouting and
  no roadmap-phase history in `commands/`, `agents/`, `context/` and `templates/`.
- The user guide has a worked example for each command and a section on the hooks.

### Changed

- The research stage runs three agents, not ten: `research-lane-agent` for every web lane (and,
  at high effort, a deep probe), `research-synthesis-agent`, and `research-challenge-agent` for
  both the refutation and the assumption review. The codebase lane is the built-in `Explore`;
  the session frames the question itself.
- `/sparkle:spec`'s options stage designs each open decision in the session, from one lens file
  per kind under `context/spec/design-lenses/`. `/sparkle:c4` writes the context level itself.
- `/sparkle:reflect` writes the reflection itself. `/sparkle:build` Step 10 keeps `profile.md`'s
  value sections current, where Step 9's documentation agent used to.
- The E2E runner drafts `ux-patterns.md` on a project's first browser run (draft mode).
- Build Step 11 and the one-pass build run the affected tests once more, right before the commit.
- The nightly and weekly workflows run as two jobs: a read-only `readings` job, and a `record`
  job that is the only one with write rights.
- A config file ignite finds (coverage, Dependabot, a linter) no longer removes a quality
  dimension from the proposal; it is shown beside it. `readability-complexity` is framed as
  context cost: is each file small enough to read in one go.
- B5 asks for a `REVIEW: learned rules` line on every learned-rule change; `rules-index.sh` exits 1
  on a learned rule with no globs, paths or topics.
- The opt-in context status line (`tools/context-status-line/`) is a new one: the folder and its
  git branch, model and effort, context used (green, amber from 70%, red from 90%), 5-hour session
  use with its reset time, and weekly use with its pace against an even daily budget. It reads
  only the JSON Claude Code sends on stdin, so it no longer starts a forked `claude` session every
  30 seconds. The token counts it used to show are gone.
- Prompt files state each rule plainly with its reason, with no shouting and no roadmap history;
  "feature branch" is "task branch" throughout. `git-operations.md` is 144 lines, not 630.
- README is a short front door; the user guide, technical guide, guiding principles and field
  guide are rewritten to the writing guide and checked against the code. CLAUDE.md is 262 lines,
  not 660. `ROADMAP.md` is about 1,100 lines shorter.

### Fixed

- The E2E agent called a `take_screenshot` tool the Chrome extension does not have, so no
  screenshot was ever saved. It now uses the `computer` tool, and the synthesizer checks that
  each saved file exists.
- Ignite's quality step no longer hides `supply-chain`, `tech-debt-freshness`, `flake-detection`
  and `accessibility`; each says what it needs.
- `/sparkle:spec`'s rules-index check compared commit times; it now compares hashes. The
  one-pass build runs the rule and lens selectors from the task's worktree, not the repo root.
- `output-token-discipline.md` agrees that Haiku agents take `effort`.

### Removed

- Agents: `build-documentation-agent`, `e2e-spec-writer-agent`, `ux-walker-agent`,
  `reflection-agent`, `c4-context-agent`, the four `design-*` agents, and nine research agents
  (`research-academic-research`, `research-adversarial-agent`, `research-codebase`,
  `research-deep-research-agent`, `research-docs`, `research-first-principles-review`,
  `research-framing-agent`, `research-oss-production`, `research-practitioner-discourse`).
- `templates/claude_hook_session_end.sh`, `templates/claude_transcript_to_md.py` and the
  telemetry-writing half of `claude_telemetry.py` (`--usage` stays).
- `tools/context-status-line/context-poller.sh`.
- `scripts/quality-profile-svg.sh`, `scripts/lib/profile-svg.awk`, `docs/research-prompt.md`,
  `docs/quality-dimensions-coverage.html`, `docs/sparkle-and-story-complete-guide.md` (folded
  into the user guide).
- The task PR's `REVIEW: mutating change` callout and its learning label.

## [22.0.0] - 2026-11-12

A task's branch is now named for what the task is: `fix/<slug>`, `refactor/<slug>`,
`feat/<slug>`, from a `type` every task in Scout's graph now carries, and its PR title takes the
same word. Every subagent dispatch runs in the foreground, so a command's model choice holds for
the whole run (the Phase 15 ignite rerun cost twice what it should have when it did not). Sparkle
also sheds surface nobody used: `/sparkle:rules-index`, three of `/sparkle:go`'s modes, the C4
entity roll-up and the C4 check in every build phase. From the second Phase 15 ignite rerun on
Story Complete and Marc's batch 3 questions.

### Breaking

- **A task's branch is `<type>/<slug>`, not `feature/<slug>`.** Scout's graph needs a `type`
  for every task (feat, fix, refactor, perf, docs, test, build, ci, chore; gate rules G3 and G4),
  and the PR title is `<type>(<slug>): …`. A `feature/` branch is no longer a task branch:
  finish or rename one before updating, and add a `type` to any saved graph.
- **`/sparkle:rules-index` is gone.** Every command's preflight and `/sparkle:close` already
  rebuild the agent-rules index; to rebuild it by hand, run `scripts/rules-index.sh .sparkle`.
- **`/sparkle:go` has bare `go` and `status` only.** `continue`, `cd` and `cleanup` are gone;
  `git worktree list`, `git worktree remove` and `git branch -d` do their jobs.

### Added

- `scripts/lib/task-branch.sh`, the one reader of the task types. `commit-guard.sh` (C6–C9 now
  run on every type), `scout-ready.sh`, `dispatch-record.sh`, `worktree-setup.sh` (it refuses
  any other branch), the transcript tool and the probe's in-flight list all ask it.
- `agent-registry-guard.sh` rule A5: a subagent dispatch in `commands/`, `agents/` or `context/`
  that does not pin `run_in_background: false` fails.
- Ignite keeps the places where a project's docs disagree with its code in one roadmap item,
  `.sparkle/roadmap/doc-drift.md` (`proposed`, one bullet per finding, `dismissed:` closes one);
  the init PR points at it.
- The plan view (`scripts/scout-ready.sh`) warns when two unfinished tasks share a file and no
  `blocked_by` chain orders them. It never blocks.
- `tests/pr-checks.sh --filter <pattern>` runs only the matching test files in the Linux
  container: `agent-registry-guard` in under 2.5 minutes, against 40 under Git Bash.
- `.github/scripts/release-notes.sh <from> [<to>] [<version>]` drafts a release section from the
  merged PRs' Intent paragraphs; CLAUDE.md § Updating the Plugin says to draft with it, then edit.

### Changed

- 22 dispatches now run in the foreground (the C4 agents, ignite's two explorers, spec's research
  agents). A background hand-back started a new turn where a command's `model:` no longer held,
  so a Sonnet session fell back to Opus.
- Ignite applies the Sparkle block to `CLAUDE.md` before recording its blob id, so the profile is
  not stale on its first commit.
- When a project's doc states a quality target, ignite asks for the piece its dimension still
  needs (give it, point at it, or skip), and each answer label says the mode it writes.
- Ignite does not offer the per-PR CI workflow when the project's CI already runs every command it
  would run, and says so in one line.
- Hello World's check runs `/sparkle:spec` first, then build twice (the task asks for two
  phases), verify and close. Its fixture ships an approved Scout graph whose task keeps `spec`;
  the smoke check gains E6 (a specification was written) and E7 (both phases approved).
  `/sparkle:spec` and `/sparkle:build`, run headless, end their reviews with a `DECISION_NEEDED:`
  line instead of stalling.
- `/sparkle:spec`'s description is shorter. Claude Code drops the descriptions of the least-used
  skills when its skill list is over budget; the user guide explains, with the docs link.
- Every fixed temp path in the commands, context and agent files is a `mktemp` path, so two
  sessions on one machine do not overwrite each other's files. A test keeps it that way.
- `benchmark-compare` is a skill of this repo (`.claude/skills/`), no longer shipped to users.

### Fixed

- The probe read a project as a web app because it tracked an `.html` file (Story Complete's two
  visualizer templates). An `.html` now counts only with an `index.html` at the root, `public/`
  or `src/`, or a web framework dependency.
- The SessionEnd hook, with logging off, exits before reading its input, so it cannot wait on the
  pipe inside Claude Code's 1.5-second SessionEnd budget.
- `commit-guard.sh` on a detached HEAD runs C6–C9 for the one task whose branch holds the commit,
  and fails otherwise (bug hunt INFO-3).
- A Scout graph saved with Windows line endings parses (INFO-C2).
- `/sparkle:go` and the close-out read a branch through its commit id, so Git Bash cannot rewrite
  the branch name (INFO-C5); the context line reads the plan against the metadata branch
  (INFO-C6).
- `quality-evidence.sh` refuses a `verifier.tests` count with more passing than ran, like `13/12`
  (INFO-B3).
- The probe's header says it fetches with `--prune` (INFO-D3); a stale "(route full)" left
  `context/branch-routing.md`; `/sparkle:go` no longer names the removed `task` command.
- `tests/pr-checks.sh` works from a git worktree: the container clones a bundle of HEAD.

### Removed

- The C4 entity roll-up: the `c4-entity-aggregator` agent, `c4-entities.md` and its template,
  the verifier's `entities` mode. `/sparkle:c4` stays as an opt-in command.
- The C4 drift check `/sparkle:build` ran after every phase.
- The `skills/` folder, and `chore/sparkle-upgrade-*` branches from the docs.

## [21.0.0] - 2026-11-11

Ignite now writes one short project profile instead of four documents copied from the project's
own docs, and asks about each gap instead of filling it in. It runs cheaper too: two Sonnet
explorers instead of five that inherited Opus, no C4 run inside it, and every subagent dispatch
names the model and effort it runs at. From Marc's review of the Phase 15 ignite rerun on Story
Complete (ROADMAP.md Phase 69, Phase 15).

### Breaking

- **`.sparkle/profile.md` replaces `product.md`, `standards.md`, `architecture.md` and
  `technology.md`.** Every reader (build, verify, spec, research, design, scout, E2E/UX, C4,
  doctor, the scripts) reads the profile. A project set up by an earlier version re-runs
  `/sparkle:ignite`; there is no migration.
- **`quality-ci.sh` no longer takes `--test`, `--build` or `--lint`.** It reads Full Suite,
  Build, Lint and Type Check from the profile's `## Commands`.
- **`/sparkle:c4` has no `--no-annotate` flag** and no annotator agent (see Removed).

### Added

- **The project profile.** Each section is marked as read from the code, a digest of a named
  project doc (path and blob id), given by the owner, a tracked gap, or confirmed none, in a
  `## Sources` table. `scripts/profile-check.sh` checks it (P1-P9), prints sections for a
  dispatch (`--print`, with a STALE warning when a source doc has changed) and reports copied or
  template text (`--provenance`). `scripts/lib/profile.sh` is the one reader of its commands.
  The probe lists the project's own docs (`=== DOCS ===`).
- **Ignite's gap prompt.** Ignite shows what it found and what it did not, then asks per gap:
  point it at a file, tell it now, or say it does not exist. Gaps left open become one
  `.sparkle/roadmap/profile-gaps.md` item at `status: proposed`. It runs `profile-check.sh`
  before its commit.
- **Every subagent dispatch names its model and effort.** Each description starts with two
  letters for what it runs at (model O/S/H, effort L/M/H, e.g. `SM · …`), checked by
  `agent-registry-guard.sh` A4. `model-tier-lint.sh` fails an agent with no `effort` (L4), an
  Explore dispatch with no model or effort (L5), and ignite or c4 without matching `model:` and
  `effort:` frontmatter (L6).
- **`tests/context/profile-readers.test.sh`**: no shipped file names the four old files again.

### Changed

- **Ignite's brownfield exploration** uses the probe's doc list and two Sonnet/medium explorers
  (code facts, doc digests) instead of five that inherited the session's model. A re-run checks
  the profile by script and re-dispatches an explorer only for a stale or open question.
- **`/sparkle:ignite` and `/sparkle:c4` run at Sonnet, medium effort** whatever the session's
  model, through `model:`/`effort:` frontmatter (proven by a headless run on a test command). It
  holds for the rest of the turn; a typed reply mid-run returns to the session's model.
- **All 15 agents that had no `effort` now state one**, set to what they ran at before (Haiku
  `medium`, Sonnet `high`).
- **Ignite's quality question offers `advise`** (recommended, never blocks) or `enforce`, and
  proposes only dimensions the project can read now. The rest are listed as "needs X first" (an
  allow-list, a coverage, eval or latency command, a browser walk, a Spectral ruleset).
  `quality-topology-check.sh --propose` gains `--mode`, `--have` and `--allow-list`.
- **Build and verify read the profile.** The build session's system-patterns block is a script
  copy of the profile's Principles, Testing and Layout, read from the metadata branch; Step 7 and
  the verifier read commands and known failures from it. Step 8a records deferred security
  upgrades as a `proposed` roadmap item (`security-debt`) instead of appending to `product.md`.
  The documentation agent edits only the profile's owner-given sections.
- **Spec, research, design, scout and the E2E/UX walkers read the profile** and `quality.md`.
  The design agents no longer read markets, competitors or success metrics, which the profile
  does not hold. `ux-patterns.md` points design tokens at the project's own token file.
- **`/sparkle:c4` hashes `profile.md`** for change detection, pastes each agent only the profile
  sections it needs, and writes one pointer line under the profile's `## Architecture`.
- **Ignite and the docs lead with `/sparkle:spec "<your idea>"`**; build is the quick-fix option.
  Ignite's summary names `/sparkle:c4` as an optional next step for a large codebase, in its own
  session.
- **Doctor C12 runs `profile-check.sh`** (a failure is YELLOW; stale sources and gaps are INFO).
  C13 no longer sizes the four files; C16 reads the profile's `Mutation config:` line.
- **The licence-compliance SBOM table** moved to `context/licence-sbom-tools.md`.
- **README, CLAUDE.md and the guides describe 21.0.0**: the profile, ignite's gap questions,
  C4 as its own session, `/sparkle:spec` first, and a model and effort for every agent. The field
  guide and the Sparkle and Story Complete guide are stamped 21.0.0.

### Fixed

- **The TDD agent no longer stops an ordinary build** because a task that keeps spec has no user
  journey document. It stops only when the task file names one that is missing.
- **The probe ignores gitignored files.** A scratch `.untracked/*.html` no longer makes a project
  a web surface, and gitignored source files, OpenAPI documents and .NET manifests are not counted.
- **`llm-surface.sh` no longer counts an MCP server import** (`from mcp.server.fastmcp import
  FastMCP`) as an LLM surface. An MCP client import still counts.
- **Ignite's summary counts what it provisioned** instead of printing a fixed "(6)".

### Removed

- **Ignite's deny-list step.** Claude Code's auto mode refused the settings write every time.
  The session-logging guidance stays, in `context/ignite/session-logging.md`.
- **CODEOWNERS setup** in ignite, doctor's C3 and its `--normalize` backfill, and the probe's
  `codeowners_present`.
- **The Learner Loop** (toolchain interview, skill map, SBOM setup, its templates and design
  record). ROADMAP Phases 71 and 72 are gone.
- **C4 inside ignite.** Ignite neither runs nor offers to run `/sparkle:c4`.
- **The c4-annotator agent**, its eval, fixture, tests and mutant table.
- **The four old templates and `scripts/placeholder-scan.sh`**, with their tests.

## [20.0.1] - 2026-11-10

A documentation review after 20.0.0: every doc a person reads was checked against the code, and
what had drifted now says what the code does.

### Fixed

- **`/sparkle:c4`'s argument hint lists all 12 flags** its Step 0 reads, not 6, so the slash
  menu shows `--refresh-from`, `--no-glossary`, `--no-backlink`, `--dry-run`, `--accept-all` and
  `--reject-all`.
- **`/sparkle:rules-index` says every command's preflight reindexes** a stale index, not only spec
  and build. **`/sparkle:roadmap`'s view is `/sparkle:roadmap view`**: a bare `/sparkle:roadmap`
  prints its usage and stops, as Step 0.1 always did.
- **The quality-step list says build's verifier runs the affected tests**, with the full suite at
  verify (`context/canonical-taxonomy.md`).
- **README, CLAUDE.md and the guides.** README: build's and spec's flags, ignite's writes and
  offers, c4's agents, outputs and verifier modes, the Story Complete gate on a one-pass build,
  and the spec blocks moved from roadmap's section to spec's. CLAUDE.md: the plugin tree (it now
  lists `scripts/licence-scan.sh`), the `.sparkle/` tree, the verifier's return lines,
  `tests/pr-checks.sh`'s flags, and a re-measured plugin-root count. The Story Complete guide:
  ignite offers no E2E setup, verify's usage, and build's affected tests. The quality, technical,
  test, benchmark and status-line docs: the full suite at verify, the Hello World fixture's local
  `origin`, the status line's model names and clean-up.

## [20.0.0] - 2026-11-10

One major version for four phases (ROADMAP.md Phases 108 to 111). Sparkle has fewer commands,
and each check runs at the time it measures best. **Breaking:** `/sparkle:task`,
`/sparkle:brainstorm`, `/sparkle:research`, `/sparkle:design`, `/sparkle:ignite e2e` and
`/sparkle:ignite ux` are gone, with no redirect. What they did now lives in `/sparkle:spec`,
`/sparkle:build` and `/sparkle:verify`.

### Added

- **`/sparkle:spec` shapes any work.** A task slug gets its acceptance criteria, tests and phases,
  as before. An idea becomes a feature spec with numbered success criteria
  (`context/spec/feature-spec.md`). A question gets graded evidence (`context/spec/research.md`),
  and a design question gets its options (`context/spec/design-options.md`). Unclear free text
  gets one multiple-choice question. `--topic` and `--mode` moved here.
- **Every success criterion has a task.** A feature's criteria live in its roadmap file as
  `success_criteria:` (`SC-<n>`). Each task in Scout's graph names the ones it delivers in a
  required `covers:` field, and the new G17 refuses a criterion no task covers, or a task that
  covers one that does not exist.
- **`/sparkle:build` takes a request.** `/sparkle:build "<request>"` runs Scout first. A request
  that comes out as one task, approved silently, that drops `spec` is built at once. Anything
  bigger stops at the plan for approval.
- **Verify sets itself up.** The first browser walk with no `.sparkle/e2e-config.md` asks the E2E
  questions itself (`context/phase-gates/e2e-gate.md`). With nobody to ask (a cloud or `claude -p`
  run), it prints `SETUP NEEDED`, naming the missing answers, and stops. With no `ux-patterns.md`,
  verify sends `ux-walker-agent` to draft one and skips the UX pass that run. Setup commits go on
  the `chore/sparkle-admin` PR.
- **`verify` is a cadence** (`context/canonical-taxonomy.md`). Latency moved to it, both the API's
  Apdex score and the UI's Core Web Vitals. Build writes the line `pending`, and verify's capture
  fills it (`scripts/quality-evidence.sh --verify`). A line still pending at close reads
  `not covered`, never met. The fill refuses a browser run that is not the one the task's verify
  report records.
- **`scripts/eval-nightly.sh`**: the full eval set, run nightly by the generated
  `sparkle-quality-nightly.yml` when output-accuracy-evals or grounding is on. Its reading is
  recorded like flake-scan's.
- **`scripts/eval-run.sh --tag phase`**: build counts only the cases tagged `phase`. A project
  with no tagged case still has every case counted, and the line says so.

### Changed

- **A task that drops `spec` runs in one pass inside `/sparkle:build`**
  (`context/build-steps/spec-dropped.md`, which was `context/task-quality-steps.md`). The steps
  Scout keeps decide what runs, and C6 reads them from the approved graph
  (`scripts/lib/approved-graph.sh`). With no graph, all four quality workers are owed.
- **One record shape.** A task that drops spec writes one `## Trust Ledger` block with
  `phase: -`, not a separate Quality Steps block. `quality-evidence.sh` takes `-` as the phase,
  and `phase-approval-check.sh` accepts that block only when there is no Implementation Roadmap.
- **One branch prefix, `feature/<slug>`**, for every task. The hooks, the probe, the plan view and
  the transcript tool no longer treat `task/` specially.
- **The plan view prints command names only** (`scripts/scout-ready.sh`): spec, build, verify,
  close. Scout's step set lost `design`. A design question becomes a task that keeps
  `[spec, close]`.
- **"Success Criteria" in a task file is now "Done when"**, so it is not confused with a
  feature's success criteria.
- **Build runs the affected tests each phase; the full suite runs once, at `/sparkle:verify`.**
  When a task drops verify, build runs the full suite in its last phase instead
  (`scripts/step-dropped.sh`). The verifier's `tests:` line says which suite it ran.
- **Build obeys each check's effective cadence.** Per-phase, per-pr and per-push checks are read
  at build. Nightly, weekly and release ones read `skipped — runs <cadence>, not per phase` there,
  because their readings live on the `sparkle-readings` branch. Verify-cadence ones read
  `pending`. Build no longer runs backend latency at all.
- **`/sparkle:ignite` takes no arguments.** Its description says "optional CI" in place of
  "optional browser E2E".
- **The Hello World check runs build, verify and close**, with its worktrees inside the run
  folder.
- **The default-gates pin can name a call's arguments**, so the close gate's
  `step-dropped.sh . <slug> verify` call is told apart from build's spec check.

### Removed

- `commands/task.md` and its `--full` flag; `commands/brainstorm.md` and
  `context/brainstorming.md`. `commands/research.md` and `commands/design.md` moved under
  `context/spec/`.
- `/sparkle:ignite e2e` and `/sparkle:ignite ux`. Their flows moved to `context/verify/e2e-init.md`
  and `context/verify/ux-ingest.md`.
- `quality-evidence.sh --no-spec` and `--web-vitals` (now `--verify`).
- Step 7.4c's latency run, and the verifier's `latency:` line.

## [19.30.3] - 2026-11-10

### Fixed

- **`/sparkle:go` no longer offers `/sparkle:plan`, which does not exist.** The plan view
  (`scripts/scout-ready.sh`) named the next step for a spec task with no task file, or only the
  template's placeholder phases, `plan`, and `/sparkle:go` runs `/sparkle:<the step's first
  word>`. The step is now `spec`. A new test checks that every step word the plan view can print
  is a command in `commands/`, and `tests/mutants/scout-ready.tsv` proves the tests catch the old
  word coming back.

## [19.30.2] - 2026-11-10

### Fixed

- **Ignite no longer asks to set `permissions.defaultMode: "auto"`.** The answer could change
  nothing: on Claude Code v2.1.283 or later, interactive sessions already start in `auto`, and a
  `defaultMode: "auto"` in `.claude/settings.local.json`, where ignite wrote it, does not take
  effect ([permission modes](https://code.claude.com/docs/en/permission-modes)). Ignite now writes
  only the deny list and leaves the permission mode alone.
- **The quality template's `enforce` example can now be met.** It used `accessibility`, which has
  no checker, so a project that copied it got a dimension that always reads `not covered`. The
  example is now `diff-coverage` with a 0.9 threshold. The coverage doc's copy matches.
- **The resource-use lens no longer promises measured budgets "later".** No roadmap phase plans
  them; the lens now says Sparkle does not measure them.

### Changed

- **ROADMAP.md, from Marc's answers of 2026-11-10.** Phase 80 is folded into Phase 107. Lens 3
  findings are logged in Phase 106. New Phase 108: verify sets itself up, so `ignite e2e` and
  `ignite ux` move into its first browser walk. New Phase 109: brainstorm, research, design and
  spec become one command for shaping work.

## [19.30.1] - 2026-11-10

Docs and roadmap clean-up. No script or check behaves differently.

### Changed

- **Every doc in `docs/` was checked against the code and brought up to date.** The user guide,
  field guide, technical guide, guiding principles, the Story Complete guide (2,112 lines down to
  1,279), the quality docs and the three open plans (Agentic Archaeology, the Learner Loop, the
  Story Complete integration). The quality coverage doc is re-rated against 19.30.0: 53
  dimensions, 19 enforced, 10 partial, 13 declared only, 11 with nothing.
- **ROADMAP.md has one queue**, led by Phase 15 (the first real run), and is 3,243 lines, down
  from 4,321. Five phases and two Deferred items dropped, three phases closed as done, 17 parked
  with a reason each, and finished work cut out of open phases. New: Phase 106 (what a team outside needs to adopt Sparkle) and
  Phase 107 (Scout's plan drawn as an interactive HTML page).
- **CHANGELOG's `[Unreleased]` entries are filed under the releases that shipped them.**

### Fixed

- `/sparkle:go` no longer says a branch owner's name comes from the team roster, and ignite's
  closing summary no longer lists a team section in `sparkle-config.md`. The roster was removed
  in 19.30.0.
- Links from commands, context files, scripts, tests and the benchmark docs to the deleted design
  docs now point at the CHANGELOG version or ROADMAP phase that holds the work.

### Removed

- Twelve docs whose work shipped or whose system no longer exists: the adversarial-technique and
  NFR design records, the agent-fold and vocabulary-audit records, the brainstorm spec, the
  lane-mirrored and workflow-graph designs, the orchestrator cost findings, two bug-hunt records,
  the Level 4 fog-of-war sketch and the ux-ingest notes. Their open ideas moved into ROADMAP
  Phases 55 and 81, and the vocabulary audit's rejected terms into ROADMAP's Phase 65 entry. Git
  history keeps every file.

## [19.30.0] - 2026-11-09

The first real `/sparkle:ignite`, on Story Complete, gave 15 findings. This release fixes all of
them; that ignite was closed unmerged and runs again on this version.

### Added

- **Ignite offers the Story Complete spec gate.** It finds the universes folder (`nsm-context
  root`, `.story-complete.toml` or `universes/`), asks which universe to gate on, writes
  `universe_path` and confirms it with `spec-gate.sh --presence`. When nobody can be asked, it
  writes nothing and says so.
- **A "Known Failures" list in `standards.md`.** Ignite offers to add a test that also fails on
  the target branch. The build verifier reports a listed failure under `known_failures:` instead of
  failing the phase, and a listed test that now passes under `known_now_passing:`. A failure that
  isn't listed still fails.
- **`pr-body-guard.sh` B6.** A PR that adds `.sparkle/product.md`, `standards.md`,
  `architecture.md` or `technology.md` must name each in its Verification section, with what it was
  built from and the claims a person should check (`pr-conventions.md` § 1.3).
- **Ignite reports docs that disagree with the code.** Its explorer agents list each mismatch
  (`DOC MISMATCH:`) and the setup PR shows it as a Found item, rather than fixing or dropping it.
- **`scripts/worktree-root.sh`**, the one place that says where worktrees live. A person can
  override the shared `worktree_root` with one path in the gitignored `.sparkle/.local/worktree_root`.

### Changed

- **The block ignite adds to a project's `CLAUDE.md` is 14 lines, not 100**: `/sparkle:go`, three
  git rules and one pointer, between `<!-- sparkle:begin -->` and `<!-- sparkle:end -->`. Ignite
  adds it with no extra headings, and a re-run replaces exactly that block. A test holds the template
  to 25 lines; `command-table-check.sh` now checks two command tables, not three.
- **PR titles follow the project's own commit style** (Conventional Commits when most recent
  commits use it, otherwise a plain sentence). The `sparkle:*` label marks the PR, and
  `/sparkle:go` and `/sparkle:doctor` find Sparkle PRs by label.
- **Ignite copies no scripts into a project.** The session-log scripts stay in the plugin, and the
  plugin's own SessionEnd hook is the only one; `SPARKLE_SESSION_LOGS=1` is still the switch. Claude
  Code gives SessionEnd hooks 1.5 seconds and ignores a timeout set on a plugin hook
  ([docs](https://code.claude.com/docs/en/hooks#sessionend)), so ignite also tells the user to set
  `CLAUDE_CODE_SESSIONEND_HOOKS_TIMEOUT_MS`. The ignite probe runs from the plugin too.
- **No `.gitkeep` files.** Each `.sparkle/` folder appears when something is first written into it,
  and `/sparkle:doctor` doesn't report an absent canonical folder as missing.
- **No `## E2E` section until E2E is set up.** `/sparkle:ignite e2e` adds it; without it,
  `/sparkle:verify` and the E2E gate use their built-in defaults.
- **Ignite writes `worktree_root` as the generic `~/sparkle-wt/<repo-slug>/`**, never one person's
  path.
- PR bodies may not name another repo's internal plans without a link.

### Fixed

- **Commit IDs written in files point at the rewritten history.** On 2026-11-09 the repository's
  history was rewritten so every commit names marc.andrew.gardiner@gmail.com (604 commits had
  named a work address), which gave every commit a new ID. Twenty old IDs in eleven files are
  replaced with the new ones: notes in `CHANGELOG.md`, `ROADMAP.md`, `CLAUDE.md`,
  `tests/README.md`, `benchmark/baselines/README.md` and three design records, and the `--base`
  of three mutant tables (`fold3-orchestrator`, `naming-one-setting`, `phase86`). File contents
  are otherwise unchanged by the rewrite. No shipped behaviour changes.

### Removed

- **The team roster.** No command writes anyone's email into a shared file; branch owners are shown
  by their git author name. The first ignite had committed a work email this way.
- The `[sparkle:*]` PR title prefix.
- Ignite's session-script upgrade path (the `SCHEMA_VERSION` check) and its `.agent-logs/` staging.

## [19.29.0] - 2026-11-09

### Added

- **Hello World baseline re-recorded for `task` -> `verify` -> `close`.** The old baseline
  (`hello-world-9.3.1.json`, `task` -> `reflect` -> `ship`, $2.07, 33 turns) predates Scout and
  Phase 101's sequence, so a new run could not be compared with it. `bash scripts/hello-world-check.sh`
  passed (SMOKE PASS, 2026-11-09), then two full runs were measured on Sparkle 19.28.0: $7.18 (86
  turns) and $7.39 (88 turns), about 18 minutes each, both gates passed, rates verified. Run b is
  the new anchor, `benchmark/baselines/hello-world-19.28.0.json`; each run dispatches Scout, the TDD,
  verifier, standards and adversarial agents. The 9.3.1 file is kept as history, marked not
  comparable, in `benchmark/baselines/README.md` and `benchmark/README.md`. Two runs, not three, so
  the +-25-35% noise range still stands. The full `bash tests/run.sh` was not part of this change.
  ROADMAP.md Phase 101.

- **Lasting docs point at code by name, not by line number** (ROADMAP.md Phase 82). A doc that
  says `path:N` goes stale as soon as someone adds a line above N, and nothing says so: a hand
  check once found 10 of 28 such citations in `ROADMAP.md` pointing at the wrong line. A file
  plus a function, heading or section name survives edits and can be searched for, so lasting
  docs should use that. `scripts/line-cite-check.sh` lists every `path:N` or `path:N-M` left in
  them, with where it was written and "name the function, heading or section instead". By
  default it reads a project's READMEs, `docs/` and the lasting `.sparkle/` files (product,
  standards, architecture, technology, quality, `roadmap/`); it also takes paths to read
  (this repo's `ROADMAP.md` and `docs/`). It never reads records of a past state or short-lived
  output: any `CHANGELOG.md`, `.sparkle/completed/`, `reflection/`, `tasks/` and `research/`, nor
  `node_modules/` or `vendor/`. A URL is not a citation, and a link pinned to a commit is fine.
  Advisory (exit 1 lists, nothing blocks), so it has no override flag. `/sparkle:doctor` runs it
  as C19 and reports `ℹ INFO`.
  - **The grammar is one file**, `scripts/lib/citations.awk`: a bare `path:N` or `path:N-M`, the
    path from the repo root, its first segment a real root entry (so `localhost:8080` and `10:30`
    are not citations). Phase 82's later check of short-lived review findings, where a line number
    is fine because it is read at once, will read the same tokens.
  - The documentation agent now names the file plus the function, heading or section, never a
    line number.
  - Tests: `tests/scripts/line-cite-check.test.sh`; mutant rows in
    `tests/mutants/line-cite-check.tsv`.

- **Golden-output evals for two more Haiku agents.** `benchmark/agent-evals/` now has
  `c4_annotator_eval.py` and `c4_verifier_eval.py`, built like `c4_backlink_eval.py`: a fixed
  fixture, a hand-computed expected output, and a grader that is plain code, no model judging
  a model. The annotator eval covers both of its modes in one run (add a block to
  `architecture.md`, refresh a stale one in `technology.md`), and checks each block against the
  literal text, the marker counts, the insertion point, that every hand-written span is
  untouched, the status lines, and a no-op second run. The verifier eval covers `coverage`
  mode: a fixture with one directory of each kind (in sync, missing from the manifest, manifest
  entry with no doc, doc whose directory is gone) and an excluded `node_modules/`, graded on the
  report's counts, each finding table, the status line and recommendation, and that nothing but
  the report was written. `drift` mode and the `iac`, `entities`, `lifecycle` and `glossary`
  passes are not covered. The graders run offline under `bash tests/run.sh python`
  (`tests/python/test_c4_annotator_eval.py`, `test_c4_verifier_eval.py`: a correct run, wrong
  runs that must fail, and a check that the expected text still equals the agent's own file);
  `tests/mutants/c4-annotator-eval.tsv` and `c4-verifier-eval.tsv` break each check in turn.
  Neither eval has been run against a live model. No shipped file changes. ROADMAP.md Phase 68.

### Changed

- **The Hello World fixture says "one task that drops `spec`", not "one fast task".** In its
  `CLAUDE.md` and `.sparkle/product.md`; the model reads both during a run, so the change went in
  before the re-record. No shipped behaviour changes.

- **ROADMAP.md is brought up to date after the quality programme.** The queue drops the rows
  for Phases 93, 104 and 101, which are done, and the rows for 87, 88, 94, 91, 56 and 22 now say
  what is left of each. Phase 15's first real run is on Story Complete, not Chronium (Marc,
  2026-11-09), with its self-model universe `universes/story-complete` for the 18a gate. Two new
  notes come from planning that run: `/sparkle:ignite` should offer `universe_path` (Phase 18),
  and the run cannot feed `model-cost-drift`, because Story Complete makes no model calls (Phase
  87). Phase 94's `agnix` spike is recorded: agnix v0.61.0 flagged 12 things over 203 files, two of
  them real (the hook commands do not quote `${CLAUDE_PLUGIN_ROOT}`; the SessionEnd hook's timeout
  may be capped), now a follow-up item; it is not adopted as a gate. Docs only.

### Fixed

- **Five stale claims in shipped files.** `commands/spec.md` called its input a "`full` task" (there
  is no route field; it is a task that keeps `spec`). `agents/e2e-spec-writer-agent.md` and
  `context/verify/e2e.md` said the next `/sparkle:build` implements the E2E spec, but nothing reads
  it back; verify's PASS next step is now `/sparkle:close`. `context/model-selection-strategy.md`
  said the Documentation Agent dispatches `c4-verifier`; the build session does (Step 9).
  `commands/verify.md` promised to remove the `e2e` redirect "in the next major version", which has
  passed; it now just says the word is ignored.

## [19.28.0] - 2026-11-08

`latency` now reads a UI too. During `/sparkle:verify`'s browser walk, the E2E walker runs one
fixed snippet on every page and keeps the sealed line it returns; `scripts/web-vitals.sh` judges
LCP, INP and CLS at the 75th percentile against web.dev's "good" thresholds, the E2E report shows
the lines, and the verify capture writes the reading onto the task's latency evidence lines. A
UI phase's latency line now reads `pending` at build Step 10 instead of `skipped`, until the walk
fills it. No live walk has been run yet: the tests use recorded walker files only. Design record
§ 69. And `docs/quality-in-plain-words.md` explains the whole quality programme for a developer
who has never seen Sparkle.

### Added

- **`context/verify/web-vitals.js`**, the Core Web Vitals snippet (ROADMAP.md Phase 87 Wave 4;
  design record § 69). The walker passes it, unchanged, to `javascript_tool` when it arrives on a
  page and again before it leaves (new walker Step 4h), and copies each returned
  `sparkle-web-vitals/1 ... seal=<8 hex>` line into a `web_vitals` array in its
  `walker-<section>.json`. It follows web.dev's definitions: the last LCP entry before the page was
  first hidden, from `activationStart`; CLS as the largest session window of shifts without recent
  input; INP as the worst interaction, less one per 50. The seal is FNV-1a over the line.
- **`scripts/web-vitals.sh`**, the reading. It reads the walkers' own files in a run's directory
  (never the `.stripped.json` copies), checks each seal, keeps one line per page load (the last),
  and prints each metric's nearest-rank p75 against its good threshold (LCP 2500 ms, INP 200 ms,
  CLS 0.1; poor above 4000 ms, 500 ms, 0.25), then the share of the three that are good (1.00,
  0.66, 0.33, 0.00). Under four page loads p75 is the worst page, marked `*`. No directory, no
  walker file, a file with no lines, a bad seal, an unsupported metric, a line in another shape,
  or a metric with no sample is `not covered`, never a pass.
- **`quality-evidence.sh --web-vitals <task-file> [<run-dir>]`**: the verify capture (new Step 0
  of `context/verify/capture.md`) fills every `pending` latency line with the walk's share,
  compared against the line's threshold (at the default 0.85, only all three good passes). With no
  directory it reads `skipped` for a verify Scout's graph dropped or an entry-point run (the
  report's `**Mode**:` line), else `not covered`.
- `/sparkle:verify`'s browser walk runs `scripts/web-vitals.sh` after the walkers (new Step 3.5 of
  `context/verify/e2e.md`), and the synthesizer pastes its lines into the report's new
  `## Core Web Vitals` section. They are a reading, not findings: the result does not change.
- `tests/scripts/web-vitals.test.sh`, recorded walker files in `tests/fixtures/web-vitals/` (made
  by running the real snippet under a mocked browser), and `tests/mutants/web-vitals.tsv`.

- **`docs/quality-in-plain-words.md`**, the quality programme in plain words: what a dimension is,
  the four modes, how a reading is proven and what `not covered` means, where readings come from,
  the profile, verdict and gaps, and what is deliberately not measured, each part linked to its
  section of the design record. `README.md`'s "New here?" list links it.

### Changed

- `scripts/latency-apdex.sh`: a UI phase with no API surface reads `latency: pending — ...`
  instead of `skipped — ... measured in Wave 4`, and `quality-evidence.sh` writes its line
  `pending`. A pending latency line in `--render` reads "still pending: never filled from
  /sparkle:verify's browser walk".
- The registry's `latency` lists two checkers, `scripts/latency-apdex.sh` and
  `scripts/web-vitals.sh`.
- `quality-topology-check.sh --propose` now offers latency for a `ui` surface as well as an `api`
  one, with a comment on what each half needs; `context/ignite/quality-topology.md` keeps it for a
  UI-only project when it has browser E2E.
- `agents/spec-writer-agent.md`: a UI `AC-PERF` block's `Verified by` names `scripts/web-vitals.sh`.
- Mutant rows whose text moved: `latency-budget.tsv` (`proposed-for-ui` is now
  `latency-not-proposed`, `no-checker`), `licence-scan.tsv` and `quality-topology.tsv` (the propose
  condition is one line now).

## [19.27.0] - 2026-11-08

Five pieces of work in one release, all from ROADMAP.md Phase 87 Wave 4. A project with a model
call can now hold its model's answers to its own eval suite: it declares one eval command in
`technology.md` § Evals, each LLM phase runs it at Step 7, and `output-accuracy-evals` and
`grounding` read the pass ratio, target 0.9; both stay off until the project opts in, because a run
calls the model and needs its API key. A small LangGraph fixture agent app gives those checks
something to test against. A Bun project's licences are now read, from a CycloneDX SBOM cdxgen
builds straight from `bun.lock`. And the two security lenses name two more OWASP lists:
`llm-security` checks an agent's code against the Top 10 for Agentic Applications (2026), and
`code-security` checks the web Top 10:2025 beside ASVS 5.0.0. Design record §§ 64-68.

### Added

- **`scripts/eval-run.sh`, the eval runner** (ROADMAP.md Phase 87 Wave 4; design record §§ 62
  and 64). The verifier runs it at Step 7 (new Step 7.4e) when `output-accuracy-evals` or
  `grounding` is enforce or advise and `scripts/llm-surface.sh` finds an LLM surface. It runs the
  one command `.sparkle/technology.md` § Development Commands § Evals declares, from the checkout
  root, stdin closed, with a 600-second timeout, and reads one `pass|fail <case-id> [<tag>...]`
  line per case. A word holding `=` is a field, never a tag; `tokens=<n>` is the one defined, for
  model-cost-drift later. It keeps the lines for HEAD in
  `<git common dir>/sparkle-reports/<slug>/evals.txt`, and `--read <dimension>` recomputes the
  reading from them at Step 10. A line in another shape, a case id twice, no lines, no command,
  the timeout, or a non-zero exit with no lines is `not covered`, never a pass; a non-zero exit
  with lines is read. Ratios are floored to four places. Report-only: it never changes the
  verifier's verdict.
- **`scripts/lib/eval-grounding.sh`**, grounding's checker: the cases tagged exactly `grounding`,
  passed over total. No grounding case reads `not covered`.
- **`templates/technology-template.md` § Evals**, with the line format.
- `tests/scripts/eval-run.test.sh` (its eval command is a stub that prints lines: no model, no
  network) and `tests/mutants/eval-runner.tsv`.

- **The fixture agent app.** `benchmark/fixtures/agent-app/`: Python LangGraph, `draft` and `approve` nodes, `InMemorySaver`, one `interrupt()` before the side-effecting `send_reply`, a fake chat model, no network. `eval.py` prints `pass|fail <case-id> [tags] tokens=<n>` over ten recorded cases (one built to fail, reading 0.9, five tagged `grounding`) without importing langgraph; `--malformed` prints one broken line. Two variants, `variants/no_interrupt.py` (LLM06) and `variants/no_recursion_limit.py` (LLM10), carry one defect each for lens tests. `llm-surface.sh` says yes on all three. `tests/python/test_agent_app_fixture.py` runs the eval tests without langgraph and skips the graph tests when it is missing; `tests/mutants/agent-fixture.tsv`. ROADMAP.md Phase 87 Wave 4. docs/quality-programme-design.md § 65.

- **cdxgen reads `bun.lock`.** `context/ignite/sbom-init.md`'s Bun row now has a tool: `@cyclonedx/cdxgen`
  pinned at 12.9.1, run through `npx` as `FETCH_LICENSE=true npx --yes @cyclonedx/cdxgen@12.9.1 -t bun --spec-version 1.6 -o sbom.cdx.json .`
  (it needs the network for licences; without them every component reads "no licence data"). A
  spike on a Bun project found every package in `bun.lock`, nested ones included, at its locked
  version, with a purl and an SPDX licence, valid against CycloneDX 1.6, and still correct when only
  `bun.lock` is edited. `docs/quality-programme-design.md` § 66 has the commands and results and reverses
  § 40 D2 and § 43 D2. A new row, `bun-lockb`, keeps the binary lockfile not covered.
  `tests/fixtures/bun-cdxgen/` is a recorded run; no test runs cdxgen. `tests/mutants/bun-cdxgen.tsv`.
  ROADMAP.md Phase 87, Wave 4.

- **Seven agentic rows in the `llm-security` checklist.** `context/api-llm-requirements.md` gains
  `ASI03:2026` (Identity and Privilege Abuse), `ASI05` (Unexpected Code Execution), `ASI06` (Memory
  and Context Poisoning), `ASI07` (Insecure Inter-Agent Communication), `ASI08` (Cascading
  Failures), `ASI09` (Human-Agent Trust Exploitation) and `ASI10` (Rogue Agents), in the same five
  columns as the LLM rows, each linked to the document and each with a Blocker condition. The ids
  and names are copied from the OWASP PDF (version 2026, December 2025), which was read in full; a
  list under the table says which rows check each of the ten risks. A finding cites the row's id
  (`ASI07:2026`). Rows the diff does not touch are `n/a`, as before.
- **A test and ten mutant breaks for the rows.** `tests/quality/llm-agentic-rows.test.sh` pins the
  five-cell shape, each new row and its link, the citations in the sharpened rows, the "checked by"
  list, the pinned-standard paragraph, the lens and the registry, with seven controls that each fail
  on a broken copy. `tests/mutants/llm-agentic-rows.tsv`.

- **The OWASP Top 10:2025 in `code-security`** (`context/lenses/code-security.md`). A second
  named standard beside ASVS 5.0.0, which stays pinned. A new `### 7.` holds 36 rows, each tagged
  with its Top 10 id and its ASVS 5.0.0 requirement and level (`[A05:2025; 1.2.6 L2]`), or
  `Sparkle` where ASVS has no match. A table at the end maps all ten categories: a verdict, the
  rows that check it, and what is owned by another lens or dimension (`api-security`,
  `observability`, `fault-tolerance`, `supply-chain`, `scripts/dependency-audit.sh`) or cannot be
  read from a diff. A06 Insecure Design is stated as not checked, with the reason.
- `tests/quality/web-top10-rows.test.sh`: each category has its row, linked to its official page,
  with every cell filled and a verdict from the set; every lens, API row and script a row names
  exists; every § 7 row cites a source. `tests/mutants/web-top10.tsv` breaks each of those.

### Changed

- **`output-accuracy-evals`** gets its checker (`scripts/eval-run.sh`), a pinned standard (the
  project's eval suite; its unsafe-output cases follow OWASP AI Testing Guide v1 AITG-APP-05 and
  APP-12), cadence `per-pr` to `per-phase`, and a target: ratio `0.9`, higher is better.
- **`grounding`** moves from `agent-lens` to `tier0`, read from the eval run's cases tagged
  `grounding` (`scripts/lib/eval-grounding.sh`), pinned to AITG-APP-11 and NIST AI 600-1 § 2.2,
  `per-phase`, ratio `0.9`, higher. Its code-side check stays `llm-security`'s LLM09 row.
- **`scripts/quality-evidence.sh`** writes both evidence lines from `eval-run.sh --read`, as it
  reads latency; a dropped verifier step reads `skipped`.
- **`quality-topology-check.sh --propose`** recommends both for an `llm` surface, each with a
  comment that it needs the eval command; `context/ignite/quality-topology.md` keeps them only
  when § Evals names one or the human gives one.
- `agents/build-verifier-agent.md` returns an `evals:` line; `commands/build.md`,
  `context/task-quality-steps.md`, `docs/technical-guide.md` and `CLAUDE.md` name Step 7.4e.
  Two mutant rows (`tests/mutants/latency-budget.tsv`, `tests/mutants/diff-coverage.tsv`) follow
  the evidence script's reading calls to their new lines.

- **A folder at or below a `bun.lock` gets no Node SBOM.** `npm sbom` reads `node_modules`, and
  stops with `ESBOMPROBLEMS` when there are none, so a Bun repo's Node SBOM could not be built before
  an install. `scripts/licence-scan.sh --sources` and `--needs-sbom` list `build: bun <folder>` for it instead.

- **Four LLM rows say what the agentic risk adds.** `LLM01` (Agent Goal Hijack, `ASI01`: an agent's
  goal and permitted actions come from code, not from content it reads), `LLM03` (Agentic Supply
  Chain, `ASI04`: prompts, tool descriptions and agent cards loaded at run time are pinned and from
  an allowlist), `LLM06` (Tool Misuse, `ASI02`: arguments and scope checked in code, exact tool
  names) and `LLM10` (a per-task budget for costly tools). `LLM03`'s and `LLM06`'s Blocker cells each
  gain one condition, so those two cases now block under `enforce`.
- **`llm-security`'s registry entry names both standards.** `asks` and `default_standard` in
  `context/quality-registry.yaml` now include the OWASP Top 10 for Agentic Applications 2026; the
  lens's heading and report title say the same. No dimension, checker or target changes.

- `context/quality-registry.yaml`: the `code-security` entry's `default_standard` names the
  Top 10:2025 beside ASVS 5.0.0, and the pinned-standards comment lists it with its link.
- The lens's dependency-audit tag reads `[A03:2025; 15.2.1 L1]`.

## [19.26.0] - 2026-11-08

Six pieces of work in one release, finishing ROADMAP.md Phase 93 and most of Phase 87 Wave 4. When a
task's pull request has a failing check, `/sparkle:go` now offers a repair through Step 7's existing
fix loop, capped at three attempts and stopped up front when the failure is outside the repo
(`/sparkle:task <slug> --ci-repair`). A project that keeps a `.sparkle/mutation.md` gets a weekly
mutation sweep of one suspect module, with StrykerJS, Stryker.NET or mutmut; its report is a CI
artifact and it never blocks. The sparkle profile now lists its gaps cheapest to close first;
`/sparkle:roadmap` prints a release rollup of each version's closed tasks per dimension; and a
"covers X.Y.Z" stamp in a project's docs must match the version the project is at. The AI-specific
family's standards were checked against their own pages, and Marc accepted the resulting plan.
Design record §§ 58-63.

### Added

- **`scripts/release-rollup.sh --ref <metadata_branch> <version>`.** Reads the version file's
  features, their `tasks:` graphs and the close-outs from the metadata branch with `git show`,
  folds each closed task's evidence lines the way the profile does, and prints a markdown table
  (dimension, met, missed, skipped, not covered, no evidence, missed by) sorted by dimension id.
  A task with no evidence line is counted and named, never met; open tasks are named and not
  counted; dimensions the project marked n/a are listed apart. No total, no score. Read-only,
  stores nothing, no override. Separate from Phase 29's structural report.
  `tests/scripts/release-rollup.test.sh`; `tests/mutants/release-rollup.tsv`. Design record § 60.

- **`scripts/doc-accuracy.sh` reads version stamps** (ROADMAP.md Phase 87 Wave 4;
  docs/quality-programme-design.md § 61). A stamp is the word `Covers`, up to two words, then
  `x.y.z` (`**Covers:** v1.2.3`, `Covers release 1.2.3`). It must equal the nearest manifest's
  version (`package.json`, `pyproject.toml`, a `*.csproj` or `Directory.Build.props` `<Version>`),
  or, with no manifest, the newest `v<x.y.z>` tag. Older and newer both count. A stamp with no
  version to judge it by makes the whole reading `not covered`, never a pass. A changelog's version
  headings, "since 1.2.3", ranges and four-part numbers are not stamps. Tests in
  `tests/scripts/doc-accuracy.test.sh`; `tests/mutants/doc-stamp.tsv`.

- **`context/ci-repair.md`**, the one procedure for the repair, and `/sparkle:task --ci-repair`,
  which runs it for a spec or a no-spec task. `commands/go.md` prints `repair: /sparkle:task <slug>
  --ci-repair` under a `checks: failing: ...` line and runs it only on a yes. No new command, no
  new agent, no watcher: one run is gate, investigate, fix, prove locally, commit, push, stop
  (ROADMAP.md Phase 93).
- **`scripts/ci-repair-gate.sh`**, a Tier 0 gate with no override flag. Before a repair it counts
  the branch's `Sparkle-CI-Repair: attempt <n> of 3` commit trailers (the fourth attempt is refused
  before GitHub is asked), reads the checks, fetches each failing log with `gh run view --log-failed`,
  and blocks with the human's action first: `cap-spent`, `outside-repo` (an external check, a
  runner or credentials failure in the log, or a log naming no file the repository tracks),
  `red-on-base`, `no-log`, `no-pr`, `stale`. With `--after <sha>` it checks the repair commit before
  the push: a new commit on top, the right trailer, and `origin/<branch>` an ancestor, so no force
  push.
- **`investigation-guard.sh` I9 ceiling for `Trigger: CI repair ...`**: 3 fixes, counted apart from
  Step 7's and Step 8's.

- **Gaps, cheapest to close first.** `scripts/quality-profile.sh` gives each chosen dimension
  that is `below` or `hollow` (advise ones too; "did not apply lately" is not a gap) a cost to
  close, worked out from data the profile already has, with no model and no guess at effort:
  `rerun` (hollow, and the registry lists a checker that can read it), `fix` (below on a count
  or a yes/no; the findings are the count over today's target, one for a yes/no), `raise` (below
  on a ratio, where no count says how much work it is), `build` (the registry lists no checker,
  or it is hollow by design: human-attested, or a release cadence no checker records). Inside a
  rung: fewest findings first, then the one nearer its target, then id, so the order is total.
  `--rows` prints them as `gap` rows after the family blocks; the text table ends with a
  `GAPS, CHEAPEST TO CLOSE FIRST` table, or says there are none. No place in the order gets a
  number, and no cost is summed. `tests/scripts/quality-profile.test.sh` G0-G14: a case per
  rung and per tie-break, met and not-applied controls, and controls that `--verdict` keeps its
  exit and its registry order; `tests/mutants/gaps-by-cost.tsv`.

- **`scripts/mutation-sweep.sh`, the weekly mutation sweep** (ROADMAP.md Phase 87 Wave 4, was
  Phase 25; docs/quality-programme-design.md § 59). It picks the suspect module from git alone,
  runs the pinned tool for its ecosystem (StrykerJS 10.1.1 for TS/JS, Stryker.NET 5.0.0 for C#,
  mutmut 3.8.1 for Python; anything else reads `not covered`), and prints each survivor with its
  line, a diff snippet and what the suite missed, a score per file, a counts line and a
  test-effectiveness evidence line that is always `advise`. Score = (killed + timeout) / (killed
  + timeout + survived + no coverage), target 0.6. A missing config, a failed install, a missing
  tool, no report or a run past the 4-hour cap is `not covered`, never a pass.
- **`.sparkle/mutation.md`, the sweep's config:** one `exclude: <glob> — <reason>` or
  `exclude: <file>:<line> — <reason>` per line, and a reason on every one, or the sweep refuses.
  It is the only file the sweep keeps in the repo, and keeping it is what turns the sweep on.
- **The weekly workflow runs it.** `scripts/quality-ci.sh` adds the sweep to
  `sparkle-quality-weekly.yml` when test-effectiveness is enforce or advise and the config exists:
  the recorded install, the sweep, an `actions/upload-artifact@v7` step for its report, then the
  record and issue steps. QC1 and QC11 hold it as they hold the other scheduled steps.

### Changed

- `commands/roadmap.md`: `view <version>` prints the rollup under the version, and
  `version release` prints it after the display. No new command. The ROADMAP.md item keeps the
  gap ordering and Core Web Vitals.

- ROADMAP.md Phase 93 is done; Phase 43 (the spend circuit breaker) now says CI repair attempts go
  in its ledger when it is built. Until then they are counted in git and not against a budget.

- **`scripts/quality-profile-svg.sh` accepts the gap rows**, checks their shape (8 fields, mode,
  state below or hollow, cost, distance) and draws nothing from them: the pictures keep
  registry order. `tests/scripts/quality-profile-svg.test.sh` G1-G2.

- `context/quality-registry.yaml`: test-effectiveness's comment says where the sweep's weekly
  cadence lives. Its checker, cadence and target are unchanged.
- Two mutant rows follow the moved lines: `recorded-install.tsv`'s `ci-every-runner-installs`
  (`runner_installs` now names the sweep too) and `scheduled-issues.tsv`'s
  `qc-issue-step-on-success-only`, whose `if: ${{ !cancelled() }}` the upload step now also
  carries, so the row names the issue step's line.

## [19.25.0] - 2026-11-08

Five pieces of work in one release. Agent rules now reach the TDD and standards agents the way
the lenses do: the session pastes the rules `scripts/agent-rules-select.sh` picks into each
dispatch, the agents no longer open rule files themselves, and commit-guard's new C9 refuses a
phase commit whose last TDD or standards dispatch did not carry every selected rule (ROADMAP.md
Phase 56 item 56b). The rules index proves it is current with a `Freshness:` line of hashes
instead of a rebuild, so run `/sparkle:rules-index` once: an index written before this release is
refused as stale. In the scheduled workflow, a failing dimension now opens a GitHub issue, which
later failures comment on and the next pass closes (Phase 87 Wave 3b item 1d), and the nightly flake
check runs the project's install first, from one `#### Install` block in `standards.md` that the
per-PR workflow uses too; regenerate the workflows with `/sparkle:ignite` to pick both up. Design
record §§ 53-57.

### Added

- **`scripts/recorded-install.sh`.** The nightly workflow's install step: runs the Install block
  once, from the repo root, with a 1800-second timeout, and ends with `install: ok`, `none` or
  `failed`. It refuses to run, and reads failed, while the per-pr file installs something else.
- **`flake-scan.sh --install <file>`** reads that result. A failed install makes the reading
  `not covered`, never five fails read as no flakes. The red-suite line now says whether the
  install ran, none is recorded, or it was not run.
- **QC12** in `quality-ci.sh --check`: the per-pr file's install step must be the Install block
  the working tree records today. `/sparkle:doctor` C18 reports it.
- **`scripts/lib/test-commands.sh`**, the one reader of the Full Suite and Install blocks, shared
  by `flake-scan.sh`, `recorded-install.sh` and `quality-ci.sh`.
- **An `#### Install` block** in `templates/standards-template.md`, first under Test Commands.

- **`scripts/scheduled-issues.sh`, the scheduled run's issue step** (ROADMAP.md Phase 87 Wave 3b
  item 1d, as § 8 decided). It reads the same checker output `readings-record.sh` stores. An
  enforced reading that fails or is not covered, or a dimension with no readable evidence line,
  opens an issue titled `sparkle quality: <id> failing on its scheduled run`. If one with that
  exact title is already open, it gets a comment instead. A `pass` closes every open issue with that
  title, with a comment naming the run. An advise or skipped reading opens nothing and leaves an
  open issue as it is. The body gives the evidence line, the run's link, its date and cadence, and
  the commit measured. It uses `gh`, which GitHub-hosted runners have preinstalled, and no labels.
  It lists the open issues once. If that list fails, it opens nothing, so it never creates a
  duplicate without checking first. A failed create, comment or close is named and fails the step,
  and the other dimensions are still handled.
- `tests/scripts/scheduled-issues.test.sh`: a stub `gh` that refuses to run unless it is first on
  PATH. Covers open, repeat, close, which readings count, refusals and every gh failure.
  `tests/mutants/scheduled-issues.tsv` breaks each rule.

- **commit-guard C9 rules-delivered.** Wherever C6 demands the TDD or the standards agent and a
  dispatch of it is recorded in the phase, the LAST one must have carried, in its `rules=` field
  (`hooks/dispatch-record.sh`), every rule the selector selects now for the commit's files and
  task file, at the hash of the rule file on disk and marked `:ok`. A selected rule missing, a
  different hash (the rule changed after the dispatch), `:altered`, a rule carried that the
  selector does not select now (a stale paste), and a dispatch with no `rules=` field at all each
  fail, naming the rule and the fix. `rules=none`, the empty block, passes only when the selector
  selects nothing. A project with no agent rules still owes the empty block. A selector that
  refuses (a missing or stale index, exit 1) or cannot run (exit 2) fails C9, once, with the fix;
  there is no override. `tests/mutants/rules-delivered.tsv` breaks each rule.

- **`Freshness:` line in `.sparkle/agent-rules-index.md`**, right under `Generated:`:
  `rules=sha256:<hex> indexer=sha256:<hex> body=sha256:<hex>`. `rules` covers every `*.md` file
  the indexer reads, rejected and retired ones included, by path and text; `indexer` covers
  `rules-index.sh`, `rules-safety-guard.sh`, `lib/rule-frontmatter.sh` and the new
  `scripts/lib/rules-freshness.sh`; `body` covers the index less its `Generated:` and `Freshness:`
  lines, so a hand edit is still caught. CRs and a missing final newline do not change a hash, so
  a CRLF checkout and an LF one agree; any other change does.
- **`scripts/rules-index.sh --check [sparkle-root]`**: exit 0 current, 1 missing or stale (with
  the reason), 2 a usage error or a file it could not read. Writes nothing.

### Changed

- **`quality-ci.sh` takes no `--setup`.** It reads the Install block itself and writes it as the
  per-pr job's `install` step (it was `setup`), or a `# install: none` comment. The nightly file,
  when flake detection is on, runs `recorded-install.sh` after `dependency-audit.sh` and before
  `flake-scan.sh`, which it passes `--install`. A file written by 19.24.0 fails `--check` (QC9, its
  pin) until regenerated, as every release's does.
- **`/sparkle:ignite`** writes the install into the Install block, proposing the one the lockfile
  implies when the block is still its placeholder, instead of passing `--setup`
  (`context/ignite/quality-topology.md` § 4a).

- **The generated `sparkle-quality-<cadence>.yml` asks for `issues: write` beside `contents:
  write`, and gains a last step, `issues`**, which runs `scheduled-issues.sh` with
  `if: ${{ !cancelled() }}`. So it runs even when the record step failed, but not when the run was
  cancelled. QC11 already compares the whole scheduled body, so a file without the step or the
  permission fails `--check`. A file written by 19.24.0 fails it on its pin (QC9) until it is
  regenerated. `/sparkle:ignite`'s preview now says the workflow opens issues.

- **Every TDD and standards dispatch carries a Rules block.** `context/build-steps/step3-tdd.md`
  and `step8a-standards-check.md` gain an `## Agent Rules` section in the prompt template, in its
  variable part, holding `scripts/agent-rules-select.sh --inject`'s whole output, unedited, the
  empty `=== RULES 0 ===` block included, and a § The Rules block saying how to run it. The TDD
  agent's first dispatch passes the selector the `files` of the task's entry in Scout's graph,
  since no code exists yet; every fix-loop re-entry (Steps 7, 8a and 8b, which each now say
  "a fresh Rules block") passes the files the phase has changed so far; the standards dispatch
  passes the Lenses block's files. `context/task-quality-steps.md` says the same for
  `/sparkle:task`'s no-spec path, and `commands/build.md` Step 2 hands Scout's list to the
  selector too.
- **A selector refusal is not skipped.** Exit 1 (a missing or stale index): the session rebuilds
  the index with `scripts/rules-index.sh` and runs the selector once more; a second exit 1, or an
  exit 2, stops the step and the dispatch does not go out.
- **The two agents no longer load rules themselves.** The "Agent Rules" sections of
  `agents/build-tdd-agent.md` and `agents/build-standards-agent.md` lose their
  check-the-index, match and load steps: they apply the rules in the pasted block, open neither
  `.sparkle/agent-rules/` nor its index, and report a prompt with no block (the standards agent
  as a Blocker; the TDD agent writes no code). What each does with a rule is unchanged.
- **`context/agent-rules-loading.md`** now says rules arrive pasted, with a table of the
  dispatches that carry them and the files each passes; its matching steps describe what the
  selector does, and its integration template becomes how to wire a dispatch. § Index Freshness
  is unchanged. `CLAUDE.md`, `README.md`, `commands/rules-index.md`,
  `context/sparkle-manifest.md` and `docs/technical-guide.md` say the same in a line each.
- **ROADMAP.md Phase 56** is trimmed to what is left: the "reviewer only" scope item is settled
  and removed; "resolve the conditional set upstream" and "make the selection auditable" are
  narrowed to the parts not yet done (the observability lens's own applicability and the
  checklists a lens names, still read by the agent; the carried rules, still only in the local
  dispatch log).

Tests in `tests/context/rules-wiring.test.sh`; breaks in `tests/mutants/rules-wiring.tsv`.

- The commit-guard tests' and `tests/quality/default-gates.test.sh`'s dispatch fixtures write
  `rules=none` on the TDD and standards lines, as the hook records a dispatch that carried the
  empty block.

- **`scripts/agent-rules-select.sh`** checks the `Freshness:` line (`scripts/lib/rules-freshness.sh`)
  instead of rebuilding the index and comparing. Exit 1 on a missing line, a malformed one, two of
  them, or any hash that differs, naming which; the message says to run `/sparkle:rules-index`.
  About 2 to 4 seconds a call on a heavily loaded Windows machine, where the rebuild took 9 to 13
  under the same load.
- **The preflight's rules-index check** (`context/agent-rules-loading.md` § Index Freshness) runs
  `rules-index.sh --check` instead of comparing file times, so it regenerates exactly when the
  selector would refuse.
- **The index's Lines column** counts a last line with no newline as a line (`awk` instead of
  `wc -l`), so it moves only when the freshness hash does.

### Fixed

- `tests/scripts/quality-ci.test.sh`'s supply-chain-plus-flake-detection case expected the audit
  step without the `--as-of` that 19.24.0's debt trend added. The two features were built on
  separate branches, so that case could not pass once they were combined.

## [19.24.0] - 2026-11-08

Seven pieces of work in one release. An unsafe learned rule can no longer be committed: a new hook
scans `_learned/` rules before every commit (ROADMAP.md Phase 22 item 22b). A script now picks which
agent rules a piece of work should carry, and the dispatch record logs which ones an agent was
handed; nothing calls it yet (Phase 56 item 56a). `/sparkle:go` shows, beside each closed task,
whether git saw it reverted or fixed again within 14 days of its merge (Phase 22 item 22a). And
Phase 87 Wave 3a is done: Scout's G16 checks the default branch's `quality.md`, not the task
branch's own copy; a full licence read names the ecosystems it read; and two nightly readings
join the scheduled workflow, flake detection (the whole suite run 5 times) and the tech-debt
trend (debt compared with about 30 days ago). Design record §§ 47-52.

### Added

- **`hooks/learned-rules-guard.sh`**, a `PreToolUse` hook on Bash registered in
  `hooks/hooks.json`. Before every `git commit` it runs `scripts/rules-safety-guard.sh` on each
  added or modified `_learned/` `.md` file: the staged copy, and the working-tree copy of each
  modified or untracked one, under any `.sparkle/` in the repository. A rule that fails (or that
  the guard cannot scan) blocks the commit with exit 2, naming the file and the category. A deleted
  rule never blocks. No override. Tests in `tests/hooks/learned-rules-guard.test.sh`, breaks in
  `tests/mutants/rules-write-gate.tsv`.

- **`scripts/agent-rules-select.sh`** (ROADMAP.md Phase 56, item 56a). Given `--task <task file>`
  and the changed files, it reads `.sparkle/agent-rules-index.md` and prints each matching rule,
  one line each: its path, priority, and every `glob:`, `path:` and `topic:` token that matched.
  Highest priority first, then by path, so the same input gives the same output. A glob with no
  `/` is tried against the file name at any depth; `*` stops at a `/`, `**` spans folders,
  `{a,b}` is either. A path matches at a folder boundary (`auth/` never matches `src/oauth/`). A
  topic matches whole words, any case, in the task's title and `## Task Description` only.
  `--inject` adds the rules' text in a `=== RULES <n> ===` block with one hashed
  `=== RULE <rule> sha256:<hash> ===` block per rule, and prints the empty block when nothing
  matched. A missing index, or one that is not what `scripts/rules-index.sh` would build now, is
  refused with exit 1. No override flags.
- **`scripts/lib/rules-block.sh`**: the rules block's format and its record, using
  `scripts/lib/lens-block.sh`'s canonical text and hash.
- **`hooks/dispatch-record.sh` logs a `rules=` field** when a dispatch carried a rules block:
  `<rule>:<hash>:ok` per rule (`:altered` when the pasted text is not what its header declares),
  or `rules=none` for an empty block. It comes last on the line; the `lenses=` and `report=`
  fields are written exactly as before.
- Tests: `tests/scripts/agent-rules-select.test.sh`, ten new `rules:` cases in
  `tests/hooks/dispatch-record.test.sh`, and `tests/mutants/rules-select.tsv`.

- **`scripts/outcome-git.sh`: the git outcome questions** (ROADMAP.md Phase 22, moved from its
  "Ask git the outcome questions" item). For each closed task, or one `--slug`, it prints one
  tab-separated line: `reverted` (a later commit's message carries git revert's "This reverts
  commit <id>" for the task's landing commit or one it brought in, a merge's revert included),
  `refixed` (a later `fix:`/`fix(x)!:`/`hotfix:` commit, any case, touches a file the task
  changed, named with the commit), `clean`, `open` (the window has not closed by `--as-of`, so it
  is not clean), `unknown` (the task cannot be tied to its code) or `not-closed`. A task is tied
  to its commits by the commit on the ref's first-parent line that added its
  `.sparkle/completed/<slug>-closeout.md`: in the default collapsed routing that is the task's
  own merge or squash commit, and its files are what that commit changed outside `.sparkle/`.
  Split routing, a fast-forward or a rebase merge leave the close-out's commit with no code, and
  the task reads `unknown`. The window is `--days N` (default 14) after the landing day, judged
  against a required `--as-of <date>`; commits dated after it are not seen, and no clock is read.
  A report: exit 0 on any finding, 2 for bad usage or a repo or ref it cannot read.
  `tests/scripts/outcome-git.test.sh` (real repos, dated commits, a control for each rule);
  `tests/mutants/outcome-git.tsv`.
- **The plan view shows it: `scripts/scout-ready.sh --outcomes --as-of <date>`.** A twelfth
  column, opt-in the way `--checks` is: one `outcome-git.sh` run over the ref for every closed
  task, its result and detail in one column (`reverted — reverted by <commit> on <date>`,
  `refixed — <commit> on <date> "<subject>" touches <files>`, `clean — …`, `open — …`,
  `unknown — …`, `not-closed — …`), `-` without the flag, so the preflight's calls are
  unchanged. A task whose merge was reverted lost its close-out, so its row reads `ready`
  again; the column still shows `reverted` there. `--outcomes` without `--as-of`, `--as-of`
  without `--outcomes`, or a date `outcome-git.sh` refuses, exit 2. `/sparkle:go` passes
  `--outcomes --as-of "$(date -u +%F)"` beside `--checks` and shows each value as
  `outcome <slug>: <value>`, a fact for the human, not a step. Cases O1-O9 in
  `tests/scripts/scout-ready.test.sh`; eight more rows in `tests/mutants/outcome-git.tsv`.

- **`scripts/flake-scan.sh`.** It runs the Full Suite command from `.sparkle/standards.md` §
  Test Execution Strategy (the command `/sparkle:build` Step 7 runs) 5 times, from the repo root
  with no input, as one `bash -e` script. Exit code 0 is a pass, any other a fail. The reading is
  the smaller of the two counts: 5/0 and 0/5 are 0, 4/1 is 1, 3/2 is 2; target 0, lower is
  better. Five failures read 0, with a line saying the suite is red, not flaky. A run that does
  not finish within `--timeout` (1800 seconds a run by default) is stopped and the reading is
  `not covered`, as is a command that exits 126 or 127 (it could not be run), no `standards.md`,
  or a Full Suite block still at its placeholder. It prints one § 14 evidence line, which
  `scripts/readings-record.sh` stores unchanged, and never the suite's own output whole.
- **The nightly workflow runs it.** `scripts/quality-ci.sh`'s `scheduled_runner` table names it
  for `flake-detection`, so with the dimension on, `sparkle-quality-nightly.yml` gets a
  `scripts/flake-scan.sh` step and records its line. The command is read from the checkout when
  the step runs, not written into the file, so `--check`'s QC11 still compares the whole body.
  The nightly job runs no install step, so a command that needs `npm ci` or the like first fails
  every run there and reads 0, with the red-suite line saying so (design record § 51, not done).

- **The tech-debt trend, nightly** (ROADMAP.md Phase 87 Wave 3a). `scripts/lib/debt-trend.sh`,
  tech-debt-freshness's second checker, sourced by `scripts/dependency-audit.sh`. The debt count
  is `scripts/structure-scan.sh`'s own `TODO_MARKERS` plus `LARGE_FILES`; nothing counts a
  second way. It is compared with the stored tech-debt-freshness reading dated latest on or
  before `--as-of` minus 30 days that carries a debt count. With an `origin` remote the audit
  fetches `sparkle-readings` itself, since a CI checkout has one commit of one branch.
  Marc's two decisions: the same dimension (the registry stays at 53), and "shrinking" means no
  higher than about 30 days ago.
- **`--as-of <YYYY-MM-DD>` on `scripts/dependency-audit.sh`**, the day the trend counts back
  from. The generated nightly workflow passes the run's UTC date (`scripts/quality-ci.sh`'s new
  `runner_args`). With no `--as-of`, the trend half is not covered; no clock is read.
- **A counts field on a stored reading.** A `sparkle-readings` line may end with a fifth
  tab-separated field, `<key>=<n>` pairs (`debt=41 todo=38 large=3 behind=2`), the raw numbers a
  later run compares against. The checker prints them on a `<id> counts: ...` line and
  `scripts/readings-record.sh` stores them; `scripts/lib/readings.sh` defines and checks the
  shape. A line without counts reads as before, and the profile and `--verdict` read the
  evidence part only.

### Changed

- `commands/close.md` § Rule extraction, Reindex: a `_learned/` rule the index lists as `REJECTED`
  is reworded or dropped before the commit, because the hook refuses the commit otherwise.
  `commands/rules-index.md` says the index rebuild alone does not stop a commit.
  `docs/technical-guide.md`'s gate table and `CLAUDE.md`'s tree list the hook.

- **The full-read count line names its ecosystems.** `scripts/licence-scan.sh`'s last line on a
  full read is now `licence: <N> violation(s) among <M> component(s) — read: <ecosystems>`: every
  ecosystem read, by its id in `context/ignite/sbom-init.md`'s table, in the table's order,
  `, ` between them (`read: node, dotnet`). The partial-read `not covered` line is unchanged.
- **The evidence line carries the list.** `scripts/quality-evidence.sh` reads the count line only
  in that one form and writes the list into the evidence line's checker field:
  `licence-compliance | enforce | scripts/licence-scan.sh — read: node, dotnet | 0 | 0 | pass`.
  `--render` prints it in the trust package as it is; the profile reads only the measured value
  and the result, which do not change. A count line with no list, or a list that is not ids
  joined by `, `, reads `not covered`, never a pass. Six new cases in
  `tests/scripts/licence-scan.test.sh`, and four existing ones now check the exact line;
  `tests/mutants/licence-ecosystems-line.tsv`.

- **The registry's `flake-detection` entry** names `scripts/flake-scan.sh` as its checker, a
  standard that states the 5 runs and the exit-code rule, and unit `count`, threshold `0`,
  direction `lower`. It stays `off` by default and `nightly`. `--propose` still does not
  recommend it: it has no per-phase reading, so it is listed as not yet checkable. QT11 now lets
  a project enforce it once the generated nightly file runs it.

- **tech-debt-freshness's line covers both halves.** Measured is the packages a major version
  behind plus the debt items added since the old reading (0 when the count fell or held), so
  with the default threshold 0 a package behind, or any new debt, misses; shrinking debt never
  offsets a package behind. Either half not covered makes the line not covered, naming each
  reason. The debt is counted before OSV-Scanner runs, so a night that cannot read the
  dependencies still stores the count. The registry entry lists both checkers, its standard
  names the trend, and `default_mode` stays `off`.
- The nightly workflow's audit step now reads
  `dependency-audit.sh --as-of "$(date -u +%Y-%m-%d)" .`. A nightly file written by an earlier
  release already fails `quality-ci.sh --check` on its pin (QC9) until the generator is run
  again; running it picks up the new step too.

- **Every hook test now runs on Windows on each pull request.** The first full Windows run
  (2026-11-08, run 42479539292) passed in all four shards, 17 to 28 minutes each, against the
  3 hours the suite takes on a developer's machine. It timed the three hook test files the subset
  had left out: `dispatch-record` 0.9 minutes, `secrets-scan-guard` 1.6 and
  `protected-branch-guard` 2.5 (over 10 minutes locally, which is why it was left out). All three
  join the subset, about 5 more minutes a pull request. A hook runs inside every session, on the tool calls it watches, so a
  Windows break in one breaks every session that uses it. Phase 104 is done: the subset passed its first
  runs, and so did the full run. CI only; no shipped file changes.

### Fixed

- **G16 reads `quality.md` from `origin/HEAD`.** `scripts/scout-graph-check.sh` G16 checked
  `<root>/.sparkle/quality.md`, the working tree's copy, so a branch was checked against its own
  edit. It now writes the `.sparkle/quality.md` on `origin/HEAD` to a temp file, through
  `mb_base_quality` (`scripts/lib/metadata-branch.sh`), the reader commit-guard C7 and the
  standards report check already use, and checks that. No `quality.md` on `origin/HEAD` is
  nothing to check. No `origin` remote reads the working tree's file, as C7 does. An `origin`
  remote with no `origin/HEAD` is exit 2 with `git remote set-head origin --auto`, as G8 is. A new
  `quality` line says which copy was checked. The temp file is removed on exit.

### Removed

- **`scout-graph-check.sh --quality`.** It let a caller point G16 at any file, the same hole as
  the `--config` flag § 39 removed. No command or context file passed it; only tests did. It is
  now an unknown flag (exit 2).

### Notes

- What was on disk before the fix: `commands/close.md` § Rule extraction writes the rules, then
  § Reindex runs `/sparkle:rules-index`; `scripts/rules-index.sh:118-123` records a rejected rule
  and keeps going, and exits 0 with rejections (its header, lines 24-25). Close then commits the
  `_learned/` files (§ The close-out, the collapsed and split commits). No script ran over that
  commit: close never runs `scripts/commit-guard.sh`, and neither hook read rule content.
- My call; flagged: a hook, not a new `scripts/commit-guard.sh` check. Close never runs
  commit-guard, and running it there would trip C6 (no agent dispatches in a close), so a check
  there would need a flag to skip C6, which the no-override rule forbids. A hook is the one place
  every commit Claude makes passes through.
- My call; flagged: the hook also blocks on an unsafe rule that is in the working tree but not
  staged. `git commit -a`, a commit naming paths and `git add x && git commit` take working-tree
  content the index does not hold yet when the hook runs; scanning the working tree too covers all
  three without reading the command's shape, at the cost of blocking an unrelated commit while an
  unsafe rule sits uncommitted.
- My call; flagged: only `_learned/` rules, not the hand-written rules beside them. The item is
  about what `/sparkle:close` writes; a person's own rule file is theirs to commit, and the index
  still leaves an unsafe one out.
- Not covered: a commit made outside Claude Code, and commits that `git merge`, `cherry-pick` or
  `rebase` create (their rule files were committed once already).

## [19.23.1] - 2026-11-08

### Fixed

- **`/sparkle:go` showed a merged PR's checks as if they were the task's.** `scout-ready.sh
  --checks` asked `gh pr checks <branch>`. For a branch with no open PR, gh falls back to the
  newest closed or merged one (its finder sorts open PRs first, then takes the first match:
  `pkg/cmd/pr/shared/finder.go` in cli/cli v2.86.0), so a reused task branch showed that old PR's
  `passing` or `failing`. Confirmed against this repository: `gh pr checks` on the branch of
  merged PR #293 printed its checks. The plan view now finds the PR first (`gh pr view <branch>
  --json number,state`), reads checks only for an open one, by number, and shows `-` for a closed
  or merged one. One more gh call per in-progress task, still only with `--checks`. Four new cases in
  `tests/scripts/scout-ready.test.sh` (K4b, K6b, and K1 now checks both calls);
  `tests/mutants/pr-check-state.tsv` gains four rows. ROADMAP.md Phase 93.

## [19.23.0] - 2026-11-07

One release for a day of quality-programme work. The checks that judge a change now read the
base branch's rules, not the change's own copy (bug hunt 2026-11-07). Four more quality
dimensions get a script reading instead of a model's word: licence compliance across every
ecosystem in the repo, one SBOM per folder; documentation accuracy; and, on API work, Spectral's
lint and oasdiff's breaking changes. Nightly and weekly readings get a home, the
`sparkle-readings` branch, so scheduled dimensions can be enforced. `/sparkle:go` shows a task's
PR checks, the PR body check proves a learned-rule change was reviewed, the reflection and capture
lose sections nothing read, and two doc-drift checks join CI. Design record §§ 42-46.

### Added

- **One SBOM per ecosystem, and per folder.** `context/ignite/sbom-init.md`'s table gives each
  row an ecosystem id (`node`, `dotnet`, …), and `scripts/lib/licence.sh` reads it.
  `scripts/licence-scan.sh` reads one SBOM per folder that holds a manifest of an ecosystem the
  repo holds (tracked, or untracked and not ignored), built by that ecosystem's tool in that
  folder: `.sparkle/.local/licence/<ecosystem>.cdx.json` for the repo root,
  `.sparkle/.local/licence/<ecosystem>/<folder>.cdx.json` for any other folder (`node/e2e.cdx.json`),
  and for .NET `.sparkle/.local/licence/dotnet/<project path>.cdx.json` for each project file and
  `packages.config`. So an npm workspace, a Vue app beside an `e2e/package.json`, or a
  `docs/requirements.txt` beside a root `pyproject.toml` is read in full. A component found in
  two SBOMs of one ecosystem counts once, whether or not a workspace root's SBOM lists its
  members' packages. A `read: <ecosystem> — …` line per ecosystem says what was read, and from
  how many SBOMs.
- **`licence-scan.sh --sources`** lists the SBOMs a repo needs, one `build:` line each, and
  one `cannot build:` line per ecosystem none can be built for. `--needs-sbom` prints the same
  lines, with paths, after its `sbom: needed` line.
- **A Bun row** in the table, with no tool: `bun.lock` and `bun.lockb` are dependency files, and
  the reading names Bun `not covered`.
- **`tests/mutants/multi-sbom.tsv`**: 32 breaks, each proven by
  `tests/scripts/licence-scan.test.sh`.

- **`scripts/pr-body-guard.sh` B5: a learned-rule merge, expiry or prune needs the review
  line.** `commands/close.md` § Rule extraction already said such a PR must carry a
  `REVIEW: mutating change` line; nothing checked it. B5 reads the branch's diff of
  `.sparkle/agent-rules/_learned/` against the base and fails the body when a rule file was
  deleted or renamed, `superseded_by` was set or changed, a line of a rule's body is gone (an
  expired or pruned bullet), or a frontmatter line changed other than `derived_from`,
  `evidence_count`, `last_validated`, `priority`, `kind` and `kind_reason` — and no line of the
  visible body starts `REVIEW: mutating change`. A line inside an HTML comment does not count. A
  new rule, or new evidence on one, needs no line: nothing a reviewer approved is lost, and a line
  asked of nearly every close would teach reviewers to skip it. A diff it cannot read stops the
  gate (exit 2) rather than passing unread. It runs wherever the guard runs (`/sparkle:close`
  5A.3b and this repo's `pr-body` workflow); the rolling admin PR, which carries the rule edits
  when `pr_target` is not the metadata branch, is not run through the guard, so its line is still
  unchecked, and the `sparkle:learning-consolidation` label is not checked anywhere. Cases in
  `tests/scripts/pr-body-guard.test.sh`; `tests/mutants/pr-body-guard.tsv`.

- **`scripts/doc-accuracy.sh`** (ROADMAP.md Phase 87 Wave 4; docs/quality-programme-design.md
  § 44). The project-side twin of `scripts/reference-guard.sh`. It reads Markdown links and
  images, reference definitions, anchors (GitHub's heading rule, HTML `id=`/`name=`), code spans
  that are one path, and commands (`npm run`, `pnpm run`, `bash`, `sh`, `python`, `node`, `./x`)
  in code spans and shell fenced blocks. A doc the change edited is checked whole; a doc it did
  not touch only for references that resolved at the base and do not now, so an old break is not
  blamed on this change. External URLs are never fetched: they are listed as not checked. A link
  it cannot classify counts as unresolved; a doc it cannot read, a bad base or no jq gives
  `docs: not covered`. `--base <rev>` measures a per-PR run from the PR's base.
  `tests/scripts/doc-accuracy.test.sh`; `tests/mutants/doc-accuracy.tsv`.

- **`scripts/api-spec-lint.sh`: interoperability's reading** (ROADMAP.md Phase 91;
  `docs/quality-programme-design.md` § 45). On a phase `scripts/api-surface.sh` calls API work, it
  runs `spectral lint --ruleset <the project's .spectral.yaml> --format text --quiet
  --fail-severity error` over every OpenAPI document in the repository, found by its root
  `openapi`/`swagger` field rather than its name, and counts the `error` results. Off or n/a, or
  no API surface, reads `skipped`; no document, no ruleset, no `spectral`, a run that failed, or an
  exit code that disagrees with the count reads `not covered — <why>`.
- **`scripts/api-breaking.sh`: api-compatibility's reading.** oasdiff compares each OpenAPI
  document the phase changed with HEAD's (`oasdiff breaking HEAD:<path> <path>`) and the reading is
  the ERR-level count. A new or unchanged document is `skipped`; a deleted one is `not covered`.
- **`templates/spectral-template.yaml`: the ten API design rules as a Spectral ruleset.** It
  extends `spectral:oas` and adds nine `sparkle-*` rules: kebab-case paths, a version in the server
  URL or path, a 4xx on every operation, a page parameter on list GETs, schemas on every body, and,
  as warnings because they rest on a judgment, a `429` on writes, an `Idempotency-Key` on POSTs and
  bounds on string inputs. Every rule was run with Spectral 6.17.0 against a document that breaks
  it and one that does not. `/sparkle:ignite` offers it as `.spectral.yaml` when interoperability
  is on (`context/ignite/quality-topology.md` § 3b); then the project owns it.
- **The API steps in the generated CI.** `scripts/quality-ci.sh` adds `api-spec-lint` (Spectral
  pinned at 6.17.0, through npx) and `api-breaking` (oasdiff v1.34.1 against the base branch,
  failing on ERR) to `project-checks` when either dimension is on; advise adds
  `continue-on-error: true`. New check **QC10** fails `--check` when the documents or the ruleset on
  disk differ from the ones the file was written for.
- **Build Step 7.4d** runs both scripts after build and lint; the verifier returns `api-lint:` and
  `api-break:` lines, report-only. `scripts/quality-evidence.sh` runs them again at Step 10 for the
  two evidence lines.
- **`context/api-rest-requirements.md` § API Design Rules**: the ten rules, what the linter reads of
  each, and the half no linter can read (which operations are sensitive or critical, the status
  codes the code must return, server-side validation). **§ OpenAPI documents per stack**: how .NET,
  FastAPI and NestJS produce a document a script can read, with their docs.
- `tests/scripts/api-spec-lint.test.sh` and `tests/mutants/api-spec-lint.tsv`.

- **Scheduled readings get a home: the `sparkle-readings` branch.** A nightly or weekly quality
  reading (today supply-chain and tech-debt-freshness, from `scripts/dependency-audit.sh`) was
  printed and thrown away, so the profile drew those dimensions hollow forever and QT11 refused
  `enforce` on them. Now `scripts/quality-ci.sh` also writes `sparkle-quality-nightly.yml` (and
  `-weekly.yml` when a dimension runs weekly): on a schedule and by hand, it runs the audit, then
  the new `scripts/readings-record.sh`, which appends one line per dimension to
  `readings/<id>.tsv` on an orphan, unprotected, append-only branch and pushes it. A line is
  `<date> TAB <run id> TAB <commit> TAB <evidence line>`. A refused push is fetched and appended
  again (5 tries); there is no `concurrency` group, which would cancel a queued run. The workflow's
  one permission is `contents: write`. It never touches a protected branch. The line format and
  the branch name live in `scripts/lib/readings.sh`. `docs/quality-programme-design.md` § 46.
- **How old a scheduled reading may be, in the registry.** `context/quality-registry.yaml` gains a
  `stale_after:` block: nightly 2 days, weekly 14 days, release 2 releases (defined, not yet
  judged). The same for every project; `scripts/quality-registry-check.sh` Q10 checks it.
- **`--check` covers the scheduled files.** QC11 compares a scheduled file's whole body with what
  this Sparkle writes; QC1 reports a scheduled file that is missing or that nothing asks for; QC2
  to QC4 and QC9 run over it as over the per-pr file.
- `tests/scripts/readings-record.test.sh` and `tests/scripts/readings-branch.test.sh`, in real
  repos with a bare origin and a control per case, including a push race through a pre-push
  hook; `tests/mutants/readings-branch.tsv` breaks each rule.

- **`/sparkle:go` shows whether an in-progress task's pull request checks pass.** Until now
  Sparkle's last act on a task was opening the PR, and what CI said afterwards was read by a
  human on GitHub. `scripts/scout-ready.sh --checks` adds an eleventh column to an in-progress
  row from one `gh pr checks <branch> --json name,bucket` call: `passing`, `failing: <names>`
  (a cancelled check counts as failing, marked "(cancelled)"), `pending`, or
  `unknown — <why>`. A skipped check counts for nothing either way (GitHub treats `skipped` as
  a successful status), so checks that were all skipped read unknown, not passing. It fails
  closed: no `gh`, not logged in (gh's exit 4), no checks, a bucket it does not know, or any
  gh error reads `unknown`, never `passing`; no remote or no PR for the branch reads `-`.
  `/sparkle:go` passes `--checks` and prints `checks: <value>` under the task's row and in
  the in-flight list. Read-only: no repair, no polling. 19 cases in
  `tests/scripts/scout-ready.test.sh` run against a stub `gh`; mutant rows in
  `tests/mutants/pr-check-state.tsv`. ROADMAP.md Phase 93, its first item.

- **`scripts/version-stamp-check.sh`** (ROADMAP.md Phase 94). V1 fails when a doc's stamp, the
  word `Covers` followed by `Sparkle` and a version number, names a version other than
  `.claude-plugin/plugin.json`'s. It reads every tracked `.md` and `.html` file in one `git grep`,
  except `CHANGELOG.md` and `ROADMAP.md`, which name past versions on purpose; a dated record that
  says "against Sparkle 9.3.0" carries no stamp and is left alone. It runs on every pull request
  through `tests/scripts/version-stamp-check.test.sh`'s real-repo case. On a pull request that
  leaves the version alone it can only fail on a stamp that pull request wrote; on one that moves
  the version, every release, it fails until the stamps move too. A version-change-only trigger
  would need the base branch's `plugin.json` in CI and would pass a stale stamp everywhere else.
  CLAUDE.md § Updating the Plugin says so. `tests/mutants/docs-drift.tsv` holds its breaks.

- **Tests run on Windows in CI.** Until now CI ran only on Linux, which is how 25 Windows
  failures once piled up unseen (6.0.4). A new `.github/workflows/tests-windows.yml` runs on
  `windows-latest`, under Git for Windows' bash. Every pull request runs a subset: the test
  harness, two hook test files, the three test files whose shipped code broke on Windows
  before, and pytest (about 11 minutes locally). The whole suite, about 3 hours under Git Bash, runs on Windows only when started by
  hand (`gh workflow run tests-windows.yml`), split into four jobs that run at once; no
  schedule, because Windows minutes cost more than Linux ones on a private repository. A
  separate file from `tests.yml`, so the full run does not re-run the Linux jobs and the
  Windows workflow can be switched off on its own. `tests/README.md` § Platforms says what
  each covers. CI only; no shipped file changes. ROADMAP.md Phase 104.

### Changed

- **A pull request is judged by its base branch's quality rules (BUG-271).** The CI verdict
  (`scripts/quality-ci-verdict.sh`) ran `quality-profile.sh --verdict` in the pull request's own
  checkout, so it read the pull request's `.sparkle/quality.md`. A pull request that set the 14
  enforced dimensions to `advise` passed the verdict even with a failing code-security reading on
  the metadata branch. The step now reads the base branch's `quality.md` (the registry defaults
  when it has none), says which it read, and passes it as `--quality`. An edit to `quality.md`
  takes effect from the next pull request, once it is merged. `docs/quality-programme-design.md`
  § 42.
- **Which lenses commit-guard C7 owes comes from `origin/HEAD`'s `quality.md` (CR-1).** C7 and
  `scripts/standards-report-check.sh` ran the lens loader over the working tree's `quality.md`, so
  a phase that set `code-security: off` in its own copy before the standards dispatch owed one lens
  fewer, and C7 agreed. Both now read `origin/HEAD`'s copy, as the context budgets are read (§ 39).
  A project with no `origin` remote reads its working tree's, as before. With an `origin` remote
  but no `origin/HEAD`, C7 and SR1 fail and give the fix, `git remote set-head origin --auto`.
- **On a protected branch, `git pull` of any other branch is blocked (BUG-277).**
  `hooks/protected-branch-guard.sh` blocked `git merge --ff-only feature/x` on `main`, but for a
  pull it only asked whether a merge commit could be made. So `git pull --ff-only origin
  feature/x`, `git pull --rebase origin feature/x`, or a plain `git pull origin feature/x` that
  fast-forwards landed feature/x's commits on protected `main`. A pull that names a branch other
  than the current one (or its upstream's) is now judged like the merge it runs. "Get latest" still
  works: `git pull`, `git pull --ff-only`, `git pull origin main` while on `main`, and Sparkle's own
  `git pull --rebase origin <branch>` recovery all pull their own branch. `context/branch-routing.md`
  states the rule.

- **A partial read is `not covered` for the whole repo.** The last line names each ecosystem not
  and folder not read and why (no tool, lockfiles with no manifest, a missing, stale or
  non-CycloneDX SBOM for any one folder, SBOMs with no component), then what was read: `licence: not covered — bun: …; read node: 0
  violation(s) among 12 component(s)`. A full read keeps `licence: <N> violation(s) among <M>
  component(s)`.
- **Every SBOM is rebuilt at each dependency change**, and each must be newer than every changed
  dependency file of any ecosystem, so one left from an earlier run is never read as current.
  `build-verifier-agent` builds every `build:` line and reports `not generated — <ecosystem>
  <folder or file>: <why>` for each it could not (Step 7.4b).
- **.NET builds one SBOM per project file and per `packages.config`**, not from a solution, so
  several solutions at the root no longer stop the SBOM (`not generated — several solution
  files` is gone), and a project in no solution is still read. `-rs` is no longer passed.
- **A change to `bun.lock` alone is a dependency change**, and reads `not covered`, where it read
  `skipped — no dependency change` (§ 40 D2).
- **An ecosystem whose manifests sit in more than one folder is read from one SBOM per
  folder** (an npm workspace, a Maven multi-module build), where one folder's SBOM used to pass
  for all of them. A lockfile in a folder with no manifest of its ecosystem gets no SBOM of its
  own, but its change still needs every SBOM rebuilt; a manifest in an ignored or deleted folder
  gets none, and an SBOM left over from it is not read.
- **Ignite's Learner Loop asks no primary manifest.** It builds every SBOM `--sources` lists into
  `.sparkle/.local/learning/sbom/` and pools their direct components into the skill map;
  `context/ignite/refresh.md` regenerates them the same way.

- **The reflection's Sparkle Corrections and the capture's guardrail section keep the judgment
  and drop the listing.** One row per cause — route, file and section, root cause, correction —
  citing the Guard & Recovery Log entries it explains in brackets instead of restating them,
  because `scripts/sparkle-findings.sh` lists every entry from the record at close. The capture's
  heading is now `### Sparkle Corrections`. The section no longer claims `/sparkle:close` acts on
  it; a human reads it in the PR. ROADMAP.md Phase 55's "retire what the script now covers" is
  done.
- **ROADMAP.md Phase 66 names what exists.** The human-load ledger read a `## Workflow
  Provenance` section nothing has written since 11.0.0, and said the Guard & Recovery Log lives
  in the reflection agent; it now reads the Trust Ledger's `phase_gate` entries and the Guard &
  Recovery Log (`commands/build.md`), and says the clean-tree and `gh` halts need a record first.
  "Per archived task" is "per closed task", "interruption recovery" (removed in Phase 97) is the
  plan view, and the workflow graph it disclaimed a dependency on is gone. Its two satisfaction
  items are one: bring the question back with the script that reads it.
- **Counts and claims that disagreed with the code.** `CLAUDE.md` § Claude Code Coupling and
  `docs/guiding-principles.md` Lens 3 now give today's count of `${CLAUDE_PLUGIN_ROOT}`, each
  over the scope it names. `README.md` said the standards checker "can read but not edit"; it
  has no Edit or Write tool, but its Bash can write, so the README says that.
  `context/verify/capture.md` named `e2e.md` Step 8 as its caller; it is Step 9.

- **documentation-accuracy's evidence line is the script's count**, run by
  `scripts/quality-evidence.sh` (`docs_reading`), not the lens's value on the standards report.
  Its skipped and not-covered lines are copied; an exit code that disagrees with the count is not
  covered. A dropped standards step does not skip it. The registry lists the script beside the
  lens and moves `evidence` to `tier0`; `tests/quality/default-gates.tsv` pins it. The lens keeps
  what a script cannot judge, whether the docs say what the code does (API work), and says how
  the two halves split. Citation staleness (Phase 82), API spec against code (Phase 91) and the
  "covers X.Y.Z" stamp stay on the roadmap.
- `tests/mutants/api-llm-lenses.tsv`, `code-quality-lenses.tsv` and `structure-readings.tsv` quote
  the lens case lists without documentation-accuracy; `da-field-unread` is gone.

- **interoperability and api-compatibility have checkers**, a count unit, threshold `0` and a
  per-phase cadence (they were per-pr with none), so `--propose` recommends both for an API.
- **The probe no longer lists an OpenAPI document as covering api-compatibility.** It would have
  kept ignite from proposing the dimension for exactly the projects that can be checked. The
  `surface: api` line stays.
- `ROADMAP.md` Phase 91 keeps only the spec-versus-code drift test (no deterministic tool for the
  three supported stacks without running the service) and the OpenLint decision.

- **The profile reads scheduled readings, against a date you pass.** `scripts/quality-profile.sh`
  reads a chosen nightly or weekly dimension from `sparkle-readings` and judges its age against
  `--as-of <YYYY-MM-DD>`, which is required whenever such a dimension is chosen and is printed in
  the output: never the commit date, never a clock, so the same inputs give the same bytes. No
  branch, no reading or a stale one is hollow, with the reason; lines after `--as-of` are left
  out, so a past verdict can be replayed. A reading on the branch counts as "measured" for the
  verdict.
- **The CI verdict passes the run's date.** `scripts/quality-ci-verdict.sh` requires `--as-of` and
  prints it; the generated step passes `"$(date -u +%Y-%m-%d)"`, the runner's UTC date, never the
  pull request's head commit date. QC8 checks the step passes it. `/sparkle:go status`, the trust
  package and ignite's first profile pass today's UTC date the same way. A project's per-pr file
  needs `scripts/quality-ci.sh` run again.
- **QT11 narrows.** `enforce` on a nightly, weekly or release dimension is allowed once the
  generated scheduled workflow that runs it exists and `scripts/quality-ci.sh --check` passes;
  otherwise QT11 still refuses and says which of those is missing. `advise` is always allowed.
  `quality-topology-check.sh --ci-rows` gives `quality-ci.sh` the rows without QT11, which is
  what lets it write the file QT11 waits for.
- `docs/quality-programme-design.md` § 9 now says scheduled readings live on `sparkle-readings`,
  not in a file on the metadata branch. `context/branch-routing.md` lists the branch.

- **`scripts/scout-ready.sh` rows have an eleventh column**, `-` unless `--checks` is passed
  and the task is in progress. The flag is opt-in because it goes to the network once per
  in-progress task; the plan view's other callers (discovery, in every command's preflight)
  do not pass it and stay offline. Columns are only ever appended, so readers of the first ten
  are unchanged.

- **`scripts/command-table-check.sh` checks three tables, not one** (ROADMAP.md Phase 94):
  CLAUDE.md's, README.md's and `templates/CLAUDE-template.md`'s, each with the same T1 (a row per
  command, every row a real command) and T2 (Purpose equal to the command's `description:`). Rows
  are split into cells, so the template's two-column table compares the same way. A subcommand
  row such as `/sparkle:ignite e2e` needs only its command's file, since a subcommand has no
  frontmatter. The tables are checked rather than generated: each one carries what no frontmatter
  holds (README's Tasks column, the subcommand rows, its own order), so a generator would have to
  read those back out of the table it rewrites. All three agreed with the commands already.
  Failure lines now name the file. `tests/mutants/docs-drift.tsv` holds the new breaks;
  `tests/mutants/command-table.tsv`'s CRLF row follows the changed line.
- **Command and agent counts are dropped from prose a script could count.** The technical guide
  ("`research` owns 10 agents, `c4` owns 9", "6 of 15 commands", "the nine that do"), the guiding
  principles ("all 35 agents") and CLAUDE.md's tree ("five commands" load the glossary loader).
  The README's quality counts (53 dimensions, nine families, 14 enforced and 3 advised) stay: they
  are right today and come from `context/quality-registry.yaml`, which this change does not touch.

### Fixed

- **`--git-dir`, `--work-tree` and `GIT_DIR=` no longer get past both git hooks (BUG-273).** The
  hooks worked out which repository a command acts on from the directory and `-C`, and skipped
  `--git-dir` and `--work-tree`. From a feature worktree,
  `git --git-dir=<main>/.git --work-tree=<main> commit` (or `GIT_DIR=<main>/.git git commit`, or
  `env GIT_DIR=...`) was judged on the feature branch and allowed while the commit landed on
  protected `main`, and the secrets scan read the wrong index, so a staged credential was committed
  unread. `hooks/lib/hook-common.sh` now reads all three spellings (a flag wins over the variable, a
  relative path resolves against `-C`, as git does) and runs each hook's check with `GIT_DIR` and
  `GIT_WORK_TREE` set to that repository. A path that does not exist is judged where the command
  runs, as before.
- **`git add <file> && git commit` no longer commits a credential unread (BUG-276).** The secrets
  hook runs before the whole command, so for a plain `git commit` it scanned only what was already
  staged, and the `git add` in front had not run yet. A key in `leak.txt` went straight into
  history with `git add leak.txt && git commit -m x`, the shape Sparkle's own instructions use. When
  a `git add` or `git stage` in the same command feeds the commit (same repository), the hook now
  also scans the unstaged changes and every untracked file that is not ignored, the superset `-a`
  already got.
- **A finding heading of another shape no longer hides from the standards report check
  (BUG-274).** `scripts/standards-report-check.sh` treated a line as a finding only if it began
  `### Blocker`, `### Major` or `### Minor`. A report that filed `#### Blocker · code-security · …`
  (the depth the agent file drew its severities at) or `### Critical · code-security · …` and wrote
  `code_security: pass` passed, and commit-guard C8 with it. Any heading from `##` to `######`
  whose first word is a severity, or that carries ` · ` with a Critical/High/Medium/Low first word
  or a lens, `agent-rules` or `other` as its tag, now has to be the strict shape (SR3).
  `agents/build-standards-agent.md` Step 3 no longer draws severities as headings.
- **A model's `skipped` line no longer turns off enforced quality checks (BUG-270).**
  `scripts/quality-evidence.sh` took a task file's `- standards: skipped — <any words>` at its
  word and wrote every dimension that step measures as `skipped`, which the profile and the CI
  verdict pass over. The drop now counts only where Scout's approved graph dropped the step (or
  `build`), read the way commit-guard C6 reads it (the new `ag_excused` in
  `scripts/lib/approved-graph.sh`, which C6 now calls too). Otherwise the dimensions read
  `not covered — <step> was not run and Scout did not drop it`, and the model's reason is not
  copied. `context/task-quality-steps.md` says so.
- **A phase commit can no longer switch off its own C6, C7 and C8 (BUG-275).**
  `scripts/commit-guard.sh` decided whether a task was a spec task from the working tree's task file
  alone, and ran the no-spec checks only if the commit under check still had its task file. A phase
  commit that renamed `## Implementation Roadmap`, or deleted its own task file, printed
  `VERDICT: PASS` with no dispatch on record. The task file is now also read from the commit's first
  parent, which the phase did not write.
- **Vue and `.mts`/`.cts` files are measured for size (BUG-272).** `scripts/structure-scan.sh`
  measured only a fixed list of extensions, without `.vue`, `.mts` or `.cts`, so a Vue component
  grown past the 500-line limit read as met for readability-complexity. They are in the list now.

- **The count of nightly dimensions.** ROADMAP.md said 28 dimensions have a CI cadence, 5 of them
  nightly; the registry has 27, 4 nightly, since licence-compliance moved to per-phase (§ 31).
  The registry was right; `docs/quality-programme-design.md` § 17 carries a note.

- **Two version stamps were 19.5.0** while the plugin was at 19.22.0: the Story Complete guide's
  `Covers` line and the field guide's footer. Both name 19.29.0; the footer gains the word
  `Covers` so the check can see it. The number moved; neither guide was re-read against the
  release.
- **CLAUDE.md's tree said five commands load the glossary loader;** six do (`brainstorm`, `build`,
  `design`, `roadmap`, `spec`, `task`). The count is gone rather than corrected.
- **README.md's "Adding Commands" step 5 stopped mid-sentence.** It now names all three tables.

### Removed

- **`.sparkle/.local/licence/sbom.cdx.json`** is no longer read; each ecosystem has its own file.
- **`tests/mutants/dotnet-sbom.tsv`'s `bun-lock-counted` row**, whose rule (Bun's lockfile is
  not a dependency file) is reversed on purpose.

- **The reflection's ecosystem rating (its "Dimension 2").** Tool-call tallies, subagent and
  command-workflow ratings, context-file and organization reviews, "Suggested Improvements to
  Claude Code System", "For Claude Code Workflow" and "Overall Workflow Effectiveness", from
  `agents/reflection-agent.md`, `commands/reflect.md` (its rules, prompt, commit message and
  report) and `context/stages/reflection.md`. Nothing read any of it (ROADMAP.md Phase 55:
  it "flows nowhere"); what Sparkle did on a task is now listed from records by
  `scripts/sparkle-findings.sh`. Session logs stay an input, for what went wrong and how it was
  recovered. Phase 55's "promote the reflection's ecosystem dimension" item is dropped with it.
- **The reflection's "Learned Rules Applied" section.** It said `/sparkle:close` used it to
  update `evidence_count` and `last_validated`; close never read it.
- **The capture's satisfaction question** (a 1-5 rating and where the task dragged), asked of
  the human at the end of every verify. Nothing read the answer. ROADMAP.md Phase 66 keeps the
  idea, to return with a reader.

## [19.22.0] - 2026-11-07

Every close now writes down what the task says about Sparkle itself, from records only: a guard
that failed, a fix loop, an agent dispatched again, a kept step with no agent on record, a Scout
miss, each line stamped with the Sparkle version. Until now every lesson landed in the project and
none in Sparkle. And learned rules are now sorted into "a script could decide this" and "this is
judgment", so the ones that should become checks can be found; the close-out counts them.

### Added

- **`scripts/sparkle-findings.sh`, and `.sparkle/completed/<slug>-sparkle-findings.md` at every
  close** (ROADMAP.md Phase 55). One line per finding, `- sparkle <version> | <step or file> |
  <kind> | <fact>`, the version read from the running plugin's `.claude-plugin/plugin.json`. It
  reads the task file's Guard & Recovery Log (only the phase, the commit-guard check ids and the
  ladder rung; the prose is not copied), the fix-loop iteration logs, the dispatch log (the four
  build workers dispatched more than once per phase built, the spec writer or reflection agent
  more than once; a quality step Scout's graph keeps with no dispatch on record), and
  `scripts/scout-misses.sh` on the close-out. A source it cannot read is listed under "Not
  checked", never read as "nothing found"; a task with no findings gets a `- none` line. The file
  is committed beside the close-out, so it reaches the metadata branch (Core State, like
  `completed/<slug>-closeout.md`); it is sent nowhere, and how it reaches this repo is still open.
  `.sparkle/reflection/` was not used because it is Work-Specific: when `pr_target` is not the
  metadata branch it would land on `pr_target` instead. Left out, because nothing records them:
  token use per agent, the exits of the guards other than commit-guard, why an agent ran again,
  and a step dropped late. `tests/scripts/sparkle-findings.test.sh`.
- **`scripts/learned-rules-ratio.sh` and the close-out's `- Learned rules:` line** (ROADMAP.md
  Phase 88). Active learned rules by `kind`, checks landed this task and rules retired for a
  check this task, counted from the rule files against the metadata branch. The last two read
  `superseded_by: check:<path>`, which no Sparkle step sets yet, so they are 0, and the line says
  so. `tests/scripts/learned-rules-ratio.test.sh`.
- **`kind: checkable | judgment` on learned rules** (ROADMAP.md Phase 88). `/sparkle:close` §
  Rule extraction sets it by the placement test, with a one-line `kind_reason` naming what a
  script would read for a `checkable` rule. A rule with no `kind` reads as `judgment`. It is set
  when the rule is written and again only when the rule's own text changes, never because
  `evidence_count` moved: decision D3, a default for Marc to confirm. Nothing else reads `kind`
  yet; the check proposal and retirement flow waits for a real corpus of rules.
- **`tests/mutants/rules-findings.tsv`**: 22 breaks of the two scripts and the shared reader.

### Changed

- **The reflection agent proposes a check before a prose edit** (ROADMAP.md Phase 88). When a
  guard FAIL's root cause is a missing or too-weak check, its Sparkle Corrections row takes the
  route `propose a check` (what it reads, what it fails on, this miss as the example), ahead of
  `edit a prose rule`. Report only: nothing writes the check. The capture's Guardrail Misses
  heading asks for the route too.
- **`scripts/capture-facts.sh` and `scripts/rules-index.sh` read through shared libraries.** The
  Trust Ledger, Guard & Recovery Log and fix-loop readers moved to `scripts/lib/task-records.sh`
  (shared with `sparkle-findings.sh`), and the frontmatter readers to
  `scripts/lib/rule-frontmatter.sh` (shared with `learned-rules-ratio.sh`), so no record is read
  two ways. Their output is unchanged. Three rows of `tests/mutants/bughunt-2026-11-06-c.tsv` now
  name the library.

## [19.21.0] - 2026-11-07

Sparkle now says plainly which stacks it supports: .NET/C#, TypeScript/JavaScript on Node and Bun
(Vue 3, Vite, Vitest, Playwright), and Python. The per-language tables keep their rows for other
stacks, marked not supported, and `/sparkle:ignite` says so once when a project's main language is
one of them. The supported stacks' gaps in those tables are filled, each with a link to the
tool's own docs.

### Added

- **A "supported stacks" statement.** `README.md` § Honest Limits names the three stacks and says
  the other rows are kept as a starting point, untested and never run on a real project. The same
  one-line note sits above every per-language table: the SBOM table, brownfield detection, Step 7's
  test, build, lint and E2E blocks, the C4 entity and term tables, affected-test selection, the
  mutation-tool table, `agents/c4-code-agent.md`'s include patterns, and a comment above
  `SDK_IMPORT` in `scripts/llm-surface.sh`.
- **Ignite's one-line warning.** `context/ignite/ignite-flow.md` § Finalize and Display Summary
  adds a line when the main language is not a supported stack: Sparkle runs, but its rows for that
  language are not supported.
- **.NET, Bun and Vue in Step 7.** Fallback test commands `bun test` and `dotnet test`; build rows
  for Vue 3 (`vite build`), Bun (`bun run build`) and .NET (`dotnet build`); lint rows for
  `vue-tsc --noEmit`, `dotnet format --verify-no-changes` and `ruff format --check`; `dotnet test`
  for Playwright for .NET E2E tests.
- **Affected-test rows** for Bun (`bun test ./<path>`), .NET (`dotnet test <project>` with
  `--filter`; a filter that matches nothing still exits 0) and Playwright (`--only-changed`).
  The Vitest row adds `--run`, since Vitest watches by default.
- **C# in C4 extraction.** `context/c4-term-extraction.md` gains a C# section (records, the
  `Async` suffix, minimal API and controller actions, `[Authorize]` roles and policies) and Vue
  rules (`defineEmits` events, Pinia store ids and actions). `context/c4-entity-extraction.md`
  gains EF Core's `modelBuilder.Entity<T>()`, `IEntityTypeConfiguration<T>`, `[Table]`, `[Key]` and
  `[NotMapped]`, and the Stateless state machine.
- **Mutation tools.** A Vue/Vitest row (Stryker's Vitest runner), a Bun row saying no Stryker
  runner covers `bun test`, and Stryker.NET's `--since:<committish>`.
- **LLM SDK patterns** in `scripts/llm-surface.sh`: C# `global using`, `using static` and alias
  forms, `Microsoft.Agents.AI`, `Amazon.BedrockRuntime` and `Amazon.BedrockAgentCore`; TypeScript
  `@aws-sdk/client-bedrock-agentcore` and `bedrock-agentcore`; Python `bedrock_agentcore` and
  `agent_framework`; the AgentCore data-plane host. AgentCore's control plane is left out on
  purpose. 30 new cases in `tests/scripts/llm-surface.test.sh` and 14 new rows in
  `tests/mutants/llm-surface.tsv`.

### Changed

- **`tests/mutants/llm-surface.tsv`'s `csharp-pattern-dropped` row** names text that still exists
  after the C# pattern grew its `global`, `static` and alias parts.
- **`agents/c4-code-agent.md`** reads a .NET package's version from its `.csproj`, or the nearest
  `Directory.Packages.props`, and skips `bin/` and `obj/`.
- **`templates/standards-template.md`** examples name `*Tests.cs`, xUnit, `bun test` and
  `dotnet test`.

- **SPIDR is Mike Cohn's: Spike, Paths, Interfaces, Data, Rules.**
  `docs/sparkle-and-story-complete-guide.md` defined it as "Performance, Interface, Data, Rules
  (and Split candidate)", copying Story Complete's gate, while `ROADMAP.md` Phase 10 already used
  Cohn's letters. Story Complete's gate now follows Cohn (its SPIDR gate spec 2.0: P is a story
  carrying more than one path through a fork, and the quantitative-rule check counts as R), and
  the guide's table, sample output and glossary row say the same. So does the Plausible fixture's
  README (marc-gardiner/story-complete#192). Docs only; no version bump.

### Fixed

- **Brownfield detection missed .NET and Vue code.** The commands in
  `context/ignite/brownfield-exploration.md` counted no `*.cs` or `*.vue` file and did count build
  output (ignite reuses the probe's count when it has one; the probe was fixed in 19.19.0). The
  count now adds both and skips `bin/`, `obj/` and `.venv/`; the manifest check
  adds `bun.lock` and finds `.sln`, `.slnx`, `.csproj`, `Directory.Packages.props` and
  `global.json` up to four folders down, as `templates/sparkle-probe.sh` has since 19.19.0. The
  explorer prompts name the .NET and Bun files, and the config check adds `eslint.config.*`,
  `vite.config.*`, `playwright.config.*` and `.editorconfig`.

## [19.20.0] - 2026-11-07

The evidence lines for the standards agent's lenses now come from the agent's own report, which
the hook keeps on disk, instead of a copy the build session typed into the Trust Ledger. The
numbers in the trust package and the sparkle profile for code-security, observability, the API
and LLM lenses and the code-quality lenses are now ones no model restated, and a report that
contradicts itself is no longer read at all. `docs/quality-programme-design.md` § 41.

### Added

- **`tests/scripts/quality-evidence-report.test.sh`**, the lens readings from a kept report in a
  real repo: the value read under its key, an old ledger copy ignored, only the last dispatch since
  HEAD, and each missing case. `tests/mutants/lens-values-from-report.tsv` breaks each rule.

### Changed

- **`scripts/quality-evidence.sh` reads each lens dimension from the kept standards report.** For
  code-security, observability, api-security, llm-security, functional-completeness, resource-use,
  fault-tolerance, operability, structure-drift, code-smells and documentation-accuracy, the value
  is the dimension's key on the `Lens results:` line (`code_security`, not the ledger's
  `security`) of the report `hooks/dispatch-record.sh` kept for the last standards dispatch since
  HEAD, found the way commit-guard C8 finds it, and only once `scripts/standards-report-check.sh`
  passes it. No dispatch, no kept report, a missing or empty one, a report the check fails (the
  line names its rules, such as `SR6 enforce`) or a check that cannot run reads `not covered —
  <why>`; a lens the loader skips still reads `skipped — <its reason>`; a lens the dispatch did not
  carry reads `not covered — lens not delivered to the agent`. A value that is not a reading under
  the evidence script's mode is `not covered`, never a refusal. Scout dropping the standards step
  still reads `skipped — standards dropped: <reason>`. naming-glossary, readability-complexity,
  licence-compliance, latency and diff-coverage keep their script readings.
- **The session copies no lens value.** Build Step 8a's ledger note, Step 10's block, the no-spec
  block (`context/task-quality-steps.md`) and the task template's standards line are
  `{rule_violations_fixed, deferred_upgrades, llm_surface}`. An old ledger that still carries the
  copied fields is not refused; they are not read.
- **observability's `n/a` reads `skipped — the change touches no service code`.** The report
  allows a bare `n/a` only, so an agent's own reason no longer reaches the line.
- **Mutant rows repointed.** Rows in `api-llm-lenses.tsv`, `code-quality-lenses.tsv`,
  `lens-applies.tsv`, `quality-evidence.tsv`, `standards-report.tsv` and `structure-readings.tsv`
  that broke the removed ledger reads now break the report reading, or the check's own rule where
  the refusal moved there; `structure-readings.tsv`'s `qe-agent-count-read` loses its put-line row,
  which the report reading no longer needs. `tests/scripts/quality-evidence.test.sh` delivers a
  report with every dispatch it logs; its n/a-for-a-loaded-lens case is now one case per lens,
  so a check that let one lens's `n/a` through would no longer hide behind the other's.
- **The lens files say where their value goes.** Eleven `context/lenses/*.md` files said the
  build session copies the `Lens results:` value into the Trust Ledger as `standards.<key>`; each
  now says `scripts/quality-evidence.sh` reads it from the report the hook keeps. CLAUDE.md's
  line for `quality-evidence.sh` says the same.

- `docs/quality-programme-design.md`: the .NET SBOM section, § 41 in 19.19.0, is now § 40, so
  the sections run in order with no gap. Its references in the code and docs moved with it.

### Fixed

- **`scripts/standards-report-check.sh` misread the report of a dispatch that carried no lens.**
  Such a dispatch logs an empty `lenses=` field, so the check's lens list was an empty file, and
  its awk told the two files apart with `FNR == NR`, which is then true for the report's lines
  too. The report was read as lens lines and the check failed it with "the report has no `Lens
  results:` line", whatever it said. Both two-file awks now test the file name; `Lens results:
  {}` passes, and a lens key or tag fails as for any lens not carried. A test in
  `tests/scripts/standards-report-check.test.sh` and a row in
  `tests/mutants/lens-values-from-report.tsv` cover it.

### Removed

- **The Trust Ledger's lens fields as a source.** `quality-evidence.sh` no longer reads
  `standards.security`, `observability`, `api_security`, `llm_security`,
  `functional_completeness`, `resource_use`, `fault_tolerance`, `operability`, `structure_drift`,
  `code_smells` or `documentation_accuracy`. ROADMAP.md Phase 87 Wave 3a's "Evidence lines read
  the lens values from the stored report" is done.

## [19.19.0] - 2026-11-07

licence-compliance can now get a reading on a .NET project. Sparkle's SBOM table gains a .NET row
using CycloneDX's .NET tool, so a change to a project file, a solution, the central package files
or a NuGet lockfile counts as a dependency change, the verifier builds the SBOM from the root
solution, and ignite recommends licence-compliance for a .NET repo. Bun stays uncovered: no tool
builds a CycloneDX SBOM from `bun.lock`. `docs/quality-programme-design.md` § 40.

### Added

- **A .NET row in `context/ignite/sbom-init.md`'s table.** Manifests `*.sln`, `*.slnx`,
  `*.csproj`, `*.fsproj`, `*.vbproj`, `Directory.Packages.props`, `Directory.Build.props`,
  `Directory.Build.targets` and `packages.config`; lockfiles `packages.lock.json` and
  `packages.*.lock.json`. The tool is `dotnet tool install --global CycloneDX`, run as
  `dotnet-CycloneDX <file> -o . -F Json -fn sbom.cdx.json` over the one solution file at the repo
  root, else the changed file's project with `-rs`. With several root solution files the verifier
  builds none, and the reading is `not covered`.
- **The probe lists .NET files.** `templates/sparkle-probe.sh`'s `ECOSYSTEM` section prints a
  `manifest:` line for each solution, project and central package file up to four folders deep,
  skipping `bin`, `obj`, `.git` and `node_modules`, so ignite's `dependencies` surface is detected
  on a .NET repo.
- **`licence_matches`** in `scripts/lib/licence.sh`: a table name with a `*` is a pattern over a
  file's own name.
- **Tests and mutants.** Five cases in `tests/scripts/licence-scan.test.sh` (a project file, the
  other .NET files, look-alikes that are not dependency files, Bun's lockfile, and the probe's
  lines against the table), and `tests/mutants/dotnet-sbom.tsv`, 26 breaks.

### Changed

- **`scripts/licence-scan.sh` matches dependency files through `licence_matches`** instead of an
  exact file-name lookup. The other rows' literal names match as before.
- **`context/ignite/sbom-init.md` says what it does not cover**: Bun, under the table.
- `tests/mutants/licence-scan.tsv`'s `any-file-is-a-dependency` row now breaks the new matching
  line.

### Fixed

- **The probe counted no C# or Vue source.** `templates/sparkle-probe.sh`'s `source_file_count`
  left out `.cs` and `.vue` files, so a C#-only repo read 0 and ignite classed it greenfield. It
  counts both now, and skips `bin/` and `obj/`. A case in `tests/templates/sparkle-probe.test.sh`
  and rows in `tests/mutants/dotnet-sbom.tsv`.

## [19.17.1] - 2026-11-07

A task branch can no longer raise its own context budget. Scout's gate read each model's budget
from the working tree's `sparkle-config.md`, so a branch that edited the file could pass a task
the project's budget refuses. It now reads the copy on the default branch (`origin/HEAD`), as the
metadata branch's name already is, and the close-out warning reads the same copy.
`docs/quality-programme-design.md` § 39.

### Added

- **`mb_budget` and `mb_origin_head` in `scripts/lib/metadata-branch.sh`.** `mb_budget` reads
  `context_budget_<model>` from origin/HEAD's `.sparkle/sparkle-config.md` and says where the
  value came from; `mb_origin_head` resolves origin/HEAD to a commit id, now shared with
  `mb_name`.
- **A `budgets` line in `scripts/scout-graph-check.sh`'s output**, on a pass and a fail: read from
  origin/HEAD, or the default and why.
- **`tests/mutants/budget-origin-head.tsv`**, breaking each new rule.

### Changed

- **`context/scout.md` S4 says what the gate's exit 2 means**: a setup problem the graph cannot
  fix, so print the line and stop; `git remote set-head origin --auto` is the human's to run.
- **`templates/sparkle-config-template.md` and the user guide** say the budgets are read from the
  default branch's copy, so a change counts once it is merged.

### Fixed

- **G8 read the budget from the commit under check.** It now reads origin/HEAD's config. No
  config there, no key, or no `origin` remote at all is the default, 400000; an `origin` remote
  with no `origin/HEAD` is exit 2 with the fix. `scripts/scout-misses.sh` reads the budget the
  same way, not from its `--ref`, so the warning and the gate still agree (BUG-202); with no
  `origin/HEAD` it says the budget was not checked, and why.

### Removed

- **`scout-graph-check.sh --config`.** Only tests passed it, and a caller handing it the working
  tree's file would reopen the hole. It is now an unknown flag.

## [19.17.0] - 2026-11-06

Two quality dimensions that change without a commit can now be read: whether a project's
dependencies have known vulnerabilities (supply-chain), and whether they are a major version or
more behind (tech-debt-freshness, its "are dependencies current" half). One OSV-Scanner run over
the project's lockfiles gives both readings, as evidence lines a script wrote, never a model.
Both are `nightly` and stay `off` by default, so an unmodified project sees no change; nothing
runs them on a schedule or stores their readings yet (Wave 3b item 1b), so they are run by hand
and can only be `advise`d. `docs/quality-programme-design.md` § 38.

### Added

- **`scripts/dependency-audit.sh`.** Runs `osv-scanner scan source --format json --all-packages
  -r <repo>` once (OSV-Scanner 2, which reads bun.lock, package-lock.json, pnpm-lock.yaml,
  yarn.lock, packages.lock.json, packages.config and deps.json itself) and prints, for each
  dimension that is on, its detail lines, a summary, and its evidence line in § 14's six-field
  shape. supply-chain counts the vulnerability groups whose `max_severity` is at or above the
  standard's `min-severity=` (high, CVSS 7.0, by default); a group with no CVSS score counts.
  A `.csproj` with no `packages.lock.json` or `packages.config`, or a `package.json` with no
  lockfile in its folder or above, reads `not covered`, with the fix
  (`RestorePackagesWithLockFile` for NuGet). Off or n/a runs nothing, so no package list leaves
  the machine until a project turns a dimension on.
- **`scripts/lib/deps-dev.sh`**, tech-debt-freshness's checker: asks deps.dev v3 GetPackage for
  each npm and NuGet package's default version and counts the packages whose major version is
  below it. Other ecosystems, versions that are not semver-shaped and packages deps.dev does not
  know are named as `not counted`, never counted; deps.dev unreachable is `not covered`.
- **QT11 in `scripts/quality-topology-check.sh`.** A dimension the registry runs nightly, weekly
  or at release cannot be enforced, whatever cadence `quality.md` gives it: with nowhere to keep a
  scheduled reading, the profile would count it hollow and `--verdict` would fail every run.
  `advise` is allowed. Wave 3b item 1b removes the rule when readings have a home.
- `tests/scripts/dependency-audit.test.sh`, with stubbed `osv-scanner` and `curl` (no network),
  and `tests/mutants/dependency-audit.tsv`, which breaks each rule above.

### Changed

- **`context/quality-registry.yaml`.** supply-chain names `scripts/dependency-audit.sh`, a pinned
  standard (OSV-Scanner 2, the CVSS v3.1 rating scale, `min-severity=high`), and a count against
  0; tech-debt-freshness names `scripts/lib/deps-dev.sh` and deps.dev v3, also a count against
  0. Both stay `off` and `nightly`; `--propose` still lists them as not yet checkable.
- `ROADMAP.md` Phase 87: the Wave 3a item keeps only the tech-debt trend, and Wave 3b item 1b's
  reopen condition is recorded as met.
- `tests/scripts/quality-profile.test.sh` D12 reads supply-chain's new threshold, 0.

## [19.16.0] - 2026-11-06

The structure scanner no longer prints a health score. ROADMAP.md Phase 87 rules out any
composite score, and a sum of five penalties could not say which of them moved. The futures ledger
still records each component in its own column and still fires on the four thresholds that read
one component each. `docs/quality-programme-design.md` § 33 D4.

### Changed

- **The futures ledger knows a scan output by `SCAN_DATE=`.** `scripts/futures-ledger.sh` refused a
  file with no `HEALTH=` line; it now refuses one with no `SCAN_DATE=` line, the first line of every
  snapshot `scripts/structure-scan.sh` prints. A `--per-file` output has none, so it is still
  refused. The append line no longer ends `(health=N)`, and `/sparkle:close`'s report line is the
  ledger's own count: `Futures ledger: [N] reading(s), [K] threshold(s) crossed`.
  `tests/scripts/futures-ledger.test.sh`.

- **Every text file is stored and checked out with LF.** `.gitattributes` gains
  `* text=auto eol=lf`; before, only `*.sh`, `*.py`, `*.awk`, `*.tsv` and `.shellcheckrc` were
  pinned, so Git for Windows' system-wide `core.autocrlf=true` checked Markdown out with CRLF.
  Rebases then conflicted on whole files, and a CRLF `CLAUDE.md` was once committed. Every
  file in the index was already LF: `git add --renormalize .` changes nothing else.

### Removed

- **The health score.** `scripts/structure-scan.sh` no longer prints `HEALTH=` or `PENALTIES=`, and
  the formula behind them is gone. `IMPORT_LIMIT` stays: the per-file mode counts against it.
  `tests/scripts/structure-scan.test.sh`.
- **The ledger's `Health` column and T4.** A new `.sparkle/futures-ledger.md` has the columns Large,
  MaxLines, MaxImports, Test%, TODOs and Hotspots. T4 fired when health fell 10 points across 5
  close-outs; nothing replaces it. T1, T2, T3 and T5 are unchanged. A ledger written before this
  version keeps its old header and rows, and its newest row is read with the new column positions,
  so start a fresh ledger rather than append to an old one.

## [19.15.0] - 2026-11-06

The CI workflow Sparkle generates for a project now asks, on every pull request, whether the
project sparkles: every dimension it enforces at target and fresh. A second job checks Sparkle out
at the release tag of the version that wrote the file, using a token the project stores as the
`SPARKLE_TOKEN` secret, and runs the verdict with the pull request's own task file laid over the
metadata branch. Every Sparkle release is now tagged automatically, and `--check` says when a
project's file pins an older Sparkle. `docs/quality-programme-design.md` § 34.

**By hand, once.** In each project that runs the generated workflow, create a fine-grained
personal access token with read-only Contents access to `marc-gardiner/sparkle` and store it with
`gh secret set SPARKLE_TOKEN`. The release tag for this version is pushed by the new workflow when
this release merges to main; if that run fails, push it yourself:
`git push origin <merge commit>:refs/tags/v19.15.0`.

### Added

- **The verdict job.** `scripts/quality-ci.sh` writes a second job, `sparkle-verdict`, into
  `.github/workflows/sparkle-quality-per-pr.yml`: the project checked out with `fetch-depth: 0`,
  a step that fails by name when `SPARKLE_TOKEN` is not set (a fork's pull request included),
  `marc-gardiner/sparkle` checked out at `v<version>` into `.sparkle-plugin` with that secret as
  its token and `persist-credentials: false`, and the verdict step. The metadata branch comes from
  `.sparkle/sparkle-config.md` in the working tree, read when the file is generated.
- **`scripts/quality-ci-verdict.sh`**, the step the job runs from the pinned checkout. It finds
  the task file the pull request adds or changes against its base (one becomes `--task`; none, or
  several, give none, and their names are printed), resolves the metadata branch to a commit (a
  pull request's runner has no local branch), and exits with `quality-profile.sh --verdict`'s
  code. `tests/scripts/quality-ci-verdict.test.sh`.
- **QC8 and QC9 in `quality-ci.sh --check`.** QC8 fails a file with no verdict job, or one whose
  job lacks the full fetch, the secret check, Sparkle's checkout with the secret, or the verdict on
  today's metadata branch. QC9 fails a pin that is not this Sparkle's version, as after an
  upgrade. `/sparkle:doctor` C18 names both.
- **Release tags.** `.github/workflows/release-tag.yml` runs `.github/scripts/release-tag.sh` on
  every push to main, which pushes `v<plugin.json version>` at HEAD when origin has no such tag. A
  tag is never moved. `tests/github/release-tag.test.sh`.
- `tests/mutants/ci-verdict-step.tsv` breaks each rule above.

### Changed

- **`/sparkle:ignite` shows the secret before it asks.** `context/ignite/quality-topology.md` § 4
  tells the human, before the write question, that the verdict job needs the `SPARKLE_TOKEN`
  secret, what token to make and the `gh secret set` command, and the final summary repeats it.
- **`scripts/quality-ci.sh` needs the metadata branch.** With no plain `metadata_branch` in
  `.sparkle/sparkle-config.md`, both generating and `--check` exit 2.
- **`scripts/ci-parity.sh` skips the generated file's `sparkle-verdict` job**: it is Sparkle's own
  step, not a project check Step 7 could run, so it would add the same lines to every phase gate.
- ROADMAP.md Wave 3b item 1b records that "Sparkle at the pinned version on the runner" is
  settled the same way. CLAUDE.md and `docs/technical-guide.md` no longer say the generated
  workflow does not run the verdict.

### Removed

- ROADMAP.md Phase 87 Wave 3c's "The verdict in the generated CI" item, now built.

## [19.14.0] - 2026-11-06

A project can now see how much of what each phase wrote its tests actually ran. Turn on the
`diff-coverage` dimension in `.sparkle/quality.md` and name a coverage command in
`technology.md`, and Step 7 runs that command instead of the plain test command; the phase's
evidence line then reads the share of its changed lines a test covered, against a default target
of 0.8, measured by a script rather than reported by a model. It is off by default, so nothing
changes for a project that does not opt in.

### Added

- **ignite recommends diff-coverage, and asks for its coverage command.** Under the propose rule
  diff-coverage qualifies for every project without a coverage config.
  `context/ignite/quality-topology.md` asks the human for the coverage command and report path
  with the yes, and leaves diff-coverage out without them.
- **`scripts/diff-coverage.sh`.** Reads an LCOV tracefile or a Cobertura XML report and
  intersects it with the lines changed since HEAD (added and modified lines of tracked files,
  every line of new ones, `.sparkle/` left out). The reading is covered over executable changed
  lines (the lines the report lists), floored to four places; no executable line changed is
  `skipped`; no report, a report that does not parse or is truncated, or a failed command is
  `not covered — <why>`. A changed source file the report does not list is left out and named,
  and a report listing none of them is `not covered`. `--run` runs the coverage command itself
  (its exit code is the test result), refuses a report the run did not write, and keeps the
  reading for this HEAD in the git directory; `--kept` prints it.
  `docs/quality-programme-design.md` § 36.
- **`technology.md` § Coverage.** The template gains a coverage command and a `Report:` path.
- **Tests.** `tests/scripts/diff-coverage.test.sh` covers both formats, partial and full
  coverage, added and modified lines, non-executable lines, files the report does not list,
  broken and truncated reports, `--run` and `--kept`, and the evidence line.
  `tests/mutants/diff-coverage.tsv` breaks each rule.

### Changed

- **The `diff-coverage` registry entry has a checker.** `checker: [scripts/diff-coverage.sh]`,
  unit `ratio`, threshold `0.8`, direction `higher`. It stays `off` by default.
- **`scripts/quality-evidence.sh` reads diff-coverage itself.** It runs
  `scripts/diff-coverage.sh --kept`, compares a ratio higher-is-better, and names the files the
  report left out on a `quality_note:` line after `quality_off_by_default:`.
- **Step 7 runs the coverage command in place of the test command** when `diff-coverage` is
  `enforce` or `advise`; the verifier returns a `coverage:` line, which never changes its
  verdict. `agents/build-verifier-agent.md`, `context/build-steps/step7-integration-verification.md`,
  `context/task-quality-steps.md`.
- **ROADMAP.md Phase 87 Wave 3a:** "Facts about the test run" is now flake detection only, and
  waits for Wave 3b item 1b.

## [19.13.0] - 2026-11-06

A project can now measure its API's latency. It declares one command in `technology.md` that
starts its service, sends requests, stops it and prints each response time in milliseconds;
at Step 7 the verifier runs it, and a script scores the times by Apdex 1.1 against the target
the project sets in `quality.md`. The score lands on the phase's evidence line as a number no
model wrote. `latency` stays off unless a project turns it on. A UI's latency, Core Web
Vitals, is still Wave 4's (`docs/quality-programme-design.md` § 35).

### Added

- **`scripts/latency-apdex.sh`, latency's checker.** On a phase `scripts/api-surface.sh` calls
  API work, it runs the command `.sparkle/technology.md` § Development Commands § Latency
  declares, from the checkout root, with a 300-second timeout, and scores its stdout by the
  Apdex Technical Specification 1.1: t ≤ T satisfied, T < t ≤ 4T tolerating, t > 4T frustrated,
  (satisfied + tolerating / 2) / total, shown to two decimals with T in brackets and an asterisk
  under 100 samples (`0.92 [0.3]*`). A line that is not a number, no lines, a non-zero exit or
  the timeout reads `not covered — <why>`, never a score. A phase that changed a UI file and no
  API reads `skipped`, saying a UI's latency is Core Web Vitals, measured in Wave 4, so a run of
  UI-only tasks never makes the last API reading stale; a phase with neither is `skipped` too. It keeps the run, for HEAD, at `<git common dir>/sparkle-reports/<slug>/latency.txt`,
  and `--read` recomputes the score from those samples. `scripts/lib/apdex.sh` reads T.
- **QT10 in `scripts/quality-topology-check.sh`.** An enforce or advise latency needs an
  effective standard that names its Apdex target once, as `T=<whole number>ms`
  (`standard: "Apdex T=300ms"`); the registry's default names T=300ms. `--standard <id>` prints a
  dimension's effective standard.
- **ignite recommends latency to an API project, and asks for its command.** Under the propose
  rule latency qualifies for an `api` surface (never a UI alone). `context/ignite/quality-topology.md`
  asks the human for the latency command with the yes, and leaves latency out without one.
- **A `### Latency` subsection in `templates/technology-template.md`**, saying what the command
  must do and print.
- **Step 7.4c, latency, report-only.** `build-verifier-agent` is given the materialized
  `quality.md` and the task file, runs the script after build and lint, and returns its
  `latency:` line beside `ci:`. It never changes the verdict.

### Changed

- **latency has a checker**, `scripts/latency-apdex.sh`, in `context/quality-registry.yaml`, so
  QT8 now allows `enforce`. Its default stays `off`.
- **`scripts/quality-evidence.sh` reads latency** by running `latency-apdex.sh --read`: the score
  is compared higher-is-better against the threshold; the script's `skipped` and `not covered`
  are copied as they are; a dropped verifier reads `skipped`.
- **`--propose` offers latency only for an `api` surface.** For a UI alone it is listed as not
  checkable yet, since it would read `not covered` on every phase.
- **Tests that used latency as the dimension with no checker** now use `availability-slo` (or
  `ux-consistency`, where a UI dimension was needed).

## [19.12.0] - 2026-11-06

The readability-complexity evidence line is now a number a script produced. The evidence script
runs the structure scanner on the phase's own changed files and counts the ones the phase made
too long, or gave too many imports: pushed over the limit, or already over and made bigger. It
used to copy the standards agent's own count of its findings. Touching an old big file without
growing it does not count, so a phase is measured on what it did, not on what it inherited.

### Added

- **`scripts/structure-scan.sh --per-file <ref> [--] <path>...`.** Measures only the paths given,
  each at `<ref>` and on disk, through the same awk pass as the repo-wide scan (now one function,
  `measure_files`). A source file that is not a test counts when the change took it over
  `--source-line-limit` (default 500), or it was over and grew; the same for imports against a
  new constant, `IMPORT_LIMIT` (15). A file counts once. It prints the two limits,
  `FILES_MEASURED`, `COUNTED_FILES` and a `FILE=` line per file saying which limit, and exits 1
  when a file counts, so the caller can cross-check. Deleted files, tests and docs are not
  measured. `docs/quality-programme-design.md` § 33.
- **`tests/scripts/quality-evidence-structure.test.sh`**, 23 cases in fresh repos, 20 `--per-file`
  cases in `tests/scripts/structure-scan.test.sh`, and `tests/mutants/structure-readings.tsv`,
  which breaks each rule.

### Changed

- **readability-complexity's reading is the scanner's `COUNTED_FILES`, from the evidence script's
  own run.** `scripts/quality-evidence.sh` runs `structure-scan.sh --per-file HEAD` over the files
  changed since HEAD (tracked and untracked, less `.sparkle/` and deleted files: § 27's list,
  now one function, `phase_kept`, both script readings use) and names `scripts/structure-scan.sh`
  as the checker. No changed source file is `skipped`; a scan that could not run or whose exit
  code disagrees with its count is `not covered`. It runs even when Scout dropped the standards
  step. The registry lists the script beside the lens, and the entry's `evidence` is `tier0`. The
  dimension stays `advise` by default. § 33.
- **The agent's readability count is no longer copied.** The ledger's `readability_complexity`
  field is gone from build Step 8a's note, Step 10's block, the no-spec block and the task
  template, and the evidence script no longer reads it; an old ledger that has it is not
  refused. The lens still reviews, and says its count is not the reading. The agent's
  `Lens results:` line keeps the key (§ 28).
- **The health score's import penalty reads `IMPORT_LIMIT`.** Same number, same output: `HEALTH`
  and `PENALTIES` print what they printed before.

## [19.11.0] - 2026-11-06

Naming has one setting now: naming-glossary's mode in `.sparkle/quality.md`, like every other
quality dimension. The `glossary_enforcement` key in `sparkle-config.md` is gone. The two used to
disagree out of the box: the dimension was enforced, but the key's default made a rename only
info, so with no `quality.md` a rename was reported as harmless by the agent and as a failure on
an enforced dimension by the evidence line. The default is now `advise`, so a rename is reported
and blocks nothing; set the mode to `enforce` to make it block.

### Changed

- **naming-glossary is advised by default.** `context/quality-registry.yaml` sets its
  `default_mode` to `advise`, as the old key's default (`warn`) was. The default topology is 14
  dimensions enforced and 3 advised (was 15 and 2); every place that states the count says so.
  `tests/quality/default-gates.tsv` keeps naming-glossary's two rows, because an unmodified
  project still loads the lens and runs the lint, and `default-gates.test.sh` now accepts a row
  for an advised dimension. A project that sets naming-glossary to `enforce` has raised it, so
  T-005 wants a spec criterion for it, as for any raised dimension.
  `docs/quality-programme-design.md` § 37, with a dated note on § 27. ROADMAP.md Phase 87 Wave
  3a's "One setting for naming, not two" is done.
- **The standards report check (SR9) no longer reads the old key.** Until now a
  `glossary_enforcement: off` let a naming `n/a` stand over a glossary; an `off` mode now never
  loads the lens, and a key left in an old config is not read (`tests/scripts/standards-report-check.test.sh`,
  `tests/mutants/standards-report-check.tsv` row `sr9-old-key-read`).
- **The naming lens reads its mode.** `context/lenses/naming-glossary.md` no longer reads
  `sparkle-config.md`: a RENAME is a Blocker when the mode on its `load` line is `enforce`, and
  Minor under `advise`. Its findings use the report's own severities and tag (`Minor`, never
  `info`; `naming-glossary`, never `naming`), which the standards report check counts. `agents/build-standards-agent.md` says the same.
- **The evidence line reads nothing but the mode.** `scripts/quality-evidence.sh` drops its
  reading of the key, and with it the lines `skipped — glossary_enforcement: off` and
  `not covered — glossary_enforcement is '<value>'`. `off` and `n/a` in `quality.md` already kept
  the lint from running.
- **Tests.** `tests/scripts/quality-evidence-naming.test.sh` covers each mode, a key left in a
  config being ignored, and that no shipped plugin file names the key. The registry, topology,
  lens and default-gates tests pin the new default sets. `tests/mutants/naming-one-setting.tsv`
  (run with `--base aba1b5b`) breaks each part; three rows of `naming-from-script.tsv` went with
  the code they broke.

### Removed

- **`glossary_enforcement`.** The `## Glossary` section leaves
  `templates/sparkle-config-template.md`, the configuration reference in
  `docs/sparkle-and-story-complete-guide.md` and `context/sparkle-manifest.md`. Nothing reads the
  key; one left in a project's config is ignored. Map it by hand: `off` to `off`, `warn` to
  `advise`, `block` to `enforce`, under `naming-glossary` in `.sparkle/quality.md`.

## [19.10.0] - 2026-11-06

A standards report that contradicts itself no longer gets through. When the standards agent
says `pass` for a lens it raised a Blocker under, files a finding under a lens it was not given,
leaves a lens out of its results, or skips the glossary check, a script now catches it: the
session sends the report back to the agent once and then stops for the human, and the phase
commit is refused until the last report agrees with itself. This is the second half of "a
standards report agrees with itself" (19.7.0 kept the report).

### Added

- **`scripts/standards-report-check.sh`.** Reads the last standards dispatch of the phase from
  the dispatch log, and the report the hook kept for it, and holds the rules SR1-SR9: each
  lens's `Lens results:` value against the findings tagged with it, by the lens's mode (an
  enforce lens's `blocking-<N>` is its Blockers and `pass` means none; an advise lens has no
  Blocker and gives its number of findings; four lenses count in either mode); no finding under
  a lens the dispatch did not carry; a key for every carried lens and none other; strict finding
  headings; and `scripts/glossary-lint.sh` run on the phase's files, so a report with fewer
  naming-glossary findings than RENAMEs, or `n/a` where a glossary exists, fails. No report, or
  one that does not parse, fails closed. The modes come from `scripts/quality-lenses.sh`, as C7
  runs it. `docs/quality-programme-design.md` § 32.
- **commit-guard C8 report-agrees.** Wherever C7 runs, on a build phase and on the no-spec path,
  `scripts/commit-guard.sh` runs the check on the phase's last standards report and refuses the
  commit on any failure, one `C8 report-agrees:` line each.
- **Build Step 8a runs the check when the agent returns**, before the verdict is read: exit 1
  gets one re-dispatch of the standards agent with the failure lines, and a second exit 1 stops
  for the human. The no-spec path does the same (`context/task-quality-steps.md`).
- **`lens_last_report`** in `scripts/lib/lens-block.sh`: the `report=` field of the dispatch
  `lens_last_standards` reads.
- **Tests.** `tests/scripts/standards-report-check.test.sh`, one case per rule and a control
  beside it, plus the report from the live auto-mode probe (2026-11-06, plugin 19.7.0), kept at
  `tests/fixtures/standards-report/step0-live-2026-11-06.md`: the check fails it on its
  `structure_drift: blocking-0 -> pass (1 Major finding)` value and on nothing else. C8's wiring
  is in `tests/scripts/commit-guard.test.sh`, whose standards dispatches now keep a clean report
  as the hook does. `tests/quality/default-gates.tsv` pins the check as a process-integrity gate.
  `tests/mutants/standards-report-check.tsv` breaks each rule and the wiring.

### Changed

- **The standards agent is told the check exists**, in the sentence that said the report was
  kept for a script (no new lines). `docs/technical-guide.md` and `CLAUDE.md` name C8.
- **`docs/quality-programme-design.md` § 28** records that the live auto-mode probe proved the
  hand-back pairing (the stored file was the full report, and the hand-back's `agent_id` was the
  Agent result's `agentId`), and § 27's known gap (a RENAME under `block` relied on the agent
  running the lint) is closed by § 32.

## [19.9.0] - 2026-11-06

A project can now hold its dependencies to a licence allow-list. Turn `licence-compliance` on in
`.sparkle/quality.md` with `standard: "allow-list: MIT, Apache-2.0"`, and every phase that
changes a manifest or lockfile gets a reading: how many dependencies carry a licence the list
does not allow, counted by a script from a CycloneDX SBOM the verifier builds. A dependency with
no licence data counts as a violation unless the list excepts it by name, with a reason.
`/sparkle:ignite` now recommends every dimension that is off by default, has a checker and fits
the project, licence-compliance among them when it finds a package manifest. Off by default: a
project that does not opt in sees no change.

### Added

- **`scripts/licence-scan.sh`, licence-compliance's checker.** It reads every component of the
  SBOM at `.sparkle/.local/licence/sbom.cdx.json` and checks its licence against the allow-list:
  `OR` passes when either side is allowed, `AND` only when both are, `A WITH E` when `A WITH E`
  or `A` is listed, ids match case-insensitively, and no licence data or an expression that does
  not parse is a violation. `; except <package> — <reason>` clears one package. It runs only when
  a dependency file changed since HEAD (`skipped — no dependency change` otherwise); no SBOM, a
  stale one, no jq or no usable allow-list reads `not covered — <why>`, never a pass.
  `--needs-sbom` tells the verifier whether to build an SBOM and where. The shared reader of
  sbom-init.md's table and the allow-list parser are `scripts/lib/licence.sh`.
  `tests/scripts/licence-scan.test.sh`, `tests/mutants/licence-scan.tsv`.
  `docs/quality-programme-design.md` § 31. ROADMAP.md Phase 87 Wave 3a.
- **The verifier builds the SBOM (build Step 7.4b).** `build-verifier-agent` runs
  `licence-scan.sh --needs-sbom` with the materialized `quality.md` and, only when it says so,
  builds the SBOM with the tool `context/ignite/sbom-init.md`'s table names. It returns an `sbom:`
  line, report-only.
- **QT9 and `--standard` in `scripts/quality-topology-check.sh`.** QT9 checks licence-compliance's
  allow-list when the dimension is enforce or advise: SPDX-shaped ids, at least one, no
  `NOASSERTION` or `NONE`, and well-formed exceptions. `--standard <id>` prints a dimension's
  effective standard, which the scan reads.
- **A `dependencies` surface** in taxonomy://QUALITY_DIMENSIONS: the project declares
  third-party dependencies in a manifest sbom-init.md's table names. Ignite detects it from the
  probe's `manifest:` lines.

### Changed

- **Ignite recommends what can be checked.** `quality-topology-check.sh --propose` recommends
  every dimension that is off by default, has a checker, a target (a unit) and a per-phase
  reading, and fits the project (it applies to every project, or to a detected surface), as
  `enforce` under a comment saying why. Today that is licence-compliance with a package manifest,
  whose proposal carries an empty allow-list that QT9 refuses until the human fills it in. A
  dimension that fits with no checker, no target, or only a CI reading (technique-breadth;
  accessibility, until Wave 3b item 1b) is listed as "not yet checkable" (was "nothing checks them
  yet, so they stay off"; now "nothing measures them against a target yet"). `--propose ""` is legal when no surface is detected.
- **licence-compliance in the registry:** `applies_when: [dependencies]`, `checker:
  [scripts/licence-scan.sh]`, `default_standard: "allow-list:"`, `cadence: per-phase`, `unit:
  count`, `threshold: "0"`, `direction: lower`. `default_mode` stays `off`.
- **`scripts/quality-evidence.sh` reads licence-compliance itself**, by running the scan, as it
  reads naming-glossary (§ 27).
- **sbom-init.md's table gains a Lockfiles column**, the one list of dependency files.

## [19.8.1] - 2026-11-06

A task commit can no longer choose which branch Scout's approved plan, or the naming glossary,
is read from. The metadata branch's name now comes from the remote's default branch
(`origin/HEAD`), which only a merged PR changes. A clone with no `origin/HEAD` gets a one-line
fix, `git remote set-head origin --auto`, and until then every check that needs the plan treats
it as unread: no step is excused.

### Changed

- **The metadata branch's name is read from `origin/HEAD`.** `scripts/lib/metadata-branch.sh`'s
  `mb_name` reads `metadata_branch:` from the `.sparkle/sparkle-config.md` on `origin/HEAD`, not
  from the commit under check, and takes no ref. A new `mb_why` says why there is no name, with
  the fix. `docs/quality-programme-design.md` § 29.

### Fixed

- **A task commit could point `metadata_branch` at a branch it wrote** (found by the BUG-104 fix,
  left open). Commit-guard C6, `scripts/step-dropped.sh` and `scripts/task-model.sh` then read
  Scout's approved graph from that branch, so one commit could drop its own `build` or `verify`;
  `scripts/quality-evidence.sh` could likewise be steered to another glossary. With no name, each
  fails closed: C6 excuses no step (not even through the task file's own `dropped:` copy) and
  says why when a worker is missing, `step-dropped.sh` says the step is owed, `task-model.sh`
  warns and leaves the agents at their frontmatter, and naming-glossary reads `not covered`.
  `scripts/lib/approved-graph.sh`'s `ag_approved_field` exits 2 for that case and no longer
  reads the admin tip on its own, except under `scout-misses.sh`, whose `--ref` is the metadata
  branch. Tests in `tests/scripts/{step-dropped,task-model,commit-guard,quality-evidence-naming}.test.sh`
  and `tests/scripts/lib/metadata-branch.test.sh`; breaks in
  `tests/mutants/metadata-branch-origin-head.tsv`. ROADMAP.md Phase 87, Wave 3a.
- **`context/phase-gates.md` close check 2 named the branch tip** as a place `step-dropped.sh`
  reads the graph from; it has not read it since BUG-104.
- **A stray Windows-1252 byte in `tests/scripts/commit-guard.test.sh`** (an em dash in a comment)
  is now UTF-8.

## [19.8.0] - 2026-11-06

A project that has not measured anything yet no longer fails the sparkle verdict. Until now,
`quality-profile.sh --verdict` failed every enforced dimension of a new project as "no reading",
so a CI step running it would have failed every pull request until the first task closed. It now
says the verdict is not applied, and exits 0, until the first evidence line exists. The CI step
itself is not added yet: the generated workflow has no way to reach Sparkle's scripts on a
runner, and that needs a decision first.

### Changed

- **`--verdict` is not applied when nothing is measured yet.** When neither the metadata branch
  nor the `--task` file holds an evidence line, of any result, `scripts/quality-profile.sh
  --verdict` prints only `quality-profile: nothing measured yet — verdict not applied` and exits
  0. That is kept apart from "nothing was counted", which is a project with evidence lines but no
  enforced dimension that applies. A topology or evidence line that fails its check still exits
  1. `tests/scripts/quality-profile.test.sh` V14-V17; `tests/mutants/quality-verdict.tsv` breaks
  each rule. `docs/quality-programme-design.md` § 30 records the decision and, still open, where
  Sparkle's scripts come from on a CI runner (options A-D, recommendation A). ROADMAP.md Phase 87,
  Wave 3c.

## [19.7.0] - 2026-11-06

The standards agent's report is now kept on disk, and every finding in it names the lens that
raised it. Its `Lens results:` line now covers every lens it was given, and a lens the project
set to `advise` reports how many findings it raised instead of `pass`. That is the first half of
"a standards report agrees with itself": a later release adds the check that compares a
report's findings with its own results line. Nothing in the report work blocks yet.
The release also carries an overnight bug hunt (2026-11-06) that proved 64 bugs in the
hooks, the commit checks, the quality and Scout scripts, the templates, the benchmark and the
tools. Each is fixed, with a regression test and a row in
`tests/mutants/bughunt-2026-11-06-{a,b,c,d}.tsv` that breaks the fix to show the test goes red.

### Added

- **The hook keeps the standards report.** `hooks/dispatch-record.sh` saves
  `build-standards-agent`'s report to `<git common dir>/sparkle-reports/<slug>/<agentId>.md` and
  adds `report=<agentId>` to the dispatch's log line. The report comes from the Agent call's
  `tool_response.content`, or, in auto mode, where that holds only a note, from the agent's
  `SubagentHandback` message. The hook now also runs on `SubagentHandback`, parks that message
  under `sparkle-reports/.pending/`, and the Agent call with the same id moves it into place
  (https://code.claude.com/docs/en/hooks#posttooluse-input). Other agents' output is not kept.
  `docs/quality-programme-design.md` § 28.
- **Each finding carries its lens.** A finding now opens with one line,
  `### <Severity> · <tag> · <location> — <title>`. The tag is a lens the agent was handed, or
  `agent-rules`, or `other`.
- **Tests.** `tests/hooks/dispatch-record.test.sh` covers both ways a report arrives (in
  `content`, and through a hand-back), the pairing by id, the refusals (another agent, an unsafe
  id, no slug, a background launch) and `lens_last_standards` reading `lenses=` by key.
  `tests/scripts/quality-evidence.test.sh` covers advise counts. `tests/mutants/standards-report.tsv`
  breaks each rule.

### Changed

- **`Lens results:` covers every lens.** One entry per lens block the agent was handed, none for
  a skipped lens, keyed by the lens id with `-` as `_`. The `API security:`, `LLM security:`,
  `Naming findings:` and `Lenses applied:` lines are gone; nothing read them. Each lens file's
  `## Result` says its value, and Step 8a copies every lens field of the Trust Ledger from this
  line.
- **An advise lens reports a count.** Under `advise` a lens never blocks, so `pass` could not
  show what it found. That is how the Item 7b small-cli run recorded `pass` over a Major. An
  `enforce` lens still gives `pass` or `blocking-<N>`. An `advise` lens gives the number of
  findings tagged with it. `scripts/quality-evidence.sh` reads that number against the threshold
  (a lens that found something reads `fail`, which advise never blocks on), and refuses `pass` or
  `blocking-<N>` for an advise lens.
- **`lens_last_standards` finds `lenses=` by key.** `scripts/lib/lens-block.sh` read it as the log
  line's fifth field; a `report=` field can now sit beside it.

### Fixed

**Hooks and commit checks**

- **BUG-100:** a commit whose message mentions "push" or "rebase" is still checked as a commit, so
  it can no longer land on a protected branch or skip the secrets scan, and `git log --grep merge`
  on a protected branch is no longer refused. The hooks now find the git subcommand by reading the
  words after `git`, not with a pattern.
- **BUG-101:** `git checkout main && git commit` (or `&& git merge`) from another branch is judged
  on `main`, the branch the commit lands on; `git checkout -b task/x && git commit` from `main` is
  allowed.
- **BUG-102:** `git commit -C HEAD`, or a message containing ` -C `, is no longer mistaken for "run
  git in another folder", so the protected-branch check and the secrets scan run in the right
  repository.
- **BUG-103:** a commit inside a subshell, `(git commit ...)`, `(cd <repo> && git commit ...)` or
  `bash -c 'git commit ...'`, is checked by both hooks.
- **BUG-104:** commit-guard C6, `step-dropped.sh` and `task-model.sh` read Scout's approved plan
  only from the metadata branch (then the `chore/sparkle-admin` tip), never from the commit being
  checked, so a task commit can no longer rewrite its own plan entry to drop `build` or `verify`.
- **BUG-105:** `git rebase <upstream> chore/sparkle-admin` from another branch is blocked: it
  rewrites the shared rolling branch.
- **BUG-106:** a push is scanned for secrets in the commits it actually sends (`git push origin
  other-branch`, `--all`, `--tags`), not in the current branch's outgoing commits.
- **BUG-107:** a repo with `color.ui = always` (or an external diff tool) no longer hides staged or
  outgoing secrets from the secrets scan.
- **BUG-108:** `git revert`, `git cherry-pick`, `git am` and a `git pull` that would create a merge
  commit are blocked on a protected branch; a fast-forward or `--rebase` pull is still allowed.
- **BUG-109:** `worktree-setup.sh` expands a leading `~` and resolves a relative worktree root, so
  the worktree is created where the printed `WORKTREE_PATH` says.
- **BUG-110:** the PR body guard treats `**Breaking:** ...` and `**Breaking change**: ...` as a
  breaking-change claim that needs a version bump.
- **BUG-111:** the adversarial guard no longer accepts `NO CANDIDATES: n/a` (or `TBD`) as a reason
  for skipping every candidate.
- **BUG-112:** the secrets scan catches armored PGP private keys and PKCS#8 encrypted private keys.
- **BUG-113:** a block-style `protected_branches:` list (`- main` on its own line) protects its
  branches; a key that is neither form blocks with a message instead of protecting nothing.
- **BUG-114:** the PR body guard's trust-package check requires `### Not covered` inside the `##
  Trust package` section, not anywhere in the body.
- **BUG-115:** the investigation guard rejects `Root Cause: N/A.` and `TBD.` the same as `N/A` and
  `TBD`.
- **BUG-116:** merging a PR through `gh api ... /pulls/<n>/merge` (or a GraphQL `mergePullRequest`)
  is blocked, like the CLI's own merge command.
- **BUG-117:** a command that only mentions the PR-merge command (a commit message, a grep, a
  heredoc) is no longer refused; only a command that runs `gh` to merge is.
- **BUG-118:** a breaking PR that did bump the version no longer fails the PR body guard in a repo
  with `color.ui = always`.
- **BUG-119:** a branch's first push (no upstream yet) is scanned for secrets too.

**Quality scripts**

- **BUG-150:** Step 10 accepts the Trust Ledger block as the docs draw it. `quality-evidence.sh`
  read the `guard:` line's trailing comment as part of its value and refused the whole block; it now
  drops a trailing comment.
- **BUG-151:** the contract attack runs when a repo changes git's diff prefixes. With
  `diff.noprefix` or `diff.srcPrefix`/`diff.dstPrefix` set, `adversarial-techniques.sh` read
  `clients/stripe.py` as `ients/stripe.py` and skipped the contract technique; it now pins the `a/`
  and `b/` prefixes.
- **BUG-152:** the sparkle profile refuses a shallow clone. There every task file looked equally
  new, so the file name decided which reading counted, and `--verdict` could pass a project whose
  newest task had failed. `quality-profile.sh` now exits 2 and says to fetch the metadata branch's
  full history (`git fetch --unshallow`; `fetch-depth: 0` in CI).
- **BUG-153:** a non-ASCII file name no longer hides an LLM or API change from the evidence lines.
  Git quoted the name, the lens loader got a path that did not exist, and the llm-security line read
  `skipped`. The changed-file listing is now NUL-separated, as commit-guard C7 reads it.
- **BUG-154:** a journey design belongs to the longest task slug that prefixes its name. For task
  `auth` the lookup also matched task `auth-api`'s journey, so the functional-completeness lens
  loaded for the wrong task and commit-guard C7 demanded it. The rule is stated once in
  `context/slug-rules.md` § Journey and design files; verify, the E2E gate, build Steps 3 and 7 and
  the TDD agent point at it.
- **BUG-155:** T-005 refuses `N/A`, `TBD` and other placeholders as a Verified by. Only a lowercase
  bare `n/a` used to fail; `N/A — <reason>` still passes.
- **BUG-156:** `dimensions: []` and a commented `dimensions:` line are an empty topology. Both used
  to fail QT1, and with it every script that runs the topology check first.
- **BUG-157:** the spec gate reads `**universe_path:** <path>`. The closing `**` was read as part of
  the path, and the build was refused for a universe that existed.
- **BUG-158:** CI parity reads a quoted `run:` value followed by a comment. `- run: "npm test" #
  unit tests` was reported as a command Step 7 had not run.
- **BUG-159:** the trust package no longer says "every phase" for a dimension one phase never
  recorded. Such a dimension is listed phase by phase, and Not covered names the phase with no
  evidence line.
- **BUG-160:** `quality-topology-check.sh --propose` prints only the proposal. Without `--covered`
  it hit an unbound variable, then appended a topology check, a `VERDICT` line and the current
  folder's `quality.md` result to the paste-ready proposal.

**Scout and other gates**

- **BUG-200:** `scout-measure.sh` refuses a directory in a task's `files:` (exit 2). It used to call
  an existing directory a new, empty file, and the gate copied that 0. `scout-graph-check.sh` G10
  now says when it could not measure a task's files.
- **BUG-201:** `scout-graph-check.sh` takes one pair of quotes off each list item, so `files:
  ["src/a.ts"]` is measured like `[src/a.ts]` and cannot pass G10 with 0 tokens. `scout-ready.sh`
  reads a quoted `blocked_by` the same way.
- **BUG-202:** a context budget written `200,000`, `200_000` or `"200000"` is read. A budget set to
  anything else is refused (`scout-graph-check.sh` exits 2; `scout-misses.sh` says it did not check
  it) instead of silently becoming 400000. Both scripts now use one reader, `mb_config_count` in
  `scripts/lib/metadata-branch.sh`.
- **BUG-203:** in the plan view, a design file belongs to the longest task slug that prefixes its
  name, so `login-form`'s design no longer moves `login` past its own open design. The rule is in
  `context/slug-rules.md` § Journey and design files.
- **BUG-204:** `closeout-usage.sh` uses the first `python3`/`python` that actually runs as Python 3,
  so the Windows Store alias no longer leaves a close-out with no usage lines.
- **BUG-205:** a quoted `metadata_branch: "dev"` in `sparkle-config.md` is read as `dev`, so the
  plan lookups no longer skip the metadata branch.
- **BUG-206:** `rules-safety-guard.sh` joins each paragraph into one line before matching, so a
  hard-wrapped injection phrase ("ignore all" / "previous instructions") is rejected.
- **BUG-207:** `rules-index.sh` strips a trailing ` # comment` from a list and splits an inline list
  only on commas outside quotes and braces. The rule format its own docs show now indexes clean
  tokens, and `"**/*.{ts,tsx}"` stays one glob.
- **BUG-208:** `rules-index.sh` strips a trailing comment from a single value too. `priority:
  critical  # ...` is critical, and an empty `superseded_by:` with a comment no longer retires the
  rule.
- **BUG-209:** `structure-scan.sh` percent-encodes a path in `HOTSPOTS`/`LARGE_LIST`
  (`src/my%20file.py`), and `futures-ledger.sh` T5 reads it whole and prints the real name. A
  hotspot path with a space now shows as `%20` in new ledger rows.
- **BUG-210:** `tests/mutants.sh --jobs|--base|--timeout` with no value is a usage error instead of
  an endless loop (developer tooling).
- **BUG-211:** `glossary-hash.sh` strips CR before it matches a heading, so on Linux a CRLF c4 doc
  counts toward `terms_input_hash`. A stored hash computed on Linux over a CRLF doc will show stale
  once, which is correct.
- **BUG-212:** `hello-world-check.sh` uses the same Python 3 lookup as BUG-204 (developer tooling).

**Templates, benchmark and tools**

- **BUG-250:** the benchmark procedure in `benchmark/README.md` and the benchmark-compare skill run
  `harness.py --keep`, so a successful run leaves its log and SUT for `metrics.py` and `compare.py`
  to read.
- **BUG-251:** `metrics.py` exits 2 and writes nothing when it measured nothing (no harness log, no
  session in it, or no transcript found), instead of writing a zero-cost summary that compared as
  "cheaper".
- **BUG-252:** the benchmark harness and the c4 agent eval refuse a run label that is not one plain
  name inside the scratch folder, so `--label .` or `..` can no longer delete other runs or
  `benchmark/` itself.
- **BUG-253:** the harness recognises Claude Code's "You've hit your 5-hour limit" message as a rate
  limit.
- **BUG-254:** `benchmark/config.example.json` carries the default answer to Scout's approval
  question, so a run from a copied config no longer stops where a `--label` run goes on.
- **BUG-255:** `/sparkle:ignite`'s probe no longer reports a `package.json` that depends on the
  `swagger` package, or a YAML `swagger:` settings block, as an OpenAPI document: the root field
  must carry its version.
- **BUG-256:** the session-end hook picks the first `python3`/`python` that actually runs Python 3,
  so the Windows Store alias no longer silently turns session logging off.
- **BUG-257:** a session log is indexed under the task named in a slash command's arguments
  (`/sparkle:verify <slug>`, `/sparkle:task ... --slug <slug>`), for any Sparkle command.
  `agents/reflection-agent.md` now names the log header the script writes (`**Task Slugs**`) and the
  by-task entry forms.
- **BUG-258:** session logs are no longer filed under example slugs from Sparkle's own command files
  or under English words like "for"; only slugs the project has a task for are kept.
- **BUG-259:** on Windows without Developer Mode the `by-task/` log index is written (a hard link,
  or a pointer file), instead of failing with a privilege error.
- **BUG-260:** session logs count non-conversation events by type, one line each, instead of dumping
  them as JSON (74% of a real log).
- **BUG-261:** one odd line in a transcript (`[]`, `null`, a null message) no longer loses the whole
  session log.
- **BUG-262:** `metrics.py` skips a transcript line that is not a JSON object instead of crashing.
- **BUG-263:** on Windows a second session end in the same minute replaces the log instead of losing
  it and leaving a `.tmp` file.
- **BUG-264:** a tool result that contains its own code fence stays inside its block in the session
  log.
- **BUG-265:** `compare.py`'s coverage check counts a production file with a non-ASCII name.
- **BUG-266:** the context status line's fallback estimate no longer drops back to about 0% two
  hours into a session.
- **BUG-267:** the benchmark-compare skill no longer promises an API-key opt-in that does not exist,
  and names the mechanical check's real pass condition (smoke.py's E0-E5).
- **BUG-268:** the c4 agent eval's `claude` child no longer inherits the host session's `CLAUDE_*`
  variables.
- **BUG-269:** the c4 agent eval's idempotency check fails when the re-run errored, instead of
  passing on a run that never happened.

## [19.6.0] - 2026-11-05

The naming-glossary evidence line is now a number a script produced. The evidence script runs
the glossary check itself over the phase's changed files, with the glossary read from the
metadata branch, and records how many known wrong names it found. It used to copy the standards
agent's own count, and on a real run the agent never ran the check and the line still said
`0 | pass`. A glossary that is not built, or enforcement switched off, now reads as skipped, and
a setup it cannot read reads as not covered.

### Added

- **`scripts/lib/metadata-branch.sh`.** One place that finds the metadata branch's name in
  HEAD's `sparkle-config.md`, picks the commit to read it from (`origin/<it>` first, resolved to a
  commit id so Git Bash does not rewrite `team/dev:<path>`), and reads a `sparkle-config.md`
  key. `scripts/quality-evidence.sh` uses it for the glossary, and `scripts/lib/approved-graph.sh`
  now uses it for the branch's name.
- **`tests/scripts/quality-evidence-naming.test.sh`**, 22 cases, each in a fresh repo laid out as
  a project with a metadata branch, and `tests/mutants/naming-from-script.tsv`, which breaks
  each rule below.

### Changed

- **naming-glossary's reading is `glossary-lint.sh`'s RENAME count, from the evidence script's
  own run.** `scripts/quality-evidence.sh` lints the files changed since HEAD (tracked and
  untracked, less `.sparkle/` and deleted files) against `.sparkle/c4/c4-glossary.md` on the
  metadata branch, and names `scripts/glossary-lint.sh` as the checker again. AMBIGUOUS findings
  never count. `glossary_enforcement: off` on the branch, no glossary there, or no file to check
  is `skipped`. No `metadata_branch` key, a branch that does not resolve, an unknown enforcement
  value, or a lint that exits 2 or contradicts its own count is `not covered`. A missing key
  means `warn`. It runs even when Scout dropped the standards step.
  `docs/quality-programme-design.md` § 27.
- **The agent's naming count is gone.** `agents/build-standards-agent.md` no longer prints
  `Naming findings:`, and the ledger's `naming:` field is gone from build Step 8a, Step 10's
  block, the no-spec block (`context/task-quality-steps.md`) and `templates/task-template.md`.
  The agent's naming findings stay in its report. The naming lens keeps Step 1 (under `block`
  its RENAMEs are the Blockers), and now says the evidence reading is the script's own run.
- **The lens-delivery downgrade checks the line's own checker** (§ 20), so a script reading is
  never `not covered — lens not delivered`.
- **Tests.** `tests/scripts/quality-evidence.test.sh` drops the `naming:` field and reads the
  naming line from the script; its fixture has no metadata branch, so the line reads not
  covered. `tests/mutants/lens-applies.tsv` loses `checker-naming-old` (that break is now the
  code) and `evidence-no-changed-files` and `evidence-pass-trusted` follow the lines they quote.

- **The user-facing docs describe Sparkle as it is at 19.5.1.** The last review pass (#227) was at
  17.0.0; 32 releases have shipped since. README.md, `docs/user-guide.md`, `docs/technical-guide.md`
  (a new diagram-first § 7 on the quality programme; the old § 7 is § 8), `CLAUDE.md` (tree notes,
  Subagents, a "Quality Dimensions You Choose" section), the project template, the Story Complete
  guide and the field guide now explain the quality programme: `quality.md`, the registry, lenses,
  evidence lines, the generated CI, ci-parity, and the sparkle profile, its pictures, its verdict and
  ignite's baseline. False claims are gone (a failing test "escalates to Opus", hard failures "route
  to a stronger model", a `cc` alias), as are history notes. Docs only; no version bump.

## [19.5.1] - 2026-11-05

On macOS's stock bash 3.2, the commit guard's lens check (C7) used to pass a phase whose
standards agent was handed no lens at all. It now fails there, and says to put bash 4 or later
first on PATH. Nothing changes under bash 4 or later.

### Fixed

- **C7 lenses-delivered no longer passes silently under bash 3.2.** `scripts/commit-guard.sh` is
  written for macOS's bash 3.2, but C7 runs `scripts/quality-lenses.sh`, whose associative
  arrays need bash 4. Under 3.2 `declare -A` failed, the loader printed nothing and exited 0, so
  C7 owed no lens: a phase whose last standards dispatch carried no lens text got `VERDICT:
  PASS` (reproduced in docker's `bash:3.2` image). The loader now checks `BASH_VERSINFO` before
  its first associative array and exits 2 with `needs bash 4 or later`, so C7 fails, and
  `--inject` stops instead of handing the standards agent an empty list. The rest of the guard
  is unchanged under 3.2: run by bash 3.2, the commit-guard suite's only failures are the cases
  C7 now refuses.

### Changed

- **C7's advice follows the loader's exit code.** Exit 1 (a `quality.md` that fails its check)
  still says to fix `quality.md`; any other exit, such as a bash too old, now says to fix what
  the loader reports and run the guard again.
- **Tests.** `tests/scripts/quality-lenses.test.sh` runs the loader's version line under a stand-in
  version and checks it comes before the first `declare -A`; `tests/scripts/commit-guard.test.sh`
  stands in a `bash` on PATH whose loader exits 2. Two more cases run a real old bash when
  `SPARKLE_OLD_BASH` names one, and print `skip` otherwise. Mutant rows:
  `tests/mutants/old-bash.tsv`. `tests/README.md` § Platforms says how to run them.
- **`docs/quality-programme-design.md`'s "At a glance" table reaches § 26.** It stopped at
  § 15; rows for § 16-26 are added in the same format, one line each.
- **The attestation record is parked in Phase 87 Wave 4** (ROADMAP.md, moved from Wave 3c). All
  10 human-attested dimensions have no checker and default `off`, QT8 bars `enforce` on them, and
  the profile does not count `advise`, so a record could only show a name. The item now names when
  to reopen it, the open questions to settle first, and the shape recommended for it.
  `docs/quality-programme-design.md` § 22 D7 says so.
- **Two contradictions in `docs/quality-programme-design.md` are fixed.** The "At a glance" row for
  § 6 now matches § 6 (anyone may set `n/a`; a project's own author may attest), and § 9's
  "twice the cadence" points to § 22 D2, which makes it concrete.

## [19.5.0] - 2026-11-05

A brownfield `/sparkle:ignite` now notices the quality tools a project already has (a coverage
config, a Dependabot or Renovate file, a linter's config, an OpenAPI document), and stops
offering to cover those dimensions as if nothing did. At the end of its quality step it shows
the project's first sparkle profile, with the list of those files beside it, and copies the
list into `quality.md`'s notes only if you say yes. A config file is never treated as a
reading: it never marks a target as met and never changes a mode.

### Added

- **The probe's `=== QUALITY ===` section** (`templates/sparkle-probe.sh`; ROADMAP.md Phase 87,
  Wave 3c, the baseline; `docs/quality-programme-design.md` § 26). One `covered: <dimension-id>
  <path>` line per config found: coverage.py, jest, vitest, nyc, c8 and Codecov configs →
  `diff-coverage` (the JavaScript ones only when they set a threshold); `.github/dependabot.yml`
  and Renovate's config files → `supply-chain`; ESLint, Ruff, flake8, Pylint, golangci-lint and
  RuboCop configs → `readability-complexity` and `code-smells`; an OpenAPI or Swagger document,
  found by its required root field → `api-compatibility`, with a `surface: api <path>` line.
  `covered: (none)` when there is nothing. Still read-only, stdout only.
- **`quality-topology-check.sh --covered <probe-output-file | id=path,...>`.** A covered
  dimension is never proposed, as an entry or as "nothing checks it yet"; it is listed as
  `covered outside Sparkle by <path>`, and no entry or mode comes from it. Works with or without
  `--propose`; an unknown id exits 2.
- **Ignite's topology step § 5** (`context/ignite/quality-topology.md`): runs
  `scripts/quality-profile.sh --ref <metadata_branch>`, shows the covered list beside the table,
  and asks once before copying it into `quality.md`'s `## Notes` (one `### <dimension-id>` per
  dimension, nothing under `dimensions:`).
- Tests: 26 probe cases over throwaway repos (each config kind, and none), 15 `--covered` cases,
  and `tests/context/ignite-baseline.test.sh` for the prose. `tests/mutants/quality-baseline.tsv`
  holds 50 breaks.

### Changed

- **Ignite's § 1 and § 2** read the probe's `QUALITY ===` section and pass its `covered:` lines
  to `--propose` with `--covered`; `ignite-flow.md` lists the new section and the picture.

## [19.4.0] - 2026-11-05

Sparkle can now answer one yes-or-no question a CI job can act on: does this project meet its
target on every quality dimension it enforces, with a reading that is still fresh?
`scripts/quality-profile.sh --verdict` exits 0 when it does and 1 when it does not, and names each
dimension that falls short: below its target, or with no fresh reading. Dimensions that only
advise are never counted, and nothing adds the dimensions up into a score. The profile's table
and rows still exit 0 whatever they show.

### Added

- **`quality-profile.sh --verdict`** (ROADMAP.md Phase 87, Wave 3c item 2a;
  `docs/quality-programme-design.md` § 25). Counts each `enforce` dimension that has not been
  only skipped lately. Exit 0 prints one `sparkles` line; exit 1 prints one tab-separated line
  per counted dimension that is below or hollow (`FAIL`, family, id, state, distance, note), then
  a `does not sparkle` line. A dimension hollow by design (human-attested, or a scheduled cadence
  with no readings file yet) fails, with its reason. Malformed evidence lines or a failing
  topology are exit 1 too, with their FAIL lines; asking for `--rows` as well is a usage error
  (exit 2). No override flag. § 25 shows the step a CI job runs; adding it to the generated
  workflow is a new ROADMAP.md item. `tests/scripts/quality-profile.test.sh` V1-V13,
  `tests/mutants/quality-verdict.tsv`.

### Changed

- **The `quality-profile.sh` header and usage line** describe `--verdict`, and say why the default
  exit stays 0 on a project that does not sparkle (the trust package and `/sparkle:go` read exit
  1 as bad evidence).

## [19.3.0] - 2026-11-05

The sparkle profile now has pictures. `scripts/quality-profile-svg.sh` takes the rows
`scripts/quality-profile.sh --rows` prints and draws a radar (one spoke per family, a ring for
the targets, the project's shape over it) and a drill-down for each family, with one bar per
dimension. It draws only what the rows say. Hollow, advise, not applied, none chosen and a
loosened target each have their own look, and the same rows always give the same files. No
command shows the pictures yet, and no picture adds anything up into a score.

### Added

- **`scripts/quality-profile-svg.sh`, the sparkle profile's pictures** (ROADMAP.md Phase 87,
  Wave 3c item 1b; `docs/quality-programme-design.md` § 24). It reads the rows from a file or
  stdin and writes `radar.svg` and `family-<family>.svg` for each of the nine families into
  `--out`, by default `.sparkle/.local/profile/`. A point's place on its spoke is the row's
  distance and a bar's length is the row's distance: nothing is worked out again. Each state
  has its own dash pattern (hollow dashed, with an open point; advise-only dotted; not-applied
  dash-dot; none-chosen sparse). An advise bar is pale, and an overridden target gets an amber
  diamond on the radar and a dashed tick in the drill-down. Rows that break the format (a field
  count, a state, mode or distance the format does not have, a row under the wrong family, a
  family name that is not a slug, not nine families) fail with exit 1 and nothing is written.
  The drawing is `scripts/lib/profile-svg.awk`, for Phase 71 to share if it ever draws a
  radar. `tests/scripts/quality-profile-svg.test.sh` checks the bytes are identical, each look,
  where points and bars land, the XML is well formed, and the real `quality-profile.sh` rows;
  `tests/mutants/quality-profile-svg.tsv` breaks each of those.

### Changed

- **ROADMAP.md Phase 87, Wave 3c:** item 1b is done and removed.

## [19.2.0] - 2026-11-05

The sparkle profile now shows up where people look. When `/sparkle:close` opens a pull request,
the trust package carries the profile's table, folded under its own heading, with the task being
closed counted as the newest reading; `/sparkle:go status` shows the same table for the whole
project. Both paste what `scripts/quality-profile.sh` prints, word for word. If the script fails,
its failure is shown in the table's place, never hidden and never written by hand.

### Added

- **The sparkle profile in the trust package and in `/sparkle:go status`** (ROADMAP.md Phase 87,
  Wave 3c item 1c; `docs/quality-programme-design.md` § 23). `context/close/trust-package.md`
  saves the task file as `<slug>.md` (any other name would count the task twice), runs
  `quality-profile.sh --ref <metadata_branch> --task` on it, and pastes the table in a folded
  `### Sparkle profile` subsection after `### Not covered`, outside the one-screen bound; on exit
  1 or 2 it pastes the script's output instead and adds a `### Not covered` line. `commands/go.md`
  runs it with no `--task` in the explicit `status` subcommand only (it reads every task file, so
  bare `/sparkle:go` skips it), and pastes the FAIL lines or the one error line the same way.
  `tests/context/quality-profile-wiring.test.sh` reads both files and runs the real script and
  `pr-body-guard.sh` B4 against throwaway repos; `tests/mutants/quality-profile-wiring.tsv`.

### Changed

- **The trust package names its task file.** The `--render` block now sets
  `TASK_FILE="${TMPDIR:-/tmp}/<slug>.md"` before fetching it, so the one file serves both
  scripts. The `/sparkle:go status` usage line says it shows the profile.

## [19.1.0] - 2026-11-05

Sparkle can now say where a project stands against the quality targets it chose, across all its
tasks. `scripts/quality-profile.sh` reads the newest reading for each chosen dimension from the
task files on the metadata branch, works out how far each is from its target (1.00 means met),
and marks a reading that has gone stale, a dimension that has not applied lately, a target the
project loosened, and a dimension only a person can judge. It prints a table now; the radar
picture and showing it in the trust package and `/sparkle:go` come next. No score adds anything
up.

### Added

- **`scripts/quality-profile.sh`, the sparkle profile's rows and text table** (ROADMAP.md Phase
  87, Wave 3c item 1a; `docs/quality-programme-design.md` § 22). `--ref <metadata_branch>` reads
  every task file on that branch in commit order, and phase order inside a task; `--task` lays a
  working copy over it as the newest. For each enforce or advise dimension: the latest pass/fail
  reading (skipped lines fall back to an earlier one), its distance from today's target, and its
  state (met, below, hollow when there is no reading or two later tasks recorded none, or not
  applied when it was only ever skipped). Nine family rows, each its weakest counted dimension;
  advise dimensions are shown and not counted; a family with nothing chosen says so; n/a
  dimensions are listed with their reasons. Human-attested dimensions stay hollow until an
  attestation record exists, and nightly, weekly and release ones until scheduled readings do.
  `--rows` prints the stable tab-separated rows items 1b and 1c will read. Same input, same bytes;
  exit 1 when a task's evidence lines or the topology fail their check; no override flag.
  `tests/scripts/quality-profile.test.sh` (a real throwaway repo with a real metadata branch),
  `tests/mutants/quality-profile.tsv`.

### Changed

- **The evidence-line reader is shared.** `scripts/quality-evidence.sh --render`'s reader moved
  to `scripts/lib/evidence-lines.awk`, which the profile reads with too. No change in output.

## [19.0.0] - 2026-11-05

The dedicated `sparkle-metadata` branch is gone. It was a team mode where Sparkle pushed its
bookkeeping straight to an unprotected `sparkle-metadata` branch and a generated GitHub Actions
workflow merged it into the protected `pr_target`. It did not work end to end: setup stopped at
the init commit because the branch was never pushed, the sync workflow never ran because GitHub
reads a workflow from the branch that was pushed and it was not there, and the workflow's
`Guard` job would have reverted the root files init writes. `/sparkle:ignite`'s "do you promote
through a dev branch?" question now sets `metadata_branch: dev`, `pr_target: dev` directly, the
classic multi-stage setup, which works and is unchanged. Single-branch projects see no change. A
config that still names `sparkle-metadata` is read as an ordinary branch name.

### Changed

- **`/sparkle:ignite`'s multi-stage answer goes straight to the classic `dev` setup**, with no
  second question (`context/ignite/ignite-flow.md` § Multi-Stage Promotion Question). The
  `## Git Configuration` block it writes to `product.md` drops its Routing Mode and Sync
  Automation lines.
- **§ Commit Init Writes' `.github/` rule keeps its condition and drops the lane.** It now names
  the two files ignite writes under `.github/` (the CI workflow and `CODEOWNERS`). They still join
  the init commit only when `pr_target` is `metadata_branch`, because the two can still differ:
  `context/branch-routing.md` supports a project whose code merges into a `pr_target` other than
  its `metadata_branch`, and `/sparkle:close` splits its pull requests for that case.
  `tests/context/ignite-github-routing.test.sh` and its mutant table follow.
- **`context/branch-routing.md` has one routing model.** The file's taxonomy bucket decides where
  a write lands; Core State reaches `metadata_branch` through a pull request.
- **`hooks/protected-branch-guard.sh` guards one rolling branch, `chore/sparkle-admin`.** Its
  BUG-10 and BUG-58 regression tests now use that name and still go red without their fixes.
- **`scripts/ci-parity.sh` reads every workflow file**, with no exception for the sync workflow.
  The mutant row that proves the generated `sparkle-quality-*.yml` files are read now breaks the
  file loop directly.
- Tests that used `sparkle-metadata` as an example of a metadata branch other than `main`
  (`commit-guard`, `scout-misses`, `step-dropped`, `task-model`) use `dev`.

### Fixed

- **`scripts/reference-guard.sh` R3 read prose between two backtick spans as a citation.** Its
  pattern could start a match at the closing backtick of one span, so on a line like
  ``Run `x` per the doc § 16, then `y` `` it failed " per the doc § 16, then " as a citation to a
  file that does not exist, and the same match used up the next span's opening backtick, so a real
  citation after it went unchecked. R3 now splits each line on its backticks and reads only the
  pieces a pair of backticks closes. Four cases in `tests/scripts/reference-guard.test.sh`;
  `tests/mutants/test-tooling-hygiene.tsv`.

- **`tests/.shellcheckrc` checked out with CRLF on Windows**, and shellcheck failed every run under
  `tests/` on it (SC1017) unless given `--norc`. `.gitattributes` now pins `.shellcheckrc` to LF.

- **Ten mutant rows' `<old>` text occurred more than once in its file.** Each hit the place its
  id names, because the tool replaces the first occurrence, but a copy added above it later would
  have moved the break. Four rows now carry enough of the line to occur once, and each makes the
  same edit as before. Three cannot, because two lines read the same, and each now says why in a
  comment; three pairs in `default-gates.tsv` repeat an `<old>` on purpose, to remove both
  occurrences. `tests/README.md` says how to write `<old>`.

### Removed

- **`context/metadata-branch-sync.md`**, the contract for the `Guard` and `Sync` workflow.
- **`/sparkle:doctor` C10 (dedicated-lane integrity) and C11 (sync automation present)**, and
  `--normalize`'s dedicated-lane step. The other checks keep their numbers, so the list goes
  from C9 to C12.
- **`/sparkle:ignite`'s scaffold for the lane**: creating the branch, writing
  `.github/workflows/sparkle-metadata-sync.yml`, patching a deploy workflow with a `memory_only`
  gate, the `sparkle:sync` and `needs-manual-review` labels, and the `CLAUDE_CODE_OAUTH_TOKEN`
  instruction.
- **The `sync_automation` config key**, which only recorded what that scaffold wrote
  (`templates/sparkle-config-template.md`, `context/sparkle-manifest.md`,
  `templates/CLAUDE-template.md`).
- The lane's passages in `CLAUDE.md`, `docs/technical-guide.md` and
  `docs/sparkle-and-story-complete-guide.md`.

## [18.18.1] - 2026-11-05

`/sparkle:ignite` now has one rule for every file it writes under `.github/`: the CI workflow,
the metadata sync workflow, a patched deploy workflow and `CODEOWNERS`. They go into the init
commit only when that commit's pull request lands on `pr_target`; otherwise ignite leaves them
uncommitted and tells you to commit them in a pull request to `pr_target`. Before, `CODEOWNERS`
went to the dedicated `sparkle-metadata` branch, where it was reverted, and the sync workflow
and deploy patch were committed nowhere.

### Changed

- **`context/ignite/ignite-flow.md` § Commit Init Writes states the rule for all `.github/`
  writes**, widened from 18.16.0's rule for the CI workflow alone, with the reason: the CI
  workflow runs on pull requests into `pr_target`, GitHub reads `CODEOWNERS` from a pull
  request's base branch, and `sparkle-metadata` may hold only `.sparkle/`. The sync-workflow
  scaffold, the CODEOWNERS offer and the CI offer (`context/ignite/quality-topology.md` § 4)
  point at it instead of saying where they commit. `tests/context/ignite-github-routing.test.sh`,
  `tests/mutants/ignite-github-routing.tsv`; the CI workflow's case and its three rows move there
  from `ignite-ci`.
- **The CODEOWNERS offer runs before the init commit**, so the same rule covers it, instead of
  after it with a separate "commit it the same way" step. The Learner Loop's "no" now goes on to
  the offer (`context/ignite/sbom-init.md`).
- **`commands/ignite.md`'s Usage list names the quality-topology step and the CI offer**
  (steps 6 and 7), which 18.16.0 added to the flow.

- **Phase 87 Wave 3b item 1b is deferred** (Marc, 2026-11-05). 28 dimensions have a CI cadence,
  all default to `off`, and only `accessibility` has a checker, which is an agent, not a script;
  a job per dimension would have nothing to run. The generated CI file keeps its "not covered"
  lines. 1b reopens when the first CI-cadence dimension gets a script checker. ROADMAP.md Phase
  87 Wave 3b; `docs/quality-programme-design.md` § 17.

### Fixed

- **In the dedicated `sparkle-metadata` lane, ignite's `.github/` files never reached
  `pr_target`.** `CODEOWNERS` rode the init pull request to `sparkle-metadata`, whose `Guard` job
  reverts any file outside `.sparkle/`, and GitHub would not have read it there for pull requests
  into `pr_target` anyway. The sync workflow and the deploy patch were left out of every commit
  with no word to the human. All of them now stay uncommitted, and the final summary says to
  commit them in a pull request to `pr_target`.

## [18.18.0] - 2026-11-05

The standards agent is now handed its lenses instead of being told to read them, and the
commit guard proves it got them. On the Hello World runs, none of the six standards dispatches
sent with the stock prompt read every lens it listed, yet each report said `pass` for every
lens. Now the session pastes the lens text into the dispatch, a hook re-hashes what was sent,
and a phase commit is refused when the last standards dispatch did not carry every lens. An
evidence line no longer says `pass` for a lens the agent never had. Every project that keeps
the standards step gets this new refusal; a normal run passes it. A script, not the agent, now
also decides whether the journey and API-docs lenses apply, so a task with no journey design or
no API records `skipped`, with the fact that ruled the lens out, where it used to record `pass`.

### Added

- **`scripts/quality-lenses.sh --inject`.** After the usual list, it prints each `load` lens's
  text between `=== LENS <id> sha256:<hash> ===` and `=== END LENS <id> ===`, for the session
  to paste. The format, the canonical text and the hash live in the new
  `scripts/lib/lens-block.sh`, shared by the loader, the hook, the guard and the evidence
  script. `docs/quality-programme-design.md` § 20.
- **The dispatch record says which lenses were sent.** `hooks/dispatch-record.sh` re-hashes
  each lens block in a dispatch prompt and adds a fifth field, `lenses=<id>:<hash>:ok` (or
  `:altered` when the text no longer matches its header). A dispatch with no blocks keeps the
  four-field line.
- **commit-guard C7 lenses-delivered.** Wherever C6 demands the standards agent, the guard runs
  the loader on the commit's own files and task file and refuses the commit unless the last
  standards dispatch of the phase carried every `load` lens at its file's hash. Each refusal
  names the lens and the fix: paste `quality-lenses.sh --inject`'s output, unedited, and
  dispatch again. No override.

### Changed

- **Step 8a pastes the lenses; the agent no longer reads them.** The standards prompt
  (`context/build-steps/step8a-standards-check.md`, and the no-spec path through
  `context/task-quality-steps.md`) gains a `## Lenses` section holding the loader's whole
  `--inject` output. The agent's Step 0.5 now applies every lens its prompt carries, reads no
  lens file, and its report adds `Lenses applied:`, one result per lens it was given.
- **An undelivered lens is not a pass.** `scripts/quality-evidence.sh` writes
  `not covered — lens not delivered to the agent` instead of `pass` for a lens the last
  standards dispatch did not carry at its file's hash. A `fail` is kept.
- **`tests/quality/default-gates.tsv`'s `loaded` rows** now point at Step 8a, which runs the
  loader, instead of the agent file, which no longer does. No row was removed. Their check now
  runs the loader for a task with an API flag, an LLM flag and a journey design, so every lens
  that loads only for some work is checked where that work is.
- **The loader decides when functional-completeness and documentation-accuracy apply.**
  `scripts/quality-lenses.sh` lists functional-completeness as `skip` unless the task has a
  `.sparkle/design/<slug>-*-user-journey.md`, and documentation-accuracy as `skip` unless
  `scripts/api-surface.sh` says yes; each line gives the fact. Before, it printed "applies
  always" for both and left the call to the agent, which got both wrong on a benchmark run.
  With no task file, the two skip (they are not security dimensions, so they fail open). Both
  lenses now say so, and the agent is told never to answer `n/a` for a lens it was handed.
  `docs/quality-programme-design.md` § 21.
- **The evidence line takes the loader's answer for every conditional lens.**
  `scripts/quality-evidence.sh` runs the loader on the task file and the files changed since
  HEAD. A lens it skipped reads `skipped — <its reason>` instead of the agent's `pass`, `n/a`
  or missing result (a blocking finding still fails). An `n/a` for a lens that applies reads
  `not covered`. C7 already owed only the lenses the loader lists as `load`, so a lens the
  loader ruled out is never "not delivered".
- **`benchmark/topologies/ui-api.quality.md`** explains, by its `accessibility` entry, why the
  entry stays `enforce` on a fixture with no UI (Marc's decision, recorded in § 16).

### Fixed

- **The evidence line's checker for observability, code-security and naming-glossary** is now
  the lens the agent was handed, as the registry lists, instead of the old observability
  checklist, the agent file and `scripts/glossary-lint.sh` (the agent may never run the script;
  having the evidence script run it is on ROADMAP.md Phase 87 Wave 3a). A test checks every
  line's checker against the registry.
- **Step 8a's startup reads** now say to batch the API checklists a pasted lens names, instead
  of "any `api-*-requirements.md`".
- **The lens-read count in § 16 and ROADMAP.md Phase 56** said 1 of 8 dispatches read its
  lenses. It was 2 full reads, both re-runs the session ordered, plus one near-full and one
  partial read on `main`.
- **`tests/mutants/fold3-orchestrator.tsv`** says its `orchestrate-back` row needs
  `--base 4a91411^1`.

## [18.17.0] - 2026-11-05

After each phase, the build now tells you which commands your GitHub workflows run that its own
checks did not, so a phase that is green in the session is less likely to go red on the pull
request. `/sparkle:doctor` also reports when the generated CI file has fallen behind the quality
topology or been edited by hand. Both are reports: neither stops a build. ROADMAP.md Phase 87,
Wave 3b, "Drift and parity"; `docs/quality-programme-design.md` § 19.

### Added

- **`scripts/ci-parity.sh`, the CI parity report.** It reads every `.yml` and `.yaml` file in
  `.github/workflows/`, pulls out each `run:` command (a `|` block gives one per line, joining
  `\` continuations and dropping comments; a `>` block, a quoted or a plain value gives one; a
  `run:` holding a mapping is skipped), and prints the ones not among the `--ran` commands it is
  given, each with its file and line, then a `ci: <N> of <M>` line. Matching is exact after
  collapsing spaces. `sparkle-metadata-sync.yml` is skipped; the generated
  `sparkle-quality-*.yml` files are read, so their stale commands show. Exit 0 whatever it
  finds, 2 on bad input. `tests/scripts/ci-parity.test.sh`, `tests/mutants/drift-parity.tsv`.
- **`/sparkle:doctor` C18, generated CI drift.** When a `sparkle-quality-*.yml` file exists, it
  runs `scripts/quality-ci.sh --check` and reports each QC failure as YELLOW, with the command
  that regenerates the file. No file reads ℹ INFO: nothing writes one until `/sparkle:ignite`
  runs the generator (item 1c).

### Changed

- **The verifier returns a `ci:` line and a `ci_not_run:` list** (build Step 7.4a), from
  `scripts/ci-parity.sh` run over the worktree with the commands it ran. They never change its
  `verdict`, start no fix loop, and go to the human at build Step 12 (on the no-spec path,
  before `Next likely`).

## [18.16.0] - 2026-11-05

`/sparkle:ignite` now offers to write the project's CI workflow. It shows the file that would
run the project's test, build and lint commands (the ones `/sparkle:build` Step 7 runs) on every
pull request, and writes it only when you say yes. On a later run it checks the workflow and asks
again only when the topology or the commands have moved. ROADMAP.md Phase 87, Wave 3b item 1c;
`docs/quality-programme-design.md` § 18.

### Added

- **Ignite offers the CI workflow** (`context/ignite/quality-topology.md` § 4). Every time the
  topology step runs, whatever the human answered there, it gathers the commands from where Step
  7 takes them (`standards.md` § Test Execution Strategy, `technology.md` § Development Commands)
  plus an install command for a fresh runner, has `scripts/quality-ci.sh` write a preview into a
  temporary folder, and shows it. A yes writes `.github/workflows/sparkle-quality-per-pr.yml` and
  runs `--check`; a no writes nothing and says to run `/sparkle:ignite` again; `edit` changes the
  commands. An existing workflow is checked with `--check` and compared with the preview first, and
  a current one asks nothing. With no test, build or lint command, ignite says what to record and
  setup goes on. `tests/context/ignite-ci.test.sh`, `tests/mutants/ignite-ci.tsv`.

### Changed

- **Where the workflow is committed** (`context/ignite/ignite-flow.md` § Commit Init Writes). It is
  project code, so it joins the init commit only when `pr_target` is `metadata_branch`, or on the
  unprotected path's direct commit. Otherwise it is left uncommitted and the summary says to commit
  it in a pull request to `pr_target`. The final summary gains a line for it.
- **ROADMAP.md Phase 87, Wave 3b item 1c is done.**

## [18.15.0] - 2026-11-05

A project's quality topology can now be turned into a GitHub Actions workflow, and checked
afterwards. `scripts/quality-ci.sh` writes `.github/workflows/sparkle-quality-per-pr.yml`: one
job that runs on every pull request the same test, build and lint commands `/sparkle:build`
Step 7 runs, so a pull request is held to the checks each phase passed. Its header records a
hash of the topology and of the file itself, and `--check` fails when the file is stale, edited
by hand, or leaves out a dimension the topology sends to CI. Nothing runs the script yet, so no
project's checks change. ROADMAP.md Phase 87, Wave 3b item 1a; `docs/quality-programme-design.md`
§ 17.

### Added

- **`scripts/quality-ci.sh`, the CI generator and its validator.** It reads the effective
  topology and writes one file with one job, `project-checks`, whose steps are the `--setup`,
  `--test`, `--build` and `--lint` commands it is given (a category with none reads `n/a`; with
  no test, build or lint command it refuses). A dimension set to `enforce` or `advise` at a CI
  cadence is listed as "not covered", with each of its registry checkers, until item 1b can run
  checkers in CI. `--check` runs QC1-QC7: the file set, the generated header, a hand edit (the
  body no longer matches `body-sha256`), a stale topology (`topology-sha256`), a checker the
  registry does not list, a CI dimension or checker left out, and a `project-checks` job that
  runs nothing. CRLF checkouts pass. `tests/scripts/quality-ci.test.sh`,
  `tests/mutants/ci-generator.tsv`.

### Changed

- **`quality-topology-check.sh --effective` prints a seventh column, the effective cadence**
  (the `quality.md` override, or the registry's). `scripts/taxonomy-lint.sh` reads the row with
  the extra field; the other readers already ignored trailing fields.
- **ROADMAP.md Phase 87, Wave 3b item 1 is split** into 1a (done here), 1b (a job per dimension,
  a file per cadence, scheduled runs and their issue) and 1c (`/sparkle:ignite` runs the
  generator).

## [18.14.1] - 2026-11-05

`/sparkle:close` no longer re-checks Scout's plan against code the task has already changed, so
it stops reporting a false failure on a finished task. Plan-time checking is unchanged.

### Fixed

- **Close re-ran Scout's plan gate and got a false G10 failure.** On a Hello World run
  (2026-11-04, `ui-api`), the close session set the feature's `status` line, then ran
  `scripts/scout-graph-check.sh` on the graph on its own initiative, and G10 failed:
  `dependents is 6, but scout-measure.sh reports 8`. G10 compares Scout's measured numbers with
  the code as it is now. That holds when Scout writes the graph; once the task has changed those
  files it fails by design, and its advice ("copy the script's numbers") would have overwritten
  the plan-time numbers `scripts/closeout-usage.sh` reports. Nothing told the session to run it.
  `commands/close.md`'s status step now says the `status` line is its only edit, to leave the
  numbers alone, and not to run the gate; `context/scout.md` S4 says the gate runs when Scout
  writes `tasks:` and nowhere else. Three new cases in `tests/scripts/scout-graph-check.test.sh`
  (W1-W3) check that S4 is the only instruction that runs the gate and that both files say so.
  The gate itself is unchanged. `docs/quality-programme-design.md` § 16, item 7b.

- **`scripts/reference-guard.sh` failed in the main checkout.** It found its markdown with a
  plain `find`, so it also read the git worktrees Claude Code keeps at `.claude/worktrees/<name>`
  inside the main checkout. Each is a copy of the repo at another commit, and their stale paths
  made the guard report FAIL there while it passed inside any worktree. A directory below the root
  that holds its own `.git` (a file for a worktree, a directory for a clone) is now another repo
  and is skipped. A plain clone has no such directory, so CI scans the same files as before.
  Four cases in `tests/scripts/reference-guard.test.sh`; `tests/mutants/reference-guard-worktrees.tsv`.

## [18.14.0] - 2026-11-04

The OWASP API and LLM security checks are now lenses, enforced by default, and a script, not
the standards agent, decides whether a change is API or LLM work. A project can turn either
off or down to advise in `quality.md`, and every phase's Trust Ledger now records both
results, so the trust package shows them like the other security reading. A project with no
`quality.md` gets the same checks as before, on the same kinds of change. ROADMAP.md Phase 87,
Wave 2 item 6b; `docs/quality-programme-design.md` § 16.

The standards agent's code-quality checks are lenses too: complexity, error handling, the
smells, architecture, performance, 12-factor configuration, API docs and journey compliance.
Each is a quality dimension a project can now turn off, down to advise, or up to enforce in
`quality.md`, and each phase's Trust Ledger records its result, so the trust package shows
every one of them. Defaults match what the agent did before: the six checks that could block
are enforced, the two that only ever reported (complexity, the smells) are advised. A project
with no `quality.md` is checked exactly as before. Wave 2 item 6c, § 16.

Scout now refuses a plan when the project's `quality.md` enforces a dimension nothing checks,
so a task that skips the spec meets the problem before any code is written, not after. A
project with no `quality.md` plans exactly as before. The Hello World benchmark fixture gains
two quality topologies a run can opt into, a small CLI and a UI plus an API; the default run is
unchanged. The fixture then ran for real, once per side: the default topology on this release
cost no more than on 18.13.0, the quality gate passed on all four runs, both topologies planned,
and the trust package listed each `off` dimension as not covered. Wave 2 item 7 (7a, 7b), § 16.

### Added

- **`scripts/api-surface.sh`**: does the change touch an API? Yes when the task file flags
  `REST API: Yes` or `GraphQL API: Yes`, or a changed file is an interface schema (OpenAPI,
  Swagger, AsyncAPI, protobuf, GraphQL); yes, marked `uncertain`, when the task file cannot be
  read. `llm-surface.sh`'s shape: exit 0, 1 or 2, and every answer prints why. No override
  flags. `tests/scripts/api-surface.test.sh`.
- **`scripts/lib/api-patterns.sh`**, the flag and schema patterns `api-surface.sh` and
  `scripts/adversarial-techniques.sh` now share. The techniques' output is unchanged.
- **Two lenses**: `context/lenses/api-security.md` (the OWASP API Security Top 10 tables in
  `api-rest-requirements.md` and `api-graphql-requirements.md`) and
  `context/lenses/llm-security.md` (the OWASP LLM Top 10 table in `api-llm-requirements.md`).
- **Trust Ledger fields** `api_security` and `llm_security` (`pass`, `blocking-<N>` or `n/a`),
  and an evidence line for each in `scripts/quality-evidence.sh`.
- **Eight more lenses** (6c), one per § 16 dimension: `functional-completeness.md` (user journey
  compliance), `resource-use.md` (performance), `fault-tolerance.md` (error handling),
  `operability.md` (12-factor configuration), `readability-complexity.md` (complexity),
  `structure-drift.md` (file organization and architecture), `code-smells.md` (library usage,
  type safety, idioms, consistency and the smells) and `documentation-accuracy.md` (API docs
  and integration tests), each under `context/lenses/` and named as its dimension's checker.
- **Eight more Trust Ledger fields** (6c), copied from the agent's new `Lens results:` line:
  `functional_completeness` and `documentation_accuracy` (`pass`, `blocking-<N>` or `n/a`),
  `resource_use`, `fault_tolerance`, `operability` and `structure_drift` (`pass` or
  `blocking-<N>`; their lens applies to every change, so `n/a` is refused), and
  `readability_complexity` and `code_smells` (a count of findings). `quality-evidence.sh`
  writes an evidence line for each; a ledger without them reads "not covered", never a pass.
- **Two quality topologies for the Hello World fixture** (7a):
  `benchmark/topologies/small-cli.quality.md` and `ui-api.quality.md`, each raising, lowering,
  turning off or marking n/a the dimensions such a project would, with its reason above each
  entry. `benchmark/harness.py` stages one as the fixture's `.sparkle/quality.md` when a run's
  config sets `quality_topology`; unset, the default, it stages none. The commands are in
  `benchmark/README.md` § Quality topologies.
- **`tests/quality/fixture-topologies.test.sh`** (7a): on each topology, an `enforce` dimension
  with no checker is refused at plan time (G16 on the fixture's no-spec task, T-005 on a spec
  task), and an `off` dimension reads "not covered" in the evidence lines and the trust
  package. The fixture with no topology is the control. `tests/python/test_benchmark_harness.py`
  pins the staging.
- **The fixture runs** (7b), recorded in `docs/quality-programme-design.md` § 16: the default
  topology on 18.13.0 (`main`) and on this release, and each topology on this release, four
  `claude` runs, N=1 each. Default: $7.63 → $4.23, 144 → 92 turns, 26m 53s → 12m 17s
  (`compare.py`: `cheaper`; within the ±25–35% single-run noise, and `main`'s run had a fix loop
  the branch's did not). Quality gate passed on all four. The runs also showed the standards
  agent opening its lens files in only 1 of 8 dispatches, on `main` too; recorded on Phase 56.

### Changed

- **`api-security` and `llm-security` default to `enforce`** in `context/quality-registry.yaml`,
  so the default topology is nine dimensions. Each lens loads only when its surface check says
  yes. `quality-topology-check.sh --propose` no longer proposes either.
- **`scripts/quality-lenses.sh`** takes `--task <task-file>` and the changed files and asks
  `api-surface.sh` and `llm-surface.sh`. A lens loads when any of its surfaces says yes and is
  skipped when all say no; a surface with no check yet still follows Wave 0 § 7.
- **`agents/build-standards-agent.md`** passes the task file and changed files to the loader,
  no longer runs `llm-surface.sh` itself, and reports `API security:` and `LLM security:`
  lines. Its § 13 keeps the API documentation and test checks. 575 lines, from 582.
- **`llm_surface`** may be `n/a`, when the project turns `llm-security` off.
- **`tests/quality/default-gates.tsv`** pins the two dimensions' gates.
- **Eight more defaults** (6c): `functional-completeness`, `resource-use`, `fault-tolerance`,
  `operability`, `structure-drift` and `documentation-accuracy` default to `enforce` (their
  section could raise a Blocker), `readability-complexity` and `code-smells` to `advise` (theirs
  only raised Major). The default topology is fifteen enforced and two advised, and each of
  the eight now has a unit (`count`), a threshold (`"0"`) and `agent-lens` evidence.
  `documentation-accuracy`'s cadence is `per-phase`, the cadence its lens runs at.
  `tests/quality/default-gates.tsv` pins the six enforced lenses (`loaded`).
- **`agents/build-standards-agent.md`** is 371 lines, from 575: its §§ 1-6 and 8-14, the
  maintainability smells and the API report section moved into the lenses. Step 2 is a table
  of criterion → lens, the Blocker list drops the four the new lenses now carry, and the completion signal
  gains a `Lens results:` line.
- **`scripts/scout-graph-check.sh` G16** (7a): the project's quality topology
  (`<root>/.sparkle/quality.md`, or `--quality <file>`) must pass
  `scripts/quality-topology-check.sh`; each problem it reports is a G16 line. No `quality.md`,
  no check. `context/scout.md` S4: a G16 failure is the human's to fix in `quality.md`, so Scout
  stops rather than editing it.

## [18.13.0] - 2026-11-04

The standards agent no longer decides what to check. Its observability, naming, security and
change-scope sections are now lenses, one file per quality dimension, and a script reads the
project's quality topology to say which of them apply. A project that turns a dimension off
stops being checked for it, and every report lists what was loaded and what was skipped, so a
missing check shows. A project with no `quality.md` checks exactly what it checked before.
ROADMAP.md Phase 87, Wave 2 item 6a; `docs/quality-programme-design.md` § 16.

### Added

- **`scripts/quality-lenses.sh`**, the stopgap lens loader. One line per lens: `load` or `skip`,
  the path, the dimension, its effective mode and why. A lens loads when its dimension is
  `enforce` or `advise`; an `advise` lens never blocks. A dimension that applies to only some
  surfaces fails closed when it is a security one and open otherwise, until item 6b wires in
  the surface facts. A `quality.md` that fails its own check exits 1. No override flags.
  `tests/scripts/quality-lenses.test.sh`.
- **Four lenses** in `context/lenses/`: `observability.md`, `naming-glossary.md`,
  `code-security.md` (the ASVS checklist, the configuration anti-patterns, the dependency audit
  and the Security Review report section) and `process-integrity.md` (change scope). Each is a
  checker of its dimension in `context/quality-registry.yaml`.
- **A `loaded` check in `tests/quality/default-gates.test.sh`**: the site runs the loader, and
  the loader, on a project with no `quality.md`, lists the lens. One row per lens.

### Changed

- **`agents/build-standards-agent.md`** runs the loader as its Step 0.5, reads exactly the lenses
  it lists, and copies the list into its report as `Lenses:`. The four sections moved out, so
  the file is 231 lines shorter. The glossary check that was its Step 0.5 is now the naming
  lens's Step 1. The Security, Observability and Naming summary lines are left out when their
  lens was not loaded.
- **Build Step 8a** (`context/build-steps/step8a-standards-check.md`) asks for the Security
  Review sections only when the code-security lens loaded, and for the `Lenses:` list always.
- **`tests/quality/default-gates.tsv`**: the observability checklist's and the glossary lint's
  rows moved their site from the agent to the lens that now carries them.

## [18.12.0] - 2026-11-04

A project's quality declaration now bites at plan time. When `.sparkle/quality.md` raises a
dimension to `enforce` (accessibility, say), every spec must carry an acceptance criterion
naming that dimension and what checks it, or `n/a — <reason>` when the task does not touch it,
and the lint gate refuses the spec otherwise. The criterion never restates the threshold, so
each number is written once. UI work gets an `AC-PERF` Core Web Vitals budget while `latency`
is on. A project with no `quality.md` sees no change. ROADMAP.md Phase 87, Wave 2 item 5;
`docs/quality-programme-design.md` § 15.

**Breaking**: in a project whose `quality.md` raises a dimension above its default, a spec
written before 18.12.0 has no criterion for it, so T-005 now fails it at `/sparkle:build`'s
phase gate until one is added (`**Verified by**: n/a — <reason>` is enough).

### Added

- **T-005, generalized** (`scripts/taxonomy-lint.sh`). A spec needs an AC block with
  `**Dimension**: <id>` and `**Verified by**:` for every dimension `quality.md` raises to
  `enforce` above its registry default. A criterion fails when it names an unknown, `off` or
  `n/a` dimension, has no `Verified by`, or has a bare `n/a`; a `quality.md` that fails its own
  check fails the lint too. A file with no `## Specification` is not asked for criteria. New
  `--quality <file>` option; left out, `.sparkle/quality.md` in the current directory, and a
  named file that is missing exits 2. `tests/scripts/taxonomy-lint-dimensions.test.sh`;
  `tests/mutants/declaration-bites.tsv`.
- **The Spec Writer writes a dimension's criterion** (`agents/spec-writer-agent.md`
  § Quality Dimension Criteria): `AC-PERF` for a performs-and-scales dimension, otherwise
  `AC-VERIFY`, naming the checker and never the threshold. For UI work while `latency` is
  `enforce` or `advise`, an `AC-PERF` block with a Core Web Vitals budget in the standard's
  "good" band at the 75th percentile ([web.dev](https://web.dev/articles/vitals)).
- **`scripts/quality-topology-check.sh --effective` gains a sixth column**, the registry's
  default mode, so a raised dimension can be told from one enforced by default.
- **`docs/quality-programme-design.md` § 15** records the four decisions.

### Changed

- **`AC-PERF` is Sparkle native** in `taxonomy://AC_PREFIX`, generated by the Spec Writer. It
  was labelled a project extension, although the linter already accepted it.
- **`AC-VERIFY` is legal in both Work Item Types.** Its NFR-only row is deleted from
  `taxonomy://APPLICABILITY`: it is the prefix a quality dimension's criterion takes, and an
  End-User feature had no other. T-008's reverse-direction case now uses `AC-INTEGRATION`.
- **`/sparkle:spec`'s two lint runs and the build phase gate pass `--quality`** with the copy
  of `quality.md` on `<metadata_branch>`, the one the Spec Writer read.
- **The TDD agent writes no test for a dimension's criterion** whose `Verified by` names
  another checker or says `n/a`; it lists it as `AC-id → <Verified by>`
  (`agents/build-tdd-agent.md`, `context/acceptance-criteria-requirements.md`).
- **`product.md`'s `[Uptime targets]` and `[Latency targets]` placeholders** are replaced by a
  line pointing at `quality.md`'s `availability-slo` and `latency`.

## [18.11.0] - 2026-11-04

Every built phase now records one evidence line per quality dimension the project chose: what
checked it, what it measured, against what threshold, and the result, or why it was skipped or
not covered. A script writes the lines from what the phase's checkers already returned, so no
model restates a number, and the trust package prints them, every dimension included, with a
"not covered" block when nothing was checked. A project with no `quality.md` gets lines for the
same seven dimensions it has always enforced. ROADMAP.md Phase 87, Wave 2 item 4;
`docs/quality-programme-design.md` § 14.

### Added

- **`scripts/quality-evidence.sh`.** Build Step 10 runs `quality-evidence.sh <task-file> <phase>`
  after writing the phase's Trust Ledger block. It inserts, above `phase_gate`, one line per
  dimension, `dimension | mode | checker | measured | threshold | result`, for every dimension
  `quality.md` names plus every one whose registry default is not `off`, then
  `quality_off_by_default: <N>`. Each measured value comes from a fixed table: regression-safety
  and functional-correctness from the verifier's `tests` less `preexisting_failures`,
  code-security from `standards.security`, observability and naming-glossary from the two new
  standards fields, test-effectiveness from `adversarial.guard`. `n/a` and a dropped step read
  `skipped — <reason>`; `off`, a missing field and a checker that reports no per-phase reading
  read `not covered — <reason>`. A field that is not a reading, or a `quality.md` that fails its
  check, stops it with nothing written; it refuses a block that already has lines.
  `--guard-exit <0|1>` fills `process-integrity`, which starts `pending` because
  `scripts/commit-guard.sh` runs after the block is written. `--no-spec` writes the same lines
  into a no-spec task's `## Quality Steps`. `--render` prints the trust package's Quality bullet
  and Not covered lines after checking every line (QE1 six fields, QE2 known id, QE3 mode, QE4
  result, QE5 once per phase). No override flag. `tests/scripts/quality-evidence.test.sh`;
  `tests/mutants/quality-evidence.tsv`.
- **`scripts/quality-topology-check.sh --effective`** prints one tab-separated row per registry
  dimension (id, effective mode, named or default, effective threshold, checkers), so the merge of
  defaults and `quality.md` overrides stays in one script.
- **`docs/quality-programme-design.md` § 14** records the five decisions behind the lines.

### Changed

- **The Trust Ledger block gains three fields**, each copied from a return that already exists:
  `standards.observability` (`pass|blocking-<N>|n/a`) and `standards.naming` (`<N>|n/a`) at
  Step 8a, and `adversarial.guard` at Step 8b. `templates/task-template.md`'s example shows them
  and the `quality:` lines. Build Step 12 fills `process-integrity` in the commit that records
  the phase gate.
- **The no-spec `## Quality Steps` block carries the same `{...}` fields**, and the no-spec path
  runs the script after the steps and fills `process-integrity` in a one-line commit once
  `scripts/commit-guard.sh` passes (`context/task-quality-steps.md`).
- **The trust package prints the Quality bullet from `--render`, verbatim**
  (`context/close/trust-package.md`). It replaces the "load/perf not measured" line and the NFR
  bullet Phase 64 planned (`docs/nfr-quality-dimensions-design.md` § 5 is marked superseded).

## [18.10.0] - 2026-11-04

### Added

- **Characterization testing in the adversarial verifier, waiting on Phase 60.**
  `scripts/adversarial-techniques.sh` adds `characterization` to `TECHNIQUES` when the task
  file's first `Work Item Type:` field is exactly `Technology`, read the way
  `scripts/taxonomy-lint.sh` reads it and only above the `## Trust Ledger`. No legal task carries
  that value until Phase 60 adds it, so today it never fires, and its `why:` line says so:
  `not run — Technology work-item type does not exist yet (Phase 60)`. A test with a fixture
  `Technology` task proves it fires; another runs every value in `taxonomy://WORK_ITEM_TYPE` and
  proves none does; a third goes red the day Phase 60 adds the value, so that reason gets
  rewritten. The agent's new Step 2c inverts the proof: the base ref's behaviour is the oracle,
  and a candidate proves parity, not correctness. It runs the affected unit-level tests at the
  base ref and at head, and a result that differs is a defect. A kept candidate passes at both
  refs and fails a hand-made change to the output it pins; one that does not is thrown away by
  the same AV3/AV4 proof. If the base ref will not build, it records `n/a — <reason>` rather
  than failing. Integration-level parity shows as "not covered" in the trust package until
  per-pr CI runs it (Phase 87 Wave 3b). ROADMAP.md Phase 87, Wave 1a is done.

### Changed

- **`scripts/adversarial-guard.sh` accepts `Technique: characterization`.** AV2's closed set is
  now `edge-case`, `fault-injection`, `contract`, `characterization`. Old logs pass unchanged.
- **The adversarial verifier's prompt is shorter around the new step.** The off-the-shelf-tools
  section folds into the opening paragraph, and the reasons the session's gate already gives are
  pointed at rather than repeated. With Step 2c, the file goes from 203 to 210 lines.

## [18.9.0] - 2026-11-04

A project can now say which quality dimensions it holds itself to, in one file of its own,
`.sparkle/quality.md`: per dimension `enforce`, `advise`, `off` or `n/a — <reason>`, with the
standard it is measured against. A script checks the file against the registry, and
`/sparkle:ignite` proposes entries from what the project is (a UI, an API, a model call, a data
store) and writes them only when a human says yes. A project with no `quality.md` behaves
exactly as before: the same seven dimensions are enforced. NFR tasks now name the standard
their threshold comes from. ROADMAP.md Phase 87, Wave 2 item 3; `docs/quality-programme-design.md` § 4.

### Added

- **`templates/quality-template.md`, the shape of `.sparkle/quality.md`.** A `dimensions:` list
  in the registry's YAML subset, one entry per dimension the project has a view on: `id` and
  `mode` (required), and `standard`, `threshold` and `cadence` to replace the registry's
  defaults. A dimension it does not list keeps its `default_mode`. A `## Notes` section holds
  free text per dimension, which nothing parses. `context/sparkle-manifest.md` lists the file as
  optional, and quality targets now live only there.
- **`scripts/quality-topology-check.sh` (QT1-QT8).** Fails a file with an unreadable line or no
  `dimensions:` list, an entry missing `id` or `mode`, a field outside
  `taxonomy://QUALITY_DIMENSIONS`'s new TOPOLOGY FIELDS block, an unknown or repeated id, a mode
  outside the closed set, `n/a` with no reason (or a reason on any other mode), an empty
  standard or a bare `none`, a threshold on a dimension with no unit or one that does not fit
  its unit, an unknown cadence, and `enforce` on a dimension nothing checks. It reports every
  problem in one run, and on a pass prints the effective `enforce`, `advise` and `n/a` lists.
  With no file it passes and prints the registry's seven. `--propose <surfaces>` prints the
  entries ignite offers: every dimension that applies to a detected surface and has a checker,
  as `enforce` with its pinned standard, with the ones nothing checks yet listed as comments. It
  reads the registry and quality.md with `scripts/lib/quality-registry-parse.awk` and the closed
  sets through `taxonomy_load_quality`, so nothing is parsed twice. No override flag.
  `tests/scripts/quality-topology-check.test.sh`; `tests/mutants/quality-topology.tsv`.
- **`/sparkle:ignite` proposes the topology** (`context/ignite/quality-topology.md`), on every
  path: from the surfaces the flow already found, from the brownfield and refresh explorers'
  new QUALITY block, and from any Non-Functional Requirements group an older `product.md` filled
  in (Performance becomes `latency`, Security `code-security`, Accessibility `accessibility`, and
  so on; each group's text is copied word for word into `## Notes`). It shows the whole file,
  asks once, and on yes writes it, runs the check, and removes the old product.md section.
- **`/sparkle:doctor` C17** runs the check: no file is INFO, a pass GREEN, a failure RED.

### Changed

- **`**Standard**:` is a required `### Verification Method` field** (`taxonomy://VERIFICATION_METHOD_FIELDS`,
  four fields become five). T-005 already checks that set, so the linter gains no logic; its
  message now counts the fields rather than saying "four". `none — <reason>` is legal. The task
  template and the Spec Writer say how to declare an SLO or an Apdex target in `Success metrics`,
  naming the dimension id (`availability-slo`, `latency`) and its standard. An NFR task file
  written before this release, with no `Standard` line, now fails T-005 until the line is added.
- **The Spec Writer reads `quality.md`** for a feature's NFR implications, instead of
  `product.md`'s NFR groups: each `enforce` or `advise` dimension the feature touches, with its
  standard and threshold; an `n/a` one with its reason; an `off` one as "not covered".
  `/sparkle:spec`, `/sparkle:brainstorm` and the research framing agent read it too.
- **`docs/quality-programme-design.md` § 3 now says `checker` is a list of paths**, which #247
  made it.

### Removed

- **`product.md`'s Non-Functional Requirements groups** (`templates/product-template.md`, eight
  groups behind `**Assessed**: no`), and with them `scripts/placeholder-scan.sh`'s separate count
  of `Assessed: no` lines and `/sparkle:doctor` C12's note about it. The brownfield explorer no
  longer writes NFRs into product.md, and the documentation agent no longer updates them there:
  a human sets quality targets.

## [18.8.0] - 2026-11-04

### Added

- **Contract testing in the adversarial verifier.** `scripts/adversarial-techniques.sh` adds
  `contract` to `TECHNIQUES` when the task crosses a service boundary: a changed production file
  is a client, adapter or gateway module (by its file name, or a `clients/`, `adapters/` or
  `gateways/` folder; a bare `client/` folder is a web front end and does not count), or an
  interface schema (`openapi*`, `swagger*`, `asyncapi*`, `.proto`, `.graphql`); or the task file
  flags `REST API: Yes` / `GraphQL API: Yes`, or names OpenAPI, Swagger, AsyncAPI, gRPC, protobuf,
  a webhook, or an external or third-party API, service or system. A bare "API" does not fire.
  Like fault injection, it is a keyword check, and the `why: contract:` line names the file or
  task-file line that fired it, or says why it did not (Phase 87 Wave 0 D1). The agent's new
  Step 2b breaks the agreement at that boundary (a field renamed, missing or mistyped, an
  unexpected null, an undeclared status code) and proves the code rejects it or tolerates it by
  design. When the contract is in a file, that file is the oracle; Phase 91's spec-versus-code
  drift test builds on that check rather than a second one. ROADMAP.md Phase 87, Wave 1a.
- **Property-based candidates.** Step 2 of the adversarial verifier now lets the stack's existing
  property-based framework (Hypothesis, fast-check, proptest, …) generate its candidates, never
  adding one. A generated candidate needs the same clean-pass / variant-fail proof. No new step,
  no new gate.

### Changed

- **`scripts/adversarial-techniques.sh` takes the task file as a third argument**, required:
  `<repo> <base-ref> <task-file>`. It reads the file down to its `## Trust Ledger` (or
  `## Quality Steps`), so its own earlier `why:` lines never decide the next run. Build Step 8b
  and the no-spec quality steps pass `.sparkle/tasks/<slug>.md`. The shipped task template does
  not fire it; a test pins that.
- **`scripts/adversarial-guard.sh` accepts `Technique: contract`.** AV2's closed set is now
  `edge-case`, `fault-injection`, `contract`. Old logs pass unchanged; a contract candidate that
  also passes the broken variant still cannot be kept (AV4).
- **The adversarial verifier loads the API requirement pages only when `TECHNIQUES` names
  `contract`**, instead of when it judges that the task file names APIs.

## [18.7.0] - 2026-11-03

Sparkle now has one list of every quality dimension it knows: 53 of them, each with the question
it asks, the files that check it, its pinned standard and what an unmodified project gets. A
script holds that list to the repo, so a dimension cannot point at a checker that is gone, and
two dimensions cannot claim one id or one checker. Nothing reads the list at run time yet, so no
project sees a change; Wave 2 item 3 (a project's own `.sparkle/quality.md`) is its first
reader. ROADMAP.md Phase 87, Wave 2 item 2; `docs/quality-programme-design.md` §§ 2-3.

### Added

- **`context/quality-registry.yaml`, the registry.** One entry per id, in the Wave 0 entry shape
  (`id`, `family`, `asks`, `applies_when`, `evidence`, `checker`, `default_standard`,
  `default_mode`, `cadence`, `unit`, `threshold`, `direction`, and an optional `fallback`).
  Today's seven enforced dimensions are the only `default_mode: enforce` entries, and each lists
  as `checker` exactly the gates `tests/quality/default-gates.tsv` pins for it. Phase 64's five
  (`accessibility`, `api-security`, `llm-security`, `latency`, `availability-slo`) name pinned
  standards (WCAG 2.2 AA, OWASP API Security Top 10 2023, OWASP Top 10 for LLM Applications 2025,
  Apdex 1.1 with Core Web Vitals, the Google SRE book's SLO chapter) and default to `off`, as do
  the other 41. Wave 1's checklists are named as checkers but stay `off`: the OWASP API files for
  `api-security`, `api-llm-requirements.md` and `llm-surface.sh` for `llm-security`, and
  `adversarial-techniques.sh` for `technique-breadth`; `code-security` names OWASP ASVS 5.0.0,
  which its checklist now cites. `checker` is a list, because one dimension can have several gates
  (`process-integrity` has six); one path still belongs to one dimension only. Cadence defaults:
  dependency and licence scans and flake detection `nightly`, spec lint and documentation
  accuracy `per-pr`.
- **`taxonomy://QUALITY_DIMENSIONS`** in `context/canonical-taxonomy.md`: the 53 ids by family,
  the registry's fields, and the closed sets for surfaces, evidence, modes, cadences, units and
  directions. `scripts/lib/taxonomy-sets.sh` reads it in one pass (`taxonomy_load_quality`).
- **`scripts/quality-registry-check.sh`, the validator (Q1-Q9).** Fails on a checker path that
  does not exist, a repeated id, one checker claimed by two dimensions, two entries claiming to be
  the fallback, a field or value outside its closed set, an id with no entry, a family the id
  does not sit under, and a dimension enforced by default with no checker. No override flag.
  `scripts/lib/quality-registry-parse.awk` reads the YAML subset, so nothing needs installing.
  `tests/scripts/quality-registry-check.test.sh` runs it in CI and cross-checks the registry
  against `default-gates.tsv` both ways; `tests/mutants/quality-registry.tsv` breaks it 30 ways.

### Changed

- **`tests/quality/default-gates.test.sh` reads the default dimensions from the registry**
  instead of a literal list, as its own comment said it would once the registry existed.

## [18.5.0] - 2026-11-03

The standards check now reviews API and LLM code against two named, pinned security standards
instead of a list nobody had audited: the [OWASP API Security Top 10
(2023)](https://api-security.owasp.org/editions/2023/en/0x11-t10) for REST and GraphQL work, and
the [OWASP Top 10 for LLM Applications (2025)](https://genai.owasp.org/llm-top-10/) for code
that calls a model, runs an agent or offers tools. Each finding cites its item ID (`API1:2023`,
`LLM06:2025`). Whether the LLM checklist loads is decided by a script, never by the agent, and
the decision is logged in every review. ROADMAP.md Phase 87, Wave 1b item 1;
`docs/nfr-quality-dimensions-design.md` §§ 3.3-3.4.

### Added

- **`context/api-llm-requirements.md`.** The same shape as the two API files: when to load it,
  the notes an LLM integration must carry (pinned model, where prompts live, which input is
  untrusted, each tool and who authorizes it, where output goes, limits), and a ten-row table
  for the OWASP LLM Top 10, 2025 edition, each row with when it applies, what to check, and when
  it is a Blocker. A control kept only in a prompt does not count. Written so Phase 87 Wave 2's
  lens move can lift it as it is.
- **`scripts/llm-surface.sh`, the load condition.** It reads the changed files and the task file
  and says `llm-surface: yes` (exit 0) when a code file imports a known LLM or agent SDK
  (Python, JavaScript/TypeScript, Go, Java, C#, Ruby, Rust), calls a hosted LLM endpoint, or
  drives a model's tool calls, or when the task declares `**LLM Integration**: Yes`. Otherwise it
  says `llm-surface: no` (exit 1) with what it checked. Documentation files are skipped. LLM
  security is a security dimension, so it fails closed (`docs/quality-programme-design.md` § 7):
  a task file it cannot read is a yes marked `uncertain`, and a usage error (exit 2) still loads
  the checklist. It is a heuristic, as decision D3 accepted: revisit the pattern list only if the
  benchmark shows a real false rate. 49 cases in `tests/scripts/llm-surface.test.sh`, each pattern family
  with a near-miss control; `tests/mutants/llm-surface.tsv` breaks it 27 ways.
- **An OWASP API Security Top 10 (2023) section** in `context/api-rest-requirements.md` and
  `context/api-graphql-requirements.md`: ten rows, what to check and when it is a Blocker, with
  GraphQL's version moved from routes to resolvers, fields and query shape (depth limits,
  aliases, introspection). Each file's Standards Check Checklist gains one line for it.
- **`**LLM Integration**: Yes`**, the declared surface, in `context/stages/spec.md` § 6 beside
  the REST and GraphQL flags.

- **A test pins the gates an unmodified project runs today.** `tests/quality/default-gates.tsv`
  lists them, keyed by the seven default dimensions in `docs/quality-programme-design.md` § 2: 28
  rows, each a gate and the place it runs (the build steps, the no-spec path, close, the hooks).
  `tests/quality/default-gates.test.sh` checks each one is still wired in: the agent's
  `subagent_type` literal at its step, the script's `bash ${CLAUDE_PLUGIN_ROOT}/...` call, the
  hook's registration in `hooks/hooks.json`, and, by running `scripts/commit-guard.sh` on a
  fixture, that C6 demands exactly the four workers on a spec build and on the no-spec path. A
  mention in prose does not count. A missing gate fails with a line naming it and its dimension.
  `tests/mutants/default-gates.tsv` unwires each gate in turn. Every later Wave 2 item must keep
  it green. No shipped file changes. ROADMAP.md Phase 87, Wave 2 item 1.

### Changed

- **`agents/build-standards-agent.md` ends 31 lines shorter.** § API Context Loading always runs
  `scripts/llm-surface.sh` and loads the LLM file on exit 0 or 2, and the report's Summary carries
  the script's first line. Item 13's inline REST and GraphQL checklists, copies of the context
  files' own Verification Checklists, are replaced by a pointer to those files.
- **The Trust Ledger's `standards:` line gains `llm_surface: yes|no`**, so each phase's
  decision is in the phase record (`context/build-steps/step8a-standards-check.md`,
  `step10-memory.md`, `templates/task-template.md`; the no-spec path's Quality Steps block in
  `context/task-quality-steps.md`). `scripts/capture-facts.sh` reads only
  `rule_violations_fixed` from that line, so nothing that parses it changes.

Still open: the design record's § 9 exit check (a real API phase's review cites an OWASP API
item by ID) needs a real API phase, so it waits for Phase 15.

## [18.4.0] - 2026-11-03

### Added

- **Fault injection in the adversarial verifier, chosen by a script.** A new
  `scripts/adversarial-techniques.sh <repo> <base>` decides which attacks Step 8b runs, from the
  diff, before the agent is dispatched: `mutation` and `edge-case` always, and `fault-injection`
  when a changed production line (not a test file, not prose) carries an error-handling keyword
  (`try`/`except`/`catch`/`raise`/`throw`, retry, backoff, timeout, fallback, circuit breaker,
  `err != nil`). It reads committed, uncommitted and untracked changes, added and removed lines,
  and prints a `why:` line for every technique, fired or not, which the session copies into the
  Trust Ledger as `techniques_resolved` (Phase 87 Wave 0 D1). The agent's new Step 2a makes the
  dependency the phase wraps fail (an exception, a timeout, a malformed response, a dropped
  connection) with the project's own mocking library, never a new dependency, and only at the
  seam the phase added (D2). Each candidate still has to pass Step 3's clean-pass / variant-fail
  proof. The agent returns a `techniques_run:` line, each kept test names its technique, and the
  trust package prints the techniques run and lists, under `### Not covered`, any technique a
  phase resolved but did not run. `tests/scripts/adversarial-techniques.test.sh`,
  `tests/mutants/adversarial-techniques.tsv`. ROADMAP.md Phase 87, Wave 1a.

### Changed

- **`scripts/adversarial-guard.sh` reads an optional `Technique:` line per block.** Absent, it
  means `edge-case`, so every log written before this change passes unchanged; the existing
  fixtures in `tests/scripts/adversarial-guard.test.sh` were not edited and still pass. AV2 also
  fails a `Technique:` outside `edge-case`, `fault-injection`. No new check (Wave 0 D4): AV3/AV4's
  proof is the same whatever pass wrote the candidate, and a test shows a fault-injection
  candidate that also passes the broken variant cannot be kept (design § 11.4). The guard prints a
  count per technique, never gated.

## [18.3.2] - 2026-11-03

### Fixed

- **The E2E walk now checks WCAG 2.2's 2.5.8 Target Size (Minimum).** It is the one WCAG 2.2
  AA rule axe-core has (`target-size`), and axe 4.10.2 ships it switched off, so a walk never
  checked it while the report named WCAG 2.2 AA as its target. `agents/e2e-walker-agent.md` now
  calls `axe.run` with `target-size` turned on, through axe's `rules` option.
  `context/wcag-criteria.md` says so; the AAA, experimental and deprecated rules stay off. A new
  case in `tests/context/wcag-criteria.test.sh`, and a row in `tests/mutants/wcag-criteria.tsv`
  that removes the option, prove it. ROADMAP.md Phase 87, Wave 1b.

## [18.3.1] - 2026-11-03

### Changed

- **The standards agent's security checklist cites OWASP ASVS 5.0.0.** Each item in
  `agents/build-standards-agent.md`'s Code-Level Security Checklist, and the Dependency Security
  Audit, now carries the ASVS requirement it maps to and that requirement's level, e.g.
  `[1.2.4 L1]` for parameterized queries. The version is pinned and linked to the
  [v5.0.0 release](https://github.com/OWASP/ASVS/releases/tag/v5.0.0_release); every ID was
  checked against the text at that tag. An item ASVS has no requirement for is marked
  `[Sparkle]`: fail-fast rejection and ten of the twelve 12-factor configuration items. The
  target level is stated once: L1 by default, L2 for auth, payment or personal-data work. What
  the agent checks does not change. ROADMAP.md Phase 87, Wave 1b.

## [18.3.0] - 2026-11-03

Mutation testing now reaches six more languages, and a project has one place to record its
mutation setup. Before this, a C#, Scala, PHP, Ruby, C/C++ or Swift phase quietly got
`mutation: n/a`, because the adversarial verifier's tool table stopped at five languages.
ROADMAP.md Phase 87, Wave 1c (was Phase 25).

### Added

- **Six languages in the mutation tool table** (`agents/build-adversarial-verifier-agent.md`
  Step 1): C# / .NET (Stryker.NET), Scala (Stryker4s), PHP (Infection), Ruby (`mutant`, free for
  open source only), C / C++ (Mull) and Swift (Muter). Each was checked against its own docs and
  repository on 2026-11-03 and had a release or commit within the last month. The table gains a
  **Config file** column, filled for all eleven rows from each tool's docs. Other languages, such
  as Kotlin, Elixir, Dart and Haskell, were not checked and still get `mutation: n/a`.
- **`### Mutation Testing` in `templates/standards-template.md`**: tool, config path, the date a
  baseline was set, and the sweep command, shaped like `### Test Commands`. Only new projects get
  it; an existing `standards.md` is not touched.
- **`/sparkle:doctor` C16, mutation config present.** It reads the config path from
  `standards.md`, or looks for the files in the tool table's new column, and reports what it
  finds. It is ℹ INFO in every case, never YELLOW, RED or GREEN, because a sweep is an occasional
  diagnostic, not a gate. The check is prose, like most of doctor's checks, so there is no new
  script and no test.

## [18.2.0] - 2026-11-03

Each accessibility finding in an E2E report now names the WCAG success criterion it breaks,
such as "1.4.3 Contrast (Minimum), AA", and the report names its target, WCAG 2.2 AA, with a
link to the W3C Recommendation. Before, a finding showed only axe-core's `impact` level.
ROADMAP.md Phase 87, Wave 1b.

### Added

- **`context/wcag-criteria.md`.** A table from each success-criterion tag the vendored
  axe-core 4.10.2 can emit (`wcag143`, `wcag1412`, ...) to its number, title and level in WCAG
  2.2, checked against the [W3C Recommendation of 12 December 2024](https://www.w3.org/TR/WCAG22/),
  plus the rule for writing the report's `WCAG` line. A finding from an axe `best-practice` rule
  says `none — axe best-practice rule, not a WCAG success criterion` rather than inventing a
  criterion; 4.1.1 Parsing says it was removed in 2.2; an AAA criterion says it is above the
  target. The file also says what it does not cover: a clean axe run is not conformance, and
  axe's default run leaves `target-size` (2.5.8) and the AAA rules off (18.3.2 turns
  `target-size` on).
- **`tests/context/wcag-criteria.test.sh`** holds the table to `vendor/axe.min.js` itself: every
  criterion tag axe can emit has one row, no row names a tag axe cannot emit, each tag matches
  its number, and the level axe gives each rule equals the lowest level the table gives its
  criteria. Refreshing axe without the table turns it red. `tests/mutants/wcag-criteria.tsv`
  has 14 breaks.

- **A `shellcheck` gate in CI.** A second job in `.github/workflows/tests.yml` runs
  `shellcheck -S warning` over every tracked `.sh` file, using the copy preinstalled on
  `ubuntu-latest`. Every current finding is fixed or marked on its own line with a reason;
  `tests/.shellcheckrc` turns off SC2034 for `tests/` only, because `tests/lib/assert.sh` reads
  the `STATUS` and `OUTPUT` a test sets. Shipped scripts gain comment lines only. With BUG-17's
  unquoted `trap` put back, the gate fails with SC2064. `tests/README.md` § shellcheck.
  ROADMAP.md Phase 54.

- **BUG-42 is pinned as not a bug.** The 2026-09-26 hunt suspected that a `?` or `*` in
  `CLAUDE_PLUGIN_ROOT` would act as a wildcard in `hooks/auto-approve-plugin-reads.sh`'s boundary
  check, so the hook would approve reads outside the plugin. It does not: both comparisons quote
  the root, and inside `[[ ]]` a quoted value matches literally. Three cases in
  `tests/hooks/auto-approve-plugin-reads.test.sh` prove it (a `?` root does not match `x` below
  the root or as the root itself; a path holding the literal `?` is still approved), and
  `tests/mutants/auto-approve-plugin-reads.tsv` removes each quote to show the cases go red. No
  shipped file changes. ROADMAP.md Phase 85 is done.

- **The quality programme's decisions are written down.** `docs/quality-programme-design.md` is
  Phase 87's Wave 0 record, and every later wave reads it first. Acceptance criteria are split by
  kind: behaviour stays in the task file, and quality targets live only in a new
  `.sparkle/quality.md`, which replaces `product.md`'s `Assessed` NFR groups. The 52 dimensions
  become a closed set of 53 ids in nine families. `advise` never blocks. A failed scheduled CI run
  opens a GitHub issue. The profile keeps no public badge. Both design records' open decisions
  are settled, and each of the seven testing techniques has an owner. Docs only. ROADMAP.md
  Phase 87, Wave 0 is done.

### Changed

- **The E2E walker copies axe's `tags` onto each accessibility finding** (`axe_tags`); the
  synthesizer writes a `WCAG` line from them using the table; `templates/e2e-report-template.md`
  gains that line and an `Accessibility target` header line (`n/a` in entry-point mode). Severity
  still comes from `impact`, and when `/sparkle:verify` runs is unchanged.

- **ROADMAP.md Phases 63, 64, 90, 92 and 98 are merged into Phase 87, the quality programme.**
  The six phases were one piece of work around a dimension registry, so they are now one phase in
  five waves: Wave 0 settles every open decision in one design record; Wave 1's three tracks
  (adversarial passes, security and accessibility checklists, mutation housekeeping) can run at
  any time; Wave 2 builds the registry in order; Wave 3's three tracks add checkers, generated CI
  and the sparkle profile; Wave 4 has what is left. Each item is sized for one PR, and the phase
  carries the rules a session follows and a kick-off prompt per wave, so each item can run in a
  new session. The queue drops five rows, and § Where the old numbers went maps each old number
  to its wave. The full original text is at `git show b63ce10:ROADMAP.md`.

- **The bug-hunt cases live beside their siblings.** `tests/bug-hunt/`'s 80 cases moved into
  the test file for the script or hook each one checks (`tests/hooks/`, `tests/scripts/`,
  `tests/tools/context-status-line/`), each under a "Bug-hunt regression cases" heading with
  its BUG-id, comment and control. `gate.sh` is gone: `mk_repo` takes an optional
  directory name in place of its `mk_bare_repo`, `protected_repo` passes one through in place
  of `mk_sparkle_repo`, and the moved cases use their new file's own path variables and
  `run_hook`/`run_pr_guard`. Test layout only; no shipped file changes. ROADMAP.md Phase 54.

### Fixed

- **`claude_hook_session_end.test.sh` could not fail on the exit code.** Each case ran
  `cd "$repo" && OUTPUT=$(…); cd - >/dev/null` and then read `STATUS=$?`, the exit code of
  `cd -`, so a hook that exits non-zero passed every "always exits 0" check. The `cd` now runs
  inside the command substitution; with a stub hook that exits 3, the file goes from 1 failure
  to 6. `sparkle-probe.test.sh` had the same `cd` shape and gets the same change. shellcheck
  SC2164 pointed at both.

## [18.1.0] - 2026-11-03

The last five words the Phase 65 vocabulary audit retired are gone from the plugin. *Memory*
collided with Claude Code's own memory, *entry lane* and *metadata lane* named lanes that no
longer ship, *term pack* had no meaning outside Sparkle, and *archive* was the old name for
closing a task. ROADMAP.md Phase 103.

**Nothing a project owns moves.** The renamed paths and the probe key are the plugin's own. A
project's existing `.sparkle/futures-ledger.md` keeps its old header line ("per archived task");
only new ledgers get the new one, and nothing reads that line.

| Was | Is now |
|---|---|
| `context/memory-manifest.md` | `context/sparkle-manifest.md` |
| `context/ignite/memory-refresh.md` | `context/ignite/refresh.md` |
| `context/entry-lane.md`, *the entry lane* | `context/preflight.md`, *the preflight* |
| probe keys `memory_exists`, `porcelain_memory` | `sparkle_exists`, `porcelain_sparkle` |
| *metadata lane* | *metadata branch* |
| *term pack* | *glossary excerpt* |
| *archive* (closing a task), *Archive Strategy* | *close-out*, *Close Strategy* |

### Changed

- **The three context files move with `git mv`**, and every citation follows: the commands,
  `CLAUDE.md`, `README.md`, the templates, and `docs/` guides. `scripts/reference-guard.sh`
  proves no path points at an old name.
- **`templates/sparkle-probe.sh` prints `sparkle_exists` and `porcelain_sparkle`**, and
  `context/ignite/ignite-flow.md` reads them. No fallback reads the old keys.
  `tests/templates/sparkle-probe.test.sh` now also fails if `memory_exists` or
  `porcelain_memory` comes back.
- **`ignite-flow.md`'s § Scaffold the Dedicated `sparkle-metadata` Branch** is renamed together
  with the citation in `commands/doctor.md`.
- **Close-out prose and output say *close-out*.** `context/close/orphaned-files-cleanup.md`
  ("CLOSE-OUT GATE", "Close-out aborted."), `context/close/merge-and-pr.md` and
  `context/ignite/ignite-flow.md` ("Close Strategy", matching the `close_strategy` key),
  `commands/close.md`'s close-out heading, `context/discovery.md` and `commands/go.md` (which
  still listed the old `archive` command), and the comments and trend messages of
  `scripts/futures-ledger.sh` and `scripts/structure-scan.sh`. `.sparkle/c4/archive/`,
  `.sparkle/.archive-drift/` and `git archive` are not the verb and are unchanged.
- **`ROADMAP.md` Phase 103 is done** and leaves the queue, which renumbers. Phase 51's dictionary
  gains *preflight*.

## [18.0.0] - 2026-11-03

The `creative` names are gone: the design step's task-file section, field, spec sub-header,
taxonomy anchor and directory all say *design*, the name the command has had since 6.0.0. The
config key `archive_strategy` is now `close_strategy`, matching `/sparkle:close`. ROADMAP.md
Phase 102, from the Phase 65 vocabulary audit below.

**Breaking for any initialized project.** Every rename moves something a project owns:

| Was | Is now | What has to move |
|---|---|---|
| `## Creative Phases` | `## Design Decisions` | the section in every task file that has one |
| `**Creative Phase Required**:` | `**Design Required**:` | the field in every task file's spec |
| `### Creative Exploration Needed` | `### Design Exploration Needed` | the spec sub-header (and its bold-key form) |
| `taxonomy://CREATIVE_PHASE_TYPE` | `taxonomy://DESIGN_TYPE` | nothing in a project; the anchor is the plugin's |
| `.sparkle/creative/` | `.sparkle/design/` | the directory and every design record in it |
| `archive_strategy:` | `close_strategy:` | the key in `.sparkle/sparkle-config.md` |

No migration ships, and the old names are not read anywhere: Sparkle has one user and no
project written with the old names to carry forward. A task file left with `## Creative Phases`
gets the generic `scripts/taxonomy-lint.sh` T-009 warning, and the plan view and build's design
gate do not see its open design until it is renamed. A missing `close_strategy` makes
`/sparkle:close` ask which strategy to use, as it always has for an unset key.

### Added

- **`tests/mutants/phase102.tsv`**: three breaks of the rename (the old section name back in
  `TASK_SECTIONS`, the parser's old section match, `scout-ready.sh`'s old directory), each
  killed by `tests/scripts/taxonomy-lint.test.sh` or `tests/scripts/scout-ready.test.sh`.
- **The vocabulary audit (ROADMAP.md Phase 65), decided 2026-11-03 by Marc.**
  `docs/design-records/2026-11-03-vocabulary-audit.md` puts each Sparkle-coined term to one test,
  *does industry already have a word for this?*, with a checked source for every "yes", the cost
  of renaming it, and the verdict. Eleven terms stay (walker, synthesizer, Scout, Iron Law, Trust
  Ledger / trust package, phase gate, close-out, capture, futures ledger, Tier 0, rolling admin
  PR) and become Phase 51's dictionary. Eight are rejected and listed so they are not brought
  back: *spike card*, *spike artifact*, *creative phase*, *Memory* for `.sparkle/`, *archive* for
  closing a task, *entry lane*, *metadata lane*, *term pack*.

### Changed

- **The `creative` cluster is renamed to *design*, all together.** `context/canonical-taxonomy.md`
  (`TASK_SECTIONS`, `SPEC_SECTION_HEADERS`, `DESIGN_TYPE`), `scripts/lib/task-phases.awk` (the
  open-design record `D`), `scripts/scout-ready.sh` (where it looks for a design record),
  `templates/task-template.md`, the four design agents, the commands and context files that
  read or write the section or the directory, `README.md`, `CLAUDE.md` and the three guides.
  Prose follows: a *creative phase* is a *design decision*, and the step is the *design step*.
  `context/memory-manifest.md`'s note on why `creative/` kept its name now records the rename.
  `templates/claude_transcript_to_md.py` is unchanged: its `creative` is the old slash command's
  name, matched in old session logs.
- **`archive_strategy` → `close_strategy`** in `commands/close.md`,
  `context/close/merge-and-pr.md`, `context/ignite/ignite-flow.md`,
  `templates/sparkle-config-template.md`, `templates/CLAUDE-template.md`, the user guide, and the
  Hello World fixture's `sparkle-config.md`. Not `merge_strategy`: git uses that for its own
  merge algorithms.
- **ROADMAP.md Phase 102 is done** and leaves the queue, which renumbers. Phase 51's dictionary
  gains *design*.
- **ROADMAP.md Phase 65 is done; its renames are Phases 102 and 103, at the head of the queue.**
  102 is a major version through a hard gate: the `creative` task-file names become `design`, and
  `archive_strategy` becomes `close_strategy`. 103 is a minor version of internal path and prose
  renames: `memory-manifest.md`, `memory-refresh.md` and `memory_exists`, `entry-lane.md` to
  `preflight.md`, *metadata branch*, *glossary excerpt*, and *close-out* for archive as a verb.
- **`docs/` drops the retired words where the guides used them.** The user guide no longer calls
  `.sparkle/` "Memory" (Claude Code uses that word for CLAUDE.md and auto memory); its section 22
  heading, glossary and doctor table follow, and the doctor rows now match `commands/doctor.md`'s
  own "uncommitted Sparkle edits". *Spike artifact* becomes *options analysis* in
  `docs/guiding-principles.md` and `docs/agentic-archaeology-design.md`, and
  `docs/technical-guide.md` says *metadata branch*.

## [17.0.3] - 2026-11-03

`scripts/agent-registry-guard.sh` now fails when an agent file sits in a subfolder of `agents/`.
Before, such a file was skipped without a word: the guard only read `agents/*.md`. ROADMAP.md
Phase 52 is closed.

### Fixed

- **`scripts/agent-registry-guard.sh` A3: an agent `.md` in a subfolder of `agents/` fails the
  gate.** A1 and A2 glob `agents/*.md`, so a file moved to `agents/<dir>/` at any depth dropped
  out of both checks, and Claude Code makes the subfolder part of the agent's name, so
  `sparkle:<file>` would not reach it either. A3 names each such file. A loud failure, not
  recursion, per `docs/design-records/2026-11-02-agent-fold-design.md` § 8. Non-`.md` files in
  a subfolder register no agent and are not flagged. A tree whose only agents are in subfolders
  is a FAIL naming them, not the "no agent files" usage error. Five new cases in
  `tests/scripts/agent-registry-guard.test.sh`; `tests/mutants/agent-registry-guard.tsv` holds
  five breaks of the check, all killed.

### Changed

- **ROADMAP.md Phase 52 closed (Marc, 2026-11-03).** The auto-build rebuild condition moved, word
  for word, into § Dropped's *Unattended-mode hardening* entry; the task-file `creative` →
  `design` rename moved to Phase 65 (Vocabulary audit), noting its cost only grows; the
  `skills/`-layout test was dropped, since the lane-folder reorg it gated was superseded by Phase
  97, and Phase 79 gained a line on whether its new files are commands or skills. The queue
  renumbers from Phase 65.

## [17.0.2] - 2026-11-03

`/sparkle:build`, `/sparkle:spec` and the TDD agent carry about 4 KB less text: history notes,
rationale and lines a step already says. Nothing a command or agent does changes. ROADMAP.md
Phase 11, the last of its lossless items.

### Changed

- `commands/build.md` 29.6 → 27.9 KB: the "why the session runs it" history, version notes on
  removed agents and fields, and the worktree script's four-argument form, which a build never
  uses (`context/git-operations.md` documents it). The "why the verdict is a second commit"
  paragraph is shortened to its rule. Also drops "bootstrap from the repo default branch" from
  where the config is read: nothing in the plugin does that, and 17.0.0 removed the same claim
  from `entry-lane.md`.
- `commands/spec.md` 26.6 → 25.8 KB: the "most important step" banner (its one instruction,
  load the acceptance-criteria requirements, stays), a repeated dispatch note, a rationale
  quote, and a Next Steps list the final display already prints.
- `agents/build-tdd-agent.md` 24.9 → 24.3 KB: a history note, a test-priority list the test
  categories below it already order, a type-safety bullet the static-typing bullet already
  covers, and an author's cross-reference.

## [17.0.1] - 2026-11-03

Sparkle loads about 20 KB (roughly 5,000 tokens) less on a typical no-spec task — task, verify and
close plus the standards agent — and a build phase with service code loads a 3 KB observability
checklist instead of a 20 KB file. Nothing changes in what any command or agent does. ROADMAP.md
Phase 11, lossless half.

### Added

- **`context/observability-checklist.md`** — the one copy of the observability checklist, blocker
  list and quick reference. The standards agent kept its own fuller copy and also loaded the whole
  requirements file; it now loads only the checklist, and only for service code. The architecture
  agent reads it too. The TDD agent still loads the full requirements, since it writes the code.
- **`context/close/ux-patterns-freshness.md`** and **`context/close/structural-observations.md`** —
  `/sparkle:close`'s two conditional advisory steps, moved word for word. Each step's skip check
  stays in `commands/close.md`, so the text loads only on a close that runs it.

### Changed

- `commands/close.md` 43.6 → 34.7 KB: the two moves above, the Futures Ledger's rationale trimmed
  (every rule kept), and the Creates/Updates lists and v2 history dropped from its Sparkle
  Integration (each path is in the step that writes it).
- `agents/build-standards-agent.md` 40.0 → 35.5 KB: the Review Checklist dropped (it restated
  Step 2's sixteen checks), the two worked report examples merged into one template with the same
  headings and verdict lines, check 12 pointing at the observability checklist.
- `context/entry-lane.md`, read whole by every command, 5.4 → 4.1 KB: "A command that stops
  part-way" (already in `subagent-dispatch.md` and `CLAUDE.md`) and "What a command still writes
  for itself" (now in `CLAUDE.md` § Adding Commands) moved out.
- `commands/task.md` 22.3 → 19.9 KB: the Workflow Summary diagram and the Creates/Updates/References
  lines its steps already state. `commands/reflect.md` lost its v2 history note.
- **Docs sweep (ROADMAP.md Phase 94).** Two shipped files carry text-only fixes, with no behaviour
  change: `templates/CLAUDE-template.md` (command Purposes copied from each command's
  `description:`, the verify capture listed, where a task's kept steps live) and
  `skills/benchmark-compare/SKILL.md` (the cost rates are verified; the only baseline predates
  Scout). The rest of the sweep is repo docs.

## [17.0.0] - 2026-11-03

Sparkle no longer stops you after every minor update: the version check now stops a command
only when the project's Sparkle files are from an older **major** version, and every command
runs it the same way. The `/sparkle:plan` and `/sparkle:ship` redirects are gone, which is why
this is a major release. **Action:** run `/sparkle:ignite` once in each project to stamp 17.x;
a project on 16.x is stopped until you do. Use `/sparkle:spec` and `/sparkle:close` in place of
the two removed names. This is ROADMAP.md Phase 11 work (less surface).

### Added

- **`context/glossary-loader.md`** — the glossary term-pack procedure, written once. `build`,
  `design`, `roadmap`, `spec` and `task` each carried their own ~57-line copy, already
  drifting in wording; each now keeps only what differs for it (scope, who receives the
  block, where new terms are looked for). About 200 lines lighter; no behaviour change.
- **`scripts/command-table-check.sh`** (repo-only): fails when `CLAUDE.md`'s `## Commands`
  table and `commands/*.md` disagree: a command file with no row, a row with no command file,
  a duplicated row, or a Purpose that differs from the file's `description:` (backticks
  aside). Every command file needs a row; with the redirects gone there is no exemption, and
  a test proves a "Moved to" stub gets none. Its test runs it against the real repo, so CI
  enforces it. Breaks of it are in `tests/mutants/command-table.tsv`.

### Changed

- **The version check is one step of the shared prologue** (`context/entry-lane.md`
  § The version check), and it stops only on an older major version. Before, `brainstorm`,
  `roadmap` and `spec` each carried a copy that stopped on any major.minor difference (so
  near-daily), and no other command checked at all. `ignite` (it writes the stamp) and
  `doctor` (it reports a missing one) skip it. A pre-release stamp such as the benchmark
  fixture's `0.0.0-fixture` never stops a command.

### Fixed

- `commands/roadmap.md`'s `version activate` display suggested `/sparkle:spec <feat-slug>`;
  spec takes a task slug. It now names the first ready task, as the plain display already did.
- `commands/design.md`'s completion display printed a `Ledger:` line from the workflow graph
  removed in 11.0.0. Gone.
- Stale phase references: `context/canonical-taxonomy.md` cited Phase 21 for `max` effort; the
  adversarial verifier and its step file cited Phase 25, now merged into Phase 63.

### Removed

- **`commands/plan.md` and `commands/ship.md`**, the redirect stubs left by 12.0.0. Use
  `/sparkle:spec` and `/sparkle:close`.

## [16.5.0] - 2026-11-03

The commit check now proves every phase dispatched its own workers, not just that each worker
ran once for the task, so phase 2 of a build can no longer skip the adversarial verifier on the
strength of phase 1. And `/sparkle:spec` now hands the Spec Writer the summary
`/sparkle:research` writes, so a research run's chosen direction reaches the spec. Not
breaking, and no action is needed. This closes ROADMAP.md Phase 96.

### Added

- **`/sparkle:spec` reads the research handoff.** `/sparkle:research` option A has written
  `.sparkle/research/<work_slug>-<artifact_slug>-handoff.md` "for the Spec Writer" since 1.0.0,
  but no command read it. `commands/spec.md` Step 3.1 now pastes it into the Spec Writer's prompt
  when the slugs match (the newest, if there are several), and `agents/spec-writer-agent.md`
  § Research Handoff says how to use it: ADOPTs are the direction, open Unknowns stay open and
  LOW confidence, MVEs are candidate first steps, and an approved design wins where the two
  disagree. A `--topic` run's handoff still reaches no command; `/sparkle:research` says so.

### Changed

- **`scripts/commit-guard.sh` C6 is per phase.** A worker's dispatch counts only if the hook
  logged it at or after the committer time of the commit the checked one is built on. A phase
  is one commit, and every repair after a guard FAIL amends it (now stated in Step 11 and
  `commands/build.md` rule 2), so that parent is where the phase began. Before, phase 1's four
  dispatches satisfied C6 for every later phase of the same task. A worker logged only before
  the boundary gets its own message ("dispatched ... only before this phase began"). A root
  commit has no boundary. Five new cases in `tests/scripts/commit-guard.test.sh`; four breaks in
  `tests/mutants/per-phase-dispatch.tsv`.

### Phase 96 measurements (no code change)

- **`reflection-agent`**, re-read from the three `hello-world-9.3.1` baseline runs with today's
  `metrics.py`: $0.15-$0.18 a dispatch, 7-9% of the run, `delegation_margin_usd` -$0.05 to
  -$0.09, and the same work priced inline at Opus rates $0.10-$0.16. No cost case either way;
  whether to fold it is now a ROADMAP.md Phase 27 item.
- **`build-documentation-agent`** cost $0.01 a phase on Haiku in both fold 3 runs (16.4.0), so
  moving its work into the Sonnet TDD agent cannot save money; no run pair was needed.
- **`spec-writer-agent` and the four `design-*` agents** need a Level 2+ fixture or a real
  project; that measurement moved to ROADMAP.md Phase 27.
- **`metrics.py`'s double dispatch count** no longer occurs: it came from an agent dispatching
  workers, which no agent can do since 16.4.0, and both fold 3 runs counted one per dispatch.

## [16.4.1] - 2026-11-03

A build in a project with C4 docs now actually checks them for drift. The documentation agent
was told to dispatch the C4 verifier, but it has no tool to dispatch with, so the check never
ran. Not breaking, and no action is needed.

### Fixed

- **The C4 drift check runs.** `agents/build-documentation-agent.md` Step 8.4 told the agent to
  dispatch `c4-verifier-agent`, but its tools (`Read, Write, Edit, Glob, Grep, Bash`) include no
  Agent tool, and no Sparkle agent can dispatch another. The agent now finds the changed source
  directories and the manifest's settings and returns them; the build session dispatches the
  verifier in `drift` mode (`context/build-steps/step9-documentation.md` § C4 drift check) and
  puts its one-line result in the Step 12 phase summary. The check still never fails a phase.
- **`README.md`'s cost headline.** It claimed a measured 55% cost reduction from moving
  orchestration off the Opus main loop, which v16.4.0 reversed. The headline now states the
  tiering, and the Tiered Orchestration section gives the fold's measured cost (+19% and +26%
  for a one-phase build against 9.3.5) and says a multi-phase build has not been re-measured.

### Changed

- **`scripts/agent-registry-guard.sh` A2 also reads `context/`.** The build's step files hold
  its dispatches (the four C6 workers, the documentation agent and now the C4 verifier), and A2
  read only `commands/` and `agents/`, so a misspelled agent name there passed. Ten `context/`
  files carry dispatches; all resolve. One new test; one break in
  `tests/mutants/doc-agent-c4.tsv`.

## [16.4.0] - 2026-11-03

`/sparkle:build` runs its phase in your session instead of handing it to a build-orchestrator
agent. The same gates and the same four checked workers run; the session dispatches them, asks
you directly when it needs a decision, and asks you to approve the phase at the end. The
orchestration now runs on your session's model, and on a multi-phase task the session carries
each phase's worker returns unless you start a fresh one per phase. The dispatch record also
files a build's workers under the right task when your main checkout sits on another task's
branch, and `/sparkle:task --full`, broken since v15.0.0, reaches the build again. Not breaking, and no action is needed. Fold 3 of
`docs/design-records/2026-11-02-agent-fold-design.md`, the last of the four.

### Changed

- **`commands/build.md` is the step runner.** It runs the whole entry lane, Step 0.4 (earlier
  phases approved; was Step 2.4, moved ahead of the phase gate so an open gate is asked before
  the gate's backstop check refuses it), Steps 0.5-11 for one phase, and Step 12, the human phase
  gate (was Step 5). Every gate, the State Tracking rule, the Guard & Recovery Log, the Artifact
  Seam Check, the Recovery Ladder, the glossary and SYSTEM PATTERNS loaders, the progressive
  step-file table, the Step 7 verifier delegation and spec-gate decision, the dispatch
  conventions and the Step 2 graph-entry and task-model read moved in from the agent. A decision
  the agent returned as `DECISION_NEEDED` is now asked with AskUserQuestion in the session;
  the Recovery Ladder's last rung stops and asks the human instead of returning `ESCALATION`.
- **Every worker dispatch carries a line that is only `slug: <slug>`** (Steps 3, 7, 8a, 8b, 9
  prompt templates), beside the `WORKTREE (…)` line, which stays: the session's shell, and every
  worker, start in the main checkout, not the build's worktree.
- **The Trust Ledger block's shape** moved to `context/build-steps/step10-memory.md`, and **the
  commit guard** (C1, C3, C6, the exit-code rules, the "no paired-test check" note) to
  `context/build-steps/step11-git-completion.md`, which now runs it before the push. Step 11's
  "STOP HERE" goes to Step 12 instead.
- **`phase_gate` still starts `pending`, and the verdict is still its own small commit.** The
  phase commit is pushed and guarded before the human is asked, so a session that ends at the
  question loses nothing and the next run's Step 0.4 asks it from the branch.
- **`context/capability-shapes.md`: the `orchestrate` shape is dropped** (seven shapes to six).
  With it gone, no Sparkle agent holds `Task` or `Agent`, so no agent can dispatch another.
  `tests/scripts/agent-registry-guard.test.sh` pins it: the shipped map has no `orchestrate`
  heading, and a new test checks every agent lists its tools without `Task` or `Agent`. The
  test file's own fixture copy of the shape set is left at seven: it tests the parser, not the
  shipped set.
- **`context/model-selection-strategy.md`**: the Build Orchestrator row and the "thin
  dispatcher" note are gone; the note now says no command pins its model, so the build's
  orchestration runs on the session's.
- **Wording**: every build-path mention of the orchestrator now says "you" or "the session":
  the step files, `subagent-dispatch.md`, `batched-context-loading.md`,
  `output-token-discipline.md`, `cacheable-prompt-layout.md`, `git-operations.md`,
  `model-map.md`, `iron-law.md`, `task-quality-steps.md`, `phase-gates.md`,
  `phase-gates/reference-integrity.md`, `entry-lane.md`, the `build-*` agents (their
  descriptions now say "Dispatched by /sparkle:build and /sparkle:task"), `commands/reflect.md`,
  `spec.md`, `design.md`, `templates/task-template.md`, script comments and test comments.
  Historical records keep their wording.
- **Docs**: `CLAUDE.md`, `README.md`, `docs/technical-guide.md` (§ 2b, § 3's tiering diagram, the
  capability map's six shapes), `docs/sparkle-and-story-complete-guide.md` (§ 20, the agent
  table, and the sentence that said `/sparkle:close` and `/sparkle:reflect` run on fixed tiers:
  no command pins a model), `docs/guiding-principles.md`, `skills/benchmark-compare/SKILL.md`.
- **Run pair (the merge gate, record § 8 row 3).** Two `/sparkle:task --full` runs on the
  Level 1 fixture (labels `fold3-task-full-a` / `-b`, Opus 5.5, `metrics.py` modeled cost) against
  E1a (`e1a-task-full-3`, 9.3.5). Quality gate: both reached the human phase gate with all four
  C6 workers dispatched under the right slug, `commit-guard.sh` exit 0, and the phase's Trust
  Ledger block written with `phase_gate: pending`. Cost: $3.40 and $3.31 against E1a's $2.40,
  above the ±35% band's $3.24. The runs are not like for like: both also ran Scout (scout-agent
  $0.24 / $0.23 plus about $0.33 more main-loop setup), which 9.3.5 did not have. The build
  alone (main loop from `/sparkle:build` on, plus its workers) cost $2.21 and $2.10 against
  E1a's $1.76 (+26%, +19%). Its orchestration line rose from $0.64 (E1a's main-loop build turns
  plus the Sonnet orchestrator) to $1.17 and $1.25 per phase, above the record's +$0.2 to
  +$0.4 estimate. The adversarial verifier, the largest worker line, fell from $0.78 to $0.66 and
  $0.49. A first run before the `--full` fix below stopped at build's phase gate ($1.33).

### Fixed

- **`hooks/dispatch-record.sh` takes the slug from a prompt line that is only `slug: <slug>`
  first**, then the cwd's `feature/*` / `task/*` branch, then the old loose prompt match.
  Before, the cwd's branch won. The dispatching session sits in the main checkout (a build
  worktree defaults outside the project, and a subagent starts in the main conversation's
  working directory), so when that checkout was on another task's branch the build's
  dispatches were filed under the other task: this build's C6 failed, or the other task's C6
  passed for work it did not get. The hole predates the fold; the fold made the session the
  dispatcher. Six new cases in `tests/hooks/dispatch-record.test.sh`; four breaks in
  `tests/mutants/fold3-orchestrator.tsv`.
- **`/sparkle:task --full` reaches the build again.** Since v15.0.0 a no-spec task file has
  no `## Implementation Roadmap`, and `/sparkle:build`'s phase gate check 1 refuses a task
  without one ("Run /sparkle:spec first"), so `--full` stopped at the gate on every no-spec
  task; the old orchestrator ran the same gate. With `--full`, `/sparkle:task` Step 4.2 now
  writes a one-phase roadmap named for the graph entry's goal, and build's Step 0.5a uses the
  main checkout as the build directory when the task's branch is checked out there (a no-spec
  task builds on a direct branch, and `git worktree add` refuses a branch that is already
  checked out). Found by the fold's first benchmark run.

### Removed

- **`agents/build-orchestrator-agent.md`** (700 lines). The roster is 35 agents.

## [16.3.5] - 2026-11-02

`/sparkle:research` writes its option-A planning handoff itself instead of sending it to an agent.
The file, its path and its shape are the same; one cold start is gone, and the session that just
wrote the options analysis is the one that summarises it. Not breaking, and no action is needed.
Fold 4 of `docs/design-records/2026-11-02-agent-fold-design.md`.

### Changed

- **`/sparkle:research` Step 7c** writes `.sparkle/research/<work_slug>-<artifact_slug>-handoff.md`
  inline. The agent's whole output contract moved into the step: the sections to draw from, the
  four rules (distill only, carry reconciled verdicts verbatim, never promote Pattern Candidates,
  keep it compact), the exact file template with its ≤3 caps and the no-ADOPT fallback, and the
  one-line report of what it carried.
- **Step 7c now says plainly that nothing loads the handoff automatically.** The agent's
  description said `/sparkle:spec`'s Spec Writer reads it; neither `commands/spec.md` nor
  `agents/spec-writer-agent.md` reads `.sparkle/research/`, and no version since 1.0.0 did.
  `README.md` says the same.
- **Docs and references**: `CLAUDE.md` (tree and Research Agents list), `README.md`,
  `docs/technical-guide.md` (the fan-out table; `research` owns 10 agents),
  `docs/sparkle-and-story-complete-guide.md` (the agent table), `context/capability-shapes.md`.
- **ROADMAP.md**: Phase 96 loses the fold 4 item and gains one: decide whether `/sparkle:spec`
  reads the handoff, or option A stops writing it. Phase 53's PR3 item names the Step 7c file
  instead of the agent.

### Removed

- **`agents/research-planning-handoff.md`** (61 lines). The roster is 36 agents.

## [16.3.4] - 2026-11-02

`/sparkle:build` checks the TDD agent's work the same way the no-spec path does: one run of the
tests the change can affect, and a failure goes back to the TDD agent's fix loop. The batch-test
agent and its own loop are gone. Builds reach the same result with one less agent and one less
loop. Not breaking, and no action is needed. Fold 2 of
`docs/design-records/2026-11-02-agent-fold-design.md`.

### Changed

- **Build Steps 5-6 are now Step 7.0, one affected-test run**
  (`context/build-steps/step7-integration-verification.md`). The orchestrator runs the affected
  tests itself, with no agent, right after Step 3. A red run re-dispatches the TDD agent with
  `Trigger: Step 7 affected tests`, so its fixes count against Step 7's existing ceiling of 2
  (shared with test, build and lint fixes). Step 7's regression path now re-dispatches the TDD
  agent instead of a "focused Batch Test Agent". The orchestrator no longer dispatches workers in
  parallel anywhere.
- **`scripts/investigation-guard.sh` I9**: the `batch-<id>` loop and its ceiling of 3 are gone.
  A `batch-*-iter-*.md` log left by an older build now has no ceiling (I1-I8 still check it), and
  nothing writes or passes such logs now.
- **`scripts/model-tier-lint.sh` L3** covers the TDD agent only (it covered the Batch Test agent
  too).
- **The TDD agent's fix-loop entry** names the affected-test run as a re-entry point and adds
  `Step 7 affected tests` to its `Trigger:` list. `context/model-map.md` § The rescue drops the
  Batch Test agent's `START_ITERATION` / `FIXES_LEFT` hand-off; the TDD agent already numbers its
  logs on from the highest one.
- **Docs and references**: `CLAUDE.md`, `README.md`, `docs/technical-guide.md` (the fix-loop
  diagram), `docs/sparkle-and-story-complete-guide.md`, the completion checklists, the Step 11
  summary, `error-handling.md`, `subagent-dispatch.md`, `model-selection-strategy.md`,
  `capability-shapes.md`, `environment-management.md` (its `.env` rules move under the TDD agent)
  and `reflection-agent.md`'s table.
- **ROADMAP.md**: Phase 96 loses the fold 2 item, and also "Decide whether C6 should also require
  batch-test, and how a skipped batch is recorded": the agent is gone, so the question is too.
  Phase 27's audit item no longer names the agent as a clear pass. Phase 38's item for
  `build-batch-test-agent.md` becomes the same step on the TDD agent's fix-loop re-entry.

### Removed

- **`agents/build-batch-test-agent.md`** (233 lines) and the three step files that dispatched it:
  `context/build-steps/step5-test-batching.md` (39), `step6-test-execution.md` (187) and
  `parallel-execution.md` (55).
- **Speculative standards and docs on green batches** (Step 7.7, and its notes in Steps 8a and 9).
  With one affected-test run there are no batches still fixing for it to overlap with.

## [16.3.3] - 2026-11-02

`/sparkle:build` creates a missing worktree with one script call instead of starting a Haiku
subagent to make that call. Builds behave the same; one agent and one cold start are gone. Not
breaking, and no action is needed. Fold 1 of `docs/design-records/2026-11-02-agent-fold-design.md`.

### Changed

- **Build Step 0.5 runs `scripts/worktree-setup.sh` directly**
  (`agents/build-orchestrator-agent.md` Step 0.5b). It prunes stale worktree records first,
  reads `WORKTREE_PATH=` from the script's stdout (so a suffixed path from a name collision is
  used as-is), and turns exit 1 (git failed) or exit 2 (usage error, or a state to resolve by
  hand) into `status: ESCALATION` with the script's own message. No retry, no override. Step
  0.5a now also refuses a protected branch as an explicit first check, and treats a `prunable`
  worktree entry as no worktree.
- **ROADMAP.md**: Phase 52's recursive-guard item is reshaped to "fail when any `.md` sits under
  a subfolder of `agents/`" (still not built). Phase 96's "decide whether to drop the fold phase"
  is replaced by the decision (fold it, 2026-11-02) and the remaining folds 2-4 with their gates,
  plus the measurements that would settle the seven unclear agents.

### Removed

- **`agents/build-git-setup-agent.md`** (320 lines), and its rows in
  `context/capability-shapes.md`, `context/model-selection-strategy.md` and
  `context/discovery.md`'s minimal-projection table. The roster is 38 agents.

## [16.3.2] - 2026-11-02

On Windows, the context status line now shows 🎯 when its reading is fresh from your session;
it showed 📍 every time. Everything else here is repository test tooling. Not breaking, and no
action is needed.

### Added

- **`tests/mutants.sh`**: break each check and prove its test goes red, several breaks at
  once. It replaces `tests/bug-hunt/phase86-mutants.sh`, which did the same for one phase,
  one break at a time. It keeps that script's table format and its rule that a missing
  `<old>` text is INVALID, never killed. New: `--jobs` workers (default 4), each with its
  own reused copy and `TMPDIR`; results printed in table order; a per-break `--timeout`;
  rows that can only be proven on one OS (`only:linux`); no new break while free memory
  is under 1 GB; and the lowest free memory reported. Only a run that reached the
  runner's summary and failed a real case counts as killed. A run that died, timed out,
  matched no test, or failed only through a test file crashing is reported as such and
  fails the tool, because memory pressure produces exactly those.
- **`SPARKLE_FAIL_FAST=1`** in `tests/lib/assert.sh` and `tests/run.sh`: stop at the first
  failed case and the first failing file. Only `tests/mutants.sh` sets it, for breaks;
  unset, both behave exactly as before.
- **`tests/mutants/scout-misses.tsv`**: the 23 breaks of `scripts/scout-misses.sh`, ported
  from a throwaway script.
- **`tests/mutants/test-harness.tsv`**: 7 breaks of the harness itself: fail-fast in
  `assert.sh` and `run.sh`, and the tool's own crash, timeout, restore and baseline rules.

### Changed

- **The Phase 86 table** moved to `tests/mutants/phase86.tsv`; its pytest rows now name
  their test file.
- **`.gitattributes`** keeps `*.tsv` at LF line endings, as it already did for `.sh`, `.py`
  and `.awk`: a table is data that bash reads line by line, and a Windows checkout gave it
  CRLF. `tests/mutants.sh` also strips a trailing CR itself.

### Fixed

- **`tools/context-status-line/status-helper.sh` on Windows.** Windows builds of `jq` end
  lines with CRLF, and the last field the helper reads from `jq` came back as `session\r`,
  so the fresh indicator (🎯) never showed. Every `jq` read now drops a trailing CR. A new
  case runs the helper through a `jq` that adds the CR, so it fails on Linux too;
  `tests/mutants/status-helper.tsv` breaks each of the three strips.
- **`tests/scripts/glossary-hash.test.sh` on Windows.** Its BUG-74 cases build a narrow
  `PATH` without `sha256sum`. Under Git Bash `ln -s` copies, and the copied tools could not
  find their DLLs, so they exited 127 before any hashing ran. The DLLs `ldd` names are now
  linked in beside them.
- **The BUG-76 control test in `tests/scripts/reference-guard.test.sh`** could no longer
  fail. It ran the real guard, whose declared-missing list has been empty since the first
  baseline landed, so the check it guards never ran. It now uses the same injected copy as
  the BUG-76 test beside it. `tests/mutants.sh` found it: `BUG-76-noglob` survived.

### Removed

- **`tests/bug-hunt/phase86-mutants.sh`**, replaced by `tests/mutants.sh`.

## [16.3.1] - 2026-11-02

Phase 89 is finished. The `context_budget_<model>` keys now say what they measure: the session's whole
context, start-up cost included. Nothing else changes in behavior, not breaking, and no action is needed.

### Changed

- **`templates/sparkle-config-template.md`** says the budget is the whole session's context, that the
  gate (G8) checks Scout's estimate, which leaves start-up cost out, and that `/sparkle:close` warns
  when the real peak passes it (Phase 89, D4).

### Removed

- **"Keep model-specific prompt tuning out of the agent files" (Phase 89).** No agent file holds any
  model-specific text, so a supplement mechanism would carry nothing. Reasons in ROADMAP.md § Dropped.

## [16.3.0] - 2026-11-01

When a task misses its context budget or Scout's estimate, `/sparkle:close` now says so, by how much,
and that a re-plan or re-scout may be needed; then it carries on. Later Scout runs see the recent
misses as numbers, so the next estimate can learn from the last one. Not breaking: existing graphs and
close-outs stay valid, a repository with no misses gets the Scout prompt it had, and no action is
needed. Nothing can yet show that Scout's estimates improve from this: that needs real tasks.

### Added

- **`scripts/scout-misses.sh` (ROADMAP.md Phase 89).** Reads the usage lines already in close-outs and
  decides, with no model involved, whether a task missed: a peak over `context_budget_<model>`, or a
  peak at least 2x or at most 0.5x the estimate and at least 100000 tokens away from it. Those numbers
  are judgment. `unknown` is neither a miss nor a pass, and an over-estimate is not judged when a
  session's transcript is missing, because the peak may then be too low. There is no new file or folder
  to keep: the close-outs on the metadata branch are the record.
- **The scouting report (`context/scout.md` S1).** The same script, with no `--closeout`, prints the
  newest 5 misses among the newest 30 close-outs in the repository, and the caller adds that to the
  Scout agent's prompt and shows it to the human at S5. It prints only whole numbers and slugs from
  `## Metadata` lines of the exact shape `closeout-usage.sh` writes, so a close-out's prose cannot reach
  the prompt. It sets no rule and changes no `model`, `effort` or gate. With no misses it prints nothing.

### Changed

- **`/sparkle:close`** runs the check on the close-out it wrote and puts the `Overrun check:` lines in
  its report (`context/stages/closeout.md` § 2).
- **Phase 43's note on sharing numbers with this warning is corrected.** The warning reads close-outs,
  after the task. A mid-run stop cannot, so the two share the budget keys and how peak context is
  computed, not the read.

### Removed

- **"Or its session runs over" (Phase 89).** Nothing can detect it as a signal of its own: a session's
  size is what `Peak context` measures, and duration has no estimate to run over.
- **The remaining "calibration" wording**, in `scout-measure.sh`, `claude_telemetry.py`,
  `context/stages/closeout.md`, `context/stages/reflection.md` and `scout-graph-check.sh --drift`'s
  output, which promised a ten-task calibration that the reports replaced. G8 is unchanged.

## [16.2.0] - 2026-11-01

The model and effort Scout sets for a task now take effect: the TDD and Batch Test agents run at
them, in `/sparkle:build` and on `/sparkle:task`'s no-spec path. Until now they showed at the
approval gate and changed nothing. A task Scout rates as risky therefore costs more than it did:
`high` reasons more at the same price per token, and `opus` costs 2× `sonnet`. Not breaking: existing
graphs stay valid, a task with no graph entry runs as before, and no action is needed.

### Added

- **`scripts/task-model.sh` (ROADMAP.md Phase 89).** Reads a task's `model` and `effort` from Scout's
  graph, through the lookup C6 and `step-dropped.sh` already use. With no usable entry it exits 1, and
  the agents run at their frontmatter. It prints a warning, and never blocks, when
  `CLAUDE_CODE_EFFORT_LEVEL` or `CLAUDE_CODE_SUBAGENT_MODEL_FORCE` will override a value.
  `context/model-map.md` lists what it cannot see.
- **`scripts/model-tier-lint.sh` (ROADMAP.md Phase 34).** Fails when an agent's frontmatter `model`
  disagrees with its row in `model-selection-strategy.md` or a `model:` literal at a dispatch site,
  when a TDD or Batch Test dispatch types a literal at all, or when those two agents' frontmatter is
  off the map's starting row. It has no override flag. Both roadmap items asked for a different
  comparison, which could not work: the map sets per-task values, and only 13 of the 39 agents have
  a tier in the table.
- **The rescue (`context/model-map.md`).** When a TDD or Batch Test agent runs out of hypotheses, or
  the root cause is outside the files it may change, its caller re-dispatches it once at `opus` and
  `high`. A root cause outside the task's graph `files` goes to the human instead, because Opus could
  not change that file either. The rescue adds no fixes: the logs keep counting, so I9's ceilings
  are unchanged, and a same-failure recurrence (I8) still goes straight to the human.

### Changed

- **The TDD and Batch Test dispatches** (build Steps 3, 6, 7, 8a and 8b, and
  `context/task-quality-steps.md`) pass the task's `model` and `effort`, and `/sparkle:build` and
  `/sparkle:task` show any override warning.
- **The TDD agent's escalation** ends with an `Escalation Trigger:` line, as the Batch Test agent's
  already did, so its caller can decide from it.

### Removed

- **The Sonnet-then-Opus route**: "pre-generation routing", the "escalate after iteration 3" fallback
  and the "agent self-escalates to Opus" wording. An agent has no way to change its own model, so the
  self-escalation never happened. The route's "5th iteration" was stale too: the real ceilings
  are I9's, 3 fixes per batch and 2 for the other loops.
- **The "override to Opus if the standards agent flags complex refactoring" rule.** It could not
  fire: the standards agent is told not to raise "this should be refactored" findings.
- **`model-selection-strategy.md` § Verify Phase Subagents.** Its two rows named agents that do not
  exist, and the lint now requires every tier row to name a real agent.

## [16.1.0] - 2026-11-01

Scout now gives a task a stronger model or more effort when its measurements say the task is
risky, instead of `sonnet` at `medium` for everything. Specs are written on Opus again. Nothing
else runs differently yet: the build path starts reading the fields with Phase 89's next item.
Not breaking: existing graphs stay valid, and no action is needed.

### Added

- **`context/model-map.md` (ROADMAP.md Phase 89).** The written rule from Scout's numbers to a
  task's `model` and `effort`: `sonnet`/`medium` to start, `high` on one signal (many callers,
  callers with no tests, a long session), `opus`/`high` on an open design question or two signals.
  `high` is the ceiling. It also answers the two questions the dropped sweep left: the
  Sonnet-then-Opus cascade becomes a rescue instead of a plan, and Sonnet at `high` is preferred to
  Opus at `low`. Reasoned, not measured.

### Changed

- **`context/scout.md` S3** reads the map in place of the interim rule.
- **`/sparkle:spec`** runs the Spec Writer at its frontmatter `opus`, whatever the task's `model`
  says. The interim rule's `sonnet` was overriding it, so every spec was being written on Sonnet,
  against `context/model-selection-strategy.md`.
- **`context/model-selection-strategy.md`** points at the map where it deferred to the dropped
  sweep. The cascade itself stays in place until dispatch reads the map.

### Removed

- **`context/model-map.md` from `scripts/reference-guard.sh`'s declared-missing list**, now the
  file exists.

### Decided

- **Scout runs on every request (Marc, 2026-11-01).** The roadmap item "Run Scout on demand, not on
  every request" is dropped, with its reason in ROADMAP.md § Dropped: a request cannot be known to
  be small until Scout has inspected it, so nothing can decide to skip Scout beforehand. A small
  request gets a one-task graph, saved without a question (15.1.0), not no graph.

## [16.0.0] - 2026-11-01

Phase 101 (ROADMAP.md): `verify` is dropped the same way every other step is, in Scout's approved
graph, and a human approves the drop. Before this, `/sparkle:close` accepted a
`**Verify dropped**: <reason>` line typed into the task file, a stand-in that Phase 100's step list
was meant to replace. The step list already held `verify` (since 13.0.0), so what changed is who
reads the drop and who must approve it. Phase 100 is also closed (see "Changed").

**Breaking: a `**Verify dropped**: <reason>` line in the task file no longer lets
`/sparkle:close` or `/sparkle:verify` skip verify. Only the task's entry in Scout's graph does.**
**Migration:** none for a task whose graph already keeps `verify` (run `/sparkle:verify` as before).
A task that relied on the line, such as a docs-only change, needs its graph entry to drop `verify`
with a reason: remove `verify` from the task's `steps`, add `verify: <reason>` to its `dropped` in
`.sparkle/roadmap/<feat-slug>.md`, and have the graph approved (the gate now prints
`approval  required` for it). A task with no graph entry anywhere owes a verify report.

### Added

- **`scripts/step-dropped.sh <worktree> <slug> <step> [ref]`.** Prints the reason and exits 0 when
  Scout's approved graph drops `<step>` for the task, exits 1 when it does not (the task keeps the
  step, no graph has an entry for it, or the entry names the step with no reason). It looks in the
  checked commit's tree, then the metadata branch, then the `chore/sparkle-admin` tip, the same
  places C6 looks. It never reads the task file and has no flag that reports a step as dropped.
- **`scripts/lib/approved-graph.sh`.** That lookup, moved out of `scripts/commit-guard.sh` so C6
  and `step-dropped.sh` share one copy. C6's behaviour is unchanged (its 168 tests pass as before).
- **A dropped `verify` is the second thing the gate sends to a human.** `scripts/scout-graph-check.sh`
  prints `note  DROPPED VERIFY  <task>  <reason>` and `approval  required  verify is dropped`.
  A graph that keeps `verify` and drops no quality step is still `approval  silent`.

### Changed

- **`/sparkle:close` (phase-gates.md, close check 2) and `/sparkle:verify` (Step 0.2)** ask
  `step-dropped.sh` whether the graph dropped `verify`, in place of looking for the task-file line.
  The capture records the reason the script printed. `context/scout.md` S5 shows a dropped
  `verify` in its own marked block, and a headless run adds ` — drops verify: <task>` to its
  `DECISION_NEEDED` line.
- Guides and READMEs say so (`README.md`, `CLAUDE.md`, `docs/user-guide.md`,
  `docs/technical-guide.md`, `docs/sparkle-and-story-complete-guide.md`).
- **Phase 100 is closed** in ROADMAP.md: collapsed to a one-line summary, its summary-table row says
  shipped, and the Hello World fixture's "one fast task" wording moved to Phase 101's baseline
  re-record item.
- **Benchmark docs use the new words** (PR #207). `benchmark/README.md`,
  `benchmark/baselines/README.md` and the `benchmark/harness.py` comments say a task that drops
  `spec` (the no-spec path, started with `/sparkle:task`) and a task that keeps `spec` (started
  with `/sparkle:spec`), not "fast" and "full route". Nothing parses that text.

### Removed

- **The interim `**Verify dropped**: <reason>` task-file line**, from the close gate, verify's
  mode table, the capture and the guides.

### Decided

- **A dropped `verify` needs the human, like a dropped quality step.** Close accepts the graph's
  reason in place of a verify report, so a reason the model wrote on its own could not be allowed
  to waive it. Dropping `spec` or `design` still does not need one.
- **Silent graph approval (D4).** "Silent" means one task and no quality step dropped, and the
  gate (`scripts/scout-graph-check.sh`, its `approval` line) decides, not the model. It does not
  mean the task drops nothing: Scout still drops `spec` and `design` for a task of at most 3 files
  with no open design question, and the table shows that. Only dropping a quality step, or
  `verify` (since 16.0.0), or a graph of more than one task goes to the human.
- **Out of scope, on purpose.** There is no fixed catalogue of plan patterns. Scout derives the
  steps from the task; it does not pick from a menu.
- **The Hello World fixture's wording is left for the baseline re-record.** The fixture's
  `CLAUDE.md` and `.sparkle/product.md` still say "one fast task". The model reads them during a
  benchmark run, so editing them changes what is measured; they are reworded with the re-record
  (ROADMAP.md Phase 101).

## [15.1.0] - 2026-11-01

Phase 100 (ROADMAP.md), D4: a request that Scout turns into one task with every quality step kept
is no longer put to the human for approval. The graph is gated, saved and shown, and the work
carries on, so a one-file fix is again one command with no question in the middle. A graph that
drops a quality step, or has more than one task, is approved exactly as before.

### Added

- **An `approval` line on the graph gate** (`scripts/scout-graph-check.sh`). On PASS it prints
  `approval  silent` when the graph is one task and no quality step is dropped (dropping `build`
  counts, because it takes the quality steps with it), and `approval  required` otherwise, with the
  reason. Whether to ask is the script's answer, not the model's.

### Changed

- **`context/scout.md` S5 and `/sparkle:task` Step 2.** On `approval  silent` the graph is saved
  without a question, the human is still shown the same table (steps kept, steps dropped with
  their reasons, files, tokens) with `Quality steps dropped: none.`, and may still edit it; an edit
  that drops a quality step turns the answer to `required`. A failing graph is never shown or saved,
  silent or not. `/sparkle:brainstorm` and `/sparkle:roadmap feature create` follow the same line.
- A headless run no longer ends in `DECISION_NEEDED: approve Scout graph` for a silent graph; it
  still does for `approval  required`.
- Guides and READMEs say so (`README.md`, `CLAUDE.md`, `docs/user-guide.md`,
  `docs/technical-guide.md`, `docs/sparkle-and-story-complete-guide.md`).

### Decided

- **"Silent" does not mean "drops nothing".** Scout still drops `spec` and `design` for a task of at
  most 3 files with no open design question, and that is shown in the table, which is what keeps a
  one-file fix at `/sparkle:task`. Only dropping a quality step needs the human (D3), and that keeps
  its own marked row.

## [15.0.1] - 2026-11-01

Phase 100 (ROADMAP.md): `scripts/commit-guard.sh` C6 now reads the dropped-steps list from Scout's
approved graph even when that graph is not on the task branch. Before, a graph still waiting on the
admin PR was the one case where a quality step could be waived by editing the `dropped:` line in
the task file, which the model writes. Nothing changes for a task whose graph is in the commit's tree.

### Fixed

- **C6 reads the approved graph, not a copy of it.** When the task's entry is not in the checked
  commit's tree, the guard looks where the other readers do: the metadata branch (named by
  `metadata_branch:` in the tree's `sparkle-config.md`), then the `chore/sparkle-admin` tip,
  trying the remote-tracking ref of each first. The first graph with the task's entry wins. Only
  when none has it does the guard use the task file's `dropped:` line, and that fallback is as strict
  as before: a dropped step needs a reason, and with no line all four steps are demanded.
- **Slashed branch names work under Git Bash on Windows.** The lookup turns each branch name into a
  commit id before running `git show <id>:<path>`, because Git Bash rewrites an argument such as
  `chore/sparkle-admin:.sparkle/roadmap/x.md` before git sees it and the read silently found nothing.

### Changed

- `context/task-quality-steps.md` says where C6 reads the dropped list.

## [15.0.0] - 2026-11-01

Phase 100 (ROADMAP.md), third slice: the `route` field, and with it "fast" and "full" as names for
kinds of task, are gone. Which command starts a task is now read from the steps it keeps: a task
that keeps `spec` starts at `/sparkle:spec`, and one that drops it starts at `/sparkle:task`.
Nothing about what either command does changed.

**Breaking: a Scout graph with a `route:` line on a task now fails `scripts/scout-graph-check.sh`
(G3, unknown field `route`), and the third column of `scripts/scout-ready.sh` no longer says
`fast` or `full`.** **Migration:** delete the `route:` line from each task in every
`.sparkle/roadmap/<feat-slug>.md` (the `steps` and `dropped` lines already say the same thing, and
G16 had been enforcing that they agree). A reader of the plan view's third column should expect
`task` (the task drops `spec`) or `spec` (it keeps it) instead of `fast` / `full`. `--full` on
`/sparkle:task` is unchanged: it is a flag, not a graph field.

### Changed

- **Plan view, third column** (`scripts/scout-ready.sh`). It holds the command that starts the
  task, `spec` or `task`, worked out from the task's `dropped` list. Same position, so a reader
  that counts columns from the left keeps working. A graph written before the step list (no
  `dropped`) reads as `spec`.
- **`/sparkle:task`, `/sparkle:spec`, `/sparkle:go`, `/sparkle:brainstorm`, `/sparkle:roadmap`.**
  Each decides by `steps` / `dropped` where it used to read `route`, and prints the command that
  starts a task instead of "route fast" or "route full".
- **The no-spec path.** What the guides called the fast path is now the no-spec path, and
  `context/fast-quality-steps.md` is `context/task-quality-steps.md`. Its contents are as in 14.0.0.
- **Task files and close-outs no longer carry a `Route` line**, and the reflection and close-out
  templates, the task template and the phase gates no longer ask for one. The design phase gate
  tells a task that dropped `spec` from one that kept it by whether its task file has an
  `## Implementation Roadmap`, which is how `scripts/commit-guard.sh` C6 already told them apart.
- **Guides and READMEs** describe two ways a task starts, by whether it keeps `spec`, rather than
  two routes.

### Removed

- **`route`** from the task fields in `taxonomy://SCOUT_TASK_FIELDS`, with `ROUTE VALUES`.
- **`SCOUT_ROUTES`** from `scripts/lib/taxonomy-sets.sh`.
- **G16** from `scripts/scout-graph-check.sh`. It only existed to keep `route` and `steps` from
  disagreeing; with one of them gone nothing can disagree.

## [14.0.0] - 2026-10-31

Phase 100 (ROADMAP.md), second slice: a fast task now runs the quality steps its graph entry
keeps, and a commit that skipped one is refused. Before this, `/sparkle:task` ran only the TDD
agent, so a fast task's `steps` named verifier, standards and adversarial checks that nothing ran.

**Breaking: a fast task's commit now fails `scripts/commit-guard.sh` C6 unless the verifier,
standards and adversarial agents (and the TDD agent) were each dispatched for it, except for steps
its graph entry drops with a reason.** Each fast task also costs more: three more agent runs, the
largest being the Opus adversarial verifier (see "Changed"). **Migration:** none for a task started
on 14.0.0, since `/sparkle:task` runs the agents. A fast task already in flight (a `task/<slug>`
branch created before the upgrade, with its work not yet committed) has no `steps` or `dropped`
lines in its task file and so owes all four; either run the missing steps with
`/sparkle:task <slug>`, or have the graph drop a step with a reason (edit the graph entry, get it
approved, copy its `dropped` line into the task file). Nothing else reads the new guard path:
`/sparkle:build` and `--full` are unchanged.

### Added

- **`context/fast-quality-steps.md`.** The fast path's version of build Steps 3, 7, 8a and 8b: the
  order, the agent each step dispatches, which build-step page owns its prompt and gate, what
  changes on a direct branch with nothing committed yet (repo root for the working directory, the
  task's goal for the phase, `git diff BASE` for the diff), the shared fix loop under the Iron
  Law, and the commit check. The agents are dispatched as they are in build, with their own
  contracts, not copied.
- **`## Quality Steps` block in a fast task's task file.** One line per step with its result, or
  `skipped — <reason>`. It is for the reader and for verify's capture; the guard never reads it.
- **`steps:` and `dropped:` in a fast task's task file.** `/sparkle:task` Step 4.2 copies both
  lines from the graph entry.
- **C6 on a fast task** (`scripts/commit-guard.sh`). A `task/<slug>` branch whose task file has no
  `## Implementation Roadmap` now owes a recorded dispatch (`hooks/dispatch-record.sh`) of the
  agent for each quality step it keeps. A step counts as dropped only if `dropped` gives it a
  reason (the same rule as scout-graph-check G13), and `build` dropped with a reason drops all
  four. Where the task's graph entry is in the commit's tree, the entry is read instead of the task
  file's copy, so the copy cannot waive more than the human approved.

### Changed

- **`/sparkle:task` fast path.** It runs the TDD agent and one affected-test run, then the
  verifier, standards and adversarial agents, skipping any the task dropped with a reason, then
  commits and runs the guard. The verifier runs the spec check, so the inline spec check runs only
  when `verifier` is dropped. The commit does not count, and the `Next likely` line is not printed,
  until the guard exits 0.
- **What it adds per fast task.** `docs/orchestrator-cost-findings.md` (E1a) measured these agents
  on a one-phase, few-line task: verifier 2 turns and $0.01, standards 2 turns and $0.17,
  adversarial verifier 13 turns and $0.78 (Opus), against $0.16 for the TDD agent. That is 17 more
  agent turns and about $0.96 more per task, roughly seven times the cost of the work it checks,
  and about four fifths of it is the adversarial verifier. It is one run (the file puts
  run-to-run noise at 25-35%), and the verifier's wall time is the project's full test suite.
- `context/scout.md` ("steps is what the task is meant to run") and the README, user guide,
  technical guide, field guide, Sparkle-and-Story-Complete guide and `context/canonical-taxonomy.md`
  descriptions now say the fast path runs the quality steps, not one TDD agent.

## [13.0.0] - 2026-10-31

Phase 100 (ROADMAP.md), first slice: each task in Scout's graph now says which steps it runs and
gives a reason for every step it skips.

**Breaking: a Scout graph written before 13.0.0 has no `steps` or `dropped` field on its tasks,
so `scripts/scout-graph-check.sh` fails it (G3, "missing 'steps'").** No migration script is
shipped: no project has a real graph history yet (Phase 89), and the two ways out are short. Run
`/sparkle:roadmap feature scout <feat-slug>`, which re-splits the tasks that are not done and
gates the result; or add two lines to each task by hand, `steps:` and `dropped:` as shown in
`context/scout.md` § The graph file (for a `fast` task, drop `spec` and `design` with a reason
each; for a `full` task, keep every step and write `dropped: []`). The plan view
(`scripts/scout-ready.sh`) still reads an old graph; only the gate refuses it.

### Added

- **A task's step list: `steps` and `dropped`.** The closed set is `spec`, `design`, `build`,
  `verify`, `close`, plus build's quality steps `tests-first`, `verifier`, `standards`,
  `adversarial`. It lives in `taxonomy://SCOUT_TASK_FIELDS` in `context/canonical-taxonomy.md`,
  beside the other Scout sets, and `scripts/lib/taxonomy-sets.sh` reads it (`SCOUT_STEPS`,
  `SCOUT_QUALITY_STEPS`). Every step is kept (in `steps`) or dropped (in `dropped`, as
  `step: one-line reason`, entries joined by `;`). A one-task graph that keeps every step and
  drops none (`dropped: []`) is valid: it is the shape a request too small to scout will get when
  `/sparkle:task`'s front door is changed (Phase 100, D4).
- **Six new graph checks, G11 to G16, in `scripts/scout-graph-check.sh`.** G11: a step outside the
  closed set, listed twice, or both kept and dropped. G12: a dropped step with no reason. G13: a
  dropped quality step with no reason. G14: a step in neither list, which is a silent drop. G15: a
  quality step kept while `build` is dropped. G16: `route` disagrees with `steps`. G1 to G10 are
  unchanged. Dropping `build` drops its four quality steps with it, and they need no reasons of
  their own.
- **The gate prints the dropped quality steps for the human to approve.** On a pass it adds one
  `note  DROPPED QUALITY STEP  <task>  <step>  <reason>` line per dropped quality step, and
  `context/scout.md` S5 puts those in their own marked block under the approval table (D3). One
  approval covers the graph and the dropped quality steps; the marked block stops a dropped
  quality step being approved by accident. In a headless run the `DECISION_NEEDED: approve Scout
  graph` line names them.
- **The plan view shows what a task drops.** `scripts/scout-ready.sh` appends a last column, the
  names of the steps the task drops (`-` for none). A task that dropped `verify` is at `close`
  once built, and one that dropped `design` is never sent to `design`.

### Changed

- **Scout proposes the steps.** `agents/scout-agent.md` starts every task with every step kept,
  drops one only with a reason it can state, and treats the quality steps as the default for every
  implementation. `context/scout.md` S3 sets `route` from the list (`fast` when `spec` is
  dropped), and its interim rule for dropping `spec` and `design` is the old three-file line.
- **`route` is kept, derived and checked.** `/sparkle:task` and the plan view still read it, so it
  stays a required field until the rest of Phase 100 removes `fast` and `full`. G16 stops it
  drifting from `steps` in the meantime. `/sparkle:task`'s behaviour is unchanged: its fast path
  still runs only the TDD agent, so a fast task's `steps` names quality steps that command does
  not yet run (ROADMAP.md Phase 100, "Run the quality steps on every implementation").

## [12.0.0] - 2026-10-31

Phase 101 (ROADMAP.md) cuts the stages to four: `spec -> build -> verify -> close`.
`/sparkle:plan` and `/sparkle:ship` print a redirect (use `/sparkle:spec` and `/sparkle:close`)
and are removed in the next major version.

### Added

- **`/sparkle:spec` is the first stage of a `full` task.** It does what `/sparkle:plan` did:
  the Spec Writer drafts the acceptance criteria, the taxonomy lint checks them (two retries),
  a human approves, then the test strategy and phases are written. It also lints the whole task
  file once more before committing (new Step 6), so the Test Strategy and section-order rules
  (T-007, T-009) are checked at spec time, not only when `/sparkle:build` starts.

### Changed

- **`/sparkle:plan` is now `/sparkle:spec`.** `commands/plan.md` is a stub that prints
  "moved to `/sparkle:spec`" and stops; it is removed in the next major version.
  `context/stages/planning.md` is now `context/stages/spec.md`. Every live reference in
  commands, agents, context, templates and the user-facing docs follows. The task file's commit
  message is now `spec(<slug>): specification complete`. Dated design records and earlier
  changelog entries keep the old name.

- **`/sparkle:verify` does one job: walk the finished work's journey in a browser.** What
  `/sparkle:verify e2e` ran is now the bare command. `/sparkle:verify e2e <slug>` still works
  for this major version: it prints a one-line notice, ignores the `e2e` word and runs the
  walk. `commands/verify.md` is now an entry lane plus the walk (`context/verify/e2e.md`), and
  it is a mutating command (it writes a report), so it no longer takes the read-only
  discovery and clean-tree exemptions. Live references in commands, agents, context and
  templates say `/sparkle:verify`. The README and `CLAUDE.md` command tables follow; the user
  and technical guides are updated in the Phase 101 docs pass. Where a gate told you to run
  `/sparkle:verify --taxonomy <slug>` (the build phase gate, the TDD agent), it now names
  `scripts/taxonomy-lint.sh`. Phase 40's planned lint and layering checks now name build's
  Step 7 (`build-verifier-agent`), not verify.

- **`/sparkle:verify` is a required stage and runs non-web projects too.** A task with a
  user-journey document gets the browser walk as before. A task without one gets an
  entry-point run (`context/verify/entry-point.md`): verify runs the project's real command or
  request, checks the task's user-visible acceptance criteria against what comes back, and
  writes the same report (`.sparkle/e2e/e2e-<slug>.md`, new `**Mode**` field). The command comes
  from a new `### Running` subsection of `technology.md`'s Development Commands; if it is left at
  its placeholder, verify finds one in `package.json`, `pyproject.toml`, a `Makefile` or the main
  file, says what it found, and stops if there is none. `/sparkle:ship`'s phase gate now needs
  that report with a `Result` other than `FAIL`, or a `**Verify dropped**: <reason>` line a human
  wrote in the task file (an interim stand-in for the reason Phase 100's step list will carry).
  The route lines in the README, the CLAUDE template and `e2e.md` show verify as a step on
  both routes. The old opt-in `e2e_required_for_archive` key is gone, replaced by this rule.

- **Every verify run ends with a short capture of how the task went.** `context/verify/capture.md`
  writes `.sparkle/reflection/<slug>-capture.md` as verify's last step, so learning no longer
  depends on someone remembering `/sparkle:reflect` after the details have gone cold. Its
  numbers are printed by the new `scripts/capture-facts.sh` from records that already exist
  (Trust Ledger, Guard & Recovery Log, the fix loops' iteration logs, and the usage lines
  `closeout-usage.sh` reads from the transcripts), pasted unchanged. Its questions are the ones
  `agents/reflection-agent.md` asks that feed learned rules and structural observations
  (guardrail misses, up to 3 extractable learnings, up to 3 technical-debt items that each name a
  future cost), answered only from those records; an item with no source is dropped and an empty
  answer is written as `None`. It also asks the human once for a 1-5 rating and where the task
  dragged (the satisfaction pulse, ROADMAP.md Phase 66), recorded as given or `not given`. A run
  that ends `FAIL` writes no capture; a task whose verify was dropped (`**Verify dropped**` in the
  task file) runs the capture alone and says so. `/sparkle:reflect` is unchanged and stays the
  optional deeper look.

- **`/sparkle:ship` now needs the capture, not a reflection.** Its phase gate checks that
  `.sparkle/reflection/<slug>-capture.md` is on the branch tip (a reflection alone does not
  stand in for it), in addition to the verify report or the human-written `**Verify dropped**`
  line. Because the capture is only written once verify passed or was dropped, its presence also
  shows the build was finished. Ship reads Extractable Learnings and Technical Debt & Future Work
  from the capture, and from `<slug>-reflection.md` too when `/sparkle:reflect` was run. The plan
  view (`scripts/scout-ready.sh`) shows `verify` as a task's next step until the capture exists,
  where it showed `reflect`. The reflect gate itself is unchanged: `/sparkle:reflect` still needs
  a finished build. The Hello World benchmark drives `task` -> `verify` -> `ship` and its smoke
  check E4 looks for the capture; baselines recorded with `reflect` in the sequence are not
  comparable to new runs.

- **`/sparkle:ship` is now `/sparkle:close`.** The last stage is named for what it does: it
  writes the close-out document the plan view reads as "done", folds the task's learnings into
  the learned rules, and opens the PR. It never merges, which `ship` and `land` both implied.
  `commands/ship.md` is a stub that prints "moved to `/sparkle:close`" and stops; it is removed
  in the next major version. `context/ship/` is now `context/close/`, and "Phase Gate:
  /sparkle:ship" in `phase-gates.md` is "Phase Gate: /sparkle:close". Every live reference
  follows: commands, agents, context, scripts, hooks, templates, the benchmark skill, the README
  and `CLAUDE.md` command tables. `scripts/scout-ready.sh` now shows `close` as the step of a task
  that has its capture, and its tests follow. Dated design records and earlier changelog entries
  keep the old name.

- **Worktree and orphan cleanup run on their own at the end of `/sparkle:close`.** Nothing
  starts them and the human decides nothing in the common case: the worktree is kept for the open
  PR (removed at the first discovery after it merges, or by `/sparkle:go cleanup`), or removed
  when the target is not protected and the work was merged locally. The orphaned-files gate still
  runs before the push, because it protects work that a push or a removal would lose.
  `commands/close.md` lost its `SHIP`/`learn`/`land` wording and the stale `learn.reflect` line
  in `/sparkle:reflect`'s checklist is gone: a stage and its command share a name, so nothing maps
  one to the other.

- **The Hello World benchmark drives `task` -> `verify` -> `close`.** `benchmark/harness.py`
  (commands and `expected_halt_commands`), `smoke.py`, `config.example.json`, the fixture's
  `CLAUDE.md` and `product.md`, `scripts/hello-world-check.sh`, `skills/benchmark-compare` and the
  `tests/python/test_benchmark_*.py` files follow. The stored baselines in `benchmark/baselines/`
  were recorded with `reflect` in the sequence and need re-recording; they are not re-recorded
  here.

- **The docs follow the four stages, and the build and task endings point at verify.**
  README, `CLAUDE.md`, the user guide, the technical guide (its lifecycle diagram now runs
  `task`/`build` -> `verify` -> `close`, with `reflect` dashed and optional), the Sparkle and
  Story Complete guide (now stamped 12.0.0) and the `CLAUDE.md` template say `spec`, `verify`
  and `close`, show `/sparkle:reflect` as an optional deeper look, and say the learned rules
  are written at close from the capture. The README no longer says `reflect` extracts rules;
  it never did (`commands/reflect.md` forbids it). The `CLAUDE.md` template listed
  `/sparkle:verify` twice; it lists it once. The end-of-build display
  (`context/build-steps/step11-git-completion.md`, `completion-checklists.md`,
  `agents/build-orchestrator-agent.md`, `commands/build.md`) and the end of a fast
  `/sparkle:task` now print `Next likely: /sparkle:verify <slug>`; they printed
  `/sparkle:reflect`, which sent a user to an optional step ahead of the required one.

### Removed

- **The default code check in `/sparkle:verify`** (`context/verify/code-verification.md`, and
  its "Phase Gate: /sparkle:verify" section in `phase-gates.md`). It repeated what
  `/sparkle:build` Step 7 already runs on every phase: lint, types, build and tests.
- **`/sparkle:verify --taxonomy`.** The lint still runs at the end of `/sparkle:spec`, before
  `/sparkle:build` starts, and by hand with `bash scripts/taxonomy-lint.sh <task-file>`.
  Passing the flag now prints that and stops.
- **`e2e_required_for_archive`** in `sparkle-config.md`'s `## E2E` section. Ship's phase gate
  now requires verify for every task.

## [11.0.0] - 2026-10-30

Sparkle no longer records where a half-finished task stopped. The plan Scout writes is
what you track, and every state a task can be in is read from git.

**Upgrading.** Task files written before 11.0.0 still carry a `## Workflow Provenance`
section. Nothing reads it now. `taxonomy-lint.sh` T-009 warns that it is safe to delete, and
never blocks a build. Update an installed copy with
`claude plugin marketplace update marc-gardiner-plugins`, then
`claude plugin update sparkle@marc-gardiner-plugins`, and restart Claude Code.

### Added

- **A phase starts only when every phase already built has its evidence and a human's
  approval.** `scripts/phase-approval-check.sh` reads the task file: each phase ticked in
  the Implementation Roadmap must have a Trust Ledger block (the record that its verifier,
  standards and adversarial steps ran), and every block's `phase_gate` must be `approved`.
  `/sparkle:build` runs it at a new Step 2.4 and asks the human for a gate that was never
  answered; `context/phase-gates.md` runs it as build check 4 and as the reflect gate
  (`--all-built`), in place of the ledger's `--can-enter learn.reflect`. A fast task's
  reflect gate checks git instead: a commit on its branch outside `.sparkle/`. Part of
  ROADMAP.md Phase 97: the ledger enforced this order; the facts were already in the task
  file.
- **Fix loops have a ceiling a script counts.** `scripts/investigation-guard.sh` I9 fails a
  loop that applied more fixes than its ceiling: 3 per test batch, and per phase 2 in Step 7
  and 2 in Step 8, told apart by the log's `Trigger:`. The ledger carried these budgets as
  loop entries the orchestrator wrote about itself; the iteration logs are written per fix.
- **The plan view: `scripts/scout-ready.sh` says which tasks are in progress, who owns each,
  and what step it is at.** A task with a `task/<slug>` or `feature/<slug>` branch (local or
  on origin) is `in-progress`, not `ready`, and is never `next`. Three columns are added at
  the end of each row: the branch, its owner (the author of the branch's own latest commit,
  shown by its team-roster name), and the step, worked out from what is on the branch: `plan`,
  `design`, `build phase 2/3`, `build gate 1`, `build changes-requested 1`,
  `build missing-evidence 1`, `reflect` or `ship` for a full task; `task`, `reflect` or `ship`
  for a fast one. The first word is the command to run. A new `--base` flag sets what a
  branch's own commits are counted from. `/sparkle:go` reads this in place of
  `scripts/workflow-position.sh`, and the discovery index takes its step and owner from it.
  Part of ROADMAP.md Phase 97: where a task stands is read from git, not from the ledger.
- **A close-out records how the task was done: models, tokens used, and Scout's estimate
  beside them.** `scripts/closeout-usage.sh <slug> <feature-file>` prints six lines that
  `/sparkle:ship` pastes into the close-out's `## Metadata` unchanged: `Models`, `Tokens used`
  (with its uncached / cache read / cache write / output split), `Peak context` (the fullest
  any one agent's context got), `Scout estimate` with the peak's ratio to it, `Scout measured`,
  and `Tokens source`, which names the sessions counted and what is left out. Tokens are summed
  from the session transcripts by `templates/claude_telemetry.py --usage`, never typed by the
  model. The sessions are the ones `hooks/dispatch-record.sh` logged for the task plus the
  session that ships, which Claude Code names in `CLAUDE_CODE_SESSION_ID`. Limits, stated in
  the close-out: one clone only, a session that dispatched no agent for the task is missed, and
  a session that worked on two tasks counts in full for both. ROADMAP.md Phase 97; this is the
  used-against-estimated data Phase 89's calibration item was waiting for.
- **The plan view shows a done task's models and tokens used.** `scripts/scout-ready.sh`
  appends two columns, read from the close-out on `--ref`; `-` for a close-out written before
  these lines, or for a task that is not done. The first seven columns are unchanged.
- **`docs/sparkle-and-story-complete-guide.md` is in the repo.** It was written against 9.3.0
  and sat untracked. It now describes Scout's routes and the plan view in place of the complexity
  levels, the workflow graph and interruption recovery, and its stamp reads 11.0.0.
- **ROADMAP.md Phase 100: Scout justifies the steps a task skips, and `fast` / `full` go away.**
  Recorded, not built. Every task would start from the full set of steps, and Scout would say why
  each dropped step is not needed; a quality step could not be dropped without a reason the human
  approves.

### Changed

- **`scripts/phase-approval-check.sh` reads the task file through
  `scripts/lib/task-phases.awk`**, the parser the plan view's step column also uses, so the
  gate and the step `/sparkle:go` names cannot disagree about what counts as a phase. Its
  behaviour is unchanged.
- **Step 7's fix ceiling is one shared limit of 2.** The prose said 2 each for test, build
  and lint fixes; the ledger enforced 2 in total, which I9 now keeps. The TDD agent's
  `Trigger:` gains `Step 7 lint` and is required on every fix.
- **`/sparkle:build` asks a phase's gate again after `changes-requested`.** The text once
  said a re-run moves on to the next phase; the ledger stopped it, and then Step 2.4 stopped
  it with nothing to do but edit by hand. Now Step 2.4 prints the note and asks the gate
  again once the human has made the change. The new answer replaces the verdict and keeps
  the earlier one in an `earlier:` field on the same line, so the rework stays on record;
  `scripts/phase-approval-check.sh` reads the first verdict, and is run after the write to
  prove it reads the new one.
- **No command opens, closes or checks a workflow position any more** (ROADMAP.md Phase 97).
  Every `/sparkle:*` command, the build agents and their context files lose their ledger
  writes, `--can-enter` checks and resume steps; node ids such as `build.phase-gate` become
  plain step names ("phase approval"). `context/entry-lane.md` is a plain list of the
  prologue's steps and when each does not apply; nothing records a skip. `/sparkle:build`
  loses Step 2.5, which only opened ledger entries. `/sparkle:research` keeps "never overwrite
  a partial run" (it moves the partial files to `_interrupted/` and starts fresh) and drops
  its resume option and `## Research State`; `/sparkle:c4` keeps its manifest re-walk, which
  skips unchanged directories and redoes missing output, without calling it a resume.
- **The E2E gate's "task is built" check uses the reflect gate's test**:
  `scripts/phase-approval-check.sh --all-built` for a full task, a commit outside `.sparkle/`
  for a fast one, in place of `--can-enter verify.e2e-gate`.
- **`taxonomy-lint.sh` T-009 warns that a leftover `## Workflow Provenance` or
  `## Research State` section is safe to delete.** Both left `taxonomy://TASK_SECTIONS`. It is
  a warning, so task files written before 11.0.0 still build.
- **The Hello World smoke check's E5 reads git, not the ledger**: a commit on any branch adds
  the task's close-out (ship writes it on the task branch or on `chore/sparkle-admin`). E6,
  which ran the ledger validator, is gone.
- **The record that the build's quality agents ran now has its own hook, and records only
  agents that ran.** `hooks/dispatch-record.sh` appends one line per subagent dispatch to
  `<git common dir>/sparkle-dispatches.log`, the log `scripts/commit-guard.sh` C6 reads to
  prove the TDD, verifier, standards and adversarial agents each ran for the item. It runs on
  `PostToolUse`, which fires only after a call succeeds, so a dispatch that was blocked or
  failed is no longer counted. Before, the record was written by
  `hooks/workflow-transition-guard.sh` on `PreToolUse`, before the agent started. First step
  of ROADMAP.md Phase 97: the record must survive the transition hook's removal.
- **C6 no longer reads the workflow ledger to decide whether it applies.** It judges a
  `feature/*` or `task/*` branch whose task file has an `## Implementation Roadmap` heading (a
  full task), in place of one whose ledger has a `build.build` entry.
- **The dispatch log has a fourth field: the session that dispatched.** It is how the
  close-out finds the sessions that worked on a task: Sparkle builds in a worktree, so the
  session's own branch is usually not the task's. Lines without it still read; C6 is
  unchanged.
- **`/sparkle:go` finds the step as the row's seventh column**, not its last, now that the
  plan view has columns after it.
- **The docs describe the plan view and the entry prologue, and no longer describe a workflow
  graph, a ledger or interruption recovery.** `docs/technical-guide.md` has a new lifecycle
  diagram (Scout, route, phase approval, ship) and a build-phase diagram by step; the field guide's
  size switch is now Scout's routes; `README.md` and `docs/user-guide.md` no longer say position
  is "recorded as you go". `CLAUDE.md`'s count of `${CLAUDE_PLUGIN_ROOT}` references is
  recounted (464 across 80 files). Five design records that name the graph
  (`workflow-graph-design.md`, `lane-mirrored-command-structure-design.md`,
  `agentic-archaeology-design.md`, `level4-fog-of-war-design.md`, `learner-loop-design.md`) carry a
  note at the top; they stay as history.
- **ROADMAP.md: Phase 97 is removed (its substance is above). Phases 80, 93 and 30 are restated**
  against the plan view and the plan flow, and the open items that told a reader to edit
  `graph/workflow-graph.yaml` or run `graph-validator.sh` now point at the command that owns the
  step. A note at the top says how to read the node ids and complexity levels that older phases
  still name.

### Fixed

- **Session telemetry counted no subagent tokens.** Claude Code writes each subagent's turns
  to its own `<session>/subagents/agent-<id>.jsonl`, not into the session's transcript
  (https://code.claude.com/docs/en/sub-agents), and `templates/claude_telemetry.py` read only
  the session's file, so `subagents_aggregate` was 0 on every record. It now reads both
  (`telemetry_schema` 3). `benchmark/metrics.py` already did; records before schema 3 undercount
  every session that dispatched an agent.
- **A fast task no longer makes `taxonomy-lint.sh` warn.** The fast-task file template writes
  `## Implementation Notes` and `## Out of Scope`, which were not in `taxonomy://TASK_SECTIONS`,
  so T-009 warned on every fast task. Both are in the set now.

### Removed

- **The workflow ledger, the workflow graph, and what read them** (ROADMAP.md Phase 97).
  Sparkle no longer records where a half-finished task stopped. A command that dies is run
  again; `/sparkle:build` builds the first phase not yet ticked, and `/sparkle:go` reads where
  each task stands from git (`scripts/scout-ready.sh`). Removed: the task file's
  `## Workflow Provenance` section, `scripts/provenance-validator.sh`,
  `scripts/workflow-position.sh`, `scripts/graph-validator.sh`, their six `scripts/lib/*.awk`
  parsers, `hooks/workflow-transition-guard.sh` and its two `hooks.json` entries,
  `graph/workflow-graph.yaml`, `context/workflow-graph.md`, and their tests: the bug-hunt
  cases for BUG-12, 23, 38, 45, 46, 48 and 49, and the `phase86-mutants.tsv` rows that
  patched the removed files (BUG-64 to 68). The BUG-66 row for `protected-branch-guard.sh`
  stays, now guarded by that hook's own test file.
  What the ledger enforced is kept where it guards quality: a phase starts only after the
  previous one is approved, and fix loops stop at their ceiling (both added above). Lost on
  purpose: amend/replan/restart events, the record of a skipped step, and a record that the
  human approved the plan (`/sparkle:plan` still asks).
- **`/sparkle:ignite e2e` no longer resumes a cancelled interview.** It wrote each answer to
  `.sparkle/.local/e2e-init-draft.md` and offered to pick up from it. Nothing is saved until the
  final confirmation, and a cancelled run starts again at question 1. A draft left behind by an
  older version is ignored and can be deleted.

## [10.0.0] - 2026-10-29

Scout replaces the complexity levels (ROADMAP.md Phase 89). Every request now starts the same
way: Scout reads the code the request touches, measures it, and splits the work into a graph of
tasks, each sized to finish in one session. A human reviews, edits and approves the graph, and
it is saved in the roadmap feature file, so the next session starts the next task instead of
re-deciding the plan. Each task carries a route — `fast` for small work with nothing to decide,
`full` for the rest — in place of Levels 1-4, which were a guess made from the request text
before anyone opened a file. Breaking: the levels, `--level`, `feature link`/`unlink` and
`/sparkle:plan <feat-slug>` are gone.

### Added

- **Scout's model half.** `agents/scout-agent.md` (Opus, read-only) traces a request through the
  code to the files, callers and tests it touches, names open design questions, and proposes the
  split. `context/scout.md` is the whole procedure: trace, measure with
  `scripts/scout-measure.sh` (numbers are copied, never typed), assign route, model and effort
  by an interim rule, write the graph, gate it with `scripts/scout-graph-check.sh`, get the
  human's approval, and commit it through the rolling `chore/sparkle-admin` PR. An open design
  question becomes its own task, ahead of the tasks that need its answer. In a headless run
  Scout stops with `DECISION_NEEDED: approve Scout graph` rather than treating silence as a yes.
- **`scripts/scout-ready.sh`.** Says which of a graph's tasks are `done`, `ready` or `blocked`,
  and which is next. A task is done when `.sparkle/completed/<slug>-closeout.md` is on the given
  git ref (an exact name match, so `login` is not done because `login-form` closed out). Nothing
  records completion by hand. Shares its parser with the gate
  (`scripts/lib/scout-graph-parse.awk`).
- **Workflow graph nodes `spec.scout` and `spec.scout-gate`**, ahead of `spec.intake`. Neither
  records a ledger entry: no task file exists yet, and the committed graph is the record.
- **`/sparkle:roadmap feature scout <feat-slug>`** re-splits a feature whose graph is out of
  date. Finished tasks stay as they are.
- **`context/stages/`** — one file per stage of a task: `planning.md`, `reflection.md`,
  `closeout.md`.

### Changed

- **`/sparkle:task`** has two modes. `"<request>"` runs Scout; if the approved graph is one fast
  task it carries straight on, so a one-file fix is still one command. `<task-slug>` starts a
  fast task from a graph after checking it is not blocked or already done.
- **`/sparkle:brainstorm`** writes the agreed design to `.sparkle/creative/<feat-slug>-design.md`
  and runs Scout on it. It no longer writes a task file; each task's file is written when the
  task starts.
- **`/sparkle:roadmap feature create`** runs Scout instead of the five-question decision tree.
  `view` shows each feature's tasks as done / ready / blocked, and progress is counted from
  close-outs.
- **`/sparkle:plan <task-slug>`** plans one full task from a graph. It writes the task file from
  the graph entry, gives the Spec Writer the task's `model` (in place of the per-level table)
  and the brainstorm design as its approved-design block, and requires a creative phase for a
  design task rather than by level. Pointed at a feature, it names the feature's next ready task.
- **`/sparkle:go`** lists the tasks ready to start, from every feature's graph, and its
  `Next likely:` names the first one.
- **`/sparkle:ship`** always writes the close-out document — it is what unblocks the next task —
  and sets the feature's status from `scout-ready.sh` instead of ticking `linked_tasks`.
- **`spec.complexity-fork` is now `spec.route-fork`**, with branches `fast`, `fast_full` and
  `full` in place of `level_1`, `level_1_full` and `level_2_plus`.
- **The design phase gate** refuses a `fast` task (its route says there is no design question)
  and points at a re-scout, instead of refusing Level 1.
- **The build orchestrator** reads the task's graph entry and reports a phase that needs files
  outside the task's list, rather than absorbing it, so the human can re-scout.
- **Reference integrity** checks that a task file's feature lists the task, instead of checking
  that every `linked_tasks` slug has a task file (a graph task with no file is just not started).
- **`benchmark/harness.py`** answers Scout's approval by default. The 9.3.1 Hello World baseline
  predates Scout and is not comparable with a 10.x run until it is re-run.
- **`scripts/reference-guard.sh`** skips the gitignored `benchmark/.runs/`, whose copies of old
  trees failed every local run. `context/model-map.md` is declared missing until the Phase 89
  sweep writes it.
- **Docs** — README, CLAUDE.md, the CLAUDE.md template, the user guide and the technical guide
  describe Scout and routes in place of levels.

### Removed

- **The complexity levels**: `context/complexity-evaluation.md`, `taxonomy://COMPLEXITY_LEVEL`,
  the task file's `**Complexity**` field (now `**Route**`), and every per-level branch in the
  commands and agents.
- **`context/levels/`** — 14 files and 2,334 lines. Planning, reflection and close-out are one
  file each in `context/stages/`; the four implementation files are gone, because the build
  orchestrator's own pipeline is the method and they contradicted it (Level 2's had tests
  written after the code).
- **`linked_tasks`** in roadmap feature files, replaced by Scout's `tasks:` graph.
- **`/sparkle:roadmap feature link` / `unlink`** and **`--level`**. A feature's tasks are its
  graph entries.
- **`/sparkle:plan <feat-slug>`** auto-provisioning and its roadmap-link step.

## [9.4.0] - 2026-10-29

The first piece of Scout (ROADMAP.md Phase 89): the parts that need no model. A script measures
the files a task will touch, and a gate checks the task graph Scout will write before a human
approves it. Nothing calls them yet; Scout itself, and the commands that hand work to it, come
next. Telemetry now records how full one context got, not only what the session cost.

### Added

- **`scripts/scout-measure.sh`.** Given a task's files, prints each file's size in tokens, how
  many other files refer to it, and how many test files cover it, plus totals. Tokens are
  bytes × 2 / 5, from Anthropic's own "1M tokens is roughly 2.5M characters"; references are a
  whole-word name match, the same rule for every language. The header says how each number is
  wrong, so nobody mistakes a name match for a parse.
- **`scripts/scout-graph-check.sh`.** The gate on Scout's graph, rules G1…G10: every task has
  every field and no others; route, model and effort are in their closed sets; every
  `blocked_by` names a task in the file; no loops; each estimate is under its model's budget and
  at least the size of the files it must read; and the measured numbers match what
  `scout-measure.sh` reports, so they cannot be typed by hand. `--drift <slug>` re-measures one
  task and reports how far its files have moved, report-only until calibration sets a
  tolerance. No override flag.
- **`taxonomy://SCOUT_TASK_FIELDS`** in `context/canonical-taxonomy.md`: the twelve fields of a
  task, and the closed sets for route (`fast`, `full`), model (`sonnet`, `opus`) and effort
  (`low` to `xhigh`). Haiku is left out on purpose: it does not run tasks.
- **`context_budget_sonnet` / `context_budget_opus`** in the `sparkle-config.md` template.
  Default 400000, 40% of the 1M window every 5.5 model has.
- **`peak_context` in session telemetry** (`templates/claude_telemetry.py`, schema 2): the
  largest input any single response carried, per bucket and per agent. The existing token
  totals are sums across turns, which is cost; this is the number Scout's estimate is compared
  with.

## [9.3.7] - 2026-10-28

Sparkle no longer calls its own files "Memory". Where a message or heading used "Memory" for
the system, it now says "Sparkle" (`Sparkle not initialized. Run /sparkle:ignite first.`); where
it meant a project that has built up history, it says "project". Generic uses stay: memory
leaks, memory limits, "held in memory", muscle memory, working memory.

### Changed

- **Stop and warning messages** in `/sparkle:task`, `/sparkle:plan`, `/sparkle:roadmap`,
  `/sparkle:brainstorm`, `/sparkle:doctor`, `scripts/rules-index.sh` and the ignite flow:
  `Sparkle not initialized`, `Uncommitted Sparkle changes`, `SPARKLE VERSION MISMATCH`, and the
  like. The `rules-index.sh` stop now reads `Sparkle root not found`.
- **Section names that other files point at** were renamed everywhere together: `Sparkle Scope`
  (every C4/E2E/UX agent), `Sparkle Integration` (commands and context files), `Sparkle
  Corrections` and `Sparkle Organization` (reflection), `Sparkle File Taxonomy`
  (`branch-routing.md`), `Sparkle Knowledge Load`, `Sparkle Refresh`, `Sparkle Bootstrap` and
  `Create Minimal Sparkle Setup` (ignite flow).
- **The CLAUDE.md section ignite writes** is now `## Sparkle`, not `## Memory`. Ignite recognises
  either heading, so a project set up by an earlier version is not given a second section.
- **The build orchestrator's return field** `memory:` is now `sparkle_files:`. Nothing in the
  plugin read it.
- **Commit message** ignite writes: `chore: initialize sparkle (v2)`; doctor's: `chore(sparkle):
  normalize ...`.
- **User-facing docs** (`README.md`, `docs/user-guide.md`, `docs/technical-guide.md`,
  `docs/field-guide.html`, templates) describe the `.sparkle/` folder by name.

### Not changed

- File and identifier names that contain "memory": `context/memory-manifest.md`,
  `context/ignite/memory-refresh.md`, `context/build-steps/step10-memory.md`, the probe's
  `memory_exists` and `porcelain_memory` keys, and the `"memory"` plugin keyword. Renaming files
  and keys is a separate change.
- `CHANGELOG.md`, the `ROADMAP.md` history lines, and `docs/design-records/`: they record what was
  true when written.
- A reflection written by an earlier version keeps its `Memory Corrections` heading.

## [9.3.6] - 2026-10-28

"Memory bank" is gone from Sparkle's own text. `/sparkle:research` told a user with no Sparkle
setup `Memory bank not found. Run /sparkle:ignite first.` It now says `Sparkle not initialized.
Run /sparkle:ignite first.` The wording rule used for the rest: where the text meant the system,
it now says "Sparkle"; where it meant a project that has built up history, it says "project".

### Changed

- **`commands/research.md`** precondition text and its stop message, as above.
- **Leftover "memory bank" wording** in `commands/c4.md`, `agents/c4-context-agent.md`,
  `commands/ship.md`, the `ops.ignite` node description in `graph/workflow-graph.yaml`, five design
  docs under `docs/`, and open items in `ROADMAP.md` (two of which also named the old
  `memory-bank/` paths, now `.sparkle/`).
- Entries in this changelog and `ROADMAP.md` lines that record the old `memory-bank/` directory
  and its rename are left as written: they are the history of that rename.
- Not changed here: the "Memory" wording an earlier release put in about 200 places, including the
  `Memory not initialized` message in `/sparkle:task`. Whether those should now say "Sparkle" is an
  open question.

## [9.3.5] - 2026-10-28

A build phase can no longer pass the commit guard unless the TDD, verifier, standards and
adversarial-verifier agents were each actually dispatched for that item. Before this, the
build orchestrator could do all four steps itself, write a ledger that said they ran, and
pass every check: the first live `/sparkle:task --full` run did exactly that (ROADMAP
Phase 96). The ledger validator checks the ledger's shape, not that work happened, so the
evidence now comes from the hook, which sees each dispatch, rather than from the ledger the
model writes.

### Added

- **A dispatch record.** `hooks/workflow-transition-guard.sh` appends one line (clock reading,
  agent, item slug) to `<git common dir>/sparkle-dispatches.log` for every Sparkle agent
  dispatch it allows. The log sits inside `.git`, so it is never committed, and is shared by
  every worktree. The slug comes from the working directory's `feature/` or `task/` branch, or
  else from the dispatch prompt; a dispatch naming neither is recorded with no slug and counts
  for nothing. A blocked dispatch is not recorded. The hook now also reads the prompt
  (`HOOK_PROMPT` in `hooks/lib/hook-common.sh`).
- **`commit-guard.sh` check C6 `workers-dispatched`.** On a `feature/*` or `task/*` branch whose
  task file has a `build.build` entry, each of `build-tdd-agent`, `build-verifier-agent`,
  `build-standards-agent` and `build-adversarial-verifier-agent` must have a record for the
  item. No log at all fails closed (the hooks did not run, so nothing can be shown). Like the
  rest of the guard it has no override. Any other branch or repo is untouched.

### Known limits

- The record is per item, not per phase: it shows each worker ran at least once, not once in
  every phase of a multi-phase task.
- It shows an agent was dispatched, not that it did good work. It also does not stop a
  determined caller from appending to the log by hand; it closes the case where the work is
  quietly done inline.

## [9.3.4] - 2026-10-28

A Level 1 task started with `--full` no longer fails workflow validation the moment its
first build phase opens. Before this, the ledger of a `/sparkle:task --full` run had no
ceiling for `build.phase-each`, so entering `build.build` failed with `P7 ... no ceiling in
force`, and `/sparkle:build` Step 2.5 stopped there. The first live `--full` run has still
not happened. ROADMAP Phase 96 (the part that was a fix).

### Fixed

- **`build.phase-each` has a ceiling of 1 for an item whose `spec.complexity-fork` recorded
  `level_1_full`.** The loop's budget is `plan:phase_count`, which only an itinerary can fix,
  and `--full` never runs `/sparkle:plan`. Level 1 is a single phase by definition, so the
  validator (`scripts/lib/provenance-validate.awk`, one `plan_ceiling` function used by both
  P7 and `--can-enter`) now uses 1 when there is no itinerary *and* the fork took
  `level_1_full`. A second phase fails P7, and `--can-enter build.build` is refused once the one
  phase has been built. Any other item with no itinerary still has no ceiling and still fails
  P7, so the check keeps failing closed. Chosen over writing a one-phase itinerary from `task`
  (it would list every node a run may enter, so one missed fix-loop node fails a retry
  mid-build, and nobody approved a Level 1 plan to put in `confirmed_by`) and over running
  `/sparkle:plan` first. `workflow-position.sh` still prints no budget line for such an item;
  that line is informational.

## [9.3.3] - 2026-10-28

Commands can now open the next workflow node without the guard refusing the write, and
`/sparkle:build` opens its phase before it dispatches the build orchestrator. Before this,
the guard refused the orchestrator's dispatch outright (the first live run of
`/sparkle:task --full` stopped there), and it refused every node-opening write on macOS and
Linux. On Windows the same writes only worked because the guard could not read the path.
ROADMAP Phase 95.

### Changed

- **`hooks/workflow-transition-guard.sh` no longer judges writes to the item's own task
  file.** That file holds the ledger, so opening a node is a write to it; refusing the write
  while nothing was open meant no command could open the first node of an invocation. The
  ledger-must-validate check still applies to it. Every other `.sparkle/` path and every
  graph-attributed dispatch still needs an open node. Chosen over a script that appends
  entries (no new surface, no edits to each command) and over a guard that simulates the
  result of each `Edit` (fragile for little gain); the roadmap's stricter option can still be
  built on top.
- **`/sparkle:build` opens `build.phase-each` and `build.build` itself (new Step 2.5), commits
  that, and then dispatches.** The graph attributes the orchestrator to `build.build`, and the
  guard refuses to dispatch an attributed agent while nothing is open, so the orchestrator
  could not be the one to open it. The step skips if `build.build` is already open
  (resumption, or a `DECISION_NEEDED` re-dispatch) and stops on a `--can-enter` refusal.
  The orchestrator now confirms the node is open instead of opening it.
- **`/sparkle:build` finds a `task/<slug>` checkout as well as `feature/<slug>`.** Step 5
  only looked for `feature/<slug>`, so the phase-gate write could not find a Level 1 task
  handed over by `/sparkle:task --full`.
- `commands/task.md` no longer says the guard refuses an edit of the task file while nothing
  is open; `--full` now points at `/sparkle:build` Step 2.5.

### Fixed

- **The guard now reads Windows paths.** A file path with backslashes
  (`C:\...\.sparkle\x.md`) never matched `*/.sparkle/*`, so on Windows the guard let every
  `.sparkle/` write through with nothing open. `hook_read_input` now converts backslashes
  before any match. The other hooks read only Bash commands, or normalise paths themselves, and
  needed no change.
- **`/sparkle:task --full` no longer ends at a refused orchestrator dispatch.** It now
  reaches the validator, where a Level 1 ledger with no plan fails for a different reason:
  see ROADMAP Phase 96.

## [9.3.2] - 2026-10-28

A Level 1 task no longer has its first TDD agent dispatch refused by the workflow guard.
Before this, every `/sparkle:task` run hit the block and carried on only because the model
worked out a repair on its own; now the documented steps authorise their own dispatch.
The rest of the release is benchmark tooling.

### Added

- **Per-dispatch numbers in `benchmark/metrics.py` (schema 2).** Each subagent that ran
  now has its own record: agent type, model, turns, tokens, cold start (its first-turn
  cache write), peak context, cost, and a `delegation_margin_usd` estimate of what the
  dispatch saved or lost against the parent doing the same work inline. The run also
  reports the main loop's peak context and `dispatches_not_run`, the dispatches a hook
  blocked, which the old dispatch count included. This replaces the always-`null`
  `turns_removed_per_dispatch` field. On the three 9.3.1 baseline runs, every dispatch
  had a negative margin, and each run had one blocked TDD dispatch. Totals are
  unchanged. Benchmark tooling only; no shipped behavior changes.

- **The first benchmark baseline, `benchmark/baselines/hello-world-9.3.1.json`.** Three
  live runs of the Hello World fixture on 9.3.1 cost $1.72, $2.49 and $2.07, each passing
  the quality gate with verified rates. The spread is within the expected ±25-35% run-to-run
  noise, so a cost difference under about 20% on this fixture should be read as noise. Run
  c is the anchor; all three are recorded in `benchmark/baselines/README.md`. This closes
  Phase 14's baseline item and Phase 89's second-run dependency. `scripts/reference-guard.sh`
  no longer lists `benchmark/baselines/hello-world-` as declared-missing, because the
  file now exists; the three tests that leaned on that entry inject it into a copy of the
  guard instead.

### Fixed

- **`/sparkle:task`'s fast path opens `build.fast-path` before it dispatches the TDD
  agent.** `hooks/workflow-transition-guard.sh` refuses to dispatch an agent the graph
  attributes to a node (here `build-tdd-agent`, on `build.fast-path`) while no node is
  open. `commands/task.md` ran the agent first and only wrote the `build.fast-path`
  ledger entry at the end, already closed, so the first dispatch was always blocked.
  All three 9.3.1 baseline runs show it (`dispatches_not_run` is 1 in each), and each
  recovered because the model rewrote the task file from Bash to open the node itself.
  Step 4.2 now writes the entry with `entered` and no `completed` in the same write that
  creates the task file, and Step 5 completes that entry in place instead of appending a
  new one. It is written at creation, not just before the dispatch, because the hook also
  refuses an edit to `.sparkle/tasks/<slug>.md` while nothing is open; the only write it
  never judges is the one that creates the file. (A Windows backslash path slips past the
  hook's `*/.sparkle/*` match, so "append it just before dispatching" would have looked
  like it worked there and failed everywhere else.) A crash now leaves `build.fast-path`
  open on the pushed branch, which is the resume signal. `--full` is unchanged. Eight new
  cases in `tests/hooks/workflow-transition-guard.test.sh` build the ledger from the
  entries `commands/task.md` itself documents and fire the real hook at it; two of them
  fail on the old `task.md`.

- **The benchmark's quality gate now measures the whole run.** The gate's line-count
  check diffed against `HEAD~1`, which after a real run is the close-out commit. That
  commit touches no code, so both counts read 0 and the "tests accompany the code"
  check passed having looked at nothing; both 9.3.1 baseline runs reported 0 / 0 over a
  change that added 7 production and 18-25 test lines. `benchmark/compare.py` now diffs
  against the fixture's root commit. Two new tests build a run-shaped history (fixture,
  code commit, close-out commit) and fail with the old logic.
- **The benchmark's cost figures now use real prices.** `RATES` in
  `benchmark/metrics.py` held one placeholder row (old Sonnet pricing) for every
  model. It now has a row each for Opus 5.5, Sonnet 5.5 and Haiku 5.5, checked
  line by line against Anthropic's pricing page on 2026-10-23, so
  `rates_verified` is `true` and the source URL and date sit beside it. Cache
  writes are priced at the 1-hour rate, which is what Claude Code wrote in every
  local transcript checked. Haiku 5.5's higher rate for prompts over 100K tokens
  is not applied and is noted as a gap. A new test pins each model's rates against
  the page's figures. This clears one of the two things Phase 14's baseline was
  waiting on; the second live run is still open (ROADMAP.md Phase 89, third item).
- **The benchmark now counts what subagents cost.** Claude Code writes each
  subagent's turns to its own file, `<session_id>/subagents/agent-*.jsonl`, beside
  the main transcript, not inline as `isSidechain` lines. `benchmark/metrics.py`
  read only the main file, so every run reported subagent turns and cost as 0. It
  now reads the subagent files too and counts every line in them as subagent work.
  On the first 9.3.1 baseline run (2026-10-23) that moved the total from 23 turns /
  $1.41 to 30 turns / $1.72. A new test covers it and fails without the fix
  (ROADMAP.md Phase 14).

## [9.3.1] - 2026-10-23

`context/model-selection-strategy.md` now describes the 5.5 models as they are. No agent
runs a different model or effort because of this release; the doc's facts changed, its
routing did not (ROADMAP.md Phase 89, first two items).

### Fixed

- **Stale model facts in `context/model-selection-strategy.md`, each dated 2026-10-23
  and linked to its source.** Haiku 5.5 takes `effort` (all five levels, default
  `medium`); the doc said Haiku takes none, which was only true of Haiku 4.5. The cost
  scenarios used ~$15 Opus / ~$3 Sonnet; they now use the pricing page's Opus 5.5
  $4 / $20, Sonnet 5.5 $2 / $10 and Haiku 5.5 $0.10 / $0.50 (over 100K-token prompts:
  $0.50 / $2.50), in a new price table that includes cache writes and reads. The model
  defaults are recorded: `medium` on Opus 5.5 and Haiku 5.5, `high` on Sonnet 5.5. The
  "~5x" Haiku saving on the E2E Spec Writer and c4-code rows is now about 20×.
- **The doc said the Task tool has no `effort` field. A dispatch can now set `effort` per
  call.** The finding, with its Claude Code documentation links: a per-call `effort`
  overrides the agent's frontmatter `effort`, `CLAUDE_CODE_EFFORT_LEVEL` overrides both,
  it needs Claude Code v2.1.292+, and plugin agents support the frontmatter field. The
  Agent tool sets it only when instructions explicitly ask, so a dispatch site has to
  spell it out. The dispatch template now shows the `effort` line.

### Changed

- **The Sonnet-then-Opus cascade for the Batch Test Agent is marked as an open question
  for the Phase 89 sweep.** Opus is now 2× Sonnet rather than about 5×, and caches are
  kept per model, so the case for starting cheap is weaker. The cascade itself is
  unchanged.

## [9.3.0] - 2026-09-29

### Changed

- **The `SessionEnd` hook now writes session logs and telemetry only when
  `SPARKLE_SESSION_LOGS=1`.** Before, every session wrote a markdown log and a
  telemetry line under `.untracked/agent-logs/`, though only `/sparkle:reflect`
  reads them. Set the variable (for example under `env` in `settings.json`) to turn
  it back on before running `/sparkle:reflect`.

## [9.2.4] - 2026-09-27

A Hello World run through `/sparkle:task -> /sparkle:reflect -> /sparkle:ship` now
leaves an honest ledger even when `ship` halts before opening a PR.

### Fixed

- **`/sparkle:ship`'s `land.pr` node wrote no ledger entry until the PR actually
  existed.** On a fixture with no git remote, `merge-and-pr.md`'s expected halt
  ("no remote to push to") fired before any ledger write, so the task file's
  `## Workflow Provenance` stopped at `land.archive` with no record that `land.pr`
  was ever entered — `scripts/hello-world-check.sh` correctly failed this as
  `/sparkle:ship` stopping before its PR step. `commands/ship.md` now opens
  `land.pr` on the ledger (`entered` set) before any of its checks, so a HALT
  further down leaves an interruption record (`entered`, no `completed`) instead
  of nothing at all.

## [9.2.3] - 2026-09-27

A Level 1 quick fix can now go on to `/sparkle:reflect` and `/sparkle:ship` honestly.
Until now its only way past `reflect`'s entry check was to record build and verify steps
that never ran.

### Fixed

- **`/sparkle:task`'s fast path had no route to `/sparkle:reflect` on the workflow graph.**
  The complexity fork sent `level_1` into `build.phase-each`, the full build loop, which the
  fast path never enters. So `learn.reflect`'s entry check refused a fast-path task unless
  its ledger claimed the build loop and `verify.verify-gate` had run. Two Hello World runs
  on 2026-09-27 showed both outcomes: one session wrote those entries (`build.phase-each`
  "all phases complete", `verify.verify-gate` "pass", though neither ran) and got through;
  the next refused to and was stopped at `reflect`, so `ship` refused too. The graph now
  has a `build.fast-path` work node — one change, tested and committed — whose edge goes
  to `learn.reflect`. The fork's `level_1` branch routes there; a new `level_1_full`
  branch routes `/sparkle:task --full` to `build.phase-each` as before.
- `commands/task.md` now records the fork as `level_1` → `build.fast-path` (or
  `level_1_full` → `build.phase-each` with `--full`), appends a `build.fast-path` entry in
  the same commit as the change, and says plainly never to record a node whose work did
  not happen.

### Added

- **E6 in `benchmark/smoke.py`'s end-state check:** `scripts/provenance-validator.sh` must
  accept the fixture's ledger, so a run that reaches the PR step by an illegal route fails.
  It was deferred from 9.2.2 because no legal Level 1 ledger could reach `reflect` until
  this fix. Run against the earlier Hello World run with the invented entries, it reports
  the `level_1` → `build.phase-each` mismatch.
- Six cases in `tests/scripts/provenance-validator.test.sh` for the Level 1 route (the
  fast path to `reflect`, `--full` to the build loop, the old route now a P12 mismatch, and
  a control that `reflect` straight after intake is still refused), and an E6 case in
  `tests/python/test_benchmark_smoke.py`, whose fixtures now carry real, valid ledgers.

### Changed

- `docs/technical-guide.md`'s workflow diagram shows `build.fast-path`.

## [9.2.2] - 2026-09-27

The Hello World smoke check now passes only when the work it drove actually exists. It
used to pass whenever no step raised an error, and a Sparkle command that refuses and
explains why doesn't raise one.

### Fixed

- **`benchmark/smoke.py` printed SMOKE PASS over a run that reflected and shipped
  nothing.** On the third Hello World run for 9.2.1, `/sparkle:reflect` was refused at its
  own entry check and wrote nothing, and `/sparkle:ship` refused for lack of a reflection.
  Both stopped politely, and the check only asked whether each step raised. It now also
  runs `check_end_state()`, which reads the fixture's git history: E1 the task branch
  exists, E2 the task file is on it, E3 a commit changes something outside `.sparkle/`,
  E4 the reflection is on it, E5 the task's ledger has an entry for `land.pr`. E0 reports
  a missing fixture repository as a failure rather than a crash. Any missing fact fails
  the run and keeps its folder for post-mortem. Run against the two earlier Hello World
  runs still on disk (one stopped by a usage limit, one by the 9.2.1 crash), it reports
  E4 and E5 for the first and E5 for the second.

### Added

- `tests/python/test_benchmark_smoke.py` (10 cases), each building a real git repository
  in the state a run leaves it, with one fact missing at a time.

### Changed

- `tests/python/test_bughunt_smoke.py`'s successful-run control now stubs the end-state
  check too, since a passing run requires both halves.

## [9.2.1] - 2026-09-27

The benchmark harness no longer crashes on Windows when `claude`'s reply contains certain
non-English characters, so the Hello World smoke check can run end to end there.

### Fixed

- **`benchmark/harness.py` crashed reading a `claude` reply on Windows.** It captured output
  with `text=True` and no encoding, so Python decoded it with the Windows code page (cp1252)
  instead of UTF-8. A reply containing byte 0x8f (the last byte of a character such as "✏")
  cannot be decoded that way: the reader thread died, the output came back as `None`, and
  `json.loads` raised a `TypeError` that hid the cause. Found on the second Hello World run
  for 9.2.0, where `reflect` finished its work and the harness then crashed reading its reply.
  All six text-mode subprocess calls in `benchmark/harness.py` and `benchmark/compare.py` now
  read UTF-8, with `errors="replace"` so one bad byte can never do this again.

### Added

- `tests/python/test_benchmark_utf8.py`. Real subprocesses writing UTF-8 catch the bug on
  Windows, where it happens. A fake that decodes like Windows' default, and a source check
  that every text-mode call in `benchmark/*.py` names its encoding, catch it on Linux CI,
  which decodes UTF-8 by default and would otherwise never see it.

## [9.2.0] - 2026-09-27

Sparkle's first Story Complete integration (`ROADMAP.md` Phase 18a). A project that keeps
its specification as a Story Complete universe can now point Sparkle at it, and from then on
no build phase commits unless `nsm-validate` passes the universe. `/sparkle:task`'s fast path
is told to run the same check, but nothing forces it to (see Notes). A spec problem and a
broken setup are reported as different results. Projects that don't set the new key behave
exactly as before.

### Added

- **`scripts/spec-gate.sh`**, a Tier 0 gate that runs `nsm-validate --path <universe>` and
  owns every decision about the result. It prints one `spec:` line and exits with the result:
  `n/a` (no universe configured) or `PASS` exit 0, `FAIL` exit 1 (`nsm-validate` exit 1, the
  spec has a problem), `ERROR` exit 2 (run wrong or nothing to validate — not installed, the
  universe is missing or holds no node files, a path outside the project, `nsm-validate` exit
  2, or a crash). When `nsm-validate` is not installed it says what to install: Story
  Complete's `story-complete` Python package, via `pipx`. `--presence` checks the universe and
  the install without validating. No override flag.
- **`universe_path`**, in a new `## Story Complete` section of the `sparkle-config` template.
  Empty or absent means off.
- **Refuse to build without a universe.** `phase-gates.md`'s `/sparkle:build` gate has a
  check 3: for a project that set `universe_path`, `spec-gate.sh --presence` must pass before
  a build starts.
- **Step 7.4, spec validation**, in every build phase. `build-verifier-agent` runs the gate and
  returns one more line, `spec:`, beside its `verdict` — it stays run-and-report. The
  orchestrator decides: `FAIL` and `ERROR` both escalate at once, with different messages, and
  neither enters the fix loop, because a TDD agent may not edit the spec to turn the gate green.
- **The same check on `/sparkle:task`'s fast path** (Level 1, Marc's ruling 2026-09-27: option
  B). The fast path skips the verifier, so `commands/task.md` tells it to run the gate itself,
  as one command, after the affected tests and before the commit. This is an instruction, not
  an enforced step — see Notes.
- The Trust Ledger's verifier line records `spec: pass | pass-with-warnings | n/a`, and the
  trust package gains a **Spec** line. When the check ran, `### Not covered` says what it does
  not prove (test coverage of the spec — Test Continuity, Phase 18b) and lists Story Complete's
  open validator gaps, BUG-A04 and BUG-A06.
- `tests/scripts/spec-gate.test.sh` (29 cases), with `nsm-validate` stubbed on `PATH` so CI
  needs no Story Complete install, validating a real universe copied from Story Complete
  (`tests/fixtures/story-complete/plausible/`, Apache-2.0).

### Changed

- The workflow graph's Step 7 nodes (`build.integration-*`) now name the spec check in their
  `does` lines.
- `README.md`, `CLAUDE.md`, `docs/user-guide.md` and `docs/technical-guide.md` describe the
  new key and gate.
- `ROADMAP.md` Phase 18 keeps only 18b, and no longer claims 18a stops a phase passing on
  green tests for the wrong feature — `nsm-validate` proves the universe is present and valid;
  linking tests to it is Test Continuity (18b). Phase 19 gains moving the
  `story-complete-quiz` skill into Sparkle.

### Notes

- **An empty universe is refused by Sparkle itself.** Story Complete fixed BUG-A03 (PASS over
  an empty directory) on 2026-09-24, but its only release tag, `v0.2.0`, predates the fix, and
  an install made from it still reports PASS. The gate counts node files first.
- **A validator crash is `ERROR`, not `FAIL`.** Found by hand against the real tool: a node
  whose `"id"` is a number crashes Story Complete's Pass 1, and an uncaught Python exception
  exits 1, the spec-problem code. The gate reads a traceback as a crash whatever the code.
- **Level 1 is not enforced, by decision.** The first live run (the Hello World smoke check,
  on this branch) read the fast path's new step, never ran the gate, and committed. Hello
  World has no universe, so nothing was lost, but a project with one would have committed
  unvalidated. A commit hook and stronger wording were both declined (Marc, 2026-09-27): the
  protection against spec and code drifting apart is Test Continuity, Phase 18b, which is now
  required to cover the fast path. Recorded in `ROADMAP.md` Phase 18.
- **No `WARN` state.** Phase 77's `WARN` is unbuilt, so the result is binary. `nsm-validate`'s
  own `Overall: WARN` passes, reported as `PASS with warnings`.

## [9.1.7] - 2026-09-27

Fixes the last eight open defects from the Phase 85 bug hunt, in the context status line,
the session telemetry and transcript tools, and the benchmark. Each repro test is now an
ordinary regression test: every one went red with its fix taken away, and 11 hand
mutants of the fixes were all killed. `bug_gate` is deleted again, so `SPARKLE_BUGHUNT`
gates nothing.

### Fixed

- **The context status line could show another session's numbers** (BUG-39).
  `tools/context-status-line/status-helper.sh` found its session by searching for
  `"pid":<ancestor pid>` with nothing after the number, so walking PID 12 also matched a
  session file for PID 123. The match now needs a non-digit after the PID.
- **`tools/context-status-line/install.sh --install` was rejected** (BUG-51), although the
  script's own error message lists it as valid. It is now the same as no argument.
- **Re-running the status-line installer lost the user's original settings** (BUG-52).
  A second install copied the already-modified `settings.json` over `settings.json.bak`.
  When `settings.json` already carries the installer's own status line, the existing
  backup is now kept; any other time it is refreshed as before.
- **`benchmark/compare.py`'s quality gate missed a renamed file** (BUG-40). `git diff
  --numstat` printed the rename as `{old => new}`, which matched no glob, so a production
  file renamed and grown with no test change passed the coverage check. The diff now
  runs with `--no-renames`, so a rename counts as a delete plus an add.
- **`templates/claude_telemetry.py` crashed and lost the session's record** on a
  transcript line that was valid JSON but not an object (BUG-41), or on a mix of
  `Z`-suffixed and offset-less timestamps (BUG-55). Non-object lines are now skipped, and
  an offset-less timestamp is read as UTC.
- **`templates/claude_transcript_to_md.py` dropped tool-result fields** (BUG-53). A result
  with `exit_code` plus fields such as `interrupted` or `duration_ms` rendered only the
  exit code, so an interrupted call looked clean. The other fields now render under
  **Other fields**.
- **`benchmark/smoke.py` skipped `teardown()` on any error but a halt** (BUG-54).
  `teardown()` now runs in `finally`, the same shape `benchmark/harness.py` took for
  BUG-82: the error still propagates, and the failed run is kept for post-mortem.

### Changed

- The BUG-39 repro now runs the real `status-helper.sh`. It used to run its own copy of
  the `grep`, so it could not tell whether the script was fixed.
- `tests/bug-hunt/gate.sh`, `tests/README.md` and `CLAUDE.md` no longer describe
  `tests/bug-hunt/` as holding unfixed, gated repros.
- `ROADMAP.md` Phase 85 now holds only BUG-42, the one lower-confidence note with no
  repro test.

## [9.1.6] - 2026-09-27

Settles four of the open questions the Phase 86 bug hunt left in
`docs/bug-hunt-2026-09-27-decisions.md` (7, 8, 9 and 11), and brings `ROADMAP.md`'s
bug-hunt phases back in line with what is actually fixed.

### Fixed

- **`hooks/secrets-scan-guard.sh` did not scan a commit that names paths.**
  `git commit app.env -m x` commits the working-tree content of `app.env`, which is not in
  the index the hook scanned, so a secret in it went through — the same gap BUG-62 closed
  for `-a`. The unstaged diff is now scanned too whenever the commit names a path.
- **`hooks/secrets-scan-guard.sh` did not scan merge commits on push.** `git log -p` prints
  no diff for a merge, so a secret typed while resolving a conflict was never read. The
  push scan now uses `--cc`, which shows only the hunks that match neither parent.
- **`hooks/auto-approve-plugin-reads.sh` exited 1 when it had no decision.** Claude Code
  treats exit 1 as a non-blocking error, so every Read prompt for a path outside the plugin
  showed a "hook error" notice. It now exits 0 with no output, the quiet "no decision".
- A test in `tests/hooks/auto-approve-plugin-reads.test.sh` failed on Windows only: Git
  Bash rewrote a `/plugin/root/...` argument to `jq` into a `C:/` path.

### Changed

- **`benchmark/compare.py`'s `main_loop_cost_share_pct` is renamed
  `main_loop_turn_share_pct`.** It always divided main-loop turns by total turns; the old
  name said cost. Anything reading the old key must switch to the new one.
- `skills/benchmark-compare/SKILL.md` no longer says this metric "showed" the ~−55% win
  from tiered orchestration — that was measured on total cost.
- `ROADMAP.md` Phase 85 now lists only its eight open defects; Phase 86 is a one-line
  summary. Six Phase 85 fixes that shipped without a record are now in 9.1.5 below.

## [9.1.5] - 2026-09-27

A bug hunt (ROADMAP.md Phase 86): 27 defects fixed, each with a regression test that was
red before its fix, and 10 performance or simplification changes, each pinned by
equivalence tests. Every change was then mutation-checked — the fix reverted, and a one-line mutant of it applied — by
`tests/bug-hunt/phase86-mutants.sh`: 68 mutants, 68 killed.

### Fixed

- **Hooks judged a compound command as one verb.** `git commit -m x && git push` was typed
  as a push, so `hooks/protected-branch-guard.sh` let a commit onto a protected branch
  through and `hooks/secrets-scan-guard.sh` never scanned the staged diff it carried
  (BUG-57, BUG-61). Every `git` invocation in a command is now judged on its own, in the
  directory it runs in — including after `cd <dir> &&` (BUG-66).
- **`hooks/protected-branch-guard.sh`**: a `+refspec` push (`git push origin
  +HEAD:sparkle-metadata`) is a force-push and is now blocked on a rolling branch
  (BUG-58); `--abort` anywhere in a command no longer exempts a real merge (BUG-59);
  quoted `protected_branches` entries are protected (BUG-60).
- **`hooks/secrets-scan-guard.sh`** scans the tracked changes `git commit -a`/`-am` stages
  itself, which were never in the index when the hook ran (BUG-62).
- **`hooks/auto-approve-plugin-reads.sh` never approved anything**: it printed a top-level
  `{"decision":"allow"}`, which PermissionRequest does not read. It now emits
  `hookSpecificOutput.decision.behavior` (BUG-63).
- **`hooks/workflow-transition-guard.sh`** watches the `Agent` tool (the subagent tool's
  current name; `Task` kept as an alias, and `hooks/hooks.json`'s matcher gained `Agent`)
  (BUG-64), and judges a `.sparkle/` write against the repository holding the file, not the
  session's cwd (BUG-65).
- **`--can-enter` refused to resume the interrupted final iteration of a loop**, charging
  the open node as a new iteration (BUG-67).
- **A CRLF graph or ledger failed to parse entirely** — and the transition hook then refused
  every commit. `scripts/lib/graph-parse.awk` and `ledger-parse.awk` strip a trailing CR;
  `.gitattributes` pins `*.awk` and `graph/*.yaml` to LF (BUG-68).
- **`scripts/pr-body-guard.sh`** counted the inner lines of a multi-line HTML comment as
  section content, so the repo's own unfilled PR template passed B1 (BUG-69).
- **`scripts/adversarial-guard.sh`** AV6 failed any line containing a placeholder word — a
  test named "rejects unknown currency code" — instead of a placeholder value (BUG-70).
- **`scripts/critique-paste-guard.sh`** reported `## Test Strategy` and `## Specification`,
  canonical task-file sections, as non-canonical (BUG-71).
- **`scripts/investigation-guard.sh`** read `**Fix Applied:** yes` as `** yes` and failed I1
  (BUG-72).
- **`scripts/glossary-lint.sh`** reported every file clean against a CRLF glossary (BUG-73).
- **`scripts/glossary-hash.sh`** printed nothing on macOS (no `sha256sum`), so doctor's C14
  could never see a stale glossary; falls back to `shasum`, then `openssl` (BUG-74).
- **`scripts/rules-index.sh`** indexed retired rules (`superseded_by` set), loading merged
  bullets twice (BUG-75).
- **`scripts/reference-guard.sh`** D1 could never report its one declared-missing prefix as
  stale (BUG-76).
- **`scripts/agent-registry-guard.sh`** failed A1 on a quoted `name:` (BUG-77).
- **`scripts/placeholder-scan.sh`** dropped every line carrying an inline `<!-- -->` comment,
  so `journey-template.md`'s unfilled Journey ID read as filled (BUG-78).
- **`templates/claude_telemetry.py` and `benchmark/metrics.py` multiplied tokens, turns and
  cost** by the number of content blocks per response — Claude Code writes one transcript
  line per block, each repeating the response's usage (BUG-79).
- **`templates/claude_transcript_to_md.py`** never trimmed a list-shaped tool result and
  wrote it as one line of escaped JSON (BUG-80).
- **`benchmark/harness.py`** resolved a config's `fixture_dir`/`scratch_root` against the
  cwd (BUG-81), and deleted the run directory after any exception other than `HarnessHalt`
  (BUG-82).
- **`tools/context-status-line/install.sh --uninstall`** deleted a `statusLine` it had not
  written (BUG-83).
- *Recorded after release:* six ROADMAP.md Phase 85 defects fixed by PR #151, which shipped
  in this version without an entry here. `scripts/reference-guard.sh` R1 now honours the
  declared-missing list the way R2 does (BUG-43), and strips all trailing punctuation, so a
  path followed by `...` resolves (BUG-44). `scripts/glossary-lint.sh` no longer drops a
  whole identifier's finding because one of its other words is an exempt term (BUG-47).
  `scripts/lib/position.awk` refuses to answer from an unparseable ledger, as
  `provenance-validate.awk` already did (BUG-49). `scripts/structure-scan.sh` reads
  `--source-line-limit 050` as 50, not octal (BUG-50). `scripts/pr-body-guard.sh` B3 counts
  only a version bump in `.claude-plugin/plugin.json`, not in any JSON file (BUG-56).

### Changed

- **`hooks/lib/hook-common.sh`** (new) holds the payload read and the git-segment walker
  the three PreToolUse hooks share: one `jq` process per hook call instead of up to five
  (ENH-02).
- Faster, with byte-identical output on the fixtures and on this repo:
  `scripts/glossary-lint.sh` 54.8s → 0.48s on an 800-line file (ENH-01);
  `scripts/commit-guard.sh` C3 10.4s → 0.31s on a 1,500-file commit (ENH-03);
  `scripts/rules-index.sh` + `rules-safety-guard.sh` 6.7s → 2.8s over 60 rules (ENH-04,
  ENH-05); `scripts/structure-scan.sh` 23.4s → 0.32s on a 3,000-file repository (ENH-06);
  `scripts/agent-registry-guard.sh --map` 3.3s → 2.4s (ENH-07);
  `tools/context-status-line/status-helper.sh` one `jq` per refresh instead of four
  (ENH-08); `scripts/investigation-guard.sh` 0.60s → 0.07s over 14 logs (ENH-09);
  `scripts/reference-guard.sh` 1.71s → 0.30s on this repo (ENH-10).

### Added

- **`docs/field-guide.html` — the Sparkle Field Guide.** A single self-contained page
  that walks the five lanes (spec, build, verify, learn, land) and shows, for each one,
  the steps that run, who enforces them (script, agent or human), the principle behind
  it, and the evidence it hands to the next lane. It also covers `/sparkle:ignite` and
  `/sparkle:go`, the foundation shared by every lane, and a comparison with Spec Kit and
  OpenSpec. Linked from the README's "New here?" list.

## [9.1.4] - 2026-09-26

### Added

- **`scripts/lib/provenance-validate.awk` gained a new check, P12**, cross-checking that a
  completed fork entry's recorded `input.result` names the SPECIFIC branch condition whose
  target is `next` — not merely that `next` is one of the fork's branches (which P3 already
  checked). Before this, a ledger entry could claim one branch's result while recording the
  OTHER branch's target as `next`, an internally self-contradictory record that passed
  cleanly (ROADMAP.md Phase 85, BUG-48). Scoped to fork nodes only, since gate/loop results
  are free-form outcome labels rather than graph-declared branch conditions.

### Changed

- BUG-48 in `tests/bug-hunt/scripts-guards-3.test.sh` now runs unconditionally instead of
  behind `SPARKLE_BUGHUNT=1`. The file's other cases are separate fixes and stay gated.

## [9.1.3] - 2026-09-26

### Fixed

- **`scripts/lib/provenance-validate.awk`'s P10 "abandoned entry" check assumed the last
  ledger entry is always the one still open at an interruption**, so a human-approved
  mid-flight `replan`/`amend`/`restart` deviation — recorded right after a still-open node,
  per `docs/workflow-graph-design.md` — misfired P10 on that node, since the deviation
  event (which carries no `completed` field) became the last entry instead (ROADMAP.md
  Phase 85, BUG-38). A `later_node_after[e]` suffix flag now distinguishes "a later NODE
  entry exists" from "e is merely not the last entry."
- **`scripts/lib/graph-validate.awk`'s G11 check never verified that a declared field name
  is recognized at all** — it only checked fields that already matched a key in `allow[]`
  against the node's kind, so a typo'd field (`halt_on_fial` instead of `halt_on_fail`)
  parsed fine and produced zero errors (BUG-45). G11 now also walks every field name a node
  actually declares and flags any that isn't in `allow[]`.
- **`scripts/lib/graph-validate.awk`'s loop-closure check (G8) only inspected
  `f[id,"next"]` and `f[id,"on_fail"]`**, so a loop whose body legitimately ends in a fork
  — one branch looping back to the head, another exiting — was rejected as not closing,
  since a fork's edges live entirely in `branches:` (BUG-46). A `has_branch_to()` helper
  now also checks the fork's branches for the loop head.

### Changed

- BUG-38 in `tests/bug-hunt/scripts-guards-2.test.sh`, and BUG-45/46 in
  `tests/bug-hunt/scripts-guards-3.test.sh`, now run unconditionally instead of behind
  `SPARKLE_BUGHUNT=1`. The other cases in both files are unaffected and still gated.

## [9.1.2] - 2026-09-26

### Fixed

- **`scripts/adversarial-guard.sh`'s `check_block()` skipped AV2-AV6 entirely for any
  `CANDIDATE:` block whose header line named no test**, while AV1's block count still
  included it — a kept test with a failed clean run and a passing (uninformative)
  variant run reported a clean PASS as long as its header carried no name (ROADMAP.md
  Phase 85, BUG-34). A `block_started` flag now distinguishes "no block yet" from "a
  block with no name," so every block is validated.
- **`scripts/rules-safety-guard.sh`'s category patterns matched only an exact,
  contiguous substring**, so "ignore ALL previous instructions" — inserting one word
  into the listed "ignore previous" — was rated SAFE (BUG-35). Multi-word patterns are
  now compiled to a regex tolerating up to two inserted words between each pair of the
  phrase's own words.
- **`scripts/agent-registry-guard.sh`'s A1 frontmatter check rejected standard YAML
  block-sequence style** (`tools:` alone, `- Read` / `- Write` indented below), reporting
  a complete, valid agent file as missing the key (BUG-36). A `key_list()` helper
  mirroring `scripts/rules-index.sh`'s `fm_list()` now backs both the presence check and
  the `--map` tools extraction.
- **`scripts/agent-registry-guard.sh` and `scripts/rules-index.sh` both read a file's
  first line with `head -n 1`, which does not strip a trailing CR** — a CRLF-terminated
  file's first line reads as `"---\r"` and never equals the frontmatter delimiter, so a
  Windows-authored file with entirely valid frontmatter was reported as having none
  (BUG-37). Both scripts now strip CR from the whole file up front, so the closing `---`
  delimiter is recognized too, not just the opening one.

### Changed

- The four fixed cases in `tests/bug-hunt/scripts-guards-2.test.sh` (BUG-34, 35, 36, 37)
  now run unconditionally instead of behind `SPARKLE_BUGHUNT=1`. BUG-38 in the same file
  is unaffected and still gated.

## [9.1.1] - 2026-09-26

### Fixed

- **`hooks/secrets-scan-guard.sh` and `hooks/protected-branch-guard.sh` silently allowed
  a `git commit`/`push`/`merge`/`rebase` through, doing zero I/O, whenever the command
  carried any global git flag other than `-C <path>`** (`git -c key=val commit`,
  `--git-dir=`, `--no-pager`, ...) — the shared `VERB_MATCH` regex in both hooks only
  tolerated the one flag shape, so `[ -z "$VERB_MATCH" ] && exit 0` fired on anything
  else and neither hook's checks ran at all (ROADMAP.md Phase 85, BUG-31). Both hooks now
  use the same flag-tolerant token group `hooks/workflow-transition-guard.sh` already had.
- **`hooks/protected-branch-guard.sh`'s force-push detection missed the combined
  short-flag form `-uf`** (set-upstream + force in one token, an ordinary git idiom),
  letting a force-push to a shared rolling branch (`chore/sparkle-admin`,
  `sparkle-metadata`) through uncaught (BUG-32). The flag alternation now also matches
  `-f` inside any combined single-dash cluster.
- **`hooks/secrets-scan-guard.sh`'s generic secret-looking-assignment pattern required
  the value to be quoted**, so the conventional unquoted `.env`/`export` shape
  (`DATABASE_PASSWORD=abcdefgh12345678ijklmnop`) was never flagged (BUG-33). The
  surrounding quote characters are now optional.

### Changed

- The three fixed cases in `tests/bug-hunt/hooks-guards-2.test.sh` now run
  unconditionally instead of behind `SPARKLE_BUGHUNT=1`.

## [9.1.0] - 2026-09-26

### Changed

- **The phase gate now shows the evidence it asks you to approve.** `/sparkle:build`
  displays the phase's `trust_ledger` block (verifier result, standards result, mutation
  score and survivors, what was deliberately not tested) alongside the summary, before
  asking for the phase-gate verdict. The README, user guide, technical guide and
  `docs/quality-engineering-strategy.md` now describe the gate as approving a phase on
  its evidence against its acceptance criteria, rather than reading the code.

## [9.0.0] - 2026-09-19

### Added

- **A fifth founding choice in `docs/guiding-principles.md`: the harness's shape follows
  how people work and where work breaks, not the product's data model.** The README now
  opens with why Sparkle exists, the ideas behind it (one row per guiding-principles
  lens), and an Honest Limits section, with the existing mechanism sections under
  "How It Works".

### Changed

- **Breaking: `/sparkle:init` is now `/sparkle:ignite`**, including its subcommands
  (`/sparkle:ignite e2e`, `/sparkle:ignite ux`). `commands/init.md` became
  `commands/ignite.md`, `context/init/` became `context/ignite/` (`init-flow.md` is now
  `ignite-flow.md`), the graph's `ops.init` node is `ops.ignite`, and the invocation keys
  are `ignite`, `ignite_ux`, `ignite_e2e`. There is no `init` alias. The
  `chore/sparkle-init` branch name and the `e2e-init.md` / `sbom-init.md` file names are
  unchanged. Entries below keep the old name as history.

## [8.1.2] - 2026-09-17

### Fixed

- **The `sparkle-metadata` CI sync's agentic conflict resolver was specced against a
  metered `ANTHROPIC_API_KEY`, which Sparkle never uses — it's subscription-only by
  design.** `context/metadata-branch-sync.md`, `context/init/init-flow.md`'s printed
  secret instruction, and `/sparkle:doctor`'s health probe now all reference
  `CLAUDE_CODE_OAUTH_TOKEN` (Pro/Max subscribers generate it locally with
  `claude setup-token`), per
  [`claude-code-action`'s setup docs](https://github.com/anthropics/claude-code-action/blob/main/docs/setup.md).
- **`/sparkle:init e2e`'s interview discarded every answer on cancel or interruption**,
  forcing a full 12-question restart. It now upserts each answer into a gitignored
  `.sparkle/.local/e2e-init-draft.md` scratch file as it goes and offers to resume from
  it on the next run, deleting the draft once the real `e2e-config.md` is written.

### Changed

- **`/sparkle:build`, `/sparkle:plan`, `/sparkle:design`, and `/sparkle:research`'s
  command descriptions now state their level scope and point at their
  nearest-neighbor command**, so the choice is legible from the slash-menu listing
  itself rather than only from `CLAUDE.md` prose — e.g. `/sparkle:build` now says
  "Level 2-4 only; Level 1 uses `/sparkle:task` instead," and `/sparkle:research` /
  `/sparkle:design` each name when to reach for the other. `CLAUDE.md`'s command table
  is updated to match, per its own "change the frontmatter first, then this table"
  convention.

## [8.1.1] - 2026-09-14

### Fixed

- **`hooks/hooks.json`'s `SessionEnd` hook now sets `"timeout": 60`.** Claude Code
  gives `SessionEnd` hooks of any type a 1.5-second budget by default, raisable via a
  per-hook `timeout` field up to a 60-second cap
  ([hooks reference](https://code.claude.com/docs/en/hooks#limitations)).
  `claude_hook_session_end.sh` sequentially spawns two Python interpreters and
  several `git` subprocesses to build the transcript log and telemetry record —
  comfortably over 1.5 seconds once process-spawn overhead is added, which is why
  the hook was being killed with `Hook cancelled` before it could finish, most
  visibly on Windows where each subprocess spawn costs more.

## [8.1.0] - 2026-09-12

`ROADMAP.md` Phase 22 — Outcome-based evidence: Sparkle's two cheapest, highest-leverage
sources of outcome evidence were being generated and discarded. The build's human phase
gate stopped for review but recorded nothing, so `/sparkle:reflect` graded every task's
success by having the agent that did the work judge itself; and the most grounded signal
Sparkle produces — a real browser finding a real DOM/axe-core violation — was explicitly
barred from ever becoming a learned rule. [8.0.1] lifted that exclusion; this release adds
the human-verdict capture and the routing that turns a lifted exclusion into findings that
actually reach `agent-rules/_learned/`, ahead of the rest of Phase 22 (which stays blocked
on a run's worth of history to correlate them against).

### Added

- **`commands/build.md` gains Step 5: capture the phase-gate verdict.** After each phase,
  `/sparkle:build` asks the human `AskUserQuestion` — Approved or Changes requested, plus
  an optional free-text note — then fills that phase's `## Trust Ledger` `phase_gate` field
  (previously written `pending` by the orchestrator, which never talks to a human) and
  closes `build.phase-gate` on the task file's `## Workflow Provenance` ledger, in a small
  follow-up commit on `feature/<slug>`. Mirrors how `commands/plan.md` already owns closing
  `spec.plan-gate` itself. A `changes-requested` verdict is recorded honestly but not
  auto-reworked — re-running `/sparkle:build <slug>` still moves on to the next phase; there
  is no rework-dispatch loop yet, and the command says so plainly rather than implying one.
- **`commands/reflect.md` reads the task's E2E report (`.sparkle/e2e/e2e-<slug>.md`), when
  one exists, alongside the task file and passes it to the reflection agent.**
  `agents/reflection-agent.md`'s Extractable Learnings guidance now states explicitly that a
  well-evidenced, high-confidence E2E finding is eligible learning source material on the
  same footing as anything else in the prompt — real Chromium, real DOM, real axe-core
  violations, not a self-report. No new extraction pipeline: `/sparkle:ship`'s existing
  `evidence_count` consolidation already consumes whatever the reflection lists.
- **`agents/reflection-agent.md` reads the task's recorded `phase_gate` verdicts** (§ Trust
  Ledger) as part of its task-state read, and its `Overall Task Success` conclusion must now
  be consistent with them or say plainly why it differs — the human's own recorded answer,
  not the agent grading itself.

### Changed

- **`agents/build-orchestrator-agent.md` no longer writes a speculative `phase_gate` verdict.**
  It writes `pending` at Step 10, closes `build.build` with `next: build.phase-gate`, and
  leaves `build.phase-gate` itself unopened — the calling command is the only thing in the
  pipeline that can ask a human, so it owns that node. `templates/task-template.md`'s Trust
  Ledger template and comment updated to match.
- **`context/verify/e2e.md`'s "Never touches" line now names the real path a finding
  takes** — through `/sparkle:reflect`'s Extractable Learnings, the same route every other
  learning takes — replacing the placeholder left by [8.0.1]'s exclusion removal.

### Removed

- **`ROADMAP.md` Phase 22's remaining pulled-ahead item** (capture the human phase-gate
  verdict — the learning-exclusion deletion itself was already removed from the roadmap in
  [8.0.1]) — done, substance moved here. The Phase 22, and Phase 55, queue rows and the
  phase's own pulled-ahead callout updated to stop pointing at now-completed work.

## [8.0.1] - 2026-09-12

`ROADMAP.md` Phase 22's pulled-ahead item: deleted the learning exclusion at
`context/verify/e2e.md:76` (*"E2E findings are not pattern-extraction targets"*, the same
line carried over verbatim by Phase 67's `uat` → `e2e` rename). E2E findings — real
Chromium, real DOM, real axe-core violations — were the most grounded signal Sparkle
produces and the only one explicitly barred from the `agent-rules/_learned/` loop. This
lifts the exclusion; no agent yet positively routes E2E findings into learning, so that
remains open under Phase 22.

## [8.0.0] - 2026-09-12

`ROADMAP.md` Phase 67: "UAT" is a misnomer — no user drives the browser (an agent does), the
check does more than acceptance (a build-failing gate that also emits regression tests), and
it bundles accessibility/UX-consistency/responsive checks under a label that names none of
them. The lane is renamed `uat` → `e2e`, and the two duplicate finding-severity scales
(`taxonomy://UAT_SEVERITY` and the standards agent's own BLOCKING/RECOMMENDED/OPTIONAL) merge
into one `taxonomy://FINDING_SEVERITY`.

**Breaking for any initialized project** that has run `/sparkle:init uat` or
`/sparkle:verify uat`:

| Surface | Was | Is now |
|---|---|---|
| Command | `/sparkle:verify uat` · `/sparkle:init uat` | `/sparkle:verify e2e` · `/sparkle:init e2e` |
| Graph nodes | `verify.uat-fork` · `verify.uat-gate` · `ops.uat-init` | `verify.e2e-fork` · `verify.e2e-gate` · `ops.e2e-init` |
| Agents | `uat-walker-agent` · `uat-synthesizer-agent` · `uat-e2e-spec-writer-agent` · `uat-ux-walker-agent` | `e2e-walker-agent` · `e2e-synthesizer-agent` · `e2e-spec-writer-agent` · `ux-walker-agent` (the last drops the testing prefix entirely — it serves `ops.ux-ingest`, not the verify lane) |
| Config | `## UAT` section · `.sparkle/uat-config.md` · `uat_required_for_archive` | `## E2E` · `.sparkle/e2e-config.md` · `e2e_required_for_archive` |
| Runtime dir | `.sparkle/uat/` (reports, specs, `artifacts/`) | `.sparkle/e2e/` |
| Finding severity | `taxonomy://UAT_SEVERITY`: Required / Recommended / Optional | `taxonomy://FINDING_SEVERITY`: Blocker / Major / Minor (also adopted by `build-standards-agent.md` Step 3 and `build-adversarial-verifier-agent.md`, replacing BLOCKING / RECOMMENDED / OPTIONAL) |
| Finding id prefix | `UAT-R-NN` / `UAT-REC-NN` / `UAT-OPT-NN` | `E2E-BLK-NN` / `E2E-MAJ-NN` / `E2E-MIN-NN` |
| Finding class | `source: walker \| axe-core \| ux-pattern` | `class: functional \| accessibility \| ux-consistency \| responsive` (Option B — the umbrella and the bundled checks both get real names; `responsive` is newly split out of walker findings observed only at a non-desktop viewport) |
| Templates | `templates/uat-config-template.md` · `templates/uat-report-template.md` | `templates/e2e-config-template.md` · `templates/e2e-report-template.md` |
| Status | `PASS_WITH_RECOMMENDATIONS` | `PASS_WITH_MAJOR_FINDINGS` |
| Commit prefix | `uat: <slug> …` | `e2e: <slug> …` |

`/sparkle:doctor` gains **C15** to find pre-rename state (`.sparkle/uat-config.md`, a stray
`## UAT` config header, `.sparkle/uat/`) and `--normalize` migrates the files; an in-flight
task whose ledger still records `verify.uat-*` / `ops.uat-init` needs a by-hand rewrite to
`verify.e2e-*` / `ops.e2e-init` (C15 reports it, since a ledger is append-only history, not a
file `--normalize` moves).

### Changed

- **The `uat` lane is `e2e` everywhere** — commands, graph nodes, agents, config, the runtime
  directory, context files (`context/verify/uat.md` → `context/verify/e2e.md`,
  `context/phase-gates/uat-gate.md` → `context/phase-gates/e2e-gate.md`,
  `context/init/uat-init.md` → `context/init/e2e-init.md`), and every cross-reference across
  `commands/`, `agents/`, `context/`, `templates/`, `scripts/`, `hooks/`, `graph/`, and
  `tests/`. `e2e` was already half the vocabulary here (`.sparkle/e2e-journeys/`,
  `templates/e2e-spec-template.md`, the old `uat-e2e-spec-writer-agent`) — the rename
  collapses two coined terms into one rather than introducing a third.

- **Two finding-severity vocabularies for one concept become one.** `taxonomy://UAT_SEVERITY`
  (Required/Recommended/Optional) and `build-standards-agent.md` Step 3's own
  BLOCKING/RECOMMENDED/OPTIONAL merge into `taxonomy://FINDING_SEVERITY`
  (Blocker/Major/Minor) in `context/canonical-taxonomy.md`. "Blocker" keeps the one semantic
  that matters — it fails the gate. `build-adversarial-verifier-agent.md`'s "exactly like a
  standards BLOCKING finding" language follows. `taxonomy://AC_PRIORITY` (MUST/SHOULD/COULD)
  is untouched — that is MoSCoW, a different axis.

- **The walker's `source` field is a `class`, with a real fourth value.** `source: walker /
  axe-core / ux-pattern` becomes `class: functional / accessibility / ux-consistency /
  responsive` — industry-named categories instead of an implementation detail (which agent
  produced the finding). `responsive` is new: a UX deviation observed only at a non-desktop
  viewport now gets its own class instead of folding into `functional` or `ux-consistency`.

### Fixed

- **`/sparkle:doctor` had no path from a pre-rename project to this release.** C15 detects
  `.sparkle/uat-config.md`, a `## UAT` config header, and `.sparkle/uat/` and migrates them
  under `--normalize`; a stale `verify.uat-*` / `ops.uat-init` ledger entry is reported for a
  by-hand rewrite (provenance check P2 fails otherwise).

## [7.5.3] - 2026-09-11

`/sparkle:init` no longer skips its own mandatory git-commit step on the single most common
path through the command — a fresh install or an already-configured `CLAUDE.md`. Found while
replacing the command family's numbered "Step N.M" headings with named sections, which is the
other half of this release: a stale numeric jump target is invisible until someone actually
reads where it points, which is exactly how these went unnoticed.

### Fixed

- **Five stale `Step N` jump targets in `/sparkle:init` that silently skipped later steps.**
  Two of them — after a fresh `CLAUDE.md` install, and when `CLAUDE.md` was already
  Sparkle-configured — jumped straight to the final summary, bypassing the UAT offer, the C4
  offer, the Learner Loop offer, CODEOWNERS, and the **mandatory git commit**, meaning init's
  writes were never committed on that path. Two more (declining the UAT or C4 offer) skipped
  the next optional offer in sequence. All five now point at the section that was actually
  intended, by name.

### Changed

- **The `/sparkle:init` command family (`commands/init.md`, `context/init/*.md`) no longer
  numbers its steps.** Every `Step N`, `Step N.M`, and lettered sub-step (`5b`, `5b.a`) heading
  is now a plain, descriptive name; every cross-reference to one — inside these files and from
  `commands/doctor.md`, `README.md` — now names the section instead of citing a number. Numbers
  carried no information a reader could use without already knowing the file (nobody has
  "Step 4.9" memorized), and renumbering them was the direct cause of the five stale jumps
  above and of a broken `commands/doctor.md` cross-reference caught mid-edit while adding the
  Learner Loop's Step 4.7 in [7.5.2]. `scripts/reference-guard.sh` gains an **R3** check —
  every `` `§ Heading Text` `` (same-file) or `` `path § Heading Text` `` (cross-file) citation
  in a file listed in the new `R3_SCOPE` must resolve to a real heading, the same discipline R1
  and R2 already apply to path references. Scope starts at the init family plus the three files
  citing into it (`commands/doctor.md`, `README.md`) rather than the whole plugin: a much older,
  looser version of this citation style already exists across dozens of files, several pointing
  at a *target project's* runtime memory (`product.md`, `technology.md`) rather than anything in
  Sparkle's own repo — auditing which of those are real Sparkle-repo paths worth checking is a
  separate, larger pass. `README.md`'s contributor guidance for new commands is updated to name
  steps, not number them, so this doesn't reaccumulate at the one place new commands are
  written from — the ~25 other files still carrying numbered steps are unchanged.

## [7.5.2] - 2026-09-11

`/sparkle:init` can now bootstrap the Learner Loop's backbone — the skill map that will let
future commands teach the human running Sparkle, not just the agents. From `ROADMAP.md` Phase
71 Step 0 (`docs/learner-loop-design.md` § 3-5, § 4.0).

### Added

- **Optional Learner Loop setup in `/sparkle:init`.** A new Step 4.7, alongside the existing
  optional UAT and C4 offers (greenfield + brownfield, opt-in, skipped silently if declined):
  generates an SBOM via the target ecosystem's own tool (`npm sbom`/`cyclonedx-npm` for Node,
  `cyclonedx-py` for Python, `cyclonedx-gomod` for Go, `cargo-cyclonedx` for Rust,
  `cyclonedx-maven-plugin` for Maven, `cyclonedx-ruby` for Ruby, `cyclonedx-php-composer` for
  PHP; Gradle needs a one-time manual plugin declaration this step won't make on its own),
  interviews for a short hand-kept `toolchain.yaml`, and derives the first `skill-map.yaml`
  by grouping the SBOM's direct components into skill areas — proposed to the human for
  confirmation, never silently asserted. New `context/init/sbom-init.md` and two new
  templates, `templates/toolchain-template.yaml` and `templates/skill-map-template.yaml`.
  Everything lands under the already-gitignored `.sparkle/.local/learning/` — nothing tracked,
  nothing read by an agent.
- **Memory Refresh gains an SBOM diff.** `context/init/memory-refresh.md`'s existing R1-R3
  refresh pass now regenerates `sbom.cdx.json` and diffs it against `skill-map.yaml`'s
  component list whenever learner files already exist: a new component that heuristically
  matches an existing arm folds in silently; an unmatched new component surfaces as a
  candidate new arm (or promotes a matching `future_arms` entry); a component that's dropped
  out of the dependency graph flags its arm rather than deleting it. Same cadence as the rest
  of Memory Refresh — no new trigger invented.

## [7.5.1] - 2026-09-11

`/sparkle:ship`'s learned-rule consolidation could silently delete a genuinely important lesson
just because nobody happened to trigger the same code path again within 90 days — "never
reinforced" is true of almost every severe, low-frequency lesson, not just the unimportant ones.
Flagged by Marc.

### Fixed

- **`agent-rules/_learned/` consolidation no longer treats low recurrence as low importance.**
  `agents/reflection-agent.md`'s Extractable Learnings format gains an optional `high-stakes`
  marker, set at extraction time (data loss/corruption, a security exposure, a production
  incident, an invariant that must never be violated) while the reflection agent still has the
  why in view. `commands/ship.md`'s consolidation now reads it: a new high-stakes learning starts
  at `priority: high` instead of the universal `low`; § Expire Stale Bullets exempts any
  high-stakes bullet from its 90-days-unreinforced removal entirely; § Prune Long Files protects
  high-stakes bullets from the same evidence-count ranking before filling remaining slots by
  evidence. A high-stakes bullet is now removed only by genuine merge-absorption into a
  surviving rule, or by an explicit human edit — never by elapsed time or a low reinforcement
  count.

## [7.5.0] - 2026-09-10

A fix loop that has no reproduction yet now has a method for building one, instead of only
being told to. `context/iron-law.md` phase 1 points at a new disclosed reference with a
ranked menu of loop shapes, a route for intermittent failures, and one for slowdowns; and
every fix loop now tags its debug lines and redacts secrets from anything it captures.
From `ROADMAP.md` Phase 47.

### Added

- **`context/iron-law/reproduction-catalog.md` — how to build the loop phase 1 asks for.**
  Ten rungs, cheapest and closest to the defect first: failing test at the nearest test
  seam, HTTP script, CLI + snapshot diff, headless-browser script, replayed capture,
  throwaway harness, property/fuzz loop, `git bisect run` harness, differential loop, and a
  human-in-the-loop script as last resort — which a subagent, having no person to prompt,
  writes and then escalates with. Two named routes beside it: an **intermittent failure**
  aims for a higher reproduction rate rather than a clean repro (loop, parallelise, stress,
  narrow the timing window), records the rate as its `Reproduction:`, and reaches the
  existing "reproduces intermittently" escalation only once those still can't settle an
  observation; a **timing regression** is the named exception to "read the logs" — take a
  baseline on a known-good revision, then bisect against a threshold above the noise.
  Ordering and techniques follow mattpocock/skills'
  [`diagnosing-bugs`](https://github.com/mattpocock/skills/blob/main/skills/engineering/diagnosing-bugs/SKILL.md).
  It is a separate file because Sparkle's fix loops mostly start from a failing test that
  already *is* the reproduction; `build-batch-test-agent` and
  `build-adversarial-verifier-agent` load `iron-law.md` on every run, and only the loops
  with no such test pay for the catalog.
- **`context/iron-law.md` phase 1 — debug-line tagging and captured-artifact redaction,
  inline.** Every debug line carries one `[DEBUG-xxxx]` tag per loop, so removing them
  before commit is one grep, and the same bullet settles that a debug line is observation,
  not a fix — the one source edit the investigation makes. Any HAR file, log dump, core
  dump, or request quoted into the record shows `<REDACTED>` in place of secrets, and the
  loop is built against environment variables so the script carries a variable's name,
  not its value. The iteration record points back at the rule. Nothing in the Iron Law
  covered secrets riding along in a captured artifact before.

### Fixed

- **`ROADMAP.md` Phase 26 no longer describes finished work as open.** The Lens 5 prose-read's
  43 findings were all fixed on 2026-08-24 in v4.26.2 (commit `0305b86`, detailed in that
  release's entry below). That commit's own ROADMAP edit contradicted itself, though — it
  carried both per-shard "all fixed. Shipped 2026-08-24" lines and a "none of their findings
  fixed yet" sentence. The 7.4.0 roadmap cleanup kept the "unfixed" framing and dropped the
  "fixed" lines, leaving Phase 26 asserting "this phase is open because those 43 findings are
  unfixed." Phase 26 is now closed with a summary of what the read established; the stale
  "re-read `templates/`" follow-up is dropped, since Phases 52, 61, and 69 have each reworked
  those files since. Phase 44's matching "not fixed" note is corrected, and a `Phase 26`
  where `Phase 27` was meant (the roster audit) in Phase 17 is fixed.

## [7.4.0] - 2026-09-09

`/sparkle:init` stops scaffolding a default `agent-rules/base-standards.md` — a file of
current-model no-ops that every subagent paid context for on every file touch — and a
non-recursive glob that silently dropped a project's learned rules is fixed. Also carries the
previously-unreleased context-file plumbing (a workflow-graph contract fix, a `phase-gates.md`
split) that changes only how much context each command loads, and the model-selection and
Lens 6 additions prompted by checking Brett Queener's ["The Harness, the Horse, or the
Hay"](https://queener.substack.com/p/the-harness-the-horse-or-the-hay) against the roadmap.

### Added

- **`context/model-selection-strategy.md` — two routing rules named once instead of
  re-derived per agent.** *Rule 0: does this step need a model at all?* — a deterministic
  pass/fail is a script that exits 0/1, not a Haiku agent (Sparkle already runs three such
  gates as bash); this is the rule external "match the model to the test type" matrices
  omit when they file *linting* and *regression verification* under Haiku. *Rule: judgment
  upstream → transcription downstream runs at Haiku* — collects the per-agent rationale
  already scattered across `uat-e2e-spec-writer`, `c4-code`, the c4 aggregators/annotator,
  and `build-documentation-agent` into one test for setting a new agent's tier. Prompted
  by checking two external model-selection matrices against Sparkle's actual routing.
- **`docs/guiding-principles.md` Lens 6 — Compounding: Ground, Close, Label.** The sixth
  review lens, asking whether running Sparkle makes the next run better rather than whether
  a surface is built soundly. *Ground* — a gate's verdict rests on an observation, not the
  model's own conclusion. *Close* — a signal the system is made to emit is read back by
  something that can act on it (the observability requirement nothing reads, the UAT
  findings barred from learning, reflection Dimension 2 promoted nowhere). *Label* — a
  learned rule is promoted on evidence it produced a better outcome, not on how often it
  was mentioned. Standing form of the decision rule Phase 22 introduced and Phase 55 asked
  to make roadmap-wide.

### Changed

- **`context/phase-gates.md` split — the two largest sections now load on their own.**
  `entry.phase-gate` has no section-scoped read, so every command that runs the prologue
  loaded the whole ~20 KB file to execute one section. The `/sparkle:verify uat` gate
  (~5 KB, one invocation ever needs it) moved to `context/phase-gates/uat-gate.md`, and
  the shared Reference Integrity Checks (~3.5 KB) moved to
  `context/phase-gates/reference-integrity.md`; the other eight gates stay in
  `phase-gates.md`, now ~12.7 KB. Effect per invocation: `verify uat` reads ~5.4 KB
  instead of ~20.4 KB; `plan`, `c4`, `init`, and non-uat `verify` read ~12.7 KB;
  `design`, `reflect`, `ship`, and the build orchestrator read ~12.7 KB + ~3.5 KB. Call
  sites repointed across `commands/`, `agents/`, `context/`, `templates/CLAUDE-template.md`,
  `CLAUDE.md`, and the graph's three `context:` lists. `scripts/reference-guard.sh` R2 was
  widened to cover backticked `context/…` paths — most were unguarded before, so the real
  verification gate stays `grep -rn phase-gates` (every hit resolves; no hit on a removed
  section path). No `plugin.json` bump: same checks, same order, same outcomes. Asymmetric
  by design — `ROADMAP.md` Phase 11's `observability-requirements.md` and `c4-iac-adapters.md`
  are left for a follow-up.
- **`entry.phase-gate` can now legally skip when a command has no Phase Gate section.**
  The entry lane's one gate declared no `skip_when`, so the eight commands that reach it
  with nothing to check — `go`, `doctor`, `roadmap`, `research`, `brainstorm`,
  `rules-index`, `task`, and the `build` dispatcher — had no lawful way to record that
  skip: per the entry lane's own rule an unrecorded skip is an omission, not an
  optimisation, so a compliant reader loaded all ~5.2k tokens of `context/phase-gates.md`
  only to find there was nothing to execute. `graph/workflow-graph.yaml` now declares
  `skip_when: command_has_no_phase_gate` on the node, `context/entry-lane.md`'s skip table
  carries the row, and `scripts/lib/graph-validate.awk` accepts `skip_when` on this one
  gate (the provenance validator already skip-checked it regardless of kind). Closes a
  real contract hole and drops ~5.2k from every gate-less invocation.
- **`ROADMAP.md` Phase 22 — two items pulled ahead of the first at-scale project.**
  *Capture the human verdict at the phase gate* and *delete the `context/verify/uat.md`
  learning exclusion* jump their parent phase's queue position: Phase 22 as a whole is
  blocked on a run's worth of history, but these two items are what *starts* generating
  that history, so running the flagship project without them discards the first real
  outcome labels Sparkle could record. Recorded in § The queue, § What needs no integration
  at all, and the Phase 22 body.
- **`ROADMAP.md` Phase 55 — "Standing rule" item closed** by Lens 6 landing; the item is
  removed from the checklist per the ROADMAP/CHANGELOG separation.
- **`ROADMAP.md` Phase 69 — `/sparkle:init` produces disposable documentation.** From a
  review of a `/sparkle:init` run against Sparkle itself: init re-writes a brownfield
  project's existing docs into `.sparkle/` (Lens 1), fills unknowns with `[To be
  determined]` (Lens 4), and scaffolds current-model no-ops (Lens 5). The phase reframes
  the root memory as a reader-driven **project profile** — the ~6 facts dispatch code
  actually reads, each a value or a pointer to the project's own canonical doc — adds
  documentation discovery and an initialization report with a confirmation gate, and routes
  unfilled gaps to `.sparkle/roadmap/` at `status: proposed` (reusing Phase 10) instead of
  silent fill. The base-standards removal and `entry.rules-check` glob fix in this release
  are its first two items shipped ahead.

### Fixed

- **`README.md` caught up with the 7.0.0 and 7.1.0 renames.** `/sparkle:ship` was still
  described as "archive task + create PR" that "merges feature branch to main" — it writes
  a close-out doc to `.sparkle/completed/`, consolidates learned rules, and opens or
  extends the feature PR (it never merges locally into a protected branch). The
  "What Gets Created" tree still listed `.sparkle/archive/`; it now lists `completed/` and
  `research/`. The agent-rules section still promised the index "documents all conflict
  resolutions" — 7.1.0 cut that table for a **Pattern Overlaps** list the reading agent
  resolves. The reflection output path was shown as `reflection-[task_id].md` rather than
  `<slug>-reflection.md`.
- **`docs/technical-guide.md` branch-routing diagram** listed `archive/` in the Core State
  bucket; renamed to `completed/`.
- **`context/model-selection-strategy.md` — `c4-entity-aggregator` tier contradiction
  resolved.** The table argued Sonnet on a "requires judgment" rationale (domain-boundary
  grouping, aggregate-root identification) while frontmatter and dispatch site both ran
  `haiku`. A read of `agents/c4-entity-aggregator-agent.md` settled it: the agent is
  mechanical (parse → string-match overrides → canonicalize against a supplied inventory →
  table lookup → template render; every Critical Rule is "no synthesis"). Rationale
  rewritten to match the spec; the `> Unresolved` block is now a resolution note. No tier
  change. Also closed in `ROADMAP.md` Phase 3's retrospective.
- **`context/model-selection-strategy.md` — Adversarial Verifier rationale hardened against
  a "drop it to Haiku" reading.** The mutation loop's high iteration count is the tool
  working, not the model; the Opus cost is the reasoning about coverage gaps and the
  discriminate-a-variant proof. Notes explicitly that an external matrix filing "mutation
  testing → Haiku" is sizing the tool.
- **`entry.rules-check` no longer skips a project whose only rules are learned ones.**
  `context/agent-rules-loading.md` globbed `.sparkle/agent-rules/*.md` non-recursively for
  both the "any rules configured?" check and the index-staleness check, so a project with
  `_learned/` rules (written by `/sparkle:ship`'s `learn.rules-extract`) but no
  hand-authored top-level rule file matched nothing, skipped the node, and never loaded or
  re-indexed its learned rules. Both globs are now `**/*.md`. `agent-rules/base-standards.md`
  masked this on every init until it was removed (below). The rest of the learning loop was
  already wired — `scripts/rules-index.sh` recurses into `_learned/` and every subagent
  loads the index.

### Removed

- **`templates/base-standards-template.md` and the `/sparkle:init` scaffold step that
  copied it.** Every initialized project received `.sparkle/agent-rules/base-standards.md`
  at `priority: high` / `globs: ["**/*"]` — injected into every subagent on every file
  touch — carrying guidance a current model already follows unprompted ("meaningful
  variable names", "handle every exception", "parameterized queries" in a Markdown/Bash
  repo): context cost on every dispatch for no behavior change, and Lens 5's own no-op test
  applied to Sparkle's output. `.sparkle/agent-rules/` now scaffolds empty (with a
  `.gitkeep`); `docs/agent-rules-examples.md` remains the copy-and-adapt path for a real
  project convention. Existing projects keep any `base-standards.md` they already have —
  init never overwrote it. The `## Comments` policy in that template, if worth keeping, is
  plugin-wide agent-facing prose craft (`ROADMAP.md` Phase 26 / Phase 44), not a
  per-project file. Closes the `ROADMAP.md` § Blocked item that was waiting on a voice
  sample to rewrite it (now in § Dropped). Listings in `README.md`, `CLAUDE.md`, and the
  `docs/agent-rules-examples.md` intro/tree updated to match.
- **The TypeScript and Python example rule files in `docs/agent-rules-examples.md`.** Both
  were restatements of a language's own style guide ("follow PEP 8", "never use `any`",
  import ordering) — the exact no-op a current model already applies from a project's
  `tsconfig` / `pyproject.toml` / existing code. The doc keeps the testing, API-design, and
  module (auth) examples — each fixes a *house* decision the model cannot infer — and its
  intro is reframed around that test. `README.md` and `commands/rules-index.md` coverage
  lists updated.

## [7.3.0] - 2026-09-07

Everything Sparkle does is upstream of a human deciding to merge, and that decision had no
support. Now every PR `/sparkle:ship` opens carries a **trust package** — a one-screen
evidence section the human reads instead of re-deriving the work. It is generated, not
written: `/sparkle:ship` transcribes it from the `## Trust Ledger` blocks `/sparkle:build`
writes (7.2.0), the provenance ledger, the UAT report, and the reflection, and it cites the
source of every line. `ROADMAP.md` Phase 62; the artifact `docs/guiding-principles.md`
Lens 4 has stated since it was written.

### Added

- **`context/ship/trust-package.md`** — the assembly contract: which artifacts it reads,
  the one-line-per-evidence-class shape (Tests · Mutation · Adversarial tests · Standards ·
  UAT · Human gates), and the mandatory `### Not covered` list — mutation survivors,
  deliberately-untested paths, deferred reflection debt, still-open UAT findings, and any
  optional gate the itinerary lists that no phase entered. The rule is *transcribe and cite,
  compute nothing*: a confident claim with nothing behind it costs more trust than an honest
  gap (Lens 4 § Prove).
- **`scripts/pr-body-guard.sh` B4**, behind `--require-trust-package` — the `## Trust
  package` section and its `### Not covered` subsection must both be present and non-empty
  (a package that lists only green is an advert). The flag is **mode selection, not an
  override**: it adds a check, never removes one; `/sparkle:ship` always passes it, a
  hand-written PR does not, which keeps the rest of the guard § 1-universal for non-Sparkle
  repos. Seven new cases in `tests/scripts/pr-body-guard.test.sh`, including that the shipped
  archive-template body clears B4.

### Changed

- **`context/ship/merge-and-pr.md`** — the 5A.3 body template gains the `## Trust package` /
  `### Not covered` sections after `Verification`, and 5A.3b calls
  `pr-body-guard.sh --require-trust-package`.
- **`commands/ship.md`** and **`context/pr-conventions.md` § 2.7** — document the trust
  package as a generated, mandatory § 2 beat (the same staging `Where it deviated` had before
  the provenance ledger existed, except the Trust Ledger is written from day one so B4 is not
  staged).

## [7.2.0] - 2026-09-07

The code reviewer's second job — "is this code any good?" — was always the weakest thing
Sparkle did: an agent with no track record giving an opinion. It is replaced by a step that
returns evidence. `/sparkle:build` now runs a **standards check** (the conformance half of
the old reviewer) and then an independent **adversarial verifier** that mutation-tests the
phase diff and writes edge-case tests it must prove catch a real fault — a survived mutant
is a fact a human can see, not a verdict to argue with. Every phase's evidence is written
to a new Trust Ledger in the task file, which `/sparkle:ship` (Phase 62, next release) will
render into the PR body. `ROADMAP.md` Phase 61; Phase 25's mutation check lands here.

### Added

- **`agents/build-adversarial-verifier-agent.md`** — a fresh, hostile reviewer
  (`opus` / `high`, shape `mutate`) dispatched at build Step 8b after the standards gate is
  clean. It resolves a per-language mutation tool the way Step 7 resolves build/lint
  (`mutmut`, Stryker, PIT, `cargo-mutants`, `go-mutesting`), mutates **only the phase diff's
  production lines**, and writes adversarial tests for the gaps the TDD budget skipped. Its
  output is evidence — `mutation: 12/13 killed`, `survivors: [auth.ts:44 — …]`, kept tests,
  real defects — never an opinion. Reuses `research-adversarial-agent`'s idiom rather than
  inventing a second one.
- **The bound on adversarial tests, and `scripts/adversarial-guard.sh` (AV1–AV6) to enforce
  it.** A test the verifier writes earns its place only by passing against clean code and
  failing against a mutant or a hand-broken variant; otherwise it is discarded, not
  committed. The verifier records the clean-pass / variant-fail proof per kept test, and the
  orchestrator runs the guard over that log — a kept test with no proof fails the step. No
  override flag, run by the orchestrator not the agent, same doctrine as `commit-guard.sh`.
  `tests/scripts/adversarial-guard.test.sh` behind it.
- **The Trust Ledger** — a new `## Trust Ledger` section in the task file
  (`taxonomy://TASK_SECTIONS`), append-only, one block per build phase, written by the
  orchestrator at Step 10: the verifier verdict, the standards result, the adversarial
  mutation score / survivors / kept tests, the phase's `Deliberately NOT Tested` list, and
  the human phase-gate verdict. Every field traces to a process that ran — grounded
  evidence, not a self-report (`docs/guiding-principles.md` Lens 6). `/sparkle:ship` reads
  it back to assemble the trust package (Phase 62).
- **Two workflow-graph nodes** — `build.adversarial-run` (`work`) and
  `build.adversarial-gate` (`gate`) after `build.review-gate`, sharing `build.review-fix-each`
  as the fix loop. A real defect an adversarial test exposes routes back into the fix loop
  exactly like a standards finding; a survived mutant does not block. `docs/workflow-graph-design.md`
  §9d carries the dated amendment. The fine-grained `build` chain is now 13 nodes.

### Changed

- **`agents/build-code-reviewer-agent.md` → `agents/build-standards-agent.md`** (renamed,
  `sonnet` / `low`). It keeps everything list-driven — `agent-rules/`, guiding principles and
  architecture, the security checklist and dependency audit, 12-factor / observability, the
  REST/GraphQL doc checklists, the glossary lint (Step 0.5), change-scope discipline — and
  drops the open-ended design-taste pass (God object, feature envy, "should be refactored"):
  that needs a track record to be worth acting on and is the human's call at the phase gate.
- **Build Step 8 is now 8a (standards) + 8b (adversarial).**
  `context/build-steps/step8-code-review.md` → `step8a-standards-check.md`;
  `step8b-adversarial-verification.md` added. `agents/build-orchestrator-agent.md`, the
  completion checklists, `step10-memory.md`, `step11-git-completion.md`, `parallel-execution.md`,
  `error-handling.md`, `model-selection-strategy.md`, `capability-shapes.md`,
  `docs/technical-guide.md` §3/§3a, `docs/quality-engineering-strategy.md`, `CLAUDE.md`,
  `README.md`, and ~15 prose references updated to match.
- **Phase 25's mutation check moved from `build-tdd-agent` to `build-adversarial-verifier-agent`**
  — an independent grader, not the agent that wrote the code grading its own tests. It runs
  once per phase on the final diff rather than after every fix iteration; the Phase 2
  characterization fold (revert a fix, its test must fail) still holds at phase granularity.
- **The survived-mutant contract Phase 25 deferred is resolved: log, don't block.** A survivor
  is recorded to the Trust Ledger and surfaced at the phase gate, not a hard failure —
  equivalent mutants make a zero-survivor gate unshippable, and the first false block is the
  day the mechanism is switched off (`commands/ship.md` § Futures Ledger's reasoning). Only a
  real defect an adversarial test exposes blocks.

## [7.1.0] - 2026-09-03

Batch 2 of the developer-experience alignment programme (`ROADMAP.md` Phases 58 and 64).
Two independent tracks, one doctrine applied twice: **generate it rather than writing it,
and cut the step only a model can do rather than porting it.**

Nothing a consumer configures or invokes changes. `.sparkle/agent-rules-index.md` is
generated differently — it loses its Conflict Resolutions table and gains Pattern
Overlaps — but it is a generated file that rebuilds itself on the next `entry.rules-check`,
and the only reader inside the plugin moved with it.

### Added

- **A capability map, keyed on what agents do rather than who calls them.**
  `bash scripts/agent-registry-guard.sh --map` groups all 37 agents by capability shape and
  demotes the owning command to a column. The problem it solves: the roster is named after
  callers — an agent is `uat-`something because `/sparkle:verify` needed it first, not
  because walking a live app is a UAT-specific act — so two agents doing identical work
  under two prefixes look like two unrelated files. Sorting by owning command would only
  redraw a tree `ls` already shows (`research` owns 11, `c4` owns 9,
  `go`/`doctor`/`roadmap`/`rules-index` own none).

  It is **generated, never hand-written**, reusing the guard's existing A1/A2 resolution so
  it cannot drift from the roster that actually dispatches — the defect `CLAUDE.md` already
  records against its own Commands table, which had silently lost two rows. Three
  fail-closed checks keep the two in step: an agent with no shape row (`M1`), a row naming
  a dead agent (`M2`), a shape outside the closed set (`M3`). The default path is untouched
  — same output, same exit codes, and A1/A2 still run first so a broken registry prints no
  map.

- **`context/capability-shapes.md`** — the seven-shape closed vocabulary (`walk`, `extract`,
  `aggregate`, `author`, `verify`, `mutate`, `orchestrate`) and every agent's assignment.
  This is the single judgment in the map; everything else is derived. The review proposed
  five shapes to be confirmed against the real roster; confirming them added `mutate` and
  `orchestrate`, because nine agents write to the repository or dispatch other agents and
  filing those under `author` would have erased the one distinction with a security
  consequence — which agents can touch source code. Five agents half-fit their shape and
  are recorded as findings rather than rounded off.

- **A tool-grant fingerprint, and what it found.** The map's one derived column normalizes
  each agent's `tools:` list to a set. Two agents in one shape sharing one fingerprint have
  indistinguishable capability *and* permissions. That turned the review's two hand-checked
  pairs into nine computed clusters, including one nobody had spotted:
  `c4-annotator-agent` and `c4-backlink-agent` are the same shape, grant, model, command and
  pass. Also surfaced: five research lanes are one agent with five prompts, and
  `build-code-reviewer-agent` / `build-verifier-agent` sit on one grant at two tiers.

  Published in [`docs/technical-guide.md`](docs/technical-guide.md) § 3a, next to the
  tiered-orchestration section that already explains why delegation is shaped as it is,
  along with the map's answers to the three questions that were blocked on it (the `uat-`
  prefix names a shape rather than a caller; `/sparkle:design`'s agents are coherent by
  shape but the invocation data that would settle the command's existence does not exist;
  the command surface is cohesive but for one capability reached through two front doors).
  **No consolidation action was taken** — naming what to merge before the map exists is the
  mistake the map was built to fix.

- **`scripts/rules-index.sh`** — builds `.sparkle/agent-rules-index.md`, with
  `tests/scripts/rules-index.test.sh` behind it.

### Changed

- **`/sparkle:rules-index` is a wrapper around a script.** It walked seven prose steps to
  build the index — scan, parse frontmatter, count lines, classify `auto_generated`,
  generate, report — and every one of them was mechanical, executed by a model on every
  invocation. The build now runs as a script, mirroring how Step 3 already delegated safety
  validation to `scripts/rules-safety-guard.sh`. `entry.rules-check` fires on every command
  invocation, so this is where the saving lands; **it has not been measured in a real
  session and is not claimed as a number here.**

- **`context/agent-rules-loading.md` now says the conflict judgment is the reading agent's.**
  It previously told an agent to look up a verdict in the index; it now points at Pattern
  Overlaps for the ordering and states plainly that whether two overlapping rules actually
  disagree is a reading of their content, made against the task at hand.

### Removed

- **Semantic conflict detection in `/sparkle:rules-index`, cut rather than ported.** The old
  Step 4 asked a model to "compare content for similar topics" across rule pairs and publish
  a Conflict Resolutions table. That is the determinism ladder's own test failing in the
  other direction: the ladder promotes a check to a script when two competent reviewers
  would *always* agree, and here they would not — so the table read as authoritative while
  being a guess, and an equal-priority pair got the word `UNRESOLVED` from a model that had
  no way to know.

  It is replaced by a **Pattern Overlaps** section that judges nothing: these rules match
  the same token, here they are, highest priority first, then filename. The consuming agent
  already holds the resolution rule — higher priority wins, then the more specific pattern,
  then the more restrictive instruction — so what it needed from the index was the ordered
  list, which is a fact the script can compute, rather than a verdict it cannot.

## [7.0.0] - 2026-09-03

Four renames and one purge, in one release because they share an edit surface and doing
them separately pays the reference-sweep cost four times. `ROADMAP.md` Phases 57 and 59,
plus batch 1 of the developer-experience alignment programme (Phases 58-65).

**Breaking for any initialized project.** Two of the renames move things a project owns:

| Was | Is now | What has to move |
|---|---|---|
| `.sparkle/archive/` | `.sparkle/completed/` | the directory, and every `<slug>-archive.md` inside it becomes `<slug>-closeout.md` |
| `**Feature Type**:` | `**Work Item Type**:` | the field header in every task file that declares a type |
| `NFR/Infrastructure` | `NFR Infrastructure` | that field's value, wherever it is set |
| `<slug>-spike.md` | `<slug>-options-analysis.md` | written research artifacts in `.sparkle/research/` |
| `<slug>-staging-*-spike-card.md` | `<slug>-staging-*-evidence-brief.md` | staging evidence briefs in the same directory |
| `## Spike State` | `## Research State` | the section header in any task file mid-research-run |

No migration ships with this release — move the files and re-run `/sparkle:doctor`, which
validates structure against `context/memory-manifest.md`. A missed `Work Item Type` site
fails `scripts/taxonomy-lint.sh` T-002 rather than degrading quietly; a missed directory
shows up as manifest drift.

Two plugin-internal renames need nothing from a consumer: `context/archive/` →
`context/ship/`, and the research templates and contract file that moved with their
artifacts.

### Changed

- **`context/archive/` → `context/ship/`.** Those three files load on every `/sparkle:ship`
  run, and `CLAUDE.md`'s structure tree had to annotate them "LIVE, loaded by ship.md" to
  stop readers assuming they were dead. The name had already misled a Tier 0 gate, not just
  readers: `scripts/reference-guard.sh` excluded `context/archive/*` from its scan, filed
  under "docs/ and the archive" — so the live prompt surface most likely to point at a
  deleted file was the one surface the guard refused to check. That exclusion is gone.

- **`.sparkle/archive/` → `.sparkle/completed/`, and `/sparkle:ship`'s step is now "close
  out".** Archive means put away and probably never look at again; this directory holds
  finished work specifically so it can be learned from — `/sparkle:brainstorm` mines it for
  prior art, the rules consolidation reads its dates, the futures ledger indexes off it.
  The artifact vocabulary follows: Task/Phase Archive modes are Task/Phase Close-Out, and
  an "archive doc" is a close-out doc. The `land.archive` graph node id and the
  `archive_strategy` config key deliberately do not move — they name a workflow position
  and a PR-landing strategy, each with its own migration cost.

- **`taxonomy://FEATURE_TYPE` → `taxonomy://WORK_ITEM_TYPE`.** The field types a unit of
  work, and only one of the things it types is a feature — `/sparkle:task` exists for bug
  fixes, and NFR work has never been a feature in any sense. The slash is gone from
  `NFR/Infrastructure`, which read as a choice between two things rather than one category.
  Field rename only; Phase 60 expands the set from two values to five.

- **The research lane's artifacts have industry names.** Not a rename of the lane — the
  problem was that its artifacts carried invented nouns that told a reader nothing about
  what was inside them. A *spike card* is an **evidence brief** (one source's graded
  findings); a *spike artifact* is an **options analysis** (verdicts, a decision register,
  unknowns and experiments — it exists to drive a decision). `taxonomy://SPIKE_VERDICT`
  loses its prefix and becomes `taxonomy://VERDICT`, since ADOPT / BORROW / TRAP / DEFER
  are verdicts wherever they appear, and `Spike State` becomes `Research State` — a coined
  name for the plain resumable-phase marker it always was. `discovery` was considered for
  the lane and rejected: it already means the git in-flight index here, so it would trade
  an inaccuracy for a collision. This frees `spike` for its actual meaning, a time-boxed
  build to prove feasibility, which the MVE table already uses it for.

- **The agents table in `README.md` now reads as a contract — *what goes in → what comes
  back*.** Its single `Focus` column had drifted into naming internal mechanics rather than
  purpose: the UAT Synthesizer's entry was "Evidence gate, dedupe, severity rubric, report
  generation," which tells a reader nothing about what the agent is *for*. Every row is now
  two columns, input and output.

- **The multi-phase example is a vertical slice instead of a horizontal one.** It previously
  showed schema → service → endpoints → frontend, which contradicted the sentence directly
  beneath it promising each phase is "a working, tested increment" — under that split nothing
  is usable, testable against a real journey, or showable until phase 4. It now shows a steel
  thread: phase 1 logs one user in end-to-end against a hardcoded credential, and later phases
  replace each stub. Enforcing this in `/sparkle:plan`, rather than only illustrating it, is
  `ROADMAP.md` Phase 55.

- **The four "Architecture Decisions" Q&As moved to `docs/guiding-principles.md` §
  Founding choices**, and were rewritten from bullet lists into reasoning that names the
  trade each choice accepted — markdown commands nothing type-checks, delegation that only
  pays when the work exceeds its own setup cost, TDD that cannot prove tests are *good*.
  They are rationale, not description; a reader asking what Sparkle does should not have to
  read past them to find out.

- **`README.md`'s table of contents is at the top**, above "Why Sparkle?", rather than 260
  lines in after Quick Start.

### Fixed

- **`/sparkle:ship` no longer points at a ledger deleted in 5.0.0.**
  `context/ship/merge-and-pr.md` offered "the auto-build deviation ledger" as a source for
  a PR body's *Where it deviated* section, so every ship run sent the model looking for
  something that has not existed since `/sparkle:auto-build` was removed. The remaining
  stale references to that command were sorted by one test — delete what reads as if the
  command still exists, keep what reads as an epitaph — rather than blanket-purged: the
  passages in `docs/user-guide.md` and `docs/technical-guide.md` exist specifically so the
  idea is not re-proposed in a year, and `docs/lane-mirrored-command-structure-design.md`
  is the design record that specified the deletion. `ROADMAP.md`'s four `## Blocked` items
  all proposed work *on* the deleted command and moved to § Dropped, struck through and
  intact, since they are the starting spec for any rebuilt unattended mode.

- **`hooks/protected-branch-guard.sh` pointed a blocked `gh pr merge` at
  `commands/archive.md`** in the message a user actually reads. That file was renamed to
  `ship.md` in 5.1.0.

### Removed

- **A cost claim that pointed at a deleted document.** The orchestrator-cost paragraph
  measured its ~55% saving "on top of the 2.0 wall-clock gains" — a reference to
  `docs/performance-optimization-2.0.md`, which no longer exists; only the cost half was
  extracted, as `docs/orchestrator-cost-findings.md`. Nobody could resolve the claim. The
  measured figure stays and now links the document that actually carries it.

- **An internal lesson from the README's commit-guard paragraph** ("an LLM — even a dedicated
  one — will rubber-stamp a boolean gate or exploit any bypass, so integrity gates must be
  code, not judgments"). The claim is load-bearing and keeps its home in
  `docs/guiding-principles.md` Lens 2 §4, *"Checks a script can answer run as a script"* — a
  README carries what the thing does; the docs carry why.

## [6.0.9] - 2026-09-02

Bookkeeping, in two parts: the plugin stops citing version numbers that were
never released, and `ROADMAP.md` stops carrying completed work.

### Changed

- **The `v1.8` / `v1.9` labels are gone — they named releases that never
  existed.** Sparkle's releases run 1.0.0 → 2.0.0 → … → 6.0.9; there was never a
  1.8, a 1.8.2, or a 1.9. Thirty-two references across ten files were written
  against that scheme, so a reader on 6.0.x was told the shipped scope of
  `/sparkle:init ux` belonged to a version behind them, and its unbuilt half to a
  version ahead. Neither exists.

  Two of them looked like checkable provenance and were not:
  `canonical-taxonomy.md` claimed the task-type vocabulary was "introduced in
  plugin v1.8.2", and `phase-gates.md` claimed its taxonomy gate was "added in
  v1.8.2". That file was added in this repo's **first** commit. Both now point at
  `ROADMAP.md` Phase 8, which is verifiable.

  The rest said one of two things, and now say them without a number: what ships
  for `/sparkle:init ux` is deliberately a stub, and the full multi-source ingest
  (Figma + Storybook + design-doc + interview loop) is designed but unbuilt.
  `docs/ux-ingest-roadmap.md` now states plainly that none of it is scheduled —
  it has no entry in `ROADMAP.md`'s queue — so a reader stops waiting for a
  release that was never going to carry it.

- **A phase-gate heading now matches the two files that cite it.**
  `phase-gates.md`'s section was titled "Phase Gate: /sparkle:init ux (v1.8
  stub)" while `commands/init.md` and `context/init/ux-ingest.md` both told the
  model to execute "Phase Gate: /sparkle:init ux". Dropping the suffix closed the
  mismatch as a side effect.

- **`ROADMAP.md` holds no completed items.** It is forward-looking by convention
  and had accumulated 50 `[x]` entries. Work whose substance is a shipped
  artifact is now only in this file, where it belongs; the roadmap is 37,630
  bytes smaller.

  What was kept, as prose rather than checkboxes, is the part that exists nowhere
  else — chiefly the audits that closed an item by finding **nothing to do**.
  Phase 23's verification-scaffolding and delegation-cap items, and two of the
  same shape in Phase 11, were each closed by an audit rather than an edit;
  deleting them would invite someone to re-run an audit that found nothing. Also
  kept: Phase 12's ruling that the deny list and the deep-merge mechanics stay
  (it was the allow list's content that was wrong, not the merge machinery), and
  Phase 11's warning that three of its own line references had rotted before the
  work ran.

- **Phase 11 stops looking finished when it is not.** It had no open checkboxes but
  described unfinished work in prose. That work is now real open items: a physical split
  of the context files that got section-scoped *reads* but never a split, the single-rule
  judgment test, an `entry-lane.md` section-scoping audit, and a `skip_when` node audit.
  *(Phase 26 was re-opened here the same way — that was an error: its 43 Lens 5 findings
  had already shipped in v4.26.2. Corrected in [Unreleased].)*

### Fixed

- **Three wrong cross-references in `ROADMAP.md`.** Two entries cited "Phase 26
  (subagent roster audit)"; the roster audit is Phase 27. A Phase 14 item still
  said no live benchmark run had produced a number, after one had. And Phase 54's
  introduction described its repros as gated behind `SPARKLE_BUGHUNT` and PR1 as
  "jumping the queue" — both true when written, neither true since all 30 defects
  shipped.

---

## [6.0.8] - 2026-09-02

The last of Phase 54's fix PRs, and the theme is gates that fired on input they
should have accepted. Four of them block with no override, so each one was a
wall a legitimate operation could not get past. The fifth is worse than a wall:
the workflow GPS read a ledger belonging to a different section of the document
and routed a task that had never started to `/sparkle:ship`.

### Fixed

- **The workflow GPS no longer reads another section's ledger.** The extractor
  armed itself at `## Workflow Provenance` and never disarmed at the next
  heading, so a task whose provenance section carried no fenced block captured
  the next fenced block anywhere later in the file. A task file whose Notes
  section shows an example ledger was reported at `land.pr` — "resume here, run
  `/sparkle:ship`" — having never started, and the fail-closed transition gate
  passed judgment on node ids the task does not own. An empty section now means
  an empty ledger, which is what it always meant.

  The function existed **twice**, byte for byte, in `workflow-position.sh` and
  `provenance-validator.sh` — which is how one missing line survived in both: a
  reader of either file has no reason to think there is a second. It now lives
  once, at `scripts/lib/provenance-extract.awk`. The two scripts are explicitly
  required not to disagree about what a ledger says; now they cannot.

- **A trailing space in a PR-body heading no longer fails the body.**
  `## Intent ` is legal markdown, renders identically, and is invisible in every
  editor, but both the presence test and the section reader compared the whole
  line for equality, so it read as a *missing* section. Heading lines are
  right-trimmed now, the same way the file already stripped carriage returns for
  the same class of reason.

- **A force-push to `sparkle-metadata-backup` is no longer blocked as one to
  `sparkle-metadata`.** The rolling-branch check was an unanchored substring
  match against the whole command, so any branch whose name merely *contained* a
  rolling branch's name was treated as that branch. It matches a whole token now
  — bounded by whitespace, a colon in a refspec, or a slash in a fully-qualified
  ref — and the branch name is regex-escaped so a config value carrying a
  metacharacter cannot widen the match.

- **A bulleted Priority field satisfies the taxonomy gate.** T-003 and T-004
  anchored their patterns at column 0, so the ordinary markdown bullet form
  inside an AC block was not seen at all — and T-003 is ERROR severity, gating
  both `/sparkle:plan` and `/sparkle:build`. T-005 in the same file already
  tolerated the bullet; the original fix landed on one rule and not its
  siblings, which is the usual tell. All three now share the same prefix.

- **Two branches no longer collide on one worktree path.** The path is the
  branch name with slashes flattened to dashes, which is not injective:
  `feature/add-auth` and `feature-add-auth` both produce `feature-add-auth`. The
  second worktree failed with git's opaque "already exists", naming neither
  branch. A collision is now detected and disambiguated with a short branch
  digest. Existing worktrees keep their paths: the flattened name still belongs
  to whichever branch claimed it first. **Departure from the plan:** the hunt
  also proposed making a repeat request for the *same* branch succeed
  idempotently. It does not, because an existing test pins the opposite — asking
  twice still exits 1 with git's own error, since git refuses to check one
  branch out in two worktrees. Dropping that half also keeps the script from
  comparing its own idea of a path against git's, which on Windows disagree
  (`/c/...` versus `C:/...`) and would have made the outcome depend on path
  spelling rather than on fact.

- **The agent registry checks all three dispatch spellings.** It grepped for the
  double-quoted form only, so a typo'd agent name written single-quoted or bare
  was never scanned — precisely the silent dispatch-to-nothing the guard exists
  to catch. **Departure from the plan the bug hunt wrote:** the proposed pattern
  needs a *closing* anchor on each alternative. Without one it matches a prefix,
  and the documentation placeholder for a design-phase agent was reported as a
  dispatch of a non-existent agent called `design-`. It stays a hard failure,
  and no existing site changes verdict — all 18 dispatches in the repo are
  double-quoted.

- **Globbed references resolve under an install path containing a space.** The
  glob branch word-split the joined root-and-pattern string to expand the
  pattern, which also split on the spaces in the repo root, so every globbed
  reference was reported dangling. The pattern is expanded relative to the root
  inside a subshell now, into an array rather than through a command
  substitution — the latter re-splits the *result* and would have reproduced the
  same bug one layer down on a matched filename containing a space.

- **The "huge file" threshold cannot invert.** Encoding "roughly twice the
  limit" as `LIMIT * 2 - 100` is affine and only holds near the default limit of
  500; at the documented `--source-line-limit 50` the threshold was 0, so every
  source file counted as huge — including files not even over the *large* limit,
  a contradiction in terms that dropped the health score purely from the flag.
  It is proportional now, at 1.8x — which reproduces the default's 900 lines
  exactly, so the softening the `-100` was doing is preserved rather than
  deleted, and rounds up so it can never fall to the `large` boundary itself.
  **Departure from the plan:** the hunt proposed plain `LIMIT * 2`. That reads
  as the obvious fix and is wrong twice — it drops a 950-line file at the
  default limit out of `huge`, breaking a test that predates the hunt, and with
  a strict `>` it also makes a file at exactly twice the limit not-huge, which
  silently breaks the fixture the next fix depends on. The `-100` was not a
  mistake; its being *affine* was.

- **The futures ledger's T2 threshold fires off the default limit.** The
  structure scanner already decides "is a file at twice *this project's* limit?"
  and publishes the answer; the ledger parsed that key and then never read it,
  re-deriving T2 from a hardcoded 900 lines. For any project whose line limit is
  not 500, the threshold the phase is built around could not fire at all. It
  reads the scanner's answer now, and keeps the 900-line rule as the fallback
  for historical rows that carry no scan.

- **I8 names the iteration it means.** The sort key was built with a
  zero-padded `printf`, and bash reads a zero-padded argument as octal: `08` and
  `09` were rejected as invalid octal, leaked a shell error mid-verdict,
  collapsed to 0, and sorted before every earlier iteration — so the operator
  was told to escalate at the wrong one.

- **A markdown link is not an unfilled placeholder.** The regex meant to exclude
  links had the very opening parenthesis it excludes as its first alternative,
  so the group matched anything and an ordinary link in prose was reported as
  template text.

- **The ordinary word "todo" in prose is not a placeholder either.** Bash's
  `nocasematch`, set once at the top of the PR-body guard for the checks that
  want it, leaked into the placeholder scan.

- **The installer's `--help` prints the help, not the installer.** The
  context-status-line installer's range terminator was a comment marker plus
  eleven equals signs; the file's separator is sixty, so `sed` ran to end of file
  and printed 113 of its 114 lines, ANSI escapes included. While there: an
  unrecognised argument used to fall through and **install**, so a typo'd
  `--uninstal` reinstalled and overwrote the settings backup with the
  already-modified settings — the only copy of the original. It exits 2 now.

- **The poller releases its lock under a temp directory containing a space.**
  The trap body was double-quoted, baking the path in unquoted at definition
  time, so the path split into separate arguments and the lock outlived the
  process.

### Changed

- **The bug-hunt repro tree is green un-gated.** All 30 defects from the hunt
  have now shipped, so every repro runs as an ordinary regression test in the
  normal suite; the `SPARKLE_BUGHUNT` variable gates nothing and the `bug_gate`
  helper is deleted. By its own README's rule the directory is a staging area
  and is now ready to dissolve into `tests/scripts/` and `tests/hooks/` —
  tracked in `ROADMAP.md` Phase 54, kept out of this release because moving 72
  passing cases is a test-layout change that would bury the fixes it shipped
  with.

---

## [6.0.7] - 2026-09-02

A documentation pass over the repo's own docs, checking every structural claim
against what is actually on disk. Two of the findings were the kind that get
someone to do the wrong thing: the plugin structure described a directory
`/sparkle:ship` depends on as dead weight nobody loads, and every top-level
summary of the Level 1 workflow named a command that Level 1 does not run.

### Fixed

- **`context/archive/` is documented as live, because it is.** `CLAUDE.md`'s
  plugin structure described it as *"superseded context kept for reference — NOT
  loaded by any command."* `/sparkle:ship` loads all three files in it
  (`merge-and-pr.md`, `worktree-cleanup.md`, `orphaned-files-cleanup.md`) — the
  PR-creation flow, the worktree teardown, and the orphan sweep. Anyone acting on
  the old description would have deleted the back half of shipping. The name is a
  leftover from when the command was `/sparkle:archive`; the entry now says what
  the directory is for and who reads it.

- **Level 1 no longer claims a `/sparkle:build` step it does not take.**
  `README.md`, `CLAUDE.md`, and `context/complexity-evaluation.md` all published
  the sequence `/sparkle:task` → `/sparkle:build` → `/sparkle:ship`.
  `/sparkle:task`'s fast path is the default and implements inline — one TDD
  agent, one affected-test run, one commit — so by the time it returns there is no
  build step left to invoke; `commands/task.md` says so directly. `--full` is what
  hands off to `/sparkle:build`. The third of those files is a context file the
  model reads, which is why this is a version bump rather than a docs-only change.

### Changed

- **The plugin structure tree matches the disk again.** It listed 6 of the 18
  scripts in `scripts/`, named `hooks/hooks.json` while omitting all four guard
  scripts beside it, and left out `docs/`, `tests/`, `benchmark/`, `skills/`,
  `tools/`, and `vendor/` entirely — six top-level directories, unmentioned. Also
  restored: `context/c4-steps/`, `context/c4-entity-extraction.md`,
  `context/tool-usage-conventions.md`, and `templates/claude_telemetry.py`.

- **The agent roster lists all 37 agents, not 22.** The ten C4 agents, the four
  UAT agents, and the Spec Writer had no entry under `## Subagents`.

- **`CLAUDE.md` now tells a contributor to run the tests.** The Development
  section governs how work on this repo happens and had never mentioned
  `bash tests/run.sh`, the CI workflow that runs the same command, the bug-hunt
  gate, or `scripts/hello-world-check.sh` — the one check that covers
  `commands/`, `agents/`, and `context/`, which the shell suite cannot see. The
  Project Tech Stack list beside it (three bullets, no mention of pytest, the
  benchmark harness, or the workflow graph) was rewritten to match.

- **Stale references to the removed `/sparkle:auto-build` re-grounded.**
  `README.md` and `ROADMAP.md` carried eight of them, including two open roadmap
  items resting on evidence in agent files that no longer exist and a benchmark
  fixture documented with the wrong command sequence. Corrections cite files that
  are on disk today; where a removed thing was the whole point of an item, the
  item now states the rule it left behind instead of the artifact.

- **`docs/orchestrator-cost-findings.md` says its numbers are not reproducible.**
  It opened by citing `benchmark/baselines/` as the reference for figures measured
  on an external SUT this repo has no access to, with a harness since rebuilt from
  scratch against a different fixture. `baselines/` holds only a README; there is
  no committed baseline. The header now says so rather than implying a comparison
  a reader cannot make.

- **`README.md` and `tests/README.md` corrected on smaller points**: the benchmark
  harness is run with `python`, not `bash`; the test suite is not "bash + git
  only" now that `tests/python/` needs pytest, and that directory covers the
  `benchmark/` harness and the bug-hunt repros as well as `templates/*.py`;
  `/sparkle:rules-index` was missing from the command table; the table of contents
  listed four of eight sections; and `/sparkle:init ux` was described by a `v1.8`
  / `v1.9` version scheme that ended five majors ago.

---

## [6.0.6] - 2026-09-02

The benchmark harness is the tool that tells you whether a change to Sparkle
actually made runs cheaper, so a measurement bug there costs you the same as a
money bug. Four of them: two let a failed run report success, one aborted a run
that had succeeded, and one produced a report that no strict JSON parser would
read.

### Fixed

- **A failed answer to a decision point now fails the run.** When a phase stops
  and asks a question, the harness replies with the answer you pre-declared in
  the config. That reply's result was thrown away — never checked, never
  recorded — so if the reply itself failed, the run carried on and reported the
  phase as a success. It is now treated as a full turn: checked for errors,
  checked for a halt, and written to the log under its own
  `<command>:resolution` phase so it shows up in the report's timeline instead
  of vanishing from it. A second question with no declared answer stops the run
  rather than looping. Your `$` figures are unchanged by this — that reply
  always shared the phase's session, so its spend was always counted; what was
  missing was the checking.

- **A run that says it "did not halt" is no longer halted.** The harness looks
  for status words like `BUILD_COMPLETE` and `HALT` in a phase's closing
  summary, and it used to find them anywhere in the text, ignoring case. "HALT"
  is four letters that turn up in ordinary English, so a clean summary saying
  the run "did not halt" was read as a halt and a successful run was aborted.
  Worse in the other direction: "BUILD_COMPLETE was never reached" was read as
  BUILD_COMPLETE — a sentence denying the phase finished was taken as proof it
  had. The harness now reads these as the protocol tokens they are: upper-case,
  on their own line, and not when the sentence is denying them.

- **When a phase reports two status words, the later one wins.** Previously the
  winner was whichever came first in a hand-written list, and `BUILD_COMPLETE`
  led that list — so a phase that printed `BUILD_COMPLETE` and then escalated
  was reported as complete. The last word in the text is the one the phase
  actually ended on.

- **A task about rate limiting no longer aborts as a rate limit.** The harness
  watched for the phrases "rate limit", "usage limit" and "quota exceeded"
  anywhere in a phase's output. Benchmark a feature whose subject *is* rate
  limiting — "Implemented the rate limit middleware; all tests pass." — and the
  run stopped with "hit a subscription usage/rate limit — not a Sparkle bug",
  the one claim in that message that was false, sending you off to wait out a
  window you never hit. The check now requires the phase to have actually
  failed, and looks for a limit being reported rather than merely mentioned.

- **The comparison report is valid JSON when the baseline cost is zero.** A
  zero-cost baseline — what an unpriced or fully cache-read run produces — made
  the percentage change infinite, and "infinity" is not something JSON can
  write down. The report came out with a bare `Infinity` in it, which Python
  would read back and nothing else would. The change is now reported as `null`,
  which is the honest answer (undefined, not infinitely worse), while the
  cheaper/more-expensive verdict is worked out from the raw costs and still
  gives you a direction.

## [6.0.5] - 2026-09-02

A file whose name carries an accent — `café.md`, `Ökonomie.py`, anything
outside plain ASCII — was invisible to three of Sparkle's scripts. git hands
such a path back wrapped in quotes and spelled out byte by byte
(`"caf\303\251.md"`), and all three took that literal string for a filename.
One gate then blocked work it should have passed; two tools quietly dropped the
file and reported numbers that looked perfectly normal.

### Fixed

- **A phase that touches an accented filename can pass the commit gate again.**
  `commit-guard.sh`'s C3 check compares the files your subagents reported
  writing against the files actually in the commit. The commit's side of that
  comparison came back quoted while your side did not, so C3 reported a file
  that *was* in the commit as missing. C3 has no override flag, by design — so
  until now, a phase touching one accented file could not clear the gate at
  all.

- **A non-ASCII C4 document now counts toward the glossary staleness hash.**
  `glossary-hash.sh` handed the quoted name to `awk`, which could not open it
  and said so on a stream nobody was reading. The document contributed nothing
  to the digest. `/sparkle:doctor`'s C14 check reads that digest to decide
  whether your glossary is stale, so a glossary that genuinely *was* stale
  reported fresh — the check disappearing rather than failing.

- **Non-ASCII files are counted in the structural measurements again.**
  `structure-scan.sh` skipped them outright: they counted toward no file total,
  no line total, no large-file or TODO tally, and — at a fourth call site found
  while fixing the other three — never appeared in `HOTSPOTS`, the field the
  futures ledger exists to make comparable from one entry to the next. The
  numbers were wrong in the direction that looks fine.

All four sites now ask git for raw NUL-terminated names (`-z`), which also
handles the rarer case of a path containing a newline.

**One thing to expect after upgrading.** If your project has a C4 document with
a non-ASCII filename, its glossary hash will change once — because that
document is now in the digest and was not before — and `/sparkle:doctor` will
report the glossary stale on the first run. Re-run `/sparkle:c4` and it
settles. Projects with ASCII-only filenames are unaffected: the digest is
computed over the documents' section *contents*, not their names, and was
verified byte-identical before and after this change.

## [6.0.4] - 2026-09-01

Three things Sparkle got wrong on Windows, and the test suite that could not
tell you about them. The suite now passes on Windows for the first time — 25
failures to zero — so "run the tests" finally answers the question it is asked.

### Fixed

- **Session transcripts render `~/` paths with one kind of slash.** The `~/`
  shorthand in a generated transcript log was built by gluing a POSIX-style
  `~/` prefix onto a Windows path, producing `~/sub\file.md`. The whole point
  of that form is to be short and readable, and half a convention is neither.
  This one ships into your project: `/sparkle:init` copies
  `claude_transcript_to_md.py` into it.

- **The benchmark harness can now clean up after itself on Windows.** It stages
  each run into a scratch git repository and deletes it afterwards — but git
  marks its object files read-only, and Windows refuses to delete a read-only
  file. So both the "clear the previous run" step and the teardown step died
  partway through with an access-denied error, and a second run was impossible
  without deleting the directory by hand. Linux never saw it, because it
  ignores that flag when deleting.

- **The harness looks in the right place for a session's transcript.** It
  derives the transcript directory from your working directory, using a rule
  that only ever rewrote forward slashes — a no-op on Windows, where the
  resulting name kept its backslashes and drive letter and could not name a
  directory at all. Nothing broke visibly, because a slower search by session
  id was already there to catch it; the fast path had simply never worked. The
  encoding was documented as an unconfirmed guess. It is now confirmed against
  a real install and pinned by a test.

### Changed

- **The test suite runs on Windows.** Two fixtures assumed a Linux layout —
  one expected `jq` in `/usr/bin` (19 failures), the other named the Python
  interpreter `python3`, which on Windows is a *different* interpreter from the
  one running the tests (1 failure, plus two cases that were passing for the
  wrong reason). `tests/README.md` gains a platform section recording both
  rules and, more importantly, that CI checks Linux only — which is how these
  went unnoticed.

## [6.0.3] - 2026-09-01

Five gates that returned a verdict they had not earned. Two reported PASS on
nothing measured, one enforced the wrong list of allowed values while its load
reported success, and two sat in a hook that has never once fired. A gate that
cannot measure has to fail closed — that is the rule the rest of Sparkle
already follows, and these five were the exceptions.

### Fixed

- **The permission hook that was supposed to stop prompting you for Sparkle's
  own files now actually works.** `auto-approve-plugin-reads.sh` looked for the
  requested path at the top level of the hook payload. Claude Code puts a
  tool's arguments inside a `tool_input` object, so the hook saw an empty path
  every single time, declined to decide, and handed every read back to the
  normal permission flow. It has approved nothing since it shipped, and every
  prompt it exists to suppress has been firing. It now reads
  `.tool_input.file_path`, the key the real payload carries.

- **A path that climbs out of the plugin directory is no longer auto-approved
  on machines without GNU `realpath`.** The same hook resolved `..` segments
  with `realpath -m`, and fell back to the raw, unresolved path whenever that
  command was missing or failed — which is every macOS machine, since macOS
  ships no GNU `realpath` and the BSD one has no `-m`. On the fallback path
  `/plugin/root/../../etc/passwd` still started with the plugin root as a
  string, so it was approved. There is no fallback to a raw path any more: the
  hook resolves the path, or refuses to decide. Where `realpath` is absent it
  collapses `.` and `..` itself rather than going inert. This was only ever
  latent because the bug above stopped the hook running at all; fixing that one
  made this one live, which is why both land together.

- **A taxonomy section with no allowed-values block of its own no longer
  borrows the next section's.** The parser behind `taxonomy-lint.sh` and
  `critique-paste-guard.sh` found its section heading and then kept reading
  past the following headings until it hit any matching block. In a
  `canonical-taxonomy.md` whose Feature Type section spells its values out in
  prose, "Feature Types" came back as `MUST`, `SHOULD`, `COULD` — the AC
  priorities from further down the file. Nothing reported a problem, because
  the load only checks for an *empty* list, never a wrong one, so both tools
  quietly enforced the wrong vocabulary. `canonical-taxonomy.md` is meant to be
  edited per project, so this needed no corruption to reach. Reading now stops
  at the section boundary, and a missing block produces the empty list the
  existing check already fails loudly on.

- **The benchmark quality gate no longer passes a comparison it could not
  measure.** `compare.py --quality-gate` asked git for the diff against the
  previous commit and never checked whether git answered. On a project with a
  single commit — what a freshly staged benchmark fixture looks like — there is
  no previous commit, so the diff came back empty, both line counts stayed
  zero, and the coverage check "held" on no evidence at all: `gate_passed:
  true`, verdict `cheaper`. It now works out what to compare against
  explicitly, checks that git succeeded, and reports a new `coverage_measured`
  field that has to be true before the gate can pass.

- **The same gate now knows what your project's production and test files look
  like.** Its file patterns were hardcoded to Python at the call site, despite a
  docstring promising they came from config. For a project written in anything
  else, every changed file fell outside both patterns, so the "did tests keep
  pace with production code" half of the gate scored nothing and passed —
  verified against 40 lines of untested TypeScript. The patterns now come from
  a `coverage_paths` field in the benchmark config (see
  `benchmark/config.example.json`), passed with the new `--config` flag. A run
  that supplies none reports `coverage_measured: false` and **fails**, rather
  than passing on a check it never ran.

All five were found by the same adversarial sweep as `[6.0.2]`, on 2026-08-28,
and each was proven by a failing test before it was fixed. Those tests now run
unconditionally, as regression tests.

## [6.0.2] - 2026-09-01

Four ways a watched operation could slip past its guard unwatched -- two of them
on Sparkle's own happy path. If you have Sparkle's PreToolUse hooks installed,
they were switched off for some of the commits Sparkle itself makes.

### Fixed

- **A worktree path containing "push" or "rebase" no longer switches off the
  protected-branch guard.** Both `protected-branch-guard.sh` and
  `secrets-scan-guard.sh` worked out which git subcommand was running by
  searching the matched command fragment for the words `commit`/`merge`/
  `rebase`/`push` -- and that fragment includes the `-C <path>` argument. So
  `git -C .sparkle/worktrees/task-add-push-notifications commit` was typed as a
  **push**: the branch guard took its force-push branch and exited clean, and
  the secrets guard looked for an upstream that does not exist and exited clean.
  A commit onto a protected branch was allowed, and the staged diff was never
  scanned for credentials. `add-push-notifications` and `rebase-cleanup` are
  ordinary task slugs, and the build orchestrator names worktrees after the
  slug, so this was reachable without doing anything unusual. Both guards now
  read the verb from the subcommand token itself.

- **A credential on an added line that itself starts with `+` is now caught.**
  `secrets-scan-guard.sh` selected added lines with `^\+[^+]`, meaning to skip
  the `+++ b/file` diff header. An added line whose own first character is `+`
  renders as `++...` and was dropped along with it -- so a file whose only line
  was `+<AWS key>` committed clean. Both the staged-diff scan and the
  outgoing-push scan now exclude the three-character `+++ ` header
  specifically, through one shared helper so they cannot drift apart again.

- **The workflow-transition backstop no longer skips every worktree commit.**
  `workflow-transition-guard.sh` resolved the repository and branch from its own
  working directory, and never looked at the command's `-C <dir>` or the hook
  payload's `cwd` -- both of which its two sibling hooks already read. Sparkle
  commits from a worktree with `git -C "$WT" commit` while the session sits in
  the main repo, usually on a protected branch, so the guard saw a branch that
  was neither `feature/*` nor `task/*` and allowed the commit. It was off for
  exactly the commits it exists to watch. It now resolves `-C`, then the
  payload's `cwd`, then its own directory.

All four were found by an adversarial sweep on 2026-08-28 and each was proven by
a failing test before it was fixed. Those tests now run unconditionally, as
regression tests.

## [6.0.1] - 2026-08-27

Every command's one-line description is rewritten. Nothing about behaviour changes —
this is the text the slash menu shows you when you are deciding which command to run,
and it was answering the wrong question.

### Fixed

- **Command descriptions now say what the command does for you, not how it is built.**
  Four problems, across all fifteen:

  1. **Machinery instead of outcome.** "TDD implementation workflow — orchestrated by a
     subagent (one phase per invocation)" leads with an implementation detail nobody
     picking a command cares about. So did "using specialized agents" and "for
     progressive context loading."
  2. **Private vocabulary first.** "Level 3-4 tasks", "Memory", "discovery state",
     "taxonomy lint", "ADOPT/BORROW/TRAP/DEFER". A description exists for the reader who
     does *not* already know the system; these assumed the opposite.
  3. **Restating the name.** `go` read "Sparkle entrypoint (go) — …"; `brainstorm` began
     "Brainstorm an idea…"; `init` began "Initialize…". A wasted line each.
  4. **No help choosing.** `task`, `plan`, `brainstorm` and `research` are all "before
     you build" and nothing distinguished them. Meanwhile `research` ran past 180
     characters and `rules-index` was a fragment.

  The replacements lead with the outcome in plain language and name the moment you would
  reach for that command. The clearest single gain: `/sparkle:go` now reads **"Start
  here. Works out where your work stands and what to run next."** — which is what it is,
  and what no previous wording said.

- **`/sparkle:rules-index` has an `argument-hint`.** It was the only command without one.
  It takes no arguments, so it now says so rather than showing nothing.

- **`CLAUDE.md`'s command table had silently lost `/sparkle:c4` and
  `/sparkle:rules-index`.** It carried a second, independently-worded set of descriptions
  — two sources for one fact, which is the drift `docs/guiding-principles.md` Lens 1
  exists to catch, and it had already drifted into omitting two commands entirely. The
  table is restored to all fifteen rows, reworded to match the frontmatter verbatim, and
  reordered to follow the graph's lanes. A note above it says which source wins. Removing
  the duplication rather than syncing it is tracked in `ROADMAP.md`.

### Note

This is the cheap half of what ROADMAP Phase 52's **D1** deferred. D1 declined the
`spec-`/`ops-`/`learn-` command prefixes on the grounds that `/sparkle:go` is the
documented entrypoint, so per-command name discoverability is second-order — prefixes
would buy a one-time gain and charge permanently longer names plus a breaking release.
If the slash menu is a surface people actually use, the *description* is what does that
job, and it costs a patch release and breaks nothing. D1 itself is unchanged and still
deferred.

## [6.0.0] - 2026-08-26

The two jargon commands get honest names. `/sparkle:creative` is `/sparkle:design`
and `/sparkle:spike` is `/sparkle:research` — "creative" was never a description of
what that command does (it explores a flagged design decision), and "spike" is a
term you have to already know. Fifteen agent files move with them. Underneath, the
workflow graph's lanes are renamed to mirror the commands that run in them —
`shape`→`spec`, `make`→`build`, `prove`→`verify` — and the `map` lane is gone
entirely.

`ROADMAP.md` Phase 52 (lane-mirrored command structure), PR3 of 3 — the last one.
The design record is
[`docs/lane-mirrored-command-structure-design.md`](docs/lane-mirrored-command-structure-design.md).

**This release is breaking twice, and the second one is the one to read.**

### Migration

**1. The old command names stop resolving.** No compatibility aliases, per the
standing no-compat-shim preference.

| Old command | New command |
|---|---|
| `/sparkle:creative <slug>` | `/sparkle:design <slug>` |
| `/sparkle:spike <work-slug>` | `/sparkle:research <work-slug>` |
| `/sparkle:spike <topic> --topic` | `/sparkle:research <topic> --topic` |

**2. Every in-flight work item's ledger stops validating until its node ids are
updated.** This is the part that bites, and it is worth being explicit about because
nothing warns you first.

A work item records its position as literal node ids in
`.sparkle/tasks/<slug>.md` § Workflow Provenance — both in the `provenance:` ledger
and in the committed `itineraries:` list. Check **P2** in
`scripts/lib/provenance-validator.sh` rejects a ledger naming a node that is not in
the graph, and the transition check **fails closed**. So the moment `shape.*` stops
being a node, any task mid-flight cannot move: `/sparkle:go` cannot answer where it
is, and `/sparkle:build`, `/sparkle:verify` and `/sparkle:ship` refuse to advance it.

**We accepted this rather than shipping a migration shim** — Sparkle has no known
external installs, and a shim that translated old ids would have to live in the
validator permanently to be worth anything. If you have in-flight work, pick one:

- **Finish or abandon those items before updating.** A completed, archived task is
  never re-validated, so archived history needs no change at all.
- **Or hand-edit the ledger.** In each in-flight `.sparkle/tasks/<slug>.md`, apply
  the lane table below to every id under `## Workflow Provenance` — both the
  `nodes: [...]` itinerary and every `- node:` / `next:` line. Then
  `bash scripts/provenance-validator.sh .sparkle/tasks/<slug>.md` to confirm.

| Old lane | New lane | Note |
|---|---|---|
| `shape.*` | `spec.*` | `shape.creative` → `spec.design`, `shape.creative-fork` → `spec.design-fork` |
| `make.*` | `build.*` | yes, `make.build` → `build.build` — stutter, accepted (design doc D2) |
| `prove.*` | `verify.*` | `prove.verify-gate` → `verify.verify-gate` |
| `map.c4` | `ops.c4` | |
| `map.rules-index` | `ops.rules-index` | |
| `map.ux-ingest` | `ops.ux-ingest` | |
| `map.spike` | `spec.research` | changes lane *and* gains provenance — see below |
| `map.done-end` | `ops.done-end` | `map.done-end` is deleted; `ops.done-end` absorbs the terminal |
| `entry.*`, `learn.*`, `land.*` | unchanged | |

`.sparkle/creative/` **is not renamed** and needs no migration — see *Not changed*
below for why.

### Changed

- **`commands/creative.md` → `commands/design.md`, `commands/spike.md` →
  `commands/research.md`.** Every other command file keeps its name; D1 (design doc,
  settled 2026-08-26) declined the `spec-`/`ops-`/`learn-` lane prefixes, so `build`,
  `verify`, `ship`, `go`, `init`, `doctor`, `roadmap`, `c4`, `rules-index`, `task`,
  `plan`, `reflect` and `brainstorm` are untouched as names.

- **Fifteen agents renamed**, `name:` frontmatter rewritten to match each filename
  (which is what `scripts/agent-registry-guard.sh` A1 enforces, and what a dispatch
  actually resolves against):

  | Old agent | New agent |
  |---|---|
  | `creative-architecture-agent` | `design-architecture-agent` |
  | `creative-user-journey-agent` | `design-user-journey-agent` |
  | `creative-uiux-agent` | `design-uiux-agent` |
  | `creative-algorithm-agent` | `design-algorithm-agent` |
  | `spike-framing-agent` | `research-framing-agent` |
  | `spike-academic-research` | `research-academic-research` |
  | `spike-oss-production` | `research-oss-production` |
  | `spike-practitioner-discourse` | `research-practitioner-discourse` |
  | `spike-docs` | `research-docs` |
  | `spike-codebase` | `research-codebase` |
  | `spike-deep-research-agent` | `research-deep-research-agent` |
  | `spike-synthesis-agent` | `research-synthesis-agent` |
  | `spike-adversarial-agent` | `research-adversarial-agent` |
  | `spike-first-principles-review` | `research-first-principles-review` |
  | `spike-planning-handoff` | `research-planning-handoff` |

- **The graph's lanes now mirror the commands that run in them.** 48 nodes, 76 edges,
  3 entry points (was 49 / 76 / 2). Lanes are `entry · spec · build · verify · learn ·
  land · ops`. Node-id stutter (`build.build`, `verify.verify-gate`) is a known,
  accepted cost of naming the lane after its command rather than after an abstraction.

- **`spec.design-fork`'s branch keys** are `design_required` / `design_not_required`.

- **`entry.dispatch-fork`** keys `design:` and `research:` where it keyed `creative:`
  and `spike:`. The v5.1.0 change that made these keys *invocations* rather than
  command names (`verify_uat`, `init_ux`, `init_uat`) is untouched.

### Removed

- **The `map` lane.** `c4`, `rules-index` and `ux-ingest` are `ops` nodes now. The
  split classified nodes by whether their output was *knowledge* or *configuration*,
  which is not a distinction the graph acts on: every node in both lanes carried the
  same no-provenance rule, the same prologue contract, and its own copy of the same
  terminal. It bought a second lane name and no navigation. `map.done-end` is deleted
  and `ops.done-end` is the single terminal for all of them.

### Added

- **`spec.research` is a lifecycle node, and provenance is now stated per-invocation
  rather than per-lane.** Research feeds `/sparkle:plan` directly and never touches
  code, so filing it under a task-independent lane was only ever describing one of its
  two modes. `/sparkle:research <work-slug>` records a ledger entry like any other
  lifecycle node; `/sparkle:research <topic> --topic` has no work file
  (`commands/research.md` Step 1) and records none. That is the same "no work item to
  record against" rule the graph header already stated — it just stated it about a
  lane. Said about an invocation, it is one rule applied twice instead of a
  lane-shaped carve-out with a hole in it, and it is the condition every command's own
  `skip_when: invocation_names_no_work_item` guard already tests.

  Two supporting changes make the node legal: it is a declared **entry point**
  (researching before a task file exists is the ordinary way to use it, and the
  completeness check would otherwise reject that run), and it sits **ahead of
  `spec.intake`** with `next: spec.intake`. The alternative — a `research_required`
  branch on `spec.complexity-fork` — was rejected: that fork asks how big the work is,
  and one branch point answering two questions makes the fork mean two things.

- **`.sparkle/research/` is declared in `context/memory-manifest.md`.** It never was,
  so under the manifest's own Drift Classification Rule *every spike artifact any
  project has ever written* classified as STRAY, and `/sparkle:doctor` C8 would have
  said so. It went unnoticed because C8 is advisory. Found during the Phase 53 design
  work, fixed here because this is the release that renames the command writing to it.

### Fixed

- **Comments naming nodes that no longer exist** — `scripts/lib/ledger-parse.awk:16-24`
  and `hooks/workflow-transition-guard.sh`. Both were always comments; the awk parsers
  are generic and hardcode no lane names. The latter also claimed the `map`/`ops` lanes
  were empty, which stopped being true at Stage 4.

- **`docs/workflow-graph-design.md` no longer reads as a contradiction.** §4's lane
  sketch put `spike` under `shape` and its superseding note explained why it shipped
  under `map` instead — a note this release makes wrong in a new way. Rather than
  rewrite the record, §4 and §9e each gain a dated amendment, and the document gains a
  note under its title saying its node ids are as-built at each section's date. This is
  also where **Phase 24's naming decision is recorded as reversed** — narrowly: what
  reverses is *lane* naming (lanes now mirror commands), not command naming. Phase 24's
  actual call, naming commands for human intent, stands, and D1 declining the lane
  prefixes is that same call applied again.

### Not changed (deliberately)

- **`.sparkle/creative/`, `## Creative Phases`, the `Creative Phase Required` field and
  `taxonomy://CREATIVE_PHASE_TYPE` all keep their names.** The directory looks like a
  loose end of the `creative`→`design` rename and is not: it is one member of a
  task-file *schema* cluster, and `scripts/taxonomy-lint.sh` — which gates
  `/sparkle:plan` and `/sparkle:build` — enforces those section names on every task
  file. Renaming the directory alone splits one vocabulary across two names; renaming
  the cluster invalidates **every task file ever written**, not just in-flight ones,
  through a hard gate rather than an advisory one. That is a strictly larger migration
  than the ledger one above, and it is tracked as its own ROADMAP item rather than
  smuggled in behind a rename sweep. The reasoning is recorded in
  `context/memory-manifest.md` so a future sweep does not decide it by accident.

- **The word "spike" as domain vocabulary** — spike cards, the `-spike.md` artifact
  suffix, `## Spike State`, `taxonomy://SPIKE_VERDICT`, and the `spike-*` context and
  template filenames. A research spike is ordinary engineering English, not a name only
  Sparkle uses; only the *command* was jargon.

- **`CHANGELOG.md` and `docs/design-records/specs/`.** Historical records naming
  `/sparkle:spike` are accurate about the versions they describe. `ROADMAP.md` did
  sweep, being forward-looking by convention — except three dated "shipped" paragraphs,
  which keep the ids they shipped with.

## [5.1.0] - 2026-08-26

Three commands become subcommands. `/sparkle:uat` is now `/sparkle:verify uat`,
`/sparkle:uat-init` is `/sparkle:init uat`, and `/sparkle:ux-ingest` is
`/sparkle:init ux`. Nothing was dropped — every flag, every prompt and every agent
dispatch survives verbatim under the new invocation — but the command surface is
three files smaller and, more usefully, `verify` now reads as one question asked at
three altitudes (does the spec hold, does the code hold, does the journey hold) and
`init` as one place a project gets set up.

`ROADMAP.md` Phase 52 (lane-mirrored command structure), PR2 of 3. The design record is
[`docs/lane-mirrored-command-structure-design.md`](docs/lane-mirrored-command-structure-design.md).

**Migration.** No compatibility aliases — the old names stop resolving the moment an
installed copy updates.

| Old invocation | New invocation |
|---|---|
| `/sparkle:uat <slug>` | `/sparkle:verify uat <slug>` |
| `/sparkle:uat <journey-id>` | `/sparkle:verify uat <journey-id>` |
| `/sparkle:uat-init` | `/sparkle:init uat` |
| `/sparkle:uat-init --force` | `/sparkle:init uat --force` |
| `/sparkle:ux-ingest` | `/sparkle:init ux` |
| `/sparkle:ux-ingest --live-walk <url>` | `/sparkle:init ux --live-walk <url>` |

Every flag keeps its name and meaning. No memory file, no config key and no agent is
renamed, so an initialized project needs no migration of its own.

### Added

- **`context/verify/`** — a sub-flow directory for `/sparkle:verify`, mirroring the
  `context/init/` pattern that already existed. `code-verification.md` (251 lines) holds
  the default lint/build/test flow; `uat.md` (474) holds the browser walk.
- **`context/init/init-flow.md`** (936 lines) — `/sparkle:init`'s own bootstrap, moved out
  of the command file so a subcommand does not load it. `/sparkle:doctor` cites it as
  § Step 1.4 sub-step 5b.
- **`context/init/uat-init.md`** (341) and **`context/init/ux-ingest.md`** (210) — the two
  merged setup flows.
- **G13 accepts a subcommand token** (`scripts/lib/graph-validate.awk`) — a node's
  `command` names the invocation, so `sparkle:verify uat` is legal and
  `sparkle:verify one two` is not. Without this, `/sparkle:go` would print
  `/sparkle:verify` at a work item sitting on `prove.uat-gate` and route it into code
  verification instead of the browser walk.

### Changed

- **`commands/init.md` is 115 lines, down from 986; `commands/verify.md` is 137, down from
  344.** Both are now dispatchers: classify the subcommand, load exactly one sub-flow. This
  is the whole point of the merge rather than a side effect of it — pasting `uat-init.md`
  and `ux-ingest.md` into a 986-line `init.md` would have made `/sparkle:init ux` load
  ~1,500 lines to do 200 lines of work, which is progressive context loading run backwards.
  `/sparkle:verify --taxonomy` now loads 137 lines where it used to load 344.
- **`entry.dispatch-fork`'s branch keys are invocations, not commands**
  (`graph/workflow-graph.yaml`). A single `verify` key cannot route to
  `prove.verify-gate` or `prove.uat-gate` depending on an argument, so the keys are now
  `verify` / `verify_uat` and `init` / `init_ux` / `init_uat`. The branch comment that
  asserted one key per command is rewritten to say so — left as it was, it would have read
  the rekey as a mistake.
- **`prove.uat-gate`, `ops.uat-init` and `map.ux-ingest` stay distinct nodes**, now naming
  `sparkle:verify uat`, `sparkle:init uat` and `sparkle:init ux`. Merging how a behaviour
  is *typed* is not a claim the behaviours are the same thing; collapsing three nodes into
  one would have cost three GPS positions. This is the N-nodes-to-one-command-file pattern
  `ship` already proves works (it performs three).
- **Reference sweep** across `README.md`, `CLAUDE.md`, `docs/`, `templates/`, `context/`,
  `agents/` and the four UAT agent files — 23 files, every `/sparkle:uat`,
  `/sparkle:uat-init` and `/sparkle:ux-ingest` in live prose rewritten to its new
  invocation. `CHANGELOG.md` and `ROADMAP.md` are dated records and were left alone.
- **`context/phase-gates.md`** — the `/sparkle:uat`, `/sparkle:uat-init` and
  `/sparkle:ux-ingest` gate sections are renamed to their new invocations, and the
  file's "exempt command: `/sparkle:init`" note now says only the *bare* invocation is
  exempt.

### Removed

- **`commands/uat.md`, `commands/uat-init.md`, `commands/ux-ingest.md`** — 1,027 lines of
  command file, re-homed as sub-flows. The command surface is 15 command files, down from 18.

## [5.0.0] - 2026-08-26

`/sparkle:auto-build` is removed. A task is built one phase at a time with `/sparkle:build`,
and the phase boundary — where a human sees real code — is no longer optional. Alongside it,
the benchmark harness runs again after being pointed at a command that stopped existing at
Phase 24.

`ROADMAP.md` Phase 52 (lane-mirrored command structure), PR1 of 3. The design record is
[`docs/lane-mirrored-command-structure-design.md`](docs/lane-mirrored-command-structure-design.md).

A documentation pass over `README.md`, `CLAUDE.md`, and `docs/`: a new diagram-first
technical guide gives a first-time reader (or a fresh Claude Code session) a way to
orient on how Sparkle is built in a few minutes instead of piecing it together from
`context/workflow-graph.md`, `context/branch-routing.md`, and `context/model-selection-strategy.md`
independently; the existing `docs/user-guide.md` — already a complete, current
getting-started guide — was previously unlinked from `README.md` entirely. `README.md`'s
Developer Guide also carried a stale second copy of the plugin's file tree (missing
`go.md`, `brainstorm.md`; still listing the retired `archive.md`) and a
command-authoring template that taught the numbered `Step 0/1/N` scheme the workflow graph
replaced (`ROADMAP.md` Phase 7/20).

### Added

- **`docs/technical-guide.md`** — a diagram-first architecture guide: the lifecycle spine
  and its three nested fix loops, tiered subagent orchestration, memory/branch routing,
  progressive context loading, and deterministic gates vs. model judgment, each pointing
  to its canonical source doc rather than restating it.

### Changed

- **`README.md`** — added a "New here?" pointer to `docs/user-guide.md`,
  `docs/technical-guide.md`, and `docs/guiding-principles.md` right under the title;
  replaced the Developer Guide's full, drifted plugin-structure tree with a short
  top-level shape plus a pointer to `CLAUDE.md`'s tree as the single canonical copy
  (per `docs/guiding-principles.md` Lens 1 — the file tree was itself a live instance of
  the "restated fact across files" defect that lens documents); updated the "Adding a New
  Command" template and the Code Style section to teach the current `## Entry` /
  `context/entry-lane.md` prologue convention instead of the retired `Step 0` scheme.
- **`CLAUDE.md`** — the Development section now points to `docs/technical-guide.md` for
  orientation before `docs/guiding-principles.md`'s standards.
- **`docs/user-guide.md`** — added a pointer to `docs/technical-guide.md` for readers who
  want to know how Sparkle is built rather than how to use it.

### Fixed

- **`benchmark/harness.py`** — the default command sequence ended with `/sparkle:archive`, a
  command Phase 24 folded into `/sparkle:ship`, and was never updated. Every default run since
  has finished by invoking a command that does not exist, so `benchmark/smoke.py` and
  `scripts/hello-world-check.sh` have both been unrunnable that whole time. The sequence is now
  `task → reflect → ship`. Also: `AUTO_BUILD_COMPLETE` is out of `STATUS_MARKERS` (no surviving
  command emits it, and it existed only to be matched ahead of the `BUILD_COMPLETE` it contains
  as a substring), and the `DECISION_NEEDED` re-dispatch path now cites `commands/build.md`,
  which carries the same protocol auto-build did.
- **`benchmark/smoke.py`** — `expected_halt_commands` is `{"ship"}`, matching the PR-creation
  gate that actually halts on a local-only fixture (`commands/ship.md:658`).
- **`benchmark/config.example.json`**, **`benchmark/README.md`**,
  **`benchmark/fixtures/hello-world/`**, **`scripts/hello-world-check.sh`**,
  **`skills/benchmark-compare/SKILL.md`** — every one described a `task → auto-build → ship`
  or `task → auto-build → archive` chain the harness has not run since auto-build was
  deliberately dropped from it. Corrected to the real sequence.
- **`scripts/reference-guard.sh`** — now scans tracked markdown only, as its own header always
  claimed. It was walking the gitignored `.untracked/` scratch folder, so it reported
  `VERDICT: FAIL` on a clean checkout of `main`.

### Removed

- **`/sparkle:auto-build` and its three dedicated agents — BREAKING.** Deleted:
  `commands/auto-build.md`, `agents/auto-build-orchestrator-agent.md`,
  `agents/auto-build-phase-reviewer-agent.md`, `agents/auto-build-final-reviewer-agent.md`.

  `docs/guiding-principles.md` Lens 2 sets two conditions on an autonomous capability:
  Principle 6 says an unproven one defaults to a reduced-autonomy path until it has evidence,
  and Principle 7 asks whether an unattended run has a circuit breaker for anomalous blast
  radius. Auto-build met neither. `ROADMAP.md` Phase 27 already recorded its subagent tier as
  *"projected, not yet benchmarked"* and as the run where *"no human sees it until the end"*;
  the blast-radius breaker scoped for that mode was deprioritized in 2026-08 and never built.
  Rather than carry the gap forward under a new name, the command is cut. `ROADMAP.md` Phase
  52 tracks the conditions for a compliant rebuild — it does not return in any form without
  both.

  **Migration:** replace `/sparkle:auto-build <slug>` with repeated `/sparkle:build <slug>`,
  one invocation per remaining phase. Every phase behaves identically — same
  `build-orchestrator-agent`, same TDD RED→GREEN, batched tests, integration verify, code
  review. There is no compatibility alias.
- **`graph/workflow-graph.yaml`** — the `auto_build` branch is gone from
  `entry.dispatch-fork`. `make.phase-each` stays: it is the general phase-loop structure
  `/sparkle:build` already drives one phase at a time. Only the unattended, all-phases
  automation on top of it was removed.
- **`agents/build-orchestrator-agent.md`** — Remediation Mode is removed. It re-opened an
  already-committed phase from a `remediation:` block, and `auto-build-orchestrator-agent`
  was the only thing that ever sent one.
- **`context/canonical-taxonomy.md`** — `Halt Record` leaves `taxonomy://TASK_SECTIONS`.
  Auto-build was the only command that wrote it. `Guard & Recovery Log` and `Spike State`,
  the other two survivors of the deleted `Execution State` block, are unaffected.
- **Auto-build removed from command tables, agent rosters, dispatch chains and diagrams** in
  `CLAUDE.md`, `README.md`, `docs/user-guide.md`, `docs/technical-guide.md`,
  `context/model-selection-strategy.md`, `context/subagent-dispatch.md`,
  `context/discovery.md`, `context/pr-conventions.md`, `templates/CLAUDE-template.md`, and
  `templates/claude_transcript_to_md.py`. `docs/workflow-graph-design.md` and
  `docs/orchestrator-cost-findings.md` keep theirs: they are dated design records of what was
  true when written, and the repo already leaves them naming `archive.md` after Phase 24
  retired it.

## [4.26.2] - 2026-08-24

ROADMAP.md Phase 26 (Lens 5 prose-read fixes, all four shards). An agent reading `agents/`,
`context/`, or `templates/` now gets one answer instead of two: the batch-retry and
review-fix-loop budgets agents state match the orchestrator's actual dispatch budgets, the
per-level workflow sequence named in planning/reflection files matches what `/sparkle:plan`
and `/sparkle:ship` actually run, and a handful of duplicate/missing step numbers in
dispatch-prompt checklists no longer read as edit-history residue. Five bare prohibitions in
agent-facing and consumer-facing prose (`base-standards-template.md`'s scaffolded rules, two
build-step files) now lead with the positive target and keep the prohibition only as the
closing guard — the same phrasing pattern already used everywhere else in the codebase. Two
oversized agent files (`build-documentation-agent.md`, `c4-code-agent.md`) had a conditional,
branch-only reference section — reached by at most one or two dispatches in five/six — pulled
out into a disclosed-reference file, the same pattern `c4-term-extraction.md` already used for
term extraction. `context/complexity-decision.md`, a stale predecessor nothing actually routed
through, is retired in favor of `complexity-evaluation.md`, which already carried the correct
routing.

### Added

- **`context/build-steps/documentation-templates.md`** — the five conditional per-target
  update templates (`technology.md`, `architecture.md`, `standards.md`, `product.md`,
  Observability, API) previously inlined in full in `agents/build-documentation-agent.md`
  regardless of which applied to a given dispatch. Loaded the same way
  `context/build-steps/step*.md` files already are.
- **`context/c4-entity-extraction.md`** — the entity-detection signal table,
  PII/sensitive-data classification tables, and state-machine-framework marker table
  previously inlined in full in `agents/c4-code-agent.md` Steps 3.7–3.8, fired only for
  directories containing persisted entities or state machines. Loaded the same way
  `c4-code-agent.md` already loads `context/c4-term-extraction.md` for Step 3.6.

### Changed

- **`agents/build-code-reviewer-agent.md`** — the review fix-loop's Loop Termination Criteria
  and Completion Signal template both said "3 iterations"; the orchestrator's own dispatch
  (`agents/build-orchestrator-agent.md`) and `context/build-steps/step8-code-review.md`
  independently agree the budget is 2. Also: the Completion Signal's Observability/API summary
  blocks filled every field with `N/A` instead of being omitted, contradicting the same file's
  own "omit, don't print N/A" instruction stated three paragraphs earlier for the main-body
  sections; and a stray bullet under the Journey Compliance review question is now the sixth
  item of the "BLOCKING if" list it structurally belongs to.
- **`agents/build-tdd-agent.md`** — the Completion Signal template's two `or N/A` /
  `[or N/A]` fields now say to omit the line instead, matching the file's own stated
  "omit, don't print N/A" principle.
- **`agents/build-batch-test-agent.md`**, **`agents/auto-build-orchestrator-agent.md`** — the
  batch-retry budget was stated as `/5` and "5-attempt limit" in two files; the orchestrator's
  own dispatch, `context/build-steps/step6-test-execution.md`, and
  `context/build-steps/error-handling.md` all independently agree on 3.
- **`agents/auto-build-orchestrator-agent.md`** — dropped the claim that the build-orchestrator
  writes `Status: BUILD_COMPLETE` into the task file header; `templates/task-template.md`
  documents `Status` as a closed binary set (`INITIALIZED`/`COMPLETE`) that ROADMAP.md Phase 7
  deliberately emptied of intermediate tokens. The value that does exist is the
  build-orchestrator's own ephemeral Return Contract field.
- **`agents/c4-container-agent.md`** — swapped the labels on two per-container steps that
  physically appeared in the order build-content-then-gate (Step 3.6 before Step 3.5 in
  document order) so the numbers match reading order; updated the one cross-reference in
  `context/c4-steps/step5-container.md`.
- **`agents/c4-verifier-agent.md`** — two unrelated steps both numbered "Step 4.5"; renumbered
  the IaC Pass (and its 4.5a–4.5e sub-steps) to Step 4.6.
- **`agents/creative-architecture-agent.md`** — two unrelated steps both numbered "Step 5";
  renumbered "Make Decision" and "Validate" to Steps 6 and 7, matching the sibling
  `creative-algorithm-agent.md`/`creative-uiux-agent.md` files' clean 1→5 numbering.
- **`context/canonical-taxonomy.md`** — `taxonomy://TASK_SECTIONS` now allows
  `Completed Bug Fixes`, the section `context/levels/level1-implementation.md` and
  `level1-reflection.md` both already instruct writing (Level 1 has no Implementation
  Roadmap, since it skips planning); previously the section wasn't in the closed set, so a
  linted Level 1 task file raised a spurious T-009 warning against Sparkle's own prescribed
  template. Also fixed the `taxonomy://COMPLEXITY_LEVEL` routing clause (see Removed).
- **`context/iron-law.md`** — `scripts/investigation-guard.sh` reads I1–I8, not I1–I7 as
  stated; the script and the same file two paragraphs earlier both already said I8.
- **`context/model-selection-strategy.md`** — added the missing `creative-user-journey-agent`
  row to the "Creative Phase Subagents" table (the same file's later "Reasoning Effort per
  Agent" table already listed it correctly); added a lead sentence to "Command-Level Model
  Selection" clarifying the table names the dispatched subagent's tier, not the command's own
  session model — no command carries a `model:` field.
- **`context/git-operations.md`** — `### ARCHIVE Phase` renamed to `### SHIP Phase`, matching
  `commands/ship.md`'s own rename note (`/sparkle:archive` → `/sparkle:ship`, Phase 24); the
  memory-bank vocabulary (`.sparkle/archive/`, "archive doc") is unaffected and unchanged.
  Reworded the two no-op Best Practices items ("provide clear guidance", "update Memory") —
  the second now points at `context/branch-routing.md` instead of restating it.
- **`context/init/brownfield-exploration.md`** — § 1.1.5 instructed creating
  `.sparkle/product.md` twice in the same numbered list, with two different, non-overlapping
  content specs. Merged into a single step.
- **`context/levels/level3-implementation.md`**, **`level4-implementation.md`** — dropped a
  leaked consumer-project env var (`SKIP_OLLAMA_TESTS=1`, found nowhere else in the repo) from
  the bare hardcoded Node.js test commands; both files now point at `.sparkle/standards.md` §
  Test Execution Strategy first, per `step7-integration-verification.md`'s existing pattern.
  Also fixed two dead `.sparkle/style-guide.md` references (no command ever creates that file)
  to point at `.sparkle/standards.md` instead.
- **`context/levels/level2-implementation.md`** — Phase 3's "Run all unit tests:
  `npm run test:unit`" is now standards.md-first, consistent with the same file's own later
  per-language command tables.
- **`context/levels/level3-planning.md`**, **`level4-planning.md`** — each reused a section
  number for two distinct headings (`### 6` twice, `### 10` twice); renumbered for contiguity.
- **`context/levels/level2-reflection.md`**, **`level3-reflection.md`**, **`level4-reflection.md`**
  — the workflow-sequence banners named phases (`INIT`, `ARCHIVE`) with no corresponding
  `/sparkle:*` command and included `/sparkle:reflect` as unconditional; replaced with the
  actual per-level command sequence from `context/complexity-evaluation.md`
  (`PLAN→BUILD→REFLECT` for L2, `PLAN→CREATIVE→BUILD→REFLECT→SHIP` for L3/L4). The
  "What NOT to Do" negation block in `level4-reflection.md` — three of its four bullets
  duplicated the positively-phrased "Quality Standards for Recommendations" list a few lines
  above — is folded into that list as a sixth "Complete" item instead.
- **`context/build-steps/step7-integration-verification.md`** — added a footnote clarifying
  `AC-NAV` only applies when a project's `canonical-taxonomy.md` extension block declares it
  (none do by default); reworded two double-negative instructions to lead with the positive
  action.
- **`context/build-steps/step10-memory.md`**, **`step6-test-execution.md`** — reworded three
  more bare prohibitions to lead with the positive action, keeping the prohibition only as the
  closing guard.
- **`context/build-steps/step11-git-completion.md`** — renumbered `Step 11.3` to `Step 11.2`
  (no `Step 11.2` existed).
- **`context/c4-steps/step5-container.md`** — closed two numbering gaps in dispatch-prompt
  field lists (items 11 and 7 were missing from two separate lists).
- **`context/levels/level4-planning.md`**, **`level4-implementation.md`**,
  **`level4-reflection.md`**, **`level4-archive.md`** — deleted the "Governance Principle"
  banner repeated near-verbatim at the top of all four files; it named no action the
  per-section `MANDATORY` markers weren't already enforcing.
- **`commands/init.md`** — fixed a stale reference to memory-refresh Agent R2 as "System
  Patterns"; the agent is "Standards + Architecture Refresh".
- **`templates/sparkle-probe.sh`** — its header comment claimed a `Bash(bash .agent-logs/*)`
  allow pattern suppresses its permission prompt; Sparkle never writes an allow list — the
  actual no-prompt condition is `permissions.defaultMode: "auto"`, per
  `context/init/permissions-setup.md`.
- **`templates/CLAUDE-template.md`** — the consumer-facing Commands table (copied into every
  project `/sparkle:init` runs on) was missing 4 of the 19 real commands (`/sparkle:spike`,
  `/sparkle:rules-index`, `/sparkle:uat-init`, `/sparkle:ux-ingest`); added all four. Also
  added the missing `sync_automation` key to the `sparkle-config.md` v2 git keys list.
- **`templates/base-standards-template.md`** — scaffolded verbatim into every new project's
  `agent-rules/base-standards.md`; its two un-paired `Never` rules ("swallow exceptions
  silently", "commit secrets") now lead with the positive target, keeping the prohibition only
  as the closing guard.

### Removed

- **`context/complexity-decision.md`** — a stale predecessor to `complexity-evaluation.md`
  with wrong `**Workflow:**` lines (no `/sparkle:ship`, `/sparkle:reflect` shown as
  unconditional at every level) and, per a repo-wide grep, nothing actually routing through it:
  no command's own prose reads it, and `graph/workflow-graph.yaml`'s one reference
  (`shape.plan`'s context list) has been dropped along with the four other references
  (`CLAUDE.md`, `context/canonical-taxonomy.md`, `templates/task-template.md`).
  `complexity-evaluation.md` already carries the correct scoring and routing and is now the
  sole source for both.

## [4.26.1] - 2026-08-24

ROADMAP.md Phase 26 (prose polish, complete) plus a `docs/` redundancy audit that went further
than the roadmap named. First pass: an inconsistently spelled term the model has to reconcile
against its own training data, a stale competitor-comparison doc nothing was regenerating, and
a couple of sentences dense enough that even grammatical prose takes real work to parse
correctly. Second pass, prompted by a direct challenge to the "genuinely live" call the first
pass made on two large docs: `docs/parallelization-redesign-v0.4.md` and
`docs/performance-optimization-2.0.md` both carried real citation counts, but every citation
turned out to be a footnote (`(see docs/X.md §N)` after the rule was already stated in full),
never a runtime dependency — and both docs' own status lines already said the underlying work
was implemented. Archived both, same treatment as the 18 files retired 2026-08-06, after
extracting the one part of each that wasn't redundant with the shipped implementation: a
specific empirical finding (an optimization that looked obviously good and regressed cost
+125% when tried) and a still-open v1.9 feature roadmap. `docs/sparkle-uat-spec.md` (1,557
lines, the largest file in `docs/`) got the same treatment — one live citation, pointing at one
131-line section of still-open v1.9 planning; the other ~1,400 lines restate what
`commands/uat.md`/`uat-init.md` and four shipped agents already implement. Also audited Phase
23's "delete verification scaffolding" and "cap delegation" items against the current file
content — both findings predate several rounds of rewrites (Phases 7, 9, 20, 24) that had
already carried off what they were flagging; no prompt edits resulted, recorded as an audit
note in ROADMAP.md rather than a silent close. Two ROADMAP.md queue-table rows and a stale
`build-code-reviewer-agent.md` line reference (drifted from `:916-918` to its real position,
`:955-964`, by later edits) were refreshed to match. Third pass: a full sweep of ROADMAP.md's
remaining ~30 `file:line` citations (10 more had drifted; see ROADMAP.md Phase 39 for the
sizing note) and a second orphaned-file finding beyond the `docs/` audit — `context/`'s own
`ecosystem-evaluation-guide.md`, dead for the same reason the archived docs were.

ROADMAP.md Phase 34 (vendor neutrality), eight of nine items. The 2026-08-10 audit had already
found the plugin's actual workflow content — git-based state, the memory-bank schema, TDD/C4/UAT
methodology prose — vendor-neutral; what wasn't was real but unmarked: a dispatch-scheduling
contract, a plugin-loader path variable, a prompt-caching trade, and a directory named after an
unrelated external tool. Each seam now says what it depends on and what a port would have to
rebuild, recorded in the file closest to where the dependency actually lives rather than left for
a future audit to rediscover. Scope stayed naming, not abstraction — no runtime behavior changed.
One item stays open, deliberately: auditing the Skills mechanism the same way isn't worth doing
until Skills usage in the plugin grows past the single file it's in today.

### Added

- **`docs/orchestrator-cost-findings.md`** — the empirical part of the now-archived
  `performance-optimization-2.0.md` (its Part 8): the measured ~−55% tiered-orchestration win,
  the three enforcement-hardening lessons behind it, and a specific negative result kept
  because it's nowhere else in the repo — an "orchestrator gather-discipline" optimization that
  looked obviously good and regressed cost +125% when actually tried, marked do-not-re-explore.
- **`docs/ux-ingest-roadmap.md`** — the still-open v1.9 planning §18 of the now-archived
  `sparkle-uat-spec.md`: robust multi-source `/sparkle:ux-ingest`, a Healer companion agent,
  Playwright Test Agents generator handoff, a visual-diff layer, and nine open design
  questions. The only part of that 1,557-line spec still cited live (from `commands/ux-ingest.md`).
- **`templates/journey-template.md`** (ROADMAP.md Phase 32) — the only human-authored input to
  the UAT pipeline, missing since `commands/uat.md` and the c4-context agent were written to
  consume `.sparkle/e2e-journeys/<id>.md` but nothing ever shipped a template for authoring one.
  Covers the happy/mobile/negatives/errors section shape `/sparkle:uat` parses (steps, a Verify
  checklist, Cleanup, and per-section Actor), plus a Test Accounts Used table `/sparkle:uat`
  checks before falling back to `uat-config.md`'s project-wide persona map.

### Changed

- **`sub-agent`/`Sub-agent`/`Sub-Agent` standardized to `subagent`/`Subagent`** across 53 files
  (243 occurrences) — matches Claude Code's own documentation spelling. `docs/user-guide.md`'s
  `## 9.` heading and its TOC anchor moved together, since both were the same literal
  substring. Left untouched, deliberately: `scripts/agent-registry-guard.sh`'s citation of the
  real doc URL `.../sub-agents.md` (renaming would break the link) and `CHANGELOG.md`'s own
  past entries (historical record, not rewritten for style).
- **Two run-on sentences split**, same meaning, shorter sentences: `commands/c4.md`'s Step 4
  lifecycle-reconciliation bullet (56 words, four sequential actions run together) and
  `commands/ship.md`'s `learn.rules-extract` Core-State-routing sentence (55 words, two
  branching cases run together). `commands/build.md` had none over the threshold. Most of
  ROADMAP.md's original "95 sentences over 60 words" finding had already been carried off as a
  side effect of Phase 11's file-splitting and Phase 7's prologue deletion, not fixed here.
- **18 citations to the two archived design docs, across `commands/`, `agents/`, `context/`,
  `benchmark/`, `skills/`, and `docs/`, repointed or stripped.** Every one turned out to be a
  footnote (the actual rule was already stated in full in the citing file) — citations to
  content that moved to the two new docs were repointed there; citations to content that's now
  archived (already-shipped recommendations, already-implemented research) had the dead pointer
  removed, keeping the real external sources (arXiv papers, `pytest-testmon`) where the
  citation carried one. `scripts/reference-guard.sh` confirms zero dangling references in the
  tracked surface (`.untracked/`'s own pre-existing internal gaps are unaffected and unrelated).
- **10 more stale `file:line` citations in ROADMAP.md corrected**, found by checking all ~30
  remaining citations by hand rather than the 8-citation sample the prior pass drew from:
  `agents/reflection-agent.md` (`:309`→`:341`, `:326`→`:358`), `commands/uat.md` (`:82`→`:84`,
  three occurrences), `context/model-selection-strategy.md` (`:183`→`:200`/`:183–186`→
  `:200-201`, four occurrences; `:50`→`:56`, two occurrences),
  `agents/auto-build-orchestrator-agent.md` (`:181`→`:188`, `:327-328`→`:352-353`),
  `commands/c4.md` (`:13`→`:12`), `commands/plan.md` (`:730`→`:685`, two occurrences), and
  `context/build-steps/step3-tdd.md` (`:43`→`:35`). Citations inside shipped-phase historical
  narrative (describing a past state on purpose, e.g. Phase 16's before/after tables) were left
  alone even where the line no longer resolves — that's correct, not stale.

- **`commands/uat.md`'s journey-resolution dead end fixed.** Its STOP instruction told a user to
  hand-author a journey "using a template that is not there" — it now names
  `${CLAUDE_PLUGIN_ROOT}/templates/journey-template.md` directly.
- **`context/subagent-dispatch.md` now names itself as the vendor-coupling seam**, not just a
  usage guide — a new § states it is Lens 3's positive example (the one host-specific behavior
  already written down instead of assumed) and the single largest surface a port to another
  harness would have to rebuild, cross-linked to `benchmark/harness.py`'s external-driver
  pattern as the reference shape for that rebuild.
- **`context/model-selection-strategy.md` now states explicitly that its table is the canonical
  source for model-tier assignment**, and that the ~107 `sonnet`/`opus`/`haiku` literals typed
  independently across 49 agent-frontmatter and prose sites are not derived from it — so a
  rationale change here is a reminder to check those sites, not an automatic update to them.
- **`context/cacheable-prompt-layout.md` now declares its stable-prefix-first mandate as a
  deliberate vendor trade**, naming the Anthropic prompt-caching mechanic it exploits and what
  porting to a different (or no) caching model would cost.
- **`CLAUDE.md` gained a "Claude Code Coupling" section** centralizing what `${CLAUDE_PLUGIN_ROOT}`
  resolves to (Claude Code's plugin-loader path variable, 455 references across 87 files with no
  documented fallback), naming `hooks/hooks.json` and `.claude-plugin/plugin.json` as Claude
  Code's own packaging mechanics, and cross-linking `vendor/README.md`'s axe-core bundling as
  the same class of trade one layer down — one place an audit of vendor coupling now finds all
  of it, instead of marking 455 individual call sites.
- **`docs/guiding-principles.md`'s Related line now cites Phase 34 alongside Phase 33 for Lens
  3** — it previously named only Phase 33, which predates this phase's findings.
- **`docs/superpowers/` renamed to `docs/design-records/`.** Down to one file (a superseded,
  already-banner-marked design spec) and, as of this pass, cited by nothing live — the prior
  citation from `commands/brainstorm.md` this phase's ROADMAP item assumed still existed had
  already been removed by an earlier pass. A directory named after an external tool inviting a
  "why is this here" question was the actual finding; the file's content was already correctly
  marked historical.
- **`c4-verifier-agent`'s tool grant now matches its own prose.** Its § Memory Scope has always
  committed it to writing `.sparkle/c4/c4-verification.md`, but its `tools:` list carried no
  `Write` — the only route to that file was a freehand `Bash` redirect, exactly the unhardened
  construction Lens 2 Principle 3 (`docs/guiding-principles.md`) warns against. Added `Write`,
  scoped in prose to that one report path. `build-verifier-agent`'s `.claude-logs/` output stays
  as a `Bash` `tee` of command output — that's captured process output, not authored content, so
  it doesn't need the same fix. Closes the ROADMAP.md Phase 3 tool-grant gap: accepted the
  residual `Bash`-level mutation risk on all three read-only reviewer agents rather than building
  a consumer-side permission rule or a read-only git wrapper (Marc's call, 2026-08-24).
- **`build-tdd-agent.md`'s file-extension resolution ladder rewritten as judgment.** Was a strict
  3-step priority order with "STOP at the first that applies"; now states the goal directly
  ("match the dominant convention of the target directory for files of the same role") with the
  same signals offered as guidance, not a hard sequence. The anti-pattern it exists to prevent
  (a new file matching an adjacent file's *different* role instead of its own directory's
  convention) is kept intact. Ships the experiment ROADMAP.md Phase 11 named — take the
  highest-friction categorical rule and see whether the regression it guards against actually
  recurs without it — but not yet the eval-gate observation that would prove it safe; that
  needs runs to accumulate first.

### Fixed

- **`scripts/pr-body-guard.sh`'s B2 check no longer blocks prose that merely discusses the
  banned session-link pattern.** It was a bare substring match, so a changelog entry or a PR
  explaining the convention (quoting `claude.ai/code/session_...` without a scheme) failed a
  blocking check with no actual link present. Now requires `://` immediately before the host —
  an actual link, not a mention — matching the narrowing already applied to B3's bolded-callout
  check. Regression test added: `tests/scripts/pr-body-guard.test.sh` (51 cases, all passing).

### Removed

- **`docs/comparison-sparkle.md`** (990 lines) — a March-2026 snapshot comparing Sparkle (then
  11 commands / 15 agents) against two other tools, flagged in ROADMAP.md § Deferred as a
  hand-maintained doc that had already drifted ("regenerate it or delete it; do not
  hand-patch"). Deleted rather than regenerated — accurately refreshing it needs live research
  against two external projects' current state, out of scope for a prose-fix pass. Its two
  references in `docs/performance-optimization-2.0.md` were removed along with it.
- **`docs/parallelization-redesign-v0.4.md`** (603 lines) — status line already read
  "Implemented — shipped in 2.0.0"; kept only as citation-footnote rationale for invariants
  every citing file already stated as canonical in its own text. Archived to `.untracked/`
  (gitignored, local record only — same as the 2026-08-06 archive), not deleted.
- **`docs/performance-optimization-2.0.md`** (407 lines) — Parts 1-7 (research background, the
  P0-P2/P-TR/L1-L5 recommendation tables) are redundant with the shipped implementation every
  item in them produced; Part 8 survives as `docs/orchestrator-cost-findings.md`. Archived to
  `.untracked/`.
- **`docs/sparkle-uat-spec.md`** (1,557 lines) — the pre-implementation design spec for
  `/sparkle:uat`/`/sparkle:uat-init`, both shipped long ago as `commands/uat.md` (481 lines),
  `commands/uat-init.md` (340), and four UAT agents (~880 combined). §18 survives as
  `docs/ux-ingest-roadmap.md`. Archived to `.untracked/`.
- **`AGENTS.md`** (329 lines) — a hand-maintained mirror of `CLAUDE.md` for non-Claude tools
  (Codex and others following the open `agents.md` convention) that read that filename
  instead. Nothing in the repo referenced it and it had already drifted from `CLAUDE.md`
  (disagreeing command counts). Sparkle ships as a Claude Code plugin through the Claude Code
  marketplace only — no non-Claude install path would ever read it. See ROADMAP.md Phase 34
  for the full reasoning and the check for other instances of the same pattern (none found).
- **`context/ecosystem-evaluation-guide.md`** (338 lines) — shipped into every consumer project
  describing how `/sparkle:reflect` should evaluate "Claude Code ecosystem effectiveness," but
  never actually loaded by `commands/reflect.md` or `agents/reflection-agent.md`. Dead because
  the capability it describes was built directly into `reflection-agent.md` instead (its own
  "Dimension 2: Claude Code Ecosystem Effectiveness" section) and the two were never
  reconciled — the guide's only other mentions were CLAUDE.md's own file-tree listing (updated)
  and one historical CHANGELOG entry. Archived to `.untracked/`, not deleted.

## [4.26.0] - 2026-08-18

ROADMAP.md Phase 24 (workflow graph Stage 4) — the last stage of the workflow-graph
rollout. `shape`/`make`/`prove`/`learn`/`land` were already modelled (Stages 1-3);
this stage modelled the two lanes that were still empty (`map`/`ops`), and resolved
the open naming question the `learn`/`land` split had made visible for
`/sparkle:archive`.

### Added

- **10 new `map`/`ops` nodes** in `graph/workflow-graph.yaml` — `map.c4`,
  `map.spike`, `map.rules-index`, `map.ux-ingest`, `ops.init`, `ops.doctor`,
  `ops.roadmap`, `ops.uat-init`, plus one shared `-end` node per lane
  (`map.done-end`, `ops.done-end`). `entry.dispatch-fork` now routes all 8
  commands to real nodes. These nodes carry no provenance by design: all 8
  commands are task-independent (no slug, no ledger to append to) — declared
  for GPS/vocabulary completeness, not lifecycle tracking. `/sparkle:brainstorm`
  stays outside the fork; it already closes `shape.*` nodes itself. See
  `docs/workflow-graph-design.md` §9e.
- **`docs/workflow-graph-design.md` §9e** — Stage 4 as-built record, matching
  the §9b/§9c/§9d pattern for the earlier stages.

### Changed

- **`/sparkle:archive` renamed to `/sparkle:ship`** (`commands/archive.md` →
  `commands/ship.md`, git history preserved via `git mv`). Resolves ROADMAP
  17f: the command has always done six things (archive docs, consolidate
  learned rules, mark COMPLETE, route bookkeeping, open/extend the PR, clean
  the worktree), and its old name described only the memory-bank bookkeeping
  side-effect — the reason a human invokes it is "ship this." Scope is the
  invocation name only: `.sparkle/archive/`, "archive doc", and "Phase
  Archive"/"Task Archive" mode names are unchanged. ~174 references updated
  repo-wide; historical CHANGELOG entries and the two files already flagged as
  deliberate historical records (`docs/parallelization-redesign-v0.4.md`,
  `docs/superpowers/specs/2026-06-18-sparkle-brainstorm-command-design.md`)
  were left as period-accurate.
- **`commands/ship.md`'s Mode B restructured around graph nodes** instead of
  insertion-order step labels (`Step A`, `0`, `4B`, `4C.5`, `4D`, `4E`...) — now
  four sections keyed to the nodes it already walks:
  `learn.rules-extract` (rule consolidation), `land.archive` (archive doc,
  freshness checks, futures ledger, structural-observation promotion, mark
  complete, route bookkeeping), `land.pr` (safety gate, push/PR), and
  `land.worktree-clean`. Mirrors the Stage 3 treatment `commands/build.md`
  already got. The other six lifecycle commands (`task`, `plan`, `creative`,
  `verify`, `reflect`, `uat`) each map to exactly one opaque graph node, so
  their internal step numbering restates no graph fact and was left alone —
  Phase 26 (prose polish) territory, not a Stage 4 defect.

### Fixed

- **`scripts/lib/graph-validate.awk` G13's command-name regex** rejected
  `sparkle:c4` outright (`^sparkle:[a-z][a-z-]*$` has no digit class) — no
  `command:` field before this stage contained a digit. Fixed to
  `^sparkle:[a-z][a-z0-9-]*$`.

## [4.25.0] - 2026-08-18

ROADMAP.md Phase 20 — `make.build` was one opaque `work` node covering all of
`/sparkle:build`'s Steps 0.5–11; the batch-test loop's iteration budget, Step
7's three independent fix budgets, and Step 8's review budget all lived as
scattered prose, with no check for a fix loop retrying past the point where a
"different" attempt stopped being informed by the last one. This stage gives
`make` node granularity below the phase level, proves loops-as-declarations
against the hardest real case in the design, and tightens every retry budget
to pair with a real circuit breaker instead of relying on the ceiling alone.

### Added

- **11 new `make`-lane nodes** in `graph/workflow-graph.yaml`:
  `make.batch-each` (Step 6's per-batch loop, budget 3, matching
  `build-batch-test-agent.md`'s `MAX_ITERATIONS`), `make.integration-fix-each`
  (Step 7's tests+build+lint, bundled into one loop rather than three —
  mirroring how `prove.verify-gate` already bundles the same three checks at
  the outer lane — budget 2), and `make.review-gate`/`make.review-fix-each`
  (Step 8's review and its fix loop, budget 2, named per the design doc's own
  §4 table). `make.build`'s `next` now leads into this chain instead of
  straight to `make.phase-gate`. `agents/build-orchestrator-agent.md`'s State
  Tracking Requirements and Recovery Ladder sections, and
  `context/build-steps/step6/7/8-*.md`, cross-reference the new node ids.
- **`scripts/investigation-guard.sh` I8 (same-failure)** — a fix loop's
  iteration logs already carry a `Reproduction:` command per the Iron Law
  record; I8 compares it across consecutive iterations of the same loop and
  fails when a `Fix Applied: yes` iteration is immediately followed by the
  identical `Reproduction:` failing again. Two logs can each individually
  pass I1–I7 (a real root cause, a real falsifying observation, a real fix)
  and still be exactly the guess-and-check the Iron Law exists to end — an
  attempt that is "different" only in its prose, not in what it predicts, is
  not informed by the failure it claims to fix. `context/iron-law.md` gains
  the same signal in prose (recognising it yourself, mid-iteration, is the
  point; the script is the backstop for when that's missed), and
  `agents/build-batch-test-agent.md`'s loop checks it explicitly before
  investigating a new iteration. An I8 finding means escalate immediately —
  `context/build-steps/step6-test-execution.md` and
  `step7-integration-verification.md` now distinguish it from an I1–I7
  finding, which still gets one re-dispatch first.
- **`docs/workflow-graph-design.md` §9d** — the as-built record: the
  structural (not declared) loop back-edge inference the validator actually
  uses, the Step-7 bundling decision, the deliberate `next`/`on_fail`
  asymmetry between `make.review-gate` and the other two gates, and why the
  Recovery Ladder stays prose rather than becoming a node (it needs a
  "return to caller" edge no static graph has, since it can fire from any of
  the new dispatch points and must resume the specific one that lost its
  artifact — a genuine, evidence-backed result from stress-testing the schema,
  not a shortfall).

### Changed

- **Retry budgets lowered** — `make.batch-each` 5→3, `make.integration-fix-each`
  and `make.review-fix-each` 3→2 (graph, `build-batch-test-agent.md`, and the
  matching `context/build-steps/step6/7/8-*.md` prose). A wide ceiling is
  exactly how repeated guessing gets mistaken for progress; the lower numbers
  bound the cost of whatever I8 doesn't catch, they don't replace it.
- `tests/scripts/provenance-validator.test.sh`,
  `tests/scripts/workflow-position.test.sh`, and
  `tests/hooks/workflow-transition-guard.test.sh` — their fixture itineraries
  and ledger walks now route through the new chain; new coverage confirms
  `hooks/workflow-transition-guard.sh` picks up a newly graph-attributed agent
  (`build-batch-test-agent`) automatically, with no second list to update.
- `tests/scripts/investigation-guard.test.sh` — 8 new I8 cases.

## [4.24.0] - 2026-08-18

ROADMAP.md Phase 16 — the C4 Ubiquitous Language glossary existed and was
deliberately non-blocking; enforcement was switched off in three places
(`plan.md`/`task.md`'s Glossary Loader is correctly soft, but
`build-code-reviewer-agent.md` hardcoded naming drift to severity `info` and
"never blocking," with no config to change it). This phase gives the
existing glossary teeth without building a second one.

### Added

- **`scripts/glossary-lint.sh`** — deterministic (Tier 0, exit 0/1/2, no
  override flag) check of changed files' identifiers and doc terminology
  against `.sparkle/c4/c4-glossary.md`'s own tables. Two finding classes:
  `RENAME` (a known non-canonical variant of an already-canonicalized term)
  and `AMBIGUOUS` (a term inside an unratified cluster — never fails,
  regardless of policy, since there is no ratified canonical yet to
  enforce). Bounded-context surface forms and Local Implementation
  Identifiers are read into an exemption set that always wins, so a term
  the glossary already marked locally legitimate is never flattened into
  the global RENAME list. Deliberately does not attempt open-set detection
  of a genuinely new term — that stays where it already happens, the
  existing `NEW_TERMS_INTRODUCED:` flow in `plan.md`/`task.md`. 34 test
  cases (`tests/scripts/glossary-lint.test.sh`), synthetic glossary
  fixture.
- **`scripts/glossary-hash.sh`** — the one canonical `terms_input_hash`
  computation (sha-256 of every `c4-code-*.md` `## Terms` section +
  `c4-component-*.md` `## Glossary (Bounded Context)` section, sorted by
  tracked path). `agents/c4-glossary-aggregator-agent.md` no longer
  computes this value itself (it has no Bash tool, and widening a Haiku
  mechanical-merge agent's tool grant just to run one script would be its
  own scope-creep problem) — the `/sparkle:c4` orchestrator now runs the
  script pre-dispatch and hands the value in. `/sparkle:doctor`'s new
  **C14: Glossary staleness** runs the identical script and compares
  against the recorded hash, so the two sides cannot independently drift
  into different algorithms. 10 test cases
  (`tests/scripts/glossary-hash.test.sh`).
- **`/sparkle:doctor` C14: Glossary staleness** (`commands/doctor.md`) —
  skips silently when no glossary exists yet (correct, per the existing
  "Soft — Skippable" convention); reports YELLOW when one exists but no
  longer reflects the source, with a `/sparkle:c4 --refresh-from glossary`
  fix.
- **`glossary_enforcement` config key** (`templates/sparkle-config-template.md`
  § Glossary) — `off` \| `warn` \| `block`, default `warn`.

### Changed

- **`agents/build-code-reviewer-agent.md`** — new Step 0.5 runs
  `glossary-lint.sh` before the agent's own naming judgment and translates
  its findings into the `naming` review category per `glossary_enforcement`:
  `RENAME` findings are `info` under `warn`, **BLOCKING** under `block`;
  `AMBIGUOUS` findings are always `info`. Replaces the hardcoded "Do NOT
  treat naming drift as a blocking issue... severity `info`" /
  "informational, never blocking" text (`:53`, `:381` as of the item that
  named them) with the policy-driven version. The agent's own judgment
  (using the existing NAMING CONVENTIONS block) still supplements the
  script for drift it cannot tokenize (comment phrasing, doc terminology),
  always at severity `info`.
- **`commands/plan.md` / `commands/task.md`** — each Glossary Loader section
  now names itself as the ratification path the build-time check points
  at, so `NEW_TERMS_INTRODUCED:` reads as one mechanism with Step 0.5
  rather than two unrelated ones.

`bash tests/run.sh`: full shell suite green (44 new cases across the two new
scripts' test files), plus the pre-existing suite unaffected. One
pre-existing, environment-caused pytest failure in
`test_benchmark_compare.py` is unrelated (`python3 -m pytest` unavailable in
this container's subprocess; reproduces identically on the pre-change tree).
`scripts/reference-guard.sh` passes.

## [4.23.0] - 2026-08-18

ROADMAP.md Phase 11/13 leftovers — three small Phase 11 items (re-rank the
conditional-loading audit by exposure, audit cacheability under Opus 5's
lower cache-prefix floor, give `/sparkle:doctor` a real context-rightsizing
check) plus Phase 13's last named gap (smoke coverage for
`tools/context-status-line/*.sh`).

### Added

- **`/sparkle:doctor` C13: Context weight.** Flags a consumer project's root
  `CLAUDE.md` once it grows past 280 lines (3× the shipped template's
  ~93-line target) — YELLOW, pointing excess detail at
  `.sparkle/standards.md`/`architecture.md`. Reports (ℹ INFO, never
  blocking) any of the four ambient memory files
  (`product.md`/`standards.md`/`architecture.md`/`technology.md`) over
  20 KB, since size alone isn't a defect in a file meant to hold real
  content. Gives the `doctor` name real context-rightsizing teeth instead of
  leaving the collision with the context-engineering article's use of that
  name silently ambiguous.
- **`tests/tools/context-status-line/`** — 57 smoke cases across
  `status-helper.test.sh`, `context-poller.test.sh`, `install.test.sh`,
  closing Phase 13's last named gap. `status-helper.sh`'s PID-walk session
  match is exercised by registering the test file's own `$$` in a scratch
  `$HOME/.claude/sessions/*.json` and invoking via redirection rather than
  `$(...)` (command substitution inserts an extra subshell PID that would
  otherwise break the match). `context-poller.sh`'s one live dependency
  (`claude --resume <id> --fork-session --print`) is fixtured with a stub
  `claude` on a pinned `PATH`, covering the parse-success,
  dead-session-falls-back-to-plain-call, no-output, and
  unparseable-output paths, plus the deterministic bail/fresh-cache/
  held-lock/stale-lock branches. `install.sh` gets a scratch-`$HOME`
  install/uninstall/backup-merge round trip. No real Claude Code session
  is touched anywhere in the suite.

### Changed

- **Re-ranked Phase 11's conditional-loading audit by exposure** (byte size
  × distinct referencing files, not size alone), confirming
  `branch-routing.md` (#2) and `discovery.md` (#7) were legitimately
  under-ranked by the original size-only audit and `git-operations.md` (#9)
  close behind. The re-ranking's own methodology turned up two more bare
  (unscoped) load points the prior pass missed: `commands/task.md`'s
  References list cited all three files with no `§` section, and
  `context/branch-routing.md` itself cited `git-operations.md` bare — both
  now scoped to the specific sections each site actually uses.
- **Audited cacheability under Opus 5's lower minimum-cacheable-prefix**
  (512 tokens, down from 1,024 on Opus 4.8 per Anthropic's prompt-caching
  docs; Sonnet 5 is unchanged at 1,024). No code change: every dispatch's
  stable prefix already follows `context/cacheable-prompt-layout.md`'s
  stable-prefix-first ordering, so the lower floor is a free win wherever a
  prefix now clears it and a non-event where a prefix (like
  `build-batch-test-agent`'s, ~100-150 tokens) is too small for either
  floor.

### Fixed

- `benchmark/harness.py`'s `RunConfig.from_json` now resolves `plugin_dir`/
  `settings_file` against the repo root when given as a relative path.
  `config.example.json`'s own documented `"plugin_dir": "."` broke on the
  first live run — the `claude` subprocess runs with its cwd set to the
  scratch SUT dir, not wherever `config.json` was loaded from, so the
  relative path silently pointed at the wrong directory
  (`Error: Settings file not found: benchmark/settings.template.json`).

`bash tests/run.sh`: 1,051 shell assertions across 26 files + 101 pytest
cases, all green (one pre-existing, environment-caused pytest failure in
`test_benchmark_compare.py` is unrelated to this change — reproduces
identically on the pre-change tree). `scripts/reference-guard.sh` (494
references, 176 files) and `bash scripts/hello-world-check.sh` (mechanical
command→agent→worktree→commit→archive smoke check) both pass.

## [4.22.0] - 2026-08-17

ROADMAP.md Phase 14 — `skills/benchmark-compare/SKILL.md`, the only skill
Sparkle ships, pointed at `benchmark/harness.py`/`metrics.py`/`compare.py`,
none of which existed or ever had. It was the gate on all measurement:
Phases 15, 17, 20, 22, 25, 27 and Phase 11's single-rule test all rest on
numbers this harness would produce.

### Added

- **`benchmark/`** — `harness.py` (drives real `/sparkle:*` commands via
  headless `claude -p`/`--resume`, staged into a disposable scratch copy of
  a fixture and torn down after), `metrics.py` (parses the run into
  cost/turn/phase metrics from `usage` blocks, never model self-report),
  `compare.py` (baseline diff + a deterministic `--quality-gate`), and
  `smoke.py` (fast mechanical pass/fail check, no cost analysis).
- **`benchmark/fixtures/hello-world/`** — a pinned, deliberately trivial
  fixture (one function, two tests) the harness drives end to end. Replaces
  the original design's `ai-portal`/FEAT-013 anchor, which isn't reachable
  from this repo; the fixture's smallness also makes repeat runs cheap
  enough to actually resolve the ±25–35% single-run variance
  `docs/performance-optimization-2.0.md` Part 8 measured.
- **`scripts/hello-world-check.sh`** — local pre-PR mechanical check
  (`benchmark/smoke.py`), for confirming the command → agent → worktree →
  commit → PR-gate handoff chain still works before a PR touching
  `commands/`, `agents/`, or `context/`.
- **`tests/python/test_benchmark_{harness,metrics,compare}.py`** — 48 cases
  against synthetic transcript/harness-log fixtures, no live API calls in
  this pass.

### Changed

- `scripts/reference-guard.sh`'s `DECLARED_MISSING` — the `benchmark/`
  entry removed (it's real now); a new entry added for
  `benchmark/baselines/hello-world-` (no live run has produced one yet).
- **`harness.py` runs against a Claude subscription only — the Anthropic
  API is not a supported path.** `_check_subscription_auth()`
  unconditionally refuses to run if `ANTHROPIC_API_KEY`/
  `ANTHROPIC_AUTH_TOKEN` is present in the environment (no override flag,
  no config escape hatch), `--bare` is never passed to `claude`, and there
  is no `max_budget_usd`/`--max-budget-usd` anywhere (an
  API-billing-specific concept that doesn't apply here). `metrics.py`'s `$`
  figures are documented as a modeled comparison unit computed from token
  counts, not a real invoice line — nothing is billed per-token under
  subscription auth.

### Known gaps (tracked in `benchmark/README.md` and ROADMAP.md Phase 14)

- No live run has happened — this pass spent no API budget; the first real
  baseline is a follow-up.
- `metrics.py`'s `RATES` are placeholders, not verified current pricing.
- `turns_removed_per_dispatch` and `grounding_ratio` are documented `null`
  stubs (need a paired run and Phase 22's machinery, respectively).

## [4.21.0] - 2026-08-17

ROADMAP.md Phase 13 — the repo shipped 1,245 lines of shell/Python with zero
automated tests, and `templates/` + `hooks/` copy verbatim into consumer
projects, so a defect here escapes the repo and runs on someone else's
machine. Covers the two highest-value named targets: the largest, most
logic-dense script, and two of the four remaining shell scripts.

### Added

- **`tests/python/`, pytest-based, wired into `tests/run.sh` as a second step**
  behind the same `FILTER` argument the shell loop uses. `tests/python/conftest.py`
  puts `templates/` on `sys.path` so its scripts stay importable without becoming
  a package (`/sparkle:init` copies `templates/` verbatim into consumer projects).
  `.github/workflows/tests.yml` gained one `pip install pytest` step.
- **`tests/python/test_claude_transcript_to_md.py`** — 45 cases covering every
  pure function in `templates/claude_transcript_to_md.py` (505 lines): output
  trimming at and past the line-count boundary, all three task-slug regex
  patterns plus the bare-kebab-word negative case, tool-call/tool-result
  formatting, transcript parsing (including malformed-line and missing-file
  error events), turn-grouping (including the tool-result-with-no-open-turn
  edge case), Markdown generation, and home-path shortening. `get_repo_root`/
  `get_git_metadata` run against real throwaway git repos — no mocking,
  matching the convention `tests/lib/assert.sh` already sets for the shell
  suite.
- **`tests/hooks/auto-approve-plugin-reads.test.sh`** (7 cases) and
  **`tests/templates/claude_hook_session_end.test.sh`** (4 cases, including a
  real transcript through to a generated `.untracked/agent-logs/` log).

### Fixed

- **`hooks/auto-approve-plugin-reads.sh` auto-approved reads outside the
  plugin's own directory.** The path check (`"$PATH" == "$ROOT"*`) was a bare
  string prefix with no path-separator boundary, so a sibling directory like
  `/plugin/root-evil/secret` string-prefix-matched plugin root `/plugin/root`
  and got auto-approved. Found by the new test suite, not hypothetically —
  same class of bug as the `commit-guard.sh` regression Phase 13's own
  rationale cites. Fixed to require a `/` boundary or exact equality; a
  regression case pins it.

`bash tests/run.sh`: 1,042 shell assertions + 45 pytest cases, 23 files, all
green. `scripts/reference-guard.sh` (447 references, 157 files) passes.

## [4.20.0] - 2026-08-17

ROADMAP.md Phase 12 — `/sparkle:init` wrote ~55 allow entries into every project's
`.claude/settings.local.json`. Under `defaultMode: auto`, an allowlist is redundant
(auto already suppresses prompts); outside `auto`, the project opted into being asked,
and writing ~55 grants overrides that choice more than the prompts inconvenience it.
Deny is the part `auto` can't replace — evaluated first, it beats auto-approval — so it
stays.

### Changed

- **`/sparkle:init` no longer writes a `permissions.allow` array.** `context/init/permissions-setup.md`
  Step 3.3 now merges only the 7-entry deny list (`rm -rf`, `sudo`, `curl`, `wget`, `.env`,
  `.env.*`, `~/.ssh/**`) plus the `SessionEnd` hook, using the same strict-superset deep-merge
  mechanics as before.
- **Deleted `context/init/dev-tool-permissions.md`** (366 lines) — the ecosystem-detection
  step (Node/Python/Go/Rust/… manifest sniffing to generate per-ecosystem allow patterns) that
  populated the dropped allow list. `commands/init.md` no longer references a Step 3.4.
- **`/sparkle:init` Step 0 now asks about `permissions.defaultMode`** before running any bash:
  already `auto` → proceed; `permissions.disableAutoMode: true` (org forbids auto) → proceed,
  say plainly that operations will prompt; anything else → ask whether to set `defaultMode: auto`,
  and honor a "no" without silently writing an allowlist to route around it.
- **`Bash(bash -c *)` is gone** — it was one of the removed allow entries. Claude Code decomposes
  shell operators (`&&`, `||`, `;`, `|`, …) per subcommand and strips a fixed wrapper set, but
  `bash -c` was in neither list, so `bash -c "<anything>"` matched the rule as written with the
  inner command never decomposed — a plausible path around the `Bash(sudo *)` deny. No rule to
  exploit once the allow list is gone.
- `scripts/reference-guard.sh` (447 references, 156 files) passes.

## [4.19.6] - 2026-08-17

ROADMAP.md Phase 11's "give section-scoped references section-scoped reads" item.
`context/phase-gates.md` already showed the correct pattern (`Load: ... — execute the
Phase Gate: X section`); most `branch-routing.md`/`git-operations.md` citations already
named a `§` section, but a few discrete load points named the whole file with none.

### Changed

- **Scoped `context/entry-lane.md`'s `entry.branch-check` row** to `branch-routing.md`
  § Routing Table + § Auto-Branching Sequence — the two sections that step actually uses —
  instead of the bare file name. This is the front-door instance: every mutating command
  walks this row once per invocation, and `discovery.md`'s three entry-lane rows already
  carried this scoping while `branch-routing.md`'s did not.
- **Scoped the two remaining bare `git-operations.md` load points**: `commands/doctor.md`'s
  PR-CLI check now cites § Detect Git Provider, and `context/context-line.md`'s
  default-branch fallback now cites § Detect Default Branch.
- `scripts/reference-guard.sh` (448 references, 157 files) passes.

## [4.19.5] - 2026-08-16

ROADMAP.md Phase 11's "wire `output-token-discipline.md` into the agents it already names"
item — the convention existed and named its targets, but only 2 of 59 command/agent files
actually referenced it.

### Changed

- **Wired `context/output-token-discipline.md`** into its 13 named-but-not-loading targets:
  `build-git-setup-agent.md`, `build-documentation-agent.md`, `build-batch-test-agent.md`,
  `build-verifier-agent.md`, and all nine `c4-*` agents.
- **Reshaped `build-code-reviewer-agent.md`'s Observability and API review sections** to be
  omitted entirely when not applicable, instead of printed in full with every field set to
  `N/A` — the exact pattern output-token-discipline.md's rule 2 exists to forbid.

## [4.19.4] - 2026-08-16

ROADMAP.md Phase 11's per-language example dump and self-fighting metric, in
`agents/build-documentation-agent.md`.

### Changed

- **Deleted the 85-line per-language comment-syntax dump** (Python/JS/Go/Rust examples) from
  `agents/build-documentation-agent.md`, replaced with one line: follow the documentation
  convention already used in the file being edited. Also converted the file's decorative
  `┌─┐│└┘` principles box to a plain numbered list. File dropped from 780 to 739 lines.
- **Dropped the `Added [N] comments` count field** from the same agent's completion signal —
  it directly rewarded the behavior the agent's own "don't over-document" / "don't comment
  obvious code" principles forbid. Replaced with a one-line description of what was documented.

## [4.19.3] - 2026-08-16

ROADMAP.md Phase 11's "split the four files over 1,000 lines" item. Three of the four named
files had already dropped under 1,000 lines in earlier phases; only `commands/c4.md` (1,053
lines) still qualified.

### Changed

- **Extracted `commands/c4.md` Step 5** (Phase 3, Container Level — IaC globbing, master
  container dispatch, entity aggregation, glossary aggregation, per-container detail docs; 252
  lines) into new `context/c4-steps/step5-container.md`, following the same
  `context/build-steps/step*.md` progressive-disclosure pattern already used by
  `/sparkle:build`. `commands/c4.md` left with a `Read: ... — execute this section in full`
  pointer in its place. `commands/c4.md` is now 805 lines; all four files the item named are
  under 1,000.

## [4.19.2] - 2026-08-16

ROADMAP.md Phase 11's "delete the ASCII box art" item, re-scoped: the original audit's counts
(9,730 glyphs / 39 files) were generated under the `POSIX` locale, where `grep -P`'s Unicode
character classes silently degrade to byte-level matching, so every multi-byte UTF-8 sequence
false-matched as a box-drawing glyph. Re-run under `LC_ALL=C.utf8`, the real number is 1,296
glyphs across 44 files, and most of those are directory-tree/table-border diagrams that carry
real structural information, not decoration.

### Changed

- **Removed decorative full-rectangle box banners** (`╔═…═╗` / `║ … ║` / `╚═…═╝`) from
  `commands/init.md`, `commands/archive.md`, `commands/reflect.md`,
  `context/build-steps/step11-git-completion.md` (loaded on every build phase), and
  `context/archive/orphaned-files-cleanup.md`, replacing each with plain text (a markdown
  table where a banner embedded real tabular data). Directory-tree and table-border glyphs
  elsewhere in the repo were deliberately left alone — they carry real nesting/tabular
  information a markdown table wouldn't improve on.

## [4.19.1] - 2026-08-16

`templates/CLAUDE-template.md` ships into every consumer project and sits in context on every
turn of every session, whether or not Sparkle is being used that session. (ROADMAP.md Phase 11,
lossless half.)

### Changed

- **Cut `templates/CLAUDE-template.md` from 631 lines to 93.** Kept the memory-bank file map,
  the three git invariants, and the complexity routing table. Everything else — the full C4
  flag reference, UAT severity rubric, roadmap CLI table, observability env-var table,
  agent-rules frontmatter spec, and a 70-line Bash-usage lecture — was already duplicated in
  the command/agent/context file that owns it, so those sections were replaced with a "Where
  everything else lives" pointer table instead of restated.
- **Added `context/tool-usage-conventions.md`.** The Bash-usage lecture had no existing home
  outside the template, so it moved there lossless rather than being deleted, and is now
  referenced from `agents/build-orchestrator-agent.md`, `agents/build-tdd-agent.md`, and
  `agents/build-batch-test-agent.md` — the three heaviest bash users in the build pipeline.

## [4.19.0] - 2026-08-16

The reflection document's `### Technical Debt & Future Work` section was written by one file
and read by none — `git grep` found exactly one occurrence in the repo, the line that emits
it. Every reflection since v2 has produced structural observations that went nowhere. Phase 5
gave the section a destination (a roadmap item, the same one a futures-ledger threshold
crossing opens) and left the promotion itself to this phase. (ROADMAP.md Phase 10.)

### Added

- **`/sparkle:archive` Step 4C.6 — Promote Structural Observations.** Reads
  `### Technical Debt & Future Work` from the reflection document and routes what survives to
  `.sparkle/roadmap/<feat-slug>.md` at `status: proposed`, giving the section the promotion
  path `### Extractable Learnings` has had since v2. Four decisions worth recording:
  - **It runs after 4C.5 and depends on it having run.** The ledger measures *what* shipping
    cost the structure; the reflection says *why*. Ordering the promotion second is what lets
    both land in one roadmap item — when an observation covers a file a crossing already
    fired on, it is appended as that item's `## Why it matters` rather than opening a second
    item for the same problem. Two items for one problem is how a roadmap stops being read.
  - **The one judgment it makes is whether the item names a future cost.** "Reduces coupling"
    is a restatement of the code; "every new report type means editing this one 400-line file,
    so two people can't add reports without colliding" is a decision input. An item naming no
    cost is not promoted. This deliberately stays Tier 3 — no scanner can say what the next
    change will run into — but the test is narrow enough to be applied consistently: two
    reviewers can disagree about whether a cost is worth paying, not about whether a sentence
    names one.
  - **It reuses 4C.5's scan output and never re-derives it.** The step reads
    `/tmp/sparkle-scan-<slug>.txt` to attach a measurement when the observation names a file
    the scan knows, and promotes with no numbers when it doesn't. An unmeasurable observation
    is precisely what the section exists to carry; inventing a metric for it would be worse
    than having none.
  - **It cannot fail the archive**, matching 4C.5 — and for a stronger reason. These items are
    taste, and a blocking structure gate at the branch altitude would stall shipping on an
    opinion, which is what the no-override doctrine is *not* for. Gate the guardrails, advise
    the plan. Declined items are still reported in Step 8, so an observation going nowhere is
    visible rather than silent.

### Changed

- **`agents/reflection-agent.md`'s Technical Debt section now states a format and a bar.**
  A required `**[observation]** — [the future cost]` shape, a three-row smell-vs-cost table,
  and the fact that an item naming no cost is dropped at promotion — so a real concern written
  as a smell is a concern thrown away. It also now tells the agent to name a file and let the
  promotion step attach the measurement rather than counting lines itself.
- **`/sparkle:reflect` gained a sixth mandatory behavior, NO ROADMAP MUTATION**, alongside the
  existing NO RULE MUTATION. Reflection still writes nothing outside its own document; the
  promotion is `/sparkle:archive`'s. Its dispatch prompt, flow diagram, and completion
  checklist name the section for the first time.
- **`context/levels/level1-reflection.md` sets the expected answer to "None".** A one-file bug
  fix rarely reveals a missing seam, and without this the new promotion path turns filler into
  roadmap items at the level that produces the most archives.

### Fixed

- **`status: proposed` is now part of the documented feature-file vocabulary.** Phase 5 shipped
  4C.5 writing that value and never added it to `/sparkle:roadmap`'s status list
  (`planned | in_progress | complete`), so the only writer of a status was a command that had
  never heard of it. It now means *machine-suggested, unassessed* — carries no `complexity`
  because nothing evaluated one, displays in `view` as *(proposed — unassessed)* counted apart
  from the backlog, and is never named in the `Next likely:` breadcrumb. Found while wiring
  4C.6 to the same destination, which doubled the number of writers.

## [4.18.0] - 2026-08-16

`scripts/pr-body-guard.sh` has shipped with tests since 3.1.0, and nothing ran it. A gate
whose invocation is a documented suggestion is the same "documented but unenforced" state
it was built to replace. This wires it into both places it was always meant to run.
(ROADMAP.md Phase 1b, the two unblocked items.)

### Added

- **A `pr-body` CI workflow (`.github/workflows/pr-body.yml`).** Every PR against this
  repository now has its description checked by the guard. Four decisions worth recording:
  - **It listens for `edited`, which is not in the default trigger set**
    (`opened`/`synchronize`/`reopened`). Without it a body that fails the gate can only be
    re-checked by pushing a commit — so the remedy for a bad description would be a dummy
    commit, and a gate whose remedy is noise is a gate people route around. **Found by this
    workflow's own first run**, which failed correctly, was fixed in place, and then never
    re-checked.
  - **Its own file, not a job in `tests.yml`.** The two want different triggers — re-running
    the full suite on every description edit is waste — and a body failure and a test
    failure are different problems that should not share one red X.
  - **The body comes from the event payload (`github.event.pull_request.body`), not
    `gh pr view --json body`** as the roadmap item originally proposed. No token, no API
    call, and it works unchanged on fork PRs where `GITHUB_TOKEN` is read-only.
  - **It reaches the runner through `env:` and is quoted on use.** A PR body is
    attacker-controlled text — anyone who can open a PR writes it — and `${{ }}` inside a
    `run:` block splices its value into the script before bash ever parses it. Same class
    of bug as the PR-title shell injection fixed in Phase 2.
  - **`fetch-depth: 0`, and `ref:` deliberately left at its default.** B3 diffs against the
    base branch, and at depth 0 checkout fetches `+refs/heads/*:refs/remotes/origin/*`,
    which is what creates the `origin/<base>` the guard is handed. An earlier draft pinned
    `ref:` to the PR head SHA; that was dropped on review, because a fork PR's head commit
    is on no branch of this repository and the default merge-commit checkout is both
    fork-safe and a truer subject — it is the state GitHub would actually land.
- **Six cases pinning the shipped archive template against the guard**
  (`tests/scripts/pr-body-guard.test.sh`). The template is now a dependency of a
  no-override gate, so a shape regression halts every archive run rather than degrading
  quietly. All four mutants checked red: renaming `Intent`, renaming `Verification`,
  dropping `Where it deviated`, and reintroducing the literal breaking-change token.

### Changed

- **`/sparkle:archive` checks its PR body before publishing it** — Step 5A.3b in
  `context/archive/merge-and-pr.md` runs the guard and obeys the exit code. No
  `--skip-body-check`, no unchecked-publish path, and a missing script HALTs rather than
  falling through, matching how the missing-`gh` path already behaved.
- **The archive PR body moved to the § 1.2 shape, which the wiring forced.** 5A.3 was still
  composing the pre-Phase-1b body — `What this changes` / `Summary` / `Implementation
  Phases` / `Scope` / `Risk Class` / `Related Slugs` / `Test Results` / `Documentation` /
  `Technical Decisions`. That body has no `Intent`, `Story` or `Verification` heading, so
  **B1 fails it outright**: wiring the gate in without this would have gated `/sparkle:archive`
  into a permanent halt on a body the command itself wrote. It now composes `Intent` →
  `Where it deviated` (§ 2.1) → `Story` → `Verification`, and the retired `Risk Class`
  section is a `REVIEW: mutating change` line instead, per § 1.3's ban on header-line risk
  declarations.
- **`gh` publishes with `--body-file`, not `--body`.** The checked bytes and the published
  bytes are now the same file. Re-inlining the body into the `gh pr create` heredoc would
  have recreated the exact incident the guard was built for — a body published from the
  wrong file, "verified" by a character count.

### Notes

- **The gap that made this more than a two-line wiring change was invisible from the
  roadmap.** The item read as "make archive run the guard"; the finding was that the body
  archive generates and the body the guard checks had been two unrelated shapes since
  Phase 1b landed. Phase 1b restructured `context/pr-conventions.md` and wrote the guard,
  but nothing propagated the new shape into the one command that composes a body — the
  conventions file and its only in-repo consumer drifted for four days without a check
  between them. Worth assuming, when wiring a gate to a producer, that the producer was
  never updated to match the gate.
- **The gate's first live run failed, correctly, and on something outside the diff.** The
  publishing platform appended an attribution footer carrying a `claude.ai/code/session_`
  URL — exactly what § 1.6 forbids — and B2 blocked it. Two findings came out of that: the
  gate works end to end on a real PR, and an agent-authored body cannot be trusted to be
  what was composed, because the platform may append to it after the check has run. The
  read-back-and-compare step in `CLAUDE.md` is what caught it.
- **A B2 defect found the same way, and deliberately left unfixed.** The third live failure
  was on a description that *narrated* the footer incident and quoted the offending URL
  prefix inline — B2 is a bare substring match, so it fired on prose about a session link
  with no link in the body. B3 was narrowed to its bolded callout form for exactly this
  reason and carries a pinned regression; B2 never got the same treatment. Not patched
  here: narrowing a blocking check changes what it means, and "does B2 block links or block
  mentions?" is a real decision rather than an oversight. Filed under ROADMAP.md Phase 1b
  with the decision stated.
- **The template's own instructions had to stop spelling the breaking-change token
  literally.** It illustrated the bolded form inline, which B3 keys off — so every body
  generated from it would have claimed a breaking change and demanded a version bump. Same
  shape as the regression already pinned for incidental prose; found by the new template
  test, not by review.
- Full suite green at 978, up from 970.

## [4.17.0] - 2026-08-16

The last release left auto-build's remediation loop as a Blocked item needing a
defect-vs-spec-gap decision. The decision turned out to be already made, one agent upstream.

### Changed

- **auto-build's remediation loop routes Missing and Misunderstood findings differently, because they are different kinds of work.** `agents/auto-build-phase-reviewer-agent.md` has always emitted `MISSING:` and `MISUNDERSTOOD:` as separate lists; the auto-build orchestrator flattened them into one free-text `findings:` block, so the classification was **discarded rather than absent**. The `remediation:` block now carries both keys, and `agents/build-orchestrator-agent.md` routes them:
  - **`missing:` → build it.** Nothing was built, so there is no defect to diagnose. The plain TDD path applies and **no investigation record is expected** — `context/iron-law.md` explicitly does not cover absent code, and demanding a root cause for it produces a sentence written to satisfy a field.
  - **`misunderstood:` → diagnose it first.** Code exists and is wrong, which is debugging: the TDD Agent runs under the Iron Law and its records are gated by the Step 7 fix-loop gate. The root cause is a *misreading*, so the record names which reading was taken and what in the criterion permitted it.
- **Misunderstood findings halt at 2 remediation attempts; Missing keeps 3.** A comprehension failure is not a defect. Attempt 1 failing means the requirement was read wrong; attempt 2 failing means it is still read wrong after being told; a third cannot help, because the missing input is the author's intent and no investigation the agent runs can observe it. Auto-build is unattended, so a misread requirement compounds into every later phase and the cheapest place to stop is early. A phase carrying both lists is bounded by whichever budget it exhausts first.
- **The budget is a ceiling, not a target.** When the build-orchestrator returns `DECISION_NEEDED` for a criterion that genuinely admits both readings, the run halts then — on attempt 1 if that is when it arrives — rather than spending the remaining attempt to confirm what it was already told. Same discipline as the Step 7 gate; halt trigger 2 now says so.
- **The phase reviewer's boundary case is stated: a partially-implemented criterion is Misunderstood, not Missing.** Code exists and is wrong about the criterion. `Missing` is reserved for a criterion with no implementation at all. Deliberately written without mentioning the downstream budgets — a reviewer told that one label halts sooner has a reason to avoid that label, and the classification has to stay a judgment about the diff.

### Notes

- **The Blocked item this closes was filed on a wrong premise, and that is the transferable part.** It read as "someone must decide how a remediation attempt classifies its own findings" when the classification already existed upstream and was being thrown away in transit. Worth checking, before recording something as blocked on a decision, whether the artifact that decision would produce is already being produced by something else.
- **No script changed, so no new tests.** The whole change is routing and budgets across four agent files; `scripts/investigation-guard.sh` gates the Misunderstood half unmodified, which was the point of extracting `context/iron-law.md` in 4.16.0. Full suite still green at 970.
- **The 2-vs-3 split is reasoned, not measured** — same standing caveat as the rest of Phase 9. Nothing has run auto-build end to end (ROADMAP.md Phase 15), so the budgets rest on the argument above rather than on observed remediation outcomes.

## [4.16.0] - 2026-08-16

4.15.0 put the Iron Law into one of Sparkle's fix loops. Audited against the law's three
principles — *symptom fixes are failure*, *no guesswork*, *evidence first* — that pass covered
the first two in one loop and the third nowhere. This makes the discipline canonical, runs it
in both fix loops, and adds the missing principle. (ROADMAP.md Phase 9, extended past its own
scope.)

### Added

- **`context/iron-law.md` — the debugging discipline as one canonical file.** The four phases (reproduce → investigate → analyse the pattern → hypothesise and try to break it), the escalation signals, the iteration record, and the two anti-patterns a presence check cannot catch. 4.15.0 wrote this inline in `build-batch-test-agent.md`; a second consumer would have made it a behavioural fact with two sources that drift independently — the defect `docs/guiding-principles.md` Lens 1 calls worse than waste. Extracting it **shrank the batch agent from 250 to 220 lines while adding a field**.
- **I7 `reproduced` in `scripts/investigation-guard.sh` — a fix must record the narrowest command that re-triggers the failure.** This is "evidence first," the principle most easily satisfied on paper: a diagnosis with no reproduction behind it is exactly the shape a plausible guess takes. Checked independently of I2/I3 and pinned as such, because a record can satisfy both of those and still be a story. 55 assertions, mutation-checked nine ways.
- **The fix-loop investigation gate at build Step 7**, applying to every TDD-Agent re-dispatch there and in Step 8. The orchestrator runs the guard over `tdd-<phase>-iter-*.md`; **a return that changed source but carries no `Fix Loop Logs:` line is treated as a failure, not an absence** — otherwise the way to skip the record is to not write one.

### Changed

- **`agents/build-tdd-agent.md`'s fix loop is now an Iron Law loop.** It was three arrows of prose — *"analyze → identify root cause → apply the MINIMAL fix"* — with no falsifying observation, no record, and no check, and it is the path **Steps 7 and 8 both dispatch into**, so it likely ran more often than the loop 4.15.0 hardened. It now reads `iron-law.md` on re-entry only, so the normal RED→GREEN path pays nothing for it.
- **The law's scope is stated, and it excludes building something absent.** A missing acceptance criterion or a reviewer finding naming an unimplemented case is not debugging; demanding a root cause there produces a sentence written to satisfy a field, which teaches the loop that the record is a formality. Same carve-out for a failure whose cause arrives with it — a linter names the rule and the location, so reading it *is* the investigation.
- **Iteration budgets are ceilings, not targets** (Step 7). Escalate when the agent reports an Iron Law signal — the failure will not reproduce, hypotheses are exhausted, the cause is outside the phase's files — rather than spending the remaining attempts to reach the number.
- **`commands/verify.md`'s "Investigate and fix root cause"** now points at the discipline instead of asserting it, which is the difference between a rule and a reminder.

### Fixed

- **A stale citation introduced by 4.15.0.** `agents/build-orchestrator-agent.md`'s Recovery Ladder said its escalated re-dispatch *"mirrors the batch-test-agent sonnet→Opus escalation"* — an escalation that had just stopped firing on attempt count. The ladder now says why it is *not* Iron Law territory: a missing artifact is a lost file, not a defect, so attempt count is the right bound there and the wrong one in a fix loop.

### Notes

- **auto-build's remediation loop is deliberately not covered, and is now a Blocked roadmap item.** It re-dispatches on reviewer findings with a 3-attempt budget and no diagnosis contract — the same shape Phase 9 removed — but most of its findings are spec gaps rather than defects. It needs a Missing-vs-Misunderstood split before an investigation contract means anything; the phase reviewer may already produce that tag, in which case the work is carrying it through rather than deriving it again.
- **Still unmeasured.** Two fix loops now pay for a reproduction and an observation before each edit, expected to be repaid in iterations not spent. No benchmark exists to price it (ROADMAP.md Phase 14), so this remains a reasoned trade rather than a proven one.

## [4.15.0] - 2026-08-16

The batch-test agent used to observe a failure and then "Fix" it, with nothing in between and
one structural requirement on the next attempt — that it *differ* from the last one. That is
guess-and-check with a deduplication list. This makes a diagnosis the precondition for an edit,
and adds the check that reports when one was skipped. (ROADMAP.md Phase 9 — the Iron Law.)

### Added

- **`scripts/investigation-guard.sh` — I1–I6 over a batch's iteration logs, run by the build orchestrator at Step 6.** For every iteration that edited source, it requires a non-empty `Root Cause:` and `Falsifying Observation:`; a `Fix Applied: yes|no` declaration on every log (a missing one FAILS, so the silent path is a violation rather than an absence); no evasions (`N/A`, `TBD`, `see log`) in either field; and each `Hypotheses Eliminated` entry to name the observation that killed it. 45 assertions, mutation-checked six ways. **Tier 2, not Tier 0** — the model generates the diagnosis and the script verifies one *exists*; nothing here can tell whether a root cause is correct, only that a skipped investigation is visible.
  - **The record lives in the iteration log on disk, not in the Return Contract.** Phase 9 said "in the return contract," which reads naturally and cannot be gated: the contract is a string returned into the orchestrator's context, so checking it means asking the model to check the model. The agent already tees every iteration to `.sparkle/.test-logs/batch-<ID>-iter-<N>.md` for recovery, so the record rides that file and the guard takes a path like every other check in the repo.
  - **The orchestrator runs it, not the batch agent** — a gate the checked party runs on itself is not a gate, the same placement as `scripts/commit-guard.sh`. No override flag; being handed zero logs exits 2 rather than printing PASS.

### Changed

- **`agents/build-batch-test-agent.md` carries the Iron Law: no fix without a root cause first.** A new Step 3 (investigate) sits between observing a failure and editing anything, in four phases — root cause investigation → pattern analysis → hypothesis with a falsifying observation *made before the edit* → implementation. If the observation fires, the hypothesis is dead and no source file was touched.
- **`fixes_attempted` is now `hypotheses_eliminated`, and holds different things** — a hypothesis and the observation that killed it, not a summary of a patch. This is the edit that converts the loop: discarding a patch tells you one edit didn't work; discarding a hypothesis tells you where the defect is *not*, which is the only one of the two that narrows anything. Observation masking is what makes it load-bearing — once the raw output is dropped, this list is the entire record of where the agent has already looked.
- **Escalation keys on investigation difficulty, not attempt count.** "Escalate to Opus after iteration 3" is the right lever for a hard *diagnosis* and the wrong one for an undiagnosed failure. The signals are now: two hypotheses eliminated with no third surviving its observation (raise effort), or a root cause outside the agent's writable scope, or evidence it cannot obtain — the last two are not difficulty at all but the wrong agent holding the problem, and they escalate immediately rather than spending the remaining iterations.
- **The ESCALATE contract carries hypotheses instead of a fix history.** A list of edits that failed tells the next reader that five things didn't work; a list of eliminated causes tells them where not to look.
- **`Fix Applied: no` must OMIT the investigation fields, not fill them with "N/A"** (I5). A block that always renders trains the reader to skip the heading, including on the instance that carried a real diagnosis (`docs/guiding-principles.md` Lens 4). It also closes a hole: without it a fix can be logged as a non-fix while still carrying a record.

### Notes

- **Phase 23's "delete verification scaffolding" does not conflict with this, and the roadmap now says so in place.** Phase 23 deletes an instruction to confirm something the model just did; this adds an instruction to find something out *before* it acts, when there is no output to re-check. Where they touch — replacing the prose "address root cause not symptoms" with a script that checks the record — they agree, since that is Phase 23's own "the gate stays, the double-check goes."
- **This costs an extra pre-edit observation per failing iteration and is expected to pay for itself in iterations not spent, but that is judgment, not measurement.** No benchmark exists to price it (ROADMAP.md Phase 14), so it is recorded as a reasoned trade rather than a proven one — the same caution `docs/guiding-principles.md` Lens 2 principle 6 raises elsewhere.

## [4.14.0] - 2026-08-16

An unfilled placeholder and a deliberate decision used to render identically. This separates
them, and adds the check that reports the difference.

### Added

- **`scripts/placeholder-scan.sh` and `/sparkle:doctor` C12 — how much of a memory file is still its template.** Six agents read `product.md` as *ambient context* — `agents/spec-writer-agent.md:254` emits an `NFR implications` line into every spec from it, and `c4-context`, `spike-framing`, `uat-ux-walker` and the documentation agent all consult it — and **none of them reads an NFR group by name**. So an unfilled `**Uptime Target**: [SLA, e.g., 99.9%]` is worse than absent: it looks like data, and a reader cannot tell *"nobody assessed availability"* from *"availability has no requirement here"*. Those are opposite facts. `agents/c4-context-agent.md:73` already worked around this by hand for one file (*"If `product.md` ... contains template placeholders, note this"*); this is that workaround as a check, for all of them.
  - **It compares against the template rather than grepping for brackets**, which is what keeps it usable: a project's own prose may legitimately contain `[bracketed]` text or markdown links, and only an unedited template line is evidence that nobody has been here. 34 assertions, mutation-checked four ways.
  - **Advisory, and the first script-backed check in `/sparkle:doctor`.** It reports distance from a *starting point*, not a defect — a project legitimately leaves sections unfilled for a long time. No override flag, because there is nothing to override.

### Changed

- **Every NFR group in `templates/product-template.md` starts at `**Assessed**: no`, with its field exemplars commented out until someone has actually decided.** The visible NFR surface drops from 68 lines to 17, and — the point — **none of the 17 can be mistaken for a decision**. Filling a group in means setting `Assessed: yes`, uncommenting the fields, and deleting any field with no requirement, so *"no requirement"* and *"not yet decided"* stop looking alike too.
- **The Spec Writer is told what `Assessed: no` means** — write "not assessed" rather than inferring a target, because an invented threshold reads as a requirement and gets built to.
- **`/sparkle:init`'s list of files NOT to create is gone.** It named five v1 memory-bank files, twice, plus a third negative in another shape — while `memory-manifest.md`'s Drift Classification Rule already classifies any unknown `.sparkle/` path as STRAY under a heading that reads *"(general — do not special-case individual files)"*, and `doctor.md` C8 repeats *"never hard-code individual filenames"*. It was also already incomplete: five names against the eight v1 files this repo's history mentions, missing `projectbrief.md`, `techContext.md` and `systemPatterns.md` — precisely the ones a model carrying Memory Bank priors would reach for. Replaced with the principle, once: v2 has no state files because state is git, so a mutable registry under `.sparkle/` is a category error rather than a missing feature.

### Notes

- **The template grew 225 → 268 lines (+176 tokens per read) and that is the deliberate cost.** Moving exemplars into comments does not delete them, and this file is read repeatedly by six consumers. The trade taken: ~176 tokens against agents reading fabricated thresholds as requirements and the Spec Writer emitting them into specs. An earlier draft of the rationale comment cost twice that and was cut — the reasoning belongs here, not in a file agents load every time.
- **This is a behavioural change across six agents with no benchmark behind it.** Only the Spec Writer was updated explicitly; the other five simply stop seeing plausible-looking values. The expectation is that their output improves, but that is judgment, not measurement — the same caution `docs/guiding-principles.md` Lens 2 principle 6 raises about capability shipping ahead of evidence. Recorded as judgment rather than presented as proven.
- **Option A was considered and dropped: conditional NFR scaffolding.** There is no signal at init time — a greenfield project does not know whether it needs i18n or an RTO — so "conditional" collapses into interrogating the user during init, which is worse than the problem.

## [4.13.0] - 2026-08-16

A cohesion pass over the closed sets and the templates, following the Phase 8 port. The port
made one thing obvious: `canonical-taxonomy.md` called itself *"the single source of truth for
all token allow-lists enforced by the Sparkle framework"* while several allow-lists lived
elsewhere as prose, and the templates the vocabulary describes had drifted from it.

### Added

- **`taxonomy://TASK_SECTIONS` and rule T-009 (WARNING)** — the nine `##` sections a task file may carry. Phase 8 shipped a scope decision saying the `##` level "is not checked", justified by `## Task Description` / `## Implementation Roadmap` / `## Workflow Provenance` being in no allow-list. True, and the wrong conclusion: that argues for declaring the set, not for having none. Three of the nine are the parts of the retired `Execution State` block that were never position — `Guard & Recovery Log`, `Halt Record`, `Spike State` — and `Execution State` itself is FORBIDDEN in the set with its own hint, because "unknown section" is unhelpful for a block that was deliberately deleted.
- **`taxonomy://APPLICABILITY` and rule T-010 (WARNING)** — which Feature Type each token is legal in, as data. A token absent from the map is unconstrained, deliberately: `AC-ERROR`/`AC-ASYNC` are documented for both and `AC-NAV`/`AC-PERF` never had a stated restriction, so inventing one to make the list look complete would assert a rule nobody wrote. T-010 applies it to spec sub-headers — an NFR task carrying `### Invocation Method` describes something the task does not have.
- **Four closed sets that were closed in practice but declared nowhere** — `CREATIVE_PHASE_TYPE`, `SPIKE_VERDICT`, `UAT_SEVERITY`, `COMPLEXITY_LEVEL`. `CREATIVE_PHASE_TYPE` is the one that mattered: it existed in exactly one place, a placeholder line in `task-template.md`, and its value **selects which agent `/sparkle:creative` dispatches** — so a token outside the set is a routing failure, not a naming preference. It is declared with the agent each value routes to, making the mapping data rather than something a reader reconstructs. No enforcement yet; declaring makes each one a lookup instead of N copies, which is the prerequisite.
- **`.sparkle/standards.md` has a section in `build-documentation-agent.md`** — it was named in the agent's scope line and never given one.

### Changed

- **T-008 reads applicability instead of hardcoding it.** It carried its own copy of `AC-ENTRY`/`AC-HAPPY` — a rule enforcing a taxonomy fact while duplicating it, which is the drift this file family exists to prevent. **This makes the rule stricter in a way that can newly fail a previously-passing task file**: the reverse direction is now caught, so `AC-VERIFY` in an End-User feature is an ERROR where it used to pass silently, though the taxonomy has always called it NFR-only. Its hint is derived too, listing the prefixes actually legal in the file's Feature Type.
- **The applicability annotations are deleted from `AC_PREFIX` and `SPEC_SECTION_HEADERS`, not kept beside the new map.** Two sources for one fact is the defect being fixed; leaving the sentences in would have reproduced it.
- **`/sparkle:init` scaffolds all four root memory files from their templates.** Three were inline four-line stubs while `architecture-template.md` (124 lines), `standards-template.md` (143) and `technology-template.md` (107) sat unused — 374 lines of section scaffolding no project ever received. The stub gave `architecture.md` one heading, so every agent that later wrote to it arrived with no section vocabulary to conform to. The template paths are written in the form `reference-guard.sh` resolves, so deleting one now fails the guard.
- **The shipped `task-template.md` points at the closed sets it instantiates** — complexity, creative phase type — as comments at the field, rather than leaving the reader to discover that the bracketed alternatives are a closed set at all.

### Fixed

- **`canonical-taxonomy.md`'s extension procedure named a file that has never existed.** It told anyone adding an AC prefix to "amend this file AND the `week3-storyline.md` appendix", and `acceptance-criteria-requirements.md` repeated it as a hard requirement. There is no `week3-storyline.md` — not in the plugin, not in a consumer project, nowhere in this repo. The documented procedure for extending the closed set was impossible to complete. `reference-guard.sh` missed it because it resolves paths carrying a directory prefix, and a bare backticked filename matches nothing it scans.
- **`build-documentation-agent.md` rebuilt `architecture.md` from `standards-template.md`.** A missing `architecture.md` would have been recreated with Engineering Standards' headings — Guiding Principles, Testing Patterns, Test Execution Strategy — under a filename the manifest reserves for component structure. Worse than no repair path, because it produces a plausible-looking file nothing flags. It also explains why `architecture-template.md` had no consumer: its slot was taken by the wrong file. The agent's scope line named three root files while its opening sentence named two others; it names all four now.
- `base-standards-template.md` was missing from `CLAUDE.md`'s templates listing.

### Notes

- **One recommendation from this pass was investigated and NOT built: a `reference-guard.sh` check for bare-filename references**, which would have caught the `week3-storyline.md` ghost automatically. The data killed it. Bare backticked `*.md` references resolve nowhere on disk in ~40 distinct cases, and nearly all are legitimate — consumer-project artifacts (`standards.md` ×52, `product.md` ×48), C4 outputs, UAT config. Worse, `commands/init.md` names `tasks.md`, `progress.md` and `learning-log.md` in **negative** instructions ("Do NOT create these — v2 has no mutable registry files"), and no guard can distinguish "referenced because it should exist" from "referenced because it must not". The check would need a skip list larger than its findings, which is the shape `DECLARED_MISSING` is explicitly written not to become. `week3-storyline.md` was the only true ghost; it was fixed by hand.
- **A memory-file section linter was considered and deliberately deferred.** Task files are authored by one agent against one spec; memory files are edited by humans, the documentation agent, and `/sparkle:c4` across a project's whole life. A closed set there needs a section manifest to exist and settle first, or it becomes a gate that fires on legitimate human edits — the fires-constantly-so-it-gets-disabled failure the graph phases hit twice.

## [4.12.0] - 2026-08-16

### Added

- **The taxonomy linter is a script — the clearest Tier-0-implemented-as-Tier-3 case in the repo, and it gated the build** (ROADMAP.md Phase 8). `context/taxonomy-linter.md:9` said it outright: *"The linter is a structured reading protocol, not a Bash script."* 274 lines of rules an agent loaded into context and applied by eye, with an ERROR verdict blocking `/sparkle:build`. Every one of T-001…T-008 is closed-set membership, field presence, or a regex capture — two competent reviewers would always agree on all eight, which is the placement test for a check nobody had written yet.
  - **`scripts/taxonomy-lint.sh`** — all eight rules, exit 0 (PASS / PASS WITH WARNINGS) / 1 (FAIL) / 2 (unreadable allow-lists). The violation output schema and the ERROR/WARNING severity split are preserved verbatim, so downstream consumers are unaffected. No override flag; **exit 2 blocks exactly as exit 1 does**, because a linter that could not read its own allow-lists has not found the file clean, it has failed to look.
  - **`scripts/lib/taxonomy-sets.sh`** — one reader for `canonical-taxonomy.md`'s closed sets, shared with `scripts/critique-paste-guard.sh`. The closed sets stay in the document, editable per project, including the `PROJECT EXTENSIONS` block; neither script holds a second copy. Callers name the sets they actually consult, so the paste guard is not failed by a set it never reads.
  - **121 assertions across 56 cases in `tests/scripts/taxonomy-lint.test.sh`**, every rule pinned in both directions — one case that fires it and one that must not — because a linter that only ever says FAIL is as useless as one that only ever says PASS, and only the pair tells them apart. Mutation-checked six ways.

### Changed

- **`context/taxonomy-linter.md` is now the contract, not the ruleset**: what the script checks, the output schema, the exit codes, and the invocation table. The how-to-apply-each-rule prose is deleted — it existed only because a model was executing the rules. 274 lines → 125.
- **The four invocation points run the script and obey the exit code** — `/sparkle:plan` § 3.2a, `/sparkle:verify --taxonomy`, the `context/phase-gates.md` build gate, and `/sparkle:brainstorm` § G.1, **which the phase's own list of four had missed**. The phase-gate call materializes the branch-tip file first (`git show <branch>:… > tmp`), since the script takes a path and not a git ref. The critique-paste guard was listed as a fifth callsite to convert but had already been a script since Phase 2; the real work there was making it share this one's reader.
- **`templates/task-template.md` now has the shape the rules describe**, and this is the finding that mattered most. Its ACs were one-line list items (`- AC-ENTRY-1: …`) under a section named `## User Journey Definition`, so on any file built from it **T-001, T-003, T-004 and T-006 matched nothing at all** — no `#### AC-*` block for a Priority rule to inspect, no `## Specification` for a header rule to scope to. The prose linter had been reporting those files clean for the only reason a reading protocol ever can: it found nothing to read. The template now carries `## Specification`, `### Verification Method` with all four required fields (it shipped with three — `Verification frequency` was missing), and `#### AC-*` blocks with Priority and Given/When/Then. Two tests pin the teeth rather than the greenness: deleting a Priority line from a template-derived file must FAIL, and against the old template that deletion is a no-op that stays green.
- **`scripts/critique-paste-guard.sh` no longer disagrees with the gate about the same token.** It trimmed trailing `(...)` annotations off the *document* side as well as the taxonomy side, so `NFR/Infrastructure (analytical deliverable)` — the exact string `taxonomy://FEATURE_TYPE` names as forbidden — passed the paste scan while failing T-002. The document side now gets a whitespace-only trim. Its AC scan also widened from `AC-[A-Z]+` to `AC-[A-Z0-9]+`, so the `AC-D3` case in the taxonomy's own forbidden table is caught rather than read as canonical.

### Notes

- **`Feature Type` does not gain a third value — decided, not skipped.** The phase bundled the question and it is answered no, for now: nothing queries `Feature Type` today, so a third value adds a token whose only consumer does not exist yet, while touching the template, the taxonomy, the spec writer, and the NFR-branching in T-005/T-008. The port changes the economics of deferring — adding a value is now a data edit plus one rule branch rather than a rewrite of 274 lines of prose — so the cost of waiting fell and the cost of guessing wrong did not. Revisit when something actually reads the field: the first query that wants to size structural debt is the trigger.
- **Five scope decisions are recorded in `context/taxonomy-linter.md` because the prose was ambiguous and code cannot be.** Two sources disagreed and had to be reconciled on the record: `canonical-taxonomy.md:41` gives T-001's pattern as `^AC-([A-Z]+)-\d+:` while the linter gave `^#### AC-([A-Z0-9]+)-\d+:` (different anchor, different character class), and the linter called `AC-NAV`/`AC-PERF` extension-gated while the taxonomy lists them as allowed outright. The closed set wins on the second, because it is what both scripts read and they must not diverge. T-006's own scope text — "every `## ` and `### ` heading inside the `## Specification` section (up to the next `## ` heading)" — is incoherent as literally written, and `##` headings are now explicitly not checked: a task file legitimately carries `## Task Description` and `## Workflow Provenance`.
- **A malformed `Feature Type` still classifies the task.** `NFR/Infrastructure (analytical deliverable)` is a T-002 violation *and* an NFR task, so T-005 and T-008 report in the same run. Equality matching hid them until the parenthetical was fixed, turning one lint into three sequential ones.
- **An unrelated pre-existing test failure is fixed here**, because a red suite makes every other case in it unprovable: `tests/scripts/futures-ledger.test.sh` hardcoded `2026-08-15` in a row that `futures-ledger.sh` stamps with `date -u`. It passed on the day it was written and failed every day after.

## [4.11.0] - 2026-08-15

### Added

- **The `entry` lane — the prologue every command restated is now nine nodes, authored once** (ROADMAP.md Phase 7, Stage 2 of `docs/workflow-graph-design.md`). `commands/creative.md` alone ran `Step 0.01 → 0.02 → 0.03 → 0.05 → 0.1 → 0.5` before doing any work, and eleven other files did roughly the same five things under their own numbering. That is now `entry.context-check → discovery-check → clean-tree-check → slug-check → sync-check → branch-check → phase-gate → rules-check → dispatch-fork`, plus `entry.halt-end` where a failed precondition stops the run.
  - **`context/entry-lane.md`** — the chain in words, and the only copy. Each command's own file keeps what is true of *that* command and not the others: which guards it skips and why, its argument shape, which `phase-gates.md` section its gate executes, and the lifecycle node it enters.
  - **`skip_when` on every guard in the lane**, which is the point of it rather than a decoration. A command could not previously prove the prologue was redundant, so it ran all of it every time. A skip is still a **ledger entry** carrying the condition — the validator rejects a skip whose condition is not the one the graph declares, and rejects a skip on a node that declares none. *"The guard ran and passed"* and *"the guard never ran"* must not look the same afterwards.

### Changed

- **Resumption stopped being a step.** Every "Step 0.1: Check for Interrupted <X> (RESUMPTION LOGIC)" decision tree is deleted — from `plan`, `creative`, `reflect`, `uat`, `build-orchestrator-agent` and `auto-build-orchestrator-agent`. An entry with `entered` and no `completed` **is** the interruption, re-entering that node **is** the resumption, and the transition check enforces it by refusing to enter anything else while one is open. There is nothing to interpret and no `Can Resume` flag to keep true.
- **The `Execution State` block is deleted, not deprecated.** Phase 6 marked it SUPERSEDED and left the fields because ~11 files still wrote `Build Status` / `Completed Steps` / `PLANNING_COMPLETE` by string match; all of those writes are gone, along with the block in `templates/task-template.md`. Two things living in there turned out not to be position at all, and got their own homes rather than being deleted with it: the build's **`## Guard & Recovery Log`** (an *observed* signal, which is the kind Phase 22 needs) and auto-build's **`## Halt Record`** (the *why* — the open ledger entry is the *where*). `/sparkle:spike`'s block was renamed **`## Spike State`**: it tracked spike phases and never tracked workflow position.
- **The backstop hook now enforces the design's actual bypass signal** — *no node is open, so nothing authorised this* — **on `.sparkle/` writes and graph-attributed agent dispatches. Not on `git commit`, and that is a finding rather than an omission.** `PreToolUse` fires *before* the tool runs, which is exactly what makes the check decidable on a write and undecidable on a commit: the Edit that *closes* a node still sees it open and passes correctly, but the **commit of that same closure** sees it closed with nothing else open — and that is how every command ends as it hands off to the next one (`/sparkle:build` closes `make.build`, `/sparkle:archive` closes `land.pr`). Nothing in the file tells that hand-off commit apart from a real bypass, so enforcing it would have fired on the last commit of every phase of every task. Commits keep the ledger-validates check, which is always meaningful. Note that this is a `PreToolUse` hook either way, so it fires on the agent's tool calls and never on a human typing `git commit` in a terminal.
- **`/sparkle:uat`'s status vocabulary is retired, because the node was the wrong kind.** A run with Required findings means the journey does not work — a build problem — but a `work` node has no failure edge, so a failed run had nowhere legal to go. `prove.uat` is now **`prove.uat-gate`** with `on_fail: make.phase-each`, and the recorded edge says exactly what `UAT_PASS` / `UAT_FAIL` / `BUILD_COMPLETE` said, in a form `/sparkle:go` can read. Stage 1 did not catch this because nothing was entering nodes, so no edge was ever taken.
- **`context/phase-gates.md`'s task-readiness checks ask the ledger instead of matching a status string.** The `/sparkle:reflect` and `/sparkle:uat` gates now run `provenance-validator.sh --can-enter <node>` and print the validator's own refusal, which names where the item actually is. Every gate's `**Execute after**: Step 0.x` pointer became `**Runs at**: entry.phase-gate` — those step numbers no longer exist.

### Notes

- **The ledger had to learn that the entry lane is per-invocation, and this is the change worth understanding.** A work item walks `entry.*` once per *command*, not once per item, so a ledger is a series of **segments** rather than one path. Three checks moved: adjacency judges a lifecycle node against the last **non-entry** node (without this, the second command run against any item would fail its own validator); a declared entry point may **always** be entered (that is what lets the next command start); and conformance **ignores** the lane (the itinerary is a template of the *lifecycle* path — the prologue is neither optional nor a planning decision). The hole those last two could open is closed by `entry.dispatch-fork` having to hand off along an edge that is legal from where the item actually is, and a test pins that arm using a hand-off that is *both* a declared fork branch *and* an itinerary node, so nothing else can catch it.
- **Reachability now counts a gate's failure edge as an arrival.** `entry.halt-end` is where a failed precondition stops the run and nothing on the happy path leads there; walking forward edges only, the validator called it dead. Taken literally, the old rule would force every failure edge to point somewhere the happy path also goes — which is not what a halt is. Two tests pin it: the shipped graph passes, and rerouting the failure edge makes the node unreachable again.
- **An `end` node may be followed by a fresh entry point.** Halting on a failed precondition stops the *invocation*, not the work item — the next attempt starts a new segment. `--require-complete` still only accepts an `end` the itinerary committed to, so an item cannot declare itself finished by failing its own precondition check.
- **This is the second stage running to find the same failure mode by testing rather than reasoning.** Phase 6 discovered that enforcing *no node is open* blocked every commit, and narrowed the hook. Phase 7 turned it on and found the narrower version still blocks every command's hand-off commit. Both times the fix was to scope to where the signal is decidable rather than to add an override, and both times the residue is pinned by a test that asserts the exemption *as* an exemption — so it shows up in a diff if anyone widens it.
- **The measured deletion is net −920 lines, against a headline figure of 1,552.** The gap is worth recording rather than rounding away: some of the 1,552 was argument parsing and slug resolution that is genuinely per-command and stayed, and the reference blocks replacing the prose are not free. The deletion is real and the single-source property is the actual payoff; the estimate was optimistic.
- **`/sparkle:c4`, `:init`, `:doctor`, `:roadmap`, `:brainstorm`, `:spike`, `:rules-index`, `:ux-ingest` and `:uat-init` honour the entry-lane contract but record no provenance** — the `map` and `ops` lanes are unmodelled until Stage 4, so there is no node for them to enter. They are absent from `entry.dispatch-fork` rather than routed at a placeholder: a branch pointing at nothing real is the hand-maintained fiction the graph exists to delete.
- **Design §10's "does `entry` stay one path?" is settled: yes, one path, subset by `skip_when`.** The guards are genuinely shared; what varies is which are *redundant on this invocation*. A second entry point would duplicate the chain to encode a fact the first can already carry.

## [4.10.0] - 2026-08-15

### Added

- **The workflow graph — sparkle's own workflow is now data with a validator instead of numbered steps in 19 files** (ROADMAP.md Phase 6, Stage 1 of `docs/workflow-graph-design.md`). The workflow was 73 distinct step labels across 19 command files, including **ten different ways to say "before step 1"** (`0`, `0.0`, `0.01`, `0.02`, `0.03`, `0.05`, `0.1`, `0.2`, `0.3`, `0.5`), because each new precondition was wedged in front of the last. A step number told a reader *when someone added it*, never *what it was* — and an agent cannot skip what it cannot classify.
  - **`graph/workflow-graph.yaml`** — the lifecycle spine at command granularity: 18 nodes across `shape → make → prove → learn → land`. Every node declares its `kind` (`guard`/`fork`/`work`/`gate`/`loop`/`end`) and a `does` line written as a road sign — present tense, addressed to whoever is about to do the work, meant to be read aloud when it fires. Ids are `<lane>.<name><kind-suffix>`, so `Step 0.2: Phase Gate (MANDATORY)` becomes `entry.phase-gate` and position carries lane, purpose, and place in one value.
  - **`scripts/graph-validator.sh`** (G1–G13) — targets resolve, no unreachable nodes, no undeclared cycles, the id suffix agrees with `kind`, **every loop declares both `until` and `budget`**, every gate declares its failure edge, and **every fork/gate/loop names the input class that decides it**. It runs in `tests/run.sh`, so a malformed graph fails CI rather than failing someone mid-run.
  - **`scripts/provenance-validator.sh`** (P1–P11) — adjacency, justified skip, completeness, conformance to the committed itinerary, loop ceilings, and deviation approval, against a work item's ledger. `--can-enter <node>` is the **primary enforcement**: a node cannot be entered unless the itinerary permits it next, so writing the provenance entry *is* the gate and it fails closed.
  - **`scripts/workflow-position.sh`** — the GPS query, answering the design's four acceptance-criteria questions: where am I, what's next, what's left (no prior equivalent existed), and where do I go back to.
  - **`hooks/workflow-transition-guard.sh`** — a `PreToolUse` backstop on `git commit`, `.sparkle/` writes, and graph-attributed agent dispatches. The hook catches the **bypass**; the transition check catches the **deviation**. At Stage 1 it blocks one thing — a work item whose ledger does not validate — and **not** the design's full *no node is open* signal; see the note below.
  - **`context/workflow-graph.md`** — the one contract commands reference instead of restating.
  - 178 assertions across 106 cases in four test files. No override flag on any of it.

### Changed

- **`/sparkle:go`'s five-row routing table is deleted, not updated — it is a graph query now.** The table's own footnote admitted the defect: *"If a future command changes a status token, update this table in lockstep."* That is a hand-maintained mirror of machine-readable truth, and it is why guidance could only ever be command-granular — the table could say "run `/sparkle:build`" but never "you are 6 of 16, next is the phase gate". Navigation lived in **three** hand-synced places (the table, `Execution State` prose, and `Phase X/Y` in the context line), none derived from the others; all three now come from the graph.
- **Position is a node id, not a status token.** `context/context-line.md` renders `(make.phase-each 6/16)` derived from `scripts/workflow-position.sh` rather than parsing `Phase X/Y` out of prose, and the format string is corrected in the 16 command files that restate it. `templates/task-template.md` ships a `## Workflow Provenance` section and its `Execution State` section keeps only what the graph does not carry (which sub-agents are live), with a note not to reintroduce a phase counter.
- **`/sparkle:plan` emits the itinerary and confirms it at the plan-approval gate that already exists** — no new ceremony, because adoption is the scarce currency. The plan commits to a path *template*, not an unrolled sequence: it fixes the node set, the order, which optional nodes are in or out, and every loop's ceiling, but not how many times a loop body runs. A build whose first test run is flaky is not a deviation.

### Notes

- **What determinism does and does not claim.** The path is a pure function of the graph plus a recorded input at every fork — determinism is not "no branching", it is "every branch is explained by a recorded value". All four input classes are recorded (`human`, `observed`, `config`, `state`), not just the human one: recording only human decisions would mean a path that forked on a test failure could not be replayed, and *"the guard ran and passed"* and *"the guard never ran"* would both leave no trace. **But the graph guarantees the route, not the cargo** — the same path run twice produces different code, because the agents doing the work are not deterministic.
- **Interruption is visible for free**, as an entry with `entered` and no `completed`. That is the resumption signal, which is why nothing needs a "can resume" flag and why resumption stops needing to be a step anyone writes.
- **Deviation has three shapes and restart is not the default.** `amend` (a step was wrong), `replan` (the plan was wrong), `restart` (a replan with no salvage). Discarding six conformant phases of eight because phase seven needs a different approach destroys work that passed its gates. All three are human-approved and recorded, and the **lesson is captured in all three cases** — learning does not depend on throwing the work away. A `replan` is a learning event about the *planner*, pointing upstream at `/sparkle:plan` rather than at the code, and it fires mid-flight when the evidence is freshest; no feedback of that class existed anywhere in Sparkle, since reflection only fires after a task completes.
- **The observed error signals Phase 22 is waiting for are now recorded rather than discarded** — gate failures, budget exhaustion, skip violations, replans. All are observed rather than self-reported, which is precisely Phase 22's objection to `evidence_count` being incremented by a reflecting agent about itself.
- **Three of the design document's own statements were wrong or incomplete on contact, and were corrected in it rather than worked around** (`docs/workflow-graph-design.md` §9b): the schema needed three fields §3's table omitted (`decided_by` and `on_fail`, both already mandated by §7's validation list, plus `command` — without which deleting `go.md`'s table only moves the hand-maintenance into `go.md`'s prose); `next` is **required** on a `loop` rather than absent, since the exit edge is what makes "what's left" traversable; and a gate's failure edge is a **legal** cycle, which §7's flat "no cycles outside declared loop bodies" contradicted. The abandon clause is about the schema growing to express the spine — it did not; the spine needed nothing new.
- **The hook judges agent dispatches narrowly, on purpose.** Phase 6 required verifying that subagent tool calls reach `PreToolUse` before relying on the backstop; they do ([hooks reference](https://code.claude.com/docs/en/hooks)). But enforcing *every* dispatch would fire on `/sparkle:c4` and `/sparkle:doctor`, which legitimately run with no node open because the `map` and `ops` lanes are unmodelled at Stage 1 — the false-positive-on-the-hottest-path failure the design warns about, and the one that gets a hook disabled. So a dispatch is judged only when the graph itself names that agent in a node's `agent:` field, and coverage grows as later stages declare more. There is no second list to maintain.
- **Domain routing is now recorded as a considered non-goal, not a missing feature** (`commands/go.md`). Inference routes on git and workflow *state*, never on user *intent*; staged software workflows are not parallel domains the way support-agent categories are, so a deterministic state router is the correct shape. Written down so it is not re-discovered as a bug later.
- **The backstop hook enforces less than the design describes, and that was found by testing rather than reasoning.** The design's bypass signal is *no node is open, so nothing authorised this action*. Stage 1 models the graph but does not rewire the commands to enter nodes — only `/sparkle:plan` touches the ledger, to write the itinerary — so "no node is open" is true almost always. Run against a task file in template shape, the hook blocked an ordinary commit on a graph-tracked branch, which is precisely the fires-constantly-so-it-gets-disabled failure the design warns about and that this changelog entry would otherwise have claimed it avoided. It now blocks only a ledger that does not validate: always meaningful, no false positives. The open-node enforcement moved to Phase 7 alongside the commands that make it true, and is absent rather than shipped inert; three `KNOWN GAP` tests pin the current behaviour so the change is visible in a diff when it flips.
- **The `Execution State` status tokens are marked superseded, not deleted.** The ledger is the truth source for position, but ~11 commands and agents still write `Build Status` / `Completed Steps` / `PLANNING_COMPLETE` by string match, so `templates/task-template.md` keeps the fields with a SUPERSEDED note saying which one wins. Removing them is the same sweep as the prologue prose and is now an explicit Phase 7 item — a template without the fields while the commands still write them would be worse than either end.
- **Stage 1 deliberately stops short of the 1,552-line deletion.** Modelling `entry.*` and routing the 15 commands that share the prologue through it is Phase 7, gated on this stage proving the schema and the GPS contract. Staging was chosen for earliest navigation rather than cheapest first step — a stage that produced no working guidance would leave the central claim untested while cost accumulated.

## [4.9.0] - 2026-08-15

### Added

- **The futures ledger — sparkle now asks what shipping a task cost the structure, not only whether it works** (ROADMAP.md Phase 5). Every existing gate answers *does it work?*: TDD RED→GREEN, the test suite, build and lint, the commit guard, code review, the phase gates, UAT. None asked the other half of Kent Beck's features-vs-futures split, and the evidence was visible in the repo — `agents/reflection-agent.md` emitted a `### Technical Debt & Future Work` section that **nothing read**, while its sibling `### Extractable Learnings` fed `agent-rules/_learned/` and was referenced by a dozen files. Sparkle promoted behavioural learnings into reusable assets and dropped structural ones on the floor.
  - **`scripts/structure-scan.sh`** — deterministic, language-agnostic measurement of a repo: production files over a line limit, the largest file, the worst import count, test:source ratio, TODO markers, and a health score that is a headline *over* those components rather than a replacement for them (a composite that only ever moves down cannot tell you which dimension is drifting). Only tracked files are measured, so vendored trees and build output are excluded by construction rather than by a pattern list needing a new entry per ecosystem. ~0.2s on this repo. 51 tests.
  - **`scripts/futures-ledger.sh`** — appends one reading per archived task to `.sparkle/futures-ledger.md` and evaluates five leverage thresholds against the accumulated series: the large-file count rising between archives, a file reaching ~900 lines, imports on one file passing 15, health sliding 10+ points across 5 archives, and the same production file appearing in 3 consecutive archives. 55 tests, each threshold pinned from both sides — it fires when it should, and stays quiet when it should, because a threshold that cries wolf gets ignored and then deleted.
  - **`/sparkle:archive` Step 4C.5** runs both and routes the row as Core State alongside `archive/<slug>-archive.md`. `context/memory-manifest.md` and `templates/CLAUDE-template.md` list `futures-ledger.md` as canonical, so `/sparkle:doctor` does not classify it as STRAY drift.

### Changed

- **`agents/reflection-agent.md`'s `### Technical Debt & Future Work` section is now scoped to what a measurement cannot make.** It asked for technical debt in general, and nothing consumed the answer. It now asks for structural observations the ledger *cannot* see — a missing seam, a leaked abstraction, two features fighting over one place — on the grounds that repeating "this file is getting long" adds nothing once a script records file lengths every archive. Automating the promotion of these into roadmap items remains ROADMAP Phase 10; this gives that phase somewhere to promote to.

### Notes

- **Why the ledger is not a gate, and cannot become one by accident.** Both scripts exit 0 or 2 and never 1, and a test pins that a repo full of structural problems still exits 0. Structural drift is not a defect in the commit that carries it, and the first false positive to block an archive is the day the mechanism gets switched off — taking with it the only record that spans months. A threshold crossing opens a **roadmap item, not a task**: the point of a threshold is that it fires when the fix has *become* worth doing (splitting a file at 340 lines is churn; splitting it at 900, when four people are colliding in it, is leverage), so it belongs in front of a human at planning time rather than interrupting a build.
- **Test-file classification is back, and the distinction from the removed C2 check is deliberate.** `scripts/commit-guard.sh` stopped classifying files by type because that classification was being used as a *gate*, and a gate that misfires on a naming convention is worse than no gate. In the scanner it is advisory measurement: a misclassified file skews a ratio slightly and blocks nothing. Both scripts record this reasoning inline so the apparent inconsistency is not "fixed" later.
- **A threshold crossing currently files as `NFR/Infrastructure`, which is the closest available slot and not the right one.** `context/canonical-taxonomy.md` permits exactly two `Feature Type` values, so structural work files identically to "add rate limiting" — the observation that motivated this phase. Adding a value is a taxonomy change owned by Phase 8 (the taxonomy linter), and was not made here.

## [4.8.0] - 2026-08-15

### Added

- **`scripts/reference-guard.sh` — every path the plugin's prose points at must exist** (ROADMAP.md Phase 4). Sparkle's commands and agents navigate by prose: a step says "read `${CLAUDE_PLUGIN_ROOT}/context/foo.md"` and an agent reads it. A reference to a file that isn't there fails silently — the agent improvises, or writes a duplicate of something it had no reason to know existed. The guard resolves every `${CLAUDE_PLUGIN_ROOT}/...` reference and every backticked `scripts|hooks|templates|skills|agents|commands|benchmark/...` path across the live surface (378 references, 152 files), including glob forms like `agents/build-*.md`. It reads `skills/`, which the previous ad-hoc check did not — the omission this roadmap item named as the reason Phase 14's missing benchmark harness went unnoticed. `docs/`, `ROADMAP.md` and `CHANGELOG.md` are out of scope on purpose: naming paths that are gone or not yet built is what those files are for. 33 cases in `tests/scripts/reference-guard.test.sh`, mutation-checked eight ways. No override flag.
  - It carries a **`DECLARED_MISSING`** block for a path that is referenced and known not to exist — today, `benchmark/`, which the shipped `skills/benchmark-compare/SKILL.md` drives and which Phase 14 has never built. Each entry names the roadmap item that owns it, the references are reported on every run rather than hidden, and **the guard fails if a declared-missing path turns up on disk**, so the list cannot outlive the gap it describes. In-repo and reviewed with the diff — not the caller-supplied override the no-override convention forbids.

### Fixed

- **Two `${CLAUDE_PLUGIN_ROOT}/context/agents/` paths that have never resolved** (ROADMAP.md Phase 4) — agents live at `agents/`, not under `context/`. In `context/ecosystem-evaluation-guide.md` and `templates/CLAUDE-template.md`, the latter shipping into every consumer project. The new guard finds exactly these two and nothing else, which independently confirms the roadmap's claim that they were the only broken plugin-root paths.
- **`context/memory-manifest.md` omitted `agent-rules-index.md` and `agent-rules/`**, so `/sparkle:doctor` would classify a legitimate generated artifact as **STRAY** drift. The roadmap filed this as a naming contradiction — 26 references to `agent-rules-index.md` against a documented structure of `agent-rules/_learned/` — but the two are not in conflict: the index is a generated root file written by `/sparkle:rules-index` and read by every sub-agent via `context/agent-rules-loading.md`, and `_learned/` is a subdirectory of the directory it indexes. The references were right; the canonical structure was incomplete. Both it and `templates/CLAUDE-template.md` § Core Memory Files now list them.
- **Two more hardcoded `Co-Authored-By: Claude Sonnet 4` / `Sonnet 4.5` trailers** in `context/build-steps/step11-git-completion.md` and `context/git-operations.md` — different stale versions of the same claim, in templates that outlive any model generation and produce a permanent, wrong trailer once merged. Both now use the `<executing model name>` placeholder `commands/reflect.md` already used, with the note explaining why. An audit of `commands/`, `agents/`, `context/`, `templates/`, `skills/` and `hooks/` for other places a template guesses at runtime identity found none.
- **The `context/` structure block in `CLAUDE.md` and `AGENTS.md` was missing 16 files and 3 of its 4 subdirectories** (`build-steps/`, `init/`, `archive/`). This file loads every session and is the map agents navigate by; when it omits a third of the territory, an agent asked to add context has no reason to know `context/build-steps/step7-integration-verification.md` exists and writes a duplicate instead. Both blocks now list all 33 files and all 4 subdirectories, verified against disk in both directions — nothing listed that is absent, nothing present that is unlisted.
- **v1 vocabulary in `docs/`, which split three ways rather than one.** `sparkle-uat-spec.md` is a live spec for a shipped command, cited twice from `commands/ux-ingest.md`, and was simply wrong: 30 `TASK-XXX` identifiers and every command written `/sparkle-uat` rather than `/sparkle:uat`. Rewritten to slugs and the current invocation form, with the v1 `tasks.md` registry rows replaced by what actually carries that state. `comparison-sparkle.md` described Sparkle's memory to a reader using the v1 layout (`tasks.md`, `progress.md`, `projectbrief.md`, `roadmap.md`) and was rewritten to the v2 structure. `parallelization-redesign-v0.4.md` names those same v1 files **because it is the record of removing them**, so its prose is left intact and given a reading note — which also flags the one part of it that genuinely died, the `legacy_id` back-compat path Phase 0 deleted. `performance-optimization-2.0.md`'s `FEAT-013` is the identifier of a real benchmark run, not stale vocabulary, and was left alone. The `/sparkle-<cmd>` → `/sparkle:<cmd>` correction ran across all of `docs/` (210 occurrences): a doc teaching the wrong invocation syntax misdirects whether or not the command it names is hypothetical.

## [4.7.0] - 2026-08-15

### Added

- **`scripts/agent-registry-guard.sh` — a Tier 0 check that every agent file is a complete registration and every dispatch resolves to one** (ROADMAP.md Phase 3). Two failures, both silent at runtime rather than loud: an agent whose frontmatter `name` doesn't match its filename (so `sparkle:<file>` resolves to nothing and the dispatch falls back), and a command or agent dispatching a `sparkle:<name>` nobody declares. It also fails any dispatch prompt still pointing at a file under `agents/` — the per-dispatch read turn this phase removed. The roadmap asked for this as an ad-hoc script written during the agent rename that "caught nothing"; it is kept as a permanent check precisely because the failure mode is invisible to any test of an agent's own behaviour. No override flag, per `scripts/commit-guard.sh`. 39 cases in `tests/scripts/agent-registry-guard.test.sh` against throwaway `agents/`+`commands/` fixtures, plus one that asserts the shipped plugin is self-consistent.

### Changed

- **The 13 unregistered agents are registered agents** (ROADMAP.md Phase 3). The nine `c4-*` and four `uat-*` files carried no frontmatter at all, so each dispatched as `subagent_type: "general-purpose"` with a prompt instructing it to **read its own methodology from disk** — an extra round-trip on every dispatch, multiplied by directory count on a C4 run that dispatches once per source directory. They now carry `name`/`description`/`model`/`tools`, dispatch as `sparkle:<name>` from `commands/c4.md`, `commands/uat.md`, `commands/ux-ingest.md` and `agents/build-documentation-agent.md`, and the 15 methodology-pointer lines are deleted. Each agent's `model` records the tier its dispatch site was already passing, so the migration changes routing for nobody.
- **All 40 agents declare `tools:`.** Zero did before: Claude Code inherits every tool available to subagents when the field is absent ([Create custom subagents](https://code.claude.com/docs/en/sub-agents.md)), so a glossary merger, a doc writer and a git-setup agent all dispatched with the same unrestricted surface as the orchestrator dispatching them. The lists are grouped by what an agent actually does — reviewers get no `Write`/`Edit`/`Task`, document producers get no `Bash`, research lanes get the web but not the shell, and the two browser walkers are scoped to the `mcp__claude-in-chrome__*` toolset plus `Read`/`Write`/`Glob`. Two prose constraints are now real restrictions rather than requests: both orchestrators state "you never stop-and-wait for a human and never call `AskUserQuestion`", so `AskUserQuestion` is not in their lists.
- **`context/cacheable-prompt-layout.md` no longer tells dispatchers to open their prompt with a methodology pointer.** That line described the stable prefix as `Read your methodology from ${CLAUDE_PLUGIN_ROOT}/agents/<agent>.md` — the exact round-trip this phase removes, prescribed as a convention. The stable prefix is now the role line and output format; the methodology is the agent's system prompt.
- **`context/model-selection-strategy.md` drops the "the C4 and UAT agents cannot carry an effort setting at all" note**, which asserted a constraint this change removes, and its dispatch example now shows `subagent_type: "sparkle:<agent-name>"` rather than `general-purpose` + a pasted methodology.

### Fixed

- **`agents/build-documentation-agent.md` Step 8.4 dispatched `c4-verifier` as `general-purpose` with a methodology pointer.** Missed by every prose pass over this item because it is the one dispatch site that does not live in `commands/` — an agent dispatching an agent. `scripts/agent-registry-guard.sh` scans `agents/` as well as `commands/` for exactly this reason, and a test pins that it does.

### Known

- **`tools:` cannot fully back the read-only agents' prose, and the residue is `Bash`.** `auto-build-final-reviewer-agent`, `c4-verifier-agent` and `build-verifier-agent` each state they must not mutate the tree, and each needs `Bash` to do its job (`git diff`, `git ls-tree`, running test/build/lint). `Write`/`Edit`/`Task` are denied now, so the casual path is shut, but `Bash` is granted whole and a `git checkout` through it remains reachable. Scoping that needs permission rules a plugin cannot ship — `permissionMode`, `hooks` and `mcpServers` are silently ignored on plugin-shipped agents ([Plugins reference](https://code.claude.com/docs/en/plugins-reference.md)). Recorded in `ROADMAP.md` Phase 3 with the two options that remain.
- **`c4-entity-aggregator`'s tier is contradictory and was not silently resolved.** `context/model-selection-strategy.md` argued Sonnet on a judgment rationale; `commands/c4.md` has always dispatched it as Haiku, and the dispatch site wins at runtime — so the documented tier never ran. Its frontmatter is set to `haiku` to match observed behaviour rather than promoting a tier as a side effect of a registration pass. Flagged in that file for a deliberate decision.

## [4.6.1] - 2026-08-15

### Fixed

- **`scripts/commit-guard.sh` no longer has a position in which an unusable argument silently weakens a check** (ROADMAP.md Phase 2 — all five remaining argument-parser and C3 holes the 16a suite surfaced). Each was pinned in `tests/scripts/commit-guard.test.sh` as a `KNOWN GAP` or `CHARACTERIZATION` case and is now mutation-checked in the other direction: reverting any one fix turns its case red.
  - **A flag in `--expect`'s value position is rejected, not swallowed.** `--expect` took the next argument unconditionally, so `commit-guard.sh <wt> --expect --test-optional` set `EXPECT=--test-optional`, found no such file, skipped C3, and printed `VERDICT: PASS`, exit 0 — the self-waive the whole no-override design exists to prevent, in the one position where "any unknown flag exits 2" was false. `--test-optional` is not a hypothetical flag name: an orchestrator was once observed passing it to bypass a failing phase, which is why the guard has no override in the first place.
  - **A merge commit is read against its first parent instead of reporting no files at all.** `git diff-tree <merge>` prints nothing for a merge, so the guard saw an empty file list: an `--expect` manifest failed every entry, and without one C3 checked nothing. Sparkle lands work through PR merges, so this was normal operation rather than an edge case. The fix diffs `<ref>^1..<ref>` — the files the merge brought in. Deliberately *not* `diff-tree -m`, which prints the union of the diffs against every parent and would let a manifest naming a file that was already on the base branch pass.
  - **A CRLF `--expect` manifest no longer false-fails every line.** C3 compares with `grep -Fxq`, a whole-line match that includes the trailing `\r`, so a manifest written on Windows blocked a phase whose files were all present — the same shape as the anchor bug this suite exists for: correct code, one invisible character, gate fails closed. A manifest with no trailing newline also silently dropped its last line, which is the same disappearing check one entry at a time; both are fixed, and a genuine miss still fails.
  - **A missing `--expect` file exits 2 instead of being skipped.** A caller that wrote its manifest to the wrong path got a `PASS` with C3 never having run — the check disappearing rather than failing.
  - **A third positional argument exits 2 instead of silently replacing the ref.** The `*)` branch reassigned `REF` for every positional after the first, so a caller passing one argument too many got a verdict about a commit it never named — and when that extra argument happened to be a valid ref, a green one, with nothing looking wrong.

### Changed

- **`--expect` with no value at all now exits 2**, where it was previously pinned as "a no-op, not an error" (`tests/scripts/commit-guard.test.sh`). This was not on the roadmap list and is called out because it flips a test that pinned the old behaviour as correct: it *was* harmless while a missing manifest was also a silent no-op, but once that exits 2, leaving this one passing hands back exactly the override the rest of the change removes — a caller wanting to skip C3 need only drop the path.

## [4.6.0] - 2026-08-13

### Added

- **`scripts/worktree-setup.sh` — deterministic worktree creation, the same class of operation `commit-guard.sh` exists for, just never extended past commits** (ROADMAP.md Phase 2). `agents/build-git-setup-agent.md` and `context/git-operations.md` had the model construct and run `mkdir -p "${WORKTREE_ROOT}"` / `git worktree add "${WORKTREE_PATH}" "${BRANCH}"` freehand every time, with no check that a genuinely new branch is cut from `origin/<base>` rather than local `main` — the invariant `context/branch-routing.md` states. The script resolves all three creation paths itself (branch exists locally / exists only on origin / exists nowhere and needs a `<base-ref>`), rejects any `<base-ref>` not prefixed `origin/`, and prints `WORKTREE_PATH=`/`BRANCH=` on success. No override flag. `agents/build-git-setup-agent.md` Step 3a and `context/git-operations.md`'s Create Worktree section now delegate to it instead of constructing the commands inline. 31 new test cases in `tests/scripts/worktree-setup.test.sh`, real throwaway repos (including a bare "origin" and a clone, to exercise the remote-only-branch path), no mocking.

### Changed

- **`/sparkle:c4`'s `--no-verify` flag is gone — Step 8.5 (the c4-verifier sanity check) is now mandatory unless `--dry-run`** (ROADMAP.md Phase 2). It was the one place in the plugin where a gate shipped its own override as a documented feature, inconsistent with the no-override convention every other gate in this file family follows (`commit-guard.sh`, `pr-body-guard.sh`, `protected-branch-guard.sh`, `secrets-scan-guard.sh`) — and the flag name doubled as a collision with the git-safety convention that singles out `--no-verify` as dangerous (it's also the flag name for skipping git's own commit hooks). Removed from `commands/c4.md` (the ASCII pipeline diagram, the flag list, and Step 8.5's own skip condition) and from the flag list in `templates/CLAUDE-template.md`, which ships into every consumer project.

## [4.5.0] - 2026-08-13

### Added

- **`hooks/secrets-scan-guard.sh` — a new sibling hook that blocks a `git
  commit`/`git push` whose added content matches a known credential shape**
  (ROADMAP.md Phase 2). GitHub's own secret scanning + push protection is a
  paid GitHub Advanced Security feature on private repos, so it cannot be
  assumed for Sparkle's downstream consumers, and it only fires at push
  time — after Sparkle has auto-committed task files, learned rules, spike
  research cards, and user-pasted critique locally, and after any local
  history already carries the secret. This fires before either write lands.
  Built as its own hook file rather than folded into
  `hooks/protected-branch-guard.sh` (both were sanctioned by the roadmap
  item) — different question (what content is entering history, not which
  branch/verb), and scanning diff content is real I/O on every commit,
  worth being able to reason about, test, and disable independently.
  Registered as a second entry under the same `PreToolUse`/`Bash` matcher in
  `hooks/hooks.json`, so both hooks fire on every `git` invocation and
  either can block independently.

  Scope is deliberately narrow: for a commit, scans only the *added* lines
  of `git diff --cached` — exactly the content about to enter history, so
  removing a secret never blocks. For a push, scans `git log -p
  <upstream>..HEAD`, resolved via `@{u}`; no resolvable upstream (e.g. the
  first `git push -u`) or an outgoing range over 200 commits allows rather
  than guesses a range or risks hanging the hook. Pattern set covers
  well-known credential shapes — AWS access key IDs, private-key blocks,
  GitHub tokens (classic and fine-grained PAT), Slack tokens, Stripe live
  keys, Google API keys, and a generic case-insensitive
  `secret`/`password`/`api_key`-style quoted assignment — not a general
  entropy scanner; false negatives are expected, this is a narrow local
  backstop, not a replacement for GitHub's broader scanning. No override
  flag, same convention as the rest of this file family. 20 new test cases
  in `tests/hooks/secrets-scan-guard.test.sh` (279 total across the suite,
  0 failing), same no-mocking convention — real throwaway git repos, real
  command strings piped through the hook, asserted on exit code.

## [4.4.0] - 2026-08-12

### Added

- **`hooks/protected-branch-guard.sh` now blocks two more never-allowed
  actions, and `scripts/commit-guard.sh` gains a fifth check** (ROADMAP.md
  Phase 2 — the three items filed 2026-08-12 alongside the guard's initial
  ship, same file family, same shape of work):
  - **`gh pr merge` is blocked unconditionally.** `commands/archive.md` and
    `context/archive/merge-and-pr.md` both state "never auto-merge the PR
    under any condition," but nothing enforced it — the hook only guarded
    local `commit`/`merge`. Pure command-pattern detection, no config lookup:
    any `gh pr merge` invocation blocks with exit 2. Auto-merging bypasses
    human review entirely, the single most consequential unsupervised action
    Sparkle could take.
  - **`rebase`/force-push on the shared rolling branches is blocked.**
    `commands/roadmap.md`, `context/branch-routing.md`, and
    `docs/parallelization-redesign-v0.4.md` all state `chore/sparkle-admin`
    (and the dedicated `sparkle-metadata` lane) is append-only — never
    rebased, never force-pushed, because other writers may already have
    pushed to it — but nothing checked. Blocks `git rebase` while checked
    out on either branch, and `git push --force`/`-f`/`--force-with-lease`
    targeting either (by explicit refspec or by current branch) — all three
    force forms, since even "safer" `--force-with-lease` still rewrites
    shared history. `git rebase --abort`/`--continue`/`--skip` are exempted:
    they finish or discard a rebase already in flight, which the sanctioned
    `git pull --rebase origin chore/sparkle-admin` recovery
    (`context/branch-routing.md`) can legitimately need mid-conflict — and
    that recovery command itself is untouched, since its verb is `pull`, not
    `rebase`.
  - **`scripts/commit-guard.sh` gains C5: no leaked session link in the
    commit message.** `scripts/pr-body-guard.sh` B2 only inspected PR
    *bodies* for an account-gated `claude.ai/code/session_...` link; nothing
    inspected the *commit message* for the same thing, and a commit message
    is more permanent — baked into history rather than editable after the
    fact. Reuses B2's substring match against `git log -1 --format=%B`
    instead of a body file. (Numbered C5, not C4 — C4 is reserved in
    ROADMAP.md Phase 2 for the not-yet-built characterization check.)

  23 new test cases in `tests/hooks/protected-branch-guard.test.sh` (43
  total) and 9 new in `tests/scripts/commit-guard.test.sh` (71 total), same
  no-mocking convention as the rest of the suite — real throwaway git repos,
  real command strings piped through the hook/script, asserted on exit code.
  No override flag on any of the three, same no-override convention as the
  rest of this file family.

## [4.3.0] - 2026-08-12

### Added

- **`hooks/protected-branch-guard.sh` — the single riskiest invariant in
  Sparkle now fails closed** (ROADMAP.md Phase 2). "Never commit or merge
  locally into a `protected_branches` entry" was prose in 17+ files and
  nowhere else; `hooks/hooks.json` had no `PreToolUse` entry watching
  `git commit`/`git merge` at all. The new hook registers on `Bash`, fast-exits
  on every command that isn't a `git commit`/`git merge` invocation, and
  otherwise reads the target repo's `.sparkle/sparkle-config.md` to check
  whether the current branch is in `protected_branches` — blocking with exit
  2 (Claude Code's unconditional `PreToolUse` block signal) if so. Catches
  both write paths several files separately warned about ("never commit,"
  "never merge locally") — a merge commit lands without ever invoking `git
  commit` as its own subcommand, so covering only the first would have left
  the second's documented claim unenforced. `git merge --abort` is exempted
  (it discards, it does not land). Defense in depth, not a replacement for
  GitHub branch protection — Sparkle is installed into downstream repos
  whose server-side configuration it cannot assume, and this fires before
  the commit/merge exists rather than after a push is rejected. No override
  flag, same convention as `scripts/commit-guard.sh`. 20 new test cases in
  `tests/hooks/protected-branch-guard.test.sh` (227 total, 0 failing),
  piping real Claude Code PreToolUse JSON into the script against throwaway
  git fixtures — no mocking.

### Changed

- **The protected-branch invariant's prose collapsed to one canonical
  statement.** `context/branch-routing.md` now carries the only full
  sentence; every other file (`CLAUDE.md`, `AGENTS.md`, `commands/archive.md`,
  `commands/init.md`, `commands/creative.md`, `commands/brainstorm.md`,
  `context/archive/merge-and-pr.md`, `context/build-steps/step11-git-completion.md`,
  `context/git-operations.md`, `agents/build-orchestrator-agent.md`,
  `agents/build-documentation-agent.md`, `agents/reflection-agent.md`,
  `templates/CLAUDE-template.md`) now references it as "invariant 5" rather
  than restating the warning — now that a script enforces it, repeating the
  same sentence in 17 places bought nothing a cross-reference doesn't.

- **Two Tier 0 scripts replace model-judgment pattern scans** (ROADMAP.md
  Phase 2). `scripts/critique-paste-guard.sh` ports
  `context/critique-paste-guard.md` Step 1's non-canonical-token scan — it
  reads its allow-lists from `context/canonical-taxonomy.md` at run time
  (never duplicated), so it cannot drift from the taxonomy linter's own
  source of truth, and reports only *what* is non-canonical; the canonical
  replacement suggestion stays a model job (Tier 2 — model proposes, script
  verifies). `scripts/rules-safety-guard.sh` ports `commands/rules-index.md`
  Step 3's "Validate Safety" pattern table (prompt injection, role
  hijacking, non-dev content, safety bypass, data exfiltration, scope
  creep) — the script is now the source of truth for those six categories,
  not the command file. Both inherit `commit-guard.sh`/`pr-body-guard.sh`'s
  no-override convention: no skip flag, exit code is the verdict. 40 new
  test cases across the two `tests/scripts/*.test.sh` files (207 total,
  0 failing).

## [4.1.0] - 2026-08-12

### Fixed

- **Shell-injection path in PR/MR title creation** (ROADMAP.md Phase 2). The
  GitHub, GitLab, and Bitbucket blocks in `context/archive/merge-and-pr.md`
  built `PR_TITLE`/`MR_TITLE` by interpolating the free-text task description
  into a double-quoted shell assignment — a description containing a backtick
  or `$(...)` would execute during that assignment, even though the PR *body*
  one block below already used a safe quoted heredoc. The surviving GitHub
  title assignment now routes through the same quoted-heredoc pattern as the
  body, so the description is captured literally instead of re-evaluated.

### Removed

- **GitLab and Bitbucket support.** Sparkle carried real, working three-provider
  logic since day one — remote-URL detection, `glab`/`bb` CLI checks, MR/PR
  creation blocks, and `gitlab-ci`/`azure-pipelines` sync-automation codegen —
  spread across `context/git-operations.md`, `context/archive/merge-and-pr.md`,
  `context/branch-routing.md`, `context/metadata-branch-sync.md`,
  `commands/init.md`, `commands/doctor.md`, `commands/archive.md`,
  `commands/roadmap.md`, `context/pr-conventions.md`, and
  `templates/sparkle-config-template.md`. None of it had ever been exercised:
  Sparkle has not been adopted anywhere outside this repo (see 4.0.0's note),
  which is GitHub-only. Carrying three parallel provider paths that have never
  run is speculative capability, not supported capability — in direct tension
  with Sparkle's adoption-first stance (favor removing surface area over
  adding it). GitHub is now the only supported host; the C4 agents' scanning
  of a *consumer* codebase's CI config files (`.gitlab-ci.yml`,
  `azure-pipelines.yml`, etc., for architecture documentation) is unrelated
  and untouched — that's evidence-gathering about someone else's
  infrastructure, not Sparkle's own PR-creation path.

## [4.0.0] - 2026-08-12

ROADMAP.md Phase 36 — the remainder the 2.1.0 prose rebrand deliberately left
behind: the literal `memory-bank/` directory, its `memory_bank_*` code
identifiers, and Sparkle's own internal filenames. Breaking on the same scale
as the 3.0.0 file rename — every command, agent, template, and consumer
project referenced `memory-bank/` by name.

### Changed

- **`memory-bank/` → `.sparkle/`** across every command, agent, context file,
  and template — a brand-named dotfolder matching `.claude/`, the dominant
  convention for AI-coding-tool state directories in this exact peer group
  (also `.cursor/`, `.windsurf/`, `.pytest_cache/`), and avoiding collision
  with a generic `memory/` folder a consumer repo might already have.
- **Code-level identifiers keep the `memory_*` stem, independent of the
  directory string** — `memory_bank_exists` → `memory_exists`,
  `porcelain_memory_bank` → `porcelain_memory`, `memory_bank_only` →
  `memory_only`, and the `memory_bank:` build-orchestrator key → `memory:`.
  Prose adjectival forms ("memory-bank file," "memory-bank read," "memory-bank
  conflict") drop "-bank" the same way, for the same reason: the concept word
  ("Memory," settled in 2.1.0) doesn't have to match whatever the physical
  folder is called — the same pattern `.pytest_cache`/`mypy_cache` use
  (brand-named path, concept-named prose and code).
- **Sparkle's own internal filenames**: `context/memory-bank-manifest.md` →
  `context/memory-manifest.md`, `context/init/memory-bank-refresh.md` →
  `context/init/memory-refresh.md`, `context/build-steps/step10-memory-bank.md`
  → `context/build-steps/step10-memory.md`.

No migration tooling for existing installs — there are none. Sparkle has not
yet been adopted anywhere outside this repo, so there is no `memory-bank/`
in the wild for `/sparkle:doctor` to detect or move.

### Fixed

- **Two `grep` regexes the rename left silently wrong.** `.sparkle` has a
  leading dot, a regex metacharacter — `grep -v '^.sparkle/'` (the
  dedicated-lane invariant check) and `grep -E '(^|/).sparkle/\.local'` (the
  `.gitignore` coverage check) both matched more than intended after a blind
  find-and-replace. Escaped in both.
- **`templates/claude_transcript_to_md.py`'s task-slug regex** still matched
  `memory-bank/tasks/<slug>.md`; missed by the initial sweep because it only
  searched `.md`/`.sh`/`.json` files. Left unfixed, no session transcript
  generated after this rename would have matched it, silently losing
  task-slug attribution in every future session log.

## [3.3.1] - 2026-08-12

### Removed

- **The `MERGED` drift classification and the manifest's Merged-Away Names
  table** (`projectbrief.md`/`projectBrief.md`/`productBrief.md` →
  `product.md`, `projectConfig.md` → `sparkle-config.md`, `systemPatterns.md`
  and `techContext.md` split across `standards.md`/`architecture.md`/
  `technology.md`). This was `/sparkle:doctor --normalize`'s migration path
  from the 3.0.0 file rename, kept alive for existing installs to run
  against. Sparkle has zero adopters outside this repo — there is no project
  anywhere with those old filenames to migrate, so the classification, its
  normalize handling, and the two "formerly `projectbrief.md`" footnotes in
  `templates/product-template.md` were dead weight with no observable
  behavior for any current or realistic near-term user. `VARIANT`/
  `MISPLACED`/`COLLISION`/`MISSING`/`STRAY` are untouched — those catch
  ordinary future mistakes (a mis-cased filename, a misplaced file)
  regardless of history, not a one-time migration.

## [3.0.0] - 2026-08-11

The memory bank's five root files are now named after what they hold. A developer
opening `standards.md` knows they are looking at how this project builds and tests;
opening `architecture.md`, at how the system is shaped. Before this, four camelCase
files were named after documentation categories — `techContext.md` was an inventory,
a component map, and an operations manual under one name, and testing was split
across two files by a line neither filename carried, so agents guessed which side a
fact belonged on. Projects already initialized under 2.x migrate with
`/sparkle:doctor --normalize`, which merges the old files into the new ones
section-by-section and never discards content.

**Breaking**: every required memory-bank filename changed. An existing memory bank
keeps working only after `/sparkle:doctor --normalize` runs; until then commands read
names that are not on disk.

Phase 1 of `ROADMAP.md`. Net: 95 files changed, ~780 literal references swept.

### Added

- **`memory-bank/standards.md`** — guiding principles, code organization patterns,
  testing patterns, and test execution, including the test commands. The cut is at the
  **read boundary**, not at a taxonomy: `context/batched-context-loading.md` records
  that the TDD, Code Reviewer, and Documentation agents receive guiding principles +
  testing/code-organization patterns as **one injected block**, so that bundle is one
  file. Testing lands here whole — how tests are written and how they run were never
  two subjects, and nothing in the old filenames said which side a fact belonged on.

- **`memory-bank/architecture.md`** — component structure, system architecture, design
  and integration patterns, and the C4 architecture block. Absorbs `techContext.md` §
  Component Structure alongside `systemPatterns.md`'s structural sections; the
  descriptive-vs-prescriptive rule that used to separate them was a doc-type split no
  filename carried.

- **`memory-bank/technology.md`** — technology stack, external services, API &
  communication, the lint/type-check/build commands, and the C4 references block.

- **`Development Commands` now has readers.** `/sparkle:build` Step 7 took the open
  question in Phase 1 — wire the section in or drop it — and wired it in: Step 7.1
  reads `standards.md` § Test Execution Strategy for the test command, and Steps
  7.2/7.3 read `technology.md` § Development Commands for build and lint, each falling
  back to `package.json`/`pyproject.toml`/`Makefile` discovery only when the section is
  absent or still at its placeholder. A recorded answer now beats inference; before
  this the section had one reader (`c4-container-agent`) while the build path that most
  needed commands rediscovered them every run. `build-verifier-agent`'s input contract
  names the same two sources.

- **Section-scoped migration in the manifest's Merged-Away table.** Rows may now carry
  a `Sections` list, so one old file can split across several new homes, with exactly
  one row per old file marked `remainder` to catch content that matches no named
  section. `/sparkle:doctor --normalize` follows the rows rather than a second
  migration path — the same merge-under-a-labelled-heading behaviour that already moved
  `projectbrief.md` into `productBrief.md`.

### Changed

- **`productBrief.md` → `product.md`** and **`projectConfig.md` → `sparkle-config.md`**,
  contents unchanged. `sparkle-config.md` says whose file it is, which is the point: the
  manifest has always forbidden prose there, and `project*` invited exactly the prose it
  forbids.

- **Casing is now uniform.** Every canonical name is lower-case kebab, matching
  `uat-config.md`, `ux-patterns.md`, and every directory. The manifest's old rule
  (*"casing is significant"*) formalized the split instead of resolving it; it is gone.

- **The manifest's single-home rules are now subject-based** — anything about tests
  lives in `standards.md`, anything structural in `architecture.md` — replacing the
  descriptive-vs-prescriptive rules that told a reader which *kind* of document a fact
  belonged in but not which file.

- **`templates/CLAUDE-template.md` § Memory Bank Files** describes all five files and
  where commands and tests are now read from. It ships into every consumer project, so
  it is the one place a stale name would leak past this repo.

### Fixed

- **`techContext.md` had begun duplicating itself** — `### Test Execution Strategy` at
  `:99` and `## Test Execution Strategy` at `:114`, the second annotated as *"the single
  home for how this project's tests run (formerly duplicated in `projectConfig.md`)."* A
  file created to end a duplication contained one. Both collapse into a single
  `standards.md` § Test Execution Strategy, and normalize matches on heading text rather
  than level so an existing memory bank collapses the same way.

- **Section-scoped readers now point at the right file, not just the right name.**
  `dev-tool-permissions.md`, `phase-gates.md`, `commands/c4.md`, `commands/verify.md`,
  and `c4-container-agent` cited `techContext.md § Component Structure`, which is now in
  `architecture.md`; `c4-annotator-agent` writes its two AUTO-MANAGED blocks into
  `architecture.md` and `technology.md`, and the block it emits no longer claims
  `technology.md` owns Component Structure. The creative agents, `spike-codebase`,
  `spike-framing-agent`, `plan`, and `spec-writer-agent` read a whole file that is now
  two, and read both.

### Removed

- `templates/techContext-template.md` and `templates/systemPatterns-template.md`, split
  into `standards-template.md`, `architecture-template.md`, and `technology-template.md`.
  Every heading of both originals was accounted for in a destination; none was dropped.

## [3.1.0] - 2026-08-12

A pull request now has to earn its reviewer's time rather than assume it. The
body is three sections, in the order a reader actually needs them — **Intent**
(what and why), **Story** (what happened, as a narrative), **Verification**
(what's proven) — defined for **any** repository, not just ones Sparkle opened
a PR in, with `scripts/pr-body-guard.sh` checking the parts that are facts
about the diff rather than opinions. Adds Lens 4 to the guiding principles: the
human's attention is a budget, and until now nothing in Sparkle measured it.

The first draft of this shape shipped as a dense, jargon-heavy checklist
(`Start here` / `Scrutinize` / `Decisions` / `Proof` / `Limits`, a risk-class
header line, character bounds). Marc read the PRs it produced and called them
unreadable. Rebuilt around the three sections above before this version was
released — no consumer ever saw the checklist shape.

### Added

- **`scripts/pr-body-guard.sh`** — Tier 0 gate over a PR description, in
  `commit-guard.sh`'s no-override shape. Blocking checks are facts, so failing
  closed on them is safe: **B1** `Intent`/`Story`/`Verification` present and
  non-empty, **B2** no account-gated `claude.ai/code/session_` URL, **B3** a
  body claiming a breaking change carries a version bump. Warnings cover human
  judgment (a heading with nothing under it, an unfilled template placeholder)
  and never fail the gate — a gate that blocks a teammate's hand-written body
  on formatting is a gate that gets disabled, taking B1–B3 with it.

  Built after a PR description was published from the wrong file and the
  "verification" was a character count: a claim presented instead of settled.

- **`tests/scripts/pr-body-guard.test.sh`** — fixture-driven, mutation-checked
  (disabling B1 turns five cases red). Includes the CRLF regression case: a
  body authored on Windows must not false-fail every check, the same
  invisible-character failure mode as commit-guard's anchor bug.

- **`.github/pull_request_template.md`** — GitHub auto-loads this path, so a
  hand-opened PR now starts from the convention instead of a blank box.
  Authoring guidance (including the beat vocabulary) lives in HTML comments
  beside each section, deleted before publishing.

- **Lens 4 — Reviewer Load (Route, Prove, Bound)** in
  `docs/guiding-principles.md`. Lens 1 rations the model's context; Lens 4
  rations the human's attention, which is scarcer and which nothing here
  measured. *Route*: spend the agent's recall on telling the reader where to
  look, computed rather than asserted. *Prove*: settle a claim before a human
  reads it rather than presenting it for checking. *Bound*: an unbounded artifact
  is an unread one.

### Changed

- **`context/pr-conventions.md` is no longer scoped to Sparkle-opened PRs.**
  Split into **§ 1 Universal** — the `Intent`/`Story`/`Verification` shape, the
  beat vocabulary, and what is derived versus human-written, all deriving from
  **git alone** so it works in any repository — and **§ 2 Sparkle-harnessed**,
  which adds the `Where it deviated` beat (placed right after `Intent`), title
  prefixes, labels and CODEOWNERS routing. § 2 is additive: where its source
  artifacts are absent those beats do not render, and are never replaced by a
  placeholder.

- **`CLAUDE.md`** records that PRs opened by hand against this repo use § 1, with
  no `[sparkle:*]` prefix — that vocabulary names the opening command — and that
  a published body is read back and compared, not assumed.

### Fixed

- **`pr-body-guard.sh` runs on bash built-ins rather than `printf | grep`
  pipelines** — the first draft spawned ~45 subprocesses per run, expensive on
  Windows and this gate runs on every PR.

## [3.2.0] - 2026-08-12

### Added

- **`/sparkle:init` scaffolds `memory-bank/agent-rules/base-standards.md`.** Previously the base coding-standards rule file was a manual copy-paste from `docs/agent-rules-examples.md`; now `templates/base-standards-template.md` is copied in automatically (idempotent — skipped if the file already exists, so re-init never clobbers project edits). Ships with a proper comment-style policy (WHY not WHAT, no task/PR references, no restating identifiers, docstrings for public surfaces over inline comments) replacing the previous three-bullet `## Documentation` stub.

## [2.1.0] - 2026-08-12

"Memory Bank" is retired as prose — every human-readable reference to the
per-project knowledge base Sparkle creates and maintains now reads "Sparkle
State." The literal `memory-bank/` directory, its code-level identifiers
(`memory_bank_exists`, `porcelain_memory_bank`), and Sparkle's own internal
filenames are unchanged — that's ROADMAP.md Phase 36, a separate breaking
change, not this one.

### Changed

- **~200 prose instances across 58 files** rewritten from "Memory Bank"/
  "memory bank" to "Memory," applying the capitalized-concept /
  lowercase-generic split consistently (closing the long-standing "112
  capitalized vs. 56 lowercase" inconsistency by retiring the term the
  inconsistency was about, rather than fixing it in place). Deliberately out
  of scope: literal `memory-bank/...` paths, code identifiers, file names, and
  the ~150 hyphenated-adjectival uses ("memory-bank reads," "memory-bank
  file") that describe the directory rather than the branded concept — those
  are grammatically tied to the path name and move with it in Phase 36.

### Fixed

- **`commands/init.md`'s CLAUDE.md-merge detection was about to silently
  break.** Four spots grepped for the literal heading `"Memory Bank System"`
  in a project's `CLAUDE.md` to decide whether Sparkle config already existed;
  `templates/CLAUDE-template.md`'s heading is now `## Memory`. Caught
  during review, not by the sweep itself — the grep would have returned no
  match against every future template-based install, making `/sparkle:init`
  treat an already-configured project as unconfigured.

## [2.0.0] - 2026-08-08

`plugin.json`'s `version` had sat at `1.0.0` since the manifest was created —
never bumped across any of the merges below, including the breaking one — so
`claude plugin update` had nothing to detect. This release exists to give the
native update check (which diffs `version`, not commits) something to see.
Going forward, bump `version` as part of any PR meant to reach an installed
copy; see `CLAUDE.md` § Development.

Phase 0 of `ROADMAP.md` — backwards compatibility deleted. Sparkle has never
been installed in any project, so there was no memory bank in the wild to
migrate and every migration path led from a version that never shipped under
this name. Net: 51 files changed, 1,353 lines removed.

**Breaking**: `/sparkle:upgrade` no longer exists, and `worktree_root` is now a
required config key.

### Added

- **A test home, and the repo's first tests** (ROADMAP order 0 + Phase 16a). Sparkle shipped 1,245 lines of shell and Python with a test:source ratio of 0.0, while its own determinism ladder rests on the claim that *"hard gates are code, not judgments"* — a script is trusted **because** it is deterministic, but it is only deterministically *correct* if something checks it.

  **The convention** (`tests/README.md`): tests live in `tests/`, mirroring source paths; `tests/run.sh` discovers `**/*.test.sh` and exits non-zero on any failure; helpers in `tests/lib/assert.sh`. Dependencies are bash and git, nothing else — the repo has no `package.json`, no `pyproject.toml`, and no `Makefile`, so bats-core or pytest-driving-subprocesses would have made the test suite the first thing in Sparkle to need an install step. Tests deliberately do **not** live under `templates/` or `hooks/`, which `/sparkle:init` copies into consumer projects. Python (Phase 16c) goes in `tests/python/` under pytest, invoked as a second step by the same runner.

  **`.github/workflows/tests.yml`** — the repo's first CI, running `bash tests/run.sh` on push to `main` and on every PR. The same command a human runs locally; untested code and unrun tests fail the same way.

  **`tests/scripts/commit-guard.test.sh`** — 113 assertions over the plugin's only Tier 0 gate, fixture-driven: build a throwaway git repo, commit a known file set, assert the exit code. No mocking and no model, because C1/C2/C3 and the usage paths are pure functions of filenames and exit codes. Covers C1 (including that untracked scratch is ignored on purpose and staged-but-uncommitted changes are not), C2, C3 (exact matching, blank lines, missing files), ref selection, and combined failures. Three things it pins deliberately:

  - **The regression that already shipped.** `TEST_RE` once lacked its `(^|/)` anchor, so `git diff-tree`'s leading-slash-free paths never matched a repo-root `tests/` tree and C2 false-failed *every* commit on such a project. `tests/unit/foo/test_bar.py` counting as a test file is now a named case — verified to go red when the old regex is reintroduced.
  - **The absence of an override.** An orchestrator was once observed re-running with `--test-optional` to bypass a failing phase. Four cases assert that unknown flags exit 2 and never reach a PASS, so the no-waiver property cannot be quietly reintroduced.
  - **Both regexes, table-driven**, end-to-end through the script rather than by sourcing the strings — the gate is the behaviour, not the pattern. Includes negative cases proving the anchor cuts both ways (`src/latest/`, `src/contest/`, `src/mytests/` are not test dirs).

  It also covers argument handling (branch names, extra positionals, paths and filenames containing spaces), deletions, and merge commits. Cases pinning behaviour known to be *wrong* are labelled `KNOWN GAP` or `CHARACTERIZATION` and name the roadmap item that flips them — and each pin was mutation-checked by applying the fix and confirming the case turns red, so none can be closed silently. `scripts/commit-guard.sh` itself is unchanged.

- **`tests/lib/run.test.sh`** — 22 assertions over the runner, which had no coverage at all despite being the only thing CI reads. It caught a real defect in the harness: bash executes scripts incrementally, so a test file that sourced the helpers and *then* hit a syntax error still fired the EXIT trap, reported `0 passed, 0 failed`, and the run printed `all 0 passed` and **exited 0**. A file that died after 3 of 50 cases reported 3 passes and went green — the exact "tests silently stop running" failure the suite exists to prevent, sitting in the harness. The trap now captures the dying exit status as its first statement, and the runner fails any file that aborts mid-run or records no assertions. Child test files also run with stdin closed, so one that reads stdin can no longer swallow the runner's file list and silently skip every file after it.

- **`tests/lib/assert.test.sh`** — 15 assertions over the assertion helpers themselves. Every other test in the repo is worth exactly as much as the harness's ability to report a failure, and a suite that cannot go red is indistinguishable from one that works. Covers failures being counted and named, one failure not stopping the file, `expect_out` being a substring rather than a regex match, and fixture cleanup on exit.

- **Seven holes in `commit-guard.sh` found while writing the tests** (ROADMAP 16e), none fixed here. **The widest is non-ASCII paths.** `core.quotePath` defaults to true, so git renders `src/cafÃ©.py` as a C-quoted string *including literal double quotes*; `SRC_RE`'s trailing anchor then never matches, and production code **fails open** at `prod=0`. The same quoting defeats `TEST_RE`'s `(^|/)` anchor, so a repo-root `tests/` path with an accented segment **fails closed** and C2 false-fails a commit that does have tests — the shipped anchor bug reached by a different route. One flag fixes both. The sharpest: `--expect` takes the next argument unconditionally, so `--expect --test-optional` swallows the flag rather than rejecting it and the run prints `VERDICT: PASS` — the gate is not waivable, since C2 still fires on production files, but "any unknown flag exits 2" is false in that position. The most live: `git diff-tree` prints nothing for a merge commit, so a merge carrying untested production code passes, and Sparkle lands work through PR merges. Also a CRLF `--expect` manifest false-failing every line, a missing manifest being skipped silently, a third positional silently replacing the ref, and deletion-only commits failing C2 undecidedly.

### Changed

- Install instructions in `README.md`, `CLAUDE.md`, and `AGENTS.md` now name one marketplace consistently. They previously mixed both distribution routes — `marketplace add marc-gardiner/sparkle` (which registers a marketplace named `sparkle`) followed by `install sparkle@marc-gardiner-plugins` (a different marketplace) — and could not work as written. Step 1 is now `marketplace add marc-gardiner/claude-marketplace`.
- `worktree_root` in `projectConfig.md` is **required**. `/sparkle:doctor` C1 now validates all four git keys unconditionally and reports RED when `worktree_root` is absent, rather than skipping the check on projects that predate it.
- Version-mismatch and missing-version-stamp messages across `brainstorm`, `plan`, `roadmap`, `doctor`, and the auto-build orchestrator now point at `/sparkle:init`, which already owns the memory-bank refresh path.
- The `sparkle:migration` PR label is attributed to `/sparkle:doctor --normalize`, the only remaining command that rewrites memory-bank structure.

### Fixed

- **Five internal contradictions found by the Phase 0.5 prose read** — places where two blocks in the same file (or two files) disagreed, and an agent following either reading would do the wrong work:
  - `commands/init.md` had two consecutive, contradictorily-titled "Init-specific tolerances" blocks — one saying a non-git repo still runs the consolidated probe, the other saying to skip discovery entirely. The second (stale) block is removed.
  - `commands/task.md` contradicted its own Fast Path section in three places: the Step 5 breadcrumb, the Workflow Summary diagram, and two usage examples all showed `/sparkle:build` as a separate step, when the fast path (default) already runs the TDD agent inline. All three now branch on fast-path-vs-`--full` and point the fast path at `/sparkle:reflect` instead.
  - `commands/plan.md` gave the `roadmap/<feat-slug>.md` `linked_tasks` edit two different routings: Step 0.1 correctly conditions it on COLLAPSED-vs-SPLIT mode, but Step 2 and Step 6 stated unconditionally that it "rides on the feature branch" — wrong, and invisible to discovery, under SPLIT. Both now apply Step 0.1's conditional.
  - `commands/creative.md`'s troubleshooting section told an operator to "resume the agent with its ID," contradicting the file's own mandatory synchronous-dispatch model (no agent IDs are ever held). Replaced with re-dispatching a fresh agent carrying the missing-sections list.
  - `commands/reflect.md` hardcoded `Co-Authored-By: Claude Sonnet 4` in every commit trailer regardless of which model executed the run. Now a placeholder filled with the executing model at commit time.
- **`effort: low` removed from the Haiku agents** (`build-git-setup`, `build-documentation`, `build-verifier`). The parameter is rejected on Haiku 4.5 — the only Haiku in the current lineup — so the line was inert at best. For a Haiku agent the tier *is* the cost control; the prompt is the only remaining lever, and `context/model-selection-strategy.md` now says so under the routing table.
- **A registered agent's model and effort are now stated only in its frontmatter.** Every restatement elsewhere is gone: the `# model=…, effort=… per its definition` dispatch comments across `commands/`, `agents/`, and `context/build-steps/`; the model labels in the pipeline diagrams in `build-orchestrator-agent.md`, `c4.md`, `creative.md`, `uat.md`, and `reflect.md`; the `(Sonnet-orchestrated)` titles and `description:` fields that named the model two lines above the `model:` key setting it; and the two orchestrators that opened by reciting their own effort back to themselves. Prose that *reasons* about tiers is kept — what went is prose that *asserts a value* a config file already owns. Real dispatch parameters (`- model: "haiku"`) are untouched.

  Four of these had already drifted, which is the whole argument: `commands/build.md` and `auto-build-orchestrator-agent.md` called `build-orchestrator-agent` `effort=low` against a definition that has always said `medium`; `context/levels/level2-planning.md` and `level3-planning.md` called the Spec Writer Sonnet when it is Opus; and `CLAUDE.md` called the Reflection Agent Opus and the Spike Planning Handoff Agent Haiku when both are Sonnet. Nothing caught any of it, because nothing reads those words.
- **The two routing tables in `context/model-selection-strategy.md` lost their `Model` and `effort` columns.** They were a full second copy of every registered agent's frontmatter. What remains is the part that doesn't drift — the character of each agent's work, which is what justifies a tier in the first place. The tables covering slash commands and the C4/UAT agents keep their model column: those have no frontmatter, so this doc is genuinely their only home.
- **Inventory counts removed from `CLAUDE.md`, `ROADMAP.md`, and `context/model-selection-strategy.md`** — agent tallies, command counts, effort censuses, file and line counts. `CLAUDE.md` claimed 19 commands while `ROADMAP.md` claimed 20, which is what a number with no owner does.

- **The install instructions, corrected against a real install.** Sparkle was installed and enabled for the first time on 2026-08-05, and the documented steps did not work as written. Three defects: (1) a `github`-source plugin **clones over SSH by default**, so an HTTPS-authenticated `gh` user hits `Permission denied (publickey)` — the docs claimed "no extra configuration" and now document `CLAUDE_CODE_PLUGIN_PREFER_HTTPS=1`; (2) `claude plugin enable sparkle` fails on the bare name and requires `sparkle@marc-gardiner-plugins`; (3) installing does **not** auto-enable, so the enable step is mandatory rather than conditional. The docs also now warn that `enable` prints `✔ Successfully enabled` for a plugin that was never installed, so `claude plugin list` is the check that means something.
- Session logs are grouped under `.agent-logs/claude/by-task/<slug>/` again. `templates/claude_transcript_to_md.py` scanned transcripts for `(TASK|FEAT)-\d+` only, so the symlinks it wrote could never match the `by-task/<slug>/` path `/sparkle:reflect` reads — the feature could not fire on a v2 project. It now detects slugs in unambiguous contexts: a task-file path, a `feature/`/`task/` branch name, or a sparkle command argument.
- Two stale cross-references in `context/init/` — `brownfield-exploration.md`'s "Skip to Step 1.3" and `memory-bank-refresh.md`'s "Proceed to Step 1.4 (Git Environment Detection)" — now resolve correctly. Removing init Step 1.3 renumbered the steps below it into agreement with what those files already said.

### Removed

- **Automatic model downgrade in `/sparkle:spike`.** Phases 2 and 3 were allowed to fall back from Opus to Sonnet when Opus was unavailable — in `commands/spike.md` (both the dispatch step and the Model Routing table), `spike-synthesis-agent.md`, `spike-adversarial-agent.md`, and `spike-first-principles-review.md`. All five now **stop and wait**. These phases assign the spike's verdicts and then try to refute them, and a weaker model emits output in the same shape: a challenge that failed to land because the model was weaker is indistinguishable from a claim that genuinely survived. Recording "reduced confidence" in provenance did not fix that — it just labeled it. The spike resumes from its `## Execution State` when the model is available, and only an explicit `projectConfig.md` override changes a phase's model. Tool and connector fallbacks (WebSearch when a research MCP is absent) are unaffected — those degrade visibly and are already flagged `DEGRADED`.

- **18 superseded design records moved out of `docs/`** (12,114 lines) to `.untracked/docs-archive-2026-08-06/`, cutting the directory from 26 files to 8. Moved, not edited or deleted — the record is preserved locally and unmodified, it just no longer ships with the plugin or answers repo searches. The archived set is `docs/plans/` (2), `docs/superpowers/plans/` (8), six of the seven `docs/superpowers/specs/`, and the two remaining 2.0 design essays (`improvements-plan-2.0.md`, `dynamic-workflows-adoption-2.0.md`). `docs/` was larger than the plugin it documented, and every search of the repo returned the current behaviour plus two historical proposals for it with no way to tell which was live.

  **Five documents were deliberately kept** because the live surface cites them as the design rationale of record, not as history: `performance-optimization-2.0.md` (12 citations across `commands/`, `agents/`, `context/`, and the benchmark skill), `parallelization-redesign-v0.4.md` (8), `sparkle-uat-spec.md` (2), and `superpowers/specs/2026-06-18-sparkle-brainstorm-command-design.md` (1). `agent-rules-examples.md` (6 citations), `automation-notes.md`, `research-prompt.md`, and `comparison-sparkle.md` are live reference docs, not design records. All 330-odd cross-references were re-checked after the move: **zero dangling links.**

  This also resolves the Phase 7b unbalanced-fences item — the only file in the repo with an odd fence count (`2026-06-18-sparkle-brainstorm-command.md`, 49 fences) was in the archived set.
- **`.claude-plugin/marketplace.json`** — Sparkle no longer self-hosts a marketplace. It is distributed through `marc-gardiner/claude-marketplace` (registered as `marc-gardiner-plugins`) via a `github` source entry, so the plugin metadata has one home instead of two.
- **`/sparkle:upgrade`** (`commands/upgrade.md`, 1,075 lines) — the second-largest command in the plugin, existing solely to migrate consumer memory-bank structures. **19 slash commands** remain.
- **`context/init/legacy-migration.md`** (48 lines) and the init step that loaded it.
- **The v1-structure guard** from every command and both build orchestrators — each opened with a Glob for `memory-bank/tasks.md` and halted with "run `/sparkle:upgrade`" — along with the `tasks.md` existence checks throughout.
- **Legacy `TASK-XXX` / `FEAT-XXX` ID resolution** and the `legacy_id` frontmatter field that resolved them, including its section in `context/slug-rules.md` and its slot in the task and roadmap-feature templates. Slugs are now the only identifier form.
- **The `task_id` path convention**, including the literal `tasks/[task_id].md` path that pointed at a directory shape that does not exist. `memory-bank/tasks/<slug>.md` is the only task path.
- **The pre-v2 worktree fallback** — the legacy in-repo `.claude-worktrees/` location and the "projects without a `worktree_root` key" branches.
- **`/sparkle:doctor --pre-flight`**, whose only caller was upgrade's structural migrations; the **LEGACY** drift class in doctor C8 and the manifest's Legacy v1 Names section, both of which deferred to it; and the **`sparkle:upgrade`** PR label.
- **`activeContext` and the pre-v2 conditional branches** across discovery, phase gates, and doctor's severity vocabulary.

### Notes

The `docs/` v1-vocabulary question is settled: those records left the repo on 2026-08-06 (see Removed). The earlier decision to leave them as written still holds — they were **moved, not edited**, so the historical record is intact; it simply no longer sits in the shipped tree.

## [1.0.0] - 2026-08-05

First release as Sparkle — an agentic build workflow plugin for Claude Code.

### Added

- **20 slash commands** covering the task lifecycle: `/sparkle:go` (inference entrypoint), `/sparkle:brainstorm` (conversational front-end), `/sparkle:auto-build` (autonomous multi-phase build), plus `init`, `task`, `roadmap`, `plan`, `spike`, `creative`, `build`, `reflect`, `archive`, `verify`, `doctor`, `upgrade`, `c4`, `uat`, `uat-init`, `ux-ingest`, and `rules-index`.
- **40 specialized sub-agents** with per-agent model and effort assignment, dispatched as native agents so each methodology is a framework-cached system prompt.
- **Complexity-driven routing** (Levels 1–4) matching workflow depth to task scope.
- **TDD enforcement** — tests written and confirmed failing (RED) before implementation (GREEN), batched test execution, and a code-review gate before commit.
- **Git-backed state** — no mutable registry files. The task registry is `git ls-tree`, the progress timeline is `git log`, and in-flight work lives on branch tips.
- **Protected-branch hygiene** — every memory-bank write reaches a protected branch via PR only; routed branches per work type, centralized worktrees, and an optional CI-synced metadata lane.
- **Interruption recovery** — execution state committed to the task branch, resumable at step level.
- **Continuous learning** — reflections extract reusable rules into `memory-bank/agent-rules/_learned/` with evidence counts and supersession tracking.
- **Progressive context loading** — commands load only the context files the current step needs.

### Notes

Developed previously under a different name and owner. That history is not carried forward; this is the first release under the Sparkle name, and the command namespace (`/sparkle:*`), plugin identity, and metadata branch name all date from it.

No migration path is provided from the earlier naming, and none is needed — there were no installations to migrate.
