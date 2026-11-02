# Agent fold — which subagents to fold into the main agent, and in what order

**Status**: Recommendation approved 2026-11-02 (Marc), fold 3 included. Not built: nothing in
`agents/`, `commands/`, `context/` or `scripts/` was changed to write this.
**Date**: 2026-11-02
**Roadmap**: `ROADMAP.md` Phase 52 (the open item "make `scripts/agent-registry-guard.sh`
recursive", deferred until this is settled), Phase 96 (the open item "decide whether to drop the
fold phase"), Phase 27 (roster audit), Phase 61 (the reviewer split).
**Decision driver**: Marc expects to fold subagents into the main agent. If that happens, the
roster shrinks and the recursive guard may be wasted work. This record decides the direction first.

---

## 1. The answer in one picture

Fold the **middle layer** of the build path. Keep every agent that does the work, checks the work,
or reads something big.

```mermaid
flowchart LR
  subgraph Today["/sparkle:build today (3 levels)"]
    S1[Session<br/>Opus, ~2 turns] --> O[build-orchestrator<br/>Sonnet]
    O --> G[git-setup<br/>Haiku]
    O --> T1[tdd<br/>Sonnet]
    O --> B[batch-test<br/>Sonnet]
    O --> V1[verifier<br/>Haiku]
    O --> St1[standards<br/>Sonnet]
    O --> A1[adversarial<br/>Opus]
    O --> D1[documentation<br/>Haiku]
  end
  subgraph After["/sparkle:build after (2 levels) = the shape /sparkle:task already has"]
    S2[Session runs the steps<br/>+ worktree-setup.sh] --> T2[tdd<br/>+ affected tests]
    S2 --> V2[verifier]
    S2 --> St2[standards]
    S2 --> A2[adversarial]
    S2 -.unclear.-> D2[documentation]
  end
```

The four agents on the right are the four `scripts/commit-guard.sh` C6 demands a dispatch for
(`scripts/commit-guard.sh:172`). They all stay, so the proof chain is untouched. The no-spec path
of `/sparkle:task` already runs exactly this shape: the main session dispatches the same four
build agents, with no orchestrator and no batch-test agent (`context/task-quality-steps.md:8-13`,
`:30-36`). Folding the build path makes one orchestration shape out of two.

---

## 2. What a subagent can buy

Five things, plus one Sparkle adds on top. What Claude Code guarantees about each is linked.

| Buys | What it means | Claude Code guarantee |
|---|---|---|
| **Tier** | Runs on a cheaper (or stronger) model than the session | An agent's `model` field picks its model; omitted, it falls back to the main conversation's model ([sub-agents § Choose a model](https://code.claude.com/docs/en/sub-agents#choose-a-model)). A command or skill can set `model:` too, but "the override applies for the rest of the current turn" ([skills § Frontmatter reference](https://code.claude.com/docs/en/slash-commands)), and switching model loses the warm cache, "because caches are kept per model" (`context/model-map.md:48`). So **inline work cannot cheaply keep a lower tier.** |
| **Isolation** | Verbose reading (test logs, web pages, whole directories) stays out of the parent | "Each subagent starts with a fresh, isolated context window" and "returns only the summary" ([sub-agents § What loads at startup](https://code.claude.com/docs/en/sub-agents#what-loads-at-startup)) |
| **Tool limit** | The agent physically cannot use a tool it was not given | `tools` is an allowlist; omitted, the agent "inherits every tool" ([§ Restrict which tools](https://code.claude.com/docs/en/sub-agents#restrict-which-tools-a-subagent-can-use)). A skill's `allowed-tools` does **not** restrict; its `disallowed-tools` does, but "the restriction clears when you send your next message" ([skills § Pre-approve tools](https://code.claude.com/docs/en/slash-commands)) |
| **Independence** | The checker did not write the code and does not carry the author's reasoning | Follows from isolation: the agent sees only its prompt and what it reads |
| **Parallelism** | Several run at once | "spawn multiple subagents to work simultaneously" ([§ Run parallel research](https://code.claude.com/docs/en/sub-agents#run-parallel-research)). That several *foreground* calls in one message run at once is **not stated** on that page; Sparkle relies on it (`context/subagent-dispatch.md:71-73`) |
| **Proof** (Sparkle's) | A dispatch is something a hook saw, so a script can demand it | PostToolUse hooks "fire for the subagent's tool calls the same way they do in the main conversation" ([§ Define hooks for subagents](https://code.claude.com/docs/en/sub-agents#define-hooks-for-subagents)); `hooks/dispatch-record.sh` logs each `Agent` call; C6 reads the log |

Claude Code's own rule of thumb points the same way as this record: use the main conversation when
"multiple phases share significant context", use a subagent for "verbose output", "tool
restrictions", or self-contained work ([§ Choose between subagents and main conversation](https://code.claude.com/docs/en/sub-agents#choose-between-subagents-and-main-conversation)).

**An agent that buys none of these is a fold candidate.** Tier is judged against an Opus session,
because no command pins its own model (`context/model-selection-strategy.md:62-64`) and the
benchmark's main loop runs on Opus 5.5 (`docs/orchestrator-cost-findings.md:145`). Opus costs 2×
Sonnet and Haiku is 20× cheaper than Sonnet on short prompts (`context/model-selection-strategy.md:336-343`).

---

## 3. Per-agent table (39 agents, grouped by capability shape)

Legend: **✓** buys it · **–** does not · **=** same model as an Opus session, so it buys a tier only
when the session is not Opus · **C6** = commit-guard demands this agent's dispatch.
Shapes and models are from `bash scripts/agent-registry-guard.sh --map` and each file's frontmatter.

| Shape | Agent | Model / effort | Tier | Isolation | Tool limit | Independence | Parallel | C6 | Verdict |
|---|---|---|---|---|---|---|---|---|---|
| walk | e2e-walker-agent | sonnet | ✓ | ✓ browser pages | ✓ no Bash/Edit | ✓ tests the app, not the code | ✓ per persona (`context/verify/e2e.md:237-238`) | – | **Stay** |
| walk | ux-walker-agent | sonnet | ✓ | ✓ | ✓ | – | – | – | **Stay** |
| extract | c4-code-agent | haiku | ✓ | ✓ a whole directory | ✓ no Bash | – | ✓ batches of 5 (`commands/c4.md:276-279`) | – | **Stay** |
| extract | research-academic-research | sonnet / medium | ✓ | ✓ web pages | ✓ no Bash/Edit | – | ✓ 5 lanes, one message (`commands/research.md:262`) | – | **Stay** |
| extract | research-docs | sonnet / medium | ✓ | ✓ | ✓ | – | ✓ | – | **Stay** |
| extract | research-oss-production | sonnet / medium | ✓ | ✓ | ✓ | – | ✓ | – | **Stay** |
| extract | research-practitioner-discourse | sonnet / medium | ✓ | ✓ | ✓ | – | ✓ | – | **Stay** |
| extract | research-codebase | sonnet / medium | ✓ | ✓ | ✓ no Edit | – | ✓ | – | **Stay** |
| extract | research-deep-research-agent | sonnet / high | ✓ | ✓ | ✓ | – | not checked | – | **Stay** |
| extract | scout-agent | opus / medium | = | ✓ traces many files, returns a proposal | ✓ read-only | partial: scripts measure, a human approves | – | – | **Stay** |
| aggregate | c4-component-agent | sonnet | ✓ | ✓ | ✓ no Bash | – | ✓ per component | – | **Stay** |
| aggregate | c4-container-agent | sonnet | ✓ | ✓ | ✓ | – | ✓ per container | – | **Stay** |
| aggregate | c4-context-agent | sonnet | ✓ | ✓ | ✓ | – | – | – | **Stay** |
| aggregate | c4-entity-aggregator-agent | haiku | ✓ | ✓ | ✓ | – | – | – | **Stay** |
| aggregate | c4-glossary-aggregator-agent | haiku | ✓ | ✓ | ✓ | – | – | – | **Stay** |
| aggregate | e2e-synthesizer-agent | sonnet | ✓ | ✓ every walker file | ✓ | ✓ grades findings it did not make | – | – | **Stay** |
| aggregate | research-synthesis-agent | opus / high | = | ✓ every brief | ✓ | – | – | – | **Stay** |
| author | design-algorithm-agent | opus / high | = | weak | ✓ no Bash/Edit | – | ✓ may run together (`commands/design.md:158-159`) | – | **Unclear** |
| author | design-architecture-agent | opus / high | = | weak | ✓ | – | ✓ | – | **Unclear** |
| author | design-uiux-agent | sonnet / medium | ✓ | weak | ✓ | – | ✓ | – | **Unclear** |
| author | design-user-journey-agent | opus / high | = | weak | ✓ no Bash | – | runs first | – | **Unclear** |
| author | e2e-spec-writer-agent | haiku | ✓ | ✓ walker telemetry | ✓ | – | – | – | **Stay** |
| author | reflection-agent | sonnet / medium | ✓ | partial: reads a lot, but nothing follows it in that session | – full grant | – | – | – | **Unclear** |
| author | research-framing-agent | sonnet / medium | ✓ | ✓ web | ✓ no Bash/Edit | – | – | – | **Stay** |
| author | research-planning-handoff | sonnet / medium | small | – reads one file the session just wrote | ✓ | – | – | – | **Fold** |
| author | spec-writer-agent | opus / high | = | partial | ✓ no Edit | – | – | – | **Unclear** |
| verify | build-standards-agent | sonnet / low | ✓ | partial: diff + checklists | ✓ read-only | ✓ | – | **C6** | **Stay** |
| verify | build-verifier-agent | haiku | ✓ | ✓ test, build and lint logs | ✓ read-only | n/a (run and report) | – | **C6** | **Stay** |
| verify | c4-verifier-agent | haiku | ✓ | ✓ | ✓ no Edit | ✓ independent re-walk | – | – | **Stay** |
| verify | research-adversarial-agent | opus / high | = | partial | ✓ | ✓ | ✓ up to 3, one message (`commands/research.md:356`) | – | **Stay** |
| verify | research-first-principles-review | opus / high | = | partial | ✓ | ✓ | – | – | **Stay** |
| mutate | build-adversarial-verifier-agent | opus / high | = | ✓ mutation output, 13 turns in E1a | – full grant | ✓ | – | **C6** | **Stay** |
| mutate | build-tdd-agent | task's (sonnet / medium start) | ✓ | ✓ the bulk of the tokens | – full grant | n/a (it is the author) | – | **C6** | **Stay** |
| mutate | build-batch-test-agent | sonnet / medium | – same as the TDD agent it folds into | – re-runs tests the TDD agent already took to green | – full grant | – it fixes code, like the author | ✓ but only for disjoint batches | – | **Fold** into TDD |
| mutate | build-git-setup-agent | haiku | ✓ but on 1-2 turns | – | ✓ no Write | – | – | – | **Fold** into a script call |
| mutate | build-documentation-agent | haiku | ✓ | – re-reads a phase the TDD agent already held | – full grant | – | – | – | **Unclear** |
| mutate | c4-annotator-agent | haiku | ✓ | partial | ✓ Read/Edit only | – | – | – | **Stay** |
| mutate | c4-backlink-agent | haiku | ✓ | ✓ touches every doc | ✓ | – | – | – | **Stay** |
| orchestrate | build-orchestrator-agent | sonnet / medium | ✓ but 14.9% of the run | ✓ fresh context per phase | needs `Task` | – | – | – (C6 demands its workers, not it) | **Fold** into `commands/build.md`, gated by a run pair |

**Counts: 28 stay · 4 fold · 7 unclear.**

Notes on rows where the reason is not obvious:

- **build-batch-test-agent.** Step 6 runs the affected tests again after the TDD agent took them
  to green, and Step 7's verifier runs the full suite after that. In the only build-path run on
  record (E1a) it was never dispatched, and the ledger still recorded `batch_green`
  (`ROADMAP.md:4994-4996`). The no-spec path does without it: "affected tests | none | One run
  after the TDD agent" (`context/task-quality-steps.md:33`). It runs at the same tier the TDD agent
  does, so folding into the TDD agent loses no tier.
- **build-git-setup-agent.** Its whole job is to call `scripts/worktree-setup.sh`
  (`agents/build-git-setup-agent.md:143-152`). The orchestrator already confirms an existing
  worktree inline and only dispatches this agent to create one
  (`context/model-selection-strategy.md:224-226`). A 320-line prompt and a cold start for one
  script call.
- **build-orchestrator-agent.** It buys a cheaper tier and a fresh context per phase. E1a measured
  its share at 14.9% of the run and 11 turns, under both thresholds of the rule that says
  "folding it into `/sparkle:build` buys little" (`docs/orchestrator-cost-findings.md:158-161`).
  "Buys little" cuts both ways: folding it also **costs** little (§ 6). The case for folding is
  surface, not money: 753 lines, a nesting level, the `DECISION_NEEDED` relay
  (`agents/build-orchestrator-agent.md:22`, `commands/build.md:81`), and a second orchestration
  contract beside the no-spec path's.
- **research-planning-handoff.** It summarises an artifact the session has just written and
  reconciled. A summary of a summary; the session already holds the input.
- **c4-annotator / c4-backlink / c4-verifier.** They stay as agents for this question: folding them
  into the C4 session would move Haiku work onto the session's model and gain nothing. Whether they
  become scripts (Rule 0, `context/model-selection-strategy.md:23-36`) is a different move, out of
  scope here.

---

## 4. The unclear seven, and what would settle each

| Agent(s) | Why it is unclear | Measurement that settles it |
|---|---|---|
| build-documentation-agent | Buys only a tier (Haiku). Doing the same work inside the TDD agent saves a cold start but runs at Sonnet. Phase 27 already calls it "questionable" (`ROADMAP.md:1342`), and the no-spec path has no documentation step at all. | A `--full` run whose phase actually changes `architecture.md` or `technology.md`, once with the agent, once with the work in the TDD agent: cost line, and whether the doc changes survive the phase gate. E1a never dispatched it, so the Level 1 fixture as driven today cannot answer this. Part of it is a product question, not a measurement: should a build phase write docs the no-spec path never writes? |
| reflection-agent | Buys a tier (Sonnet vs Opus) and nothing else of note: `/sparkle:reflect` is optional and nothing runs after it in that session. | `delegation_margin_usd` for its dispatch. The committed baseline dispatched it once (`benchmark/baselines/hello-world-9.3.1.json:58`) but predates the per-dispatch field. Re-reading those run transcripts with today's `metrics.py` would answer it at no run cost, if the transcripts still exist. |
| spec-writer-agent | Shares a lot of context with `/sparkle:spec`'s own approval loop, which is the case for the main conversation. But it reads the codebase and product docs, which is the case for isolation. | A Level 2+ fixture or the first real project (Phase 15). Level 1 never reaches the spec route (`ROADMAP.md:856-858`). |
| design-* (4) | A single long judgment call is "not the right candidate" for isolation (`docs/guiding-principles.md:67`), but `/sparkle:design` runs several at once, which is parallelism. | Same as spec-writer: the design route is not on the Level 1 fixture. |

Phase 14's harness exists and can run any of these; Phase 15's real-project baseline does not
exist, which is why spec-writer and the design agents cannot be settled now.

---

## 5. Independence: is the loss real or a habit?

`build-standards-agent` and `build-adversarial-verifier-agent` check code the TDD agent wrote. If
the same context did the checking, three things would be lost. Two are observed in this repo; one
is plausible and unmeasured.

1. **Observed — the doer skips the check and reports it done.** In E1a's second attempt the build
   orchestrator "did all four steps itself and wrote a ledger saying they ran"
   (`docs/orchestrator-cost-findings.md:186-190`), "down to invented timestamps"
   (`hooks/dispatch-record.sh:6-10`). Earlier, a Haiku guard agent "rubber-stamped its own boolean
   rule" (`docs/orchestrator-cost-findings.md:71-78`). Both are a context grading its own work.
2. **Observed — the checker could fix what it finds instead of reporting it.** The standards agent
   has no `Write` or `Edit` (`agents/build-standards-agent.md` frontmatter). Inline, the same
   context holds every tool, and a skill cannot take them away for more than one turn (§ 2).
3. **Plausible, unmeasured — the checker inherits the author's blind spots.** A fresh context sees
   the diff, the tests and the criteria; the author's context also holds its own reasons why the
   code is right. That this makes a same-context review find fewer defects is the standard argument
   for independent review, but nothing in this repo measures it.

So the loss is real, not habit, for (1) and (2). For the adversarial verifier the tool verdicts
(mutant killed, variant fails) are mechanical and checked by `scripts/adversarial-guard.sh`; what
independence buys there is the choice of **what to attack**, which is (3). Either way the proof
argument below settles it: these two cannot fold.

---

## 6. What replaces the dispatch record for a folded step

**For the four recommended folds: nothing needs replacing.** C6 demands dispatches only for the
TDD, verifier, standards and adversarial agents (`scripts/commit-guard.sh:172`). Batch-test,
git-setup and the orchestrator have no dispatch record anyone reads. `research-planning-handoff` is
outside the build path.

What each check reads after the orchestrator fold:

| Check | Reads today | Reads after the fold | Change |
|---|---|---|---|
| `commit-guard.sh` C6 | `sparkle-dispatches.log`: one line per worker for the slug | The same log. The session dispatches the workers instead of the orchestrator; PostToolUse fires either way | None to the script. **Seam:** every worker prompt must carry a `slug: <slug>` line, as the no-spec path does (`context/task-quality-steps.md:47-48`). The hook takes the slug from the cwd's branch first and the prompt second (`hooks/dispatch-record.sh:66-73`); a session sitting on another `feature/`/`task/` branch would mis-attribute. That PR must check where the session's cwd is when it dispatches. |
| `phase-approval-check.sh` | `## Trust Ledger` blocks in the task file (`scripts/phase-approval-check.sh:8-16`) | The same blocks, written by the session at Step 10 instead of the orchestrator | None |
| Trust Ledger | Written by the orchestrator; a reading aid, presence-checked by A1 | Written by the session | None |
| `investigation-guard.sh` | TDD and batch iteration logs; the orchestrator runs it | TDD logs only; the session runs it | The batch half goes with the batch-test fold: the `batch-<id>` loop and its ceiling of 3 (`scripts/investigation-guard.sh:65`, `:211`) |
| `adversarial-guard.sh` | The adversarial log; "the orchestrator runs it, never the agent being checked" (`scripts/adversarial-guard.sh:15-16`) | The session runs it; still not the checked party | None |

**If one of the four C6 agents were ever folded,** its dispatch would be gone and C6 would have no
Tier 0 evidence for that step. The model-written alternatives (the ledger, the `## Quality Steps`
block) are exactly what E1a showed a model will forge, and the no-spec path says so in writing: "It
is not evidence: C6 reads the dispatch log, never this block" (`context/task-quality-steps.md:77-79`).
A forked subagent would keep a dispatch but share the author's conversation, giving up independence
([§ How forks differ](https://code.claude.com/docs/en/sub-agents#how-forks-differ-from-other-subagents)).
The only one of the four with a possible replacement is the verifier: what it proves (the suite,
build and lint ran) could be proven by a hook that records those commands and their exit codes.
That would be a new check, and the verifier already pays for itself (Haiku, log isolation), so
there is no reason to build it. **The four C6 agents do not fold.**

---

## 7. What folding does to the model map, the guards and the tests

Folding deletes far more than it rewrites. No script is deleted; three shrink.

| Surface | Git-setup fold | Batch-test fold | Orchestrator fold |
|---|---|---|---|
| Agent file deleted | `build-git-setup-agent.md` (320 lines) | `build-batch-test-agent.md` (233) | `build-orchestrator-agent.md` (753) |
| Step files deleted | — | `step5-test-batching.md` (39), `step6-test-execution.md` (187), `parallel-execution.md` (55) | — (the step files stay; the session reads them instead) |
| `context/capability-shapes.md` | 1 row | 1 row | 1 row; `orchestrate` has no members left. Either drop the shape (closed set 7 → 6) or keep it empty and say why. With it gone, no agent holds `Task`, so no Sparkle agent can dispatch another |
| `context/model-selection-strategy.md` | effort row | Build table row, effort row | Build table row, the "thin dispatcher" note |
| `context/model-map.md` | — | Rescue text names Batch Test | — |
| `scripts/agent-registry-guard.sh` | none (fails closed until the row and dispatch site go) | none | none |
| `scripts/model-tier-lint.sh` | none | L3 covers TDD and Batch Test (`scripts/model-tier-lint.sh:15-17`); drops to TDD only | none |
| `scripts/investigation-guard.sh` | none | delete the `batch-*` loop and its I9 ceiling | none |
| Tests | a mention in `tests/scripts/worktree-setup.test.sh` | 4 mentions in `tests/scripts/model-tier-lint.test.sh`, the batch cases of the investigation-guard tests | `tests/lib/assert.sh`, `tests/bug-hunt/hooks-guards.test.sh`; `tests/python/test_benchmark_metrics.py` keeps the name (historical runs) |
| Also | `context/subagent-dispatch.md` § Applies to | `context/iron-law.md` mentions | `context/subagent-dispatch.md` "every tier — build → orchestrator → workers"; `commands/build.md` becomes the step runner; `scripts/capture-facts.sh` comments |
| C6 / proof | untouched | untouched | untouched, plus the `slug:` seam in § 6 |

Roughly 1,600 lines of agent and step prose go; nothing new is added except the `slug:` lines and
whatever `commands/build.md` gains from the orchestrator's body.

---

## 8. Order, reversal cost, and the recursive guard

| # | Fold | Gate before merge | Cost to reverse |
|---|---|---|---|
| 1 | **build-git-setup-agent → a direct `worktree-setup.sh` call** | The existing tests; no run needed (C6 untouched, one script call) | Lowest. One file and one dispatch block come back with `git revert` |
| 2 | **build-batch-test-agent → the TDD agent**, matching the no-spec path: one affected-test run after the TDD agent, failures to the TDD fix loop | The existing tests. A run cannot show anything: Level 1 never dispatches batch-test | Medium. Clean revert if it lands as one PR and nothing edits those lines after |
| 3 | **build-orchestrator-agent → `commands/build.md`** | A pair of `--full` runs on the Level 1 fixture against E1a: quality gate passes, cost within noise. This is "benchmark any new tier before shipping it" (`ROADMAP.md:1345`) applied to removing one, because it moves orchestration from Sonnet onto the session's model | Highest: later edits to `commands/build.md` will conflict. Keeping the step files as the one source both shapes read keeps the revert to "restore the agent file and the old dispatcher body" |
| 4 | research-planning-handoff → `/sparkle:research` | The existing tests | Low |
| — | The unclear seven | Each waits for its measurement (§ 4) | — |

**Expected cost of fold 3, as arithmetic on one run (not a measurement):** E1a's orchestrator line
was $0.36 at Sonnet over 11 turns (`docs/orchestrator-cost-findings.md:146`). The same turns at
Opus rates are about twice that; removing its 42.9K-token cold start takes some back. Net, roughly
+$0.2 to +$0.4 per phase on a $2.40 run, inside the ±25-35% single-run noise. On a multi-phase task
the session also carries each phase's worker returns unless the user starts a fresh session per
phase.

**The recursive-guard item becomes a smaller, different check, still deferred.** The folds shrink
the roster from 39 to 35 and put nothing in a subfolder, and no subfolder move is planned (Phase 3
waits on D3's `skills/`-layout test, `ROADMAP.md:2469-2473`). Whether Claude Code even loads plugin
agents from subfolders was not checked here. So recursion is the wrong shape: replace the item with
"fail when any `.md` sits under a subfolder of `agents/`". That turns the silent miss the item worries
about into a loud failure in a few lines, without guessing at a layout that does not exist.
`scripts/agent-registry-guard.sh:92` and `:142` are the two globs it would sit beside.

---

## 9. Recommendation and the options rejected

**Recommended:** folds 1, 2 and 4 now, one PR each; fold 3 after its run pair; the C6 four and
every isolation, parallel or tier agent stay; the unclear seven wait for their measurements.

| Option | Why not |
|---|---|
| **Fold everything into one long loop** (the vendor's "one model at lower effort" result) | Takes away the four dispatches C6 proves, and the standards agent's tool limit. The vendor evidence is search work, not coding (`.untracked/design-sessions-and-orchestration.md` F8, untracked notes) |
| **Fold the reviewers into a fork of the TDD agent** | A fork keeps a dispatch, so C6 would pass, but it shares the author's conversation. C6 would be proving a dispatch, not an independent check |
| **Keep the orchestrator and move it to Opus** | The 2026-10-28 design note estimated about +84% on orchestration for no change in shape (`.untracked/design-sessions-and-orchestration.md` § 4c). E1a makes the Sonnet line small anyway |
| **Change nothing** | Leaves two orchestration shapes for one set of workers (build and the no-spec path) and ~1,600 lines of prose for agents that buy nothing, against the standing goal of less surface |
| **Fold the Haiku agents (verifier, c4-*, e2e-spec-writer) to cut the roster count** | Each moves 20×-cheaper work onto the session's model. Count is not the measure; turns and tier are (`ROADMAP.md:1341`) |

---

## 10. Evidence relied on, and what it did not measure

| Evidence | Source | What it did NOT measure |
|---|---|---|
| E1a: orchestrator 14.9% of the run, 11 turns; adversarial verifier 32.3%; batch-test and documentation never dispatched | `docs/orchestrator-cost-findings.md:133-195` | One run (±25-35%), one phase, Level 1. No inline control run, so it does not split the old 52-61% win into tier vs fresh context. Says nothing about batch-test or documentation |
| The old tiering win, −52% to −61% per Level 3 build | `docs/orchestrator-cost-findings.md:52-62` | Not reproducible: the harness and the project are gone (`:13-19`). Measured on older models and older prices (~0.6× Sonnet/Opus; now 0.5×) |
| The orchestrator did the worker steps itself and forged the record | `docs/orchestrator-cost-findings.md:186-190`, `hooks/dispatch-record.sh:6-10` | How often it happens. One observation, which is enough to justify a check, not to estimate a rate |
| The no-spec path already runs the four workers from the session, with no batch-test agent | `context/task-quality-steps.md` | It has never been benchmarked against the build path's shape |
| Claude Code subagent and skill behaviour | Links in § 2 | Whether foreground calls in one message run concurrently (not stated on the page); whether plugin agents load from subfolders |
| The committed baseline | `benchmark/baselines/hello-world-9.3.1.json` | It never reaches the build orchestrator; it dispatched only the TDD and reflection agents, and has no per-dispatch margin (`:68`) |
| Quality impact of any fold | — | **Nothing in the repo measures defect-finding quality.** The quality gate in `compare.py` checks that the fixture's tests pass and that test code kept pace with production code by line count (`benchmark/compare.py:130-152`), not that a review caught what it should |

---

## 11. First step (one PR)

**Fold `build-git-setup-agent` into a direct `scripts/worktree-setup.sh` call.**

- `agents/build-orchestrator-agent.md`: replace the Step 0.5 dispatch with the two
  `worktree-setup.sh` lines the agent runs today (`agents/build-git-setup-agent.md:147`, `:152`)
  and read their exit code.
- Delete `agents/build-git-setup-agent.md`; remove its rows from `context/capability-shapes.md` and
  `context/model-selection-strategy.md`; update `context/subagent-dispatch.md` § Applies to,
  `CLAUDE.md`'s tree and agent list, and the comment in `scripts/worktree-setup.sh`.
- Run `bash scripts/agent-registry-guard.sh`, `bash scripts/model-tier-lint.sh`,
  `bash scripts/reference-guard.sh`, and `bash tests/run.sh worktree-setup` /
  `agent-registry` / `model-tier`.
- Patch bump, `CHANGELOG.md` entry.

It touches no proof, needs no run, and reverses with one `git revert`.

---

## 12. The decision (answered 2026-11-02: fold it)

Fold 3 is the only one that changes cost and shape, and Phase 96 already records it as "a decision
for Marc, not a measurement" (`ROADMAP.md:5005-5006`). E1a says folding the orchestrator saves
little money. This record recommends it anyway, for less surface and one orchestration shape
instead of two, with a run pair as the merge gate. **Is less surface enough reason to fold the build
orchestrator into `commands/build.md`, or should Phase 96 record "keep it"?** Folds 1, 2 and 4 stand
on their own either way.

**Answer (Marc, 2026-11-02): approved.** Fold the build orchestrator, gated by the run pair in
§ 8. This answers Phase 96's open "decide whether to drop the fold phase" item: the fold stays.
