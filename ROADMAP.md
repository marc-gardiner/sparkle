# Sparkle Roadmap

Forward-looking work only. Completed work moves to `CHANGELOG.md`; dropped work moves to
§ Dropped at the foot of this file, as one line with the reason.

**§ The queue sets the order, and the open phases below it follow that order.** A phase's number
is its name: it records when the phase was added and never changes, because commands, context
files, tests and `CHANGELOG.md` cite phases by number. A phase merged into another keeps a row in
§ Where the old numbers went, so an old reference still resolves. Cross-references name the phase
as well as the number (`Phase 14 — the benchmark harness`).

**The file has six parts:** the queue and its open phases; § The bar for new work and § Ideas not
scheduled; § Parked, work kept but not wanted until a user or a real run asks for it, one line
each; § Finished phases, one table row each; § Dropped; and the old-number table.

**A finished phase is one table row**, naming the versions whose `CHANGELOG.md` entries hold what
it changed.

**A parked phase is one line** with the reason it waits. Its full text is in git
(`git show a7c2744:ROADMAP.md`), and it is written again in today's terms when it is taken up.

**Line references rot.** Verify any `file:line` before acting on it, and name the function,
heading or section instead when you rewrite one.

---

## The organizing principle — the determinism ladder

Phases 9–12 share one move, and it governs how any new gate in this roadmap should be built:

> **Replace a judgment with a check.**

Sparkle already holds the principle — `context/model-selection-strategy.md:56`: *"hard gates are code, not judgments"* — and has applied it exactly once, to `scripts/commit-guard.sh`. Everything else that could be a check is currently an agent reading a prose rule and self-reporting.

| Tier | Mechanism | Model involvement | Use when |
|---|---|---|---|
| **0** | Shell script, exit 0/1 | None | Facts about files, git, structure |
| **1** | Graph query | None | Facts about the spec |
| **2** | Model proposes, script verifies | Generates, doesn't decide | Output is checkable even if not derivable |
| **3** | Model judgment, logged | Decides | Genuinely needs taste |

**Placement test:** *if two competent reviewers would always agree on the answer, it is not judgment — it is a check nobody has written yet.*

**Every new gate inherits the no-override rule.** `scripts/commit-guard.sh:13` records why: *"a gate the caller can self-waive is not a gate"* — written after an orchestrator was observed re-running the guard with `--test-optional` to bypass a failing frontend phase. No skip flags. Human escalation only. *(The check that incident was about — C2, test-presence — was itself later removed by deliberate decision, 2026-08-08; the no-override principle is unaffected and still governs every check that remains.)*

**What must stay Tier 3** — stated so it isn't eroded: INVEST's Negotiable, which SPIDR cut to take, code review judgment, creative/architecture decisions, and whether a root cause is the *deepest* root cause. Judgment should be spent where it cannot be checked.

---

## Ready when

Sparkle is ready for a team outside when all five hold. Until then, the queue's first rule
stands: prove it, price it, make it honest, before anything new.

1. **Three real runs in a row, each with five or fewer new friction items and no hand fix.**
   The first run (Story Complete, 2026-11-13) logged 41.
2. **Those runs cover at least two repos, and one of them is a graph of several tasks.**
3. **A bug hunt finds no HIGH**, and nothing that lets a commit pass a check it should fail.
4. **A small task costs less than a price set after the second run**, measured from that
   run's telemetry on the recommended models.
5. **Fourteen days with no release that stops an existing project.**

---

## The queue

The order of work, top to bottom, and the only one: the open phases below follow it. Set
2026-11-10 (Marc approved the roadmap review of that date): prove Sparkle on a real project,
show what it costs, and make the first hour a new team spends with it honest, before adding
anything new. Sparkle has no users yet, so new commands, agents and gates wait in § Parked until
a user or a real run asks for them. The rule from 2026-11-03 still holds: reduce surface and
raise quality, for Sparkle itself and for the projects it runs on.

