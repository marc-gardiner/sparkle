# Sparkle Roadmap

Forward-looking work only. Completed work moves to `CHANGELOG.md`; dropped work moves to
§ Dropped at the foot of this file, as one line with the reason.

**§ The queue sets the order, and the open phases below it follow that order.** A phase's number
is its name: it records when the phase was added and never changes, because commands, context
files, tests and `CHANGELOG.md` cite phases by number. A phase merged into another keeps a row in
§ Where the old numbers went, so an old reference still resolves. Cross-references name the phase
as well as the number (`Phase 14 — the benchmark harness`).

**The file has five parts:** the queue and its open phases; § Parked, work kept but not wanted
until a user or a real run asks for it; § Finished phases, one line each; § Dropped; and the
old-number table.

**A finished phase is one line**, naming the versions whose `CHANGELOG.md` entries hold what it
changed.

**Parked phases are kept as they were written**, shortened where parts were done or stale. A
parked phase is restated in today's terms when it is taken up.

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
| 1 | 15 — Prove it works (+ 17) | Every claim in the repo is design confidence until this run finishes, and about 15 items in 12 phases wait on it. The run is on Story Complete, from a fresh ignite on 19.30.0. | — |
| 2 | 105 — The cost of a run (+ 43's harness cap) | $7.39 and 18 minutes for a ten-line flag is the first number a new team sees. The Sonnet baseline, a clean benchmark config, a cost beside each kept step and the harness's spend cap need no real run. | Re-measure on 15 |
| 3 | 69 — Ignite writes a project profile | Ignite is a new team's first impression. One short profile replaces four templates of copied docs. | Best after 15 |
| 4 | 70 — The Iron Law on bug fixes | The headline use of `/sparkle:task` gets a checked root cause. A Scout field marks a bug, so it does not wait on Phase 60. | — |
| 5 | 77 — Evidence at the human gate: the cheap half (+ 1b) | Four small swaps of a self-report for a fact: the runner's own summary line, one line per acceptance criterion, a "what is left for you to judge" line, and `Where it deviated` built from the task file. | — |
| | **Adoption** | | |
| 6 | 106 — Ready for a team outside | The gaps a new adopter hits first: access, prerequisites, a price, a way back out, a stability promise. | — |
| 7 | 107 — Scout's plan as a picture | The plan the human approves, drawn by a script as a page they can click through. | — |
| | **One major version, 20.0.0: 108, 109, 110 and 111 land together** (Marc, 2026-11-10) | | |
| 8 | 108 — Verify sets itself up | `ignite e2e` and `ignite ux` go away: verify asks its questions and drafts `ux-patterns.md` the first time it walks the app. | — |
| 9 | 109 — One command for shaping work | `/sparkle:spec` takes in brainstorm, research and design, at feature and task level, and Scout checks every success criterion has a task. | 15 |
| 10 | 110 — One build command | `/sparkle:task` folds into `/sparkle:build`: the steps Scout keeps decide what runs, so a small fix is not a special case. | 109 |
| 11 | 111 — Each check runs when it measures best | `verify` becomes a time a check can run; the full suite runs once per PR, backend latency at verify, the full eval set nightly. | 108, 110 |
| | **Next** | | |
| 12 | 82 — Grounding guard (+ 39) | Tier 2 proof that the files, lines and names an agent cites exist. One script, no command. | — |
| 13 | 49 — Human-centered docs | "It's working if" and honest limits per command group help a newcomer most. | — |
| 14 | 94 — Sparkle's own docs | Quote the hook paths (a ten-minute fix), then the sweep's leftovers. | — |
| 15 | 38 — Lint inside the TDD loop | Catches lint and type errors while the agent still holds the context. | — |
| 16 | 23 — Behavioural prompt edits | The severity fast path, and two edits to re-check on current models. | — |
| 17 | 99 — A repo map at ignite | Decide the extraction tool early: the answer may delete five C4 agents, which changes Phase 68. | — |
| | **After the first real run** | | |
| 18 | 14 — The benchmark harness | The eval gate the lossy work needs. Phase 15's project can be the bigger test project. | 15 |
| 19 | 27 — Subagent roster audit | Can remove agents. Measures each by the turns it removes. | 14, 15 |
| 20 | 28 — Agent descriptions | Written once, against the roster 27 leaves. | 27 |
| 21 | 22 — Outcome-based evidence | The one owner of outcome labels. Ranking rules on outcomes needs real history. | 15 |
| 22 | 88 — Learned rules become checks | Needs a real `_learned/` corpus. Shrinks prose rules when it lands. | 15 |
| 23 | 43 — Spend circuit breaker: the rest | The interactive cap, the spend-since-commit check, a turn budget per agent. | 105, 15 |
| 24 | 11 — Cut context weight: the lossy half | Each cut needs a measurement that it did not make the output worse. | 14, 15 |
| 25 | 55 — Grounding the feedback loops | Vertical slices, `verify` → `spec`, and verify between phases. | Partly 15 |
| 26 | 33 — Large-codebase remainder | Sparse worktrees and shared dependency folders matter for real teams. | 15 |
| 27 | 87 — The quality programme: what is left | Three waiting items, plus Phase 40's three. | See phase |
| | **Small, lower impact** | | |
| 28 | 68 — Golden evals for the Haiku agents | Run the three built evals live once; no more C4 evals until 99 decides which C4 agents stay. | 99 |
| 29 | 56 — Context selection for review | Two small items; the rules record helps 22. | — |
| 30 | 75 — Bounded fix authority | Saves one redispatch per glossary rename. | — |
| 31 | 76 — Engineered handoffs | Pays only on builds with several phases. | — |
| 32 | 91 — API spec-versus-code drift | Code-first projects only. | — |
| 33 | 46 — Grilling | Fewer round-trips in brainstorm. Measure before keeping it. | 14 |
| 34 | 18 — Story Complete seam 2 | 18b waits on Story Complete's first real Continuity run. | Story Complete |

---

## Phase 15 — Prove it works

The audit can only inspect. Everything in this file is a hypothesis until Sparkle runs.

- [ ] Install into one real project and complete a full task lifecycle. Nothing has ever run it; every confidence in this repo is design confidence.
      **The project is Story Complete** (`marc-gardiner/story-complete`, Marc, 2026-11-09), not Chronium.
      The first ignite there (2026-11-09) was closed unmerged: its 15 findings were fixed in Sparkle
      19.30.0, and the run starts again from a fresh ignite.
- [ ] Capture telemetry from that run (`templates/claude_telemetry.py` already appends per-session token/turn/latency records) and use it as the baseline for Phase 11's cache measurement and Phase 27's roster audit.
- [ ] Re-run this audit after the first real run. Prompts are per-model artifacts; each new model release is the trigger to run it again.
- [ ] **Use the Story Complete gate (Phase 18a) on this run.** Moved from Phase 18, 2026-11-03.
      Run `/sparkle:ignite` on Story Complete with `universe_path: universes/story-complete`, its
      self-model universe, and build with it. Story Complete's newest release tag, `v0.2.0`,
      predates its BUG-A03 fix, so a machine installed per its `docs/SETUP.md` reports PASS over an
      empty universe. `spec-gate.sh` refuses that itself. On this run `nsm-validate` should come
      from the Story Complete checkout being worked on, which carries the fix, not from the tag.

### Merged from Phase 17 — Telemetry: find out which agents and context files ever fire

*Merged 2026-11-03: the same setup session as the run above. Its description item moved to Phase 28.*

Pairs with Phase 15 — same setup session, and the run it instruments is the one Phase 15
performs. Split out of the large-codebase audit (Phase 33) because it is the half that gates
Phase 27's roster audit, and 33's remaining items do not.

- [ ] **Enable `OTEL_LOG_TOOL_DETAILS=1` — it answers two open questions at once, neither covered by Sparkle's own telemetry today.** The OpenTelemetry logs exporter records `skill_activated` events with names verbatim plus what triggered each one, and structured tool-call events (including `Read` file paths). (1) **Which agents never fire** — the empirical answer to which agents earn their slot, pairing with this phase's telemetry baseline. (2) **How often a given context/doc file is actually loaded in a real session** — e.g. `docs/guiding-principles.md`, cited from only 3 files (`CLAUDE.md`, `ROADMAP.md`, `docs/quality-engineering-strategy.md`) and none of them a command or agent dispatch prompt, so it's read by judgment call, not by anything a static grep can confirm actually fires. `claude_telemetry.py` aggregates tokens/turns by model with no per-file breakdown — this is the lever that gets one without reimplementing what OTEL already does.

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
- [ ] **The lenses reach the standards agent without the model re-typing them.**
      `quality-lenses.sh --inject` printed the lens and rule text (10.7k tokens) and the main
      session copied it into the agent's prompt as output: one turn of 17k output tokens, about
      $0.80 with the context it adds to later turns. The copy is what lets commit-guard C7 prove
      every lens was sent, so a fix must keep that proof (a design question first, not a quick fix).
- [ ] **Verify and close do not carry the task step's context.** Task, verify and close ran in one
      session, so verify and close re-read everything the task step had loaded (about $0.70 here),
      and about 15 turns went to reading Sparkle's own step guides partway through. Measure the
      cost of starting each command fresh against the cost of re-loading what it needs.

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

## Phase 69 — `/sparkle:ignite` produces disposable documentation: the root Sparkle files are a project profile, not a doc set

Added 2026-09-09 — from Marc's review of a `/sparkle:ignite` run against Sparkle itself
(`chore/sparkle-init`, generated to be read once and thrown away). The run was disposable; the
finding is not.

**Already done** (see `CHANGELOG.md`): the `agent-rules/base-standards.md` scaffold was removed
when this entry was added, and 19.30.0 did the `CLAUDE.md` half — ignite's block is 14 lines
between markers, a re-run replaces only that block, and it adds no duplicate headings. Phase 15's
fresh ignite on Story Complete is the evidence this phase's own sequencing note asks for.

**`/sparkle:ignite` against a codebase that already has documentation re-writes that
documentation into `.sparkle/`.** In the 2026-09-09 Sparkle run: `architecture.md` was a
re-synthesis of `docs/technical-guide.md`; the block appended to `CLAUDE.md` restated three
context files (fixed in 19.30.0, above); `standards.md`'s Guiding
Principles table is a lossy fork of `docs/guiding-principles.md` and says so in its own
sourcing line; `technology.md` re-lists the CI workflows, the install flow, and the directory
inventory that `README.md`, `.github/workflows/`, and `CLAUDE.md` already own. Every one is a
second copy a human now has to keep in sync — **a Lens 1 violation ("a behavioral fact has
exactly one canonical source others reference") produced on every brownfield run**, and worst
on the mature-codebase audience the C4 tooling and metadata-branch lane are built for.

Two more of Sparkle's own standards break in the same output: **Lens 4** ("empty sections are
omitted, never filled with 'N/A'") — `product.md` ships ~15 `[To be determined]` rows and a
full `**Assessed**: no` NFR block it admits is template default; **Lens 5** (the no-op test) —
`agent-rules/base-standards.md`, now removed (above).

### The reframe: readers, not documents

The four root prose files exist to serve named readers:

| Reader | Reads | For |
|---|---|---|
| `/sparkle:build` Step 7 | `standards.md` § Test Execution, `technology.md` § Development Commands | the test / lint / build commands, before falling back to manifest discovery |
| TDD / Standards / Adversarial / Documentation agents | `standards.md` guiding principles + code-org + testing, injected as **one block** (`context/batched-context-loading.md`) | conformance while working |
| spec-writer / design agents | `product.md`, `architecture.md` as ambient context | planning |

Reduce the layer to **(a)** `sparkle-config.md` (machine config, unchanged) and **(b)** a
short **project profile** — the ~6 questions those readers actually ask, each answered by a
**value** or a **pointer** to the project's own canonical doc. A question with neither a
project-doc source nor a named reader does not get a section.

This is not "impose Sparkle's four-document taxonomy on every project" — a data pipeline or an
IaC monorepo does not decompose into product / standards / architecture / technology. The
taxonomy becomes the **reader question-set**, derived from dispatch code and auditable against
it.

### Documentation discovery — new step in `context/ignite/brownfield-exploration.md`

- [ ] Before any Sparkle file is written, scan for existing docs: `README*`, `docs/`,
      `CONTRIBUTING*`, `ARCHITECTURE*`, `docs/adr/` / `ADR*`, `AGENTS.md`, a non-trivial
      existing `CLAUDE.md`, `.editorconfig`, CI config. `templates/sparkle-probe.sh` already
      reports ecosystem manifests — emit the doc inventory in the same pass.
- [ ] Produce a **source map**: which project file is canonical for which reader-question.

### The project profile — replaces the four prose files

- [ ] Fix the reader question-set from dispatch code. Starting list: test command(s) +
      runner/filter mechanics; lint / type-check / build command(s) or "none"; new-file
      placement by directory/role, or a pointer; canonical architecture doc pointer or "none";
      canonical coding-standards doc pointer or "none"; the guiding principles the project
      holds, or a pointer.
- [ ] Each answer is a value, or
      `> Canonical: <path> — derived digest, regenerated by /sparkle:ignite refresh, never hand-edited`.
      Where a canonical doc exists, the profile carries an **agent-sized distilled digest** of
      it — not a copy (a 40-page architecture doc cannot be injected), not a bare pointer
      (subagents get these files as one block and cannot read five scattered docs mid-task) —
      marked derived, sources listed.
- [ ] Retire `product.md` / `standards.md` / `architecture.md` / `technology.md` as authored
      prose. What survives: the profile, plus content that lives nowhere else and the user has
      confirmed (personas; the stage / "adoption is the blocker" framing) as clearly-marked
      non-derived sections.
- [ ] With them, cut the copies of their section layouts from
      `context/build-steps/documentation-templates.md` (about 135 of its 369 lines repeat
      `templates/architecture-template.md` and `technology-template.md`). Found in the
      2026-11-03 surface prune and left for this phase, since the files it describes go here.
- [ ] `context/sparkle-manifest.md` — rewrite the canonical structure around the profile;
      `commands/doctor.md` C8 / `--normalize` and the drift-classification rule follow.
      `templates/` — replace the four templates; `scripts/placeholder-scan.sh` retargets (§ Proof).

### The initialization report + confirmation gate

- [ ] Init ends with a report: what was found and where (the source map); what was looked for
      and **not** found, per reader-question; and for each gap a three-way prompt — *point me
      at it* / *give it now* / *confirm it does not exist and I omit the section*. A brownfield
      scan not finding something is not evidence it does not exist — it may be in a wiki, a
      deck, or unwritten.
- [ ] The report also lists every "found X, will point at it rather than copy it" for
      confirmation.

### Gaps become tracked items, not silent fill

- [ ] A gap the user neither fills nor dismisses is written to `.sparkle/roadmap/` at
      `status: proposed` — reuses the promotion mechanism from **Phase 10 — structural feedback
      in `/sparkle:reflect`** (`/sparkle:close`'s Promote Structural Observations step). Closed by filling it or by an
      explicit dismissal recorded on the item. Init never finalizes a profile with a silent
      hole.
- [ ] No `[To be determined]` / `**Assessed**: no` written anywhere — omit the section.

### Proof

- [ ] Re-run against 3 differently-shaped real brownfield repos — e.g. a TS web app, an
      IaC/Terraform repo, a data/ML pipeline — not just Sparkle. Per run, measure: lines of
      generated prose, share of output derivable from an existing project doc, count of silent
      fabrications. Target: near-zero prose, zero fabrication.
- [ ] Extend `scripts/placeholder-scan.sh` into a **provenance scan** — for each Sparkle file,
      the fraction that is (a) still template, (b) derivable from a discovered project doc with
      no pointer, (c) net-new fact with a named reader. (b)-heavy with no pointer is a finding.

### Sequencing

- Same lesson as **Phase 52** and **Phase 67**: this rewrites `context/sparkle-manifest.md`
  — read by `commands/doctor.md` and `context/ignite/ignite-flow.md` — and retires four templates
  other phases edit. Land it before any phase that adds a Sparkle-file section.
- Best run after **Phase 15 — prove it works**: a real end-to-end run shows which profile
  fields the readers actually consume.

---

## Phase 70 — The Iron Law on `/sparkle:task`'s bug-fix path, loaded only when it is a bug

Added 2026-09-10, found while shipping Phase 47 (7.5.0); restated 2026-11-03. `/sparkle:task`'s
description leads with *"Fix a bug"*, but on its no-spec path the first `build-tdd-agent` dispatch
runs plain RED→GREEN. The agent reads `context/iron-law.md` only on fix-loop re-entry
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
      record to a `.sparkle/.test-logs/` file. `/sparkle:task` runs
      `scripts/investigation-guard.sh` over it before the commit step. The command runs it,
      never the agent being checked, per `iron-law.md` § The check. Without the gate, the
      requirement is unchecked prose.
- [ ] **Decide what an escalation does on the no-spec path.** When the investigation escalates
      (the bug will not reproduce, or its cause lies outside the task's files), `/sparkle:task`
      should stop before committing and say why, then offer `--full` (the complete
      `/sparkle:build` pipeline) or re-scoping through Scout. It should not commit an unexplained
      patch.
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
      `scripts/quality-profile-svg.sh` is the precedent: it draws from a script's rows into
      `.sparkle/.local/profile/`.
- [ ] **Self-contained:** no external loads (scripts, fonts, styles), so it works offline and
      opened as a local file.
- [ ] **Where it lives:** `.sparkle/.local/`, gitignored and regenerated on demand, never a
      source of truth.
- [ ] Show its path at the approval gate and in `/sparkle:go status`, beside the text table,
      which stays.

**Not this phase:** a static Mermaid block in the `chore/sparkle-admin` PR body, which could come
later. A later version of the page may add what dropped Phase 80 wanted: which features sit in
which version, and how far along each is. It adds no command either way.

**Done when** a human can approve a Scout graph from the page alone, and a test shows the page
carries every task, arrow and dropped-step reason the graph holds.

---

## The 20.0.0 batch: Phases 108, 109, 110 and 111 as one major version

Marc, 2026-11-10: "plan to do a larger batch of work and just do one major version step." All
three change which commands exist, so they ship together, and a user meets the new command set
once. Phase 111, added the same day, changes when the quality checks run inside those commands,
so it lands with them:

| Before | After |
|---|---|
| `/sparkle:ignite e2e`, `/sparkle:ignite ux` | Verify sets itself up on its first browser walk (108) |
| `/sparkle:brainstorm`, `/sparkle:research`, `/sparkle:design`, `/sparkle:spec` | `/sparkle:spec`, at feature and task level (109) |
| `/sparkle:task` | `/sparkle:build`, which also takes a new request (110) |
| Every check at a fixed time | Each check at the time that fits it: per phase, at verify, nightly or weekly (111) |

- [ ] **Order inside the batch:** 109 first (spec is what build hands bigger work to), then
      110, then 108, then 111 (it changes build's steps and verify, so it follows both). Each lands on one batch branch, not on `main`; parallel work goes to `main`
      as one combined PR with one version (no stacked PRs).
- [ ] **Before it starts:** Phase 70 is re-pointed at build's path, or done inside 110.
- [ ] **One full docs pass** against what is on disk at the end: README, CLAUDE.md, the user,
      field and technical guides, the command tables (`scripts/command-table-check.sh`).
- [ ] **Proof:** `bash tests/run.sh` in the cloud, `bash scripts/hello-world-check.sh`, and one
      real task through go → spec → build → verify → close on Phase 15's project.

---

## Phase 108 — Verify sets itself up: `ignite e2e` and `ignite ux` move into its first walk

Added 2026-11-10 (Marc agreed: "there may be a better home for these capabilities"). Two setup
steps hide behind subcommand words a user has to already know, and both only matter once
`/sparkle:verify` walks a web app in a browser:

- `/sparkle:ignite e2e` (`context/ignite/e2e-init.md`) asks, one question at a time, what the
  walk needs (the app's address, environments, test users, how to log in) and writes
  `.sparkle/e2e-config.md` and the `## E2E` section of `sparkle-config.md`. Today the walk
  stops with "Run /sparkle:ignite e2e" when the file is missing (`context/verify/e2e.md`).
- `/sparkle:ignite ux` (`context/ignite/ux-ingest.md`) sends `ux-walker-agent` through the app
  and drafts `.sparkle/ux-patterns.md`, the notes on how its screens look and behave, which the
  E2E synthesizer's UX-conformance pass reads.

**The change.** Setup happens when it is needed, inside the command that needs it.

- [ ] **Verify asks its own questions.** When a web task reaches the browser walk and
      `.sparkle/e2e-config.md` is missing, verify runs the e2e interview itself, writes the
      file, and walks. When nobody can be asked (a cloud or `claude -p` run), it writes nothing,
      says which answers are missing, and stops, as ignite's spec-gate offer does since 19.30.0.
- [ ] **Verify drafts `ux-patterns.md`.** With no `ux-patterns.md`, the first walk drafts one
      from what it saw, for the human to correct, and skips the UX-conformance pass that run
      (there is nothing yet to conform to). Decide in the phase whether the walker drafts it or
      `ux-walker-agent` still does, dispatched by verify.
- [ ] **Remove the subcommands.** `/sparkle:ignite` keeps only its default flow. Move
      `e2e-init.md` and `ux-ingest.md` under `context/verify/`, and update every reference
      (CLAUDE.md, README, the guides, `commands/ignite.md`, the e2e gate). No redirect: Sparkle
      has no users yet.
- [ ] **A test** that the walk with no config asks (or stops naming what is missing), and that
      `ignite` no longer accepts `e2e` or `ux`.
- [ ] Ships in **one major version (20.0.0) with Phases 108, 109, 110 and 111** (Marc, 2026-11-10):
      one batch, one bump, one full docs pass, one combined PR. See § The 20.0.0 batch below.

**Done when** a new web project reaches its first browser walk with nothing set up beforehand,
and verify gets it walking.

---

## Phase 109 — One command for shaping work: `/sparkle:spec` takes in brainstorm, research and design

Added 2026-11-10 (Marc): "amalgamate design, spec, brainstorm, and research all under one roof.
Those are all ideation and prototyping activities." Today four commands overlap, and a user has
to know which one fits before starting:

| Today | What it does | Size |
|---|---|---|
| `/sparkle:brainstorm` | Talks a rough idea into a design and a Scout task graph | 135 lines |
| `/sparkle:research` | Settles an open question with graded outside evidence (framing, up to six evidence lanes, synthesis, adversarial review) | 500 lines |
| `/sparkle:design` | Lays out options for a flagged decision with up to four agents (user journey, architecture, UI/UX, algorithm) and records the pick | 420 lines |
| `/sparkle:spec` | Writes one task's acceptance criteria, tests and phases, and gets them approved | 577 lines |

They hand off to each other already: brainstorm runs roadmap, spec and design; spec's design
fork sends a task to design; research's option A writes a handoff spec reads. Each is one stage
of the same job: deciding what to build before building it.

**The change.** One command takes an idea, a question, or a task slug, and does the shaping it
needs: talk it through, research it when evidence is missing, lay out options when a decision is
open, and end with an approved spec (or a Scout graph of tasks, each to be specified). The agents
stay; only the front doors merge. It also settles what a design task does next (Marc was unsure
what `/sparkle:design` is for): there is no separate design command to send it to.

**Settled with Marc, 2026-11-10:**

- **The command is `/sparkle:spec`.** The word people already know, and it works at both levels.
  `/sparkle:brainstorm`, `/sparkle:research` and `/sparkle:design` go into it; no aliases.
- **It runs at two levels, with Scout between them.** First the **feature spec**: the idea talked
  through to its purpose, success criteria and design, approved as a whole (today's brainstorm,
  `context/brainstorming.md`). Then Scout splits it into tasks. Then the **task spec** for each
  task that keeps `spec`: research when evidence is missing, options when a decision is open,
  then the acceptance criteria, tests and phases (today's spec, with the spec writer). Scout's
  design tasks are handled here. Scout stays a shared step, not folded in, so a small fix never
  has to pass through the spec command (Phase 110).

```
idea ──► /sparkle:spec: feature spec ──► Scout: split into tasks, ──► /sparkle:spec <slug>: task spec
         purpose, success criteria,      each naming the criteria       acceptance criteria, tests, phases
         design (approved whole)         it covers (checked)            (research, options when needed)
```

- **Scout's `design` step merges into `spec`.** One name for the command and the step: a task
  keeps `spec` or drops it. Scout's closed set loses `design`.
- **Every feature success criterion belongs to a task** (new). The feature spec numbers its
  success criteria; each task in Scout's graph lists the ones it covers; `scripts/scout-graph-check.sh`
  fails when a criterion is covered by no task, or a task names one that does not exist. Today
  nothing checks that the tasks add up to the design, so a criterion can fall between two tasks
  and surface only at verify, or never. This moves that check to before any code is written.
- **Research stays whole and runs only when a question needs outside evidence** (build vs.
  buy, choosing a library, an unfamiliar area). Most tasks never run it.
- **The words** (Marc, 2026-11-10). Keep "feature spec" and "task spec": plain words, and
  already the names of Sparkle's files and Scout's units ("epic" and "story" were weighed and
  not taken, since a story implies a slice a user can see, and Scout cuts by session size).
  Name the three kinds of criteria the way the industry does: **success criteria** for a
  feature, **acceptance criteria** for a task (already Sparkle's word), and **Definition of
  Done** for the one quality bar every task must clear (`quality.md` and the kept quality steps;
  Phase 106). In the Scrum Guide the Definition of Done is "a formal description of the state of
  the Increment when it meets the quality measures required for the product", shared by every
  item ([Scrum.org](https://www.scrum.org/resources/what-definition-done)); acceptance criteria
  belong to one item.

**Work:**

- [ ] `commands/spec.md` routes by what it is given (an idea, a question, a task slug) and what is
      missing, loading the existing context for each stage (`context/brainstorming.md`, research's
      steps, design's agents, the spec writer). `brainstorm.md`, `research.md` and `design.md` go.
- [ ] **The coverage check.** Where the feature spec keeps its numbered success criteria (the
      feature's roadmap file is the likely home), a `covers:` field per task in Scout's graph, a new
      `scout-graph-check.sh` rule, its tests, and rows in a mutant table.
- [ ] Remove `design` from Scout's step set (`context/scout.md`, `context/canonical-taxonomy.md`,
      `scripts/lib/approved-graph.sh` readers, commit-guard C6) and every graph example.
- [ ] The user-journey agent's output keeps its place: verify's walk reads
      `.sparkle/design/<slug>-*-user-journey.md` (`context/verify/e2e.md`).
- [ ] Update Scout (`context/scout.md`), `/sparkle:go`'s next-step logic, the phase gates, the
      command tables (`scripts/command-table-check.sh`), and every reference.
- [ ] Ships in **one major version (20.0.0) with Phases 108, 109, 110 and 111** (Marc, 2026-11-10):
      one batch, one bump, one full docs pass, one combined PR. See § The 20.0.0 batch below.
- [ ] Run the new `/sparkle:spec` on Phase 15's project before the batch ships.

**Done when** a user with an idea, a question or a task slug has one command to run, and it ends
with an approved spec or graph either way.

---

## Phase 110 — One build command: `/sparkle:task` folds into `/sparkle:build`

Added 2026-11-10 (Marc): "Task is this weird special case. But Scout says there are no
complexity tiers anymore. So therefore, there is no special case. Every case is unique and
handled as such as per Scout." Since Phase 89 (10.0.0) every request goes through Scout, and
since Phase 100 (15.0.0) the steps a task keeps say what runs. Yet two commands still build
code: `/sparkle:task` for a task that drops `spec`, `/sparkle:build` for one that keeps it. They
run the same agents (TDD, verifier, standards, adversarial) and the same commit check
(`scripts/commit-guard.sh` C6).

**What `/sparkle:task` does today that `/sparkle:build` does not** (`commands/task.md`,
`context/task-quality-steps.md`), each of which needs a home:

| Today, in task | Where it goes |
|---|---|
| Scouts a new request (§ Step 2: Scout a New Request), and runs a one-task, silent-approval graph straight through | Open question below |
| Builds without a spec: one phase, no human phase approval, no worktree | Build reads the task's steps: with `spec` dropped there is one phase and no phase gate. Whether it still gets a worktree is decided in the phase |
| Writes a `## Quality Steps` block, not a Trust Ledger (`quality-evidence.sh --no-spec`) | One record shape for both; the fields are already the same |
| Lazy, cached discovery | Build uses it when `spec` is dropped |
| `--ci-repair` (`context/ci-repair.md`), continuing on an existing branch, slug collisions | Move to build as they are |

**The command set after Phases 109 and 110:**

```
/sparkle:go ──► /sparkle:spec ──► /sparkle:build ──► /sparkle:verify ──► /sparkle:close
 start here     idea, question,    write the tests,    run it as a user     close-out, PR
                task (calls Scout) then the code       would
```

**Settled with Marc, 2026-11-10:**

- **Build takes a new request.** `/sparkle:build "<request>"` runs Scout first; a one-task,
  silent-approval plan is built straight away, and anything bigger is sent to `/sparkle:spec`. A fix is
  one command.
- **Every build gets a worktree**, including a task that drops `spec`. The light path on
  `task/<slug>` in the main checkout goes, and with it the `task/` branch prefix (Scout's
  tasks branch as `feature/<slug>`; decide in the phase if a second prefix is still useful).

**Work:**

- [ ] `commands/build.md` routes by the task's steps; `commands/task.md` and
      `context/task-quality-steps.md` go, their content moved into build and `context/build-steps/`.
      No alias.
- [ ] `scripts/phase-approval-check.sh` accepts a task that drops `spec` (no phases to approve);
      commit-guard C6 and `quality-evidence.sh` read one record shape.
- [ ] Phase 70 (the Iron Law on the bug-fix path) is written against `/sparkle:task`; do it
      against build's path here, or re-point it before it starts.
- [ ] Update Scout, `/sparkle:go`'s next-step logic, branch routing for the `task/` prefix, the
      command tables, the guides, and every reference.
- [ ] Ships in **one major version (20.0.0) with Phases 108, 109, 110 and 111** (Marc, 2026-11-10):
      one batch, one bump, one full docs pass, one combined PR. See § The 20.0.0 batch below.

**Done when** one command builds every task Scout plans, and the steps a task keeps are the only
thing that decides what runs.

---

## Phase 111 — Each check runs when it measures best: `verify` as a time a check can run

Added 2026-11-10 (Marc): "some kinds of checks are redundant and wasteful to be running on every
single PR, but I do see that nightly is a thing. I could also see weekly being a thing." Most
checks run inside `/sparkle:build`, which gives fast feedback, but some measure better on the
running app at `/sparkle:verify`, and some cost too much to run in every phase.

**What is there today.** Each registry entry has a `cadence` (`context/quality-registry.yaml`),
one of `per-phase`, `per-push`, `per-pr`, `nightly`, `weekly` or `release`, and a project may
override it in `quality.md`. The generated CI runs the `nightly` and `weekly` ones on a schedule
(`scripts/quality-ci.sh`) and files an issue when one fails. Two checks already wait for verify,
each coded by hand: UI latency (build writes a `pending` evidence line; verify's browser walk
fills it from Core Web Vitals, `scripts/web-vitals.sh`) and accessibility (the E2E walker).

**What is missing.**

- No cadence value means "at verify", so no other check can be moved there.
- Build does not ask a check's effective cadence before running it: backend latency, for
  example, runs whenever the phase touches an API (`scripts/latency-apdex.sh`), whatever
  cadence the project set.
- Some per-phase checks repeat work or cost money every phase.

**The change.** Nothing is weakened: every check still runs before the work merges, or on a
fixed schedule with an issue filed when it fails.

- [ ] **`verify` joins the cadence values** (`context/canonical-taxonomy.md`,
      `scripts/quality-registry-check.sh`, `scripts/quality-topology-check.sh`). A check at
      `verify` gets a `pending` line at build, filled at verify's capture; the UI-latency path
      becomes the general one. A `pending` line still open at close reads `not covered`.
- [ ] **Build respects each check's effective cadence.** A per-phase step skips a check the
      project moved to `nightly`, `weekly` or `verify`, and its evidence line says where it
      runs instead.
- [ ] **The full suite runs once per PR,** not at every phase's Step 7
      (`context/build-steps/step7-integration-verification.md` § Step 7.1). The affected tests
      still run in every phase. Decide where the one run lives: build's last phase, or verify.
- [ ] **Backend latency moves to verify**, run against the app verify already starts (closer to
      the real thing). Build keeps only a quick check for an obviously slow change, or none.
- [ ] **Model evals split in two** (`scripts/eval-run.sh`): a small set of cases, marked by a
      tag, every phase; the full set nightly, since every run costs money for the model calls.
- [ ] **Stays as it is:** mutation testing on the changed lines, every phase (it proves the new
      tests catch bugs, and it is already limited to the diff; the deeper sweep is weekly), and
      flake detection and the dependency audit, nightly.
- [ ] Tests for each move and mutant rows for each changed check; update
      `docs/quality-in-plain-words.md` and the coverage doc's "when it runs" lines.
- [ ] Ships in **one major version (20.0.0) with Phases 108, 109, 110 and 111** (Marc, 2026-11-10):
      one batch, one bump, one full docs pass, one combined PR. See § The 20.0.0 batch above.

**Done when** each check's cadence says where it runs and is the only thing that decides it,
and a multi-phase build runs the full suite once.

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

**The gap, verified on disk.** `agents/build-documentation-agent.md` writes memory-doc updates
scoped to the task's own diff, at commit time — push-based grounding on the way in, with no
pass that later checks whether those claims are still true. `/sparkle:c4` is the closest thing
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
      be checked in the build session after the documentation agent returns (Step 10) and on
      `/sparkle:task`'s no-spec path, reading only the docs the change touched. Decide whether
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
- Version stamps are unchecked: the new `docs/sparkle-and-story-complete-guide.md` says it covers
  9.3.0, which equals `plugin.json` today and is compared by nothing.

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

- [ ] **Shrink the Story Complete half of `docs/sparkle-and-story-complete-guide.md`** (its
      sections 2–15, about 840 lines) to a summary and links to Story Complete's own docs. This
      repo cannot check it, and it pins engine and schema versions that will drift.
- [ ] **What the sweep left open:** the field guide's five-lane framing (learn, land) against
      today's four stages (the README's is Phase 106's); whether `tools/context-status-line` needs WSL or works under Git Bash;
      the Story Complete guide's build diagram numbering its boxes 1–8 instead of the real steps;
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
      `build-verifier-agent`, the research lanes, `c4-code-agent`, the E2E walkers.
      `build-documentation-agent` costs $0.01 a phase on Haiku (both fold 3 runs, 16.4.0), so no
      fold can save money; whether a build phase should write docs the no-spec path never writes
      is a product question, not a cost one.
- [ ] **Evaluate `/sparkle:close` as a decomposition candidate once the metric exists.**
      `commands/close.md` (check its current length before acting) is a mechanical, well-defined
      pipeline that dispatches no subagent at all. Its § Rule extraction extracts learnings from
      the capture (and a reflection, when there is one), merges overlapping rule files, expires
      stale bullets, promotes validated rules, prunes long files and reindexes, entirely inline in
      the main conversation. That is the same shape of work already isolated elsewhere
      (`c4-glossary-aggregator-agent` for file-merging, `build-documentation-agent` for doc
      updates). A real candidate by the metric above (batch text-processing, easy to summarize on
      return), but **do not build it without the measurement** — same discipline as the line
      below. Noted as a candidate only; not decomposed.
- [ ] **Measure `spec-writer-agent` and the four `design-*` agents** (moved from Phase 96;
      `CHANGELOG.md` 16.5.0). Both need a fixture whose Scout graph has a task that keeps `spec`
      or `design`, or the first real project (Phase 15): the Hello World task drops both.
- [ ] **Decide whether to fold `reflection-agent` into `/sparkle:reflect`.** Measured in Phase 96
      on the three `hello-world-9.3.1` baseline runs: $0.15-$0.18 a dispatch (7-9% of the run),
      `delegation_margin_usd` -$0.05 to -$0.09, and the same work priced inline at Opus rates
      $0.10-$0.16. It buys no cost either way, so the case to keep it is the clean context it
      gives a look-back, not money.
- [ ] **Do not decompose further** without a measurement. Adding specialists is the move the evidence is against; adding tiers is the move it supports.
- [ ] **Benchmark any new tier before shipping it, never after.** The precedent is `/sparkle:auto-build`, removed in Phase 52 without ever being measured: its tier extension was labelled *"projected, not yet benchmarked"* and added a **fourth** layer of agents (command → auto-build orchestrator → build orchestrator → workers, all since removed) on an argument by analogy from the single-phase result. The single-phase −52% to −61% was measured; the extension never was, and it shipped anyway. A tier justified by analogy, running where no human looks until the end, is the most expensive place to be wrong — so this audit gates *additions*, not just the existing roster.

---

## Phase 28 — Agent descriptions

A full prompt audit of the ~32,000-line instruction surface, run 2026-08-05 against the four anti-pattern groups. **The surface is in better shape than expected, and the one systemic finding points the opposite way from intuition: the prose needs to get longer, not shorter.**

Cruft is not length. Every item below is a specific dated or under-specified instruction, not a word count.

Every agent description follows one boilerplate shape and runs 17–26 words, roughly a single sentence:

> `Checks a finished /sparkle:build phase against the project's rules, the security checklist, and the architecture — the conformance half of the old code reviewer. Dispatched by /sparkle:build and /sparkle:task — not for general use.`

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
      most common path through the command (`CHANGELOG.md` [7.5.3]). `build-documentation-agent`
      at 36 numbered steps for what is largely writing files is still the suspicious one on the
      other axis: scripting a judgment task over-constrains it, and over-prescriptive scaffolding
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
useful gets *louder* in the prompt rather than *replaced by code*. `agents/reflection-agent.md`
(§ Memory Corrections, and its guard-FAIL root-cause section) traces a guard failure to its cause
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
      `superseded_by: check:<path>` and let `/sparkle:rules-index` drop the file from the index. A
      Tier 0 guard, in the same class as `scripts/reference-guard.sh`, fails when a `check:` target
      does not exist or the proof above was not recorded. Until the guard passes, the rule keeps
      loading, so there is never a window with neither. Git history keeps the retired rule.
- [ ] **Say what is deliberately out of scope.** No auto-generated checks without a human; no
      retiring a `judgment` rule because a check is *nearby*; no gating a proposal on
      `evidence_count` alone (Phase 22: it is self-reported, so it ranks recurrence, not
      importance — the proposal is human-confirmed for that reason).

**Needs a spike before the proposal flow is built.** Phase 72's spike is blocked because no
project has run Sparkle long enough to build up a real history, and the same holds here: there is no `_learned/`
corpus to classify. If that is still true when this phase is taken up, build only the `kind`
field and the reflection-agent route (cheap, and they produce the corpus), and leave the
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

**Relationship to open phases.** Shares `_learned/` and `/sparkle:close` § Rule extraction with
Phase 72 (consolidation); sequence the two together or the same section of `commands/close.md` is
edited twice. A landed check is a natural `checker` entry for Phase 87's registry. Phase 82's
grounding guard is the model for a guard that checks a claim about a target rather than the
claim's wording.

**Open decisions.** D1: where does a pending proposal live between runs — the rolling
`chore/sparkle-admin` PR, or a roadmap entry via the existing Promote Structural Observations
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
      `agents/reflection-agent.md` rates "Workflow Efficiency" from its own impression of the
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
- [ ] **Grow the E2E spec incrementally.** `e2e-spec-writer-agent` (`context/verify/e2e.md`) runs
      once, PASS-only, at the end of a verify run. With per-slice verify, each slice's walker
      telemetry can extend the spec as it lands.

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
`/sparkle:ignite ux` today scaffolds the template and can draft it from one live walk
(`context/ignite/ux-ingest.md`); `/sparkle:close` already warns when a UI-touching task leaves
`ux-patterns.md` old (`context/close/ux-patterns-freshness.md`).

- [ ] **Multi-source `/sparkle:ignite ux`.** Fill `ux-patterns.md` from a design doc, Figma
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
      `/sparkle:verify` that compares the walker's screenshots step by step, filters noise with a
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
- [ ] **Add a `SessionStart` hook.** Sparkle has `PermissionRequest` and `SessionEnd` hooks but nothing at session start. Anything a `SessionStart` hook prints enters context before the first prompt — the natural place for `/sparkle:go`'s orientation line, which currently costs a command invocation.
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
against 19.30.0, with evidence per row; families 1-7 follow [ISO/IEC 25010:2023](https://www.iso.org/standard/78176.html)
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
c4-annotator, c4-backlink, c4-verifier, the two aggregators, build-documentation-agent and
e2e-spec-writer aren't on the `/sparkle:task → /sparkle:verify → /sparkle:close` path it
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
      `benchmark/agent-evals/README.md` lays out: the two aggregators next (`c4-entity-aggregator`,
      `c4-glossary-aggregator`), then `build-documentation-agent`, then `e2e-spec-writer`.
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
      the carried rules into the phase's Trust Ledger (and the no-spec path's Quality Steps).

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

- [ ] **Author `context/grilling.md`**: the round/frontier primitive as its own reusable context
      file. A question belongs to the current round only if every fact it depends on is already
      known; recompute the frontier after each round's answers land; the session is done when the
      frontier is empty. Modeled directly on the source skill's round format and recommended-
      answer convention.
- [ ] **Rewire `commands/brainstorm.md`'s clarifying-question step** to load `context/grilling.md`
      and batch by round instead of one question at a time. Preserve the existing "multiple-choice
      preferred, grounded in the knowledge just loaded" framing — that constraint is unrelated to
      the frontier pattern and stays as-is.
- [ ] **Route fact-finding, not decisions, to a subagent**, per the source skill's own division of
      labor: *"finding facts is your job, never the user's."* If a frontier question needs
      something only discoverable by reading the repo, `brainstorm.md` should dispatch rather than
      ask the user something Sparkle could look up itself.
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
both to it. And on `/sparkle:task`'s no-spec path the spec check is an instruction the model is told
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
      Sparkle should consume it that way first. **Must cover `/sparkle:task`'s no-spec path**, not
      only `/sparkle:build`: there the spec check is an instruction, and Continuity is what closes
      that hole (decision above).
- [ ] **Raise with Story Complete: a crash reads as a spec failure.** Found by hand while
      building 18a: a node whose `"id"` is a number crashes Pass 1
      (`nsm/_pass1.py` `_p1_check_id_prefix`, `AttributeError`), and an uncaught Python exception
      exits 1 — `nsm-validate`'s code for "the spec has a problem". `spec-gate.sh` reads a
      traceback as `ERROR`, whatever the code, so Sparkle is safe; the validator should report
      the bad id as a Pass 1 issue instead of crashing.

---

## Parked — kept, not wanted until a user or a real run asks

Parked 2026-11-10 (the roadmap review Marc approved that day). Parking is not dropping: each phase
keeps its reasoning and its items, and says on its first line why it waits. Most add surface — a
command, an agent, a gate or a config key — which Sparkle does not take on while it has no users.
They fall into four groups: new commands (53, 71, 78, 79, 80, 81); new gates, agents or fields
(30, 42, 50, 60, 83); integrations (19, 37, NFR INVEST); and work that needs a project's history
first (29, 66, 72). A parked phase is restated in today's terms, and given a queue row, when it is
taken up.

---

## Phase 53 — Agentic Archaeology: why the code is shaped this way: parked

**Parked because** it adds a command and an agent while Sparkle has no users. PR1, the history lane as a sixth `/sparkle:research` lane, is the only cheap test of the bet; start there when it is taken up.

Added 2026-08-26 (Marc) as the next new capability, from an external framing of the problem:
teams build faster than ever, then inherit code nobody can explain. The clues are all present —
code, tests, commit history, PRs, docs — but reassembling them is slow manual work nobody has time
for at the moment they need it, and the failure mode is misclassification under pressure. What
looks like overengineering may be protecting a live constraint; what looks like debt may be a
deliberate compatibility layer.

The full design, its five open decisions, and the PR-by-PR plan live in
[`docs/agentic-archaeology-design.md`](docs/agentic-archaeology-design.md) — written as the design
record so this section stays a queue entry rather than a second copy that drifts. What follows is
only what the queue needs to know.

**Most of it already exists.** `/sparkle:research` runs an evidence-graded, adversarially-challenged,
uncertainty-recording investigation pipeline — it just points *forward*, at "should we adopt X."
The same controller pointed backward is one new research lane, one new verdict taxonomy, and an
inverted evidence gate. The traceability rule in `context/evidence-brief-contract.md` (every finding carries an
A/B/C/D grade **and** a resolvable source), the procedurally-independent adversarial pass, the
Step 6.5 no-silent-survival reconciliation, and `## Unknowns → Path to Known` all carry over
unchanged.

**The three real gaps**: git history is not a gradable evidence source today (`research-codebase`
reads files on disk and has no tier for "the commit message says why"); the ADOPT/BORROW/TRAP/DEFER
tokens answer the wrong question; and archaeological uncertainty needs to stay attached to the code
rather than to a decision.

**The gate inverts, and that is the design's load-bearing idea.** Spike gates `ADOPT` because
adopting on weak evidence is the expensive mistake. Here the verdicts that license *deletion* —
`DEBT` and `DRIFT` — carry the strong gate, because they are claims about **absence** and you
cannot grep for the absence of a reason. Without positive evidence of absence (a commit calling it
temporary, a dated TODO, a closing issue, or an exhausted search naming what was checked), the
verdict is `UNKNOWN`. An investigation that returns mostly `UNKNOWN` on a squash-merged repo has
succeeded, not failed.

- [ ] **PR1 — the history lane, standalone.** A new research agent treating `git log`/`log -S`/
      `blame`/`gh pr`/`gh issue` as graded evidence, with its own A–D rubric and its own
      degradation detection (shallow clone, squash-merge, no `gh`, vendored code — all detected at
      framing, never mid-run). Dispatchable from the existing `/sparkle:research` as a sixth lane, so
      **the whole bet is testable before any new command exists**: if git history doesn't yield
      gradable evidence in practice, nothing after this is founded — and the lane still earns its
      place in the forward pipeline.
- [ ] **PR2 — the taxonomy, the gate, and the command.** `CONSTRAINT` / `SCAR` / `DEBT` / `DRIFT` /
      `UNKNOWN`, the inverted evidence gate, the artifact template ordered by risk-if-changed-blind
      (Lens 4 *Route*), the command file, its command-table rows, the history agent's rows in
      `context/capability-shapes.md` and `context/model-selection-strategy.md`, and the
      `archaeology/` entry in `context/sparkle-manifest.md`.
- [ ] **PR3 — retarget the adversarial pass and feed the forward loop.** Point
      `research-adversarial-agent` at the deletion-licensing verdicts, and write the `/sparkle:spec`
      handoff (the shape of the file `/sparkle:research` Step 7c writes, which the Spec Writer
      reads) so a spec touching archaeologically-marked code inherits its `CONSTRAINT` rows
      automatically. A no-spec task never reaches that handoff. **This is the payoff** — without it the artifact
      is a report nobody reads at the moment it matters.
- [ ] **Whether the git-query path is shared with Phase 22.** Phase 22's *"post-merge git
      archaeology"* is built as `scripts/outcome-git.sh` (19.24.0). Whether this lane's history
      queries reuse it, rather than a second helper, is an open question in
      `docs/agentic-archaeology-design.md`.
- [ ] **Settle D1–D5 before PR1.** Distinct command vs. a mode of `research`; the command name
      (the design record recommends `/sparkle:why`, since Sparkle has been removing jargon names
      (`creative` to `design`, `spike` to `research`, `ship` to `close`) and shipping `archaeology` would contradict that in the same release); whether
      `UNKNOWN` counts as success (it must, and no later metric may reward verdict density);
      write-back scope; and the cost bound.
- [ ] **Code-annotation write-back names the finding, never a line.** An annotation pointing from
      a code site at a finding, or from a finding at a code site, is a citation like any other: it
      names the file plus the function, heading or section, the rule `scripts/line-cite-check.sh`
      holds lasting docs to (Phase 82, 2026-11-09).

---

## Phase 71 — The Learner Loop: a second learning track, for the human: parked

**Parked because** it adds a command (`/sparkle:learn`), its open decisions are unresolved, and it needs a project that has run Sparkle for a while.

Added 2026-09-11, design promoted from `chronium/.untracked/plans/learning/sparkle-learner-loop.md`
(gitignored, local-only, written against Chronium as the validating target project) into
`docs/learner-loop-design.md`. Sparkle's agent-rules loop already learns from every task and
writes it back for the *next agent* (`_learned/` rules at `/sparkle:close`); nobody gets that
feedback loop for the human running Sparkle. The design generalizes a bill-of-materials-backed
skill map — SBOM → skill area → scored arm — so a target project's own dependency graph, not a
hand-written list, defines what there is to learn, and threads a *watched / paired / drove* mode
through the existing spec → build → verify → close pipeline with no new stage the human waits on.
**Amended same day**: SBOM setup and refresh are decided to live in `/sparkle:ignite` rather than as
a manual pre-step, closing the "who regenerates it" gap the first draft left open (§ 4.0). Full
reasoning, the file layout, and the remaining open decisions are in `docs/learner-loop-design.md`.
**Step 0 shipped 2026-09-11** — see `CHANGELOG.md` [7.5.2]. SBOMs are now one per folder,
built with `scripts/licence-scan.sh --sources`. Steps 1-4 below read the
`skill-map.yaml` Step 0 produces but are not started; each is gated on resolving § 8's open
decisions first, per the note below.

- [ ] **Step 1 — close-time log entry.** `/sparkle:close` writes one learner-log entry from
      `/sparkle:verify`'s capture (`.sparkle/reflection/<slug>-capture.md`), since
      `/sparkle:reflect` is optional, and redraws the skill-map chart (§ 4, § 7 step 1).
- [ ] **Step 2 — spec-time preview + paired mode.** `/sparkle:spec` adds a learning preview from
      the SBOM mapping; `build-tdd-agent` can pause after RED in *paired* mode for a human-written
      GREEN (§ 4.1, § 7 step 2). The TDD agent is now one fused agent (RED then GREEN in one
      context), so pausing after RED needs real design.
- [ ] **Step 3 — `/sparkle:learn` (new command).** On-request briefings, quizzes, and a periodic
      bundle for an external study tool, stealth/IP-checked the same way any other external upload
      is (§ 6, § 7 step 3). Sparkle is shrinking its command list, so `/sparkle:learn` has to earn
      its place.
- [ ] **Step 4 — measurement.** Track how *Hands* scores move per period against tasks shipped;
      north star is time-to-*Hands*-3 on a new arm (§ 7 step 4).
- [ ] **Resolve the remaining open decisions before Step 1 starts**: default learner-file
      location (Step 0 implemented the § 6 candidate default, `.sparkle/.local/learning/`, but
      it's still unconfirmed against real multi-project usage), paired-mode defaults (automatic
      vs. on-request), who confirms score changes, digest cadence, and how a Story
      Complete–backed project's `rule.<id>` citations feed a log entry
      (`docs/learner-loop-design.md` § 8, cross-references `docs/story-complete-integration-design.md`).
      Where the SBOM lives in the pipeline is already decided (§ 4.0) — Step 0, shipped.

---

## Phase 78 — Whole-repo sweeps inside Sparkle: `/sparkle:futures`, `/sparkle:bug-hunt`, `/sparkle:docs-review`: parked

**Parked because** it adds three commands and three agents while Sparkle has no users, and its
originals already serve Marc. Shortened 2026-11-10 (its graph-node text was stale).

Added 2026-09-21 (Marc). Sparkle's gates all look at one diff or one phase. Three whole-repo
sweeps that Marc already runs live outside the plugin, on his machine only, and none reach
a Sparkle user: `/futures` (`~/.claude/commands/futures.md` + `Projects/Tools/futures-scan.py`,
542 lines), `bug-hunt` (`~/.claude/skills/bug-hunt/`), and `/docs-review` (`my-skillbox` 1.2.0).
This phase brings them in as **three top-level commands**, each keeping its name. Not one
command with subcommands: a subcommand is invisible in the slash menu, which shows only a
command's own name and `description:` (see `CLAUDE.md` § Commands), so it is a secret the user
has to already know. Three commands mean three menu entries that each say what they do.
**Futures also runs as part of the SDLC**, not only on demand, and gains the waste detectors
it lacks: cognitive complexity, unused exports, and unused inputs. Three touchpoints, one
scanner:

| When | Scope | Blocks? | Exists today? |
|---|---|---|---|
| Each build phase, after Step 8b (adversarial) | The phase's diff (`structure-scan.sh --per-file`) | No — recorded to the task's Trust Ledger and shown at the human gate | New |
| Close | Repo-wide snapshot appended to the futures ledger, trend thresholds | No | Yes (`scripts/futures-ledger.sh`, Phase 5) |
| Any time, `/sparkle:futures` | Whole repo | No | New |

None of the three blocks. That is the rule the adversarial verifier's survivors and the futures
ledger already follow: the first false positive that stops a close is the day the mechanism gets
switched off. The scan is Tier 0 and cheap; the model only runs when the scan flags something.

**Shape, decided.** Each lens splits at the same seam. *Finding* is agent work: read-only,
whole-repo, context-heavy. *Deciding and fixing* is main-loop work: `docs-review` asks one
question per turn, which a subagent cannot hold. Agents file under `context/capability-shapes.md`:
futures and docs `verify`; bug-hunt `mutate`, a half-fit like `build-adversarial-verifier-agent`
because it writes gated repro tests. The bug agent stays separate from the adversarial verifier:
whole-repo by blast radius versus one phase's diff.

**Constraint.** The plugin cannot reference `Projects/Tools/` or `~/.claude/`. Everything is
ported into the repo; the originals stop being a second source of truth (see Open).

### 78a — Shared contract, command skeleton, futures lens

- [ ] `context/audit/finding-contract.md`: what every audit finding carries — `file:line`,
      class, evidence, **verified vs suspected**, destination, and a mandatory "not read"
      list. Lifted from `docs-review`'s ground rules and `bug-hunt`'s honesty rules. Severity
      is `taxonomy://FINDING_SEVERITY` (`context/canonical-taxonomy.md`, Blocker / Major /
      Minor), the scale the E2E and standards agents already share — no new scale. `bug-hunt`'s
      five tiers fold in as: CRITICAL and HIGH → Blocker, MEDIUM → Major, LOW → Minor, INFO
      leaves the scale and becomes a "decision to revisit" record. The taxonomy defines Blocker
      as "fails the gate"; an audit gates nothing, so add one line saying that here it means
      "fix before the next release."
- [ ] `commands/futures.md`, with its flow in `context/futures/` loaded on demand, and a
      `description:` that says what it does. `commands/docs-review.md` and
      `commands/bug-hunt.md` follow in 78b and 78c. Shared material (the finding contract) sits
      in `context/audit/`, a folder, not a command.
- [ ] Port the scanner into `scripts/` with tests. `structure-scan.sh` is a repo-wide
      *snapshot*; `futures-scan.py` is a per-branch *guardrail* (deleted tests, added skips,
      always-pass assertions, test gaps) — complementary, not duplicates. Read both first and
      say in the PR which checks moved and which already existed.
- [ ] Waste detectors as adapters that call a tool the project already has: cognitive
      complexity, unused exports and files ([Knip](https://knip.dev/) for JS/TS,
      Vulture for Python), unused parameters. An absent tool is recorded as `not run`, never
      skipped silently. Cite Kent Beck's features-vs-futures split and the
      [Cognitive Complexity paper](https://www.sonarsource.com/docs/CognitiveComplexity.pdf)
      beside the claims (`CLAUDE.md` § Citing External Documentation).
- [ ] A futures-scan step in `/sparkle:build`: run the scan on the phase diff after Step 8b
      (adversarial verification), record the reading and any detector hits to the Trust Ledger,
      surface them in the Trust Package at the human gate. Per-phase detectors run only on files
      the phase touched. Add a step file under `context/build-steps/` and update the gate list in
      `commands/build.md`.
- [ ] `agents/audit-futures-agent.md`; row in `capability-shapes.md`; entry in
      `model-selection-strategy.md`. Rule 0 applies: the script measures, the model ranks and
      justifies. Keep the plain-language "why this is worth doing" the original requires.
- [ ] Ship: `agent-registry-guard.sh --map`, `reference-guard.sh`, `bash tests/run.sh futures`,
      `bash scripts/hello-world-check.sh` (commands, agents and context all change), README and
      `CLAUDE.md` command tables and structure tree, `CHANGELOG.md`, minor bump in
      `.claude-plugin/plugin.json`.

### 78b — Docs lens

- [ ] Port `docs-review` phases 1–4 (orient, mechanical checks, classify, route) as
      `agents/audit-docs-agent.md`; phase 5's one-decision-per-turn loop stays in
      `context/docs-review/`, run by the main loop.
- [ ] **Reuse before writing:** dead pointers → `reference-guard.sh`; glossary drift →
      `glossary-lint.sh`; `[x]` in `ROADMAP.md` and the changelog-vs-roadmap split → new check
      against the rule in `CLAUDE.md`. New scripts only for what nothing covers: verbatim
      overlap (14-word shingles), claim drift (stated count vs actual), length budgets on
      router docs.
- [ ] Honour the consumer project's own doc rules (`docs-review` ground rule 4), not Sparkle's.

### 78c — Bug-hunt lens

- [ ] Port `bug-hunt` phases 0–6 to `context/bug-hunt/`, with `bug-classes.md`,
      `repro-gating.md`, `tooling.md` and `remediation-template.md` as on-demand references.
- [ ] `agents/audit-bug-hunt-agent.md`, shape `mutate`, with `Write`/`Edit`/`Bash` limited to test
      files. Repro tests commit to a `chore/bug-hunt-<date>` branch, never a protected one
      (`hooks/protected-branch-guard.sh`), gated off by default and run both ways.
- [ ] Hard rule carried over: the lens never edits production code. A hunt that fixes loses
      its repros.

### Decided (Marc, 2026-09-21)

- **Reports are untracked**, written to `.untracked/`. `bug-hunt`'s carry-over lists
  ("known-not-bugs", "areas not swept") stay there too, so a hunt reads the previous one
  from the same folder. Cost: they don't follow a fresh clone. Findings worth acting on
  become roadmap items by hand via `/sparkle:roadmap`.
- **The scanner stays Python** (`futures-scan.py` ported, tested with pytest).
  `structure-scan.sh` stays bash.
- **Severity is the existing scale**, see the finding contract above.
- **The sweep is called `bug-hunt`.**
- **Three commands, no subcommands and no umbrella name.** Discoverability in the slash
  menu, in Claude Code and in VS Code, decides it.

### Open

- [ ] **Do the three commands work in a project that has no `.sparkle/`?** The personal
      originals do. Read `context/preflight.md` and `commands/doctor.md` to see what a command
      does without Sparkle's files. If it halts, decide whether these commands skip those
      steps. Blocks retiring the originals.
- [ ] **Retire the personal originals after 78 ships.** Once the Sparkle version exists, the
      same tool lives in two places, and improving one leaves the other stale. Delete the
      originals, or replace each with a one-line stub that says "moved to `/sparkle:<name>`."
      Blocked by the item above: deleting them is only safe if the Sparkle version covers
      the projects that don't use Sparkle.

**Not in this phase.** A statement-deletion pass (dead versus untested) in
the adversarial verifier (Step 8b). It is a separate, smaller change to an existing agent, and the
evidence for it is Google's ([State of Mutation Testing at Google](https://research.google.com/pubs/archive/46584.pdf)).
The mutation-testing analogues for API, UI and abstraction simplification stay out: no
established practice was found for them. Also out: the subcommands Sparkle already has
(`ignite ux`, `ignite e2e`, the `go` modes) have the same discoverability problem. That is Phase
79, with its own cost.

---

## Phase 79 — Retire subcommands: every task gets its own command: parked

**Parked because** it grows the slash menu by four commands and forces a major bump. Revisit if
Phase 15 shows that finding a mode by its word hurts. **Open question for Marc:** `CLAUDE.md`
still documents `/sparkle:ignite e2e` and `/sparkle:ignite ux` as subcommands ("`/sparkle:ignite`
carries subcommands"), which this phase would retire. While it is parked, they stay as documented.

Added 2026-09-21 (Marc). A subcommand is invisible where people choose commands. The slash
menu, in Claude Code and in VS Code, shows a command's name and its `description:` and nothing
about the words that follow. `verify e2e`, `ignite ux`, `go cleanup` are secrets the user has
to already know. This phase gives each task that hides behind a mode word its own command.

**This reverses a recorded decision, under the condition that decision named.** Phase 52's
design (D1, 2026-08-26) deferred menu-facing naming because `/sparkle:go` is the entrypoint,
"judged on whether the slash menu is actually the surface people use." Marc says it is. That
design also merged `uat-init` and `ux-ingest` *into* `ignite` on purpose, to cut files, so this
reverses that merge too.

**The rule.** A mode word, or a flag that switches modes, that selects a *different task*
becomes a command. A flag that tunes the *same* task stays a flag (`c4 --refresh`,
`task --full`, `--offline`, `--fresh`).

**Cost, stated once.** The menu grows. Where a mode is redundant or already covered, retire
it instead of promoting it. `/sparkle:go` stays the entrypoint that says what to run next.
Phase 78 already adds its three commands without subcommands, so it is not part of this.

**Restated 2026-10-30 (Marc), by Phase 101.** Three rows change. `/sparkle:verify` becomes the
single verify command (the browser walk for a web app, Phase 101), so `verify e2e` needs no new name and `/sparkle:verify-e2e` is not
created. `/sparkle:cleanup` stays, but as a rare manual command for orphaned worktrees, because
worktree cleanup now runs on its own at the end of close. `verify --taxonomy` stays retired, and
the check now runs at the end of `/sparkle:spec`.

### Inventory (grepped from `commands/*.md` `argument-hint:` and dispatch tables)

| Today | Proposed | Note |
|---|---|---|
| `verify e2e` | `/sparkle:verify` (**changed 2026-10-30**) | `verify` is the one command, so the subcommand word just goes. No `verify-e2e`. `/sparkle:verify e2e` prints a redirect for one major version. Phase 67's `e2e` name stays on the report and the config. |
| `ignite e2e` | **Moved to Phase 108** (Marc, 2026-11-10) | Verify asks these questions itself, on its first walk. |
| `ignite ux` | **Moved to Phase 108** (Marc, 2026-11-10) | Verify drafts `ux-patterns.md` from its first walk. |
| `go status` | `/sparkle:project-status` | Where the project stands: team in-flight work, pending reviews. Phase 107 draws the plan as a picture. A standalone task, not a variant of `go`, so no prefix. |
| `go cleanup` | `/sparkle:cleanup` | Orphaned worktrees and files only (**narrowed 2026-10-30**): the ordinary cleanup runs at the end of close. Still a real write, so still visible. |
| `verify --taxonomy` | **Retired** (done, Phase 101) | Capability stays reachable: `taxonomy-lint.sh` runs at the end of `/sparkle:spec` and in `/sparkle:brainstorm`, gates `build` (`context/phase-gates.md`), and runs directly as `bash scripts/taxonomy-lint.sh <task-file>`. |
| `go cd <slug>` | **Retire** (decided) | Capability stays reachable: the README's `bcd <slug>` shell helper does the jump (a slash command can't change your shell's directory), `project-status` gains each in-flight item's worktree path, and `/sparkle:build` creates a missing worktree via `worktree-setup.sh` (`git-operations.md:135`). Only creating a worktree *without* building is lost. |
| `go continue` | **Retire** (decided) | Capability stays reachable: bare `go` resumes your latest in-flight work; `project-status` shows the team. A behaviour change, so read `commands/go.md` § Inference first. |
| `roadmap <view\|feature\|version> <op>` | Stays one command | Nine operations on one noun would flood the menu. Instead, with no arguments it asks which operation, with a picker, where it now prints usage and stops. |

Not in scope: `doctor --normalize`, `c4 --refresh`, `task --full`. The first rewrites memory
files, which arguably makes it a different task from checking; decide separately.

### Work

- [ ] New `commands/ignite-e2e.md`, `ignite-ux.md`, `project-status.md`,
      `cleanup.md`. (`verify-e2e.md` is not created: `verify.md` itself becomes the e2e walk,
      Phase 101.) `project-status` also lists each in-flight item's worktree path (already
      available from `git worktree list --porcelain`). Each is
      thin, loads the context file the old branch loaded (`context/ignite/e2e-init.md`,
      `context/ignite/ux-ingest.md`), and has a `description:` that stands alone in the menu.
      Remove the dispatch tables and `argument-hint` mode lists from `ignite.md` and `go.md`.
- [ ] **Decide first whether the new files are commands or skills** (added 2026-11-03, from the
      dropped Phase 52 `skills/`-layout test). Claude Code's docs say "Custom commands have been
      merged into skills" and old command files "keep working"
      ([skills](https://code.claude.com/docs/en/skills)); the plugin layout table says of
      `commands/` "Prefer `skills/` for new plugins"
      ([plugins reference](https://code.claude.com/docs/en/plugins-reference#standard-layout)).
      A plugin skill still runs as `/sparkle:<name>`, and its folder can hold its own supporting
      files. Settle it before writing them; whether all of `commands/` moves is a separate
      question.
- [ ] **Redirect, don't silently break.** For one major version, `/sparkle:ignite ux|e2e` print
      "moved to `/sparkle:<name>`" and stop. (`/sparkle:verify e2e` already prints its notice and
      carries on, `commands/verify.md`.)
- [ ] Update every reference. A grep for the literal invocations alone found at least 171
      across 40 files outside `CHANGELOG.md` and `ROADMAP.md`: agents, `context/`, templates,
      README, and the user and technical guides. Run
      `reference-guard.sh` after.
- [ ] **A check that keeps it fixed.** A test that fails when a command's `argument-hint:`
      offers a bare-word mode list (`[e2e|ux]`, `[continue | status | …]`), so subcommands
      cannot creep back in. Rules that rely on memory decay.
- [ ] Ship as a **major** bump: command names changed. Per `CLAUDE.md` § Updating the Plugin,
      move the change out of `[Unreleased]` in the same PR, and do the full docs pass against
      what is on disk. Run `bash tests/run.sh` and `bash scripts/hello-world-check.sh`.
- [ ] **Sequencing.** Both this phase and Phase 78 edit the README and `CLAUDE.md` command
      tables. Land one, then rebase the other.

**Decided (Marc, 2026-09-21):** the names `ignite-e2e`, `ignite-ux`, `project-status` and
`cleanup` (`verify-e2e` was cancelled on 2026-10-30, above). Retire `--taxonomy`, `cd` and `continue`, provided each
capability stays reachable another way. The table names the route for each.

---

## Phase 81 — Decision maps: chart large work as a graph of open decisions: parked

**Parked because** it adds a command and a file type for a problem Scout's graph may already solve (its first item). Its fog-of-war block was rewritten 2026-11-10 as a question about Scout.

Added 2026-09-21 (Marc). Derived from the Wayfinder skill (`mattpocock/skills`), for large work
like Chronium's. § 9 of `docs/story-complete-integration-design.md` records the idea and
its boundary with Story Complete.

**The problem, from Chronium.** Its open work spans `roadmap/concern-intake.md`,
`architecture-initiatives.md`, `operational-readiness.md` and `rulings.md`. `WORK_INDEX.md`
(300 lines) exists only to say what colliding IDs mean: `C2` alone is four things, and every
kickoff doc restarts its open questions at `K-1`. Nothing answers "which open decision can I
resolve now?" `/sparkle:brainstorm`, `research`, `design` and `spec` each resolve one question
well; none holds the graph of open ones.

**What the map is.** One file per map (a destination, standing notes, one line per closed
decision, fog too unclear to ticket yet, and what is consciously out of scope) plus one file
per ticket. A ticket is a *decision*, with a type, a status, and `blocked_by` links to other
tickets. The **frontier** is every open, unblocked, unclaimed ticket, computed by a script.
Things are named by slug, never by bare number; `context/slug-rules.md` already makes the slug
the ID, which is the direct answer to Chronium's collision problem.

**Ticket types map onto commands Sparkle already has**, so the map adds the graph and not a
second way to do the work:

| Ticket type | Resolved by |
|---|---|
| research | `/sparkle:research` |
| grilling (a conversation with the human) | `/sparkle:brainstorm` |
| decision between options | `/sparkle:design`, which records the option chosen |
| prototype | No direct equivalent. Nearest is `/sparkle:design`. Decide whether it needs one. |
| task (manual work a decision waits on) | A human does it and marks the ticket resolved |

**Two design constraints.**
- *Adoption.* `docs/story-complete-integration-design.md` § 4.6 records that more machinery did
  not produce adoption; an unavoidable cue and an immediate reward did. So the frontier must
  appear where people already look, in `/sparkle:go` and on Phase 107's plan page, and
  each entry must name the next ticket *and* the command to run.
- *Ownership.* Tickets are how work moves, so their blocking links are Sparkle's. A ticket
  may also be blocked on a Story Complete node reaching `ratified`, answered by querying the
  universe, never by copying its schema (§ 9.2 of the design doc). The first version needs no
  universe: every blocker can be another ticket.

**Work.**
- [ ] **Check against Scout first.** Added 2026-11-03, when Phase 48 merged in. Scout's task
      graph (Phase 89) already has `blocked_by` links, and `scripts/scout-ready.sh` already lists
      what is ready: a frontier, for tasks. Design and research tasks already exist in it. Decide
      whether a decision map is a new file type or Scout's graph with decision-shaped tasks before
      writing any schema.
- [ ] Read Chronium's `ROADMAP.md`, its `roadmap/*.md` files and `WORK_INDEX.md`, and sort the
      open items into decisions and work, with what blocks what. The ticket schema comes from
      that real data, not from the skill.
- [ ] Ticket and map schema, and where the files live under `.sparkle/`. Update
      `context/sparkle-manifest.md` and `commands/doctor.md`'s drift check, and route the files
      per `context/branch-routing.md`.
- [ ] Tier 0 script that computes the frontier and validates a map: no cycles, every
      `blocked_by` resolves, one claimant per ticket. Python, per Phase 78's ruling. Tested
      against a fixture map.
- [ ] One command to chart a map, `/sparkle:decision-map` (proposed name; charting is one
      session's work). **No subcommands** (Phase 79): resolving a ticket goes through the
      existing commands above, and `/sparkle:go` points at the next one.
- [ ] Show the frontier in `/sparkle:go` and in `project-status`.
- [ ] Pilot on Chronium. Success: a session names the frontier from the map alone and resolves
      one ticket end to end with the existing commands.
- [ ] Ship: `reference-guard.sh`, `bash tests/run.sh`, changelog,
      minor bump.
- [ ] Sequencing: after Phase 107, which draws the map. Independent of Story Complete Seams 1–2.

**Open.**
- [ ] **Chronium has no `.sparkle/` directory** (checked 2026-09-21), and neither its
      `CLAUDE.md` nor `AI_HARNESS.md` mentions Sparkle. A pilot there needs Chronium to run
      `/sparkle:ignite`, or a map format that lives in its own `roadmap/` folder. This is the
      same question as Phase 78's "does it work without `.sparkle/`". Blocks the pilot.
- [ ] **Files or the issue tracker.** The skill keeps tickets as tracker issues with native
      blocking links. Sparkle's memory is git-native and has no mutable registry files, so the
      recommendation is ticket files with `blocked_by` in frontmatter: works offline, branch
      routed, testable without a network. Marc to rule.
- [ ] **What "claimed" means with several people on branches.** The skill claims by assigning
      the ticket before any work. Two people on two branches can claim the same file. Read
      `context/discovery.md` first; the in-flight branch index may already answer it.
- [ ] **The command name.** `decision-map` is proposed. `map` is avoided because `/sparkle:c4`
      already says "map the codebase", and `wayfinder` names the source, not the task.

### Merged from Phase 48 — Wayfinder: fog of war

*Merged 2026-11-03: both come from the Wayfinder skill. Its spike decides whether fog needs anything beyond prose.*

Added 2026-08-23, from a review of [mattpocock/skills'
`wayfinder`](https://github.com/mattpocock/skills/blob/main/skills/engineering/wayfinder/SKILL.md).
The source skill's **fog of war** handles work whose later shape cannot be known up front: an
explicit "not yet specified" holding area for questions that are in scope but not sharp enough to
plan yet, which become real tickets as earlier work settles what they depended on. Its test for
what belongs in the fog is whether you can state the question precisely now, not whether you can
answer it now.

**The question for Sparkle (rewritten 2026-11-10, after Levels and the workflow graph went).**
Scout's graph (`context/scout.md`) already holds tasks with `blocked_by`, makes an open design
question its own task ahead of the tasks that need its answer, and can be re-run on the tasks
that are not done (`/sparkle:roadmap feature scout <feat-slug>`; done tasks stay as they are).
So does it already cover work whose later shape cannot be known up front? What is clear today:
re-scouting is something a human starts, and the graph has no place for work that is in scope
but not yet sharp enough to become a task. If a real case shows that missing place causes harm
(a later task given files and a budget that were a guess, or silently re-split with no record
that it was a guess), the smallest fix is prose: a "not yet specified" note beside the graph in
the roadmap feature file, with no new field for the gate to check.

- [ ] **Spike first, don't design directly.** Route through `/sparkle:research`. Find one real
      feature, in this repo or in a project that uses Sparkle, where a later task could not be
      scoped when Scout first ran. Did the human re-scout it, or did the task go ahead on a
      guessed `files` list and miss its budget (`scripts/scout-misses.sh` reports misses)? If no
      case turns up, this solves a problem Sparkle has not had: defer.
- [ ] **If the spike finds a real case, prototype the fog as prose first**, in the feature file
      next to the `tasks:` graph. State the test it uses: a later task is scouted now if its
      scope is already sharp even though it is blocked; it stays fog if the question cannot yet
      be put precisely.

---

## Phase 30 — C4 as the SDLC spine: progressive artifacts gate discovery and development: parked

**Parked because** it adds a task-file field, a lint rule, two spec steps and a Java tool, and
it was designed on the complexity levels and the workflow graph, both since removed. Shortened
2026-11-10; the full text is in git history (`git show 5410ede:ROADMAP.md`). Restate it against
Scout's graph before taking it up.

**The findings (checked 2026-08-09), which still hold.**

- **Sparkle's C4 is bottom-up by design** (`commands/c4.md`: Code → Component → Container →
  Context), right for brownfield code, **but nothing runs the other way.**
  `agents/design-architecture-agent.md`, the one place Sparkle designs before code exists,
  produces no Context or Container sketch, so a new bounded context is decided in prose and its
  first C4 artifact is inferred afterwards from what got built.
- **DDD's noun is present; its practice isn't.** `bounded context` appears only in the C4
  glossary, produced after the code exists; `agents/spec-writer-agent.md` never uses it.
- **Structurizr fits the top-down gap, not the bottom-up walk.** Structurizr Lite is free and
  open source ([Lite docs](https://docs.structurizr.com/lite)); its CLI exports the DSL to
  Mermaid, Dynamic and Deployment views included ([export docs](https://docs.structurizr.com/export)),
  so the shape is "author DSL, export Mermaid, commit the Mermaid". The real cost is a Java
  runtime in CI and local dev. `/sparkle:c4` is already idempotent and hash-gated, so an export
  step fits as one more hash-gated stage.
- **Story Complete and C4 are not reconciled**: whether a C4 bounded context and a Story Complete
  `arc.` boundary name the same partition is Phase 19's open question.

**The reframe (2026-08-19):** the C4 levels map onto Sparkle's two loops — Context and Container
answer "what are we building and where does it sit" (spec and design), Component and Code "how is
it built" (build) — and a PR reviewed as a stack of altitudes is Lens 4's Route principle.

- [ ] **A `**C4 Constructs**` field on the task file** naming the constructs a task touches, or
      `N/A — code-level only`, and a taxonomy rule that it is present for tasks that keep `spec`.
- [ ] **A C4 check in `/sparkle:spec`'s flow**: each declared construct resolves in `.sparkle/c4/`;
      a miss runs a scoped `/sparkle:c4 --scope <path>` (existing code) or the top-down seam below
      (new bounded context), so a task is never blocked waiting on a human to backfill docs.
      Graduate it: Code level for every task; Container and Context only where a design question
      already exists.
- [ ] **A top-down seam in `design-architecture-agent`**, authored as Structurizr DSL and exported
      to Mermaid into the existing templates. Spike it first through `/sparkle:research`: the Java
      footprint, whether an agent writes buildable DSL, and whether the export matches the
      templates. Never on the bottom-up walk.
- [ ] **Reconcile declared against inferred boundaries** in `c4-verifier-agent`'s existing drift
      report, not a second one.
- [ ] **Render the C4 stack in the PR body** (`context/pr-conventions.md` § 2.6 specifies it) from
      the manifest's before and after hashes, and only then a `pr-body-guard.sh` check that a
      claimed level matches the hashes.
- [ ] **Advisory first.** The check reports and does not block until Phase 14 has measured its
      cost against the reviewer time it saves.

**Not in scope:** rewriting the bottom-up pipeline, a new cross-context notation, or Wardley
Mapping (§ Dropped).

---

## Phase 42 — Adversarial constraint review: attack the spec's constraints before the human approves it: parked

**Parked because** it adds an agent before the spec's approval, with no observed spec failure
yet to justify it. Shortened 2026-11-10 (it named workflow-graph nodes and the old code reviewer,
both removed); the full text is in git history (`git show 5410ede:ROADMAP.md`).

Added 2026-08-22. `/sparkle:research`'s Phase 3 (`research-adversarial-agent`) is the one place
Sparkle does real adversarial review — procedurally independent, evidence-anchored, and a hard
reject blocks an unchanged ADOPT. But it only attacks a research verdict. Nothing attacks the
spec itself — the constraints, acceptance criteria and assumptions the build is about to rest on
— before code exists. The human approves the spec cold, with no counter-argument in front of them.
The standards and adversarial agents run later, on code.

- [ ] **Place the step between writing the spec and approving it**, and run it only when the spec
      carries a load-bearing constraint worth attacking: an irreversible choice, a security or
      compliance boundary, or an assumption stated as settled fact.
- [ ] **Adapt `research-adversarial-agent`'s method, don't invent one**: a fresh dispatch that reads
      only the spec's stated constraints and criteria, anchors every challenge to a cited constraint
      or a named check, uses the same four strands (worst failure, hidden cost, breaking scenario,
      skeptical senior objection) and the same `Upheld`/`Revised` result, and refuses to run on a
      substitute model.
- [ ] **Route `Revised` through the existing human approval**, not a new path around it.
- [ ] **Decide what triggers it** explicitly (a `## Constraints` section in the task template, or
      a pattern scan) and record why.
- [ ] **"Too large" rides the existing strands.** Too large in scope is INVEST's Small (§ Parked,
      NFR INVEST criteria); too large in tokens is the "hidden cost" strand, given numbers once
      Phase 105 and Scout's estimates can be compared against history.

---

## Phase 50 — Test seam: a declared, human-confirmed test boundary: parked

**Parked because** it adds a field and a gate; wait for a real spec run that shows tests written at the wrong boundary.

Added 2026-08-24, from a review of [mattpocock/skills'
`to-spec`](https://github.com/mattpocock/skills/blob/main/skills/engineering/to-spec/SKILL.md)
(the skill formerly named `to-prd`, renamed in the source repo's v1.1 — same content, dead old
slug). Before writing a word of prose, `to-spec` sketches the **seams** a feature will be tested
at, prefers an existing seam over a new one, takes the highest seam it can ("the ideal number
across a change is one"), and checks the choice with the user before writing anything else. That
agreed seam then travels: its own `tdd` skill tests only at pre-agreed seams, and `code-review`
treats a seam nobody agreed to as a review finding — the binding runs through the spec document,
which is why the conversation happens up front rather than getting deferred to implementation.

**`seam` does not exist anywhere in Sparkle today** — confirmed by grep across
`agents/spec-writer-agent.md`, `agents/build-tdd-agent.md`, `context/iron-law.md`, and
`commands/spec.md`, zero hits (re-checked 2026-11-10). `spec-writer-agent` goes straight from reading context to writing
Given/When/Then acceptance criteria; the test boundary each AC implies is never made an explicit,
separately-confirmed decision.

**Naming collision, resolved before it ships.** `ROADMAP.md` Phase 18/19 already use capitalized
`Seam 1`–`Seam 4` for the Story Complete integration stages — a genuinely different concept
(where Sparkle's own pipeline plugs into Story Complete's engine, not where a test asserts). A
leading word only works if it recruits one clean prior; two unrelated meanings for the same token
in the same document defeats the point of adopting it. **Resolution: always write "test seam"
(lowercase, two words) in Sparkle's own prose and field names, never bare "seam."** The source
skill's own term stays "seam" in citations of it; Sparkle's adopted term is "test seam"
throughout — the field below is named accordingly.

- [ ] **Add a `**Test Seam**` field to `spec-writer-agent`'s output**, declared per feature (or per
      AC where they genuinely differ): the exact boundary a test will assert at — an existing
      test seam, cited by file/component, preferred over a new one; the highest test seam that
      still catches the behavior. Mirrors the source skill's own preference order and its "the
      ideal number is one" framing.
- [ ] **Surface the declared test seam(s) for human confirmation before the spec is finalized** —
      the same checkpoint `to-spec` inserts before writing prose, not after. This is a cheap human
      gate, not a redesign of `/sparkle:spec`'s existing review step; it adds one specific thing
      for the human to confirm rather than a new round of the process.
- [ ] **Bind `build-tdd-agent` to the declared test seam.** Tests get written at the test seam the
      spec named, not wherever is most convenient once the agent is in the code — the same
      discipline the source skill's `tdd` neighbor exercises.
- [ ] **Check the declared test seam at review.** A test at a different seam than the one the
      spec agreed to is a finding. The old code reviewer's spec check (Missing/Extra/Misunderstood)
      did not survive Phase 61's split into `build-standards-agent` and
      `build-adversarial-verifier-agent`, so decide which of the two owns it.
- [ ] **Route Lens 5's Leading Words worked example (Phase 44) here** once this ships — `test seam`
      becomes a real, checkable instance of the technique rather than a borrowed one described in
      the abstract.

---

## Phase 60 — Work item types: five values, and modernization gets a home: parked

**Parked because** it is the widest edit surface in the file. Phase 70 marks a bug with a Scout field instead of waiting for a `Defect` type.

Added 2026-09-03 from the README review. **The most expensive item in this programme and the
only one that widens what Sparkle can do rather than what it is called.**

`taxonomy://WORK_ITEM_TYPE` has exactly two values — `End-User Feature` and
`NFR Infrastructure` (renamed from `taxonomy://FEATURE_TYPE` / `NFR/Infrastructure` in
`7.0.0`). Two consequences, both checkable in the repo today:

**Modernization has nowhere to go.** A framework upgrade files under Infrastructure alongside
a logging change, so the distinction disappears at the moment it starts mattering. Marc's
framing, 2026-09-03: *technology is what it is made of; architecture is how it is arranged.*
A framework upgrade changes the bones without touching the skeleton; extracting a service
changes the skeleton without changing the bones. They fail differently, so they need
different proof.

**And there is no `Defect` type at all.** `/sparkle:task` exists specifically for bug fixes
and `taxonomy://TASK_SECTIONS` carries a `Completed Bug Fixes` section for them — but every
bug ever filed has had to declare itself an `End-User Feature`.

- [ ] **Five values**, replacing the two:

      | Type | The question it answers | What proves it |
      |---|---|---|
      | `Feature` | can a user do a new thing? | journey / acceptance |
      | `Defect` | something is broken | regression test that fails first |
      | `Infrastructure` | does a quality attribute hold? | verification method |
      | `Technology` | bones — did behaviour survive the swap? | characterization / parity |
      | `Architecture` | skeleton — do the boundaries still hold? | contract / boundary |

- [ ] **`Technology` carries a sub-field on the ThoughtWorks Technology Radar quadrants** —
      *techniques, tools, platforms, languages & frameworks*
      ([Technology Radar FAQ](https://www.thoughtworks.com/radar/faq)). Marc's suggestion,
      and it earns its place because **it predicts verification**, which is the whole reason
      to type work at all: a *languages & frameworks* upgrade needs parity tests; a
      *platform* migration needs contract tests plus environment differences; a *tools*
      change (build, CI, linter) should have no runtime behaviour to verify at all — and if
      it does, that is the finding. *Techniques* is the useful misfit: it is not technology
      work, and an item landing there is usually `Architecture` or a standards change
      mis-filed.
- [ ] **Each type drives its own AC vocabulary through `taxonomy://APPLICABILITY`.** This is
      where the change gets teeth rather than being a relabel: a `Technology` task's criteria
      are parity criteria, not `AC-HAPPY`. Expect at least one new AC prefix
      (`AC-PARITY`); derive the rest from the table above rather than inventing a full set up
      front.
- [ ] **Edit surface, because this is the expensive one:** the closed set itself,
      `scripts/taxonomy-lint.sh`, the applicability table, `agents/spec-writer-agent.md`,
      and `templates/task-template.md`. A closed set means a
      missed site fails a gate rather than degrading quietly, which is the good news.
      `scripts/adversarial-techniques.sh` already fires `characterization` on `Technology`
      (Phase 87 Wave 1a); its "does not exist yet" reason must change, and its test fails until it does.

---

## Phase 83 — Modernization-grade proof: what Sparkle should take from `code-modernization`: parked

**Parked because** it needs Phase 60 (parked) and was scoped from the plugin's README summary only.

Added 2026-09-24 (Marc), from a read of Anthropic's
[`code-modernization` plugin](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/code-modernization).
Marc's steer: most harnesses are built to *build*; Sparkle can build too, but is optimized for
**quality engineering** (see the maturity-system framing in `docs/guiding-principles.md`). So the
filter for this phase is *does it make a quality claim enforceable*, not *does it add capability*.

**What is not new, so not repeated here.** Characterization testing, the `Technology` work-item
type and its parity criteria are already Phase 60 and Phase 63, with characterization built under
Phase 87 Wave 1a (18.10.0, gated on Phase 60). The plugin's `test-engineer` agent confirms the direction; it adds
nothing that plan lacks. **This phase adds only what those three do not cover.** It depends on
Phase 60 for the type it keys on.

**Taken (each one makes a claim checkable):**

| Idea, from the plugin | What it becomes in Sparkle | Owner / gate |
|---|---|---|
| **Equivalence by dual execution** — run the same characterization tests against the base ref and the change, and show the results match | Turns Step 2c's "variant = base-ref behavior" into a recorded pass/fail on both refs, written to the Trust Ledger, not asserted | Extends Phase 63's characterization pass; checked by `adversarial-guard.sh` |
| **Delta catalog** — list only the breaking changes *this* repo hits, not the release notes | A short section in a `Technology` task: each upstream change, the `file:line` that uses it, and the test that covers it. An uncovered row blocks the phase | `spec-writer-agent` writes it; a script checks every row has a resolvable anchor (reuse Phase 82's `citation-guard.sh --anchors`) |
| **Behavior contract** — Given/When/Then rule cards with `file:line` and a confidence rating, taken before the change | The "must not change" list Step 8a and 8b check against, so they attack something written down | `c4-code` extension or a `Technology` planning step; decide which |
| **Architecture critic** — a skeptical reviewer of a design, aimed at over-engineering | The design side of what the adversarial verifier does to code. Runs once per `/sparkle:design` run | New pass in `design-architecture-agent`, not a new agent; roster stays flat |
| **Read-only zone** — a protected path the agent cannot edit | A `PreToolUse` hook beside `protected-branch-guard.sh`, for paths a task declares frozen | `hooks/`, Tier 0 |
| **Pilot first, then repeat** — migrate one unit, write down what worked, then fan out behind a stop-the-spend check | Multi-phase `Technology` work: phase 1 is a pilot and its notes gate phase 2 | Spec-time rule in `/sparkle:spec`; no new machinery |

**Left out on purpose:**
- `reimagine`, `scaffolder`, and the uplift fan-out. They produce more code; they do not prove
  more of it.
- `assess`, `map`, topology view. `/sparkle:c4` already owns codebase mapping.
- `harden`. Security review is `build-standards-agent`'s job; a second security lane is surface
  area, and adoption is the goal.
- Importing the plugin or its command names. It installs separately for anyone with a real
  legacy migration.

**Work.**
- [ ] Read the plugin's `test-engineer`, `version-delta-analyst` and `architecture-critic` agent
      files first. This phase was scoped from the README-level summary only.
- [ ] Decide each row above as *build*, *fold into an existing phase*, or *drop*, before writing
      code. Recommendation: build dual-execution equivalence and the delta catalog; fold the
      architecture-critic pass into `/sparkle:design`; treat the
      read-only zone and pilot-first as small and optional.
- [ ] Sequencing: after Phase 60 (the type) and Phase 63's characterization pass (the mechanism);
      the delta catalog also wants Phase 82's `--anchors` mode.
- [ ] Ship each accepted row separately: `reference-guard.sh`, `bash tests/run.sh`, changelog,
      minor bump.

**Open.**
- [ ] **Where does the behavior contract live?** Options: inside the task file, or as a
      `c4-code` output reused across tasks. The task file is cheaper; the `c4-code` output is
      reusable but leans on a Haiku agent Phase 82 already flags for invented identifiers.
      Marc to rule.

---

## Phase 19 — Story Complete seams 1 and 4: parked

**Parked because** it waits on Phase 18 being used on real work, and its rule promotion waits on Phase 22.

**Pulled forward to sit alongside seam 2 (2026-08-13, Marc) — staged after it has been proven on
real work, same as before the move.** It stays staged directly behind Seam 2, so it moves
with it. **Seam 4's authoring half is blocked
on Phase 22** — do not wire self-reported evidence to a validator.

- [ ] **Seam 1 — context.** Replace Sparkle's curated per-command context loading with a
      universe-traversal pack compiler. Highest value per hour, proves the seam, and the effect is
      measurable immediately in token cost. **Supersedes Phase 11's conditional-loading audit** —
      a derived pack cannot drift from the spec the way a hand-maintained load list does, so do
      Phase 11's measurement first as a baseline, then let this replace the mechanism rather than
      fixing it twice.
- [ ] **Seam 4 — authoring, as a tool call, not an absorption.** Revised 2026-08-08 (Marc):
      `spec-writer-agent` treats Story Complete as **a library of interfaces it calls, not a schema
      it internalizes.** That boundary is what keeps Story Complete "the design layer" (its own
      `docs/PRINCIPLES.md`, Foundational Decision #1) and Sparkle the execution layer that consumes
      it — rather than Sparkle's spec-writer reimplementing narrative-modeling knowledge
      (Propp/Greimas/emotional-arc rules, the full `meta.schema.yaml` surface) it has no business
      owning. Concretely: for an `End-User Feature` task, `spec-writer-agent` calls Story
      Complete's MCP tools (`tools/mcp_server.py`) to author/validate a node and gets back a
      validated reference or a rejection — it does not hand-author JSON front-matter from its own
      understanding of the schema. **Scoped to `End-User Feature` tasks only** — there is no
      narrative shape to `context/canonical-taxonomy.md`'s `AC-VERIFY`/`AC-INTEGRATION` types, and
      Story Complete's own principles disclaim that territory rather than merely not having reached
      it yet. Largest and most invasive of the four seams. Its existing `TAXONOMY_GAP` halt
      survives the change — it just becomes a schema failure the tool call surfaces, rather than a
      self-reported one.
- [ ] **Vocabulary challenge, routed by task type, not a new glossary.** Added 2026-08-23, from a
      review of [mattpocock/skills' `domain-modeling`
      skill](https://github.com/mattpocock/skills/blob/main/skills/engineering/domain-modeling/SKILL.md),
      which actively challenges conflicting terminology mid-conversation rather than only linting
      it after the fact. Sparkle's nearest artifact, the C4 glossary (Phase 16), is generated and
      advisory — it never pushes back on a term as the user is typing it. The tempting move is to
      graft that live-challenge behavior onto `/sparkle:brainstorm` and `/sparkle:spec` against
      Sparkle's own C4 glossary. **That's the wrong target for half of Sparkle's work.** Once this
      seam lands, `spec-writer-agent` calls Story Complete's MCP tools for `End-User Feature`
      tasks and gets back nodes validated against Story Complete's own
      `nsm/meta.domain-vocabulary.yaml` — a versioned, machine-readable glossary with
      `definition`/`usage`/`do_not_confuse_with`/`review_trigger` fields per term, already more
      rigorous than either mattpocock's `CONTEXT.md` convention or Sparkle's own C4 glossary.
      Building a second live-challenge authority against Sparkle's glossary in isolation would
      compete with the "library of interfaces it calls, not a schema it internalizes" boundary
      this phase already commits to. **Route the behavior by task type instead:** for
      `End-User Feature` tasks, the challenge fires against Story Complete's domain-vocabulary via
      the same Seam 4 tool call `spec-writer-agent` already makes; for `NFR/Infrastructure` tasks
      (which Story Complete's own `docs/PRINCIPLES.md` explicitly disclaims), Sparkle's C4
      glossary stays sole authority, and that is the only place a Sparkle-native live-challenge
      discipline is actually warranted. This is also the mechanism, not a separate pass, that
      would surface Phase 30's open question below in real time rather than needing a dedicated
      reconciliation effort.
- [ ] **The Story Complete/C4 vocabulary question, relocated from Phase 30.** Phase 30's own audit
      (Finding 4) flagged and asked that this be recorded here rather than there: whether a C4
      `bounded context` and a Story Complete `arc.` boundary name the same partition or two
      different ones. Unresolved until Seam 4 exists to check it against — tracked here, not as a
      Phase 30 deliverable.
- [ ] **Move the `story-complete-quiz` skill into Sparkle.** It lives in Chronium today. It samples
      ten nodes from a universe, asks the user to predict each one's outcome, and logs every
      mismatch — a spot-check of the universe against the user's own mental model. That is the
      human half of the check Phase 18a's `nsm-validate` gate does mechanically: the validator
      proves the universe is internally valid, the quiz checks it says what the person believes
      it says, and neither can do the other's job. It belongs beside the gate, for any project
      that set `universe_path`. Keep it diagnostic only, as it is now — it never edits universe
      content — and keep its history separate from Test Continuity's numbers
      (`docs/story-complete-integration-design.md` § 7.4 explains why the two stay two metrics).
      Move it once 18a has been used on real work, per the "one seam at a time" rule above.
- [ ] **Later — rule promotion.** A `_learned/` entry with sufficient `evidence_count` graduates
      into a `rule.` node, at which point the validator enforces what was previously a suggestion.
      The most novel mechanism in the combined system, and the best argument for the whole design —
      but it needs a real evidence corpus first, which seams 1 and 4 produce. **Blocked on Phase 22:**
      `evidence_count` is currently incremented by the reflecting agent reporting that a rule it was
      operating under was "relevant." Promoting that to a validator-enforced invariant converts a
      self-report into a hard gate. Fix the signal first. **Observed error signals are a candidate
      fix** — guard failures (the `scripts/*-guard.sh` exit codes), fix-loop ceilings reached
      (`investigation-guard.sh` I9) and survived mutants in the Trust Ledger are exit codes and
      counts rather than an agent's opinion of its own work.
      **Once the signal is fixed, filter promotion with mattpocock's ADR test** ([`domain-modeling`
      SKILL.md](https://github.com/mattpocock/skills/blob/main/skills/engineering/domain-modeling/SKILL.md)):
      offer promotion only when all three hold — hard to reverse, surprising without context, and
      the result of a real trade-off with genuine alternatives. A `_learned/` entry that is easy to
      revert, unsurprising, or has no real alternative it was weighed against doesn't earn
      validator enforcement even with sufficient `evidence_count`; it stays a suggestion. This is
      a filter on top of the outcome-based signal Phase 22 fixes, not a replacement for it — a rule
      can be well-evidenced and still fail this test, and vice versa is not true (a rule failing
      the ADR test with strong evidence is still a candidate for *documentation*, just not for
      *enforcement*).

### Merged from Phase 35 — Glossary adherence as a graph invariant

*Merged 2026-11-03: it needs Seam 1 before it can start.*

- [ ] **Promote canonical terms to nodes** so naming stops being a convention checked at review time and becomes an invariant the validator enforces — the same promotion path Phase 19's rule-promotion describes, applied to vocabulary.
- [ ] **Cross-check the glossary against the spec graph**: a canonical term with no node, or an entity node whose name is not canonical, is a drift signal neither artifact can detect alone.
- [ ] **Feed glossary terms into the INVEST Testable check** — an AC written in non-canonical vocabulary is a weaker signal than one that names the same entities the spec does.

---

## Phase 37 — GitHub Issues integration (one-way, GitHub only): parked

**Parked because** its own bar is that a team asks for it, and it adds a config key.

*(36 is the memory-bank → `.sparkle/` rename — shipped and removed per the ROADMAP/CHANGELOG
convention; see `CHANGELOG.md` 4.0.0, which still cites it by that number three times. This phase
stays unrelated and keeps the next fresh number, including through the 2026-08-13 resequence —
reusing 36 here would collide with an already-published reference.)*

Added 2026-08-12, from Marc directly challenging a standing non-goal in the parallelization
redesign note (since deleted): "Replicate state to Linear/Jira/etc. — plugin territory, not
core". That line was written for the parallelization redesign specifically
(avoid scope creep while fixing merge conflicts), not as a permanent ban — but the caution
behind it still applies and shaped this phase's scope.

**Why this now, and why scoped this narrowly.** Sparkle's whole state model lives in git —
tasks, roadmap, progress are all invisible to anyone who isn't running Claude Code against this
repo. For a team, that is a real adoption gap: a PM or stakeholder reads Jira/Linear/GitHub
Issues, not `.sparkle/tasks/<slug>.md`. But Sparkle just removed GitLab/Bitbucket support (same
CHANGELOG entry as this phase's motivating conversation) for carrying three provider paths that
had never been exercised — and a generic multi-tracker abstraction (Jira **and** Linear **and**
GitHub Issues) would reintroduce that exact defect under a new name, before a single real user
has asked for any of them. **Scoped to GitHub Issues only, one-way (Sparkle → tracker, never
reads edits back).** This is the cheapest version that still closes the visibility gap: `gh` is
already the authenticated CLI Phase 2 committed to, so there is no new provider surface, and
GitHub already does the completion half natively — a PR body containing `Closes #123` auto-closes
the linked issue on merge, which is a platform feature to lean on, not something to rebuild.
Linear, Jira, and two-way sync (reading external edits, comments, or reopens back into Sparkle
state — a real distributed-state problem: webhooks, drift detection, conflict resolution) are
explicitly **out of scope for this phase** — revisit only if a real user on one of those trackers
asks, the same adoption-evidence bar Phase 15 already applies elsewhere.

**Counter-evidence worth citing, added 2026-08-23.** This phase's rationale rejects a generic
multi-tracker abstraction on the strength of the GitLab/Bitbucket removal — three provider paths
that had never been exercised. [mattpocock/skills' `setup-matt-pocock-skills`
pattern](https://github.com/mattpocock/skills/blob/main/skills/engineering/setup-matt-pocock-skills/issue-tracker-github.md)
is a working counter-example of the same shape this phase declined: it supports GitHub, GitLab,
Linear, and local markdown, but avoids per-skill provider logic by resolving everything through
**one indirection pointer** (`docs/agents/issue-tracker.md`, written once by a setup skill) that
every tracker-touching skill reads at runtime — the skills themselves never change, only the
pointer's target does. That doesn't overturn this phase's GitHub-only scoping — the adoption-
evidence bar above still applies, and a pointer file is still a second provider surface to test
even if it's a thin one — but it does mean "a generic abstraction always rots like GitLab support
did" isn't quite the right lesson to draw; the shape that rotted was per-skill provider branching,
not indirection through a single pointer. Worth a citation here so the next person to reconsider
scope starts from this counter-example instead of re-deriving it.

- [ ] **Add an `issue_tracking` config key** to `.sparkle/sparkle-config.md` (`templates/sparkle-config-template.md`), default `none`, alternative `github-issues`. Opt-in per project — this must not fire for every Sparkle user, only ones who choose it, the same pattern `close_strategy` already uses.
- [ ] **Add an `Issue` header field to the task file** (`templates/task-template.md`), alongside the existing `Roadmap`/`Branch` fields — `**Issue**: [github issue #/url or N/A]`.
- [ ] **At task creation (`commands/task.md`, which runs Scout for every request), offer to create or link a GitHub Issue** when `issue_tracking: github-issues` — create via `gh issue create`, or accept an existing issue number/URL from the user. Skip the prompt entirely when `issue_tracking: none` (the default) — no behavior change for anyone who hasn't opted in.
- [ ] **At close (`commands/close.md` / `context/close/merge-and-pr.md`), include `Closes #<issue>` in the generated PR body** when the task has a linked issue, so GitHub's native auto-close does the completion sync — no polling, no webhook, no new failure mode to handle.
- [ ] **Add a doctor check** (`commands/doctor.md`) verifying a task file's `Issue` field, if set, actually resolves (`gh issue view <n>`) — catches a typo'd or deleted issue number the same way existing checks catch other drift, at the same Tier 0 cost as the rest of Phase 2's provider checks.
- [ ] **Explicitly not building**: Linear/Jira support, roadmap-feature-level issues or milestones, two-way sync, comment mirroring, label sync beyond what `context/pr-conventions.md` already provisions. Write these as a `Deferred` note at the top of whatever file ends up owning this, so a later pass doesn't have to re-derive the scoping conversation from scratch.

---

## NFR INVEST criteria — needs a task-native rewrite: parked

**Parked because** it is tied to the Story Complete seams (Phase 19, parked), and its
"Independent" check overlaps what Scout's graph already does with `blocked_by`. Moved here from
§ Blocked, 2026-11-10.

Split 2026-08-08. For `End-User Feature` tasks these criteria would reinvent Story Complete's
shipped INVEST/SPIDR gate (`meta.invest-gate.yaml` v1.1, `meta.spidr-gate.yaml` v1.0), so those
tasks route through Phase 19's Seam 4 tool call instead and Sparkle builds nothing for them. For
`NFR Infrastructure` tasks, which Story Complete's own principles disclaim, the criteria are
legitimate Sparkle-native work, but several assume a `story.`/`scene.` graph those tasks will
never have. **Unblocks when** the `[EUF]`-tagged criteria are rewritten as task-native ones.

Today a task goes from `/sparkle:spec` to `/sparkle:build` with no quality bar on the task itself,
and the spec's phase split follows no named method. [INVEST](https://en.wikipedia.org/wiki/INVEST_(mnemonic))
(Bill Wake, 2003) supplies the bar; [SPIDR](https://www.teamretro.com/guides/agile-estimation-guide/spidr-story-splitting/)
(Mike Cohn) the remedy when it fails.

- [ ] **Independent [Both]** — do two in-flight tasks collide? Check first how much of this
      Scout's graph and `scripts/scout-ready.sh` already answer.
- [ ] **Valuable [EUF]** — an edge exists from the task to a `story.`/`arc.` node, or it doesn't.
      No NFR equivalent drafted yet.
- [ ] **Small [Both, two computations]** — blast radius under a threshold: graph blast radius for
      [EUF] (a Story Complete computation Sparkle calls); files and rules touched for [NFR], not
      yet specified. Scout's context budget is the nearest thing Sparkle has today.
- [ ] **Testable [EUF]** — every AC maps to a `scene.` node carrying assertions. The NFR
      equivalent likely overlaps Phase 8's field-presence checks; check before building.
- [ ] **Estimable [Both]** — blast radius resolvable, no open `TAXONOMY_GAP`.
- [ ] **Negotiable stays Tier 3, both tracks.** There is no artifact to check. Do not mechanise it.
- [ ] Decide the **"Small" threshold and who owns it**, per track.
- [ ] **[EUF] SPIDR from graph structure:** enumerate candidate cuts (**P**aths from scene and
      journey nodes, **I**nterfaces from container boundaries, **D**ata from entity nodes, **R**ules
      from `rule.` nodes; `/sparkle:research` is already the **S**pike), let the model pick the
      seam, re-check INVEST, and record which cut was taken on the task file.

---

## Phase 29 — Domain health at version boundaries: parked

**Parked because** it needs C4 artifacts from a real project.

The system-test altitude of the futures ladder in Phase 5.

**Sparkle already builds the inventory this needs.** The C4 pipeline produces the ontological spine — entities, glossary, bounded contexts, component relationships. What it does not do is stated in its own header (`commands/c4.md:12`): *"This is a documentation phase."* C4 **describes** structure; the c4-verifier checks coverage, drift, and marker integrity — *"is the documentation faithful?"*, never *"is the architecture good?"*

- [ ] **Add an evaluative pass over `.sparkle/c4/*`** — duplication and near-duplication across components, conceptual unbundling candidates, shared-substrate opportunities, capability decomposition, Ubiquitous Language drift. A **consumer of existing artifacts, not a new codebase walker**; the expensive walking is already done and cached by content hash.
- [ ] **Emit markdown into `.sparkle/`**, not HTML. A report Sparkle writes has to be readable by `/sparkle:spec`, diffable in a PR, and greppable — HTML is none of those. (The standalone skill's HTML form stays as-is; that is a human-consumption format and a different product.)
- [ ] **Hang it on the version boundary in `/sparkle:roadmap`.** `.sparkle/roadmap/versions/` already exists, and a domain-health pass at a version boundary produces exactly what the next version's roadmap takes as input — the same relationship 17c has to a single task, two altitudes up.
- [ ] **Feed Phase 16 (glossary teeth) from it.** The glossary-drift half of this analysis is the same question Phase 16 (glossary teeth)'s linter asks; the version-boundary pass is where newly-observed terms get proposed for ratification rather than accumulating as violations.

---

## Phase 66 — SPACE-native measurement: the human is the bottleneck, not the pipeline: parked

**Parked because** a halt (clean-tree, `gh` missing) leaves no record yet, so there is nothing for a ledger to count.

Added 2026-09-08, from testing *Accelerate*'s four keys (DORA: deployment frequency, lead time
for changes, change failure rate, MTTR) against Sparkle's own design. Marc's framing:
*Accelerate* predates generative AI — its four keys are a pipeline-throughput-and-stability
proxy built for an era where a human wrote every line, so Activity (output volume) and
Performance (what actually matters) moved together almost by construction. Once agents absorb
the mechanical throughput, that coupling breaks, and DORA's proxy stops pointing at the actual
constraint. **SPACE** (Forsgren, Storey et al. — the DORA research group's own successor
framework) is the better fit: it explicitly adds Satisfaction/well-being and Efficiency/Flow
alongside Activity and Performance, and insists Satisfaction can't be inferred from system
telemetry — it has to be asked.

This is not a new bet for Sparkle so much as a name for one it already made. § Dropped's
*Unattended-mode hardening* entry preserves the original 2026-08-08 note verbatim: *"the
default operating assumption going forward is a human in the loop, not unattended
autonomy."* Sparkle already spends real design effort protecting that human's attention —
progressive context loading, subagent delegation to keep the parent context clean, "One
Prologue, Not Fifteen," synchronous dispatch discipline, the plan view — all of it
Efficiency/Flow work, done without ever naming it that or measuring whether it holds. This
phase gives the existing bet an instrument.

- [ ] **A human-load ledger, sibling to `scripts/futures-ledger.sh`.** Count mandatory human
      touchpoints per task — clean-tree gate halts (`context/preflight.md`), the
      `gh`-missing/unauthenticated halt (`context/branch-routing.md`), `AskUserQuestion`
      confirmations (`commands/build.md`), guard FAILs that require manual resolution. Roughly
      ten context files already name these halt points individually; none of them counts them.
      Append one reading per closed task, with the same append-only / threshold-not-severity
      shape as the futures ledger (Phase 5). Two of the sources are already on record in the
      task file: the `## Trust Ledger`'s `phase_gate` entries (each one a human answer) and the
      `## Guard & Recovery Log` (`commands/build.md` § Guard & Recovery Log). The halts are not:
      a clean-tree or `gh` halt leaves no record today, so each needs one before a script can
      count it. This is the direct Efficiency/Flow instrument: it catches a task that is
      technically fast but keeps pulling the human back in at bad moments, which no DORA-shaped
      metric can see.
- [ ] **A satisfaction pulse, landed with its reader.** SPACE's own point is that Satisfaction
      can't be inferred from logs; it has to be asked — a 1-5 rating plus free text, "did this
      feel like flow or overhead, and where". The capture asked exactly that from 12.0.0
      (`context/verify/capture.md`), but nothing read the answer, so 19.23.0 removed the
      question rather than ask the human for a number on every task that went nowhere
      (`docs/guiding-principles.md` Lens 6, Close). Bring it back only with what reads it: a
      script that collects the answers across close-outs, so a recurring complaint becomes a
      roadmap item, beside the human-load ledger above. The reflection's agent-graded ecosystem
      rating, which Phase 55 once planned to aggregate the same way, went in the same release;
      what Sparkle did on a task is now listed from records by `scripts/sparkle-findings.sh`
      (Phase 55), which is the record half of this and not a substitute for asking.
- [ ] **Don't let Activity stand in for Performance on the agent side either.** Standards Agent
      and Adversarial Verifier findings are Activity (agent output) Sparkle currently treats as
      self-evidently good. Track the ratio of findings that resolve automatically against
      findings that require human triage, per task — a high triage ratio means the agents are
      generating review burden, not removing it, a distinction DORA has no vocabulary for.

No dependency on Phase 14's harness — the ledger item reads git/task-file history the same way
Phase 5 and Phase 22's "git archaeology" already do, and the pulse is one question plus the
script that reads it. Independent of Phase 22 and Phase 55's own items.

Product framing: Sparkle's own stated bet is that the human, not the pipeline, is the scarce
resource. DORA measures the pipeline. This phase measures the thing Sparkle actually claims to
be optimizing.

---

## Phase 72 — The Dreaming Pass: consolidation beyond `_learned/`: parked

**Parked because** its spike has no target project yet: no project has run Sparkle long enough.

Added 2026-09-11, sketch only — design in `docs/learner-loop-design.md` § 9. Surfaced while
reviewing Phase 71: asked whether Sparkle has any existing mechanism to refresh Memory or search
it for redundant, incomplete, or misleading content, the answer turned out to be narrow and
scattered — `/sparkle:ignite`'s Sparkle Refresh (`context/ignite/refresh.md`) catches the four canonical files drifting from the
**codebase**, but nothing catches them drifting from **each other**. The one place this pattern
already works well is `commands/close.md` § Rule extraction (merge/expire/prune/promote for
`agent-rules/_learned/`, just hardened against treating low recurrence as low importance) — and it
works there for structural reasons (one writer, a bounded corpus with computable overlap,
retirement-not-deletion by default) that don't hold for free-prose Memory written by half a dozen
different commands.

**Needs a spike before it's more than a sketch** — unlike Phase 71's SBOM piece, "does two files'
prose actually agree" isn't mechanically checkable the way a package manifest diff is, and an
over-firing detector is worse than none (trains the human to ignore the report).

- [ ] **Spike first.** Phase 88 is shrinking `_learned/`, which argues against a cross-file prose
      reader, so the spike should also ask whether the idea is worth its surface. Run one
      read-across pass, by hand, on a real, mature project, and check
      whether it surfaces anything genuinely true and non-obvious before committing to a mechanism
      (`docs/learner-loop-design.md` § 9.5; Phase 81's fog-of-war item takes the same
      posture on its own open question).
      **Attempted 2026-09-11, blocked — no target exists yet.** Checked every sibling project
      under `~/projects` (Chronium named in the design as the likely candidate, plus every other
      local project) for a `.sparkle/` directory — on any branch or worktree, and on Chronium's
      remote where fetchable — that would hold a real, mature project to read across. None
      exists: this repo isn't dogfooded on itself (`CLAUDE.md` says so), and no other local
      project has run `/sparkle:ignite` and accumulated real Memory content yet. Sparkle itself has
      no `.sparkle/` for the same reason. The spike stays blocked, not designed around — per the
      instruction that prompted this check, a blocked spike is reported as such rather than
      simulated. Re-attempt once a project has genuinely run Sparkle for a while.
- [ ] **If the spike holds up, fold detection into `/sparkle:ignite`'s Sparkle Refresh** as a new R4
      agent reading the four canonical files together rather than one at a time, on the same
      re-run cadence as Phase 71's SBOM diff — one clock for Memory freshness, not two (§ 9.4).
- [ ] **Report-only, human confirms, `high-stakes` exemption carries over** from the just-hardened
      `commands/close.md` § Expire Stale Bullets — nothing here auto-edits, and nothing security-
      or data-integrity-relevant gets silently proposed for removal (§ 9.4).
- [ ] **Resolve before building**: reliability of a semantic prose read, refresh-cadence cost,
      whether scope extends past the four canonical files to `tasks/`/`design/`/`research/`, and
      where a declined-or-pending proposal lives between runs (§ 9.5).

---

## Finished phases

One line each, in number order. What each changed is in `CHANGELOG.md` under the versions named.
Old names in these lines (the workflow graph, the orchestrator, `/sparkle:ship`) are history.

---

## Phase 1b — The PR body as a reviewed artifact: done (2026-08-12 to 2026-08-16)

`context/pr-conventions.md`'s `Intent` → `Story` → `Verification` body, `.github/pull_request_template.md`, `scripts/pr-body-guard.sh` (run in CI and by `/sparkle:close`) and Lens 4. Its two leftovers moved on 2026-11-10: `Where it deviated` built from the task file to Phase 77, reviewer corrections as evidence to Phase 22. See `CHANGELOG.md`.

---

## Phase 2 — Deterministic guardrails: make the invariants fail closed: done (4.1.0 to 4.18.0, 2026-08-12 to 2026-08-16)

The invariants fail closed in scripts and hooks, including the PR-title shell injection; the characterization check moved to Phase 63 by way of Phase 25. See `CHANGELOG.md`.

---

## Phase 3 — Register the agents and bound their tools: done (4.7.0 to 7.4.0, 2026-08-15 to 2026-09-09)

Every agent is registered with a bounded tool grant, checked by `scripts/agent-registry-guard.sh`. See `CHANGELOG.md`.

---

## Phase 4 — Broken paths and stale references: done (4.8.0, 2026-08-15)

`scripts/reference-guard.sh` checks that every path the plugin's prose points at exists, `skills/` included. See `CHANGELOG.md`.

---

## Phase 5 — The futures ledger: done (4.9.0 to 4.19.0, 2026-08-15 to 2026-08-16)

`scripts/futures-ledger.sh` appends one structural reading per finished task. See `CHANGELOG.md`.

---

## Phase 6 — Workflow graph I — schema, validator, and a derived `/sparkle:go`: done (4.10.0 to 4.11.0, 2026-08-15)

Built the workflow graph and a derived `/sparkle:go`. Phase 97 (11.0.0) later removed the graph. See `CHANGELOG.md`.

---

## Phase 7 — Workflow graph II — the `entry` lane and commands as entry points: done (4.10.0 to 5.0.0, 2026-08-15 to 2026-08-26)

Moved the prologue every command repeated into one place, now `context/preflight.md`. Phase 97 (11.0.0) later removed its graph lane. See `CHANGELOG.md`.

---

## Phase 8 — The taxonomy linter as code: done (4.9.0 to 4.13.0, 2026-08-15 to 2026-08-16)

`scripts/taxonomy-lint.sh` checks a task file against the closed sets, as code rather than a model reading rules. See `CHANGELOG.md`.

---

## Phase 9 — The Iron Law fix loop: done (4.15.0 to 4.17.0, 2026-08-16)

A fix needs a root cause and the observation that would falsify it (`context/iron-law.md`), checked by `scripts/investigation-guard.sh`. See `CHANGELOG.md`.

---

## Phase 10 — Structural feedback in `/sparkle:reflect`: done (4.9.0 to 7.4.0, 2026-08-15 to 2026-09-09)

`/sparkle:reflect`'s structural observations reach the roadmap instead of going nowhere. See `CHANGELOG.md`.

---

## Phase 12 — Permission posture: keep the deny list, drop the allow list: done (2026-08-17)

`/sparkle:ignite` writes only the 7-entry deny list; the allow list and `dev-tool-permissions.md` are gone, and the deny list and deep-merge mechanics stay. Its one leftover, re-checking other "already aligned" entries, had no finish line and was dropped 2026-11-10. See `CHANGELOG.md`.

---

## Phase 13 — Test the shipped executable surface: done (tests only, 2026-08-18 to 2026-10-29)

The shell and Python Sparkle ships are tested under `tests/` (`bash tests/run.sh`, pytest in `tests/python/`); the last gap, `templates/claude_telemetry.py`, is covered by `tests/python/test_claude_telemetry_peak.py` and `test_claude_telemetry_usage.py`. See `CHANGELOG.md`.

---

## Phase 16 — Glossary teeth: done (4.24.0 to 4.26.1, 2026-08-18 to 2026-08-24)

`scripts/glossary-lint.sh`, `scripts/glossary-hash.sh` and the `glossary_enforcement` config key. See `CHANGELOG.md`.

---

## Phase 20 — Workflow graph III — the `make` lane and loops-as-declarations: done (4.25.0, 2026-08-18)

Modelled the build's loops in the graph and tightened fix budgets; the budgets and `investigation-guard.sh`'s same-failure check remain, the graph was removed by Phase 97. See `CHANGELOG.md`.

---

## Phase 24 — Workflow graph IV — remaining lanes: done (4.26.0 to 6.0.0, 2026-08-18 to 2026-08-26)

Finished the graph's lanes and renamed `/sparkle:archive` to `/sparkle:ship` (now `/sparkle:close`). Phase 97 later removed the graph. See `CHANGELOG.md`.

---

## Phase 26 — Prose polish: done (4.26.0 to 4.26.2, 2026-08-18 to 2026-08-24)

Mechanical prose passes, then Lens 5's read over `agents/`, `context/` and `templates/`; all 43 findings fixed. See `CHANGELOG.md`.

---

## Phase 32 — The journey template: done (4.26.1, 2026-08-24)

`templates/journey-template.md` restored the one human-written input to the browser check. See `CHANGELOG.md`.

---

## Phase 34 — Vendor neutrality: name the seams, route the literals, declare the trades: done (2026-08-23)

The Claude Code seams are named (`CLAUDE.md` § Claude Code Coupling, `context/subagent-dispatch.md`, `context/model-selection-strategy.md`, `context/cacheable-prompt-layout.md`), and `AGENTS.md` was removed on purpose (2026-08-20): Sparkle commits to one host and names the seams rather than abstracting them. Its one leftover, auditing skills once they grow past one file, is a condition, not work, and was dropped 2026-11-10. See `CHANGELOG.md`.

---

## Phase 44 — Agent-facing prose craft (Lens 5) and its lens for Phase 26's remaining shards: done (4.26.2, 2026-08-24)

Lens 5, agent-facing prose craft, added to `docs/guiding-principles.md` and used for Phase 26's read. See `CHANGELOG.md`.

---

## Phase 47 — Diagnosing-bugs: a loop-construction catalog for the Iron Law: done (7.5.0, 2026-09-10)

The reproduction-loop menu and the intermittent and timing routes, in `context/iron-law/reproduction-catalog.md`. See `CHANGELOG.md`.

---

## Phase 52 — Lane-mirrored command structure: done (5.0.0 to 17.0.3, 2026-08-26 to 2026-11-03)

`/sparkle:auto-build` was cut, the commands merged, and `creative` and `spike` renamed to `design` and
`research` (5.0.0 to 6.0.0). `scripts/agent-registry-guard.sh` fails on an agent file in a subfolder
of `agents/` (17.0.3). Of the other leftovers, the auto-build condition and the `skills/`-layout test
went to § Dropped and the task-file `creative` rename to Phase 65 (2026-11-03, Marc), which queued it as Phase 102. See
`CHANGELOG.md`.

---

## Phase 54 — Bug-hunt remediation: done (6.0.4, 2026-09-01 to 2026-11-03)

The 2026-08-28 sweep's 30 defects and 25 Windows failures (6.0.4) are fixed, its cases sit
beside their siblings in `tests/`, and CI runs a `shellcheck` gate; see `CHANGELOG.md`.
Running the suite on Windows in CI moved to Phase 104, which added a Windows job. **For the next hunt:** three of this
one's proposed fixes were wrong, each checked against its defect but not against the tests
around it, so treat a proposed fix as a hypothesis. The sweep did not cover
`scripts/lib/*.awk`, `templates/claude_transcript_to_md.py`, `taxonomy-lint.sh`'s rule bodies,
`glossary-lint.sh` or the `commands/`/`agents/` prose, and mutation testing scoped to
`benchmark/` is the best place to start.

---

## Phase 61 — Split the code reviewer: a standards agent and an adversarial verifier: done (7.2.0, 2026-09-07)

The code reviewer became `build-standards-agent` (Step 8a) and `build-adversarial-verifier-agent` (Step 8b). See `CHANGELOG.md`.

---

## Phase 62 — The trust package: make the human gate cheap: done (7.2.0 to 7.3.0, 2026-09-07)

The trust package: the human gate's evidence assembled into the PR body (`context/close/trust-package.md`). See `CHANGELOG.md`.

---

## Phase 65 — Vocabulary audit: done (docs only, 2026-11-03)

Every Sparkle-coined term was put to one test, *does industry already have a word for this?* (Marc, 2026-11-03). The renames it approved are Phases 102 and 103. The rejects, not to be brought back: *spike card*, *spike artifact*, *creative phase*, *Memory* (for `.sparkle/`), *archive* (for closing a task), *entry lane*, *metadata lane*, *term pack*. Documenting the terms it kept (Phase 51) was dropped 2026-11-10. See `CHANGELOG.md` 18.0.0.
---

## Phase 67 — "UAT" is a misnomer: rename the lane to `e2e`, unify finding severity: done (8.0.0 to 8.0.1, 2026-09-12)

`uat` renamed to `e2e` across commands, agents, config and reports, with one finding-severity scale. See `CHANGELOG.md`.

---

## Phase 85 — Bug-hunt: BUG-42 pinned as not a bug: done (tests only, 2026-11-03)

Its one open note was never a bug: the hook quotes the plugin root, so a glob character in it
matches literally. Three cases and a mutant table now prove it. See `CHANGELOG.md`.

---

## Phase 86 — Bug-hunt: done (9.1.5, 2026-09-27)

27 defects fixed and 10 enhancements shipped in one PR (#153), every fix mutation-checked
(68 mutants, 68 killed; 9.1.6 added four for its follow-ups, all killed —
now `tests/mutants/phase86.tsv`, see `tests/README.md`). What
changed is in `CHANGELOG.md` 9.1.5; the calls made and how each was
settled are in `CHANGELOG.md` 9.1.5 and 9.1.6.

---

## Phase 89 — Scout: read the code, split the request into a graph of session-sized tasks, and delete the levels: done (9.3.1 to 16.3.1, 2026-10-23 to 2026-11-02)

Scout splits each request into a graph of session-sized tasks with measured budgets, and the complexity levels are gone. See `CHANGELOG.md`.

---

## Phase 93 — After the PR: a failing check shows in the plan view, with a capped repair: done (19.26.0, 2026-11-08)

The plan view shows `checks:` and `/sparkle:go` offers `/sparkle:task <slug> --ci-repair`: Step 7's fix loop on the failing log, three attempts per PR counted in git. See `CHANGELOG.md` and `docs/quality-programme-design.md` § 58.

---

## Phase 96 — Run the build orchestrator once, then fold the agents that buy nothing: done (16.5.0, 2026-11-03)

E1a measured the orchestrator (9.3.5), the four folds shipped (16.3.3 to 16.4.0), C6 became per
phase and `/sparkle:spec` reads the research handoff (16.5.0). The unclear seven were measured
where a Hello World run can measure them; the rest moved to Phase 27. Results in CHANGELOG.md.

---

## Phase 97 — Track the plan, not the run: done (11.0.0, 2026-10-30)

Removed the workflow graph, its ledger, node ids, validators and transition hook; where a task stands
is read from git by `scripts/scout-ready.sh`. Several design records still cite it by number. See
`CHANGELOG.md`.

---

## Phase 100 — Scout justifies the steps a task skips: done (15.1.0, 2026-11-01)

"Fast" and "full" are gone as names for kinds of task. Each task in Scout's graph lists the steps it
keeps and the steps it drops with a reason, `scripts/scout-graph-check.sh` gates that, and the steps
a task keeps decide where it starts and what runs. What changed, slice by slice, and the calls made
(D1–D4, including what "silent" means) are in `CHANGELOG.md` 13.0.0 to 15.1.0.

---

## Phase 101 — Four stages: spec, build, verify, close: done (12.0.0 to 16.0.0, 2026-10-31 to 2026-11-01; Hello World re-recorded 2026-11-09)

`/sparkle:plan` became `/sparkle:spec`, `/sparkle:ship` became `/sparkle:close`, `/sparkle:verify` is a
required stage that runs the real thing the way a user would, and learning is captured at verify and
close, with `/sparkle:reflect` an optional deeper look. The Hello World fixture's wording moved to
"one task that drops `spec`" and its baseline was re-recorded for the new sequence
(`benchmark/baselines/hello-world-19.28.0.json`). See `CHANGELOG.md`.

---

## Phase 102 — `creative` → `design`, `archive_strategy` → `close_strategy`: done (18.0.0, 2026-11-03)

The task-file `creative` names and the `.sparkle/creative/` directory are now *design*, and the
config key is `close_strategy`. See `CHANGELOG.md` 18.0.0.

---

## Phase 103 — Rename Sparkle's internal leftovers: done (18.1.0, 2026-11-03)

*Memory*, *entry lane*, *metadata lane*, *term pack* and *archive* as a verb are gone from the
plugin: `context/sparkle-manifest.md`, `context/ignite/refresh.md`, `context/preflight.md`, probe
key `sparkle_exists`. See `CHANGELOG.md` 18.1.0.

---

## Phase 104 — Windows in CI: done (CI only, 2026-11-07 to 2026-11-08)

`.github/workflows/tests-windows.yml` runs the harness, every hook test file, the files that broke
on Windows before and pytest on every PR, and the whole suite in four shards by hand. Its first
subset runs and its first full run all passed; see `CHANGELOG.md` 19.23.0 and 19.24.0.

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

## Deferred

- **Mapping an entire AI session into Jira via pre/post-tool hooks.** Added 2026-08-23, from a Marc-pasted proposal. Pre-tool hooks would log stated intent and tool parameters (creating a session ticket/epic on first use); post-tool hooks would log raw output, diffs, and state transitions back onto that ticket — turning a session into an auditable "digital coworker" run rather than a transcript nobody reads. Real use cases: turnkey ticket-assigned autonomous fixes, HITL handoff when a session hits a blocker, auto-spun tech-debt child tickets from noted shortcuts, and compliance audit trails for regulated codebases. This is strictly larger than what Phase 37 deliberately scoped out — Phase 37 is one-way, GitHub Issues only, no comment mirroring; this is two-way, per-tool-call, and Jira-specific. It inherits Phase 37's real risks and adds new ones: naive per-tool-call API writes hit Atlassian rate limits and shred ticket legibility (needs local buffering + debounced/milestone sync, not a call per hook), Jira IDs/schemas must stay hook-side and never enter the model's context (token cost, and the model doesn't need them), transcripts can carry secrets/PII into a permanent PM-tool history, and a stuck agent looping on tool failures turns into a ghost-ticket cost multiplier without its own circuit breaker (see Phase 43). Assess only under the same bar Phase 37 sets for Jira/Linear: a real user on that tracker asks for it, not before.
- **Whether standard Claude Code session logs contain enough data for engineering-ROI metrics.** Added 2026-08-23, from a Marc-pasted proposal. The local JSONL session logs (`~/.claude/projects/...`) are complete for LLM/pipeline telemetry — per-turn token breakdown, cache hit/compaction trajectory, raw tool and MCP calls, retry loops, timestamps — which is exactly what Phase 22 (outcome-based evidence) already leans on for grounding Sparkle's own gates. They are silent on everything outside the model's own turn: human active vs. idle time, whether generated code was actually merged or rejected (Phase 22's "post-merge git archaeology" item is one deliberately cheap proxy for this), centralized/cloud-provider billing when run via Bedrock or Vertex, and any mapping from tokens spent to a Jira/Linear ticket or story point. Closing that gap needs Git/CI webhooks correlating commit SHAs to session IDs and ticket IDs threaded through externally (env var or commit trailer) — not a session-log change. Worth assessing once Phase 22 lands, to check whether its outcome plumbing already covers the PR-impact half of this, or if the remaining half (human active time, cross-cloud billing, ticket-token mapping) is worth its own phase.

---

## Audit baseline — what came back clean

Recording this so the same ground isn't re-covered. The prompt surface is **free of the classic dated-prompt patterns**: no `think step by step`, no `<scratchpad>` instructions, no assistant-turn prefills, no `budget_tokens`, no `temperature`/`top_p`/`top_k`, no deprecated `output_format`. Pressure language is moderate for a 32,000-line surface (24 `CRITICAL`, 174 `MUST`) and not the headline problem.

`context/model-selection-strategy.md` refers to tiers (Haiku / Sonnet / Opus) rather than pinned model IDs, so it did not rot across the 4.x → 5 transition. Keep that convention.

The real findings are about **fit to the current models**, not legacy cruft.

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