| # | Phase | Why here | Waits on |
|---:|---|---|---|
| | **First: prove it, price it, make it honest** | | |
| 1 | 105 — The cost of a run (+ 43's harness cap) | $7.39 and 18 minutes for a ten-line flag is the first number a new team sees. The Sonnet baseline, a clean benchmark config, a cost beside each kept step and the harness's spend cap need no real run. | — |
| 2 | 69 — The project profile: prove it | Built in 21.0.0. Proven by Phase 15's ignite rerun on Story Complete, then two more repos. | — |
| 3 | 70 — The Iron Law on bug fixes | A bug fix through `/sparkle:build` gets a checked root cause. A Scout field marks a bug, so it does not wait on Phase 60. | — |
| 4 | 77 — Evidence at the human gate: the cheap half (+ 1b) | Four small swaps of a self-report for a fact: the runner's own summary line, one line per acceptance criterion, a "what is left for you to judge" line, and `Where it deviated` built from the task file. | — |
| 5 | 112 — Trust across the lifecycle, starting with spec | Build's trust is proven; spec's is asserted. Acceptance criteria become the thread: testable, reviewed with fresh eyes, approved on record, each traced to the test that proves it. Shares two items with 77. | — |
| | **Adoption** | | |
| 6 | 106 — Ready for a team outside | The gaps a new adopter hits first: access, prerequisites, a price, a way back out, a stability promise. | — |
| 7 | 107 — Scout's plan as a picture | The plan the human approves, drawn by a script as a page they can click through. | — |
| | **Next** | | |
| 8 | 82 — Grounding guard (+ 39) | Tier 2 proof that the files, lines and names an agent cites exist. One script, no command. | — |
| 9 | 49 — Human-centered docs | "It's working if" and honest limits per command group help a newcomer most. | — |
| 10 | 94 — Sparkle's own docs | Quote the hook paths (a ten-minute fix), then the sweep's leftovers. | — |
| 11 | 38 — Lint inside the TDD loop | Catches lint and type errors while the agent still holds the context. | — |
| 12 | 23 — Behavioural prompt edits | The severity fast path, and two edits to re-check on current models. | — |
| 13 | 99 — A repo map at ignite | Decide the extraction tool early: the answer may delete five C4 agents, which changes Phase 68. | — |
| | **After the first real run** | | |
| 14 | 14 — The benchmark harness | The eval gate the lossy work needs. Phase 15's project can be the bigger test project. | — |
| 15 | 27 — Subagent roster audit | Can remove agents. Measures each by the turns it removes. | 14 |
| 16 | 28 — Agent descriptions | Written once, against the roster 27 leaves. | 27 |
| 17 | 22 — Outcome-based evidence | The one owner of outcome labels. Ranking rules on outcomes needs real history. | — |
| 18 | 88 — Learned rules become checks | Needs a real `_learned/` corpus. Shrinks prose rules when it lands. | — |
| 19 | 43 — Spend circuit breaker: the rest | The interactive cap, the spend-since-commit check, a turn budget per agent. | 105 |
| 20 | 11 — Cut context weight: the lossy half | Each cut needs a measurement that it did not make the output worse. | 14 |
| 21 | 55 — Grounding the feedback loops | Vertical slices, `verify` → `spec`, and verify between phases. | — |
| 22 | 33 — Large-codebase remainder | Sparse worktrees and shared dependency folders matter for real teams. | — |
| 23 | 87 — The quality programme: what is left | Five waiting items (two left from Phase 111), plus Phase 40's three. | See phase |
| | **Small, lower impact** | | |
| 24 | 68 — Golden evals for the Haiku agents | Run the three built evals live once; no more C4 evals until 99 decides which C4 agents stay. | 99 |
| 25 | 56 — Context selection for review | Two small items; the rules record helps 22. | — |
| 26 | 75 — Bounded fix authority | Saves one redispatch per glossary rename. | — |
| 27 | 76 — Engineered handoffs | Pays only on builds with several phases. | — |
| 28 | 91 — API spec-versus-code drift | Code-first projects only. | — |
| 29 | 46 — Grilling: measure it | The rounds shipped in 23.0.0; measure the round-trips they save. | 14 |
| 30 | 18 — Story Complete seam 2 | 18b waits on Story Complete's first real Continuity run. | Story Complete |

---

## Phase 105 — The cost of a run: what the Hello World baseline showed

The 19.28.0 baseline (`benchmark/baselines/hello-world-19.28.0.json`, run b, 2026-11-09) cost
$7.39 for a ten-line `--shout` flag. The agent that wrote the code, the TDD agent, cost $0.32. The
main session cost $5.31: on Opus, it re-read a context that grew from 95k to 255k tokens across 65
turns (11.9M cache-read tokens, $2.37), wrote 241k tokens to the cache ($1.93) and wrote 50k
tokens of output ($1.01). The other agents cost $1.76: adversarial (Opus) $0.87, Scout (Opus)
$0.52, standards $0.35, verifier $0.02. Each agent's first call carried 56k to 78k tokens before
any work; Scout's prompt was 107 tokens. Analysis from the run's transcripts (Marc, 2026-11-09).
A Hello World task is the worst case: the process costs about the same whatever the change, so
re-measure on the Phase 15 run before acting on a number.

**Scout's plan**

- [ ] **Scout's estimate counts the workflow, not only the work.** Scout estimated 40,000 tokens
      and the session peaked at 255,000 (the close-out's "peak context 6.09x the estimate"),
      because `est_context_tokens` sizes the files a task touches plus room to reason, while the
      real context is mostly fixed: the session's start, Sparkle's step guides, each agent's
      result and the lens text. Make the estimate a measured overhead for each step the task
      keeps, plus the work. Until then the budget gate (G8) checks the wrong number, and the
      "long session" signal (over 200k, which raises effort) cannot fire for a small task that
      still passes 200k. `scout-misses.sh` alone will not fix this: every task misses by the same
      fixed amount, so the miss says nothing about the task. Take the overheads from the
      benchmark and check them against the Phase 15 run.
- [ ] **Each step in Scout's approval table shows what it is expected to cost.** Scout kept all
      four quality steps for a three-file flag; the standards and adversarial agents cost about
      $1.20, plus roughly $1 more in the main session (reading the step guides, re-typing the
      lens text). Show an estimated cost beside each kept step, from the same measured overheads,
      so the human sees the price of each. Scout still proposes and the human still decides;
      dropping a quality step keeps its own marked row and needs the human's yes, so no check is
      weakened.

**The main session and the agents**

- [ ] **The benchmark runs on Sonnet as well as Opus.** `benchmark/config.json` pins the main
      session to Opus, which costs twice what Sonnet does for every kind of token. On Sonnet the
      main session would cost about $2.65 less. Record a Sonnet baseline beside the Opus one, so
      the number a user will see is measured, and say in `benchmark/README.md` which model a
      baseline used.
- [ ] **The benchmark is isolated from the machine it runs on, and the agents' starting size is
      measured.** `--settings` adds to the user's settings rather than replacing them, so a run
      carries the user's global `CLAUDE.md`, memory, installed skills and plugins. Run with a clean
      config folder and record how much of the ~55k each agent starts with is Claude Code's own,
      how much is Sparkle's and how much was the machine's. Writing that start to the cache is
      about $0.45 per Opus agent, nearly all of Scout's $0.52.
- [ ] **Scout and the adversarial agent can run on Sonnet for a small task.** Both are set to Opus
      in their own files whatever the task; together they cost $1.39 here. Let Scout's numbers
      pick their model the way `context/model-map.md` picks the TDD agent's, with Opus kept for a
      design question or two risk signals.
- [ ] **Ignite's and c4's Sonnet pin lasts the whole command.** On the Chronium ignite run
      (2026-11-14, $4.04) the pin held for the first turn only: two agent hand-backs and a
      background task notification each started a new turn, and those ran on the session model,
      Opus, for $2.89 of the cost. A command's `model` applies to the turn it starts and the
      session model returns at the next prompt (`context/model-selection-strategy.md`), and a
      hand-back is a next prompt. Probe first: can a command make its own dispatches finish
      inside its turn. Yes: keep the pin and do that in ignite and c4. No: drop both pins for a
      Sonnet recommendation with `session-notice.sh`'s one-line warning, like build, verify and
      close. Then check it: every request of an ignite session on Sonnet. Marc chose this order
      on 2026-11-14.
- [ ] **The lenses reach the standards agent without the model re-typing them.**
      `quality-lenses.sh --inject` printed the lens and rule text (10.7k tokens) and the main
      session copied it into the agent's prompt as output: one turn of 17k output tokens, about
      $0.80 with the context it adds to later turns. The copy is what lets commit-guard C7 prove
      every lens was sent, so a fix must keep that proof (a design question first, not a quick fix).
**Measuring and capping cost** (merged 2026-11-10 from Phases 14 and 43)

- [ ] **Turns removed per dispatch**, so whether a subagent is worth it is measured rather than
      argued (Phase 27's metric). `metrics.py` reports a per-dispatch `delegation_margin_usd`
      estimate (schema 2, see `benchmark/README.md`); measuring it directly needs a paired
      delegated and inline run, which does not exist yet.
- [ ] **A cap on every benchmark run.** Wire `--max-turns`, and `--max-budget-usd` if it applies,
      into `benchmark/harness.py`'s `build_claude_argv`, set per `RunConfig`, not hardcoded. The
      dollar flag is a hard ceiling that counts subagent spend
      ([CLI reference](https://code.claude.com/docs/en/cli-reference.md)), but the harness's own
      module docstring says it never passes it, calling it API-billing-specific, and the harness
      runs on subscription auth only. Check that claim against the docs first; if it holds, cap
      by turns. Either way it is the first evidence of a sane default ceiling for Phase 43.

---

## Phase 69 — The project profile: prove it on real repos

Added 2026-09-09; the build landed in 21.0.0 (see `CHANGELOG.md`): `.sparkle/profile.md` replaces
`product.md`, `standards.md`, `architecture.md` and `technology.md`, ignite asks about each gap
instead of filling it, `scripts/profile-check.sh` checks the profile (P1-P9, `--provenance`), and
`tests/context/profile-readers.test.sh` keeps the four old files from coming back. Design:
the 2026-11-11 Phase 69 design note (approved by Marc that day). What is left is proof.

- [ ] Re-run ignite against 3 differently-shaped real brownfield repos (e.g. a TS web app, an
      IaC/Terraform repo, a data/ML pipeline), Story Complete first under Phase 15. Per run,
      measure: lines of generated prose, `profile-check.sh --provenance`'s copied and template
      shares, gaps asked versus answered, and silent fabrications. Target: near-zero prose, zero
      fabrication.
- [ ] **Open question:** does Sparkle check its own files for redundant, incomplete or misleading
      content? Settle it by hand on a real project before building any checker. The 2026-11-11
      low-value audit is a first pass over Sparkle itself.
- [ ] **Sparkle's `CLAUDE.md` block becomes an import.** Ignite writes the template to
      `.sparkle/CLAUDE.md` and adds one bare `@.sparkle/CLAUDE.md` line to the project's
      `CLAUDE.md` when it is not there yet. A re-run rewrites only Sparkle's own file and never
      edits the project's. This removes the `<!-- sparkle:begin -->` / `<!-- sparkle:end -->`
      markers, the awk replace and its CRLF handling, the one-marker case and the marker check
      (`context/ignite/ignite-flow.md` § Apply the Sparkle block). Claude Code loads an imported
      file with the `CLAUDE.md` that names it, resolves the path against that file, asks approval
      only for paths outside the working directory, and skips a path in backticks or quotes
      ([Import additional files](https://code.claude.com/docs/en/memory#import-additional-files)).
      Move the 25-line limit to the new file and update `tests/context/ignite-b6-h.test.sh`. No
      migration code: the old block in a project already ignited is deleted by hand. From a
      talk with Marc during the Chronium ignite run (2026-11-14).
- [ ] **The profile never holds a credential.** On the Chronium run the explorer copied the dev
      database password from a `docker-compose.yml` comment into the Run command; the secrets
      guard blocked the commit, and nothing before it noticed. One line in
      `context/ignite/brownfield-exploration.md` § COMMANDS (a command that needs a credential
      names where it lives, never its value), and a `profile-check.sh` P10 that runs the secrets
      guard's own patterns over the profile, so it fails when written. Mutant rows.
- [ ] **No `<…>` placeholder in a recorded command, except Test's file list.** Chronium's Full
      Suite first held a placeholder for the build-output file (a shell error if run), and its
      Run command still holds `<the connection string in docker-compose.yml's header comment>`.
      P8 catches `[bracketed]` filler only. Extend it to `<…>` in every command block but Test.
      Mutant rows.
- [ ] **Ignite's CI question says what the workflow checks.** The per-PR question on Chronium
      said only "the full commit-boundary run on every PR, plus a Sparkle verdict job": no
      command or quality dimension named, so it could not be answered with knowledge.
      `scripts/quality-ci.sh` prints one plain line per command and per dimension the workflow
      runs, and what fails a PR; `context/ignite/quality-topology.md` § 4e shows that list before
      the question, for the nightly file too. A script, not the model, so no check is left out.
      Marc chose this on 2026-11-14.
- [ ] **A profile claim comes from a file in its Sources row.** Chronium's Testing › Parallelism
      said the Api tests run at 0.75x and Architecture is serial; the Api project has no
      `xunit.runner.json`, Architecture's is 0.75x, and neither file is in the testing Sources
      row. It was the one wrong bullet in about 40 claims checked. A prompt line for the
      explorer: a project whose file was not read is left out, not guessed. A transcript check
      like the standards agent's SR10 waits for a second case.
- [ ] **Open question: can reflect look back at an ignite?** `/sparkle:reflect` takes a task slug,
      and ignite is not a task, so an ignite run's lessons reach nobody unless a person writes
      them down. Decide later whether reflect takes `ignite` as a target. Reflect stays its own
      command. Marc chose a roadmap line, not a build, on 2026-11-14.

---

## Phase 70 — The Iron Law on build's bug-fix path, loaded only when it is a bug

Added 2026-09-10, found while shipping Phase 47 (7.5.0); restated 2026-11-03; re-pointed at
`/sparkle:build` on 2026-11-10, when 20.0.0 folded `/sparkle:task` into it (Phase 110). A bug fix is
usually a task that drops `spec`, and build runs it in one pass (`context/build-steps/spec-dropped.md`),
but the first `build-tdd-agent` dispatch runs plain RED→GREEN. The agent reads `context/iron-law.md` only on fix-loop re-entry
(`agents/build-tdd-agent.md` § Handling Test Failures), so a bug fix gets a test and a patch with no
root cause, no iteration record and no `scripts/investigation-guard.sh`. This is the one path where
building a reproduction from nothing (Phase 47's catalog) matters most, and it never reaches it.

**Load it as needed, not always.** Typos and config changes have no defect to diagnose, so they keep
today's path and pay nothing: the same pay-only-when-fixing rule the agent already follows on
re-entry.

- [ ] **Decide what marks a task as a bug fix.** The question that used to decide it
      (the complexity evaluation's Q1, *"Is this a bug fix, typo, or simple config change?"*) was
      deleted with the levels in 10.0.0. Use a field Scout sets when the request
      reports broken behaviour (the roadmap review's choice, 2026-11-10), so this does not wait
      on Phase 60's work-item types; it adds no new judgment to the command. Typo and config tasks dispatch exactly as
      today.
- [ ] **In defect mode, `build-tdd-agent` reads `iron-law.md` first and runs its four phases
      before GREEN.** The RED test is phase 1's reproduction (catalog rung 1), so the shapes
      already line up: the failing test is written, the root cause is established and
      falsifiably checked, and only then does code change. The agent applies `iron-law.md`'s
      own § When this applies carve-out, so a bug whose cause arrives with its report gets the
      short honest record, not a manufactured investigation.
- [ ] **Gate the record the way the build pipeline does.** The agent appends the iteration
      record to a `.sparkle/.test-logs/` file. `/sparkle:build` runs
      `scripts/investigation-guard.sh` over it before the commit step. The command runs it,
      never the agent being checked, per `iron-law.md` § The check. Without the gate, the
      requirement is unchecked prose.
- [ ] **Decide what an escalation does when spec is dropped.** When the investigation escalates
      (the bug will not reproduce, or its cause lies outside the task's files), `/sparkle:build`
      should stop before committing and say why, then offer re-scoping through Scout (which can
      keep `spec` this time). It should not commit an unexplained patch.
- [ ] **Prove it on a real bug-fix run**: confirm the defect-mode dispatch fires, the guard runs,
      and a typo task still takes the untouched path. `scripts/hello-world-check.sh` or a bug-fix
      variant of its fixture.

---

## Phase 77 — Evidence and attention at the human gate

Added 2026-09-17. Three disciplines aim at one problem: don't let a verdict be a self-report,
don't let a clean-looking gate hide what it didn't check, and tell the human what is actually
left for their judgment once the mechanical checks are done. Phase 62's trust package tackles
the third structurally; the first two are gaps underneath it. **This is the one phase for the
evidence the human gate shows** (2026-11-10): Phase 1b's deviation item and Phase 82's two open
questions moved here. The per-finding verdict moved to Phase 22, which owns outcome labels.

**The cheap half — first** (queue row 5). Each swaps a self-report for a fact.

- [ ] **Raw evidence, not a paraphrase, in the verifier's return.** `agents/build-verifier-agent.md`
      says "Never paste full logs into your return" and returns a compact structured verdict the
      build session trusts without re-running anything. That is the right token trade, but it
      makes the verdict an unverified self-report. Require the verifier to quote the test
      runner's own final summary line verbatim (e.g. `"142 passed, 0 failed"`) beside its
      structured counts, so a fabricated or wrong claim has one line of raw ground truth next to it.
- [ ] **One line per acceptance criterion in the trust package.** Added 2026-10-22 from Skill
      Bill's audit stage. `context/acceptance-criteria-requirements.md` tells the TDD agent to
      write a test for every criterion, but `context/close/trust-package.md` never mentions
      acceptance criteria (checked 2026-11-10), so nothing reports which criterion has which
      passing test. Render `AC-id → test → result` from the task file and the test run,
      transcribed, nothing computed by a model. A criterion with no test is listed as such.
      Phase 18b's universe-side continuity stays blocked as before.
- [ ] **Tell the human what's left, not just that everything is green.**
      `context/build-steps/completion-checklists.md`'s Phase Completion Checklist is a wall of
      `[x]` mechanical checks plus a `Next likely:` breadcrumb. Add one line: the mechanical checks
      (tests, build, lint, standards, adversarial) passed; what is left is whether the decisions
      match intent. A wall of green invites rubber-stamping, which defeats the gate.
- [ ] **Fill `Where it deviated` from the task file, not from the agent** (from Phase 1b).
      `context/pr-conventions.md` § 2.1 makes the beat mandatory for Sparkle-harnessed projects,
      but it is self-reported. The task file's phases and per-phase Trust Ledger blocks record
      what was built (`scripts/phase-approval-check.sh` already reads both); a body claiming three
      phases where they record four becomes a blocking failure. Do not wire self-reported
      deviations to a validator.

**The rest.**

- [ ] **A third verdict state for what is now folded silently into a PASS.**
      `build-verifier-agent`'s `preexisting_failures`, `build-standards-agent`'s Major findings and
      "PASS WITH DEFERRED UPGRADES", the adversarial verifier's mutation survivors and Phase 18a's
      `spec: pass-with-warnings` are all "not blocking, but worth surfacing", each a different
      ad-hoc field inside a binary verdict. Add one shared `WARN` value beside `PASS`/`FAIL`, so
      these render as a real third state in the Trust Ledger. The Tier 0 scripts keep their
      0/1/2 exit codes. Renaming `PASS`/`FAIL` to `GREEN`/`RED` was considered and rejected: about
      46 files use them as literal, test-asserted strings.
- [ ] **Name the adversarial verifier's own blind spot.** A clean mutation-kill score proves the
      tests catch a *broken* implementation, not that nothing was *missing*: a mutant can only be
      planted where code exists. Add one sentence to `build-adversarial-verifier-agent.md`'s Hard
      Rules, so a `CLEAN` verdict is not over-read.
- [ ] **Should the phase gate show the phase's evidence?** (from Phase 82). `commands/build.md`
      Step 12 asks "Approve phase N?" with no survivors, no standards result and no "not covered"
      list beside it; the trust package appears only at close. Decide whether the gate shows the
      phase's ledger block.
- [ ] **Trust package sums are model arithmetic** (from Phase 82). `context/close/trust-package.md`
      has the model sum verifier and adversarial fields across phases, from a Trust Ledger that is
      already structured YAML (`templates/task-template.md` § Trust Ledger). A script could render
      every line except `### Not covered`, replacing a model step. Check a few real packages
      against their ledgers first (Phase 15), and whether the verbatim summary line above makes it moot.
- [ ] **Tie each agent review to the code it reviewed.** Added 2026-11-14 (bug hunt 2026-11-13,
      CR-8). A proof counts only for the code it ran on, so only code that changed since its last
      proof needs proving again: unchanged code keeps its proof and is not re-run. C10 already
      holds test runs to this (each run carries a code hash), and kept readings do too. Agent
      reviews do not:
      `hooks/dispatch-record.sh` logs no code state, so C6, C7 and C8 accept the last standards or
      adversarial dispatch since the phase began, even when the code changed after it. A mutation
      score from Step 8b, or a standards pass from 8a, can describe code that is no longer there,
      and the prompt's "run 8a again after an 8b fix" is not checked. Two tasks built side by side
      (`max_parallel` above 1) widen it: each proves its work on its own branch, and nothing
      proves it again once the other merges. Record a code hash with each dispatch; C6 requires
      a standards and adversarial dispatch covering each file changed since the last one. A late
      fix then re-runs only the reviews of what it touched; mutation testing covers only changed
      code that no mutation run has covered yet.

### Parked: the picture half (was Phase 84)

*Merged 2026-11-03; parked 2026-11-10 until the cheap half and Phase 82 land.* From HumanLayer's
[`show-me` skill](https://github.com/humanlayer/skills/blob/main/plugins/show-me/skills/show-me/SKILL.md):
show the *shape* of a change at the gate with the smallest view that makes the point, beside the
sentence it supports, so a reviewer does not rebuild it from a diff. Diff-shaped text and Mermaid
render in a pull request ([GitHub Docs](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/creating-diagrams)).
The catch: every picture the skill draws comes from the model's recall, so it is only worth
having if each named file and function is checked (Phase 82's `--anchors`).

| View | Source | Checkable by |
|---|---|---|
| File-tree diff | `git diff --name-status` | Generated by script, no model (Rule 0) |
| Code diff for a state or control-flow change | the diff itself | Already the diff |
| Call-tree diff | changed call sites | A parser where one exists; otherwise the model drafts and `--anchors` checks each name |
| Sequence or flow Mermaid | model judgment | Node names by `--anchors`; arrows labelled as the model's reading |

- [ ] Script the file-tree diff from `git diff --name-status` (Tier 0). It needs no model and no
      guard, so it can ship first, alone.
- [ ] Everything model-drawn after Phase 82, with `--anchors` run over it before it is written.
- [ ] A view chosen by work-item type (Phase 60) where the skill leaves it to judgment.
- [ ] **Open: is the trust package the right home, or does a diagram bloat it?** Phase 62
      shipped it as one screen. Measure on two or three real packages first. Marc to rule.
- [ ] **Open: a richer view linked from the PR?** The default stays in the PR body (text,
      Mermaid, `<details>`), which works on any plan. A hosted page for a private repo is private
      only on GitHub Enterprise Cloud ([Pages visibility](https://docs.github.com/en/pages/getting-started-with-github-pages/changing-the-visibility-of-your-github-pages-site)).
      Treat it as opt-in and decide it on its own merits. Marc to rule.
- Left out: the skill as a command, its HTML-opens-a-browser option, and diagrams for agents.

---

## Phase 112 — Trust across the lifecycle, starting with spec

Added 2026-11-13 (Marc). Build's trust is proven: hooks record what ran and `commit-guard.sh`
refuses what did not. Spec's trust is mostly asserted: a person approves it, and scripts check its
shape (G17, `taxonomy-lint.sh` T-001 to T-010), not its quality. Verify and close sit between.
The goal is one chain a reviewer can follow, with acceptance criteria as the thread: spec writes
testable, numbered criteria, reviewed with fresh eyes and approved on record; build proves each
one with a test that failed first; verify sees each one working; close generates one package
showing the chain. This matters more as `max_parallel` rises: the spec is then the main thing a
person reviews (Ideas not scheduled, "The review model for parallel runs").

What spec has today: questions in rounds, facts looked up, disagreements with the code or glossary
raised (`context/spec/feature-spec.md`); graded research evidence and a challenger
(`context/spec/research.md`, research stage only); success criteria each covered by a task
(G17); the Story Complete gate, opt-in (`scripts/spec-gate.sh`).

**Spec — first.**

- [ ] **Each acceptance criterion traced to the test that proves it.** The thread every other
      item hangs off. Tests name the AC id they prove; a script checks every AC has at least one,
      and C10's run records show it failed before it passed. Gives `traceability` (no checker
      today, off) its checker. Phase 77's "one line per acceptance criterion in the trust package"
      is the rendering half of this item: build them together.
- [ ] **A criterion must be testable.** `taxonomy-lint.sh` passes "the page loads quickly". Add a
      rule: every AC states an observable result, and a short list of vague words ("properly",
      "correctly", "fast", "user-friendly") fails it, the way `docs-style-check.sh` fails filler
      words. Tier 0.
- [ ] **A spec trust package.** What the person approves comes with its own short block: the
      decisions and their reasons, the assumptions made, which questions facts settled and which
      the person did, and a `Not covered` list that may not be empty (out of scope, known
      unknowns). Its presence checked the way `pr-body-guard.sh` B4 checks build's package.
- [ ] **Fresh eyes on the spec before approval.** Build has the adversarial verifier; spec has
      its author and the person. Point `research-challenge-agent`'s assumptions-audit mode at the
      feature spec before approval: ambiguous criteria, missing error cases, contradictions with
      the code. Reuses an agent; adds none.
- [ ] **Record the approval.** Who approved which version of the spec, kept the way build's phase
      gates keep `phase_gate`, so verify and close can show the work matched an approved spec.

**Verify and close — after spec.**

- [ ] **Verify sees each criterion working.** Tie E2E journeys and the real-entry-point run to AC
      ids, so "every criterion was seen working by a user-like run" can be shown. Needs the first
      spec item.
- [ ] **Close generates the trust package.** Today the model transcribes it
      (`context/close/trust-package.md`: "it transcribes and cites; it computes nothing") and B4
      checks only that its sections exist; `quality-evidence.sh --render` already renders part.
      Generate the whole package by script, AC chain included. Overlaps Phase 77's "Trust package
      sums are model arithmetic": one fix for both.

---

## Phase 106 — Ready for a team outside: the gaps a new adopter hits first

Added 2026-11-10, from the roadmap review of that date. No other phase covers these, and each one
is met in a new team's first hour, before any gate runs. Most are short docs changes; the
first is a decision. Findings under `docs/guiding-principles.md` Lens 3 (what ties Sparkle to
Claude Code) are logged here too (Marc, 2026-11-10), since they decide who else can run it.

- [ ] **Access.** Both repositories are private (`README.md` says so), so no team outside can
      install Sparkle today, although `LICENSE` is MIT. Keeping them private is Marc's decision
      for now; this item records it, so the gap is a known choice and not an oversight. Revisit
      before inviting anyone.
- [ ] **Prerequisites up front.** `README.md` lists them only under § Installation Guide, far
      down the page. Put bash, git, `gh` (authenticated), `jq` and Python at the top, say that
      on Windows bash means Git Bash, and say what happens without each: without `jq` the hooks
      allow everything, without `gh` ignite and close stop.
- [ ] **A price before the first task.** The README says "Cheaper where it counts"; the newest
      baseline is $7.39 and 18 minutes for a ten-line change (Phase 105). State the measured cost
      of a small task, its model, and what drives it, and keep the number in step with the
      baseline.
- [ ] **A way back out.** Write down how to remove Sparkle from a project: the `.sparkle/`
      folder, the metadata branch, the generated workflows, the `CLAUDE.md` block between its
      markers, and the settings ignite merged.
- [ ] **A stability promise.** Sparkle is at major 19 with no backwards compatibility yet. Say
      how often a major version may break a project and how to move to the next one, before
      anyone outside depends on it.
- [ ] **Say "Definition of Done".** Present `.sparkle/quality.md` and the quality steps as the
      project's Definition of Done in the README, the user guide, the field guide and the
      template's opening (`templates/quality-template.md`): one bar every task clears, beside
      each task's own acceptance criteria. A Scrum team already knows the idea
      ([Scrum.org](https://www.scrum.org/resources/what-definition-done)); the words "quality
      topology" can stay for the file format. Use "success criteria" for a feature and
      "acceptance criteria" for a task in the same places (Phase 109).
- [ ] **The README describes today's flow.** § The Ideas Behind It still says
      `spec → build → verify → learn → land`, the old five-lane shape. Today's stages are spec,
      build, verify and close (Phase 101). Phase 94 tracks the same fix for the field guide.

**Done when** a reader of `README.md` alone knows whether they can get Sparkle, what to install,
what a task costs, and how to leave.

---

## Phase 107 — Scout's plan as a picture: an interactive page drawn from the graph

Added 2026-11-10 (Marc): "Scout makes a plan of sessions, and it can also create a dependency map
of which sessions depend on which other sessions, which means it can make a visual project plan.
That would be much better to review." Scout's approved graph (`tasks:` in
`.sparkle/roadmap/<feat-slug>.md`) already holds each task's `blocked_by`, the steps it keeps and
drops with reasons, its measured tokens and its estimate; `scripts/scout-ready.sh` adds done, in
progress (owner, step), ready or blocked from git. Today `context/scout.md` § S5 shows the human
only a text table at the approval gate, and nothing draws the graph.

**Goal.** A picture of the plan: tasks as boxes, `blocked_by` as arrows, each task's steps,
budget and status on it. Used at Scout's approval gate and by `/sparkle:go status`.

**Format: a self-contained HTML page** (Marc, 2026-11-10), because it can be interactive: click a
task to see its steps, files, budget and its dropped steps with their reasons; filter by status.

- [ ] **A script draws it, never the model.** It writes the page from the graph and
      `scout-ready.sh`'s output, so the picture cannot disagree with the plan.
      It draws from a script's rows, the way `quality-profile.sh --rows` feeds its readers.
- [ ] **Self-contained:** no external loads (scripts, fonts, styles), so it works offline and
      opened as a local file.
- [ ] **Where it lives:** `.sparkle/.local/`, gitignored and regenerated on demand, never a
      source of truth.
- [ ] Show its path at the approval gate and in `/sparkle:go status`, beside the text table,
      which stays.

**Not this phase:** a static Mermaid block in the `sparkle/admin` PR body, which could come
later. A later version of the page may add what dropped Phase 80 wanted: which features sit in
which version, and how far along each is. It adds no command either way.

**Done when** a human can approve a Scout graph from the page alone, and a test shows the page
carries every task, arrow and dropped-step reason the graph holds.

---

## Phase 82 — Grounding guard: check that what an agent cites is true, not only that it cited

Added 2026-09-21 (Marc), from an audit of Sparkle against six hallucination-reduction
practices (low-hallucination model, tool calls over recall, retrieval, enforced citations, a
judge step, human review). Sparkle already meets most of them, and its own determinism ladder
(§ The organizing principle) states the missing move: **Tier 2, the model proposes and a script
verifies.** Agents are told to cite, and nothing computes whether the citation is real.

**The gap, verified on disk.** No script under `scripts/` resolves a `file:line` anchor.
`agents/build-standards-agent.md` and `agents/build-adversarial-verifier-agent.md` must anchor
every finding to a `file:line`; the build session relays them unchecked. `agents/c4-code-agent.md`
carries a checklist item ("No invented functions or classes — cross-check by grepping their
names back in the source") that is a prompt, so the agent grades its own work.
`agents/c4-verifier-agent.md` re-derives coverage, drift, IaC, entities and lifecycle
independently, but never re-checks an identifier a `c4-code` doc names. `c4-code` runs on Haiku
and its output is what every later C4 agent and every dispatched agent reads as ground truth.
`context/evidence-brief-contract.md` § Source verifiability names rules a script can compute (an
arXiv ID dated after today, an A/B row with no link), but the lane agent flags its own rows and
synthesis trusts the flag.

**What this phase is not.** Four neighbours already own adjacent problems; this phase reuses
their pieces and does not restate them.

| Neighbour | Owns | Boundary |
|---|---|---|
| Phase 39 (merged below) | Keeping line numbers out of lasting docs (`scripts/line-cite-check.sh`) | A line number is fine only in short-lived output read at once, such as a review finding; this phase checks those anchors *exist and are in range* at the moment an agent emits them. Reuse the `path:N` grammar, `scripts/lib/citations.awk`; do not define a second one. |
| Phase 56 | Who selects the reviewer's context | Untouched. See the correction item below. |
| Phase 22 | `evidence_count` as a self-report | Untouched. A learned rule pointing at a real reflection proves the reflection exists, not that the lesson is right, so it is not built here. |
| Phase 77 | The verifier quoting the test runner's own summary line | Untouched. |

**Work.**
- [ ] `scripts/citation-guard.sh`, Tier 2, exit 0/1/2, **no override flag** (Phase 2's rule: a
      gate the caller can self-waive is not a gate). Bash, like `adversarial-guard.sh` and its
      other siblings, unless identifier extraction outgrows it. Three modes:
  - [ ] `--anchors <report> <commit>` — every `file:line` in a standards or adversarial return,
        and every `survivors:` entry in a Trust Ledger block, names a file that exists at
        `<commit>` and a line inside it.
  - [ ] `--c4-code <doc> <src-dir>` — every backticked function, class and event name in a
        `c4-code` doc appears in that directory's source. Language-specific extraction is the
        hard part. `context/c4-term-extraction.md` § Per-language extraction patterns is the
        nearest starting point, but it extracts glossary terms, not identifiers, so expect to
        extend it. Say which languages the first version covers.
  - [ ] `--brief <evidence-brief>` — the offline rules from `evidence-brief-contract.md`: a
        future-dated identifier, an A/B row with no link or `file:line`. Network resolution
        stays with the lane agent, which fetches; the script flags only what it can compute.
- [ ] Wire it where its siblings sit. The `/sparkle:build` session runs it, never the agent being
      checked: after Steps 8a and 8b, after each `c4-code` agent returns in
      `commands/c4.md`, and between Phase 1 and Phase 2 in `commands/research.md`. Add it to
      `context/phase-gates.md` and to the guard list in `context/model-selection-strategy.md`
      § Rule 0.
- [ ] A failed anchor sends the finding back to the agent that wrote it, once; a second failure
      escalates to the human. Nothing is silently dropped, because an unverifiable finding may
      still be a real one.
- [ ] Tests: one fixture per mode with a passing case, a fabricated anchor, an off-by-range
      line, and an identifier that exists only in a comment. `bash tests/run.sh citation-guard`.
- [ ] `--c4-code` is also the grader Phase 68 lacks for `c4-code`, the Haiku agent with the
      most exposure to invented identifiers. Add it there once both exist.
- [ ] Ship: `reference-guard.sh`, `bash tests/run.sh`, changelog, minor bump.

The two open questions that were here (the trust package's model arithmetic, and whether the
phase gate shows the phase's evidence) moved to Phase 77 on 2026-11-10, beside the rest of the
gate's evidence.

### Merged from Phase 39 — Line numbers in lasting docs: name the code instead

*Merged 2026-11-03. Redesigned 2026-11-09 (Marc): instead of detecting stale line citations,
lasting docs do not carry them. The grounding guard reuses the citation grammar.*

Added 2026-08-18, from a conversation about managing coherent truth across an AI-engineered
codebase. Phase 22 names the constraint at the gate level — deciding what to build and learning
whether it worked run almost entirely on inference — but a comment or a memory-doc claim isn't a
gate at all. It's written once, at commit time, and nothing ever asks later whether the code it
describes has since moved. Re-grounding every such claim on every change isn't viable at any
scale; re-grounding *none* of them until a human happens to notice is what Sparkle does today.

**The gap, verified on disk.** `/sparkle:build` Step 10 writes doc updates scoped to the task's
own diff, at commit time — push-based grounding on the way in, with no pass that later checks whether those claims are still true. `/sparkle:c4` is the closest thing
to a staleness check Sparkle has, and it works by full regenerate-and-diff (bottom-up from
code), on demand only — not incremental, not triggered by drift, and not something a comment or
a `standards.md` claim participates in at all.

**The design (Marc, 2026-11-09).** A doc that points at a specific line goes stale almost at
once, and detecting that afterwards only says "maybe". Lasting docs name the file plus a function,
heading or section instead: a name survives edits and can be searched for. A line number is fine
only in short-lived output read at once (a review finding, which this phase's `--anchors`
checks) or in a link pinned to a commit.

**Shipped in 19.29.0** (see `CHANGELOG.md`): the grammar (`scripts/lib/citations.awk`), the
advisory check `scripts/line-cite-check.sh`, `/sparkle:doctor` C19, and the documentation agent
told to name, not number. Rewriting this repo's own old citations is Phase 94's.

- [ ] **Run it where docs are written, not only in doctor.** A lasting doc a task touches could
      be checked in the build session after the documentation agent returns (Step 10) and in
      build's one pass for a task that drops spec, reading only the docs the change touched. Decide whether
      that reports or sends the list back to the documentation agent once.
- [ ] **Read it as documentation-accuracy's checker** for a project's docs (Phase 87's family 7
      item), once a reading that counts line citations is wanted there.

---

## Phase 49 — Human-centered docs: verification signals and honest limitations

Added 2026-08-23, from a review of mattpocock/skills' per-skill human-facing docs (see
[`docs/engineering/diagnosing-bugs.md`](https://github.com/mattpocock/skills/blob/main/docs/engineering/diagnosing-bugs.md)
for the concrete template: What it does / When to reach for it / Common questions / It's working
if / Where it fits) and against `story-complete/docs/AUTHORING-GUIDE.generated.md`, which is
generated by `tools/nsm_context.py` directly from `nsm/meta.*.yaml` rather than hand-written —
proof the "derive human docs from the schema, don't hand-maintain them" pattern already works on
the other side of the unification.

`docs/user-guide.md` §8 is one hand-maintained table per command group. Two gaps matter more than
whether Sparkle should have 19 new per-command pages: nothing tells a human what correct operation
*looks like* for a command (no "It's working if"), and the FAQ is purely mechanical troubleshooting
with no candid limitations content — even though `ROADMAP.md` already records plenty (e.g. that
the subagent roster has never been benchmarked against its dispatch cost, Phase 27; that nothing
yet checks whether a learned rule made outcomes better, Phase 22) that a reader of the user guide
never sees. The generator item that was here was dropped 2026-11-10: `scripts/command-table-check.sh`
already holds the command tables to each command's `description:`.

- [ ] **Add an "It's working if" subsection under each command group** in `user-guide.md` §8: 2-4
      observable signals a human can check without reading source. E.g. for `/sparkle:build`: it
      stopped for your review before committing; the task file has a Trust Ledger block for the
      phase; TDD showed RED before GREEN in the transcript.
- [ ] **Add a "Common questions" subsection per command group, sourced from `ROADMAP.md`'s own
      recorded findings, not invented.** Surfacing that the subagent roster has never been
      benchmarked against its dispatch cost (Phase 27) is the same kind of candid limitation mattpocock's docs cite by
      GitHub issue number — Sparkle's equivalent citation is a `ROADMAP.md` phase name, which
      already exists for nearly every open gap worth admitting to a reader.
- [ ] **Do not build a separate page per command.** The four-section template earns its place as
      a subsection within the existing single-file `user-guide.md` — matches this repo's own
      preference for removing surface area over adding it, and the content value (verification
      signals, honest limitations) is independent of whether it lives in one file or fifteen.

---

## Phase 94 — Sparkle's own docs and agent files: measure the drift, then check it

Added 2026-10-22 (Marc: "doc drift of this project"). The same idea for projects Sparkle builds is
a quality dimension (Phase 87's documentation-accuracy entry). This phase is Sparkle's own files.

**Intent.** After this phase the claims Sparkle's docs make about the plugin (what exists, how
many, which version, what each command does) are checked against the repo by a script, or are
generated from it, so a release cannot ship with a guide describing a previous version.

**Measured 2026-10-22, so the work is aimed at what actually drifts.**

- File listings are clean. Every `.md`, `.sh`, `.yaml`, `.py` and `.json` file in `agents/`,
  `commands/`, `scripts/`, `hooks/`, `templates/` and the top of `context/` is named in `CLAUDE.md`,
  and every name its tree gives exists (the only unmatched names are pattern examples).
- The command table is partly checked. A quick script compared `CLAUDE.md`'s table to each
  command's `description:` frontmatter: 7 of 15 rows matched exactly; the other 8 did not compare
  cleanly (backtick and bold formatting), so "no drift" is not established for them. The file
  already says the table is a copy and copies drift.
- Citations drift. Phase 39's hand sweep found 10 of 28 `file:line` citations in `ROADMAP.md` wrong.
- Typed numbers will rot: `CLAUDE.md` states "464 references across 80 files" from one dated grep
  (2026-10-30; it said 468 across 83 on 2026-09-02).

**Swept 2026-11-03, at 17.0.0.** Four read-only reviews covered the README, `CLAUDE.md`, the
CLAUDE template, the user, technical and Story Complete guides, the docs under `docs/` that are
not dated records, both HTML pages and the READMEs under `benchmark/`, `tests/`, `vendor/`,
`tools/` and `skills/`. They found 39 wrong claims, 51 stale and 51 weak, fixed in one docs PR.
The classes, most common first:

- **Removed or renamed names** — plan, ship, init, `uat`, Levels, routes, test batches, the
  workflow graph and the orchestrator, each surviving in some doc after its release.
- **A release the docs did not follow** — 17.0.0's version check missing from every prologue
  list; version stamps one to eight majors old.
- **Behaviour written from memory** — learned-rule limits, the status line, `BUILD_COMPLETE`,
  a "Spike Synthesis Agent", commit-guard before the commit, a `feature link` subcommand.
- **Counts** — agents, references, tier literals, commands that own agents: all drifted.
- **Claude Code claims with no link** — about 30; the checkable ones were checked and linked.
  Two were wrong (project MCP servers live in `.mcp.json`; there is no `/plugin update`), and
  a test on 2.1.317 showed `plugin enable` reports success for a plugin that is not installed.

So the checks worth building first were names and stamps (both shipped in 19.23.0); counts are
better dropped from prose than checked.

- [ ] **What the sweep left open:** the field guide's five-lane framing (learn, land) against
      today's four stages (the README's is Phase 106's); whether `tools/context-status-line` needs WSL or works under Git Bash;
      the Claude Code claims no fetched page supported (listed in the docs PR).
- [ ] **Line citations: name the code instead.** Rewrite this repo's existing `path:N`
      citations in `ROADMAP.md` and `docs/` to the file plus the function, heading or section they
      point at (`bash scripts/line-cite-check.sh ROADMAP.md docs` lists them; 86 on 2026-11-09),
      then run that command in CI so no new one lands. Phase 82 owns the check; do not build a
      second one.
- [ ] **Act on the `agnix` spike (run 2026-11-09).** Source: <https://github.com/agent-sh/agnix>
      (Apache-2.0, Rust; npm, pip, brew and cargo installs, plus a Windows release zip). Pinned
      v0.61.0, which it says has 760 rules (170 for Claude Code). Ran from the release zip in a
      scratch folder, read-only (no `--fix`), `--format json .`: 203 files checked, 0 errors,
      9 warnings, 3 info, no crash on Windows. Sorted:
      *Real problems.* `hooks/hooks.json` writes `bash ${CLAUDE_PLUGIN_ROOT}/...` unquoted in all
      six commands (CC-HK-030): a plugin path with a space splits into words. Quote it
      (`bash "${CLAUDE_PLUGIN_ROOT}/hooks/x.sh"`) after checking the hook tests still pass.
      (The `SessionEnd` timeout half is done: 19.30.0 tells the user to set
      `CLAUDE_CODE_SESSIONEND_HOOKS_TIMEOUT_MS`.)
      *False positives.* XML-001 on `templates/options-analysis-template.md`'s `<claim>`
      and `<unknown>` are fill-in placeholders, not tags. VER-001 (no tool versions pinned) is
      advice for projects that declare `[tool_versions]`.
      *Rules that do not fit a plugin.* CC-MEM-014 (`CLAUDE.md` is 649 lines, advice is under
      200) and CC-MEM-021 (the 239-line directory tree): this file is the plugin's reference, and
      `scripts/command-table-check.sh` and the reference checks read it; the tree is deliberate.
      Decision: **skip adopting it as a gate** for now (only 2 of 12 flags were real, both
      low-risk, and it adds a binary to CI); revisit if it starts checking `commands/` or
      `agents/` frontmatter (it flagged nothing in them at this version). Fix the two
      real ones above; if adopted later, put the two doc-style rules and XML-001 in an
      `.agnix.toml` disable list rather than editing the files to please it.
- [ ] **Say what is deliberately out of scope.** Prose quality (Phases 26 and 44 own that). The
      docs of projects Sparkle builds (Phase 87).

Done in 19.23.0: the command-table check reads all three tables and the version-stamp check
(see `CHANGELOG.md`).

**Open decisions.** D1: does the check run in `.github/workflows/tests.yml`, or only in
`/sparkle:doctor` (the two checks 19.23.0 shipped run in CI, through their tests). D2: who fixes a flagged claim, the author of the change that made it stale or
a periodic sweep.

---

## Phase 38 — Per-cycle back-pressure: lint/typecheck inside the TDD loop, not only at Step 7

Added 2026-08-17, from Addy Osmani's ["Agentic Code Quality"](https://addyo.substack.com/p/agentic-code-quality) —
its "back-pressure throughout the loop, not a single review at the very end" claim, checked
against Sparkle's own build loop. The article's other claims already have a home (mutation testing
and quality as many checkable dimensions are Phase 87's); this is the one real, unclaimed gap.

**The gap, verified on disk (again 2026-11-10).** `agents/build-tdd-agent.md`'s RED→GREEN sequence
runs tests only; lint and typecheck are not mentioned in the file. `agents/build-verifier-agent.md`
(Step 7) is the first point in a phase where either runs — after the TDD agent has finished, and
after any fix loop has already iterated. A style or type violation introduced on iteration 1 of a
fix loop is invisible until Step 7, exactly the "one review at the end" shape the article calls
out, and the opposite of `context/affected-test-selection.md`'s principle of running the narrowest
relevant check as early as it can run. It is a different check from mutation testing, with a
different failure mode, so it sits beside that check, not inside it.

- [ ] **Add a scoped lint/typecheck step to `build-tdd-agent.md`'s RED→GREEN sequence**, immediately
      after GREEN is confirmed: run the project's lint and typecheck commands (already resolved
      once per build and injected, per `context/build-steps/step7-integration-verification.md`'s
      language table — do not re-derive them) scoped to the files just touched, not the full
      tree. Report `LINT: PASS|FAIL`, `TYPECHECK: PASS|FAIL|n/a`, the same terse shape as the
      existing `RED CONFIRMED` / `GREEN` lines.
- [ ] **Run the same step on the TDD agent's fix-loop re-entry** after its fix is confirmed
      passing, not just on the first-pass authoring path.
- [ ] **Scope strictly to files changed in this cycle** — never a full-tree lint/typecheck run
      inside the TDD loop. Full-tree stays Step 7's job; this step exists to catch a violation
      while the agent that introduced it still holds the context, not to duplicate the
      integration verification pass.
- [ ] **Decide the failure contract before wiring it in**: block GREEN from being reported
      complete until the violation is fixed (Tier 0, no-override, matches `commit-guard.sh`'s own
      doctrine), or surface it as a standards finding and let severity route it. Settle it
      explicitly — don't default into either.
- [ ] **Do not treat this as a reason to shrink Step 7.** The full-suite/full-tree pass stays;
      this step reduces how late a violation is caught, it does not replace the integration gate
      that also has to run against the whole phase's diff.

---

## Phase 23 — Behavioral prompt edits

These are the ones where guidance written for an earlier model now pushes the wrong way. Each is a
prompt edit, not a code change.

> **Settled by Phase 9 (2026-08-16):** an investigation step is not verification scaffolding. It is
> a precondition on acting — evidence gathered *before* an edit exists — not a re-check of work
> already produced. Delete an instruction to confirm something the model just did; keep an
> instruction to find something out before it acts.

**Closed without an edit, and not to be re-run:** *delete verification scaffolding* and *cap
delegation* (both audited 2026-08-20: no self-directed "double-check what you just wrote" prose
survived, and the dispatch surface is a fixed list, so a fan-out ceiling would duplicate it), and
*check for any path that disables thinking* (closed 2026-11-10: Opus 5.5 does not accept
`thinking: disabled`, per its [prompting guide](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-5#prompts-written-for-thinking-disabled),
and a grep of `agents/`, `commands/` and `context/` found no dispatch pinned to an older model).

- [ ] **Give severity a fast path to a human.** `context/build-steps/step8a-standards-check.md`
      escalates on the iteration count (2) or a same-failure recurrence, never on *what kind* of
      finding it is. A hardcoded credential found on iteration 1 loops through the same automatic
      TDD fix as a formatting nit. Some findings should skip the fix loop and reach a human at once,
      whatever iterations are left. (The same finding, one altitude up, was the dropped
      unattended-mode item in § Dropped.)
- [ ] **Add a scope-discipline instruction** to the TDD agent. Opus 5 could widen a task beyond
      what was asked; the documented instruction reduced this to near zero without provoking
      clarifying questions. Re-check against the current models' prompting guide before adding it.
- [ ] **Add a corrections instruction** where output is user-facing. Opus 5 narrated its own
      self-corrections at length, which reads as thrash in a build log. Re-check on current
      models first, as above.

---

## Phase 99 — A repo map at ignite, and C4 built from it by scripts where it can be

Added 2026-10-29 (Marc). Marc's position, recorded so it is not re-argued: **C4 is the right
output model** for what Sparkle knows about a codebase, and Sparkle should get there by
deterministic steps wherever it can, leaving to a model only the parts that need judgment.

**Intent.** `/sparkle:ignite` builds a repo map: a script-made list of facts about every tracked
file. Scout reads it instead of re-tracing the code each time, and `/sparkle:c4` builds its
documents from it, with scripts doing the mechanical parts that models do today. The C4 output
(the `.sparkle/c4/` documents and the blocks in `architecture.md` and `technology.md`) does not
change shape; how it is produced does.

**What it is today, sized 2026-10-29.**

- **Scout starts from nothing each run.** `scout-agent` reads code to trace a request, with up
  to 400,000 tokens of context, and `scripts/scout-measure.sh` finds each file's dependents and
  tests by searching the whole repo for the file's name stem, once per file.
- **`/sparkle:c4` is nine agents and no scripts.** `ls scripts | grep c4` is empty. Several of
  the agents do work their own descriptions call mechanical:

| Part of `/sparkle:c4` | Done by today | Could be |
|---|---|---|
| Code-level walk: files, symbols, imports per directory | `c4-code-agent` (Haiku), one per directory | a script, from the map |
| Entity and glossary merge across code docs | `c4-entity-aggregator-agent`, `c4-glossary-aggregator-agent` (Haiku): "Mechanical merge, no synthesis" | a script |
| Term filtering | a model applying the regex stoplists in `context/c4-term-extraction.md` | a script running those regexes |
| Parent/child cross-links, marker blocks | `c4-backlink-agent`, `c4-annotator-agent` (Haiku) | a script |
| Coverage and manifest-vs-disk drift | `c4-verifier-agent` (Haiku) | a script; it is a comparison |
| IaC → container inventory | a model applying `context/c4-iac-adapters.md` | a script per adapter where the format can be parsed; open below |
| Grouping into components, mapping to containers, the system context, every description | `c4-component-agent`, `c4-container-agent`, `c4-context-agent` (Sonnet) | stays a model, fed the map rather than raw code |

Staleness is already deterministic: `templates/c4-manifest-template.md` keeps a hash per walked
directory and re-walks only the ones that changed. The map should reuse that idea, not invent a
second one.

- [ ] **Define the map's contents before building it.** Per tracked file: path, language, size in
      tokens (`scout-measure.sh`'s formula, so the two never disagree), symbols it defines,
      files it references, tests that cover it, and the git blob hash. Per map: the commit it
      was built from. Write the contract down first; nothing reads assumed field names.
- [ ] **Decide how symbols and references are extracted.** This is the hard choice.
      `scout-measure.sh` deliberately rejected a per-language parser written in bash ("a third
      copy of logic that already drifts"). The candidates: regexes per language in awk (no new
      install, least accurate), universal-ctags (one install, symbols only), tree-sitter (most
      accurate, heaviest install). Sparkle's scripts need only bash and git today, so any new
      tool is a dependency every user must install; weigh that against accuracy. Record the
      choice as a design record in `docs/`.
- [ ] **Decide where the map lives.** Default: `.sparkle/.local/`, the gitignored cache, since
      the map can always be rebuilt and is never a source of truth. Commit it only if a reader
      on another machine needs it without rebuilding.
- [ ] **Build it in `/sparkle:ignite`, and keep it fresh cheaply.** Ignite builds the full map.
      Every reader first updates only the files changed since the map's commit
      (`git diff --name-only <built>..HEAD`), so no run pays for a full rebuild.
- [ ] **Point Scout at the map.** `scout-measure.sh` reads dependents and tests from it instead
      of searching per file. `scout-agent` starts its trace from the map and opens only the
      files it needs. Measure Scout's tokens per run before and after on the same requests.
- [ ] **Move C4's mechanical parts to scripts, one agent at a time.** In the table's order. For
      each: run `/sparkle:c4` on a fixture before and after, and require the same documents
      (or a diff explained line by line) at lower cost. An agent is deleted only once its
      script matches it.
- [ ] **Decide whether code-level C4 docs stay as files.** If the map holds everything a
      `c4-code-<dir>.md` says, the file may be a rendering of the map rather than something
      kept separately.
- [ ] **Say what is deliberately out of scope.** No change to the C4 output that other commands
      read. No new C4 levels. The component, container and context judgments stay with a
      model.

**Relationship to other phases.** Scout (Phase 89, done) is the map's first reader. Phase 68 waits
on this phase's decision about which C4 agents stay. Phase 30 (C4 as the SDLC spine, parked)
needs to know which C4 construct a task touches; the map can answer that from file paths. Phase 53
(Agentic Archaeology, parked) is meant to work on day one in a new repo, and a map built at ignite
is something it could start from.

---

## Phase 14 — The benchmark harness

**The harness is built and has run — see `CHANGELOG.md`.** `benchmark/harness.py`, `metrics.py`,
`compare.py` and `smoke.py` drive real `/sparkle:*` commands through headless `claude -p`, read
token counts from each message's own `usage` block rather than any model's self-report, keep
`$/turn × turns` split as a first-class output, and carry a quality gate that can veto a cost win.
It answers one question: **did this change make Sparkle cheaper or faster without reducing the
quality of what it builds?**

**It has a trustworthy number, with limits.** The baseline is the Hello World fixture
(`benchmark/fixtures/hello-world/`, a one-function CLI at a fixed commit; newest baseline
`benchmark/baselines/hello-world-19.28.0.json`). Its one task drops `spec`, so it says nothing
about work that plans or designs, and a cost difference under about 20% is noise. The same fixture
backs `scripts/hello-world-check.sh`, the pass/fail check of the command → agent → worktree →
commit → PR-gate chain. Why the harness anchors on that fixture and not the old FEAT-013 project
is in `benchmark/README.md`.

The cost items that were here moved on 2026-11-10: turns removed per dispatch to Phase 105, the
grounding ratio to Phase 22.

- [ ] **Serve as the eval gate** that `context/model-selection-strategy.md` mandates (*"eval-gate
      before lowering any agent"*), for Phase 11's single-rule test and cache measurement and
      Phase 27's roster audit. It has no trustworthy number yet for anything bigger than a
      one-file task; see the next item.
- [ ] **A test project larger than Hello World.** Added 2026-11-03 (Marc). A change in the
      front phases may not show up in a measurement on a one-file fixture. Phase 15's
      real-project run can serve; pick or build another only if it cannot. Not the dropped sweep
      fixtures (§ Dropped, Phase 89's model sweep): those were built to pick a model, this one
      tests Sparkle itself.

---

## Phase 27 — Subagent roster audit: measure by turns removed, not by count

The field's advice on subagents reads as contradictory because two different moves share one name, and they have opposite economics:

| Move | What it is | Evidence |
|---|---|---|
| **Decomposition** | Split shared-context work across specialists | Multi-agent uses **~15× the tokens of a chat** (single-agent ~4×); fan-out pays off *only* when agents work independently and each returns a 1,000–2,000-token summary. Shared-context coding is explicitly a poor fit. Cognition's *"Don't Build Multi-Agents"*; Warp and nFactorial reverted. A ~100-line single agent scores >74% on SWE-bench Verified |
| **Isolation / tiering** | Move work to a cheaper model, or keep observations out of the parent's context | Sparkle's own measurements of the old orchestrator setup (the write-up is deleted; `CHANGELOG.md` 16.4.0 records the fold) — **−52% to −61%** per large build (the old Level 3) ($119.94 → $46–57). Observation masking cut cost **52.7% with a slight quality gain**, because observations are ~84% of a turn |

**Sparkle's measured win was tiering, not decomposition** — and the repo already acted on the skeptical side: this is *"the ~15× anti-pattern,"* which is why the Test Writer + Coding merge and the 3-deep test tree flattening happened.

- [ ] **Adopt the metric: does a subagent remove more parent turns than it adds?** Prefix size is nearly free (~96% `cache_read` at 0.1×); turn count is the cost driver. A dispatch replacing eight parent turns wins even with a fat cold start; one replacing a single turn is pure loss. Phase 105 measures it (turns removed per dispatch, moved there from Phase 14), and it is the honest answer to "is this agent worth it."
- [ ] **Audit the roster against it** once the harness exists. Clear passes today:
      `build-verifier-agent`, the research lanes, `c4-code-agent`, the E2E runner.
- [ ] **Evaluate `/sparkle:close` as a decomposition candidate once the metric exists.**
      `commands/close.md` (check its current length before acting) is a mechanical, well-defined
      pipeline that dispatches no subagent at all. Its § Rule extraction extracts learnings from
      the capture (and a reflection, when there is one), merges overlapping rule files, expires
      stale bullets, promotes validated rules, prunes long files and reindexes, entirely inline in
      the main conversation. That is the same shape of work already isolated elsewhere
      (`c4-glossary-aggregator-agent` for file-merging). A real candidate by the metric above (batch text-processing, easy to summarize on
      return), but **do not build it without the measurement** — same discipline as the line
      below. Noted as a candidate only; not decomposed.
- [ ] **Measure `spec-writer-agent`.** Since 22.0.0 the Hello World task keeps `spec`, so its
      next baseline (after the roadmap is cleared) measures it. The options stage's design lenses
      run in the spec session and need a fixture with an open design question, or Phase 15.
- [ ] **Do not decompose further** without a measurement. Adding specialists is the move the evidence is against; adding tiers is the move it supports.
- [ ] **Benchmark any new tier before shipping it, never after.** The precedent is `/sparkle:auto-build`, removed in Phase 52 without ever being measured: its tier extension was labelled *"projected, not yet benchmarked"* and added a **fourth** layer of agents (command → auto-build orchestrator → build orchestrator → workers, all since removed) on an argument by analogy from the single-phase result. The single-phase −52% to −61% was measured; the extension never was, and it shipped anyway. A tier justified by analogy, running where no human looks until the end, is the most expensive place to be wrong — so this audit gates *additions*, not just the existing roster.

---

## Phase 28 — Agent descriptions

A full prompt audit of the ~32,000-line instruction surface, run 2026-08-05 against the four anti-pattern groups. **The surface is in better shape than expected, and the one systemic finding points the opposite way from intuition: the prose needs to get longer, not shorter.**

Cruft is not length. Every item below is a specific dated or under-specified instruction, not a word count.

Every agent description follows one boilerplate shape and runs 17–26 words, roughly a single sentence:

> `Checks a finished /sparkle:build phase against the project's rules, the security checklist, and the architecture — the conformance half of the old code reviewer. Dispatched by /sparkle:build — not for general use.`

Three separate problems compound here, and descriptions are load-bearing: they are how Claude chooses which agent to dispatch.

- [ ] **Add trigger conditions.** Every description says what the agent *is*; none says *when to call it*. Prescriptive "call this when…" descriptions are documented as giving measurable lift over descriptions that only state function — and the lift is larger on the current models, which reach for tools more conservatively than their predecessors. This is the single highest-value prose change available.
- [ ] **Reach the documented minimum.** Three to four sentences is the floor for a tool or agent description; these are at one. Under-description is the most common failure mode in tool definitions, and the fix is **more** text: what it does, when to use it, when *not* to, and what it does not return.
- [ ] **Cut the repeated boilerplate — for a reason that isn't tidiness.** *"Dispatched by sparkle commands — not for general use"* appears in 35 agent descriptions (checked 2026-11-10). Descriptions are truncated when many skills are discovered, so this shared tail is exactly the text that survives while the distinguishing words get cut. Lead with what discriminates this agent from its neighbours; the routing note earns its place only if the truncation budget allows. The same holds for
      command descriptions: Sparkle ships its whole command and agent roster into every consumer
      session, so every description must lead with the words a request would contain and
      survive being cut (merged from Phase 17, 2026-11-03).

Worked shape for the rewrite:

> `Checks a finished build phase against the project's rules, the security checklist and the architecture before commit. Call this after the TDD agent reports green and the verifier passes, and before anything is committed. Returns a structured report with Blocker/Major/Minor findings keyed to file and line. Do not call it for design review or for work that has not yet compiled.`

- [ ] **Audit numbered-step density against how fragile each sequence is.** `commands/build.md`
      (the build session's step sequence, Steps 0.4–12) is orchestration where order genuinely matters — prescriptive scripting is
      correct there and should stay, but the *notation* doesn't have to be a bare number: the
      `/sparkle:ignite` command family (`commands/ignite.md`, `context/ignite/*.md`, 27 numbered blocks
      as of the audit that found this item) replaced every "Step N.M" heading with a plain
      descriptive name and an R3-checked `` `§ Heading` `` citation instead, keeping the same
      execution order (document order — nothing jumps around except where stated) with none of a
      number's fragility: renumbering it caused a stale doctor.md cross-reference and five stale
      internal jump targets, one of which silently skipped init's own mandatory git commit on the
      most common path through the command (`CHANGELOG.md` [7.5.3]). On the
      other axis, scripting a judgment task over-constrains it, and over-prescriptive scaffolding
      is documented to *reduce* output quality on the current models. Check each remaining file
      against two questions now, not one: would the task break if the steps ran in a different
      order (keep the sequencing), and does the step's own number carry any information a name
      wouldn't (drop the number either way).

- **Prohibition clusters: zero.** No runs of unconditional "never / don't / avoid" bullets anywhere.
- **Hedges: eight total** across the whole surface (`try to`, `if possible`, `where possible`). Negligible.
- **No trait claims** (`you tend to…`, `don't be too verbose`) and no grader vocabulary. The `rubric` matches are legitimate domain usage — a code-review rubric, an A/B/C/D source-grading rubric — not "you will be graded on."
- **No output-shaping choreography**: no forced update cadences, no numeric word ceilings.
- **Pressure language is moderate** for the surface size (24 `CRITICAL`, 174 `MUST`, 40 `NEVER`). Flagged at low confidence only — without provenance there is no way to tell a tested, scoped emphasis from a first-draft one, and the audit's own rule is that a finding you cannot tie to a reason is not a finding. Revisit opportunistically when touching a file for another reason; do not run a dedicated de-emphasis pass.

Descriptions and behavioral prose are different surfaces and should not be edited by the same rule. Routing text — an agent's `description`, a skill's frontmatter — may legitimately carry calibrated urgency, because that text competes for a dispatch decision. Body text should explain rather than shout. A grep cannot tell them apart; classify by what the text is *for* before rewriting it.

---

## Phase 22 — Outcome-based evidence

Phases 9–12 make gates deterministic. This phase asks a prior question: **where does Sparkle get information from outside its own inference at all?**

**The one owner of outcome labels** (2026-11-10). Phases 55, 66, 77 and 88 also want to know
whether a finding or a rule turned out right. They agree with each other; the labels are built
here, and those phases read them.

**The metric — grounding ratio.** For each gate that decides whether work proceeds, is the verdict derived from an external observation or from model inference? Evidence classes, roughly ordered by how hard they are to fake:

`execution` (a process ran, exit code) · `filesystem/git` (facts on disk) · `browser` (real DOM) · `human` (a person looked) · `runtime` (production reported) · `inference` (a model concluded)

**The finding.** Contact is concentrated in a narrow band around code execution and drops to near zero at both ends. Inside the build loop, most gates are grounded (TDD RED, tests green, build/lint, commit-guard). **Deciding what to build** (taxonomy lint aside, spec quality) and **learning whether it worked** (production, post-merge) run almost entirely on inference.

`context/observability-requirements.md` mandates OTel signals, tracing and structured logging, and the spec checklist in `commands/spec.md` requires *"Observable Location is concrete (exact dashboard/log, not 'in metrics')"*. **Nothing ever reads it back.** Sparkle makes you name the dashboard, then never looks at it.

The chain, verified on disk (2026-11-10): `context/agent-rules-loading.md` loads rules into the agents (REQUIRED FOR ALL SUBAGENTS) → those agents do the work → the capture `/sparkle:verify` writes (and the reflection, when `/sparkle:reflect` ran) lists learnings that confirm a rule → `commands/close.md` § Extract Learnings treats that as confirmation and **increments `evidence_count`** → § Merge Overlapping Files resolves merges into the file with the **higher `evidence_count`** → Phase 19's rule promotion would turn sufficient evidence into a `rule.` node **the validator then enforces**.

Nothing in that chain tests whether following the rule produced a better outcome. `evidence_count` measures salience, not validity — a rule that is wrong but conspicuous outscores one that is right but quiet. The expiry rule compounds it: *"unreinforced rules expire after 90 days"* selects for **unused**, not **wrong**, so a wrong-but-followed rule is immortal.

Already shipped (see `CHANGELOG.md`): the human phase-gate verdict is recorded, E2E findings feed
the learning loop, and `scripts/outcome-git.sh` (19.24.0) asks git whether a closed task was
reverted or its files fixed again; the plan view shows it.

- [ ] **Do not wire rule promotion to the validator until `evidence_count` has an external signal.** This is the sequencing constraint on Phase 19's rule-promotion item.
- [ ] **Re-base `evidence_count` on outcomes** (the git outcome questions `scripts/outcome-git.sh`
      answers) rather than on the reflecting agent's self-report. **Accepted 2026-11-07**
      (recommendation 2 of that day's read of how Sparkle improves itself): rank each learned rule
      on what happened to the tasks it was actually handed to — reverted, hotfixed, or the same
      files fixed again within N days — not on how often a reflection mentions it.
      `commands/close.md` § Extract Learnings still adds 1 when the model judges a lesson
      "confirms an existing rule", and § Promote Validated Rules promotes at 3. Needs Phase 56's
      rule record (which rules went to which task) and a real project's history (Phase 15).
- [ ] **Capture the human's verdict on each finding, not only on the phase** (moved from Phase
      77). A reviewer answers per finding: fixed, accepted, rejected with a reason, or false
      positive, recorded in the Trust Ledger. That gives this phase per-finding labels, gives Phase
      88 a rejected-with-reason finding as a source for a candidate rule, and makes per-agent
      precision a count (feeds Phase 68's labelled-findings eval). Report only; never a gate.
- [ ] **Capture reviewer corrections as observed evidence** (moved from Phase 1b). A reviewer
      correcting an agent on a PR is the most reliable observed signal Sparkle could collect, and
      it dies in the PR thread today. Nothing carries the human's response back to the learning loop.
- [ ] **Close the observability loop.** The task file carries the Observable Location. Something
      must come back *later* and check whether the expected signal appeared; `/sparkle:reflect`
      runs before merge and deploy, so production data does not exist yet. This needs a deferred
      check, not a tweak to reflect, and no new command (2026-11-10): the scheduled workflows
      Phase 87 generates are the likely home.
- [ ] **Make the ratio visible.** Each gate records an `evidence:` class beside its verdict;
      `/sparkle:doctor` reports the run's grounding ratio; a task completing with zero grounded
      gates outside the test loop is flagged. The benchmark's `metrics.py` already has the field
      (`grounding_ratio`, moved here from Phase 14) and leaves it `null` until this exists.

---

## Phase 88 — Learned rules are a backlog for checks, not a permanent instruction

Added 2026-10-22, from a discussion of whether agent memory still earns its place once the
deterministic gates are in. Conclusion: a lesson that two competent reviewers would always agree
on belongs in code that fails closed, not in prose an agent has to remember and obey — the
determinism ladder's placement test (above), applied to what `agent-rules/_learned/` holds. A
lesson that needs taste, or that records *why* a decision was made, cannot be a check and stays
as prose.

**Intent.** After this phase `/sparkle:close` sorts every learned rule into "a script could decide
this" or "this is judgment". A rule in the first group is proposed as a check; once the check
lands and is proven, the prose rule is retired and stops loading. `_learned/` shrinks as the
project's checks grow, and what is left in it is the judgment that checks cannot hold.

**Today's gap.** `commands/close.md` § Promote Validated Rules does one thing at
`evidence_count >= 3`: it raises `priority` from `low` to `medium`, so a rule that keeps proving
useful gets *louder* in the prompt rather than *replaced by code*. `/sparkle:reflect`
(its memory corrections, and its guard-FAIL root-cause step) traces a guard failure to its cause
and then proposes an edit to a memory file — the lesson ends as prose again.

**Constraint: this must replace surface area, not add it.** The measure of success is the
learned-rule bullet count falling while checks rise. A proposal flow that only ever adds checks and
never retires a rule has failed.

- [ ] **Replace the `low`→`medium` bump for `checkable` rules with a check proposal.** At the
      promotion threshold (or at once for a `high-stakes` bullet) `/sparkle:close` drafts the check:
      what it reads, what it fails on, and the violating example from the rule's own evidence.
      Report-only. A human confirms; nothing is written to the project's checks automatically.
      `judgment` rules keep today's behaviour.
- [ ] **A check must fail on the lesson's original failure.** Same standard as the
      regression-test rule in `CLAUDE.md` § Running the Tests: the landed check is run against the violating
      example from the rule's evidence and must go red. A check that passes on the thing it was
      written to catch is not evidence.
- [ ] **Retire the prose rule only after the check exists.** On landing, set
      `superseded_by: check:<path>` and let `scripts/rules-index.sh` drop the file from the index. A
      Tier 0 guard, in the same class as `scripts/reference-guard.sh`, fails when a `check:` target
      does not exist or the proof above was not recorded. Until the guard passes, the rule keeps
      loading, so there is never a window with neither. Git history keeps the retired rule.
- [ ] **Say what is deliberately out of scope.** No auto-generated checks without a human; no
      retiring a `judgment` rule because a check is *nearby*; no gating a proposal on
      `evidence_count` alone (Phase 22: it is self-reported, so it ranks recurrence, not
      importance — the proposal is human-confirmed for that reason).

**Needs a spike before the proposal flow is built.** No project has run Sparkle long enough to
build up a real history, so there is no `_learned/`
corpus to classify. If that is still true when this phase is taken up, build only the `kind`
field and the reflect route (cheap, and they produce the corpus), and leave the
proposal and retirement flow until a project has at least a few dozen rules to sort. Report the
spike as blocked rather than classifying invented rules.

**Accepted 2026-11-07: build the cheap half now** (a read of how Sparkle improves itself (2026-11-07), whose four recommendations Marc accepted that day; recommendation 3). The
`kind` field, the reflection agent's "propose a check" route, and the close-out ratio line go
ahead without waiting for a corpus: they cost little and they are what builds one. The
proposal and retirement flow still waits for a project with a few dozen real rules (Phase 15).
The cheap half is built (19.22.0, see `CHANGELOG.md`): the `kind` field, the reflection agent's
"propose a check" route, and the close-out's `- Learned rules:` line from
`scripts/learned-rules-ratio.sh`. Its "checks landed" and "rules retired" read
`superseded_by: check:<path>`, which the items above will set; until then they are 0.

**Relationship to open phases.** A landed check is a natural `checker` entry for Phase 87's registry. Phase 82's
grounding guard is the model for a guard that checks a claim about a target rather than the
claim's wording.

**Open decisions.** D1: where does a pending proposal live between runs — the rolling
`sparkle/admin` PR, or a roadmap entry via the existing Promote Structural Observations
route in `/sparkle:close`? D2: in a consumer project, does the check go in the project's own
linter/test suite (works without Sparkle installed) or in a Sparkle-run script?
Recommendation for D2: the project's own tooling, resolved through `technology.md`'s commands.
D3: is `kind` set once at extraction, or re-judged each time `evidence_count` moves? 19.22.0
uses a default for Marc to confirm: set when the rule is written, and again only when the rule's
own text changes (a bullet appended, a merge), never because `evidence_count` moved.

---

## Phase 43 — Spend circuit breaker: a budget kill switch for dispatched agent work

Added 2026-08-22. A dispatched subagent can loop for many turns, burning tokens, before it returns
control and the human sees anything — Lens 2 §7's gap ("a run that only reports at the end has
deferred every checkpoint to the point where reversing course is most expensive") applying *per
dispatch*. This is a *spend* breaker, not the dropped *blast-radius* breaker for unattended runs
(§ Dropped): different axis, different trigger.

**Split 2026-11-10.** The cheap half, a cap on every benchmark run, moved to Phase 105 (the cost
of a run). What is left here waits on 105's numbers and Phase 15's run.

**What already exists, so nothing is reinvented.** The CLI's `--max-turns` and `--max-budget-usd`
(a hard ceiling that counts subagent spend, [CLI reference](https://code.claude.com/docs/en/cli-reference.md))
for print mode; `PreToolUse` hooks that can deny a tool call ([hooks reference](https://code.claude.com/docs/en/hooks.md)),
the mechanism `hooks/protected-branch-guard.sh` uses; and `/usage`'s breakdown by skill,
subagent and plugin ([Manage costs](https://code.claude.com/docs/en/costs.md) § Track your costs).
The dollar figure is a list-rate estimate, not an invoice: on a Pro or Max plan the limit is the
rolling usage window, so frame this as capping tokens and turns, not dollars.

**The check worth building** is **spend since the last recorded state change**: every phase ends
in a commit, so "N turns or $X since the last commit" is a Tier 0 query over data that already
exists. High spend *with* commit movement is a large phase; high spend *without* it is the
runaway signature.

- [ ] **Count CI repair attempts in the same ledger when this is built.** Phase 93 (19.26.0) repairs a failing pull-request check up to three times per PR (`scripts/ci-repair-gate.sh`) and counts those attempts in git, not against any budget, because this phase does not exist yet (Marc chose 2026-11-08, `docs/quality-programme-design.md` § 58 D2).
- [ ] **Settle whether a turn or budget cap can be set for an interactive session**, not only a
      one-off `-p` launch: check `settings.json` and any session-scoped config before assuming a
      wrapper script. This is the harder half, and most of Sparkle's real use is interactive.
- [ ] **Add the "spend since last commit" check as a Tier 0 script**, reading the task branch's
      commit times and the session's telemetry. Advisory first; promoted to a hard `PreToolUse`
      block once its false-positive rate is known.
- [ ] **On a hard trip, halt at a step boundary with the work committed**, not a bare kill, so the
      plan view (`/sparkle:go`) shows the task in progress and the next run picks it up from its
      branch. A Managed Agents session at its cap pauses rather than terminates
      ([Session budgets](https://platform.claude.com/docs/en/managed-agents/budgets)); keep that property.
- [ ] **Declare an advisory turn budget per agent in its frontmatter** (beside `tools:` and
      `model:`). An agent that reliably overruns its own budget is itself a finding (Phase 27).
- [ ] **Ground `/sparkle:reflect`'s efficiency rating in measured usage, not a self-report.**
      `/sparkle:reflect` rates "Workflow Efficiency" from its own impression of the
      session. Once per-agent usage is reachable by a script, compare this task's use against the
      norm for tasks of its shape instead. Efficiency signal only.

**Warn first, stop second (Marc, 2026-10-30).** `scripts/scout-misses.sh` (16.3.0) warns when a
task passes its budget or misses Scout's estimate, after the task. This phase's ceiling has to fire
during a run. What the two share is the `context_budget_<model>` keys and how peak context is
computed (`templates/claude_telemetry.py`).

**Not worth building:** a token-accounting layer inside Sparkle (the CLI and API already report
usage), or tripping on every tool call inside a subagent's turn: the granularity that matches how
Sparkle loses money is per dispatch and per phase.

---

## Phase 11 — Cut context weight: the lossy half

The lossless half shipped (4.19.x to 4.21.0, 7.4.0, 17.0.1 and 17.0.2; see `CHANGELOG.md`): it
cut cost that carried no information, about 20 KB per no-spec task in 17.0.1 alone. What is left
is **lossy**: it cuts or rewords instructions an agent follows, so each change needs a
measurement that it did not make the output worse. Re-measure before acting on any size here.

**Waits on:** Phase 14 serving as the eval gate, with a baseline on a project bigger than Hello
World (Phase 15's can serve). On Hello World a cost difference under about 20% is noise.

What the 2026-11-03 re-assessment found, so the work aims at what is really loaded:

- **What Claude Code loads whole, every run, is the command file and each dispatched agent's
  file.** The heaviest on the main path then: `commands/close.md`, `agents/build-standards-agent.md`,
  `commands/build.md`, `commands/spec.md`, `agents/build-tdd-agent.md`, `commands/task.md`.
- **The context files a command points at are mostly not read whole.** In the 2026-11-03 Hello
  World run the session read the prologue file whole (now `context/preflight.md`) and took
  sections of `discovery.md`, `phase-gates.md` and the build step files with `grep` and `sed`.
  One run, no-spec path only: a direction, not a proof.
- **History is not the lever.** Lines citing a phase, a version or a date are about 3% of
  `commands/`, `agents/` and `context/`.

- [ ] **The single-rule judgment test**: measure whether one rule changes an agent's output.
      The one-rule test shipped in 4.26.1 (`build-tdd-agent.md`'s file-extension ladder became
      judgment-framed); whether the regression it guarded against recurs has not been checked,
      so treat it as directional until enough runs have gone by.
- [ ] **Audit conditional loading of the largest context files** (merged from Phase 21) — on
      2026-11-03 `model-selection-strategy.md` (27 KB), `c4-iac-adapters.md` (21 KB),
      `observability-requirements.md` (21 KB), `pr-conventions.md` (19 KB) and
      `c4-term-extraction.md` (19 KB). Confirm each loads only for the commands that need it.
      **Removing a load is a capability bet** — it needs a before/after quality comparison.
- [ ] **Verify cache hits empirically** (merged from Phase 21): `usage.cache_read_input_tokens`
      at zero across repeated runs means a silent invalidator, and the
      `context/cacheable-prompt-layout.md` convention has never been measured against a live run.

**A deliberate divergence.** The context-engineering guidance moves project memory into session
auto-memory. Sparkle keeps git-backed state because it is multi-user, branch-routed and auditable.
That costs context, which is why this phase matters more here than in a lighter tool.

---

## Phase 55 — Grounding the feedback loops: vertical slices, and closing the open ends

Added 2026-08-31 from a review of where Sparkle takes in information from outside its own
inference. **This phase shares Phase 22 — Outcome-based evidence's thesis (the more grounded a
gate's verdict, the better) and its metric (the grounding ratio).** Phase 22 named the two
ungrounded ends — *deciding what to build* and *learning whether it worked* — and the cheap
signals the system already generates and discards. This phase is the structural companion: it
changes *when* the grounded signals become available, and wires loops Phase 22 did not
cover.

Phase 22's two cheapest items (the human phase-gate verdict, and E2E findings in the learning
loop) have shipped, so the grounded labels the items below assume now exist.

### Vertical slices as the default phase decomposition

**Independently corroborated 2026-09-03 (Marc, from the README review):** `README.md`'s own
multi-phase illustration was horizontal — schema, then service, then endpoints, then frontend —
contradicting the sentence beneath it promising each phase is "a working, tested increment." The
example was corrected to a steel thread; **the enforcement half is this item**: a spec whose first
phase delivers no user-reachable path is the thing to flag.

`/sparkle:spec` asks each phase for testable progress but does not make the first phase a working
path through every layer. Horizontal phases — all the models, then all the endpoints, then the UI
— mean `/sparkle:verify` and any real "click it" review cannot run until the last phase, so every
grounded signal arrives at maximum blast radius.

- [ ] **Make Phase 1 a full-stack slice by contract.** The thinnest working entry→success path
      through every layer the feature touches, demoable on its own; each later phase widens or
      deepens it. An edit to `agents/spec-writer-agent.md` and
      `context/acceptance-criteria-requirements.md`, plus a check at the spec's approval that
      Phase 1 names a concrete entry point and success indicator it makes *real*, not "the
      schema" or "scaffolding". SPIDR is the reference for cutting a slice thin without cutting
      it horizontal.
- [ ] **Let `verify` run between build phases.** Today `/sparkle:verify` runs after the last
      phase. Add an optional, budget-bounded per-slice checkpoint after a phase's approval, so a
      finished slice can be walked before the next one starts — not a second mandatory gate.

Product framing (Sparkle is a maturity system, not a factory): this is not about shipping
faster. It shrinks the distance between a decision and the evidence that it was wrong.

### Loops Phase 22 did not cover

- [ ] **A `verify` → `spec` channel.** A `/sparkle:verify` failure that is a *spec* defect — an
      untestable AC, a wrong success criterion — has nowhere to go but a manual re-spec. Let
      `verify` emit a structured "spec defect, not code defect" signal that sends the task back to
      `/sparkle:spec`, recorded as a deviation with the lesson captured.
- [ ] **Sparkle finds its own inefficiencies and workarounds, and they reach Sparkle: what is
      left** (Marc, 2026-11-06; accepted 2026-11-07, a read of how Sparkle improves itself,
      recommendation 4). The script half is built (19.22.0, see `CHANGELOG.md`):
      `scripts/sparkle-findings.sh` writes `.sparkle/completed/<slug>-sparkle-findings.md` at
      every close, from records only, each line stamped with the Sparkle version. Still open:
      - **How it travels** (waits on real findings from Phase 15). The file sits on the
        project's metadata branch, beside the close-out, and is sent nowhere. The open decision is how it reaches this repo's
        roadmap work, across tasks and projects: a file Marc collects, or an issue on this repo
        after a human says yes; never sent without one.
      - **Sources nothing records yet**, so the script leaves them out: token use per agent
        (`scripts/closeout-usage.sh` prints totals only), the exits of
        `scripts/investigation-guard.sh`, `scripts/adversarial-guard.sh` and
        `scripts/standards-report-check.sh` (only commit-guard FAILs reach the Guard & Recovery
        Log), why an agent was dispatched again (a C8 report check, a fix loop or a lost file
        all look alike in the dispatch log), and a step dropped late (Scout's graph is not dated
        against the task's start).
      - **Workarounds no record shows**: a session doing by hand what a step should have done,
        a gate re-run until it passed, a script's output edited instead of the script fixed.
        Each needs a record before a script can name it.

### E2E and `ux-patterns.md` ideas (unscheduled)

Moved here 2026-11-10 from the old UX-ingest design notes, since deleted. None of these is
scheduled; they sit under this phase because they are about what evidence the browser walk
and its patterns file rest on.
Verify's first browser run drafts it today, through `e2e-runner-agent`'s draft mode
(`context/verify/ux-ingest.md`); `/sparkle:close` already warns when a UI-touching task leaves
`ux-patterns.md` old (`context/close/ux-patterns-freshness.md`).

- [ ] **Multi-source `ux-patterns.md` drafting.** Fill `ux-patterns.md` from a design doc, Figma
      (REST API), Storybook (`index.json`) and token files (Style Dictionary, W3C Design Tokens),
      beside the live walk. Precedence: design doc, then Figma, then Storybook, then the live
      walk. Conflicts and gaps go to the human as one-question-at-a-time questions, and each
      answer is kept with its source and date. Open: an interview that can be skipped for
      unattended runs; raw `WebFetch` or a vendored Figma client; a static `index.json` parse or
      a browser-driven canvas capture.
- [ ] **Drift report for `ux-patterns.md`.** A rule that no current source mentions, and per-source
      "last read" dates, so a teammate can tell whether the file is current. Today's close-out
      check only compares a task's UI files with the file's `Last Updated` date.
- [ ] **A healer for broken E2E selectors.** When a walk step fails because a selector drifted,
      replay it in the browser, read the real DOM, and propose a patch with a confidence. It
      proposes only; a human applies it.
- [ ] **Hand the E2E spec to Playwright's test generator** when `standards.md` declares
      Playwright, instead of the TDD agent writing the tests from scratch. Needs detection of an
      installed Playwright Test Agents setup and a fallback to today's path.
- [ ] **Visual diff against a baseline** (furthest out). A `--baseline <run-id>` option on
      `/sparkle:verify` that compares the runner's screenshots step by step, filters noise with a
      model, and reports at `Major` severity, `medium` confidence.
- [ ] **Headless E2E in CI.** Needs a login strategy that takes CI-secret credentials and a `ci`
      environment in `e2e-config.md`.

### Standing rule

Phase 22's decision rule — *when choosing between two improvements, prefer the one that
raises the grounding ratio* — landed 2026-09-04 as `docs/guiding-principles.md` Lens 6
(Compounding: Ground, Close, Label), corroborated by an external framing. It is now a standard changes are held to, not a line item. Every item in this
phase was found by applying it.

---

## Phase 33 — Large-codebase features: the remainder

*Trimmed 2026-11-10: the code-intelligence item went, since it rested on an ignite step deleted in Phase 12. Take these up once Phase 15's run shows which ones bite.*

Audited against [Set up Claude Code in a monorepo or large codebase](https://code.claude.com/docs/en/large-codebases) on 2026-08-05. Sparkle is a plugin, so every item lands twice: on Sparkle's own 32,000-line repo, and — more importantly — on what Sparkle *provisions into consumer projects*. A consumer running Sparkle on a monorepo inherits Sparkle's choices.

**Six native features have zero references anywhere in the repo:** `claudeMdExcludes`, `worktree.sparsePaths`, `worktree.symlinkDirectories`, `permissions.additionalDirectories`, `--add-dir`, and path-scoped `.claude/rules/`. Sparkle reimplements parts of what these do in prose, and skips the rest.

- [ ] **Sparse-checkout the worktrees Sparkle creates.** `context/git-operations.md` shells out to `git worktree add` for every `feature/*` and `task/*` branch, producing a **full tree copy per concurrent feature** under `~/sparkle-wt/<repo-slug>/`. On a large repo with several features in flight that is the single largest disk and setup-time cost in the workflow. ⚠️ Note the native `worktree.sparsePaths` setting **will not fix this on its own** — it governs worktrees *Claude Code* creates (the `--worktree` flag, subagent isolation), not ones a plugin creates by shelling out. Sparkle has to either call `git sparse-checkout` itself after `worktree add`, or hand worktree creation to the native mechanism and inherit the setting.
- [ ] **Symlink heavy dependency directories** rather than duplicating them per worktree (`node_modules`, `vendor`, `.venv`). Same reasoning, same fix location.

- [ ] **Teach `/sparkle:ignite` to layer CLAUDE.md by directory.** `templates/CLAUDE-template.md` produces exactly one root file, with no mention of subdirectories, packages, or monorepos. That is the specific anti-pattern the guidance opens with: a single root file either grows to cover every subsystem or stays too generic to help. Init already detects project structure during brownfield exploration — it should offer a per-package file when it finds one.
- [ ] **Add `Read` deny rules for checked-in generated and vendored code.** Init's permissions merge is otherwise exemplary (deep-merge, never overwrite, preserves user entries), and it already writes a `deny` array — but nothing blocks `dist/`, `build/`, `*.generated.*`, or vendored SDKs that are committed rather than gitignored.
- [ ] **Handle cross-package access.** Nothing in Sparkle references `additionalDirectories` or `--add-dir`, so a task spanning two packages in a consumer monorepo hits a permission wall the workflow has no answer for.

- [ ] **Evaluate `agent-rules/_learned/` against native path-scoped rules.** Native `.claude/rules/` files carry a `paths:` glob and load automatically when Claude touches a matching file. Sparkle's learned rules load only because `context/agent-rules-loading.md` instructs an agent to read them — prose-driven where the native mechanism is conditional and free. Not a pure duplicate: Sparkle's carry `evidence_count` and `superseded_by`, which native rules don't. The likely answer is a hybrid — keep the evidence frontmatter, emit them as path-scoped rules — not wholesale replacement.
- [ ] **Add a `SessionStart` hook.** Sparkle has `PreToolUse`, `PostToolUse` and `PermissionRequest` hooks but nothing at session start. Anything a `SessionStart` hook prints enters context before the first prompt — the natural place for `/sparkle:go`'s orientation line, which currently costs a command invocation.
- [ ] **Consider a `Stop` hook for rule capture.** The guidance describes a Stop hook that reviews the session transcript and proposes CLAUDE.md updates while the gap is fresh. That is Sparkle's reflection-to-learned-rules loop, done natively and without waiting for an explicit `/sparkle:reflect`.

Recording so the ground isn't re-covered. Sparkle already follows four of the guidance's core recommendations, two of them unusually well:

- **Subagents for investigation**, so file reads stay out of the main conversation — this is the plugin's central design, not an afterthought.
- **Save the plan to a file before editing.** The guidance calls this out specifically because long sessions compact and conversation history may not survive; Sparkle's task files do exactly this and predate the advice.
- **Packaging conventions as a plugin** is the guidance's stated endgame for when per-directory layering stops scaling. Sparkle is already there.
- ~~**Permissions pre-provisioning** with a true deep-merge that never overwrites a user's `settings.local.json` — this is better than the guidance asks for.~~ **Reversed 2026-08-05 — see Phase 12 (permission posture, done).** The *merge mechanics* are still good. The thing being merged is not: the allow list is redundant under `auto` mode, is not a safety boundary in the first place, and costs ~590 lines. Only the deny list earns its place.

---

## Phase 87 — The quality programme: what is left (+ 40, 63, 64, 90, 92, 98)

*Merged 2026-11-03 (Marc)* from Phases 63, 64, 90, 92 and 98; Phase 40's open items joined on
2026-11-10. A project chooses which quality dimensions apply to it; every phase's evidence says,
per dimension, what was measured against what threshold, or "not covered — <reason>"; CI runs each
dimension at its own pace; one picture shows where the project stands. Waves 0 to 3 and most of
Wave 4 have shipped (18.2.0 to 19.28.0; see `CHANGELOG.md` and `CLAUDE.md` § Quality Dimensions You
Choose). The wave plan, its session procedure and kick-off prompts are in git history
(`git show 5410ede:ROADMAP.md`).

**Sources.** `docs/quality-dimensions-coverage.md` (the 53 dimensions in nine families, re-rated
against 19.30.0 and its evidence re-checked against 20.0.0; families 1-7 follow [ISO/IEC 25010:2023](https://www.iso.org/standard/78176.html)
loosely), `docs/quality-programme-design.md` (every decision, by §), and
`docs/quality-engineering-strategy.md` (why the test-presence gate was removed).

**Rules that still bind.** Replace surface, don't add it: no new command, and the generated CI
holds no check logic of its own. No composite score anywhere. It works without Story Complete.
Pin a version of every external standard. A dimension only a human can judge is `human-attested`,
with a named attester and a linked artefact, not a fake check.

**Exit checks still open, waiting on Phase 15:** Step 8b's turns and tokens on a phase where no
extra technique fires, and fault injection replayed against a past retry or fallback bug (Wave
1a); an API phase whose standards review cites an OWASP API or ASVS item by ID, and a UI walk whose
report names a WCAG criterion on a real violation (Wave 1b).

- [ ] **The AI-specific family (9): what waits on the eval runner.** `model-cost-drift`: how many of
      two bounds are breached (the pass rate falls by more than 0.05; tokens per case grow by more
      than 20%) against a stored reading 7 or more days old. Phase 15's run cannot feed it (Marc,
      2026-11-09): Story Complete makes no model calls and has no Evals command, so it needs a real
      project with an LLM phase and an Evals command in `technology.md`. `fairness-transparency`:
      pin the standard text only (NIST AI RMF 1.0 MEASURE 2.8, 2.9 and 2.11, and NIST AI 600-1
      § 2.6), human-attested, off, parked with the attestation record. The AI-BOM: CycloneDX
      through cdxgen once a check reads it; SPDX 3 is dropped (no generator whose output validates).
- [ ] **Documentation accuracy (family 7), what is left.** `scripts/doc-accuracy.sh` (19.23.0) and
      the version stamp (19.26.0) are done. Still to do: Phase 82's `scripts/line-cite-check.sh`
      (19.29.0) read as a checker over the project's docs, and API spec against code (Phase 91).
      Each gets its own checker when its phase lands. Sparkle's own docs are Phase 94.
- [ ] **GraphQL schema validation as a Tier 0 check** (from Phase 40). OpenAPI is done: with
      `interoperability` on, Spectral's `oas3-schema` rule checks it at Step 7 (19.23.0). GraphQL
      validation in `context/api-graphql-requirements.md` is still a recommendation wired into
      nothing; resolve the command from `technology.md` and run it at Step 7, as Spectral runs.
- [ ] **An opt-in layering rule** (from Phase 40), as a second checker for `structure-drift`.
      Nothing in Sparkle checks dependency direction ("domain logic does not import
      infrastructure"). Layering rules are project- and language-specific (dependency-cruiser,
      import-linter, ArchUnit, depguard), so a project declares its rule and tool in
      `architecture.md` and Step 7 runs that command like lint; Sparkle ships no tool. Absent
      config, it is `not covered`.
- [ ] **IaC static analysis as a documented practice** (from Phase 40): Checkov or tfsec,
      recommended, not mandatory, loaded when deployment files change, resolved from
      `technology.md`. Most tasks never touch IaC, so no hard gate.
- [ ] **Backend latency against verify's own app** (left from Phase 111, 20.0.0). Latency is read
      at `/sparkle:verify` now, but `scripts/latency-apdex.sh --verify` still runs the command
      `technology.md` § Latency declares, which starts and stops its own copy of the service.
      Run it against the app verify already started instead (closer to how users see it), and
      say in the evidence line which app was measured.
- [ ] **The nightly eval run's API key** (left from Phase 111, 20.0.0). The generated nightly job
      runs `scripts/eval-nightly.sh` with no secrets, so an eval command that calls a model reads
      `not covered` there. Decide how a project passes its key (a named repository secret the job
      maps into the eval command's environment), and say so where ignite offers the CI.
- [ ] **Parked: the attestation record** (moved from Wave 3c, 2026-11-05). Who attested a
      `human-attested` dimension, and the artefact, where a script can read it. Parked because it
      could only display a name: all 10 human-attested dimensions have `checker: []` and default
      `off`, QT8 refuses `enforce` on a dimension with no checker, and § 22 D4 does not count
      `advise`. **Reopen when** a human-attested dimension can be enforced, for example QT8
      accepting a record as its checker. Settle first: self-attestation is defined against the
      PR's author (§ 6), but 9 of the 10 run once per release, with no PR; review-quality cannot
      be attested at close, since its PR does not exist yet; and the phase gate stores `by: human`
      with no name. Recommended shape (2026-11-05): a `pending` evidence line that
      `quality-evidence.sh --attest` fills, stale after two newer releases.
- [ ] **When the quality programme is done, update `.untracked/sparkle-ai-test-engineer-fit.html`**
      (Marc's local report on how Sparkle fits an AI test engineer's work) to match what shipped.

---

## Phase 68 — Golden-output regression evals for the Haiku agents

Added 2026-09-09 (Marc), from a Haiku-sufficiency analysis: `context/model-selection-strategy.md`
assigns Haiku to ~12 agents on one structural argument ("judgment upstream → transcription
downstream runs at Haiku") but nothing in the repo checks that any given agent's job actually
stays inside that contract. The one place this was ever tested against reality — a Haiku
`commit-guard` self-verification agent logging `prod=6 test=0 → C2=pass`, rubber-stamping its own
boolean rule (the lesson is in `docs/guiding-principles.md` Lens 2) — was found by a human noticing, not by a
test, and was fixed by removing the model from the decision entirely
(`scripts/commit-guard.sh`, now `model-selection-strategy.md` Rule 0). The eval-gate the docs
already promise (`model-selection-strategy.md`'s "eval-gate before lowering any agent") is
unmet infrastructure — Phase 14's harness has "produced no trustworthy number" — and even once
trustworthy, its Hello World fixture never reaches most of the Haiku roster (c4-code,
c4-backlink, c4-verifier and c4-glossary-aggregator aren't on the `/sparkle:build → /sparkle:verify → /sparkle:close` path it
drives).

**Demoted 2026-11-10.** This is confidence for Sparkle itself, not something a user sees, and
Phase 99 may replace several of these C4 agents with scripts. So: run the three evals already
built once against a live model, and build no new C4 eval until Phase 99 decides which C4 agents
stay. The non-C4 items below are unaffected.

**What actually needs proving is narrower than "is Haiku smart enough."** Every one of those
agents' own methodology file states a "no synthesis" contract — pure lookup, merge, or template
substitution. That is a claim a deterministic script can check directly (Rule 0's own logic,
applied one level up: don't ask a model to judge whether Haiku's output was correct when the
correct output is fully computable in advance), without needing Phase 14's comparative
lifecycle harness or a `claude plugin eval` wiring suite — both checked and confirmed
unfit for this specific question (see `benchmark/agent-evals/README.md` for exactly why:
`claude plugin eval` is gated behind org-level early access, can't isolate one named subagent
against seeded fixtures, and has no deterministic file-content grader, only
`regex`/`tool_used`/`tool_order`/`file_exists`/`llm`/`baseline`).

**Built as a proof of concept, not yet run against a live model:**
`benchmark/agent-evals/c4_backlink_eval.py` + `fixtures/c4-backlink/` — stages a fixed
`.sparkle/c4/` fixture (a 3-row manifest, one doc per C4 layer, each with an empty
AUTO-MANAGED block and a CANARY sentinel wrapping content the agent must never touch),
dispatches `agents/c4-backlink-agent.md` as a live `--model haiku` session's system prompt
(reusing `benchmark/harness.py`'s `build_claude_argv`/`_run`/`_check_subscription_auth` rather
than duplicating that plumbing), and grades the result with plain string comparison against a
hand-computed expected output — no LLM judge. Three checks: every AUTO-MANAGED block matches
the literal expected string, every CANARY block survives byte-identical, a second dispatch
against the now-linked docs is a no-op (the agent's own stated idempotency contract). The
grading logic was self-tested against a simulated correct run and a simulated corrupted run
(both pass/fail as expected) without spending API/quota budget — that self-test is not a
substitute for the real dispatch, which is still open below.

- [ ] **Run `c4_backlink_eval.py` against a live Haiku session** and record the result here or
      in `CHANGELOG.md`. Consumes the runner's subscription usage window, same cost model as
      Phase 14's harness — a deliberate action for whoever runs it, not something to automate
      into CI unattended before someone has actually watched it pass once.
- [ ] **Extend the fixture past the single-container happy path** this first case covers —
      the agent's own methodology also defines a multi-container (library) branch, an orphan
      code doc, an unmapped component, and a marker-repair/marker-error path, none of which
      this fixture exercises yet.
- [ ] **Build the same pattern for the rest of the "pure mechanical" roster**, in the order
      `benchmark/agent-evals/README.md` lays out: `c4-glossary-aggregator` next.
      Deliberately one fixture + `EXPECTED_*` dict + `grade()` per agent, not a shared abstraction
      yet — generalize once there are enough of them that the duplication actually hurts (three
      exist now, each with its own copy of the stage, dispatch and re-run code; the README names
      it as the thing to watch). Also open: `c4_verifier_eval.py` covers `coverage` mode only —
      `drift` needs a fixture whose hash does not depend on file times (or a git repo inside it),
      and the `iac`, `entities`, `lifecycle` and `glossary` passes each need their own fixture.
      `c4_annotator_eval.py` and `c4_verifier_eval.py` are built and tested offline
      (`tests/python/`), and, like the backlink one, not yet run against a live model.
- [ ] **Decide whether a green run of these ever gates anything** (a PR check, a release
      checklist item) or stays a manually-run trust-building tool indefinitely. Not decided
      here — needs Phase 14's own cost/quota questions answered first, and this initiative is
      deliberately scoped to *proving* the claim before deciding what proving it should unlock.
- [ ] **If a future agent's Haiku assignment is ever argued on a judgment rationale rather than
      a literal-template one**, this pattern is the wrong tool for it — that case needs Phase
      14's comparative lifecycle harness once it has a trustworthy baseline, not a golden file.
      None currently claim that (per the routing table's own reasoning); flag it if one ever does.
- [ ] **A labelled-findings eval for the judgment agents** (`build-standards-agent`,
      `build-adversarial-verifier-agent`), which the bullet above says a golden file cannot
      serve. Added 2026-10-22 from Skill Bill's `evals/review/`: a case is a pointer to a
      revision plus a list of expected findings, each labelled `true_positive` or `non_issue`.
      A reported finding matches an expected one when the file is the same and the lines fall
      within a window (it uses 5); the score is precision (found real ones over everything it
      flagged) and recall (found real ones over all the real ones), per review lane. It never
      gates anything. Sparkle has a ready source of true positives: each fixed `BUG-` case in
      `tests/hooks/`, `tests/scripts/` and `tests/tools/` is a real bug with a known pre-fix commit. Start with five cases.
      Findings that match nothing are listed for a human to label, and left out of precision.

---

## Phase 56 — Deterministic context selection for the agentic code review

Since 19.25.0 a script picks the standards agent's lenses and its `agent-rules/` files and the
session pastes both (`docs/quality-programme-design.md` §§ 20, 56); what is left of the gap is in
The move below.

Added 2026-08-31 from a discussion of the heuristic *"push context to reviewers, let
implementers pull it."* The value of the push is not volume — it is **removing the review
sub-agent's discretion over what context to load**, so context selection becomes
reproducible across runs and can be audited by something other than the agent itself. A
reviewer that decides *"no service code here, skip the observability checklist"* is a
reviewer that can silently drop a whole category of BLOCKING finding, and nothing downstream
sees that it happened. This is the determinism ladder's **"replace a judgment with a
check"** (§ The organizing principle) applied to the reviewer's *input selection* rather
than to a gate verdict — Tier 0/1, since it is facts about the task file and about what
exists on disk.

### Where it already holds

- The lenses and the matched rule files: `scripts/quality-lenses.sh --inject` and
  `scripts/agent-rules-select.sh --inject` paste them into the dispatch, and commit-guard C7 and
  C9 refuse a commit whose dispatch did not carry them.
- The glossary naming check runs `scripts/glossary-lint.sh` against the changed-files list — a
  script, not the agent's eye.

### Where it does not — the deliberate gap to revisit

`context/batched-context-loading.md` states the current choice explicitly: *"Conditional,
task-specific docs (user-journey, `api-*-requirements.md`, `canonical-taxonomy.md`) are NOT
pre-injected — the agent loads them itself because whether/which one is needed depends on the
task."* Before 19.25.0 the reviewer decided all of these itself:

- which API checklist applies — it greps `tasks/<slug>.md` for `"REST API: Yes"` / GraphQL
  mentions and loads `context/api-rest-requirements.md` (or not);
- whether the observability checklist applies — *"any code that handles HTTP/GraphQL/gRPC…
  background workers…"* is a judgment call;
- which `agent-rules/` files match — *"based on file extensions, directory paths, topics
  from the task description"*;
- whether a `design/<slug>-*-user-journey.md` doc exists and should gate the review.

**Seen on the fixture (2026-11-04, Phase 87 Wave 2 item 7b).** The lens loader moved the choice
of checklist to a script, but the agent still had to open what it listed, and mostly did not:
of 8 standards dispatches across four Hello World runs, 2 read every lens file listed as `load`
in full (both re-runs the session ordered with a rewritten prompt), 1 read nearly all and 1 read
part (both on `main`), and the evidence lines named each lens as checker anyway (`docs/quality-programme-design.md`
§ 16, Item 7b). The lenses are now pasted into the
standards dispatch and the paste is proven (§ 20, CHANGELOG 18.18.0). What stays open here is
the rest of this phase: the other conditional docs below are still the agent's to load.

The signals under those calls are **already structured**: the task file carries a
`REST API: Yes` line, the plan frontmatter records task type, a user-journey doc either
exists at a known path or does not. The decision is delegated to the agent for prefix
economy (`context/cacheable-prompt-layout.md` wants the injected block lean), not because
the signal is ambiguous.

### The move

The original "scope: the reviewer only, not the TDD agent" item is settled: the lenses stay the
standards agent's alone, and the TDD agent is handed rules for the separate reason the last item
gives (`docs/quality-programme-design.md` § 56).

- [ ] **Resolve the rest of the conditional set upstream.** The lenses (§§ 16, 20, 21: which
      ones load is `scripts/quality-lenses.sh`'s answer from the `REST API` / `GraphQL` flags,
      the LLM surface and the journey design, and their text is pasted) and the matched rule
      files (§ 56) are done. Two things are still the agent's: whether the observability lens
      applies to the change ("any code that handles HTTP/GraphQL/gRPC…", the lens's own `n/a`),
      and reading the checklists a pasted lens names (`api-rest-requirements.md`,
      `api-graphql-requirements.md`, `observability-checklist.md`) from disk rather than having
      them pasted. Resolve both in the session, lean: paste only what applies.
- [ ] **Make the rules a phase was handed part of the phase record.** The lens half is done: the
      Trust Ledger carries one evidence line per lens dimension, `skipped — <reason>` included,
      and the hook keeps the report (§§ 14, 21, 41). The rules a dispatch carried are only in
      `.git/sparkle-dispatches.log` (§ 47), which stays on one machine and is not pushed, so they
      cannot be inspected from another clone, and Phase 22 cannot rank a rule from them. Write
      the carried rules into the phase's Trust Ledger (the `phase: -` block, for a task that drops spec).

Relation to other phases: shares the standards step with **Phase 23**'s severity fast path —
same files, so sequence the two loosely. The rules record in the last item is what Phase 22 needs
to rank a rule.

---

## Phase 75 — Bounded fix-authority for read-only gate agents

Added 2026-09-17, same source lesson. Its QA agent fixes trivial mechanical findings itself
(formatting, a missed lint rule) and only routes behavioral defects upstream, "which keeps the
loop short." `build-standards-agent.md:6` is `verify`-shaped (`Read, Glob, Grep, Bash`, no
`Write`) by the same Phase 3/61 discipline that keeps conformance-checking separate from
mutation — correctly, for anything requiring judgment. But it means a purely mechanical Blocker
(a `naming`/RENAME finding when naming-glossary is `enforce`, §15, or a magic-number
extraction) pays for a full Step 8a → TDD Agent redispatch identically to a real defect, even
though `scripts/glossary-lint.sh` already computed the exact fix deterministically.

- [ ] For the closed set of findings the Standards Agent already derives mechanically from a
      script (glossary-lint's `RENAME` class is the clean case — the script names the exact
      `file:line` and the fix verbatim), let the `/sparkle:build` session apply that specific, deterministic
      edit itself rather than re-dispatching the TDD Agent — the same Tier 2 pattern
      (`context/model-selection-strategy.md` Rule 0: "model proposes, script verifies") applied to
      the fix side instead of the check side.
- [ ] Do **not** grant `build-standards-agent` a general `Write`/`Edit` — that would blur the
      `verify`/`mutate` shape boundary Phase 3/61 deliberately drew. The fix stays
      applied by the build session and mechanical-only; anything requiring the agent's own judgment still
      routes to the TDD Agent under Iron Law.
- [ ] While touching this file: `build-standards-agent.md`'s own Step 8a Loop Termination
      Criteria (`Escalate: 2 iterations without resolution`) is an attempt-count rule sitting next
      to `iron-law.md:78-102`'s explicit rejection of attempt-count escalation ("try harder" is
      not a signal). These aren't necessarily in conflict — one is an outer safety-net budget, the
      other governs whether a single TDD-agent fix pass is well-reasoned — but nothing says so.
      Add one cross-referencing sentence wherever the two are read together so a future edit
      doesn't "fix" one to match the other's philosophy and break the two-layer intent.

---

## Phase 76 — Engineered handoffs between specialists across phase boundaries

Added 2026-09-17, same source lesson. Its Orchestrator's real job is engineering handoffs: each
specialist's dispatch prompt carries the relevant spec sections *and* the prior specialist's
completion report, so "the frontend dev... never guesses a field name" — it builds against the
backend's actual example request/response. Sparkle's Step 3 TDD dispatch
(`context/build-steps/step3-tdd.md:37-55`) already injects `SYSTEM PATTERNS` and `NAMING
CONVENTIONS` into the cacheable prefix (Phase 56's exact mechanism — the build session resolves
shared context once and injects it, rather than leaving discovery to the agent), but nothing
carries the *previous phase's actual interface* forward: a phase N+1 TDD Agent building a UI
against phase N's API gets "Phase description and requirements" from the task file, not phase
N's concrete endpoint shapes — it re-derives them by reading code, which is exactly the search
Brolly's pattern exists to avoid.

- [ ] Extend the build session's existing prefix-injection machinery (Phase 56's mechanism,
      already used for `SYSTEM PATTERNS`/`NAMING CONVENTIONS`) with a **prior-phase interface
      block**: when phase N+1's task description references phase N's output, pull phase N's TDD
      Agent completion report (`Source Files Created/Modified`, any documented API/interface
      shape) forward into phase N+1's dispatch prompt. No new mechanism — this is the same
      injection pattern applied to a fourth block.
- [ ] Name the underlying planning heuristic explicitly where a spec's phases are
      split (`agents/spec-writer-agent.md`): when a plan splits a feature across a service boundary (an API a later phase's UI
      or a different service consumes), sequence those as separate phases specifically so the
      interface gets written down and threaded forward, rather than splitting only by
      file/component convenience. This is Brolly's stated reason for running backend-then-frontend
      sequentially rather than in parallel — the contract discipline is the point, not the
      ordering.

---

## Phase 91 — API design conformance: spec-versus-code drift (the rest shipped)

Added 2026-10-22 (Marc). **Related to Phase 64** (OWASP API Security Top 10) and **Phase 63**
(contract testing). The linter, the ruleset, the missing rules and breaking-change detection
shipped in 19.23.0 (`docs/quality-programme-design.md` § 45): Spectral against the project's
`.spectral.yaml` reads `interoperability`, oasdiff reads `api-compatibility`, both per phase and
in the generated CI.

- [ ] **Spec-versus-code drift as a test, not a checklist line.** The Standards Agent's checklist
      line "OpenAPI spec matches implementation" (`context/api-rest-requirements.md`) is still an
      agent's reading. Not built in 19.23.0 because no one tool for the supported stacks does it
      deterministically without running the service: Prism's proxy, Schemathesis and Dredd all
      send HTTP to a running app. The deterministic route is for code-first projects: regenerate
      the document from the code and `git diff --exit-code` it. ASP.NET Core does it at build time
      with `Microsoft.Extensions.ApiDescription.Server`
      ([Microsoft Learn](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/openapi/aspnetcore-openapi)),
      FastAPI's `app.openapi()` returns it ([FastAPI](https://fastapi.tiangolo.com/how-to/extending-openapi/)),
      NestJS's `SwaggerModule.createDocument()` builds it ([NestJS](https://docs.nestjs.com/openapi/introduction)).
      It needs a command the project declares (as latency's is, in `technology.md`) and a script
      that runs it and diffs the document. Spec-first projects stay with the contract test
      `scripts/adversarial-techniques.sh` already triggers (Phase 63, 18.8.0). Build it with that
      item rather than twice.

**Open decision.** D1: Spectral or [OpenLint](https://github.com/openlint), a community fork of
Spectral (read 2026-10-22: Apache-2.0, early, no release a project could pin). Spectral shipped.
Before switching, check whether `templates/spectral-template.yaml` loads unchanged in OpenLint; if
it does, the choice stays reversible.

**Out of scope:** GraphQL (Spectral reads OpenAPI and AsyncAPI; GraphQL needs a different tool,
named separately), and security rules (Phase 64). Drift in Sparkle's own docs stays with Phase 82 (which holds
39) and Phase 94.

---

## Phase 46 — Grilling: a shared batched-frontier interview primitive

Added 2026-08-23, from a review of [mattpocock/skills'
`grilling`](https://github.com/mattpocock/skills/blob/main/skills/productivity/grilling/SKILL.md).
`commands/brainstorm.md:8` states its clarifying-question step runs *"one-question-at-a-time"* —
every question is a separate round-trip. The source pattern asks every currently-answerable
question in one numbered round, each with a recommended default, waits for the user, recomputes
what's newly answerable from the answers, and repeats until nothing is left unsettled.

23.0.0 built the rounds into `context/spec/feature-spec.md` (every settled question in one
numbered round with a recommended answer; facts are looked up, only decisions are asked). What is
left is the measurement.

- [ ] **Benchmark before/after via Phase 14's harness once it's baselined.** This is a behavioral
      change to the main conversational entrypoint, not a pure content addition — it earns the
      same "measure, don't assert" discipline as any other lossy change: turns-to-
      plan and human back-and-forth, compared on a `hello-world`-scale brainstorm run on each side
      of the change.

---

## Phase 18 — Story Complete seam 2 — the gate

**18a shipped in 9.2.0 (2026-09-27):** the opt-in `nsm-validate` gate, `scripts/spec-gate.sh`. It
proves the universe is present and internally valid, not that the tests built the specified
feature; that needs Test Continuity, 18b below. Why Story Complete stays a separate engine that
Sparkle calls, and the boundary between them: `docs/story-complete-integration-design.md`.

**Two decisions that shape 18b (Marc, 2026-09-27).** The gate has no `WARN` state: `nsm-validate`'s
own `WARN`, and later Continuity's warn-only rules, fold into PASS; when Phase 77 builds `WARN`, map
both to it. And in build's one pass for a task that drops spec, the spec check is an instruction the model is told
to run, not a guarantee: a commit hook and stronger wording were both declined, because Continuity
is what protects a project from spec drift. Until 18b lands, do not describe that path as enforced.
The first real run of 18a moved to Phase 15 (2026-11-03); it runs on Story Complete (2026-11-09).

- [ ] **18b: the Continuity check.** Story Complete's BUG-A01 and A02 are fixed (its roadmap,
      2026-10-02) and its Continuity tools exist. Waiting on their first real run against its
      self-model. Not one command — `continuity_plan.py`, `extract_pytest.py`,
      `continuity_manifest.py`, `continuity_check.py` are four steps — so Sparkle wraps them in a
      Tier 0 script, consuming it in baseline mode first, beside `spec-gate.sh`. Two constraints to design around:
      the extractor is pytest-only, so any other stack needs a runner adapter; and Story Complete's
      own plan runs the first real pass in baseline mode, which reports and blocks nothing, so
      Sparkle should consume it that way first. **Must cover a task that drops spec**, not only
      build's phases: there the spec check is an instruction, and Continuity is what closes
      that hole (decision above).
- [ ] **18c: link C4 components to Story Complete nodes** (Marc, 2026-11-11). The two are
      complementary lenses on one system: Story Complete is the functional view (what the product
      must do, authored on purpose and validated), C4 the technical view (what the code is,
      derived from it). Today nothing joins them. A link from each C4 component to the universe
      nodes it implements would let Scout see which components a functional change touches before
      it traces the code, let `/sparkle:verify` check that a changed component's stories still
      hold, and let `/sparkle:close` flag a component no story accounts for, or a story no
      component implements. This is the C4 half of what 18b does for tests. It is also what would
      make C4 earn its place in ignite: today only `c4-glossary.md` is read by a step that
      decides anything (Phase 15's rerun, 2026-11-11, measures which C4 files later sessions
      open). Design the link's home first (a field on the C4 component doc, or a manifest beside
      Continuity's), after 18b's first real run.
      Left for later (batch 3, item 18): the rest of C4 (component, container, context, backlink,
      verifier agents and their templates) stays as an opt-in command until this or Phase 99 gives
      those docs a reader; batch 3 only dropped the per-phase drift check and the entity roll-up.
- [ ] **Raise with Story Complete: a crash reads as a spec failure.** Found by hand while
      building 18a: a node whose `"id"` is a number crashes Pass 1
      (`nsm/_pass1.py` `_p1_check_id_prefix`, `AttributeError`), and an uncaught Python exception
      exits 1 — `nsm-validate`'s code for "the spec has a problem". `spec-gate.sh` reads a
      traceback as `ERROR`, whatever the code, so Sparkle is safe; the validator should report
      the bad id as a Pass 1 issue instead of crashing.

---

## The bar for new work

An idea stays open only if it clears both:

1. **It describes a failure seen in a real session.** Not a guess about what might go wrong.
2. **It fits the philosophy.** Sparkle is an engineering discipline proven by checks, and
   adoption is the goal, so removing surface beats adding it.

If the behaviour can be built from commands, scripts and agents Sparkle already has, it does not
get a new command or agent. Ideas turned down are listed, with the reason, in
`docs/not-doing.md`; read it before proposing one again.

---

## Ideas not scheduled

Each is a one-line idea with its source, from the batch 4 research (2026-11-12). None is in the
queue. Each waits for a real session that shows the failure, then gets a queue row.

- **Screenshot (visual regression) testing, near the end.** Playwright `toHaveScreenshot` in CI as
  `ux-consistency`'s checker, off by default. Large. Source: batch 4 research on quality and
  security, § 5.
- **Redo a phase from build's `changes-requested` answer, with `git revert`.** Deferred: it needs a
  real case and firm requirements first. Source: batch 4 research on the git workflow, § 3.
- **Effort is unmeasured.** Build a 10-case golden set, then A/B effort levels and prompt trims.
- **Fold `build-verifier-agent` into a script,** with commit-guard C6 reading the script's record.
  Only with the golden set above.
- **Fold the spec writer,** measured on Hello World first.
- **C4 glossary aggregator, backlink and verifier become scripts.** Phase 99 holds the plan.
- **Parallel builders as an opt-in runner:** one headless session per task.
- **"Maintain":** an issue number or alert feeds Scout as a request (from the ADLC posts).
- **A large-read hook** in the style of Spotify's shunt, only if telemetry shows full reads of big
  files.
- **A command size ceiling:** move the case-only sections of `commands/build.md` and
  `commands/close.md` into `context/`.
- **Every "never" and "must" sentence is backed by a script check, or deleted,** after the emphasis
  strip. A rule a check backs keeps its prompt line: the line makes a miss rare, the check makes it
  impossible.
- **A merge Danger line in PR bodies:** one-way or two-way door, and blast radius.
- **Scout reads the futures ledger.** `/sparkle:close` flags a file that keeps getting worse
  (`THRESHOLD` in `.sparkle/futures-ledger.md`), but nothing before build reads it. When a file
  Scout traces has a crossing, Scout cuts a preparatory `refactor` task or writes why not, and a
  G-check in `scout-graph-check.sh` holds it. Adds a gate, so it waits for a real session where a
  change was bolted onto a flagged file. Source: `unclebob/ub-mode`, "Subtract before you add"
  (2026-11-13); the wording half is in batch 5.
- **The review model for parallel runs: review the plan before, machines check every step, a
  person reads the trust package after.** From a talk with Marc (2026-11-13) on the pull between
  `max_parallel` (batch 5), PR size and review apathy. Machine checks stay at every step: some
  proof exists only at the time (C10's red before green), an early catch is cheaper, and a
  per-task record names the task that broke. Human review moves to the ends. The trust package
  shows the code meets the spec, not that the spec is right, so at a high `max_parallel` the
  person's main review is the feature spec and Scout's approval. Four parts, each waiting for a
  real overnight run:
  - **A morning review list.** One view of a feature's open task PRs, sorted by need: `Not
    covered` items, departures from the plan and risk signals first, green low-risk PRs last.
    Transcribes and cites like the trust package; computes nothing.
  - **A `review-quality` checker.** The dimension has no checker. A GitHub-data reading, such as
    a PR merged fast with no comment while its `Not covered` list was not empty, would measure
    rubber-stamping instead of assuming it.
  - **Stack a `blocked_by` chain in autonomous runs.** A blocked task waits for its blocker's
    merge, so an overnight chain stops after one task. Building the next task on the previous
    task's branch fixes that. Tasks run `together` share no files, so stacking does not help
    them. `docs/not-doing.md` turns down stacked PRs for this repo's batches (#245 landed in a
    dead branch); this is narrower and must answer that failure and the rebuild that follows a
    change to a lower PR.
  - **One PR per task stays at any `max_parallel`.** If the trust package is what people review,
    PR size matters less, but each `Not covered` item still has to name one task. Revisit only
    with evidence.
- **Overlap with native Claude Code features:** worktrees, `/verify` and `/loop`.
- **E2E screenshot retention.** Screenshots now stay where Chrome's `computer` tool saves them, so
  `context/verify/e2e-init.md` Q12 and `artifact_git_policy: commit` no longer cover them. Decide
  where they live.
- **Pin Sparkle's own workflows by SHA.** The workflows Sparkle generates for a project are pinned
  (QC13); the ones in this repo's `.github/workflows/` still pin actions by tag.
- **A per-phase `accessibility` reading.** The dimension now shows in ignite's proposal, but a
  phase's evidence entry for it reads `not covered`.
- **Reflect after close promotes nothing to the roadmap.** A reflection written after
  `/sparkle:close` proposes rules on the learning PR, but its Technical Debt items reach no roadmap
  item.
- **Split mode needs a hand merge for learned rules.** With `metadata_branch` apart from
  `pr_target`, a merged learning PR reaches task branches only once someone merges
  `metadata_branch` into `pr_target`.
- **Multi-repo projects.** One feature whose work spans separate repositories (for example an API
  repo and a web repo). Today everything assumes one repo: `.sparkle/` and Scout's graph live in
  it, a task's `files` are paths in it, `scout-ready.sh` reads its git, and the dispatch and
  test-run records the commit checks read are in its `.git/`. Questions to answer first: where
  the feature's spec and graph live (one coordinating repo, or each repo); whether a task stays
  in one repo with one branch and PR (likely yes, so the trust package stays per PR) and
  `blocked_by` crosses repos; how `scout-ready.sh` learns a task in another repo is done; how
  `/sparkle:verify` runs the pieces together; and how a session reaches the other repo (Phase 33's
  cross-package item covers the same permission question inside one monorepo). Source: Marc,
  2026-11-13.
- **Sparkle's agents skip the CLAUDE.md files they do not need.** Claude Code gives a custom
  subagent the whole CLAUDE.md set, the user's global file included, unless its definition sets
  `omitClaudeMd` ([docs](https://code.claude.com/docs/en/sub-agents), "Built-in subagents"). No
  Sparkle agent sets it, so a user's unrelated instructions reach every agent. First test whether a
  plugin agent honours the field. Then set it on agents that need no project conventions (the C4
  helpers, the E2E synthesizer) and keep it off the TDD agent, which may need the project's build
  commands. Measure before and after with the `OTEL_LOG_TOOL_DETAILS=1` item. Source: Marc,
  2026-11-13.
- **Spec shows each design section with the smallest visual.** `context/pr-conventions.md`
  already asks PR bodies for the smallest picture that makes a change's shape clear (pseudocode,
  call tree, shallow file tree, `+`/`-` diff sketch, short sequence diagram), from humanlayer's
  `show-me` skill. The spec stage, where a person approves a design section by section, has no
  such rule, and `context/spec/feature-spec.md` says "There is no visual companion; this is text
  only." That line dates from Sparkle 1.0.0 and rules out a browser companion page; a text diagram
  in the terminal is still text. Reword it so a design section whose shape words do not make
  clear gets one small visual beside its sentence, and keep "no browser page". Wording only.
  Source: batch 4 skills research row 12, option (b); Marc, 2026-11-13.
- **A prototype answers a question about feel.** A question about layout or how something feels
  cannot be settled by asking it; a throwaway prototype can. Scout makes a design-question task
  (the existing `steps: [spec, close]` shape) whose result is a throwaway prototype on its own
  branch plus a recorded verdict. No new agent; the prototype gets no tests, keeps no data, and
  starts with one command. Waits for a real UI project that hits it. Source: aihero.dev
  `skills-grill-me` and mattpocock/skills `prototype` (batch 4 skills research row 16); Marc,
  2026-11-13.
- **A test for what a design doc records.** Record a decision only when it is hard to reverse,
  surprising, and a real trade-off. It keeps `.sparkle/design/` files short and names what a
  reader needs. Wording in `context/spec/feature-spec.md` and the design lenses. Source:
  mattpocock/skills `domain-modeling` (batch 4 skills research row 15, marked "do now" but not
  done); Marc, 2026-11-13.
- **Reflect asks about tool waste and missing information.** Two questions in
  `context/stages/reflection.md` § What to Evaluate, from retro's categories: did the agent repeat
  costly work (the same large file read again, a slow command run where a fast one would do), and
  what did it need but not have (a log, a doc, a command it could not run)? Each answer becomes a
  learning or a Sparkle correction, never a count: the file already says not to tally tool calls,
  because nothing reads a tally. Source: aihero.dev `skills-retro` and mattpocock/skills `retro`
  (batch 4 skills research row 19); Marc, 2026-11-13.
- **Ignite offers the sandbox with a domain allowlist.** Sparkle lists its outbound calls
  (`docs/network-calls.md`) but limits none. Claude Code's sandbox can limit the domains shell
  commands reach (`sandbox.enabled`, `sandbox.network.allowedDomains`), seeded from that page and
  the project's registries. It covers Bash only, and on native Windows "Claude Code runs commands
  unsandboxed" ([docs](https://code.claude.com/docs/en/sandboxing)), so ignite offers it only where
  it works, as a block to paste like the secrets deny rules (a plugin cannot ship settings).
  Source: batch 4 quality and security research § 4(b); Marc, 2026-11-13.
- **Research treats fetched pages as data.** The research lanes fetch web pages and their briefs
  feed the spec. Learned rules pass `rules-safety-guard.sh` and pasted critiques
  `critique-paste-guard.sh`, but nothing screens a brief for instructions planted in a page, and
  the lane and synthesis prompts do not say to treat page text as data. First, a prompt line in
  both; then decide whether a scan like `rules-safety-guard.sh` fits the briefs. Source: Marc,
  2026-11-13.
- **Ignite says when `SPARKLE_TOKEN` expires.** The per-PR CI's verdict job needs a long-lived,
  read-only token stored in each project. Ignite's message should say to set an expiry and how to
  renew it. Source: batch 4 quality and security research § 4(a) gap 6, not yet done; Marc,
  2026-11-13.
- **Ignite starts from risk, and names every gap.** 23.0.0 stopped ignite locking in what a
  project already tests (proposals come from detected surfaces; a config file never counts as a
  reading; skipped "needs setup" items go to `quality-gaps.md`). Two parts of the tautology
  remain. (1) Nothing asks what failure would hurt most, so a payments API and a hobby CLI with
  the same surfaces get the same list in registry order. One question ("What failure would hurt
  this project most?"), mapped to dimensions, would put those first. (2) Fitting dimensions with
  no Sparkle checker show only as a count ("Cannot check yet"), so Sparkle's checking ability
  decides what the human is asked about. List them by name, each offered as "a person reviews it"
  (human-attested) or "off, on purpose". Part (2) changes what
  `scripts/quality-topology-check.sh --propose` prints, so it needs tests and mutant rows. Also
  worth asking the human to confirm the detected surfaces, since an unrecognised API gets none of
  its dimensions. Source: Marc, 2026-11-13; follows batch 4 quality and security research § 1.
- **C7 refuses extra lenses.** C9 already fails a standards dispatch that carried a rule the
  selector does not pick; C7 checks only that every owed lens was sent. Add the same check the
  other way, with a mutant row proven red. Source: Marc, 2026-11-13.
- **Keep a "runs alone" task off a `together` line.** `max_parallel` caps the group size, but
  `scout-ready.sh` does not know which tasks Scout said run alone (a model-map signal or a design
  question), so at N above 1 a risky task can still be listed with another. Today the plan and the
  user guide tell the person to start those alone. Source: batch 5 T2, 2026-11-13.
- **Two mutant rows survive.** `overlap-order-ignored` (`tests/mutants/b3-lessons.tsv`) and
  `BUG-104-commitguard` (`tests/mutants/bughunt-2026-11-06-a.tsv`) break their check and no test
  goes red, before and after the batch 5 rename. Strengthen the tests or re-point the rows. Source: batch 5 T5's
  partial mutant run, 2026-11-13.
- **A .NET marker rule in ignite's linter advice.** Ignite names ESLint `no-warning-comments` and
  Ruff `FIX001`, `FIX002`, `ERA001`; no .NET analyzer rule was confirmed in official docs, so none
  is named. Source: batch 5 T4, 2026-11-13.
- **A branch named exactly `sparkle`.** Git cannot hold `sparkle` beside `sparkle/admin`, so a
  project with one gets a git error when Sparkle first makes its own branches. Doctor or ignite
  could say so. Source: batch 5 plan, 2026-11-13.
- **Reflect runs on a task that did not finish.** Reflect exists to salvage a failed run, but its
  phase gate (`phase-approval-check.sh --all-built`) and its Step 1 both stop when a build phase is
  unfinished, and its description says 'finished work'. Open design questions: what it reads when
  there is no capture, and how the learning PR marks rules that came from a failed run. Source:
  Marc, 2026-11-14.

---

## Parked — kept, not wanted until a user or a real run asks

Parked 2026-11-10 (the roadmap review Marc approved that day), and cut to one line each on
2026-11-12. Parking is not dropping: each phase still has its reasoning and its items, in git
(`git show a7c2744:ROADMAP.md`). Most add surface — a command, an agent, a gate or a config key —
which Sparkle does not take on while it has no users. A parked phase is written again in today's
terms, and given a queue row, when it is taken up.

- **Phase 53 — Agentic Archaeology: why the code is shaped this way.** Parked because it adds a command and an agent while Sparkle has no users. PR1, the history lane as a sixth `/sparkle:research` lane, is the only cheap test of the bet; start there when it is taken up.
- **Phase 78 — Whole-repo sweeps inside Sparkle: `/sparkle:futures`, `/sparkle:bug-hunt`, `/sparkle:docs-review`.** Parked because it adds three commands and three agents while Sparkle has no users, and its originals already serve Marc. Shortened 2026-11-10 (its graph-node text was stale). The bug-hunt lens was checked against the repo on 2026-11-14 and the lines below add what the old text lacks; the futures and docs lenses were not re-checked.
  - **Where the spec is.** `git show a7c2744:ROADMAP.md`, § Phase 78: the finding contract (78a's first item), § 78c, § Decided and § Open. It holds except where a line below says otherwise.
  - **What it adds that Sparkle lacks.** Build's adversarial step (`agents/build-adversarial-verifier-agent.md`) attacks one phase's diff and proves the *tests*: a kept test passes on the real code and fails on a broken copy. A hunt reads the whole repo, riskiest code first, for checks nobody wrote, and proves the *bug*: a repro fails on the real code. Mutation changes only lines that exist, so it cannot find a missing check. The two meet only when an adversarial candidate fails on the real code (`DEFECT_FOUND`).
  - **Port the skill as it stands on the day**, not as it stood on 2026-09-21. Since then it gained an aiming step (surviving mutants and uncovered branches set the reading order), a repo-wide search for the same shape after each find, a measured number on each ⚑ decision item, and a proposed ratchet per verified bug.
  - **A script checks the hunt's record** (new, from "quality is proven by scripts"). A guard shaped like `scripts/adversarial-guard.sh` reads the hunt's log and fails when a finding listed as verified has no recorded gate-on fail and gate-off pass, or when the "areas not swept" list is missing. It cannot prove the right files were read; the report says so.
  - **INFO findings are out** (Marc's standing ruling): not counted, not ⚑, not in the fix order. This replaces the old text's "INFO becomes a decision-to-revisit record".
  - **Answered since.** § Open asked whether the commands work with no `.sparkle/`. They do not: the version check in `context/preflight.md` stops every command but `ignite` and `doctor` when `.sparkle/sparkle-config.md` is missing. Retiring the personal skill still waits on choosing between exempting the hunt and requiring ignite first.
  - **Open, new.** (1) One mutation mechanism: does the aiming step read the weekly sweep's report (`scripts/mutation-sweep.sh`, built after this phase, which picks its own module) or run that script on modules the hunt names? (2) Fixing stays a separate run, and `/sparkle:build` can take the remediation document as a request for Scout to size; does an un-gated repro's failing run count as the task's red run for `commit-guard.sh` C10?
  - **Take it up when** a Sparkle user who lacks the personal skill asks for a whole-repo hunt. Until then the skill runs beside Sparkle unchanged.
- **Phase 79 — Retire subcommands: every task gets its own command.** Parked because it grows the slash menu by four commands and forces a major bump. Revisit if Phase 15 shows that finding a mode by its word hurts. `/sparkle:ignite e2e` and `/sparkle:ignite ux` went in 20.0.0 without this phase: verify sets itself up (Phase 108).
- **Phase 81 — Decision maps: chart large work as a graph of open decisions.** Parked because it adds a command and a file type for a problem Scout's graph may already solve (its first item). Its fog-of-war block was rewritten 2026-11-10 as a question about Scout.
- **Phase 30 — C4 as the SDLC spine: progressive artifacts gate discovery and development.** Parked because it adds a task-file field, a lint rule, two spec steps and a Java tool, and it was designed on the complexity levels and the workflow graph, both since removed. Shortened 2026-11-10; the full text is in git history (`git show 5410ede:ROADMAP.md`). Restate it against Scout's graph before taking it up.
- **Phase 42 — Adversarial constraint review: attack the spec's constraints before the human approves it.** Parked because it adds an agent before the spec's approval, with no observed spec failure yet to justify it. Shortened 2026-11-10 (it named workflow-graph nodes and the old code reviewer, both removed); the full text is in git history (`git show 5410ede:ROADMAP.md`).
- **Phase 50 — Test seam: a declared, human-confirmed test boundary.** Parked because it adds a field and a gate; wait for a real spec run that shows tests written at the wrong boundary.
- **Phase 60 — Work item types: five values, and modernization gets a home.** Parked because it is the widest edit surface in the file. Phase 70 marks a bug with a Scout field instead of waiting for a `Defect` type.
- **Phase 83 — Modernization-grade proof: what Sparkle should take from `code-modernization`.** Parked because it needs Phase 60 (parked) and was scoped from the plugin's README summary only.
- **Phase 19 — Story Complete seams 1 and 4.** Parked because it waits on Phase 18 being used on real work, and its rule promotion waits on Phase 22.
- **Phase 37 — GitHub Issues integration (one-way, GitHub only).** Parked because its own bar is that a team asks for it, and it adds a config key.
- **NFR INVEST criteria — needs a task-native rewrite.** Parked because it is tied to the Story Complete seams (Phase 19, parked), and its "Independent" check overlaps what Scout's graph already does with `blocked_by`. Moved here from § Blocked, 2026-11-10.
- **Phase 29 — Domain health at version boundaries.** Parked because it needs C4 artifacts from a real project.
- **Phase 66 — SPACE-native measurement: the human is the bottleneck, not the pipeline.** Parked because a halt (clean-tree, `gh` missing) leaves no record yet, so there is nothing for a ledger to count.

---

## Finished phases

One row each, in the order they were finished. What each changed is in `CHANGELOG.md` under the
versions named, and the old text is in git (`git show a7c2744:ROADMAP.md`). Old names in these rows
(the workflow graph, the orchestrator, `/sparkle:ship`) are history.

| Phase | Name | When |
|---|---|---|
| 1b | The PR body as a reviewed artifact | 2026-08-12 to 2026-08-16 |
| 2 | Deterministic guardrails: make the invariants fail closed | 4.1.0 to 4.18.0, 2026-08-12 to 2026-08-16 |
| 3 | Register the agents and bound their tools | 4.7.0 to 7.4.0, 2026-08-15 to 2026-09-09 |
| 4 | Broken paths and stale references | 4.8.0, 2026-08-15 |
| 5 | The futures ledger | 4.9.0 to 4.19.0, 2026-08-15 to 2026-08-16 |
| 6 | Workflow graph I — schema, validator, and a derived `/sparkle:go` | 4.10.0 to 4.11.0, 2026-08-15 |
| 7 | Workflow graph II — the `entry` lane and commands as entry points | 4.10.0 to 5.0.0, 2026-08-15 to 2026-08-26 |
| 8 | The taxonomy linter as code | 4.9.0 to 4.13.0, 2026-08-15 to 2026-08-16 |
| 9 | The Iron Law fix loop | 4.15.0 to 4.17.0, 2026-08-16 |
| 10 | Structural feedback in `/sparkle:reflect` | 4.9.0 to 7.4.0, 2026-08-15 to 2026-09-09 |
| 12 | Permission posture: keep the deny list, drop the allow list | 2026-08-17 |
| 13 | Test the shipped executable surface | tests only, 2026-08-18 to 2026-10-29 |
| 16 | Glossary teeth | 4.24.0 to 4.26.1, 2026-08-18 to 2026-08-24 |
| 20 | Workflow graph III — the `make` lane and loops-as-declarations | 4.25.0, 2026-08-18 |
| 24 | Workflow graph IV — remaining lanes | 4.26.0 to 6.0.0, 2026-08-18 to 2026-08-26 |
| 26 | Prose polish | 4.26.0 to 4.26.2, 2026-08-18 to 2026-08-24 |
| 32 | The journey template | 4.26.1, 2026-08-24 |
| 34 | Vendor neutrality: name the seams, route the literals, declare the trades | 2026-08-23 |
| 44 | Agent-facing prose craft (Lens 5) and its lens for Phase 26's remaining shards | 4.26.2, 2026-08-24 |
| 47 | Diagnosing-bugs: a loop-construction catalog for the Iron Law | 7.5.0, 2026-09-10 |
| 52 | Lane-mirrored command structure | 5.0.0 to 17.0.3, 2026-08-26 to 2026-11-03 |
| 54 | Bug-hunt remediation | 6.0.4, 2026-09-01 to 2026-11-03 |
| 61 | Split the code reviewer: a standards agent and an adversarial verifier | 7.2.0, 2026-09-07 |
| 62 | The trust package: make the human gate cheap | 7.2.0 to 7.3.0, 2026-09-07 |
| 65 | Vocabulary audit | docs only, 2026-11-03 |
| 67 | "UAT" is a misnomer: rename the lane to `e2e`, unify finding severity | 8.0.0 to 8.0.1, 2026-09-12 |
| 85 | Bug-hunt: BUG-42 pinned as not a bug | tests only, 2026-11-03 |
| 86 | Bug-hunt | 9.1.5, 2026-09-27 |
| 89 | Scout: read the code, split the request into a graph of session-sized tasks, and delete the levels | 9.3.1 to 16.3.1, 2026-10-23 to 2026-11-02 |
| 93 | After the PR: a failing check shows in the plan view, with a capped repair | 19.26.0, 2026-11-08 |
| 96 | Run the build orchestrator once, then fold the agents that buy nothing | 16.5.0, 2026-11-03 |
| 97 | Track the plan, not the run | 11.0.0, 2026-10-30 |
| 100 | Scout justifies the steps a task skips | 15.1.0, 2026-11-01 |
| 101 | Four stages: spec, build, verify, close | 12.0.0 to 16.0.0, 2026-10-31 to 2026-11-01; Hello World re-recorded 2026-11-09 |
| 102 | `creative` → `design`, `archive_strategy` → `close_strategy` | 18.0.0, 2026-11-03 |
| 103 | Rename Sparkle's internal leftovers | 18.1.0, 2026-11-03 |
| 104 | Windows in CI | CI only, 2026-11-07 to 2026-11-08 |
| 108 | Verify sets itself up: `ignite e2e` and `ignite ux` move into its first walk | 20.0.0, 2026-11-10 |
| 109 | One command for shaping work: `/sparkle:spec` takes in brainstorm, research and design | 20.0.0, 2026-11-10 |
| 110 | One build command: `/sparkle:task` folds into `/sparkle:build` | 20.0.0, 2026-11-10 |
| 111 | Each check runs when it measures best: `verify` as a time a check can run | 20.0.0, 2026-11-10 |
| 15 | Prove it works (+ 17): the first real run, one task on Story Complete from ignite to close, with telemetry; its 41 friction items fixed or cut in batch 6 | run on 24.0.0, 2026-11-13; fixes in 24.2.0, 2026-11-14 |

---

## Dropped — recorded so they are not re-derived

Not done, not scheduled, and deliberately so. One line each: the name and the reason. The full
reasoning for everything dropped before 2026-11-10 is in git history (`git show 5410ede:ROADMAP.md`).

**Dropped 2026-11-10 (the roadmap review Marc approved that day).**

- **Phase 31 — Reversibility decay** (a Reversibility Note convention and a doctor check): no observed failure asks for it.
- **Phase 41 — Schedule by locality** (order work by C4 construct): it rests on Phase 30's field, which is parked, and its premise no longer matches `commands/roadmap.md`.
- **Phase 45 — Code review smell baseline: the missing nine**: settled by `context/lenses/code-smells.md`, which leaves open-ended structural smells to the human at the gate.
- **Phase 51 — A canonical registry of Sparkle's own leading words**: a registry and a lint for internal vocabulary; the vocabulary audit (Phase 65) already did the useful part.
- **Phase 80 — `/sparkle:project-status`** (the plan as a picture, behind a new command): folded into Phase 107, which draws the plan with no new command (Marc, 2026-11-10).
- **Phase 73 — A dead-zone detector**: the 2026-11-03 hand count found no dead files, and `scripts/reference-guard.sh` already checks every path resolves.
- **Phase 12's last item** (re-check the other "already aligned" entries): no finish line. Phase 12 is otherwise done.
- **Phase 34's last item** (audit skills once they grow past one file): a condition, not work. Phase 34 is otherwise done.
- **Phase 49's generator** for the command reference: `scripts/command-table-check.sh` already holds the tables to each command's `description:`.
- **Phase 22's `/sparkle:outcome` command**: the observability loop needs a deferred check, not a new command.
- **§ Deferred: a one-off `domain-modelling-analysis` run against Sparkle**: stale; it waited on Phases 16 and 4a, both done, and on a repo shape that has since changed.
- **§ Deferred: whether `1.0.0` should be the last squashed commit**: stale; the repo now has over a thousand commits.
- **§ Deferred: mapping an AI session into Jira with pre and post-tool hooks, and a check of whether session logs hold enough for engineering-ROI metrics** (2026-08-23, cut 2026-11-12): no user asked, and nothing in the roadmap needs either. The text is in git.
- **§ Audit baseline** (what the prompt audit found clean, cut 2026-11-12): a record, not work; its one rule, that model tiers are named by tier and not by model ID, stays in `context/model-selection-strategy.md`.

**Dropped earlier.**

- **Phase 52's `skills/`-layout test** (2026-11-03): it answered a lane-folder question the removed lanes made moot; whether commands become skills is a line in Phase 79.
- **Phase 11: split `context/c4-iac-adapters.md`** (2026-11-03): `/sparkle:c4` runs rarely and the two agents that load it use most of it.
- **Phase 11: a size ceiling on agent files** (2026-11-03): the main-path files have not grown, and a ceiling would fire on legitimate moves.
- **Phase 11: split the prologue's detail files** (2026-11-03): the session already reads them by section.
- **Phase 13: a wiring smoke test through `claude plugin eval`** (2026-11-03): `scripts/hello-world-check.sh` already drives a real session through the chain.
- **Phase 19, Seam 3: a task's complexity level from Story Complete's blast radius** (2026-11-03): the levels are gone; Scout sizes tasks by reading the code.
- **Phase 23: re-examine the old code reviewer** (2026-11-03): Phase 61 split it, and `scripts/adversarial-guard.sh` checks the adversarial verifier's evidence.
- **Phase 23: a text-only end of turn in the build orchestrator** (2026-11-03): the orchestrator was folded into the `/sparkle:build` session (16.4.0).
- **Phase 48: a schema change for fog** (2026-11-03): the workflow graph and its schema were removed (Phase 97).
- **Phase 60: stop using the complexity level as a proxy for work type** (2026-11-03): the levels were removed (10.0.0).
- **Phase 74, scope the build orchestrator's write grant** (2026-11-03): the agent no longer exists.
- **Phase 82: "Level 1 has no independent judge"** (2026-11-03): since Phase 100 a no-spec task runs every quality step it keeps, and commit-guard C6 refuses a commit that skipped one.
- **§ Blocked: PR descriptions need a more human voice** (2026-11-03): answered by the beat format in `context/pr-conventions.md` § 1.2.
- **Running Scout on demand, not on every request** (2026-11-01): whether a request is small is what Scout finds out, so nothing can decide to skip it first; a small request gets a one-task graph (Phase 100).
- **Phase 89's model sweep and what hung off it** (2026-10-30): quality is not a number a sweep can score, and scoring on cost alone ends at Haiku, the trap the levels were. The model rule is a written design (`context/model-map.md`). With it went pricing Scout, the sweep fixtures, Phase 21's effort sweep, calibrating the estimate, per-model prompt supplements, re-measuring a task before it starts, and Phase 27 sharing the sweep's measure.
- **The test-presence check and its dependents (was 16b / 16d)** (2026-08-08): commit-guard's C2 was removed; Sparkle trusts the TDD mandate and `docs/quality-engineering-strategy.md` instead of a script classifying files.
- **Test-weakening as a `commit-guard.sh` check (was 17a)** (2026-08-08): it defended C2, which is gone. Deleted tests, added skips and always-pass assertions stay computable from a diff if ever wanted on their own merits; if built, no override.
- **The context-line preamble collapse (was 4a, item 4)** (2026-08-06): Phase 7 removed the whole duplicated prologue instead.
- **LangGraph (or any agent framework) as Sparkle's runtime** (2026-10-22): a state machine wrapped around Claude Code, which is what Phase 97 removed. It earns a place only as a test subject for Phase 87's AI-specific dimensions.
- **Skill Bill — what was assessed and not taken** (2026-10-22): a local run database, cross-host resume, one entry with subcommands, confirmation tokens, a desktop app, telemetry to a relay, stack-specific review packs. What was taken is named in Phases 77, 68, 87, 93 and 94.
- **Wardley Mapping** (2026-08-09): the research verdicts (ADOPT / BORROW / TRAP / DEFER) already make the build-versus-buy call; a third notation needs a recurring question they cannot answer.
- **Unattended-mode hardening for `/sparkle:auto-build`** (2026-09-03): the command was removed in 5.0.0. Any rebuild needs a blast-radius circuit breaker and a benchmark showing it beats repeated `/sparkle:build`, a checkpoint mode first and a severity fast path after it (Phase 23 holds the fast path for today's build).
- **`base-standards-template.md`'s comment-style prose** (2026-09-09): the file was deleted (Phase 69).

---

## Where the old numbers went

Resequenced 2026-08-11, and lightly again 2026-08-13 (Story Complete's two seam phases pulled
forward to 18–19). Before 2026-08-11, phase numbers recorded discovery order and a separate
Execution-order table held the real sequence; two audits had also collided on the same numbers
(two Phase 19s, two Phase 20s). Numbers are names; § The queue sets the order. **This table always maps
straight to the current numbers — update these rows in place on the next resequence rather than
adding a parallel table**, so a reader never has to chain through more than one lookup to land on
what a reference means today. This table exists so references in `CHANGELOG.md`, git history,
PRs, and `docs/` still resolve.

| Old | New |
|---|---|
| 0.5 (prose contradictions) | 26 — Prose polish |
| 1 (model tiering) | 3 — Register the agents and bound their tools |
| 2 (effort levels) | 11 — Cut context weight (merged from 21) |
| 3 (Opus 5 behaviors) | 23 — Behavioral prompt edits |
| 4a (lossless tokens) | 11 — Cut context weight |
| 4b (lossy tokens) | 11 — Cut context weight (merged from 21) |
| 5 (prove it works) | 15 — Prove it works |
| 6 (large-codebase) | 15 — Prove it works (merged from 17) · 33 — Large-codebase remainder |
| 6b (context engineering) | 11 — Cut context weight |
| 7 (agent descriptions) | 28 — Agent descriptions |
| 7b (copy quality) | 4 — Broken paths and stale references · 26 — Prose polish |
| 8 (Story Complete) | 18 — Seam 2 · 19 — Seams 1 and 4 |
| 9 (taxonomy linter) | 8 — The taxonomy linter as code |
| 10 (INVEST/SPIDR) | Parked — NFR INVEST criteria |
| 11a (characterization) | 2 — Deterministic guardrails |
| 11b (fix loop) | 9 — The Iron Law fix loop |
| 12a (glossary teeth) | 16 — Glossary teeth |
| 12b (glossary invariant) | 19 — Story Complete seams 1 and 4 (merged from 35) |
| 13a (eval harness) | 14 — The benchmark harness |
| 13b (self-report laundering) | 22 — Outcome-based evidence |
| 13c (harvest reality) | 6 — Workflow graph I (item 1) · 22 — Outcome-based evidence |
| 13d (subagent metric) | 27 — Subagent roster audit |
| 14a (benchmark harness) | 14 — The benchmark harness |
| 14b (journey template) | 32 — The journey template |
| 15 (permissions) | 12 — Permission posture |
| 16a (guard tests) | Shipped — see `CHANGELOG.md` |
| 16b / 16d | Dropped — see § Dropped |
| 16c (executable surface) | 13 — Test the shipped executable surface |
| 16e (guard holes) | 2 — Deterministic guardrails |
| 17a (test weakening) | Dropped — see § Dropped |
| 17b (futures ledger) | 5 — The futures ledger |
| 17c (reflect promotion) | 10 — Structural feedback in `/sparkle:reflect` |
| 17d (domain health) | 29 — Domain health at version boundaries |
| 17e (taxonomy slot) | 8 — The taxonomy linter as code |
| 17f (archive naming) | 24 — Workflow graph IV |
| 17g (reversibility) | 31 — Reversibility decay, dropped 2026-11-10 (§ Dropped) |
| 18a / 18b / 18c / 18d | 6 / 7 / 20 / 24 — Workflow graph I–IV |
| 19 (file naming) | 1 — Canonical memory-bank file names *(shipped 2026-08-11; see `CHANGELOG.md`)* |
| 19 (agent security) | 2 — Deterministic guardrails · 3 — Register the agents · 4 · 23 · Blocked |
| 20 (C4 / DDD / Structurizr) | 30 — C4 as the SDLC spine (progressive artifacts + Structurizr spike) |
| 20 (NFR quality) | 87 — The quality programme (merged from 64) |
| 21 (mutation testing) | 87 — The quality programme (merged from 63, which held 25) |
| 22 (vendor neutrality) | 34 — Vendor neutrality |
| 17 (telemetry, 2026-11-03) | 15 — Prove it works |
| 21 (cache measurement, 2026-11-03) | 11 — Cut context weight |
| 25 (mutation check, 2026-11-03) | 87 — The quality programme, Waves 1c and 4 |
| 35 (glossary invariant, 2026-11-03) | 19 — Story Complete seams 1 and 4 |
| 39 (citation staleness, 2026-11-03) | 82 — Grounding guard |
| 48 (Wayfinder, 2026-11-03) | 81 — Decision maps |
| 74 (orchestrator access, 2026-11-03) | Dropped — see § Dropped |
| 84 (show the change, 2026-11-03) | 77 — Evidence and attention at the human gate |
| 63 (quality engineering, 2026-11-03) | 87 — The quality programme, Waves 0, 1a, 1c, 3a and 4 |
| 64 (NFR quality dimensions, 2026-11-03) | 87 — The quality programme, Waves 1b and 2 |
| 90 (CI from the registry, 2026-11-03) | 87 — The quality programme, Wave 3b |
| 92 (the sparkle profile, 2026-11-03) | 87 — The quality programme, Wave 3c |
| 98 (a home for acceptance criteria, 2026-11-03) | 87 — The quality programme, Wave 0 and Wave 2 item 5 |
| 1b (its two leftovers, 2026-11-10) | 77 — Evidence at the human gate (`Where it deviated`) · 22 — Outcome-based evidence (reviewer corrections) |
| 14 (cost items, 2026-11-10) | 105 — The cost of a run (turns removed per dispatch) · 22 (grounding ratio) |
| 40 (C4-tiered verification, 2026-11-10) | 87 — The quality programme |
| 43 (the harness cap, 2026-11-10) | 105 — The cost of a run |
