# Sparkle Roadmap

Forward-looking work only. Completed work moves to `CHANGELOG.md`; dropped work moves to
§ Dropped at the foot of this file, with the reason.

**Phases are numbered in the order they should be done.** Read top to bottom and that is the
work queue — a phase's number is its position, nothing else. That was not true before
2026-08-11: numbers recorded the order findings were *discovered*, a separate Execution-order
table held the real sequence, and two audits landed on the same numbers (there were two Phase
19s and two Phase 20s). Phases whose stages were separated by other work are now separate
phases; § Where the old numbers went maps every one of them.

**Cross-references name the phase, not just the number** (`Phase 14 — the benchmark harness`),
so a reference still resolves after the next resequence. Renumber freely; keep the names.

**Older phases still name things that no longer exist.** Phase 89 (10.0.0) removed the complexity
levels, and Phase 97 (11.0.0) removed the workflow graph (`graph/workflow-graph.yaml`), its ledger,
its validators and its hook. Where a phase below still says "Level 2+", read it as a Scout `full`
task. Where it names a node id (`spec.plan-gate`, `build.phase-each`, `build.phase-gate`), read a
plain step name in the command that owns it; `build.phase-gate` is now "phase approval", the human
approving a built phase. Where it says to add a graph node or run `graph-validator.sh`, add the
step to the command and skip the graph. A phase is restated when it is next taken up.

**The stages are cut to four (Phase 101, released in 12.0.0).** `spec -> build -> verify -> close`.
`/sparkle:plan` becomes `/sparkle:spec`, `/sparkle:ship` becomes `/sparkle:close`, `/sparkle:verify`
becomes a required stage that runs the real thing the way a user would, and learning is captured
automatically, with `/sparkle:reflect` kept as an optional deeper look. The renames shipped
in 12.0.0; phases below still say `/sparkle:plan` and `/sparkle:ship`, so
read `spec` and `close`. The
`learn.*` and `land.*` node ids are the deleted graph's; `learn` is no longer a stage, and a stage
and its command now share a name.

Audit provenance, kept because the evidence is checkable: model fit, native large-codebase
features, prose quality, and the Story Complete spine audited 2026-08-05; determinism ladder
from `.untracked/sparkle-determinism-design-2026-08-05.md`. 2026-08-06 added the first audit of
Sparkle's own executable code (now Phase 13), the first to ask what shipping costs the structure
(Phases 5, 10, 28, 30), and the first to *remove* surface area rather than add capability — the
workflow graph, now Phases 6, 7, 18, 23, designed in `docs/workflow-graph-design.md`. 2026-08-08
added agent security (Phases 2, 3) and mutation testing (Phase 24); 2026-08-10 added vendor
neutrality (Phase 33). 2026-08-17 checked an external quality-engineering article (Osmani,
"Agentic Code Quality") against the existing roadmap: three of its four high-leverage claims
already had a home and got a corroborating citation (Phase 23's code-reviewer item, Phase 25,
§ Blocked's NFR quality dimensions); the fourth — back-pressure earlier in the TDD loop, not
only at Step 7 — was a genuine unclaimed gap and became Phase 38. 2026-08-23 checked
[mattpocock/skills](https://github.com/mattpocock/skills) against the current roadmap across six
of its skills plus its issue-tracker pattern: three findings extended already-open phases in
place (Phase 19's vocabulary routing, Phase 30's relocated open item, Phase 37's citation) and
five became new phases (44-49, one of which — 49 — bundles two related findings). Full source
comparison in `.untracked/sparkle-vs-mattpocock-skills-2026-08-23.md`. 2026-08-24 followed up on
`to-spec` (the skill formerly `to-prd`) and `writing-for-agents`' leading-words technique
specifically: found `seam` had no Sparkle equivalent (Phase 50, renamed `test seam` to avoid
colliding with Phase 18/19's capitalized `Seam 1`–`4`) and that mattpocock/skills' own leading
words are held in a canonical, cross-linked dictionary Sparkle has no counterpart for (Phase 51,
deliberately kept separate from Phase 44 per Marc's own scoping call). 2026-08-26 added Phase 53
(Agentic Archaeology) from an external framing Marc brought in, checked against the existing
command surface: the investigation pipeline it describes is largely `/sparkle:research` already, and
the entry records only the delta — see `docs/agentic-archaeology-design.md` § 2 for the reuse
inventory that the scoping rests on. 2026-08-31 added Phase 55 (grounding the feedback loops)
from a review of where Sparkle takes in signal from outside its own inference: it extends
Phase 22's grounding-ratio thesis with a vertical-slice decomposition rule and the two loops
— `verify` → `spec`, and promotion of the reflection's ecosystem dimension — that Phase 22
did not cover. 2026-08-31 also added Phase 56 (deterministic context selection for the agentic
code review) from a discussion of the "push context to reviewers, let implementers pull it"
heuristic: the point of the push is to take the context-selection decision away from the review
sub-agent so it is reproducible and auditable, and the roadmap already had the pushed-block
half (`SYSTEM PATTERNS`, `NAMING CONVENTIONS`) but left the conditional half to the agent's
judgment by deliberate choice in `context/batched-context-loading.md`. **2026-09-03 added
Phases 58-65** from Marc's read of `README.md` — a developer-experience review rather than a
code audit, on the thesis that *the architecture is designed and the naming layer accreted*,
so the surface does not teach the structure underneath it. Six of the review's findings were
prose-only and shipped the same day (see `CHANGELOG.md`); the eight phases are what needed
more. Two of its conclusions reorder existing work rather than adding: **Phase 65 runs before
Phase 51** (audit the invented vocabulary before writing it into a dictionary), and **Phase 25
moves inside Phase 63** (mutation testing is one line item in a quality-engineering plan, not
the whole account of it). Marc's explicit scoping calls during the review are recorded at the
phases they constrain — `/sparkle:go` keeps its name, and static analysis stays with the tools
that already do it. The third, *no action on `/sparkle:design` until the capability map
exists*, is now unblocked but not answered: the map shipped in `7.1.0` and reports that
`/sparkle:design`'s four agents are a coherent set by shape, while the invocation data that
would actually settle whether the command earns its own front door does not exist. See
`CHANGELOG.md` and [`docs/technical-guide.md`](docs/technical-guide.md) § 3a. **2026-09-04
checked Brett Queener's ["The Harness, the Horse, or the Hay"](https://queener.substack.com/p/the-harness-the-horse-or-the-hay)
against the roadmap.** Its "eval + RL loop" harness property is Phase 22 / Phase 55's
grounding thesis reached independently, its "singularity" is Phase 52, and its "maturity
system, not factory" framing is already Phase 55's. Two changes came out of it: the
grounding-ratio decision rule is promoted to `docs/guiding-principles.md` Lens 6 (closing
Phase 55's "Standing rule" item), and Phase 22's two cheapest items — capture the human
phase-gate verdict, delete the `context/verify/uat.md` learning exclusion — are pulled
ahead of the first at-scale project, because they *produce* the outcome labels the rest of
Phase 22 needs rather than consuming run history. **2026-09-08 added Phase 66** (SPACE-native
measurement) from testing *Accelerate*'s DORA metrics against Sparkle's own design: DORA is a
pipeline-throughput proxy built for an era before agents absorbed the mechanical throughput it
measures, and SPACE — the same research group's successor framework — fits a tool whose stated
bottleneck is human judgment, not the pipeline. The phase gives Sparkle's existing 2026-08-08
human-in-the-loop bet (§ Dropped) an actual instrument instead of leaving it assumed, and
supplies the subjective input Phase 55's Dimension-2 promotion item currently has nothing real
to promote. **2026-09-08 also added Phase 67** (rename `uat` → `e2e`) from Marc's objection
that "UAT" is a misnomer — no user drives the browser, the check does more than acceptance,
and it names none of the accessibility / UX / responsive work it bundles. It is a Phase 65
finding (a misnomer, one of that phase's four accreted vocabularies) pulled out as its own
phase because the blast radius — graph nodes, a taxonomy token, config keys, a runtime
directory, four agents — matches Phase 52's, not a one-line vocab fix. The phase also merges
the two duplicate finding-severity scales (`UAT_SEVERITY` and the standards agent's Step 3)
into one `taxonomy://FINDING_SEVERITY`. **2026-09-16 resequenced Phase 18/19 to the top of the
execution queue** (Marc, from a Story Complete session's Continuity discovery — see Phase 18's own
header note and `docs/story-complete-integration-design.md` § 7): Test Continuity turned out to be
a mature, in-progress mechanism on the Story Complete side, not a proposal, sharpening Seam 2's
case. Recorded as a dated override rather than a physical renumber — 460+ lines across the repo
name Phase 18/19 by number, the same reasoning `docs/story-complete-integration-design.md`'s own
§ 7 amendment used over rewriting its earlier sections in place. **2026-09-17 promoted
§ Blocked's "NFR quality dimensions" entry to Phase 64** (Marc): the entry's own prerequisite —
"what is a checkable NFR rule?" — turns out to already be answered, per dimension, by an
existing external standard (WCAG, OWASP ASVS/API/LLM Top 10s, Apdex/Core Web Vitals, SRE
SLO/SLI), so there is nothing left to decide before scheduling it. See Phase 64 and
`docs/nfr-quality-dimensions-design.md`. **2026-09-17 also checked an external harness-pipeline
lesson (Agentic Academy, "The pipeline") against the roadmap.** Four findings became new
phases: its Orchestrator's access-restricted "writes no code" rule extends Phase 3's tool-grant
tightening to an agent that pass never examined (Phase 74); its QA agent's fix-trivial-things-
itself discipline becomes bounded, script-derived fix authority for the Standards Agent (Phase
75); its backend-then-frontend contract handoff becomes threading a phase's actual interface
forward into the next phase's TDD dispatch, reusing Phase 56's injection mechanism (Phase 76);
and its raw-evidence and human-attention disciplines extend Phase 62's Trust Package with a
verified evidence line, a third WARN/amber verdict state, and an explicit reviewer-attention cue
(Phase 77). Its mutation-tool language gap folded into Phase 63's existing mutation-testing item
rather than becoming a fifth phase. Rejected: renaming the shipped `PASS`/`FAIL` vocabulary to
`GREEN`/`RED` — see Phase 77's own recorded reasoning. The lesson's simpler per-role model tier
and flat 3-round retry cap did not improve on `model-selection-strategy.md` or `iron-law.md` and
were not adopted.

**Phase 0 (delete backwards compatibility) and the first test suite shipped 2026-08-05/08** —
see `CHANGELOG.md`. Phase 0 removed 1,353 net lines across 51 files, which invalidated line
references throughout this file. Verify any `file:line` ref before acting on it.

**Phase 1 (canonical memory-bank file names) shipped 2026-08-11** — see `CHANGELOG.md`. The
four camelCase root files became five subject-named ones (`standards.md`, `architecture.md`,
`technology.md`, `product.md`, `sparkle-config.md`), touching 95 files and ~780 references, so
any `file:line` ref written before that date is suspect for the same reason Phase 0's are. Its
number is kept rather than reclaimed, so every cross-reference below still resolves.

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

Phases run in number order. This table is the reason each sits where it does — not a second
ordering to keep in sync, which is what the old Execution-order table became.

| # | Phase | Why here |
|---:|---|---|
| **2** | Deterministic guardrails | **Shipped 2026-08-16.** Contains a live shell-injection path in PR creation. Tier 0, no dependencies, and the fixture suite it needs already exists. Its last open item, the characterization check, is folded into Phase 25 rather than built standalone. |
| **6** | Workflow graph I — schema, validator, derived `/sparkle:go` | **Shipped 2026-08-15.** Adoption is the blocker and this is the phase that attacked it. `go.md`'s hand-maintained routing table is deleted, and the human-verdict capture Phase 15 needs before its first run is now recorded on every work item's ledger. |
| **7** | Workflow graph II — the `entry` lane | **Shipped 2026-08-15.** The prologue deletion (net −920 lines), and where resumption stops being a step in 15 files. Gated on 6 proving the schema. |
| **8** | The taxonomy linter as code | **Shipped 2026-08-16.** The clearest Tier-0-implemented-as-Tier-3 case in the repo, and it gated the build. The port found the shipped task template made four of the eight rules match nothing at all, so the gate had been passing files it never read. |
| **9** | The Iron Law fix loop | **Shipped 2026-08-16.** Removed institutionalised guess-and-check from the batch-test loop: a fix now needs a root cause and the observation that would have falsified it, checked by `scripts/investigation-guard.sh`. Pairs with Phase 2's characterization check, which remains the phase's one open item. |
| **10** | Structural feedback in `/sparkle:reflect` | **Shipped 2026-08-16.** The machinery existed and pointed at nothing; `/sparkle:ship`'s `land.archive` § Promote Structural Observations now points it at `### Technical Debt & Future Work`, so Phase 5's ledger entries carry reasons rather than only numbers. |
| **11** | Cut context weight | **Lossless half shipped 2026-08-16/17/18** — see the phase for what landed; `phase-gates.md` split 2026-09-08. Open: a physical split of `observability-requirements.md` and `c4-iac-adapters.md`, and the single-rule judgment test, blocked on Phase 14/15's eval gate. The lossy half is Phase 21. |
| **12** | Permission posture | **Shipped 2026-08-17.** ~365 lines of context removed (`dev-tool-permissions.md` deleted), and the allow list was never a safety boundary — `/sparkle:ignite` now writes only the 7-entry deny list and asks about `defaultMode` instead. The `Bash(bash -c *)` deletion rode along, since it was one of the removed allow entries. |
| **13** | Test the shipped executable surface | **Shipped 2026-08-18** (the shell/Python surface named by this phase; the separate `evals/` wiring-smoke item is still open). `claude_transcript_to_md.py` (505 lines, 45 pytest cases) and every named shell script now have coverage, including `tools/context-status-line/*.sh` (294 lines, 57 cases, session/HOME fixtures via a stub `claude` on a pinned `PATH` rather than a live session) — the earlier pass's path-boundary bug fix in `auto-approve-plugin-reads.sh` still stands. `claude_telemetry.py` (191 lines) stays the one deliberate gap, deferred to pair with Phase 17's OTEL work. |
| **14** | The benchmark harness | **Built 2026-08-17, first live run 2026-08-18, baselined 2026-10-28.** Phases 21, 22, 25, 27 and Phase 11's single-rule test all rest on it. The harness/metrics/compare tooling exists and is unit-tested, anchored on a new `hello-world` fixture (the `ai-portal` anchor is unreachable). The first live run (`task`→`reflect`→`archive`, 91 turns, ~14 min) uncovered and fixed a real bug — `RunConfig.from_json`'s `plugin_dir`/`settings_file` weren't resolved against the repo root, so `config.example.json`'s own documented values broke immediately (`claude` looked for them relative to the scratch SUT dir it runs in) — then completed clean end to end, confirming the command→agent→worktree→commit→archive chain and `metrics.py`'s transcript-location assumption both hold for real. Baselined 2026-10-28 as `benchmark/baselines/hello-world-9.3.1.json` (three runs, $1.72–$2.49, noise within ±25–35%, `RATES` verified). It is a Level 1 fixture, so it does not cover Level 2-4 routes. |
| **15** | Prove it works | Nothing has ever run Sparkle end to end. Needs Phase 6 first, so the first run's fork inputs are captured rather than thrown away. |
| **16** | Glossary teeth | **Shipped 2026-08-18.** `scripts/glossary-lint.sh` (Tier 0, RENAME vs AMBIGUOUS) and `scripts/glossary-hash.sh` (the one canonical `terms_input_hash`, shared by the aggregator and doctor's new C14 staleness check) plus a `glossary_enforcement` config key (`off`/`warn`/`block`) wired into `build-code-reviewer-agent.md`'s new Step 0.5. Bounded-context exemption has a dedicated regression test. |
| **17** | Telemetry | Same setup session as Phase 15. Answers which agents ever fire, and which context files actually load. |
| **18** | Story Complete seam 2 — the gate | **18a shipped in 9.2.0 (2026-09-27)**: the opt-in `nsm-validate` gate. It proves the universe is present and valid, not that the tests cover it. **18b (Test Continuity) is blocked** on Story Complete's BUG-A01 and Priority 9. Next: use 18a on Chronium before Phase 19 starts. |
| **19** | Story Complete seams 1 and 4 | **Pulled forward with 18, same reason.** Staged, each proven on real work before the next. Seam 1 supersedes Phase 11's loading fix — measure there, replace here. Seam 3 rides Seam 4's tool call. **Seam 4's authoring half stays blocked on Phase 22** even at this position — the move changes where the phase sits in the queue, not what it's allowed to start before. |
| **20** | Workflow graph III — the `make` lane | **Shipped 2026-08-18.** 11 new nodes give `batch-each`, the bundled `integration-fix-each`, and `review-gate`/`review-fix-each` explicit bodies and budgets; the recovery ladder was proven not to fit the schema and stays prose — see `docs/workflow-graph-design.md` §9d. |
| **21** | Cache measurement (the effort sweep was dropped) | **Effort-sweep half dropped 2026-10-30** (Phase 89, § Dropped). What is left, the conditional-loading audit and the cache-hit check, is lossy and still wants Phase 14's harness and Phase 15's baseline. |
| **22** | Outcome-based evidence | Needs a run's worth of history to correlate against. **Blocks Phase 19's rule promotion** — do not wire self-reported evidence to a validator. **Its two cheapest items shipped ahead of the rest (see CHANGELOG.md)** — capturing the human phase-gate verdict and deleting the E2E learning exclusion — because they produce the outcome labels the rest of this phase needs rather than consuming run history. |
| **23** | Behavioral prompt edits | Two of the five remaining items (verification scaffolding, delegation framing) were audited 2026-08-20 and found already resolved by other phases' rewrites — no edit needed. What's left (`build-code-reviewer-agent` independence, scope-discipline, corrections instruction, thinking-disabled path, severity fast-path) has no stated dependency on Phase 18. |
| **24** | Workflow graph IV — remaining lanes | **Shipped 2026-08-18.** Ended the numbering scheme on the command surface for the one command it applied to. The `learn`/`land` split answered the `/sparkle:archive` naming question structurally rather than by taste — renamed to `/sparkle:ship`. |
| **25** | Mutation check in both Iron Law fix loops | No hard dependency, but its own thesis is cost-boundedness — so measure it with the harness rather than asserting it. Absorbs Phase 2's characterization check as its parent-commit-revert special case. |
| **26** | Prose polish | **Shipped 2026-08-24 (v4.26.2).** Mechanical passes, then Phase 44's Lens 5 read as four shards over `agents/`, `context/`, `templates/` — all 43 findings fixed the same day (`CHANGELOG.md`). |
| **27** | Subagent roster audit | Needs the harness. Settles which agents earn their dispatch. (It used to also settle `/sparkle:auto-build`'s unbenchmarked fourth tier; that command and its agents were removed — see Phase 52.) |
| **28** | Agent descriptions | Written once, against the final roster — after Phase 27 says which agents survive. |
| **29** | Domain health at version boundaries | Needs C4 artifacts to consume and a version boundary to hang on. Feeds Phase 16's ratification path. The walking is already done — do not build a new walker. |
| **30** | C4 as the SDLC spine (progressive artifacts + Structurizr spike) | Pairs with 29 — both consume and reconcile C4 artifacts. "Reconcile against the glossary" only means something once the glossary is enforced (16), not advisory. The advisory-only `spec.c4-gate` can ship independently; its promotion to a hard block is blocked on 14. |
| **31** | Reversibility decay | Rides Phase 5's ledger and Phase 10's promotion path, both of which land earlier. No new command, so no independent blocker. |
| **32** | The journey template | **Shipped 2026-08-21.** Restored the only human-authored input to the UAT pipeline, whose documented path had dead-ended. |
| **33** | Large-codebase remainder | Larger, and worth doing once a real run has shown which parts bite. |
| **34** | Vendor neutrality | Annotations on files the graph phases restructure — land them after 24, or write them twice. |
| **35** | Glossary as a graph invariant | Needs the graph from Seam 1. Promotes naming from convention to invariant. |
| **37** | GitHub Issues integration | No dependency on anything above — independent, adoption-motivated, and cheap now that Phase 2 made GitHub the only supported host. 36 stays skipped — it's the already-shipped memory-bank rename, cited by that number in `CHANGELOG.md`. |
| **38** | Per-cycle lint/typecheck back-pressure in the TDD loop | Independent — same touch points as Phases 9 and 25 (`build-tdd-agent.md`, `build-batch-test-agent.md`) but a different check with no shared machinery to build once. No dependency on anything above. |
| **39** | Citation staleness | Independent — pure git-date proxy, no dependency on the graph or benchmark phases. Reuses `affected-test-selection.md`'s diff-scoping principle rather than building a new one. |
| **40** | Progressive C4-tiered verification | Independent — the schema-validation item sits beside Phase 38 in `build-verifier-agent` Step 7 (same file, different check); the layering-rules item is a template field plus a `technology.md`-resolved command, no shared machinery to build first. |
| **41** | Schedule by locality, not just priority | Needs Phase 30's `**C4 Constructs**` field to exist before it has anything to sort by. |
| **42** | Adversarial constraint review | Independent — reuses `spec.design-fork`'s already-shipped fork pattern (Phase 20/24) and `research-adversarial-agent`'s already-shipped methodology (`spec.research`); no new machinery to build first, and no dependency on Phase 23 settling `build-code-reviewer-agent`, a different lifecycle point. |
| **43** | Spend circuit breaker | Independent — `--max-budget-usd` is a shipped CLI flag and `benchmark/harness.py` already launches `claude -p` programmatically, so the cheapest item has no prerequisite; the ledger-based "spend since last movement" check rides Phase 6 (shipped); the frontmatter turn-budget item feeds, but doesn't block on, Phase 17 (telemetry). |
| **44** | Agent-facing prose craft (Lens 5) | **Shipped 2026-08-24 — closed.** One new lens doc following the Lens 1-4 template, then applied as the analytical lens for Phase 26's shards. The 43 findings it surfaced were all fixed under Phase 26 the same day (v4.26.2). |
| **45** | Code review smell baseline — the missing nine | Loosely sequenced after Phase 23's `build-code-reviewer-agent` independence decision (same file, redesign risk) — otherwise independent and small. |
| **46** | Grilling — a shared batched-frontier interview primitive | Independent to build; full validation (turns-to-plan, before/after) rides Phase 14's harness once baselined. |
| **47** | Diagnosing-bugs — a loop-construction catalog for the Iron Law | **Shipped 2026-09-10 (7.5.0).** Reproduction-loop menu, intermittent and timing-regression routes in `context/iron-law/reproduction-catalog.md`; debug-log tagging and captured-artifact redaction inline in `iron-law.md` phase 1. |
| **48** | Wayfinder — fog of war for Level 4 planning | Independent but explicitly not a quick win — gated behind its own spike, and any graph-schema question follows Phase 20's own caution against forcing a loop that doesn't fit the schema. |
| **49** | Human-centered docs — verification signals, honest limitations, a generated reference | Content half is independent and cheap; the generator half is more machinery, staged after — same lossless/lossy split as Phase 11. |
| **50** | Test seam — a declared, human-confirmed test boundary | Independent — touches `spec-writer-agent`, `build-tdd-agent`, and the reviewer's Spec axis, but adds one field and one checkpoint to each rather than a new mechanism. Feeds Phase 44's Leading Words worked example once shipped. |
| **51** | A canonical registry of Sparkle's own leading words | Independent and deliberately small — a hand-maintained file plus an advisory lint check, kept separate from Phase 44 so the lens document doesn't grow into a second deliverable. |
| **52** | Lane-mirrored command structure | **PR1–PR3 shipped (5.0.0 / 5.1.0 / 6.0.0); five cleanup items left.** Pulled to the front 2026-08-26 (Marc), following Phase 18/19's precedent. Its number is its arrival order, not its position; nothing above it is a prerequisite. Cuts `/sparkle:auto-build`, merges 19 command files to 15, and renames the jargon commands, so it changes the surface every later phase edits — doing it after them means doing those phases' file references twice. Design record: `docs/lane-mirrored-command-structure-design.md`. |
| **53** | Agentic Archaeology — why the code is shaped this way | **The next new capability (Marc, 2026-08-26)**, and the first Sparkle command useful on day one in a repo that has never run Sparkle — every other command needs a task, a plan, or a completed build before it does anything. Sits directly behind Phase 52 rather than ahead of it: it declares a command name and a graph node that Phase 52's PR3 would immediately rename, which is Phase 52's own "pay for those references twice" argument applied to itself. Design record: `docs/agentic-archaeology-design.md`. |
| **55** | Grounding the feedback loops — vertical slices, `verify`→`spec`, ecosystem promotion | Extends Phase 22; its two cheapest prerequisites (human phase-gate verdict, delete the E2E learning exclusion) have shipped (see CHANGELOG.md), but it still sits behind 22 as a whole for the rest of that phase's history. The vertical-slice rule touches the same planning-context files as Phases 40 and 50 and adds one graph edge; take it after Phase 52's command-structure churn so the `verify`-reachability edge is not written twice. |
| **56** | Deterministic context selection for the agentic code review | Independent. Applies the determinism ladder's "replace a judgment with a check" to *context selection* rather than to a gate verdict: the orchestrator resolves which conditional checklists/rule files the reviewer needs from structured signals already in the task file, instead of the sub-agent deciding. Shares `build-code-reviewer-agent.md` with Phases 23 and 45 — sequence loosely after both (redesign risk, same file). No dependency on the harness; validation can ride Phase 14 once baselined but the reproducibility claim does not need it. |
| **89** | Scout — read the code, split a request into a graph of session-sized tasks, delete the levels | **Immediate priority (Marc, 2026-10-29).** Its number is its arrival order, not its position. Scout, the graph and the removal of the levels shipped in 10.0.0. **Restated 2026-10-30:** the model sweep, its test tasks and the cost pricing are dropped. Left: write the model rule as a design, make dispatch read it and warn on an override, run Scout on demand, and feed overruns back as scouting reports. The `/sparkle:plan` deletion became a rename (Phase 101). |
| **98** | A home for acceptance criteria | No longer gates a deletion (Phase 101 renames plan to spec, so the Spec Writer stays). Still settle it before Phase 87 fixes its registry entry shape, so "done" is defined once. |
| **99** | A repo map at ignite, and C4 built from it by scripts where it can be | Independent to start. Scout is the first reader (Phase 89). The extraction-tool decision (awk, ctags or tree-sitter) comes first, because it decides whether Sparkle gains an install dependency. |
| **100** | Scout justifies the steps a task skips; fast and full go away | The step list is a closed set: the four stages (Phase 101) plus `design` and build's quality steps. No longer behind 98. **First slice shipped in 13.0.0:** the step list in the graph and its gate. Left: run the quality steps on every implementation, then remove `fast`, `full` and `route`. |
| **101** | Four stages: spec, build, verify, close | **Decided 2026-10-30 (Marc).** `plan` becomes `spec`, `ship` becomes `close`, verify is a required stage that adapts to the project, learn folds into verify and close, and `reflect` stays optional. Take it with 89's remaining work and ahead of 79, whose inventory it shrinks. Released in 12.0.0; two items are open (verify in the step list, waits on 100; the Hello World run and baselines). |

**Phases 27–34 have no ordering constraint among themselves.** They are numbered so the file has
one sequence, but any of them can be taken in any order once Phase 14 (the harness) and the
graph phases have landed. Everything before 27 does have a stated reason to sit where it does.

**The dependency spine, stated plainly:** 1 is done, so 6/7/11/24 now rewrite final names ·
2 is shipped, its characterization check folded into 25 · 6 → 7 → 20 → 24 · 15 sits behind 6
(fork inputs recorded) and behind 14 · nothing measurable happens before 14 *and* 15 · 23's
deletions want 18's gate first · 35 needs Seam 1 · **19's rule promotion is blocked on 22.**
**30's hard-gate promotion is blocked on 14. 41 needs 30's field before it has anything to read.**
45 loosely follows 23 (same file, redesign risk) · 46's benchmark half rides 14 · 48 starts with
a spike, not a design, and only touches the graph schema if that spike finds a real case ·
**55 extends 22 (its two cheapest prerequisites have shipped — see CHANGELOG.md) and rides 52's command-structure changes.**

**What needs no integration at all:** Phases 1b, 12, 13, 37, 44 and 11's lossless half (2, 4,
5, 8 and 9 have shipped). They are the honest way to test the determinism ladder — and to bank
real token savings — before betting the architecture on it.

**New from the 2026-08-23 mattpocock/skills review — worth pulling forward alongside the list
above, not left at their number.** Phase 44 (one lens doc, following an existing template)
and Phase 49's first two items (prose only, no new machinery) share the same profile as the "no integration" list: no dependency on
the harness or the graph, cheap, safe to do before Phases 27–35. Phase 45's content addition
joins them once Phase 23's `build-code-reviewer-agent` question is settled — or standalone, if
that stalls. Phase 46's rewire and Phase 49's generator are real value but not free the same way;
do them after the items above, not because they're blocked, but because they cost more than one
sitting. Phase 48 is the one item from this review that is **not** a quick win — see its own
entry for why it starts with a spike rather than a design.

---

## Phase 1b — The PR body as a reviewed artifact

Shipped 2026-08-12 alongside Lens 4. Recorded here because the remaining items
are real and unbuilt, not because the phase is open.

**The two enforcement items shipped 2026-08-16** — the guard now runs in CI and
inside `/sparkle:ship`, so it is no longer opt-in. The two that remain are
both blocked on later phases (22 for provenance-derived deviations, 21 for
reviewer-correction capture) and are not startable work.

**What landed**: `context/pr-conventions.md` restructured into § 1 Universal
— a three-section body, `Intent` → `Story` → `Verification`, derives from git
alone, works in any repository — and § 2 Sparkle-harnessed (the `Where it
deviated` beat, title prefixes, labels, CODEOWNERS); `.github/pull_request_template.md`;
`scripts/pr-body-guard.sh`; Lens 4 in `docs/guiding-principles.md`.

**Why it exists.** Sparkle had a documented PR body shape that nothing checked,
scoped by its own title to PRs Sparkle opened — so a PR opened by hand had no
convention at all and re-invented one each time. Meanwhile the plugin's whole
thesis is that a claim a script can settle should not be asked of a model, and
the PR body was entirely unchecked prose: whether a mandatory section existed,
whether a breaking claim carried a version bump, whether a session link had
leaked into the body — all checkable, all being left to chance.

The incident that motivated the guard: a PR description was published from the
wrong file and the verification was a character count — a claim presented
instead of settled. `pr-body-guard.sh` would have caught it.

**Rebuilt 2026-08-12 (Marc), before this ever reached a released version.** The
first draft shipped as a dense engineering-review checklist — `Start here` /
`Scrutinize` / `Decisions` / `Proof` / `Limits`, a risk-class header line,
per-section character bounds — plus a `Background`→`Story` rename that added a
chronological beat log as a bounded exception to an "emoji mark state, never
structure" rule. Marc read the actual PRs that shape produced and called them
unreadable garbage: not a document a person wants to read, and the intent
buried instead of leading. Replaced with three sections in the order a reader
needs them — **Intent** first (plain language, no jargon), **Story** as the
main content (the full chronological narrative, not a bounded aside — the
beat vocabulary is now how the whole body is emoji-marked, not an exception to
a rule against it), **Verification** last (completed facts, not reviewer
homework). No numeric length bound; a real story is not truncated to hit a
target. The guard and template were rewritten to match, tests included.

- [ ] **Fill `Where it deviated` from the task file, not from the agent.** § 2.1
      makes the beat mandatory for Sparkle-harnessed projects but it is currently
      self-reported, which Phase 22 (outcome-based evidence) explicitly objects
      to. The task file's phases and per-phase Trust Ledger blocks record what was
      built (`scripts/phase-approval-check.sh` already reads both); a body claiming
      three phases where they record four becomes a blocking failure. The workflow
      ledger this once waited on was removed in Phase 97, so nothing blocks it
      but the work; do not wire self-reported deviations to a validator.
- [ ] **Capture reviewer corrections as observed evidence.** A reviewer
      correcting an agent on a PR is the most reliable *observed* signal Sparkle
      could collect, and it currently dies in the PR thread. This is the return
      half of the learning loop: reflection teaches the agent, the PR teaches the
      human, and nothing carries the human's response back. Feeds Phase 21.

---

## Phase 2 — Deterministic guardrails: make the invariants fail closed

Every item here replaces a judgment with a check, on the surface that already has one
(`scripts/commit-guard.sh`) or needs one. Sources: the Iron Law audit (characterization), the
16a test suite's own findings (argument parser and C3 holes), and the 2026-08-08 agent-security
audit (injection, protected branches, secrets). **One session, one file family, one fixture
suite** — `tests/scripts/commit-guard.test.sh` already exists and every hole below is pinned in
it as a `KNOWN GAP` or `CHARACTERIZATION` case, mutation-checked so none can be closed silently.

Ordered by severity. The PR-title shell-injection bug that used to head this list shipped its
fix 2026-08-12 — see `CHANGELOG.md` — ahead of the rest of the phase.

**Nothing is left open in this phase as of 2026-08-16.** The PR-title injection fix, the
protected-branch hook, the secrets scan, deterministic worktree creation, the mandatory C4
verification in `/sparkle:c4`, and all five argument-parser and C3 holes below have all shipped.
The one item that was still open — the characterization check — was not a hardening of an
existing check but a new one, and rather than build it standalone it has been folded into Phase 25
(mutation testing), which generalizes it. See the retired section below for why.

### The characterization check — retired into Phase 25

*(Framing: the batch-test agent used to observe a failure and go straight to "Fix" with no
investigation between the two. Phase 9 closed that 2026-08-16; this item is the same question
asked of the resulting **test** rather than of the fix — a recorded root cause does not prove the
test that ships with it would have caught the bug.)*

**Reframed 2026-08-16 — folded into Phase 25 rather than built here.** C4 (revert the fix, require
the touched test to fail against the parent commit) is one hand-picked mutant — the revert — of
the general question Phase 25's mutation check already asks: does the test just written catch a
small break in the code just written? Building C4 as separate `commit-guard.sh` machinery would
mean shipping mutation testing twice. Phase 25 already names this relationship
(`ROADMAP.md`, Phase 25, "Family resemblance") without acting on it; acting on it means Phase 2
contributes no new script here — see Phase 25 for the check, its scope, and its open contract
question. The three design questions raised 2026-08-15 (test-command trust boundary, test-file
classification, what to run the parent state against) transfer there unresolved; Phase 25's own
design pass settles them once, for both the general mutation case and this specific one, instead
of twice.

**What makes the fold sound, not just convenient:** Phase 25 mutates code *live*, inside the
authoring loop, while the agent that just wrote the test still holds context — which is strictly
more useful than C4's post-hoc revert-and-recheck on a committed diff, and subsumes it exactly
when a fix goes through a fix loop the mutation check reaches (see Phase 25's extension to both
Iron Law consumers, added in this same edit). A fix that lands outside any fix loop — a hand-authored
commit that never went through `build-tdd-agent` or `build-batch-test-agent` — would not get
either check; that gap is pre-existing (Iron Law itself doesn't reach such a commit) and not
something this fold makes worse.

### Remaining holes the 16a suite surfaced

**All five shipped 2026-08-15 — see `CHANGELOG.md`.** Each was pinned in
`tests/scripts/commit-guard.test.sh` as a `KNOWN GAP` or `CHARACTERIZATION` case, and each pin
was mutation-checked in both directions: the pin was red before the fix, and reverting the fix
turns the new case red, so none of them could be closed silently. **Two of the original seven
items were about the removed test-presence check and went with it** (non-ASCII paths
misclassifying production-vs-test; whether a deletion should require a test file — both moot
once nothing requires a paired test at all).

One behaviour changed that was *not* on the list, and is recorded here because it flipped a
test pinned as correct: `--expect` with no value at all now exits 2, where it used to be "a
no-op, not an error". It was harmless while a missing manifest was also a silent no-op; once
that exits 2, leaving it passing hands back exactly the self-waive the rest of the phase
removed — a caller wanting to skip C3 need only drop the path.

---

## Phase 3 — Register the agents and bound their tools

**Shipped 2026-08-15 — see `CHANGELOG.md`.** All 13 unregistered agents carry frontmatter and
dispatch as `sparkle:<name>`; all 40 declare `tools:`; `scripts/agent-registry-guard.sh` plus
`tests/scripts/agent-registry-guard.test.sh` keep both properties from regressing, and the
"cannot carry an effort setting" note in `context/model-selection-strategy.md` is gone with the
constraint it described.

Two things the phase discovered are worth keeping, because both change what a future pass
should do rather than merely recording that this one happened.

**The command-layer half of this item asked for the wrong field, and doing it would have
widened the surface it meant to narrow.** The original text said no file in `commands/*.md`
uses `allowed-tools`, and treated that as the same gap one layer up. It is not:
`allowed-tools` is a *pre-approval* grant, not a restriction — per [Extend Claude with
skills](https://code.claude.com/docs/en/skills.md), *"It does not restrict which tools are
available: every tool remains callable"*, and the grant clears on the next user message.
Adding it to Sparkle's commands would have let them run listed tools **without a permission
prompt** while restricting nothing. The restricting field at that layer is `disallowed-tools`,
which is also per-turn. So the command layer was deliberately left alone: the agent layer is
where `tools:`/`disallowedTools:` genuinely bound a pool, and that is where the fix landed.

**`tools:` cannot fully back the read-only agents' prose, and the gap that remains is `Bash`.**
`c4-verifier-agent` and `build-verifier-agent` both state in
prose that they must not mutate the tree, and both need `Bash` to do their jobs (`git
diff`, `git ls-tree`, running the test/build/lint commands). `Write`/`Edit`/`Task` are now
denied, so the casual path is closed — but `Bash` is granted whole, and a `git checkout`
through it is still available. Closing that needs permission rules scoping `Bash(git diff:*)`
and friends, which **a plugin cannot ship**: `permissionMode`, `hooks`, and `mcpServers` are
silently ignored on plugin-shipped agents ([Plugins
reference](https://code.claude.com/docs/en/plugins-reference.md)). The honest options are a
consumer-side permission rule, or a read-only git wrapper script the agents call instead of
`Bash` directly. Not attempted here; noted so the next pass starts from the real constraint
rather than re-deriving it.

**Resolved 2026-08-24 (Marc): accepted, no wrapper built.** Neither the consumer-side
permission rule nor the read-only git wrapper is being pursued — the residual `Bash`-level
mutation risk (e.g. `git checkout` through a permitted command) is accepted rather than
engineered around. Separately, the tool grant had drifted from the prose for one of the
three: `c4-verifier-agent`'s own § Memory Scope already committed it to writing
`.sparkle/c4/c4-verification.md`, but its `tools:` list carried no `Write`, meaning that
write could only have happened through a `Bash` redirect — a freehand construction, not the
hardened interface Lens 2 Principle 3 asks for. Fixed by adding `Write` to that one agent's
tool grant, scoped in prose to its own report path; `build-verifier-agent`'s `.claude-logs/`
output is a `tee` of command output, not authored content, so it stays as-is.
`scripts/agent-registry-guard.sh` still passes.

**One decision this surfaced and did not make:** `c4-entity-aggregator`'s tier. Registering an
agent gives it a frontmatter `model`, which forced a contradiction into the open —
`context/model-selection-strategy.md` argued Sonnet on a judgment rationale, while
`commands/c4.md` has always dispatched it as Haiku, and the dispatch site wins at runtime. The
frontmatter was set to `haiku` to match what actually ran; promoting a tier as a side effect of
a registration pass would have been a silent cost change. Flagged in that file for a call.

**Resolved 2026-09-08: stays Haiku.** `agents/c4-entity-aggregator-agent.md` is mechanical
(parse → string-match overrides → canonicalize against a supplied inventory → table lookup →
template render; every Critical Rule is "no synthesis"). The Sonnet rationale did not match the
spec. `context/model-selection-strategy.md` rewritten to describe the mechanical work; no tier
change.

---

## Phase 4 — Broken paths and stale references

**Shipped 2026-08-15 — see `CHANGELOG.md`.** All six items. `scripts/reference-guard.sh` is
the repeatable half: it resolves every `${CLAUDE_PLUGIN_ROOT}/...` and backticked
`scripts|hooks|templates|skills|agents|commands|benchmark/...` path in the live surface, and it
reads `skills/` — the omission this phase named as the reason Phase 14's missing harness went
unnoticed.

Three things worth carrying forward:

**The `agent-rules-index` item was filed on a false premise, and the real defect was elsewhere.**
It read as a naming contradiction — 26 references to `agent-rules-index.md` against a documented
structure of `agent-rules/_learned/`. They are not in conflict: the index is a generated root
file written by `/sparkle:rules-index` and read by every subagent through
`context/agent-rules-loading.md`, and `_learned/` is a subdirectory of the rules directory it
indexes. Both are real. What was actually wrong is that `context/memory-manifest.md` — the
canonical structure `/sparkle:doctor` classifies drift against — listed neither
`agent-rules-index.md` nor `agent-rules/` itself, so doctor would class a legitimate generated
artifact as **STRAY**. The manifest and `templates/CLAUDE-template.md` were fixed; the 26
references were correct as written.

**The `docs/` audit split three ways rather than one.** `sparkle-uat-spec.md` is a live spec for
a shipped command and was simply wrong (30 `TASK-XXX`, and every command written in the
`/sparkle-x` form); it was rewritten to slugs and the `/sparkle:` form — 132 command-form
corrections in that file alone. `comparison-sparkle.md` described Sparkle's memory to a reader
using the v1 layout — `tasks.md`, `progress.md`, `projectbrief.md` — and was rewritten to v2.
`parallelization-redesign-v0.4.md` names those same v1 files *because it is the record of
removing them*, so its prose was left intact and given a reading note; the one part of it that
genuinely died is the `legacy_id` back-compat path, which Phase 0 deleted, and the note says so.
`performance-optimization-2.0.md`'s `FEAT-013` is the identifier of a real benchmark run, not
stale vocabulary — left alone. The `/sparkle-<cmd>` → `/sparkle:<cmd>` correction ran across all
of `docs/` (210 occurrences), since a doc teaching the wrong invocation syntax misdirects
whether or not the command is hypothetical.

**A declared-missing list is not a skip list, and the difference is checked.** `benchmark/` is
referenced from the shipped `skills/benchmark-compare/SKILL.md` and has never existed
(Phase 14). Rather than leave the guard red or silently ignore the path, the script carries a
`DECLARED_MISSING` block: each entry names a path prefix and the roadmap item that owns it, the
guard reports the references on every run, and — the part that matters — **the guard FAILS if a
declared-missing path turns up on disk**, so the list cannot quietly outlive the gap it
describes. It is in-repo and reviewed with the diff, never a caller-supplied flag.

---

## Phase 5 — The futures ledger

**Shipped 2026-08-15 — see `CHANGELOG.md`.** All five items. `scripts/structure-scan.sh`
measures, `scripts/futures-ledger.sh` appends and evaluates thresholds, and
`/sparkle:ship`'s `land.archive` § Futures Ledger runs both and routes the row as Core State. 106 tests across the
two scripts, mutation-checked twelve ways.

The design decisions worth keeping, because each is a place the obvious choice was wrong:

**Repo-wide snapshot plus per-task hotspots, not a diff scan.** The phase's own argument is
that a per-branch scan is a unit test for structure and cannot see cross-branch accumulation.
So the numbers are repo-wide (comparable across archives, which is what makes a series mean
anything), and the task's own touched production files ride along in a `Hotspots` column —
which is what makes T5, "the same file in K consecutive archives", answerable at all.

**Not a gate, and the scripts cannot become one by accident.** Both exit 0 or 2 and never 1,
and a test pins that a repo full of structural problems still exits 0. Structural drift is not
a defect in the commit that carries it; the first false positive to block an archive is the day
the mechanism gets switched off, taking with it the only record that spans months.

**The thresholds are constants in the script, not arguments.** A threshold the caller picks per
run is not a threshold — the same reasoning as the no-override rule on the guards. Changing one
is a reviewed diff.

**Test-file classification came back, and the distinction from C2 is the whole point.**
`commit-guard.sh` deliberately stopped classifying files by type because that classification was
being used as a *gate*, and a gate that misfires on a naming convention is worse than none. Here
it is advisory measurement: a misclassified file skews a ratio slightly and blocks nothing. The
reasoning is recorded in both scripts so the next reader does not "fix" the apparent
inconsistency.

**What this phase deliberately did not do.** It did not add a `Structural` value to
`context/canonical-taxonomy.md`'s two permitted `Feature Type` values — the evidence bullet that
motivated this phase noted structural work has no slot, so "split this 400-line file" files
identically to "add rate limiting", but that is a taxonomy change and Phase 8 owns the linter
that enforces it. **A threshold crossing currently opens a roadmap item typed as
`NFR/Infrastructure`, which is the closest available slot and not the right one.** Take it with
Phase 8.

**Phase 10 now has a destination.** The orphaned `### Technical Debt & Future Work` section in
`agents/reflection-agent.md` — written by one file, read by none — is now scoped in that file to
the half a measurement cannot make (*why* a seam is missing), since the ledger records the
measurable half. Automating the promotion is still Phase 10's item; it just has somewhere to
promote to now. *(Shipped 2026-08-16 as `/sparkle:ship`'s `land.archive` § Promote Structural Observations — see Phase 10.)*

---

## Phase 6 — Workflow graph I — schema, validator, and a derived `/sparkle:go`

**Shipped 2026-08-15 — see `CHANGELOG.md`.** Replaced 19 command files' 73 hand-numbered step
labels (ten different ways to say "before step 1") with `graph/workflow-graph.yaml` (18 nodes,
`shape → make → prove → learn → land`), `scripts/graph-validator.sh`, `scripts/provenance-validator.sh`
(the fail-closed `--can-enter` transition check), `scripts/workflow-position.sh` (the GPS query),
and `hooks/workflow-transition-guard.sh` (the `PreToolUse` bypass backstop). `/sparkle:go`'s
hand-maintained five-row routing table is **deleted**, not updated — it's a graph query now.
Two things moved to Phase 7 rather than shipping half-done: the `Execution State` status tokens
(marked SUPERSEDED, not yet deleted) and the backstop hook's open-node enforcement (needs
commands that enter nodes, which this stage doesn't build). Full design and the decision
record (determinism, provenance, the committed-itinerary contract, the GPS acceptance
criteria): [`docs/workflow-graph-design.md`](docs/workflow-graph-design.md) — that document is
the specification; this entry is not.

---

## Phase 7 — Workflow graph II — the `entry` lane and commands as entry points

**Shipped 2026-08-15 — see `CHANGELOG.md`.** Stage 2 of `docs/workflow-graph-design.md`.
Routed the 15 commands sharing the prologue through nine `entry.*` nodes authored once in
`context/entry-lane.md` (net −920 lines, against a 1,552-line headline estimate — some of that
was genuinely per-command argument parsing that stayed). Retired the `Execution State` status
tokens, made resumption a graph property instead of a step, and turned on the backstop hook's
open-node enforcement — scoped to `.sparkle/` writes and agent dispatches, deliberately **not**
`git commit`: testing found the hand-off commit that closes every phase looks identical to a
real bypass, so enforcing it there would have fired on every command's routine last commit.

---

## Phase 8 — The taxonomy linter as code

**Shipped 2026-08-16, plus the 8b/8c cohesion passes — see `CHANGELOG.md`.** Ported
`context/taxonomy-linter.md`'s eight prose rules (274 lines, applied by eye) to
`scripts/taxonomy-lint.sh` (Tier 0, no override flag) — the port found the shipped task
template made four of the eight rules match nothing at all, since its ACs had no `#### AC-*`
block for them to inspect. Also declared four previously-undeclared closed sets
(`CREATIVE_PHASE_TYPE`, `SPIKE_VERDICT`, `UAT_SEVERITY`, `COMPLEXITY_LEVEL`) and gave
`/sparkle:ignite` template-based scaffolding.

**Still open, deliberately deferred:** a section manifest and linter for the four root memory
files — the same closed-set-plus-gate treatment task files got. Memory files are edited by
humans, the documentation agent, and `/sparkle:c4` across a project's life, so the manifest
needs to settle before anything can gate on it.

**Rejected, so it isn't re-proposed:** a `reference-guard.sh` rule for bare-filename
references — ~40 legitimate consumer-project references resolve nowhere, more than the rule
would ever catch; and conditional NFR scaffolding — no init-time signal exists to condition on.

---

## Phase 9 — The Iron Law fix loop

**Shipped 2026-08-16 — see `CHANGELOG.md`.** All five items, then extended the same day past
the phase's own scope after an audit against the law's three principles found the phase had
hardened one of Sparkle's fix loops and left the others alone. The
[Iron Law](https://www.kevinz.ai/post/systematic-debugging-iron-law) — *no fixes without root
cause investigation first* — now lives in `context/iron-law.md` as one canonical discipline,
runs in **both** fix loops (`build-batch-test-agent` at Step 6, `build-tdd-agent` re-entered
from Steps 7 and 8), and `scripts/investigation-guard.sh` (I1–I7, 55 tests, mutation-checked
nine ways) is what stops a skipped investigation being silent.

**The audit that drove the extension, kept because it is the reusable part.** Scored against
the law's three principles — *symptom fixes are failure*, *no guesswork*, *evidence first* —
the first pass covered principles 1 and 2 in one loop and principle 3 nowhere. "Evidence
first" is the one that reads as satisfied when it is not: a diagnosis with no reproduction
behind it is exactly the shape a plausible guess takes, which is why I7 exists and why it is
checked independently of I2/I3. The other fix paths were bounded by attempt count alone
(3, 3, 3), which is the same defect Phase 9 removed from Step 6, wearing a different number.

**What the law deliberately does NOT cover, now stated so it is not re-litigated:** building
something absent. A missing acceptance criterion, an unimplemented phase, a reviewer finding
that names a case nobody wrote — there is no defect to diagnose, and demanding a root cause
for absent code produces a sentence written to satisfy a field. Same for a mechanical failure
whose cause arrives with it: a linter names the rule and the location, so reading it *is* the
investigation. Both carve-outs are in `context/iron-law.md` § When this applies, and the Step 7
gate treats a no-record return as legitimate exactly when the re-dispatch only built something
absent.

**auto-build's remediation loop was filed as Blocked and then unblocked the same day** — the
premise was wrong. It read as "someone must decide how findings get classified," but
`agents/auto-build-phase-reviewer-agent.md` (since deleted with the command, in 5.0.0) already
emitted `MISSING:` and `MISUNDERSTOOD:` as
separate lists; the auto-build orchestrator was flattening them into one free-text
`findings:` block, so the tag was **discarded, not absent**. Carrying it through was
plumbing, not a decision. The lesson worth keeping: before recording something as blocked on
a decision, check whether the artifact the decision would produce already exists upstream.

The routing that resulted: `missing:` builds on the plain TDD path with **no** investigation
record expected (nothing was built, so there is no defect); `misunderstood:` is debugging and
runs under `context/iron-law.md`, gated by the Step 7 fix-loop gate.

**And Misunderstood halts at 2 attempts, not 3** (Marc, 2026-08-16). It is a comprehension
failure, not a defect: attempt 1 failing means the requirement was read wrong, attempt 2
failing means it is *still* read wrong after being told, and a third cannot help because the
missing input is the author's intent — which no investigation the agent runs can observe. That
is the Iron Law's own "evidence unavailable to you" signal, arriving at a budget boundary. The
ceiling is 2; the ambiguity signal fires earlier, at whichever attempt the build-orchestrator
returns `DECISION_NEEDED` for a criterion that genuinely admits both readings.

Four things worth carrying forward, because each is a place the obvious version was weaker:

**The record lives in the iteration log on disk, not in the Return Contract.** The item as
written said "in the return contract," which reads naturally but cannot be gated: the contract
is a string returned into the orchestrator's context, so checking it means asking the model to
check the model. The agent already tees every iteration to
`.sparkle/.test-logs/batch-<ID>-iter-<N>.md` for recovery, so the investigation record rides
that file and the guard reads it as a file, the same way every other Tier 0/2 check in the repo
takes a path.

**The guard keys off a `Fix Applied: yes|no` line the agent must write, and a missing line
fails.** The alternative — infer "a fix happened" from the diff — sounds more deterministic and
is worse: it re-introduces exactly the file-classification problem that got the commit guard's
C2 removed, and it fails open on the one case that matters (an agent that edits nothing it was
supposed to and reports success). Requiring the declaration means the silent path is a
violation rather than an absence.

**One discipline, two consumers — `context/iron-law.md` rather than the methodology restated in each agent.** The first pass wrote the four phases inline in `build-batch-test-agent.md`; adding the second consumer would have made it a behavioural fact with two sources that drift independently, which `docs/guiding-principles.md` Lens 1 names as worse than waste. Extracting it *shrank* the batch agent (250 → 220 lines) while adding a field, and the TDD agent loads the file only on fix-loop re-entry so the normal RED→GREEN path pays nothing for it.

**`Fix Applied: no` must OMIT the investigation fields, not fill them with N/A** (I5). Same reasoning as
`docs/guiding-principles.md` Lens 4's bound principle: a block that always renders trains the
reader to skip the heading, including on the instance that carried a real diagnosis. It also
closes a hole — without it, a fix could be logged as a non-fix while still carrying a record,
which is the self-waive shape the no-override rule exists to prevent.

**On the Phase 23 confirmation (the fifth item): no conflict, and the two are complementary.**
Phase 23 deletes instructions to *re-check work already done* — over-verification of a completed
edit — while keeping the gate. Phase 9 adds a *precondition on acting at all*: evidence gathered
before the edit, which is not verification of anything, because nothing has been produced yet.
The one place they touch is item 3, and there they agree: replacing a prose "address root cause
not symptoms" self-report with a script that checks the record is precisely Phase 23's "the gate
stays, the instruction to double-check goes." Recorded as a note in Phase 23 so the deletion
pass does not have to re-derive it.

---

## Phase 10 — Structural feedback in `/sparkle:reflect`

**Shipped 2026-08-16 — see `CHANGELOG.md`.** All four items. `/sparkle:ship` Step 4C.6
reads `### Technical Debt & Future Work` and routes what survives to `.sparkle/roadmap/` at
`status: proposed`, so the section is read by something for the first time since v2.

Three things the phase found that a future pass should not re-derive:

**Ordering the promotion after 4C.5 is the whole design, not a sequencing detail.** The
obvious build is a standalone step that reads the reflection and opens items. Run second and
it can instead *merge*: an observation covering a file a threshold already fired on becomes
that item's `## Why it matters` rather than a second item for the same problem. The ledger
contributed the what, the reflection the why, and the roadmap gets one row. This is also what
made "reuse the scan" free — `/tmp/sparkle-scan-<slug>.txt` is already on disk from 4C.5, so
attaching a measurement costs a read rather than a second scan.

**The Tier 3 boundary landed narrower than the item implied.** "Does this justification name a
future cost?" reads like taste but is close to checkable — two reviewers disagree about whether
a cost is worth paying, not about whether a sentence names one. It stays Tier 3 because no
scanner can say what the *next* change will run into, but the instruction is written as a test
with a worked smell-vs-cost table rather than as a standard to uphold, which is what makes it
apply consistently. **A future determinism pass should not try to promote this to Tier 0** —
the checkable part is phrasing, and pinning phrasing would just teach agents the phrasing.

**A dead section had taken a second defect with it.** `status: proposed` was written by 4C.5
since Phase 5 and was absent from `/sparkle:roadmap`'s documented status set, so the only
writer of that value was a command that had never heard of it — invisible for as long as
nothing else wrote it. Wiring a second writer surfaced it. Worth generalising: **when
connecting an orphaned artifact, check the destination's vocabulary actually admits what the
existing writer has been putting there.**

---

## Phase 11 — Cut context weight

**The lossless half shipped 2026-08-16/17/18 — see `CHANGELOG.md`.** `CLAUDE-template.md`
went 631 → 93 lines, the box art is gone, `commands/c4.md`'s Step 5 moved to
`context/c4-steps/step5-container.md` and `build-orchestrator-agent.md`'s error-handling /
parallel-execution / completion-checklist sections to `context/build-steps/`,
`output-token-discipline.md` is wired to its 13 targets, every bare
`branch-routing.md`/`discovery.md`/`git-operations.md` load point now takes a section-scoped
read, and `/sparkle:doctor` gained a real context-rightsizing check (C13).

**Two audits inside this phase closed without an edit, and should not be re-run.** The Opus 5
cacheable-prefix floor: no actionable gap, the dispatch prompts are already stable-prefix-first
everywhere it applies. And `build-orchestrator-agent.md`'s triplicated state-tracking template:
the 2026-08-15 entry-lane consolidation (`b3de52a`) had already replaced the whole mechanism
with the single `## Workflow Provenance` ledger, so there was nothing left to collapse.

**Three of the audit's original line references had already rotted** by the time the work ran —
two of the four "files over 1,000 lines" were never over it by current content, and one cited
range no longer existed. Re-measure before acting on any line number in this phase.

**The lossy half is Phase 21.** What remains here:

- [ ] **Physically split the two files the exposure re-ranking left annotated, not split** —
      `context/observability-requirements.md`, `context/c4-iac-adapters.md`.
      `context/phase-gates.md` is now split (asymmetric — `phase-gates/uat-gate.md` and
      `phase-gates/reference-integrity.md` extracted, the other 8 gates left in place;
      `entry.phase-gate` also gained `skip_when` so gate-less commands skip the read
      entirely). Section-scoped *reads* shipped for all three originally; a physical
      per-section split had not, and was explicitly out of scope for the item that scoped the
      reads. Follow the `context/build-steps/` pattern. **Split the files; do not use line
      ranges** — line refs rot, as this phase's own three stale references demonstrate.
- [ ] **The single-rule judgment test.** Blocked on Phase 14/15's eval gate: the point is to
      measure whether one rule changes an agent's output, and there is no trustworthy number
      to measure against until the harness has a committed baseline and verified rates.
- [ ] **Audit `context/entry-lane.md` (153 lines) for internal section-scoping**, the same
      question `context/phase-gates.md` answered before its split. Every command runs the entry
      lane's prologue, so unlike a command-specific context file this one's read cost is paid on
      every single invocation regardless of command or level — the same property that made
      `templates/CLAUDE-template.md` and `phase-gates.md` worth the exposure-first treatment.
      Confirm which of its six sections a given command actually needs versus loads unconditionally,
      following the `phase-gates.md` split as precedent rather than starting from a fresh audit.
- [ ] **Give this phase's own lossless cuts a regression gate, the way `/sparkle:doctor` C13
      did for `templates/CLAUDE-template.md`.** The box-art removal (v4.19.2) and the
      per-language example-dump deletion in `build-documentation-agent.md` (v4.19.4) have no
      check behind them — nothing stops either from creeping back in on a future PR the way the
      original content accumulated in the first place. A lint (glyph-density threshold, or a
      simple line-count ceiling per agent file akin to C13's) closes the gap; without one, this
      phase's savings are a one-time trim, not an enforced ceiling.

Two audits reaching the same files from different directions — the 2026-08-05 token-efficiency
pass and the 2026-08-05 context-engineering pass against
[The new rules of context engineering](https://claude.com/blog/the-new-rules-of-context-engineering-for-claude-5-generation-models).
Merged here because their targets overlap: the box-art deletion and the monolith rightsizing hit
the same four files, and doing them in separate passes means opening `c4.md` and `ignite.md` twice.

**Split by safety.** Lossy work trades capability for tokens and needs the eval gate
`context/model-selection-strategy.md:200` mandates — which is Phase 14. Lossless work removes
cost that carries no information; there is nothing to regress, so it needs no measurement. The
lossy half is Phase 21 (effort sweep and cache measurement).

> **Note on the shelf life of the two loading items:** the first two items dissolve under Phase 19's seam 1 — a derived pack cannot carry a stale load list. If seam 1 is near, do the box art and preamble items only and leave the loading items alone; if seam 1 is far, all of 4a is worth doing now.

Audited 2026-08-05 against [The new rules of context engineering](https://claude.com/blog/the-new-rules-of-context-engineering-for-claude-5-generation-models).

**Split result, and the split is informative.** Sparkle is ahead of the guidance on *structure* and behind it on *constraint*. Progressive disclosure is the spine of the design — `build-orchestrator-agent.md:799–814` carries a step-indexed table instructing "read ONLY the file for the step you are currently executing," and the single-placement rule appears almost verbatim at `commands/build.md:19` ("its methodology is its system prompt; do NOT restate the steps"). Both are things the article recommends and most tools don't do.

What it hasn't revisited is **how much constraint each loaded file carries**. Sparkle solved *when* context loads; the article is about *what shape* it should be in when it arrives.

**On rule density — a deliberate narrowing.** The audit counts 233 `NEVER`/`ALWAYS`/`MUST`/`FORBIDDEN` directives across 69 files and grades this a violation of the article's rules-to-judgment shift. Phase 27 (agent descriptions) reached the opposite conclusion from a different lens: without provenance you cannot distinguish a tested, scoped emphasis from a first-draft one, so a blanket de-emphasis pass is unjustified. **Both hold.** The density itself isn't the defect; specific places where a categorical rule replaced judgment *in an agent that needs judgment* are.

**The one-rule test shipped 2026-08-24 (Marc's call) — see `CHANGELOG.md`.** The highest-friction
case, `build-tdd-agent.md`'s categorical file-extension resolution ladder, is now judgment
framed ("match the dominant convention of the target directory for files of the same role"),
with the anti-pattern it exists to prevent kept as guidance rather than a hard-stop rule. **Not
yet settled: whether the regression it was written to prevent actually recurs.**
`model-selection-strategy.md:200-201`'s eval-gate precedent (required before *lowering* a
model tier) is named here as the standard this should be held to before it's trusted as safe —
that observation window hasn't happened yet, so treat the rewrite as a directional decision, not
a proven-safe one, until enough `build-tdd-agent` runs have gone by to check.

**Where the article should not win.** Its recommendation to move from manual project memory to session auto-memory does not apply: Sparkle's git-backed state is multi-user, branch-routed, and auditable, and auto-memory is none of those. That is a deliberate divergence, not a gap. The honest tradeoff is that maintaining it costs real context — which is exactly why the template and monolith items above matter more here than they would in a lighter tool.

**Also worth keeping:** `context/model-selection-strategy.md:56` moves the commit gate into `scripts/commit-guard.sh` with the rationale *"hard gates are code, not judgments"* — written after observing a model rubber-stamp the invariant. That is the article's "prefer code-based specs over markdown" recommendation, arrived at independently and from evidence.

Confirmed clean 2026-08-05: **no cache-busting volatile content in prefixes** (every timestamp / `run_id` found is in *output* templates, not cached prefixes); **`batched-context-loading.md` already handles the largest multiplier** (the orchestrator reads `standards.md` once and injects it, so N agents per phase do not each pay a cold read); **no unbounded reads of `.sparkle/`** (nothing reads all of `archive/**`; `_learned/` is capped); **retry paths are bounded** (recovery ladder once per artifact, remediation budget 3). `context/ship/` is live step files for `/sparkle:ship`, not dead weight.

---

## Phase 12 — Permission posture: keep the deny list, drop the allow list

**Shipped 2026-08-17.** `/sparkle:ignite` wrote ~55 allow entries and 7 deny entries into a project's `.claude/settings.local.json`, backed by ~590 lines of instruction (`context/ignite/permissions-setup.md` 231, `context/ignite/dev-tool-permissions.md` 366) plus ecosystem-detection logic to generate the dev-tool half. It now writes only the 7-entry deny list plus a `defaultMode` question, and `dev-tool-permissions.md` is deleted.

**Allow and deny are doing completely different jobs, and only one of them is worth the cost.**

Per the permissions reference, `defaultMode: auto` *"auto-approves tool calls with background safety checks that verify actions align with your request."* Rules evaluate **deny → ask → allow**, first match wins, and a deny rule beats a narrower allow rule.

So:

| List | Job | Under `auto` mode |
|---|---|---|
| **allow** (~55 entries) | Stop permission prompts | **Redundant** — auto mode already stops them |
| **deny** (7 entries) | Block specific actions | **Still load-bearing** — deny is evaluated first and beats auto-approval |

The deny list is the part `auto` cannot replace: `Bash(rm -rf *)`, `Bash(sudo *)`, `Bash(curl *)`, `Bash(wget *)`, `Edit(.env)`, `Edit(.env.*)`, `Edit(~/.ssh/**)`.

It contains arbitrary-execution grants — `Bash(bash -c *)`, `Bash(python3 *)`, `Bash(chmod +x *)`, `Bash(cd *)`. Removing it trades away no safety, because it never provided any.

**Shipped 2026-08-17 — see `CHANGELOG.md`.** The allow list and
`dev-tool-permissions.md` are gone (~365 lines), `Bash(bash -c *)` went with them, and
`/sparkle:ignite` now writes only the 7-entry deny list.

**The decision that still binds future work:** the deny list stays, and so do the deep-merge
mechanics — strict superset, never remove a user entry, preserve `defaultMode` and unknown
keys. What was wrong was the allow list's *content*, never the merge machinery. Do not
re-litigate the mechanics when revisiting the one open item below.

Phase 32 (large-codebase remainder) listed permission pre-provisioning under *"Already aligned — don't redo these,"* calling it better than the platform guidance asks for. That judged the **merge mechanics**, which are good, and never asked whether the merged content was needed. The distinction between allow (convenience) and deny (boundary) was not drawn, so a redundant list inherited the credit earned by a careful merge.

- [ ] Re-check the remaining "already aligned" entries against the same question: *is the mechanism good, or only the implementation of it?*

---

## Phase 13 — Test the shipped executable surface

Added 2026-08-06 from a whole-repo futures pass. Every prior audit read Sparkle's **prompts**; this one read its **code**. The repo shipped 1,245 lines of shell and Python with **zero automated tests** — a test:source ratio of 0.0. 16a has since covered the 91-line guard; **~1,155 lines remain uncovered** (16c).

That matters more here than in a normal project, for two reasons. The determinism ladder at the top of this document rests on the claim that *"hard gates are code, not judgments"* — a script is trusted precisely **because** it is deterministic. But a script is only deterministically *correct* if something checks that it is. And `templates/` + `hooks/` get **copied into consumer projects** by `/sparkle:ignite` and run on other people's machines, so a defect here escapes the repo.

**This is not hypothetical.** `scripts/commit-guard.sh` once had a bug where the test-path regex lacked an `(^|/)` anchor, so `git diff-tree`'s leading-slash-free paths never matched a repo-root `tests/` directory, and the guard's (since-removed) test-presence check false-failed **every commit** on any project keeping tests at top level. It was found by a human noticing builds break. That specific bug is now a named regression case; the rest of the executable surface still has no such backstop.

**The guard suite is done** — `tests/scripts/commit-guard.test.sh` and the test home it needed (`tests/`, `bash tests/run.sh`, CI) along with it. See `CHANGELOG.md`.

~1,155 lines, none of it tested, most of it running in someone else's project. **~964 of those now are** (`claude_transcript_to_md.py` 505 + `sparkle-probe.sh` 100 + `tools/context-status-line/*.sh` 294 + `auto-approve-plugin-reads.sh` 33 + `claude_hook_session_end.sh` 32), as of 2026-08-18. The one remaining gap is `templates/claude_telemetry.py` (191 lines), deliberately deferred to pair with Phase 17's OTEL work rather than tested standalone.

- [ ] **`templates/claude_telemetry.py` (191 lines)** — pairs with the Phase 17 (telemetry) OTEL work; test alongside it rather than separately. **Not done** — still deferred to Phase 17 as written.
The test home is settled — `tests/`, `bash tests/run.sh`, `tests/README.md`. Python goes in `tests/python/` under pytest, invoked as a second step by the same runner.

- [ ] **A mechanical wiring smoke test, distinct from the above.** Everything else in this phase tests standalone scripts run outside Claude Code; nothing checks that the plugin's own surface — command → context load → agent dispatch — actually wires together when Claude Code loads it. `claude plugin eval` (early access) is the intended vehicle: a case is a `prompt.md` ("run `/sparkle:task` against a trivial fixture repo") plus a grader (`tool_used` — did it invoke the command at all), run in an isolated sandbox with only the plugin under test loaded. Grade for wiring, not build quality — a loose/zero threshold is correct here, since the point is "does it load and dispatch," not "is the output good." Route through `/sparkle:task` (Level 1, the simplest entrypoint), not `/sparkle:build` — a multi-phase production workflow is slow and non-deterministic, not a test harness, and a failure inside one wouldn't localize to which layer broke. Lives in a new `evals/` directory, additive to `tests/run.sh` rather than replacing it — the two check different layers (shell mechanics vs. plugin loading).

---

## Phase 14 — The benchmark harness

**The harness is built and has run — see `CHANGELOG.md`.** `benchmark/harness.py`,
`metrics.py`, `compare.py` and `smoke.py` drive real `/sparkle:*` commands through headless
`claude -p`/`--resume`, read token counts from each message's own `usage` block rather than
any model's self-report, keep `$/turn × turns` split as a first-class output, and carry a
quality gate that can veto a cost win. The first live run (2026-08-18) confirmed the
command → agent → worktree → commit → archive chain and the transcript-location assumption
both hold.

**It now has a trustworthy number, with limits.** `benchmark/baselines/hello-world-9.3.1.json`
was committed 2026-10-28 from three runs ($1.72–$2.49, within the expected noise) with
`RATES` verified. The fixture is Level 1 only, so Phases 21, 22, 25, 27 and Phase 11's
single-rule test can use it for Level 1 comparisons, and need a heavier fixture for anything
that depends on planning or design routes. A cost difference under about 20% is noise.

A sweep of every `${CLAUDE_PLUGIN_ROOT}`, `benchmark/`, `scripts/`, `tools/`, `templates/`,
`hooks/`, and `skills/` path referenced anywhere in the repo found two components referenced as
if they exist and do not. This is the load-bearing one; the other is Phase 31.

**Recreate the purpose, not the artifact.** The surviving references describe an interface and a
set of results, not a design. Where the original is known to have had a flaw, it is recorded
below so the rebuild does not inherit it.

**Not missing, found by the same sweep and correctly excluded:** `scripts/taxonomy-lint.sh` and
`scripts/glossary-lint.sh` are *proposed* by Phases 8 and 16, not absent. `tools/mcp_server.py`
belongs to Story Complete, not this repo. `context/agents/` is the known bad path tracked in
Phase 4 — agents live at `agents/`.

- [ ] Reconcile the mandate with reality: `context/model-selection-strategy.md:200` requires an *"eval-gate before lowering any agent"*, and Phase 11 (cut context weight) cites that gate approvingly as an instinct to extend. **Phase 21's effort sweep and cache work, and Phase 11's single-rule test, are all measurement work resting on it.** The harness has run, but has not produced a *trustworthy* number yet — only a Level 1 baseline (committed 2026-10-28, `RATES` verified 2026-10-23) — so see the still-open items below before treating this as unblocked.
- [ ] Add a check that paths referenced *inside skill bodies* resolve, not only `${CLAUDE_PLUGIN_ROOT}` references. The existing consistency check does not look inside `skills/`. **Generalised in Phase 4 (broken paths and stale references)** — the same sweep found a second missing component, now Phase 31.

> **Deviation from the rebuild spec below, decided during implementation:** the FEAT-013/`ai-portal` anchor is not reachable from this repo (external project, no access). Rather than block on it, the harness is anchored on a new fixture, `benchmark/fixtures/hello-world/` — a one-function CLI pinned at a fixed base commit, driven via `/sparkle:task` → `/sparkle:reflect` → `/sparkle:ship` (the sequence `benchmark/README.md` and `benchmark/smoke.py` actually implement; the original note said `/sparkle:auto-build`, which no longer exists). This **orphans the $119.94 FEAT-013 anchor** (see below) but makes repeat runs cheap enough to actually resolve the noise floor, which the original design needed and never had. See `benchmark/README.md` for the full rationale. The same fixture also backs a second, cheaper consumer this phase didn't originally ask for: `benchmark/smoke.py` / `scripts/hello-world-check.sh`, a fast mechanical pass/fail check (no cost analysis) for the command → agent → worktree → commit → PR-gate handoff chain, meant to run before a PR against this repo.

**Purpose, reverse-engineered from `skills/benchmark-compare/SKILL.md` and `docs/orchestrator-cost-findings.md`:**

> Answer one question: **did this change make Sparkle cheaper or faster without reducing the quality of what it builds?**

That question is why the component existed, and it is the thing that got rebuilt. The capabilities it implies:


**New capabilities this roadmap now requires of it** (the original did not need these):

- [ ] **Turns removed per dispatch**, so subagent value is measurable rather than argued. `metrics.py` now reports a per-dispatch `delegation_margin_usd` estimate (schema 2; writes only, see `benchmark/README.md`). Measuring it directly still needs a paired delegated/non-delegated run, which doesn't exist yet. See Phase 27 (subagent roster audit).
- [ ] **Grounding ratio per run** (Phase 22 — outcome-based evidence). `metrics.py` has the field (`grounding_ratio`) but leaves it `null` — it needs Phase 22's machinery, which doesn't exist yet.
- [ ] **Serve as the eval gate** that `context/model-selection-strategy.md:200` already mandates, unblocking Phase 21's effort sweep and cache work and Phase 11's single-rule test. The mechanism exists and has a Level 1 baseline (2026-10-28); anything that needs a Level 2-4 comparison still needs a heavier fixture.

---

## Phase 15 — Prove it works

The audit can only inspect. Everything above is a hypothesis until Sparkle runs.

- [ ] Install into one real project and complete a full task lifecycle. Nothing has ever run it; every confidence in this repo is design confidence.
- [ ] Capture telemetry from that run (`templates/claude_telemetry.py` already appends per-session token/turn/latency records) and use it as the baseline for Phase 21's effort sweep and cache work.
- [ ] Re-run this audit after the first real run. Prompts are per-model artifacts; each new model release is the trigger to run it again.

---

## Phase 16 — Glossary teeth

**Shipped 2026-08-18 — see `CHANGELOG.md`.** The Ubiquitous Language glossary already existed
and reached planning and the TDD agent's system prompt, but the code reviewer was explicitly
told never to act on a violation — generation without enforcement. Added
`scripts/glossary-lint.sh` (Tier 0, `RENAME` vs `AMBIGUOUS` findings) and
`scripts/glossary-hash.sh` (one canonical staleness check, shared by the aggregator and
`/sparkle:doctor`'s new C14), plus a `glossary_enforcement` config policy
(`off`/`warn`/`block`) wired into `build-code-reviewer-agent.md` Step 0.5. Bounded-context
terms are exempted from the RENAME list, with a dedicated regression test proving a term that
is both a bounded-context surface form *and* an unrelated canonical's variant elsewhere stays
exempt.

---

## Phase 17 — Telemetry: find out which agents and context files ever fire

Pairs with Phase 15 — same setup session, and the run it instruments is the one Phase 15
performs. Split out of the large-codebase audit (Phase 32) because it is the half that gates
Phase 27's roster audit, and 32's remaining items do not.

- [ ] **Audit agent and command descriptions for shortening.** Claude picks a skill by reading every discovered name and description, and descriptions are truncated when there are many. Sparkle ships its whole command and agent roster into every consumer session. Descriptions must lead with the words a request would actually contain, and survive being cut.
- [ ] **Enable `OTEL_LOG_TOOL_DETAILS=1` — it answers two open questions at once, neither covered by `.agent-logs/`'s own telemetry today.** The OpenTelemetry logs exporter records `skill_activated` events with names verbatim plus what triggered each one, and structured tool-call events (including `Read` file paths). (1) **Which agents never fire** — the empirical answer to which of the 40 earn their slot, pairing with the Phase 5 telemetry baseline. (2) **How often a given context/doc file is actually loaded in a real session** — e.g. `docs/guiding-principles.md`, cited from only 3 files (`CLAUDE.md`, `ROADMAP.md`, `docs/quality-engineering-strategy.md`) and none of them a command or agent dispatch prompt, so it's read by judgment call, not by anything a static grep can confirm actually fires. `claude_telemetry.py` aggregates tokens/turns by model with no per-file breakdown — this is the lever that gets one without reimplementing what OTEL already does.

---

## Phase 18 — Story Complete seam 2 — the gate

**Resequenced to the top of the execution queue (2026-09-16, Marc) — ahead of every phase number
below 18, not just "the one to reach for if only one thing gets built."** The same-day Continuity
correction (§ 3.1 below, full detail in `docs/story-complete-integration-design.md` § 7) raised the
stakes: Test Continuity is a mature, in-progress mechanism on the Story Complete side already, not
a proposal Sparkle would be building from nothing — which makes Seam 2 smaller to build and more
valuable once built than originally scoped. **Numbering intentionally left unchanged**: a literal
renumber ahead of Phases 1–17 would touch 460+ cross-reference lines across the repo (checked, not
estimated) for a same-day priority call — this dated note is the resequencing, per this file's own
convention for a queue-order override that doesn't warrant a full renumber (see Phase 19's own
"pulled forward" note below for precedent, and the "Phase 65 runs before Phase 51" /
"Phase 25 moves inside Phase 63" overrides in the provenance note at the top of this file).

A different axis from the model-fit and token phases: those make Sparkle *fit* the current
models, this gives it something the models cannot provide — an enforceable specification.
Sparkle's phase gate currently checks that tests pass, the build succeeds, and lint is clean. It
never checks whether the thing built is the thing specified.

**Layer, don't merge.** Story Complete stays an independent engine; Sparkle becomes a consumer
that requires a universe and refuses to build without one. The seam already exists —
`tools/mcp_server.py` exposes validation and serialization over stdio to any MCP client — so this
is wiring, not a codebase merge. Full reasoning, including why merging is the wrong move, the
seam-by-seam gain/risk breakdown, the 2026-08-08 cross-check against real Chronium usage, and the
2026-09-16 correction against Story Complete's own Continuity mechanism (§ 7 there — **Marc
flagged this as high priority given the clarified impact**): `docs/story-complete-integration-design.md`.

Build one seam at a time and use it on real work before starting the next. **Seam 2 is the one to
reach for if only one thing gets built.** Seams 1 and 4 are Phase 19.

**Readiness assessed 2026-09-24: split into 18a and 18b, because half of Seam 2 could start and
half could not.** Checked against the Story Complete repo on disk (`main` at `4c4526d`), not against
notes about it.

**18a shipped in 9.2.0 (2026-09-27)** — the opt-in `nsm-validate` gate, `scripts/spec-gate.sh`, at
build entry, Step 7.4 and `/sparkle:task`'s fast path. See `CHANGELOG.md`. What it proves is
narrower than this phase first claimed: **the universe is present and internally valid** —
schema, references, graph, universe assertions. It does **not** stop a phase passing on green
tests for the wrong feature. That needs the tests linked to the spec's scenes, which is Test
Continuity — 18b below. Known validator gaps it cannot see (Story Complete BUG-A04, BUG-A06) are
listed in every trust package that ran it (`context/ship/trust-package.md`).

**No `WARN` state yet — so the gate is binary, and here is what one would carry.** Phase 77's
shared `WARN` value is still unbuilt, so `spec:` is PASS or it blocks. Two things are folded into
PASS today that a `WARN` would surface instead: `nsm-validate`'s own `Overall: WARN` (warn-severity
issues, which it exits 0 on — `spec-gate.sh` reports these as `PASS with warnings`, and the Trust
Ledger records `pass-with-warnings`), and, once 18b lands, the two Continuity rules that only warn.
When Phase 77 builds `WARN`, map both to it rather than inventing a spec-specific third state.

**The Level 1 spec check is an instruction, not a guarantee — and that is deliberate (Marc,
2026-09-27).** At build entry and Step 7.4 the orchestrator runs `spec-gate.sh` and obeys it. On
`/sparkle:task`'s fast path the check is a step in `commands/task.md` that the model is told to
run, and nothing makes it. The first live run proved the difference: the Hello World smoke check
(9.2.0's branch, run `smoke-75a6b6d5`) read the new step, never ran the script, and committed.
Hello World has no universe, so nothing was lost there, but in a project with one that commit
would have gone unvalidated. Two hardenings were offered and **both declined**: a commit hook that
runs the gate on `task/*` branches, and stronger wording. The reasoning: what protects a project
from unnoticed divergence between the spec and the code is Continuity — tests tied to the
universe's scenes, checked every time — not a validator run the fast path might skip. So 18b is
the answer to this hole, and it should be designed to cover Level 1 work, not just build phases.
Until 18b lands, do not describe Level 1 as enforced.

- [ ] **18b: the Continuity check.** Blocked on Story Complete's BUG-A01 (Continuity reports
      `pass` over outcomes it never judged; ruled 2026-09-24, not yet built) and Priority 9 (the
      validator). Not one command — `continuity_plan.py`, `extract_pytest.py`,
      `continuity_manifest.py`, `continuity_check.py` are four steps — so Sparkle wraps them in a
      Tier 0 script once those settle, beside `spec-gate.sh`. Two constraints to design around:
      the extractor is pytest-only, so any other stack needs a runner adapter; and Story Complete's
      own plan runs the first real pass in baseline mode, which reports and blocks nothing, so
      Sparkle should consume it that way first. Revisit when Story Complete's Priority 9 has had a
      first real run. Also correct the "Priority 7" wording in the design doc's § 7.2 then
      (Story Complete numbers it Priority 9). **Must cover `/sparkle:task`'s fast path**, not
      only `/sparkle:build` — per the Level 1 decision above, Continuity is what closes that
      hole.
- [ ] **Use 18a on real work before Phase 19 starts.** Run `/sparkle:ignite` on Chronium with
      `universe_path: universe/chronium` and build with it. Story Complete's only release tag,
      `v0.2.0`, predates its BUG-A03 fix, so a machine installed per its `docs/SETUP.md` reports
      PASS over an empty universe — `spec-gate.sh` refuses that itself, but the install should
      move to a tag that carries the fix once one exists.
- [ ] **Raise with Story Complete: a crash reads as a spec failure.** Found by hand while
      building 18a: a node whose `"id"` is a number crashes Pass 1
      (`nsm/_pass1.py` `_p1_check_id_prefix`, `AttributeError`), and an uncaught Python exception
      exits 1 — `nsm-validate`'s code for "the spec has a problem". `spec-gate.sh` reads a
      traceback as `ERROR`, whatever the code, so Sparkle is safe; the validator should report
      the bad id as a Pass 1 issue instead of crashing.

**Boundary: already written down.** `docs/story-complete-integration-design.md` § 4.2 and § 4.3
state it: the universe holds what must be true and Sparkle holds how work moves; a phase is a
workflow artifact and never becomes a node; test commands, runners and framework specifics stay
in project config. Nothing further needed writing before 18a, and 18a did not change it.

---

## Phase 19 — Story Complete seams 1 and 4

**Pulled forward to sit alongside seam 2 (2026-08-13, Marc) — staged after it has been proven on
real work, same as before the move.** Rides Phase 18's 2026-09-16 resequence to the top of the
queue for the same reason (see that phase's header note) — it was already staged directly behind
Seam 2, so Seam 2 moving up moves this with it. **Seam 4's authoring half is blocked
on Phase 22** — do not wire self-reported evidence to a validator.

- [ ] **Seam 1 — context.** Replace Sparkle's curated per-command context loading with a
      universe-traversal pack compiler. Highest value per hour, proves the seam, and the effect is
      measurable immediately in token cost. **Supersedes Phase 11's conditional-loading audit** —
      a derived pack cannot drift from the spec the way a hand-maintained load list does, so do
      Phase 11's measurement first as a baseline, then let this replace the mechanism rather than
      fixing it twice.
- [ ] **Seam 3 — routing, `End-User Feature` tasks only.** Derive the complexity level from graph
      blast radius (nodes touched, rules governing them, arc boundaries crossed) instead of asking
      for or inferring an L1–L4 rating. Removes a guess, and makes the authoring requirement
      computed rather than declared — the only kind of exemption that doesn't rot. **Rides the
      Seam 4 tool call** — graph blast radius is a Story Complete computation Sparkle calls, not
      one it reimplements. `NFR/Infrastructure` blast radius is a different, Sparkle-native
      computation (files/rules touched, no graph) — see § Blocked.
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
      graft that live-challenge behavior onto `/sparkle:brainstorm` and `/sparkle:plan` against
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
      but it needs a real evidence corpus first, which seams 1–3 produce. **Blocked on Phase 22:**
      `evidence_count` is currently incremented by the reflecting agent reporting that a rule it was
      operating under was "relevant." Promoting that to a validator-enforced invariant converts a
      self-report into a hard gate. Fix the signal first. **Phase 6's observed error signals are a
      candidate fix** — gate failures, budget exhaustion, recovery-ladder invocations, skip
      violations, and replans are exit codes and counters rather than an agent's opinion of its own
      work. They are generated today and discarded.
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

---

## Phase 20 — Workflow graph III — the `make` lane and loops-as-declarations

**Shipped 2026-08-18 — see `CHANGELOG.md`.** Modelled `make` at node granularity
(`build.batch-each`, a bundled `build.integration-fix-each` for Step 7's tests+build+lint rather
than three separate loops, and `build.review-gate`/`build.review-fix-each`). Tightened fix-loop
budgets from 5/3/3 to 3/2/2 and added `investigation-guard.sh`'s **I8 (same-failure)** check,
which catches a loop guessing past the point where a retry is actually informed by the last
one. **The one negative finding worth keeping:** the recovery ladder — proved here as the
hardest case for loops-as-declarations — does not fit the schema. Each rung must resume the
*specific* node that lost its artifact, and the graph's provenance model is a flat sequence,
not a call stack, so there's no "return to caller" edge to express that. It correctly stays
prose (`agents/build-orchestrator-agent.md` § Recovery Ladder) rather than being forced into a
loop node — see `docs/workflow-graph-design.md` §9d for the full record.

---

## Phase 21 — Cache measurement (the effort sweep was dropped)

The effort-sweep half was dropped 2026-10-30 (Marc) along with Phase 89's model sweep: see
§ Dropped, "Phase 89's model sweep and what hung off it". What is left is lossy in the same way, so
neither item is safe before Phase 14 gives them an eval gate and Phase 15 gives them a baseline.

- [ ] Audit conditional loading of the four largest context files — `c4-iac-adapters.md` (21 KB), `observability-requirements.md` (20 KB), `phase-gates.md` (20 KB), `c4-term-extraction.md` (19 KB). Confirm each loads only for the commands that need it. **Removing a load is a capability bet** — it needs a before/after quality comparison, not inspection.
- [ ] Verify cache hits empirically rather than by inspection — `usage.cache_read_input_tokens` at zero across repeated runs means a silent invalidator, and the existing `cacheable-prompt-layout.md` convention has never been measured against a live run. Needs a live run (Phase 15) and the harness (Phase 14).

---

## Phase 22 — Outcome-based evidence

Phases 9–12 make gates deterministic. This phase asks a prior question: **where does Sparkle get information from outside its own inference at all?**

**The metric — grounding ratio.** For each gate that decides whether work proceeds, is the verdict derived from an external observation or from model inference? Evidence classes, roughly ordered by how hard they are to fake:

`execution` (a process ran, exit code) · `filesystem/git` (facts on disk) · `browser` (real DOM) · `human` (a person looked) · `runtime` (production reported) · `inference` (a model concluded)

**The finding.** Contact is concentrated in a narrow band around code execution and drops to near zero at both ends. Inside the build loop, 4 of 8 gates are genuinely grounded (TDD RED, tests green, build/lint, commit-guard) — that part is well built. **Deciding what to build** (complexity level, taxonomy lint, spec quality) and **learning whether it worked** (human verdict, UAT, production, post-merge) run almost entirely on inference.

Two lines make the case:

- **`commands/uat.md:84` — *"UAT findings are not pattern-extraction targets."*** Sparkle's most grounded observation — real Chromium, real DOM, real axe-core violations — is explicitly barred from the learning loop, while agent self-reports drive it.
- **`context/observability-requirements.md`** is 24 KB loaded by 9 files, mandating OTel signals, tracing, and structured logging, and `commands/plan.md:685` requires *"Observable Location is concrete (exact dashboard/log, not 'in metrics')"*. **Nothing ever reads it back.** Sparkle makes you name the dashboard, then never looks at it.

The chain, verified on disk: `context/agent-rules-loading.md` loads rules into the agents (REQUIRED FOR ALL SUBAGENTS) → those agents do the work → `agents/reflection-agent.md:341` has the reflection list rules *"relevant to this task's implementation"* → `commands/ship.md:263` treats that listing as confirmation and **increments `evidence_count`** → `commands/ship.md:278` resolves merges into the file with the **higher `evidence_count`** → Phase 8 promotes sufficient evidence into a `rule.` node **the validator then enforces**. *(Line refs current as of the Phase 24 rename/restructure — verify before acting; `commands/archive.md`'s equivalent lines were `:344–348`/`:362`.)*

Nothing in that chain tests whether following the rule produced a better outcome. `evidence_count` measures salience, not validity — a rule that is wrong but conspicuous outscores one that is right but quiet. The expiry rule compounds it: *"unreinforced rules expire after 90 days"* selects for **unused**, not **wrong**, so a wrong-but-followed rule is immortal.

**Two items were pulled ahead of the first at-scale project (2026-09-04) and have since
shipped — see `CHANGELOG.md`.** Capturing the human phase-gate verdict and deleting the
E2E learning exclusion (`context/verify/e2e.md`, formerly `uat.md:84`) didn't wait for the
rest of this phase, because they generate the outcome labels the rest of it correlates
against.

- [ ] **Do not wire rule promotion to the validator until `evidence_count` has an external signal.** This is the sequencing constraint on Phase 19's rule-promotion item, which the unification analysis calls the most defensible novel claim in the combined system.
- [ ] Re-base `evidence_count` on outcomes (13c) rather than on the reflecting agent's self-report.
- [ ] Confirm the injection scan in `/sparkle:rules-index` runs as a **write gate**, not a post-hoc index refresh (`commands/ship.md:321` runs it *after* the rules are written).

The cheapest reality is what the system already generates and discards. Ranked:

| | Source | Cost | Why |
|---|---|---|---|
| 1 | **Human gate verdict** | ~zero | **Done — see `CHANGELOG.md`.** The gate now records what it asks. |
| 2 | **Post-merge git archaeology** | ~zero | Git already knows |
| 3 | **E2E findings** | one line | **Done — see `CHANGELOG.md`.** No longer excluded; routed through `/sparkle:reflect`. |
| 4 | **Production telemetry** | real work | Needs a query path and a timing fix |

- [ ] **Ask git the outcome questions.** Sparkle already treats git as its database and never queries outcomes: was the commit reverted, hotfixed, or were the same files re-touched by a fix commit within N days? One `git log`, no new infrastructure, and a usable proxy for "we got it wrong."
- [ ] **Close the observability loop.** The task file already carries the Observable Location. Something must come back *later* and check whether the expected signal appeared — `/sparkle:reflect` runs before merge and deploy, so production data does not exist yet. This needs a deferred check (`/sparkle:outcome <slug>` or a scheduled sweep), not a tweak to reflect.
- [ ] **Make the ratio visible.** Each gate records an `evidence:` class alongside its verdict; `/sparkle:doctor` reports the run's grounding ratio; a task completing with zero grounded gates outside the test loop is flagged. A metric only changes behaviour when it is shown.
- [ ] **Adopt the decision rule:** when choosing between two improvements, prefer the one that raises the grounding ratio. That rule alone would have surfaced 13a, 13b, and 13c.

---

## Phase 23 — Behavioral prompt edits

These are the ones where guidance written for an earlier model now pushes the wrong way. Each is a prompt edit, not a code change.

> **`build-code-reviewer-agent` was split in 7.2.0 (Phase 61)** into `build-standards-agent`
> (conformance/security) and `build-adversarial-verifier-agent` (test-quality, evidence-based).
> The independence and severity-fast-path items below now target `build-standards-agent`; the
> line refs (`:955-964` etc.) are stale — re-locate against the renamed file. The adversarial
> half already runs procedurally independent (fresh hostile reviewer, evidence-anchored), so
> the "nondeterminism of agent-as-sole-reviewer" concern is narrower than it was.

> **Settled by Phase 9 (2026-08-16): the batch-test agent's investigation step is not
> verification scaffolding and is out of scope for the deletion below.** It is a precondition on
> acting — evidence gathered *before* an edit exists — not a re-check of work already produced.
> The distinction to apply while working this phase: delete an instruction to confirm something
> the model just did; keep an instruction to find something out before it acts.

**Two of the original five items are closed without an edit, and the audit that closed
them should not be re-run.** *Delete verification scaffolding* (audited 2026-08-20): the
graph phases' rewrites had already turned every "verify" hit in the named files into either
a script-backed gate or an explicit prohibition against re-verifying a subagent's work — no
self-directed "double-check what you just wrote" prose survived to remove.
`c4-verifier-agent.md`, flagged as "the whole agent", is structurally an independent
re-discovery agent and stays as designed. *Cap delegation* (same date): the ~50/~27 counts
were of the word "delegat*" and predate the current file content — it now appears once in
`build-orchestrator-agent.md` and not at all in `commands/design.md`, both having been
rewritten into fixed, closed-set dispatch pipelines. A numeric fan-out ceiling was
considered and deliberately not added: the dispatch surface is a prescribed list, not a
judgment call, so a ceiling would duplicate a constraint the pipeline shape already
enforces.
- [ ] **Re-examine `build-code-reviewer-agent` specifically.** The current Opus 5 delegation guidance says not to use subagents for review or verification, on the rationale that a cold critic re-derives context and returns *plausible* rather than *confirmed* findings. Most of Sparkle's reviewers survive that test on independence — the phase reviewer reads the committed diff and is told **not to trust any report**, the final reviewer reviews a whole-branch artifact no phase ever saw, and the spike adversarial agent reads only the file handoff. The code reviewer is the one that does not: it is by far the longest agent in the repo yet barely mentions running anything, so it is a read-only critic re-reading the diff its own pipeline just produced. Either give it the ability to execute — a reviewer that can run things earns its dispatch under any reading of the guidance — or shrink it and move the checks it performs into the deterministic gate. Settle it with 13d rather than in isolation. **External corroboration, 2026-08-17:** Addy Osmani's ["Agentic Code Quality"](https://addyo.substack.com/p/agentic-code-quality) makes the identical argument from the outside — a re-run of an agent-based review disagreeing with itself is "a coin flip," and a merge gate cannot be gated on one; the fix is the same one this item already proposes, moving the checkable subset into a deterministic gate and reserving the model for what only judgment can do.
- [ ] **Add a scope-discipline instruction** to the build and TDD agents. Opus 5 can widen a task beyond what was asked; the documented instruction reduces this to near zero without provoking excessive clarifying questions.
- [ ] **Add a corrections instruction** where output is user-facing. Opus 5 narrates its own self-corrections at length, which reads as thrash in a build log.
- [ ] **Check for any path that disables thinking.** With thinking off, Opus 5 can emit a tool call as plain text — the turn succeeds, the call silently never runs, and in an agentic loop that text pollutes later turns. Preferred fix is thinking on at lower effort, not thinking off. *(2026-10-22: Opus 5.5 does not accept `thinking: disabled`, per its [prompting guide](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-5#prompts-written-for-thinking-disabled), so this only matters for a dispatch pinned to an older model. Check for pins, then close it.)*
- [ ] **Handle a text-only end of turn in the build orchestrator.** Added 2026-10-22 from the same guide's [unattended runs](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-5#unattended-agentic-runs) section: 5.5 can end a turn with a progress report while work is still open. Treat that as a report, not as done. The ledger is already the checklist; if the turn ends with open entries and no stated blocker, re-prompt naming them, and stop after two or three automatic continuations so a stuck run ends and a human sees it. Check what `agents/build-orchestrator-agent.md` does today before changing anything.

- [ ] **Give severity a fast path to a human.** `build-code-reviewer-agent.md:955-964`: the only escalation triggers are iteration count (3) or "fundamental design flaw discovered" — nothing keys off *what kind* of finding it is. A hardcoded credential found on iteration 1 loops through the same automatic TDD-fix-retry as a formatting nit. Some findings should skip the retry loop and reach a human immediately, regardless of iteration count.

---

## Phase 24 — Workflow graph IV — remaining lanes

**Shipped 2026-08-18 — see `CHANGELOG.md`.** Modelled the genuinely-empty `map`/`ops` lanes
(10 nodes across `map.c4`, `map.spike`, `map.rules-index`, `map.ux-ingest`, `ops.ignite`,
`ops.doctor`, `ops.roadmap`, `ops.uat-init` — no provenance by design, since these are
task-independent). *Node ids as shipped; Phase 52's PR3 renamed the lanes and eliminated
`map` — see the reversal note in `docs/workflow-graph-design.md` §4.* Retired `commands/archive.md`'s insertion-order step numbers (its Mode B
was the one lifecycle command that never got the Stage-3 restructuring). **Resolved the
command's naming question structurally, not by taste:** the `learn`/`land` lane split showed
`/sparkle:archive` did six things under a name describing only one of them (the memory-bank
document lifecycle), so it was renamed **`/sparkle:ship`** — ~174 references updated
repo-wide, with the memory-bank vocabulary itself (`.sparkle/archive/`, "archive doc")
unchanged. See `docs/workflow-graph-design.md` §9e for the full as-built record.

---

## Phase 25 — Prove tests have teeth: a mutation check in both Iron Law fix loops

**The diff-scoped mutation check shipped 7.2.0 (2026-09-07)** inside
`build-adversarial-verifier-agent` (Phase 61), not `build-tdd-agent` — an independent grader,
running once per phase on the final diff. The survived-mutant contract is resolved: **log to
the Trust Ledger, don't block** (equivalent mutants make a zero-survivor gate unshippable).
What remains open here is the **secondary use**: a full-codebase mutation sweep for legacy
code no phase-scoped check ever ran against, and the documentation standard for what a
hardening run leaves behind (score report + survivors as backlog items + a score-trend line +
the mutation config as the only durable in-repo artifact). Those stay a line item inside
Phase 63's quality-engineering plan. The rest of this section is kept as design detail.

Follows directly from the NFR quality-dimensions conversation (2026-08-08; see § Blocked). **External corroboration, 2026-08-17:** Addy Osmani's ["Agentic Code Quality"](https://addyo.substack.com/p/agentic-code-quality) names mutation testing directly as one of the constraint types that make agent-generated code trustworthy ("generate variations of code, run it against the same tests, and make sure that people aren't sneaking bugs in"), checked here against Sparkle's own scoping rather than taken on the article's authority. Mutation testing has no presence anywhere in Sparkle — confirmed by search — and appears exactly once in Story Complete's bug-hunt notes as "considered, not run" (`docs/plans/bug-hunt-remediation-2026-07-21.md:590`). The original framing treated it as too expensive for anything but a version-boundary sweep. That's wrong once the scope is corrected: a full-codebase sweep is expensive; checking whether the tests a single TDD cycle just wrote would catch a fault in the code that same cycle just wrote is not — the same shape as `context/affected-test-selection.md`'s already-adopted pattern of running only affected tests inside a phase's fix loop, not the full suite.

**Why authorship time, not release time.** `docs/quality-engineering-strategy.md` bets that the TDD mandate plus a human review cadence catch thin tests, and names "a build that 'just works' with suspiciously thin tests" as a judgment call, not a check. Per this roadmap's own determinism ladder: *"if two competent reviewers would always agree on the answer, it is not judgment — it is a check nobody has written yet."* Whether a mutant survives is exactly that kind of question, and fixing a weak assertion is cheap while the agent that wrote it still holds the context — expensive once the phase has closed and someone else has to reconstruct why the test was written that way.

**Family resemblance to two existing items — this absorbs one of them, do not duplicate machinery.** Phase 2 (deterministic guardrails)'s characterization check (C4) proved one specific mutation — reverting a fix — makes its test fail on the parent commit; **folded into this phase 2026-08-16** rather than built as separate `commit-guard.sh` machinery (see Phase 2's retired characterization section for the transferred design questions). The dropped test-weakening check (§ Dropped) (flagged, not built) wanted to catch tests being weakened after the fact — deletions, added skips. A scoped mutation check generalizes both: instead of one hand-picked revert or watching a diff for deletions, it directly measures whether the test just written would catch an arbitrary small break in the code just written, at the moment both exist together.

**Shipped in 7.2.0 (design detail retained above), settled differently from the original sketch:**
the check runs **once per phase** in `build-adversarial-verifier-agent` (Step 8b), not on every
fix-loop iteration in `build-tdd-agent`/`build-batch-test-agent` — the final phase diff already
includes every fix-loop change, so the C4 fold holds at phase granularity with an independent
grader. Diff-scoped (mutate only the phase's changed production lines, run only the phase's
tests); per-language tool resolved the way Step 7 resolves build/lint; survivors **logged to the
`## Trust Ledger`, non-blocking** (a real defect an adversarial test exposes does block). Kept
separate from the § Blocked NFR quality-dimensions work.

Still open:

- [ ] **A full-codebase sweep remains a separate, secondary use** — auditing the existing suite's trustworthiness where no phase-scoped check ever ran (legacy code, or code written before this item exists). That's a one-off or periodic diagnostic, closer to how Story Complete's own bug-hunt notes used `mutmut` — aim it at a suspect module, not a standing gate. Worth a line in the NFR quality-dimensions report if that work gets built, but not a reason to wait on building it here.
- [ ] **Documentation standard for what a hardening run leaves behind — applies to the sweep above, whenever it's run.** Mutants are ephemeral: generated and killed in a throwaway context, then discarded, same as any other harness finding is never the raw scratch work. What persists is metadata about the run, mirroring how Phase 28 and the NFR quality-dimensions work in § Blocked already treat their own findings (report + log + trend, not code): a mutation score report (score, killed/survived counts, per-file breakdown) archived as a CI artifact, never committed as source; survivors as the actual signal — killed mutants just confirm existing coverage and are discardable, survivors get logged (line ref + diff snippet + what the suite missed) in the report or as a backlog item; a lightweight score-trend record per run/module, the same shape as a coverage trend line; and the mutation config itself (mutators, excluded files/lines, one justification per exclusion) as the only durable in-repo artifact. One narrow, explicitly bounded exception: a handful of curated survived-then-fixed mutants may be kept as regression tests, tagged `// regression: killed mutant that flipped this boolean` — not license to commit mutants at scale. No branch, worktree, or PR should ever carry the full generated-mutant set; combinatorial volume, no review value.
- [ ] **A `doctor` check for whether the sweep above has ever run, advisory only.** The mutation
      config file the bullet above already designates as "the only durable in-repo artifact" is
      itself the project-level indicator — nothing new needs inventing to get one. Per language
      (same table `build-adversarial-verifier-agent.md` already resolves against: `mutmut`,
      Stryker, PIT, `cargo-mutants`, `go-mutesting`/`gremlins`), check whether that tool's config
      exists. Absent → **ℹ INFO**, `no mutation baseline established — run a one-off sweep
      (ROADMAP.md Phase 25)`. Present → report the score-trend record's most recent date if the
      bullet above's trend record exists. **Must stay INFO, never YELLOW/RED** — the bullet above
      is explicit that this is "a periodic diagnostic, not a standing gate," and a blocking check
      would contradict the restraint it's promoting.
- [ ] **A place for a project to say it's done this, mirroring `### Test Commands`.**
      `templates/standards-template.md`'s Testing Patterns section has no mention of mutation
      testing today, despite the per-language default-tool table already living in
      `build-adversarial-verifier-agent.md`. Add a `### Mutation Testing` subsection there —
      tool, command, config path, baseline-established date — the same shape as the existing
      `### Test Commands` block. This is the promotion point: the file every Sparkle-using
      project already fills in gains one honest question, no new command required.

---

## Phase 26 — Prose polish

**Shipped — this phase is closed.** The mechanical passes landed first (`subagent` spelled one
way, `Memory Bank` capitalization settled, 95 over-60-word sentences rewritten). Then the Lens 5
(Phase 44) read ran as four shards on 2026-08-24 — `agents/` (40 files), `context/*.md` top-level
(36), `context/{levels,build-steps,ignite,c4-steps}/` (29), `templates/` (28 Markdown + 4 other) —
producing **43 findings** (30 class 1, 4 class 2, 5 class 3, 2 class 4, none in classes 5–6), and
**all 43 were fixed the same day in v4.26.2** (`CHANGELOG.md`; commit `d9a877d`). Shard 1
(`commands/`, 19 files, five class-1 findings) had already shipped 2026-08-05.

The per-shard reports in `.untracked/` (`lens5-shard{1,2,3,4}-*-report.md`) are historical:
Phases 52 and 61 have since renamed or removed several of the files they name
(`auto-build-*`, `build-code-reviewer-agent.md`, `creative-architecture-agent.md`). The
"re-read `templates/` after the fixes land" follow-up is dropped — Phases 52, 61, and 69 have
each reworked those files since, so a 2026-08-24-scoped re-read is moot; template prose hygiene
now rides Phase 69's rework of what `/sparkle:ignite` produces.

**What the read established, kept because it is recorded nowhere else:** grammar and syntax came
back sound across the whole surface — zero doubled words, no encoding damage, no article-agreement
errors, complete sentences, consistent tense. The defects were a different class than expected:
the files *disagreed with each other* (a stated retry budget of 3 where the orchestrator
dispatches 2; a workflow banner naming a command that does not exist), and each disagreement is
a place an agent picks the wrong branch and does the wrong work.

Mechanical detection catches doubled words, unbalanced fences, encoding damage, broken paths,
terminology drift, and sentence length. It cannot catch awkward phrasing, unclear antecedents,
subject–verb disagreement across a long clause, or a sentence that is grammatical but says the
wrong thing. A genuine line-by-line read of the full ~32,000 lines is a separate, larger job —
worth scoping only if a later pass turns up more than it should.

---

## Phase 27 — Subagent roster audit: measure by turns removed, not by count

The field's advice on subagents reads as contradictory because two different moves share one name, and they have opposite economics:

| Move | What it is | Evidence |
|---|---|---|
| **Decomposition** | Split shared-context work across specialists | Multi-agent uses **~15× the tokens of a chat** (single-agent ~4×); fan-out pays off *only* when agents work independently and each returns a 1,000–2,000-token summary. Shared-context coding is explicitly a poor fit. Cognition's *"Don't Build Multi-Agents"*; Warp and nFactorial reverted. A ~100-line single agent scores >74% on SWE-bench Verified |
| **Isolation / tiering** | Move work to a cheaper model, or keep observations out of the parent's context | `docs/orchestrator-cost-findings.md` — **−52% to −61%** per Level-3 build ($119.94 → $46–57). Observation masking cut cost **52.7% with a slight quality gain**, because observations are ~84% of a turn |

**Sparkle's measured win was tiering, not decomposition** — and the repo already acted on the skeptical side: this is *"the ~15× anti-pattern,"* which is why the Test Writer + Coding merge and the 3-deep test tree flattening happened.

- [ ] **Adopt the metric: does a subagent remove more parent turns than it adds?** Prefix size is nearly free (~96% `cache_read` at 0.1×); turn count is the cost driver. A dispatch replacing eight parent turns wins even with a fat cold start; one replacing a single turn is pure loss. This is measurable via the harness's `$/turn` × `turns` split (Phase 14 (the benchmark harness)) and is the honest answer to "is this agent worth it."
- [ ] **Audit the roster against it** once the harness exists. Clear passes today: `build-batch-test-agent` (observation-heavy, returns a one-line summary — textbook), `build-verifier-agent`, the spike lanes, `c4-code-agent`, the UAT walkers. Questionable: `build-documentation-agent`. (`auto-build-phase-reviewer-agent`, the other name on this list, was deleted with `/sparkle:auto-build`.)
- [ ] **Evaluate `/sparkle:close` as a decomposition candidate once the metric exists.** `commands/close.md` (was `commands/ship.md`; 745 lines at the Phase 24 restructure, 735 after Phase 101's rename and cleanup trim — the trim moved cleanup text, it did not cut the learning section — verify current count before acting) is a mechanical, well-defined pipeline that dispatches no subagent at all — its § Rule extraction (`:214–333`) extracts learnings from the capture (and a reflection, when there is one), merges overlapping rule files, expires stale bullets, promotes validated rules, prunes long files, and reindexes, entirely inline in the main conversation. That is the same shape of work already isolated elsewhere (`c4-glossary-aggregator-agent` for file-merging, `build-documentation-agent` for doc updates) — close just never got one. A real candidate by the metric above (batch text-processing, easy to summarize on return), but **do not build it without the measurement** — same discipline as the line below. **Phase 101's trim is done (the rename, and worktree and orphan cleanup running on their own), so measure `commands/close.md` as it stands.** Noted as a candidate only; not decomposed.
- [ ] **Do not decompose further** without a measurement. Adding specialists is the move the evidence is against; adding tiers is the move it supports.
- [ ] **Benchmark any new tier before shipping it, never after.** The precedent is `/sparkle:auto-build`, removed in Phase 52 without ever being measured: Part 8 labelled its tier extension *"projected, not yet benchmarked"* and added a **fourth** level (command → auto-build orchestrator → build orchestrator → workers) on an argument by analogy from the single-phase result. The single-phase −52% to −61% was measured; the extension never was, and it shipped anyway. A tier justified by analogy, running where no human looks until the end, is the most expensive place to be wrong — so this audit gates *additions*, not just the existing roster.

**Sequencing note:** the human-verdict item above should land **before Phase 15 (prove it works)**. A first real run whose human verdicts are not captured throws away the most valuable data this project will ever generate, and produces an anecdote instead of a baseline.

**Build it as Phase 6 (workflow graph I)'s first provenance entry, not a standalone field** (`input: {class: human, …}`). It is the same data — a recorded input explaining why an edge was taken — and implementing it twice means reconciling two shapes later. This makes 13c item 1 the one item whose "needs no integration" status above is now conditional: it is trivial alone, but cheaper and better as part of 18a if 18a is close.

---

## Phase 28 — Agent descriptions

A full prompt audit of the ~32,000-line instruction surface, run 2026-08-05 against the four anti-pattern groups. **The surface is in better shape than expected, and the one systemic finding points the opposite way from intuition: the prose needs to get longer, not shorter.**

Cruft is not length. Every item below is a specific dated or under-specified instruction, not a word count.

Every agent description follows one boilerplate shape and runs 17–26 words, roughly a single sentence:

> `Code quality + security review for the /sparkle:build workflow. Dispatched by sparkle commands — not for general use.`

Three separate problems compound here, and descriptions are load-bearing: they are how Claude chooses which agent to dispatch.

- [ ] **Add trigger conditions.** Every description says what the agent *is*; none says *when to call it*. Prescriptive "call this when…" descriptions are documented as giving measurable lift over descriptions that only state function — and the lift is larger on the current models, which reach for tools more conservatively than their predecessors. This is the single highest-value prose change available.
- [ ] **Reach the documented minimum.** Three to four sentences is the floor for a tool or agent description; these are at one. Under-description is the most common failure mode in tool definitions, and the fix is **more** text: what it does, when to use it, when *not* to, and what it does not return.
- [ ] **Cut the repeated boilerplate — for a reason that isn't tidiness.** *"Dispatched by sparkle commands — not for general use"* appears in ~27 descriptions. Descriptions are truncated when many skills are discovered, so this shared tail is exactly the text that survives while the distinguishing words get cut. Lead with what discriminates this agent from its neighbours; the routing note earns its place only if the truncation budget allows.

Worked shape for the rewrite:

> `Reviews a completed build phase for correctness, security, and pattern compliance before commit. Call this after the TDD and batch-test agents report green and before anything is pushed. Returns a structured verdict with Critical/Important/Minor findings keyed to file and line. Do not call it for design review or for work that has not yet compiled.`

- [ ] **Audit numbered-step density against how fragile each sequence is.** `build-orchestrator-agent`
      (30 step blocks) is orchestration where order genuinely matters — prescriptive scripting is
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

## Phase 29 — Domain health at version boundaries

The system-test altitude of the futures ladder in Phase 5.

**Sparkle already builds the inventory this needs.** The C4 pipeline produces the ontological spine — entities, glossary, bounded contexts, component relationships. What it does not do is stated in its own header (`commands/c4.md:12`): *"This is a documentation phase."* C4 **describes** structure; the c4-verifier checks coverage, drift, and marker integrity — *"is the documentation faithful?"*, never *"is the architecture good?"*

- [ ] **Add an evaluative pass over `.sparkle/c4/*`** — duplication and near-duplication across components, conceptual unbundling candidates, shared-substrate opportunities, capability decomposition, Ubiquitous Language drift. A **consumer of existing artifacts, not a new codebase walker**; the expensive walking is already done and cached by content hash.
- [ ] **Emit markdown into `.sparkle/`**, not HTML. A report Sparkle writes has to be readable by `/sparkle:plan`, diffable in a PR, and greppable — HTML is none of those. (The standalone skill's HTML form stays as-is; that is a human-consumption format and a different product.)
- [ ] **Hang it on the version boundary in `/sparkle:roadmap`.** `.sparkle/roadmap/versions/` already exists, and a domain-health pass at a version boundary produces exactly what the next version's roadmap takes as input — the same relationship 17c has to a single task, two altitudes up.
- [ ] **Feed Phase 16 (glossary teeth) from it.** The glossary-drift half of this analysis is the same question Phase 16 (glossary teeth)'s linter asks; the version-boundary pass is where newly-observed terms get proposed for ratification rather than accumulating as violations.

---

## Phase 30 — C4 as the SDLC spine: progressive artifacts gate discovery and development, not just the creative phase

*Restated 2026-10-30 (Phase 97): this phase's graph dependency is gone. The two "nodes" below are steps in
`/sparkle:plan`'s flow, and "Level" means a Scout `fast` or `full` task.*

Raised in review, checked against the repo rather than taken on the premise. Four claims to check: C4 pairs with DDD; the C4 creator advises Context/Container before Component/Code; existing tooling (Structurizr) should be seriously evaluated; C4 needs to be reasoned about alongside Sparkle, Story Complete, and Wardley Mapping. Verified 2026-08-09 — findings split two ways, and the split is the useful result.

**Finding 1 — Sparkle's C4 is bottom-up by design, and that's the wrong direction for exactly the population it never runs against.** `commands/c4.md:2,8` states the order plainly: *"Code → Component → Container → Context) bottom-up"*, *"Designed for enterprise-scale brownfield codebases where a complete file-level mapping is needed before higher-level architectural understanding can land."* That's a defensible reversal of Simon Brown's advised Context-first order — you cannot accurately diagram a system's boundary from outside if nobody wrote it down and the only ground truth is the code. **But nothing runs the other direction.** `agents/design-architecture-agent.md` — the one place Sparkle does forward design, before code exists — has **zero C4 references** and produces no Context/Container-level artifact (checked 2026-08-09, confirmed empty). A new feature's bounded context gets decided in prose during `/sparkle:design`, never as a C4 Context/Container sketch, and the first C4 artifact for that code shows up later, inferred bottom-up from whatever got built. Brownfield reverse-engineering is the right call for existing code; greenfield/new-feature work is exactly where Brown's top-down order applies, and Sparkle has no seam there at all.

**Finding 2 — DDD's noun is present; DDD's practice isn't.** `bounded context` appears in 14 files, including a `c4-glossary-aggregator-agent.md`-generated "Bounded Contexts" table — but it is a byproduct of the bottom-up code walk, produced *after* the fact, never a strategic-design input decided *before* implementation. That's DDD's vocabulary without DDD's sequencing. `agents/spec-writer-agent.md` — the other place a bounded context would matter, since it authors the specs that become tasks — has zero DDD or bounded-context references either (checked 2026-08-09). The two ends that should bracket a bounded-context decision (spec authoring, architecture design) don't use the term; the one place that does (the C4 glossary) only observes it after code exists.

**Finding 3 — Structurizr: corrected 2026-08-09 after review challenged the first pass, and the correction changes the recommendation, not just the wording.** The original draft framed the objection as cost/infrastructure — *"Structurizr Lite/cloud requires running or hosting a workspace server."* That conflated two different products. **Structurizr Lite is free and open source, full stop** — it's the separate, multi-user *Structurizr Server* (on-premises, license priced per installation by annual unique users) that costs money, and Sparkle's use case is one workspace per consumer project, which Lite covers with no catch ([Lite docs](https://docs.structurizr.com/lite), [server pricing](https://docs.structurizr.com/server/pricing)). Cost was never the real question, and it was wrong to frame it that way.

**The actual friction — a DSL needing its own render step, outside the git-diffable-markdown model — is also weaker than first assessed.** The Structurizr CLI exports the DSL straight to Mermaid, and its coverage answers Finding 3's own diagram-type gap: System Landscape, Context, Container, Component, **Dynamic, and Deployment** all export ([export docs](https://docs.structurizr.com/export), [Mermaid export](https://docs.structurizr.com/export/mermaid)) — closing the two missing diagram types below as a side effect, for free. That means the real integration shape isn't "markdown vs. DSL," it's **"author DSL, export Mermaid, commit the Mermaid"** — output lands in the exact format the existing templates and agents already read, no new format for any agent to learn.

What's still a real, non-zero cost: the export step needs a Java runtime in CI/local dev, and the workflow-graph phases already commit to *"structure in the graph, prose in markdown, **no generation step**"* for a structurally similar problem (the workflow graph) — specifically to avoid a generated artifact drifting from its source. Introducing a generation step for C4 while explicitly rejecting one for the workflow graph, in the same roadmap, needs a stated reason rather than silence. The reason available: `/sparkle:c4` is already idempotent and hash-gated (`commands/c4.md:10`, re-runs only re-walk directories whose content hashes changed), so a DSL→Mermaid export slots in as one more idempotent, hash-gated stage in a pipeline already built to be one — not the same category of risk a generation step would be inside the workflow graph, which Phase 20 deliberately keeps hand-authorable with no build step at all.

- **Single-workspace-model.** Structurizr generates all 4 (now potentially 6, with Dynamic/Deployment) diagrams from one DSL source, so levels structurally cannot drift from each other — a stronger guarantee than Sparkle's current detect-after-the-fact approach: 4+ levels of markdown written separately, drift caught later by `c4-verifier-agent`'s content-hash comparison (`agents/build-orchestrator-agent.md` Step 8).
- **The fit that matters most: this pairs directly with Finding 1's actual gap, not with the bottom-up pipeline.** `c4-code`/`c4-component` infer structure *from* code — Structurizr doesn't reverse-engineer, it authors structure prospectively. So the plausible integration isn't replacing the brownfield walk; it's giving `design-architecture-agent` a DSL-authoring seam for **new** bounded contexts, exported to Mermaid for the docs, with the existing bottom-up walk + `c4-verifier` drift check becoming the mechanism that catches when built code diverges from declared design.

**Finding 4 — Story Complete and C4 have never been reconciled, and shouldn't be yet.** Story Complete's universe (`story.`/`arc.`/`rule.`/`scene.` nodes) explicitly *"forbids concrete technology in nodes"* (see Phase 19's boundary note) — the opposite pole from C4, which exists to document concrete architecture. Phase 29 already plans to consume C4 artifacts for a domain-health pass, and Phase 19's seam 4 will have `spec-writer-agent` author typed nodes against Story Complete's schema — but nothing states whether a C4 "bounded context" and a future Story Complete `arc.` boundary name the same partition or two different ones. Worth recording as an open question, not solving here: Phase 19's seam 4 hasn't landed, and reconciling terms against a schema that doesn't exist yet is a guess, not a design.

**Finding 5 — Wardley Mapping: no existing reference, and no demonstrated gap it uniquely fills.** Being honest about merit rather than adding it because it was named: the judgment Wardley's evolution axis formalizes — genesis/custom-built/product/commodity, i.e. build vs. buy — is already made, qualitatively, by the spike system's **ADOPT / BORROW / TRAP / DEFER** verdicts (`agents/research-synthesis-agent.md:30-37`, evidence-gated per `:39-41`). That machinery is exactly what Finding 3's Structurizr question should route through. Recommend **DEFER** on Wardley itself: adding a third mapping notation on top of C4 (structure) and the glossary (vocabulary) needs a concrete recurring question the spike system can't already answer, not a hypothetical one.

**Reframed 2026-08-19 — from a creative-phase enhancement to a lifecycle gate.** The items below (pre-reframe) treated the top-down seam as something `design-architecture-agent` does when a design decision was flagged — additive, opt-in, invisible unless Level 3-4 routes through `/sparkle:design` anyway. Raised in review again: the four C4 levels map cleanly onto Sparkle's two loops already — Context/Container answer *"what are we building and where does it sit"* (the discovery loop: `spec.intake` → `spec.plan` → `spec.design`), Component/Code answer *"how is it actually built"* (the development loop: `build.phase-each` → `build.build`) — and a PR reviewed as a stack of four altitudes, each individually diffable, is a direct instance of Lens 4's Route principle (`docs/guiding-principles.md` § Lens 4): tell the reviewer which altitude actually moved instead of making them infer it from a code diff. That reframes the artifact from *documentation `/sparkle:c4` happens to produce* to *the thing the discovery and development loops are gated on reaching* — a materially bigger claim than the original spike scope, checked below rather than assumed.

**The linkage mechanism — link to an existing construct, or the gate builds one.** A task declares which C4 construct(s) it touches or introduces; the task file cannot enter build without linking to something that resolves in `.sparkle/c4/`. Two paths satisfy the link, and both are the SAME node — this is not a manual choice the task author makes and the gate checks separately:

- **Existing code, undocumented** (the construct exists on disk, `/sparkle:c4` just hasn't walked it): the gate dispatches a scoped `/sparkle:c4 --scope <touched-path>` — already idempotent and hash-gated (`commands/c4.md:10`), so this is cheap even run per-task.
- **Genuinely new bounded context, no code yet**: the gate dispatches `design-architecture-agent`'s top-down DSL seam (the pre-reframe items below, unchanged) to author the Context/Container structure prospectively, exported to Mermaid into the same templates the bottom-up walk writes.

Either way the task file's declared construct resolves to a real doc before the discovery loop's gate passes — **"retroactively created" is not a fallback path, it is the same mechanism as "linked," just with one extra dispatch when the doc doesn't exist yet.** A task is never blocked waiting on a human to backfill documentation; the gate backfills it.

**Scope, graduated by level — this is the one place a flat "all new tasks" reading would cost more than it buys.** `spec.complexity-fork` (`graph/workflow-graph.yaml:199`) already sends Level 1 straight to `build.build` with no plan at all — a Context/Container linkage requirement sitting in front of that would reintroduce exactly the ceremony-for-simple-work the level system exists to avoid (Phase 40's same objection, one altitude up). The C4 levels don't all cost the same to satisfy, so the gate doesn't apply to all of them uniformly:

| C4 level | Required at | Why this level |
|---|---|---|
| Code | **Every task, including Level 1** | The bottom-up walk is already near-free per directory (idempotent, hash-gated) — this is the part of the user's proposal that costs almost nothing to make universal. |
| Component | Level 2+ (anything with a `spec.plan`) | Cheap, and Level 2+ already produces a plan the component-level construct can attach to. |
| Container / Context | Level 3-4, and Level 2 only when `spec.design-fork` flags it | The expensive path — a full bottom-up subtree walk or a prospective DSL authoring pass. Gated exactly where `/sparkle:design` already gates today, so no task gains a NEW gate it didn't already clear; the gate that exists gets a C4 artifact requirement added to it. |

**Where it sits.** Two new steps in `/sparkle:plan`'s flow, after the plan check and before any design task:

- `spec.c4-gate` (kind: `gate`) — inserted between `spec.plan-gate` and `spec.design-fork`. Reads the task file's `**C4 Constructs**` field, resolves each slug against `.sparkle/c4/`. All resolve → continue. Any miss → route to `spec.c4-retrofit`. `skip_when: complexity_level_1` for the Container/Context check (Code-level linkage still runs, per the table above, but through `build.phase-gate`'s cheaper path, not this gate).
- `spec.c4-retrofit` (kind: `work`) — dispatches the bottom-up scoped walk or the top-down DSL seam per the linkage mechanism above, then loops back to `spec.c4-gate` for re-resolution. Bounded like every other loop in the graph (a ceiling, not an unbounded retry — same discipline `build.batch-each` already applies).
- Phase approval (the human approving a built phase) gains a Component/Code-level refresh step: dispatch `/sparkle:c4 --refresh-from component --scope <phase's touched paths>` before the phase closes, piggybacking on `build-documentation-agent`'s existing post-phase memory-update dispatch rather than adding a new agent call.

**Review as a C4 stack — settled 2026-08-19, specified in `pr-conventions.md` § 2.6.** Not one summary beat but altitude-scaled, conditional content: each C4 level a change reached (Component / Container / Context — Code is what the existing diff already covers) gets its own minimum write-up, sourced from the `/sparkle:c4` manifest's before/after hashes, never hand-typed. A level the change never reached is **omitted, not stubbed** — the same convention `task-template.md` already uses for its Feature-Type-conditional blocks, which is what keeps this from being the four-heading-always-renders checklist shape `pr-conventions.md` § 1.3 already rejected once (`ROADMAP.md` Phase 1b's history). A routine bugfix renders nothing here; a new bounded context renders all three rows, deepest at whichever altitude the actual decision lived.

**Rollout discipline — advisory before hard gate, per Lens 1's own measurement requirement.** `spec.c4-gate` ships first as `halt_on_fail: false` — it reports an unresolved construct in the run output and lets `spec.c4-retrofit` fire automatically, but does not block a task that skips linkage entirely during the rollout window. Flipping to `halt_on_fail: true` is a **separate, later decision**, made only after Phase 14's benchmark harness has measured the added cycle time against the reviewer-load reduction Lens 4's Route section predicts — the same "name the turns-removed measurement, or record it as a candidate pending that measurement" discipline `guiding-principles.md` § Lens 1 already requires of any new decomposition. Added to the dependency spine: **30's hard-gate promotion is blocked on 14.**

- [ ] **Add a `**C4 Constructs**` header field to `task-template.md`**, alongside `**Roadmap**` — one or more slugs referencing `.sparkle/c4/c4-context.md` / `c4-container.md` / `c4-component-*.md` entries, or `N/A — Level 1 (code-level only)`.
- [ ] **Add taxonomy rule T-011** (`context/taxonomy-linter.md`, next available slot after T-010): the field must be present and non-empty for Level 2+ tasks; ERROR severity, same enforcement path as T-002/T-005 — a script check, not a reviewer's judgment call, per the determinism ladder's placement test.
- [ ] **Add the C4 gate and the C4 retrofit as steps in `/sparkle:plan`'s flow**, per the placement and skip rules above (the graph file this once edited was removed in Phase 97). `scripts/reference-guard.sh` and `taxonomy-lint.sh` stay green.
- [ ] **Extend the phase-approval step's dispatch to include the scoped Component/Code refresh**, reusing `build-documentation-agent`'s existing post-phase call rather than adding a new dispatch point.
- [ ] **Give `/sparkle:design`'s architecture agent a top-down C4 seam, authored as Structurizr DSL.** When a task's blast radius touches a new or existing bounded context (per the glossary), have `design-architecture-agent` draft or update the Context/Container structure for that work as DSL, **not** hand-written markdown — this is the direct fix for Finding 1/2 (decide the boundary before code) using the format Finding 3 identifies as the closest fit, rather than reinventing a second Context/Container authoring convention natively. This is `spec.c4-retrofit`'s top-down path.
- [ ] **Export DSL → Mermaid via `structurizr-cli` and embed the output in the existing C4 markdown templates.** No new format for any agent to read; the templates already contain the same Mermaid C4 macro vocabulary the exporter emits.
- [ ] **Reconcile forward-declared boundaries against the bottom-up walk, using the mechanism that already exists.** When C4 re-walks a directory the task touched, diff the inferred container/bounded-context against the one `/sparkle:design` declared going in via DSL. A mismatch is a real signal — feed it into `c4-verifier-agent`'s existing drift report rather than building a second one.
- [ ] **Spike the specific pattern above, not a generic "evaluate Structurizr."** Per Finding 3, what needs checking is narrower than a tool-adoption call: (a) the CLI/Java footprint in CI and local dev, (b) whether an LLM agent authors correct, buildable DSL reliably, (c) whether the exported Mermaid is a drop-in match for the templates' existing macro usage. Route through `/sparkle:research` and an ADOPT/BORROW/TRAP/DEFER verdict — this is exactly the evidence-gated decision that machinery exists for.
- [ ] **Do not use Structurizr, or any generation step, on the bottom-up brownfield walk (`c4-code`/`c4-component`).** That pipeline infers structure from code that already exists; Structurizr authors structure prospectively. The two are complementary, not substitutable — scope the spike to the top-down/creative seam only.
- [ ] **Wire body composition to actually populate § 2.6** once the C4 gate's manifest-diff plumbing exists — `/sparkle:ship`'s body-assembly step (`context/ship/merge-and-pr.md`) reads the pre/post manifest hashes for the task's linked C4 Constructs and renders only the rows that changed.
- [ ] **Add the `pr-body-guard.sh` blocking check** — a claimed level must match the manifest diff, an omitted level must correspond to an actually-unchanged hash — only after the above is reliably derivable. Do not ship a checkable field before the thing that checks it exists.
- [ ] **Ship the C4 gate advisory-only first** (`halt_on_fail: false`); do not flip to a hard block until Phase 14 has measured it. This is the phase's single biggest cost risk, and the rollout is the mitigation, not a footnote.
**The Story Complete / C4 vocabulary question is not a Phase 30 deliverable** — it was
relocated to Phase 19's own checklist on 2026-08-23, and the resolution belongs to Seam 1's
vocabulary routing. Look for it there, not here.
- [ ] **Do not start Wardley Mapping work.** No open item here; Finding 5 is the recorded reasoning so the question isn't re-raised without new evidence that ADOPT/BORROW/TRAP/DEFER is insufficient for a specific recurring build-vs-buy case.

**Not in scope:** rewriting the bottom-up brownfield pipeline (Finding 1's brownfield justification holds on its own merits) or building a new cross-context-mapping notation — DDD's *sequencing* is the gap, not DDD's *vocabulary*, which the glossary already carries. Also not in scope: making the Container/Context gate universal across all complexity levels — the graduated table above is the considered answer to that question, not an oversight.

---

## Phase 31 — Reversibility decay: pricing two-way doors before they lock

Added 2026-08-10, source: [fffej, "Two-way doors sometimes lock behind you"](https://fffej.substack.com/p/two-way-doors-sometimes-lock-behind). **The core claim: the cost of reversing a decision is not fixed at the moment it's made — it rises as the system evolves around it, and can cross from cheap to prohibitive without any single change being the cause.** A decision correctly called a two-way door on day one can be, in effect, a one-way door by month six, with nobody having decided to close it — every service that starts reading a flag directly, every dashboard that queries a "temporary" table, every integration that assumes today's shape, raises the price of walking it back. Framed as a futures liability rather than a fixed-strike option: it starts at zero and only ever accrues, so the option was never free, it was just unpriced. That is 17b/17c's argument (structure damage compounds invisibly across PRs) applied to a single class of decision instead of file size or import count.

**Explicitly not a `/sparkle:design` feature.** An earlier framing of this phase modeled it on ADRs living under `creative/`, but most of the reversibility-bearing decisions in *this repo* were never routed through a creative phase at all — the branch-per-task model, `agent-rules/_learned/`, the slug-as-task-ID convention (`context/slug-rules.md`) — so a mechanism that only fires when `/sparkle:design` ran would miss the majority of what it's for. The note has to be attachable wherever a decision is actually recorded, not owned by one command.

- [ ] **Define a Reversibility Note as a convention, not a new file type.** A short block — *assumption*, *condition that must hold for the exit to stay cheap*, `last-checked`, `status` — attachable to whichever document already carries the decision: `creative/<slug>-*.md` when a creative phase produced it, the existing **Trade-offs** field in `architecture.md`'s Design Patterns Used section (`templates/architecture-template.md`) when it's architectural but didn't route through creative, or `/sparkle:reflect`'s `### Technical Debt & Future Work` section (17c) when the decision was made ad hoc mid-build. One shape, three legal homes.
- [ ] **`status` is three-valued: `still reversible` / `intentionally closed` / `needs review`.** The article's "accept strategic closure" point matters most here given the workflow-graph phases' whole thesis (adoption over capability, surface-area removal over addition): Sparkle already spends effort re-explaining conventions nobody intends to revisit. Flipping a note to `intentionally closed` is a one-line edit that stops future re-litigation; it is the mechanism, not a side effect of it.
- [ ] **Feed it through the futures ledger (17b) instead of building a second tracking mechanism.** A Reversibility Note is a futures-ledger component exactly like files-over-500-lines or import count — append-only, git-backed, promoted to a roadmap item on threshold crossing (17b's own pattern). The threshold here is staleness or a violated condition, not a size number.
- [ ] **A doctor check surfaces staleness, not judgment — determinism-ladder Tier 0/1, never Tier 3.** Whether the assumption still holds is taste (stays human, per this document's own placement test at the top). What doctor *can* check mechanically: `last-checked` older than N days, or — where the condition is itself a grep-able fact ("no service may read flag state directly") — a direct violation scan. Files alongside the check class Phase 11 (cut context weight) already proposed adding to `/sparkle:doctor`; do not build a parallel check surface for it.
- [ ] **Do not add a command.** Everything above is a field convention plus one doctor check. A `/sparkle:reversibility` command would be exactly the surface-area growth the workflow-graph phases argue against, for a phase whose own thesis is that most doors close from neglect, not from a missing workflow step.

---

## Phase 32 — The journey template

**Shipped 2026-08-21.** `templates/journey-template.md` recreated for hand-authored, cross-task
journeys, and `commands/uat.md`'s journey-resolution dead end now names it directly. See
`CHANGELOG.md`.

---

## Phase 33 — Large-codebase features: the remainder

Audited against [Set up Claude Code in a monorepo or large codebase](https://code.claude.com/docs/en/large-codebases) on 2026-08-05. Sparkle is a plugin, so every item lands twice: on Sparkle's own 32,000-line repo, and — more importantly — on what Sparkle *provisions into consumer projects*. A consumer running Sparkle on a monorepo inherits Sparkle's choices.

**Six native features have zero references anywhere in the repo:** `claudeMdExcludes`, `worktree.sparsePaths`, `worktree.symlinkDirectories`, `permissions.additionalDirectories`, `--add-dir`, and path-scoped `.claude/rules/`. Sparkle reimplements parts of what these do in prose, and skips the rest.

- [ ] **Sparse-checkout the worktrees Sparkle creates.** `context/git-operations.md` shells out to `git worktree add` for every `feature/*` and `task/*` branch, producing a **full tree copy per concurrent feature** under `~/sparkle-wt/<repo-slug>/`. On a large repo with several features in flight that is the single largest disk and setup-time cost in the workflow. ⚠️ Note the native `worktree.sparsePaths` setting **will not fix this on its own** — it governs worktrees *Claude Code* creates (the `--worktree` flag, subagent isolation), not ones a plugin creates by shelling out. Sparkle has to either call `git sparse-checkout` itself after `worktree add`, or hand worktree creation to the native mechanism and inherit the setting.
- [ ] **Symlink heavy dependency directories** rather than duplicating them per worktree (`node_modules`, `vendor`, `.venv`). Same reasoning, same fix location.

- [ ] **Teach `/sparkle:ignite` to layer CLAUDE.md by directory.** `templates/CLAUDE-template.md` produces exactly one root file, with no mention of subdirectories, packages, or monorepos. That is the specific anti-pattern the guidance opens with: a single root file either grows to cover every subsystem or stays too generic to help. Init already detects project structure during brownfield exploration — it should offer a per-package file when it finds one.
- [ ] **Add `Read` deny rules for checked-in generated and vendored code.** Init's permissions merge is otherwise exemplary (deep-merge, never overwrite, preserves user entries), and it already writes a `deny` array — but nothing blocks `dist/`, `build/`, `*.generated.*`, or vendored SDKs that are committed rather than gitignored.
- [ ] **Recommend a code-intelligence plugin during init.** Symbol lookup through a language server replaces many file reads and greps. Init already detects the ecosystem for dev-tool permissions, so it knows which language server applies.
- [ ] **Handle cross-package access.** Nothing in Sparkle references `additionalDirectories` or `--add-dir`, so a task spanning two packages in a consumer monorepo hits a permission wall the workflow has no answer for.

- [ ] **Evaluate `agent-rules/_learned/` against native path-scoped rules.** Native `.claude/rules/` files carry a `paths:` glob and load automatically when Claude touches a matching file. Sparkle's learned rules load only because `context/agent-rules-loading.md` instructs an agent to read them — prose-driven where the native mechanism is conditional and free. Not a pure duplicate: Sparkle's carry `evidence_count` and `superseded_by`, which native rules don't. The likely answer is a hybrid — keep the evidence frontmatter, emit them as path-scoped rules — not wholesale replacement.
- [ ] **Add a `SessionStart` hook.** Sparkle has `PermissionRequest` and `SessionEnd` hooks but nothing at session start. Anything a `SessionStart` hook prints enters context before the first prompt — the natural place for `/sparkle:go`'s orientation line, which currently costs a command invocation.
- [ ] **Consider a `Stop` hook for rule capture.** The guidance describes a Stop hook that reviews the session transcript and proposes CLAUDE.md updates while the gap is fresh. That is Sparkle's reflection-to-learned-rules loop, done natively and without waiting for an explicit `/sparkle:reflect`.

Recording so the ground isn't re-covered. Sparkle already follows four of the guidance's core recommendations, two of them unusually well:

- **Subagents for investigation**, so file reads stay out of the main conversation — this is the plugin's central design, not an afterthought.
- **Save the plan to a file before editing.** The guidance calls this out specifically because long sessions compact and conversation history may not survive; Sparkle's task files do exactly this and predate the advice.
- **Packaging conventions as a plugin** is the guidance's stated endgame for when per-directory layering stops scaling. Sparkle is already there.
- ~~**Permissions pre-provisioning** with a true deep-merge that never overwrites a user's `settings.local.json` — this is better than the guidance asks for.~~ **Reversed 2026-08-05 — see Phase 12 (permission posture).** The *merge mechanics* are still good. The thing being merged is not: the allow list is redundant under `auto` mode, is not a safety boundary in the first place, and costs ~590 lines. Only the deny list earns its place.

---

## Phase 34 — Vendor neutrality: name the seams, route the literals, declare the trades

Audited 2026-08-10, prompted by a vendor-lock-in assessment of the plugin against Claude Code and Anthropic's model lineup. `docs/guiding-principles.md` Lens 3 is the standard this phase checks against — a different axis from Lenses 1-2, neither of which asks what happens to Sparkle under a different model vendor or a different agentic harness. The core finding: the plugin's actual workflow content (git-based state, `.sparkle/` schema, TDD/C4/UAT methodology prose) is already vendor-neutral; the coupling is concentrated in the dispatch control-flow contract, the packaging/hook mechanics, and unrouted vendor literals repeated across the file tree.

Eight of nine items shipped 2026-08-23 (see `CHANGELOG.md`): the seam note in
`context/subagent-dispatch.md` (with a `benchmark/harness.py` cross-link folded in), the
canonical-source framing in `context/model-selection-strategy.md`, the declared trade in
`context/cacheable-prompt-layout.md`, a new "Claude Code Coupling" section in `CLAUDE.md`
centralizing what `${CLAUDE_PLUGIN_ROOT}` resolves to and naming `hooks/hooks.json` /
`.claude-plugin/plugin.json` as harness-specific packaging (with the `vendor/axe.min.js`
pointer folded in), and `docs/superpowers/` renamed to `docs/design-records/` (nothing live
cited it by the time this landed — the assumed `commands/brainstorm.md` citation had already
been removed by an earlier pass).

Two items remain:

- [ ] **Audit `skills/benchmark-compare/SKILL.md` and the Skills mechanism generally against the same standard**, once Skills usage grows beyond the one file it's in today — currently a single instance, not yet worth a dedicated item, but the same unmarked-coupling pattern as hooks/plugin.json if it expands.
- [ ] **Enforce the model-tier route, not just document it.** Revises this phase's own scope decision ("naming the seams, not building an abstraction layer over them") for this one seam specifically: `context/model-selection-strategy.md` is framed as canonical, but the `model:` literal an agent actually runs at is typed independently in each of ~107 sites across 49 files, so the table can go stale against reality with nothing to notice — exactly what happened to `c4-entity-aggregator` (Phase 3: table argued Sonnet, `commands/c4.md` dispatched Haiku, nobody caught the disagreement until registration forced a frontmatter value to exist). `scripts/agent-registry-guard.sh` already solves the adjacent problem — declared tool grant vs. actual use — so add a `model-tier-lint.sh` in the same family: read each agent's frontmatter `model` and diff it against `model-selection-strategy.md`'s table, failing when they disagree. A drift *detector*, not a runtime lookup layer — cheap, reuses a pattern already trusted, and turns "canonical source" from a claim into something checked.

Scope is naming the seams, not building an abstraction layer over them.

**`AGENTS.md` removed, 2026-08-20 (Marc) — the opposite direction from this phase's items, recorded here so it isn't mistaken for an oversight.** Every item above documents Claude Code coupling that's already real and staying; `AGENTS.md` was a hand-maintained ~330-line mirror of `CLAUDE.md`, existing solely because some non-Claude tools (Codex, and others following the open `agents.md` convention) look for that filename instead. Nothing in the repo referenced it — not README, not any script, not `plugin.json` — and it had already drifted from `CLAUDE.md` (a stale command count neither file agreed on). Sparkle ships as a Claude Code plugin through the Claude Code marketplace mechanism; a Codex/Cursor/Aider user has no install path that would ever read it. Checked for other instances of the same pattern (a file or artifact maintained *for* a non-Claude tool, not merely mentioning one): none found — `context/critique-paste-guard.md`'s Cursor/ChatGPT mentions are Sparkle defending its own vocabulary against contamination pasted in from elsewhere, and `docs/research-prompt.md` researches competitors for Sparkle's own positioning. Both serve Sparkle, not the other tool. This phase's own scope note (**"naming the seams, not building an abstraction layer"**) already implied single-vendor commitment; this makes the implication explicit for anything that starts life as a mirror rather than a seam.

---

## Phase 35 — Glossary adherence as a graph invariant

- [ ] **Promote canonical terms to nodes** so naming stops being a convention checked at review time and becomes an invariant the validator enforces — the same promotion path Phase 19's rule-promotion describes, applied to vocabulary.
- [ ] **Cross-check the glossary against the spec graph**: a canonical term with no node, or an entity node whose name is not canonical, is a drift signal neither artifact can detect alone.
- [ ] **Feed glossary terms into the INVEST Testable check** — an AC written in non-canonical vocabulary is a weaker signal than one that names the same entities the spec does.

---

## Phase 37 — GitHub Issues integration (one-way, GitHub only)

*(36 is the memory-bank → `.sparkle/` rename — shipped and removed per the ROADMAP/CHANGELOG
convention; see `CHANGELOG.md` 4.0.0, which still cites it by that number three times. This phase
stays unrelated and keeps the next fresh number, including through the 2026-08-13 resequence —
reusing 36 here would collide with an already-published reference.)*

Added 2026-08-12, from Marc directly challenging the standing non-goal in
`docs/parallelization-redesign-v0.4.md:27` ("Replicate state to Linear/Jira/etc. — plugin
territory, not core"). That line was written for the parallelization redesign specifically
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

- [ ] **Add an `issue_tracking` config key** to `.sparkle/sparkle-config.md` (`templates/sparkle-config-template.md`), default `none`, alternative `github-issues`. Opt-in per project — this must not fire for every Sparkle user, only ones who choose it, the same pattern `archive_strategy` already uses.
- [ ] **Add an `Issue` header field to the task file** (`templates/task-template.md`), alongside the existing `Roadmap`/`Branch` fields — `**Issue**: [github issue #/url or N/A]`.
- [ ] **At task creation (`commands/task.md` for Level 1, `commands/plan.md` for Level 2-4), offer to create or link a GitHub Issue** when `issue_tracking: github-issues` — create via `gh issue create`, or accept an existing issue number/URL from the user. Skip the prompt entirely when `issue_tracking: none` (the default) — no behavior change for anyone who hasn't opted in.
- [ ] **At archive (`commands/ship.md` / `context/ship/merge-and-pr.md`), include `Closes #<issue>` in the generated PR body** when the task has a linked issue, so GitHub's native auto-close does the completion sync — no polling, no webhook, no new failure mode to handle.
- [ ] **Add a doctor check** (`commands/doctor.md`) verifying a task file's `Issue` field, if set, actually resolves (`gh issue view <n>`) — catches a typo'd or deleted issue number the same way existing checks catch other drift, at the same Tier 0 cost as the rest of Phase 2's provider checks.
- [ ] **Explicitly not building**: Linear/Jira support, roadmap-feature-level issues or milestones, two-way sync, comment mirroring, label sync beyond what `context/pr-conventions.md` already provisions. Write these as a `Deferred` note at the top of whatever file ends up owning this, so a later pass doesn't have to re-derive the scoping conversation from scratch.

---

## Phase 38 — Per-cycle back-pressure: lint/typecheck inside the TDD loop, not only at Step 7

Added 2026-08-17, from Addy Osmani's ["Agentic Code Quality"](https://addyo.substack.com/p/agentic-code-quality) —
its "back-pressure throughout the loop, not a single review at the very end" claim, checked
against Sparkle's own build loop rather than taken on the article's authority. Three of the
article's other claims already have a home and needed a citation added, not a new phase: the
nondeterminism of agent-as-sole-reviewer (Phase 23's `build-code-reviewer-agent` item), scoped
mutation testing (Phase 25, in detail), and quality as multiple checkable dimensions rather than
one gate (§ Blocked — NFR quality dimensions). This is the one claim that checked out as a real,
unclaimed gap.

**The gap, verified on disk.** `agents/build-tdd-agent.md`'s RED→GREEN sequence runs tests only;
lint and typecheck are not mentioned anywhere in the file. `agents/build-verifier-agent.md`
(Step 7) is the first point in a phase where either runs — after the TDD agent has already
finished, and in Batch Test Agent's case, after a fix loop has already iterated. A style or
type violation introduced on iteration 1 of a 3-iteration fix loop is invisible until the whole
phase closes, exactly the "one review at the end" shape the article calls out — the opposite of
`context/affected-test-selection.md`'s already-adopted principle of running the narrowest
relevant check as early as it can run.

**Why now and not folded into Phase 25.** Same touch point — `build-tdd-agent.md`'s RED→GREEN
sequence and `build-batch-test-agent.md`'s fix-confirmation step — but a different check with a
different failure mode (a mutant surviving is a test-quality question; a lint/type violation is
a style/correctness question already fully specified by the project's own tool). Phase 25 itself
warns against merging unrelated checks into one mechanism; this sits beside it, not inside it.

- [ ] **Add a scoped lint/typecheck step to `build-tdd-agent.md`'s RED→GREEN sequence**, immediately
      after GREEN is confirmed: run the project's lint and typecheck commands (already resolved
      once per build and injected, per `context/build-steps/step7-integration-verification.md`'s
      language table — do not re-derive them) scoped to the files just touched, not the full
      tree. Report `LINT: PASS|FAIL`, `TYPECHECK: PASS|FAIL|n/a`, the same terse shape as the
      existing `RED CONFIRMED` / `GREEN` lines.
- [ ] **Add the equivalent step to `build-batch-test-agent.md`** after its own fix is confirmed
      passing, mirroring how Phase 9 and Phase 25 both reached both Iron Law fix-loop consumers,
      not just the first-pass authoring path.
- [ ] **Scope strictly to files changed in this cycle** — never a full-tree lint/typecheck run
      inside the TDD loop. Full-tree stays Step 7's job; this step exists to catch a violation
      while the agent that introduced it still holds the context, not to duplicate the
      integration verification pass.
- [ ] **Decide the failure contract before wiring it in**, the same open question Phase 25 poses
      for a survived mutant: block GREEN from being reported complete until the violation is
      fixed (Tier 0, no-override, matches `commit-guard.sh`'s own doctrine), or surface it as a
      Code Reviewer finding and let severity route it. Settle explicitly per Phase 25's own
      precedent — don't default into either.
- [ ] **Do not treat this as a reason to shrink Step 7.** The full-suite/full-tree pass stays;
      this step reduces how late a violation is caught, it does not replace the integration gate
      that also has to run against the whole phase's diff.

---

## Phase 39 — Citation staleness: cheap drift detection between docs/comments and the code they cite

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

The fix doesn't need a model for the detection step, only for the fix step, and the two should
stay separate:

**Manual sweep, 2026-08-20 — sizes the problem this phase would automate.** Checked
`ROADMAP.md`'s ~30 `file:line` citations by hand against current file content (2 skipped as
unverifiable: one names an external repo this one can't see, one is a self-contained quote from
an archived doc). Of the 28 checked, 10 had drifted — wrong line, in a few cases pointing at
unrelated or blank content — concentrated in citations sitting inside still-open items rather
than shipped-phase historical narrative (which correctly isn't held to this; it's describing a
past state on purpose). All 10 corrected in this pass. A ~36% hand-checked drift rate over one
file, done once, is the case for building the automated version rather than repeating this by
hand at the next resequence.

- [ ] **Formalize the citation convention this repo already uses informally** — `ROADMAP.md`
      already cites claims as `path/to/file:N` in prose (e.g. `commands/uat.md:84`,
      `commands/plan.md:685`). Make it grep-reliable enough to index: a bare `file:N` or
      `file:N-M` token, usable in Markdown prose and in any language's inline comments.
- [ ] **Build a citation index, regenerated rather than hand-edited** — same pattern as
      `agent-rules-index.md`: one pass over the corpus mapping `target file:line-range →
      citing locations`, refreshed incrementally rather than re-derived by every consumer.
- [ ] **Scope the check to the diff, not the corpus** — apply
      `context/affected-test-selection.md`'s already-adopted principle ("run the tests a change
      can affect, not the suite") to citations: for files touched in the current change, look up
      the index for citations pointing into the touched ranges. Cost is proportional to the
      diff, not the repo, which is what makes running this on every change affordable.
- [ ] **Detect staleness with `git blame`, not an LLM** — for each in-scope citation, compare the
      last-commit date of the cited line against the last-commit date of the citing line. Cited
      line touched more recently than the citing line → `POSSIBLY STALE`. Pure git, no model
      call, matches Phase 22's cheapest-evidence-class preference (`filesystem/git` over
      `inference`).
- [ ] **Advisory only, no override flag** — same posture as `placeholder-scan.sh`: this reports
      drift, nothing blocks on it, and there is nothing to override. `/sparkle:doctor` prints the
      flagged list.
- [ ] **Route Tier 2 (the actual re-grounding) narrowly, never as a full-repo sweep.** A flagged
      citation inside a task's own diff goes to `build-documentation-agent`, which is already
      dispatched against that diff — feed it the flagged list instead of adding a new agent. A
      flagged citation from drift introduced outside a Sparkle task (manual edits, external PRs)
      queues for a periodic sweep, not a per-commit one.
- [ ] **Name the proxy's known weakness before shipping it**: "citing line touched more
      recently" is gameable by an unrelated edit (whitespace, a typo fix) to the citing line,
      which resets its clock without re-verifying the claim. A v2 — an explicit re-verification
      marker carrying a content hash of the cited line, refreshed only on deliberate
      re-confirmation — is the fix if the git-date proxy proves too noisy in practice. Don't
      build the v2 speculatively; measure false-negative rate on the v1 proxy first.

---

## Phase 40 — Progressive C4-tiered verification: two real gaps, one optional, the rest already covered

Added 2026-08-19, from an external framework pairing each C4 level (Context → Container →
Component → Code) with a shift-left verification gate at that altitude — the claim being that
PR review becomes a confirmation instead of a discovery phase when every layer below it already
passed a mechanical check. Checked claim-by-claim against Sparkle's own roadmap and code, same
treatment Phase 38 gave the Osmani article: most of it already has a home and needs a citation,
not new machinery.

**Context level (problem/boundary verification) — already covered, cite don't build.** The
framework's "validate the spec against domain boundaries before generating a solution" is
`scripts/taxonomy-lint.sh` gating `entry.phase-gate` before `/sparkle:build`
(`context/phase-gates.md` § Phase Gate: `/sparkle:build`, item 0), fed by `spec-writer-agent`
and `acceptance-criteria-requirements.md`'s mandatory Given/When/Then ACs. Tier 0, already a hard
block, already fail-closed. Nothing to add.

**Container level (contract testing, schema linting) — one real gap, cleanly Tier 0.**
`context/api-rest-requirements.md:355` and `agents/build-code-reviewer-agent.md:332` both list
"Spec validates (`swagger-cli validate` or equivalent)" as a **checkbox the reviewer
self-reports**, not a script that runs. `context/api-graphql-requirements.md:486-498`'s schema
validation is marked "Recommended" with a code sample, wired into nothing. Both are exactly the
determinism ladder's placement test (`ROADMAP.md` organizing principle, above): two competent
reviewers would always agree whether a spec validates — that is a Tier 0 check nobody has
written yet, sitting right next to `taxonomy-lint.sh`, a script this repo already knows how to
build and gate with.

**Component level (dependency-direction / layering enforcement) — the other real gap, and the
larger one.** The framework's ArchUnit/NetArchTest example — "domain logic does not depend
directly on infrastructure adapters" — has **no equivalent anywhere in Sparkle.**
`templates/architecture-template.md:88` has a per-integration `Direction` field (inbound/
outbound/bidirectional for external systems), not a layering rule; grepping the whole plugin for
`layer|dependency rule|coupling direction` turns up nothing else. Every other component-level
claim in the framework already has a home: executable BDD/Gherkin from sequence diagrams is
functionally subsumed by `acceptance-criteria-requirements.md`'s Given/When/Then ACs, which
already flow into E2E tests via the `/sparkle:uat` pipeline (a second literal-Gherkin authoring
path would duplicate, not add); coupling/duplication analysis across components is Phase 29
(domain health at version boundaries), which already consumes the same C4 artifacts this
framework would have it read; and forward-declared bounded-context boundaries before code exists
are Phase 30 (top-down C4), already scoped and unbuilt. Layering enforcement is the one piece
none of those cover — Phase 29 evaluates architecture *after* code exists, at a version boundary;
this catches a specific violation *inside* the TDD loop, same altitude as Phase 38's lint/
typecheck back-pressure but a different check (an architectural rule, not a style/type rule).

**Code level (SAST, property-based testing) — already covered by existing mechanisms, not a
gap worth a new one.** `agents/build-code-reviewer-agent.md:735-848`'s "Security Review
(MANDATORY)" section already makes security evaluation blocking on every review; the framework's
SAST suggestion would harden that judgment with tooling, which is a `technology.md`-resolved lint
command a consumer project can already wire into `build-verifier-agent` Step 7 — no new Sparkle
mechanism needed, same reasoning Phase 33 applies to project-specific tooling generally.
Property-based testing is genuinely absent, but deciding *which* functions warrant a property
test (versus example-based) is a per-case judgment call, the kind this document's own placement
test reserves for Tier 3 — already `build-tdd-agent`'s and the code reviewer's job, not a new
gate. Real-time test generation before implementation is, verbatim, what `build-tdd-agent`'s
RED→GREEN sequence already does.

- [ ] **Promote OpenAPI/GraphQL schema validation from a self-reported checkbox to a Tier 0
      script check.** Resolve the validation command from `technology.md` (same resolution
      pattern `build-verifier-agent` Step 7 already uses for lint/build/test), run it in
      `build-verifier-agent`'s Step 7 pass, hard-block on non-zero exit — no override flag, same
      no-override convention as every other Tier 0 gate in this roadmap. Delete the two
      checkbox lines this replaces (`api-rest-requirements.md:355`,
      `build-code-reviewer-agent.md:332`) rather than leaving them to duplicate the script.
- [ ] **Add a dependency-direction check as a new, opt-in convention**, not a hardwired script —
      unlike file-existence or taxonomy checks, layering rules are project-specific (which
      layer may import which) and language-specific (dependency-cruiser for JS/TS,
      import-linter for Python, ArchUnit for Java, `go vet`/depguard for Go). Add a `## Layering
      Rules` field to `architecture-template.md` for a project to declare its rule and the tool
      that enforces it; when populated, `build-verifier-agent` Step 7 runs
      that project's own configured command exactly like lint/build/test, per the existing
      `technology.md`-resolution pattern — Sparkle does not ship or pick the tool. Absent
      config, the check is silently skipped (there is no rule to enforce), same posture as
      `/sparkle:uat`'s `isolation_strategy: auto` degrading silently rather than failing closed
      on an unconfigured feature.
- [ ] **Document IaC static analysis (Checkov/tfsec) as a recommended-not-mandatory practice**,
      mirroring how `api-rest-requirements.md` documents OpenAPI for REST work — a sibling
      `context/iac-requirements.md`, loaded when deployment-def files change (same trigger
      `c4-container-agent` already keys off), recommending a scan step resolved from
      `technology.md` if the project has IaC. Optional because, unlike REST/GraphQL, most tasks
      never touch IaC at all — this is the framework's third Container-level claim and the
      weakest fit: worth documenting, not worth a hard gate.

**Not worth building:** a literal Gherkin/Cucumber authoring path (the Given/When/Then ACs
already do the same job through the pipeline that consumes them); a new component-relationship
notation beyond what Phase 29/30 already scope (same reasoning Phase 30 Finding 5 already gives
for declining Wardley Mapping — a third notation needs a concrete recurring question the spike
system can't already answer, not a hypothetical one); and bundling a specific SAST or
property-testing tool into Sparkle itself, for the same reason Phase 33 declines to bundle any
other project-specific tool — `technology.md`'s resolution pattern already gives a consumer
project the seam to wire one in.

---

## Phase 41 — Schedule by locality, not just priority: batch same-construct work to cut context-switching cost

Raised by Marc 2026-08-20, checked against the repo rather than taken on the premise. Phase 30
gives every task a `**C4 Constructs**` field, but nothing downstream reads it as an ordering
signal — only as a gate value. `/sparkle:build` takes the *"next incomplete phase"* (`commands/build.md:19`)
straight from whatever sequence the Implementation Roadmap was authored in — authored order is the
only order there is — and `commands/roadmap.md` exposes exactly two ordering inputs for the feature queue —
`priority` (high/medium/low) and `complexity` — neither construct-aware. A plan or a queue can
legally sequence an auth-container phase, then a billing-container phase, then back to auth:
three full mental-model reloads for whatever executes the sequence, priced nowhere. This is the
same "switching cost" Lens 3 (`docs/guiding-principles.md`) already names as a tracked concern —
but Lens 3 scopes it to vendor/host switching only (`context/subagent-dispatch.md` is named as
that seam). Nothing applies the same discipline to a project's own architectural areas, at the
exact altitude Phase 30 tags but never uses for sequencing.

**Two distinct places this bites, worth naming separately because they have different owners and
different queues:**
- **Within one task's plan.** `spec.plan` (via `spec-writer-agent` or a human author) orders
  phases however they happened to get written; `build.phase-each` then just walks that list in
  order. A plan touching three components in scattered order costs the build loop three reloads
  it didn't have to.
- **Across the feature backlog.** `/sparkle:roadmap` choosing what to pick up next — currently
  priority-and-complexity only.

- [ ] **Use `**C4 Constructs**` as a secondary sort key, not just a gate value.** Wherever a plan
      or a queue has latitude (phases/tasks tied on priority, or with no declared dependency
      ordering them), prefer the ordering that groups shared Container/Component work together
      over one that scatters it.
- [ ] **Priority still wins the tie — this is not a free reorder.** Locality batching resolves
      ties *within* a priority tier only; a lower-priority same-construct item must never jump
      ahead of a higher-priority different-construct one. State the rule here so it isn't
      re-litigated per implementation site.
- [ ] **Add a `locality_grouping: off|advisory|strict` sparkle-config key**, defaulting to
      `advisory`: `advisory` breaks same-priority ties toward locality and logs the count of
      reloads avoided (or would-have-avoided, if `off`); `strict` would let locality outrank an
      *unstated* priority difference, which needs the harness's evidence before it is ever the
      default — same posture Phase 30 already takes with `spec.c4-gate`'s own advisory-first
      rollout.
- [ ] **Measure before defaulting on, per Lens 1's own measurement requirement.** Phase 14's
      harness should show batching actually reduces reload cost (wall-clock, or a proxy for
      reviewer/agent context reloads) before `advisory` becomes anything stronger than a logged
      count.
- [ ] **Blocked on Phase 30 landing.** The `**C4 Constructs**` field this reads does not exist
      until Phase 30 ships it.

**Not in scope, and worth stating why.** This phase reorders phases/tasks that are already
decomposed — it does not touch *how* `spec-writer-agent` or `/sparkle:plan` decides where one
phase ends and the next begins. Whether decomposition itself should be drawn along C4 construct
boundaries (so a plan never produces a phase straddling two containers in the first place) is a
related but separate question, closer to Phase 30's plan-authoring seam than to this one's
scheduling comparator — noted here so it isn't lost, not attempted here.

---

## Phase 42 — Adversarial constraint review: attack the plan's constraints before the human gate, not just spike's ADOPTs

Added 2026-08-22, from a conversation about Sparkle's own adversarial-review posture. Phase 3 of
`/sparkle:research` (`research-adversarial-agent`) is the one place in the repo doing real adversarial
review — procedurally independent, evidence-anchored, and a hard reject blocks an unchanged
ADOPT (AC-RISK-1). But it only ever attacks a *research* verdict inside `spec.research`, a lane that
sits outside the tracked lifecycle by design. Nothing on the `shape → make` path attacks the
plan itself — the document that states the constraints, acceptance criteria, and assumptions
`build.phase-each` is about to build against — before code exists.

**The gap, verified on disk.** `spec.plan-gate` (`graph/workflow-graph.yaml:214-219`) is
`decided_by: human`, but the human reads the plan cold — nothing surfaces a counter-argument
first. `build-code-reviewer-agent.md` runs on the committed diff inside `make`, after code exists,
and isn't procedurally independent — same context, told to review rather than structurally
separated from the plan's own reasoning. It is Phase 23's open item, and it stays
post-implementation regardless of how that item resolves — this phase is about the moment
*before*, which nothing currently covers. (An earlier version of this finding also cited
`auto-build-phase-reviewer-agent.md`'s "read the diff adversarially" line; that agent was deleted
with `/sparkle:auto-build`.)

**Distinguish from the two things this is not.** The `futures` ledger (Phase 5/17b,
`land.archive`) measures structural drift in code that already exists — a scan, not an argument,
run at ship time. The generic `/futures` skill is the same shape at a different point (pre-PR,
still post-code). This phase is pre-*implementation*: it attacks the plan's stated constraints,
the same temporal slot the research spike's Phase 3 occupies relative to Phase 4's human gate,
just moved off `spec.research` and onto `spec.plan`'s own gate. `/futures`'s output style — read-only, judgment layered on
cited evidence, no fixes applied — is worth borrowing; its mechanism and timing are not.

- [ ] **Place the step between planning and the plan check** (the graph nodes this once named
      were removed in Phase 97), gated the same way the design decision is: a state check deciding
      whether the plan carries a load-bearing constraint worth attacking — an irreversible
      choice, a security/compliance boundary, or an assumption the plan states as settled fact.
      Flagged → `spec.constraint-check`; not flagged → straight to `spec.plan-gate`, the same
      cost discipline `spec.design-fork` already applies (Level 1 never reaches `spec.plan`
      at all, so this only ever runs on Level 2+ work, and only the fraction of that whose plan
      actually makes a load-bearing claim).
- [ ] **Build the agent by adapting `research-adversarial-agent`'s methodology, not inventing a new
      one**: fresh dispatch, reads only the plan's stated constraints/ACs from the task file —
      not the plan-writer's reasoning or scratch notes — and anchors every challenge to a cited
      constraint, a concrete named check, or an explicit rule violation. Same four challenge
      strands (worst failure mode, hidden cost, breaking scenario, skeptical-senior objection),
      same `Upheld`/`Revised` disposition, same refusal to run on a substitute model
      (`research-adversarial-agent.md:121-124`'s reasoning applies unchanged: a challenge that
      failed to land because the model was weak is indistinguishable from a claim that genuinely
      survived).
- [ ] **Route `Revised` through the existing human gate, not a new backward edge.**
      `spec.plan-gate` already has `on_fail: spec.plan` and is `decided_by: human` — a
      `Revised` disposition is exactly the input that gate needs to weigh, following the "no skip
      flags, human escalation only" doctrine already governing every gate in the graph
      (`ROADMAP.md`, organizing principle above). Do not add a second routing path around it.
- [ ] **Decide the trigger for `constraint_flagged` explicitly**, mirroring how Phase 25 and
      Phase 38 both refused to default a similarly open question. Candidates: an explicit
      `## Constraints`/`## Assumptions` section in the task template, the complexity level (3-4
      only), or a keyword/pattern scan — pick one and record why, don't inherit
      `spec.design-fork`'s trigger by assumption just because the fork shape matches.
- [ ] **Out of scope for this phase.** Renaming the research and design commands — a
      smaller, separate, naming-only question, worth doing only if a future structural change
      reveals a genuine name/lane mismatch, per Phase 24's precedent (resolved "structurally
      rather than by taste"). *Superseded 2026-08-26:* Phase 52's PR3 did exactly that — the
      structural change was the lane rename, and it revealed the mismatch this item predicted.
      `/sparkle:spike` is now `/sparkle:research` and `/sparkle:creative` is `/sparkle:design`. Also out of scope: any change to the `futures` ledger scripts or
      the generic `/futures` skill, and resolving Phase 23's `build-code-reviewer-agent` item —
      that is a different lifecycle point with its own open decision.

**A cost/scope axis rides the existing "hidden cost" strand, not a fifth one.** Phase 43 (spend
circuit breaker) is reactive — it trips during or after a dispatch. What Marc separately asked
for is the prospective half: does the plan's *declared* scope already look too large before
anything runs. Two distinct claims, both already fit the four inherited strands above without
inventing a fifth:

- **"Too large in scope"** is the INVEST **Small** criterion, not a new check — it already has an
  entry (§ Blocked, "NFR INVEST criteria — needs a task-native rewrite") that names blast radius
  under a threshold and is blocked on exactly one open question: what the threshold is and who
  sets it. A plan that fails Small is a "worst failure mode" finding once that threshold exists.
  Settle it there; this phase should cite it, not re-derive it.
- **"Too large in estimated tokens" is the existing "hidden cost" strand, given something to cite
  instead of argue.** Today that strand has no quantitative basis — it's opinion, not evidence,
  same defect the organizing principle names everywhere else in this roadmap. Once Phase 14's
  benchmark harness has more than one baseline run (its own stated blocker), a plan's declared
  shape (phase count, AC count, complexity level) can be checked against historical token cost
  for work of that shape, and a real outlier becomes a concrete, citable "hidden cost" finding
  instead of a vague one. **Blocked on the same prerequisite Phase 21 already names — a baseline,
  not just a working harness — so this is a follow-on refinement, not a Day 1 requirement of the
  phase above.**

---

## Phase 43 — Spend circuit breaker: a budget kill switch for dispatched agent work, not just for `auto-build`

Added 2026-08-22, from a direct question about runaway subscription spend: does it make sense to
kill a task once it crosses a token budget, and what does the industry already do here. Checked
against what Claude Code and the Claude API actually ship today rather than designed from first
principles — most of the mechanism already exists; the gap is that Sparkle doesn't use it.

**This is not the dropped "unattended `auto-build` hardening" item** (§ Dropped, below),
though it shares Lens 2 §5's vocabulary. That entry is a *blast-radius* circuit
breaker — files touched/deleted looking anomalous mid-run — scoped to the
no-human-until-the-end mode of a command removed in 5.0.0, and Marc deliberately deprioritized
it 2026-08-08 because the default is human-in-the-loop, not unattended autonomy. This phase is a *spend* circuit breaker,
and it applies even when a human is watching the top-level conversation: a dispatched subagent
(`build-tdd-agent`, `build-batch-test-agent`, any spike lane) can loop for many turns burning
tokens before it returns control and the human sees anything — which is Lens 2 §7's gap
("a run that only reports at the end has deferred every checkpoint to the point where reversing
course is most expensive") applying *per dispatch*, not only across a whole unattended run.
Different axis, different trigger condition, no shared machinery with the blocked item beyond
both being circuit breakers in the Lens 2 §5 sense.

**What already exists and is directly usable, not merely analogous:**

- The `claude` CLI's print-mode flags already implement the two-tier shape this phase would
  otherwise have to invent: `--max-turns` bounds agentic turns, and **`--max-budget-usd` is a
  hard dollar ceiling that already counts subagent spend** — "spend from subagents counts toward
  the cap... spawning another subagent fails with `Budget limit reached`, and Claude Code stops
  background subagents that are still running" (requires Claude Code v2.1.217+) — [CLI
  reference](https://code.claude.com/docs/en/cli-reference.md). This is the actual kill switch,
  already shipped, already subagent-aware. `benchmark/harness.py:322` already shells out to
  `claude -p ... --output-format json`, so wiring `--max-budget-usd` into that `argv` builder is
  a one-line, no-new-machinery change. **Open question, not settled by this reading:** whether
  either flag can be set as a persistent default for an *interactive* session (`settings.json` or
  a wrapper alias) rather than only passed at a one-off `-p` launch — print-mode-only is
  confirmed, interactive is not, and that's the harder half of this phase.
- **Correction: the dollar figure is a list-rate token estimate, not a real invoice — say so
  plainly, since most of Sparkle's actual usage (Marc's own) is subscription-billed, not
  pay-per-token.** Claude Code's own docs state this outright for the equivalent `/usage` figure
  `--max-budget-usd` is compared against: *"Claude Max and Pro subscribers have usage included in
  their subscription, so the session cost figure isn't relevant for billing purposes"* — [Manage
  costs effectively](https://code.claude.com/docs/en/costs.md) § Track your costs. The underlying
  token count is real and the flag still caps it; the dollar conversion is not what a subscription
  is actually billed on. Frame this phase as "cap token/turn consumption," not "protect
  subscription dollars" — related, not identical, and the earlier framing overstated it.
- **The metric that actually maps to "eating my subscription" already exists, and it isn't a
  dollar figure.** A Pro/Max plan is rate-limited on rolling 5-hour and weekly usage windows, and
  `/usage`'s plan-usage breakdown already attributes recent usage by **skill, subagent, plugin,
  and MCP server** (Claude Code v2.1.222+) — [Manage costs
  effectively](https://code.claude.com/docs/en/costs.md) § Track your costs. That is a closer
  match to "which of Sparkle's agents is burning my allowance" than any dollar figure: per-
  subagent, already built, denominated in the thing a subscription plan is actually limited by.
  Unconfirmed and worth checking before this is build-ready: whether that breakdown (or the
  Team/Enterprise Analytics API / OpenTelemetry export the same doc names) is reachable
  programmatically, or only ever interactive.
- `PreToolUse` hooks can already deny a specific tool call outright — exit code 2, or JSON
  `{"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny", ...}}`
  ([Hooks reference](https://code.claude.com/docs/en/hooks.md)) — the same mechanism
  `hooks/protected-branch-guard.sh` already uses as a backstop. A budget guard for the
  interactive case is a `PreToolUse` hook of this same shape, not a new hook system.
- The two-tier split this phase proposes — an **advisory** budget the agent paces itself
  against, and a **hard** budget that stops the run — is not a novel design; it is what Anthropic
  ships at two different layers today. The Messages API's `task_budget` is explicitly advisory
  ("a suggestion the model is aware of," not enforced — [Task
  budgets](https://platform.claude.com/docs/en/build-with-claude/task-budgets)), while Managed
  Agents' session `budget` is a hard, dollar-denominated, platform-enforced cap. One load-bearing
  detail for how Sparkle's own hard-kill should *behave*, not just trigger: a Managed Agents
  session at its cap **pauses to `idle` with `stop_reason: budget_reached` — it does not
  terminate** — preserving history and the sandbox, and resumes automatically once the budget is
  raised or cleared ([Session budgets](https://platform.claude.com/docs/en/managed-agents/budgets)).
  A budget-triggered halt should keep that property: stop at a step boundary with the work
  committed, not a bare process kill.
- The general pattern this phase is an instance of — trip on a threshold, fail fast, stop feeding
  a doomed call — is Fowler's Circuit Breaker
  ([martinfowler.com/bliki/CircuitBreaker.html](https://martinfowler.com/bliki/CircuitBreaker.html)),
  already the vocabulary `docs/guiding-principles.md` Lens 2 §5 and §7 use for this exact gap
  ("is there any circuit breaker for an anomalous blast radius mid-run").

**What a Sparkle-native check would actually be, following the determinism ladder:** absolute
spend is the wrong Tier 0 signal on its own — a legitimately large phase and a runaway loop both
look like "many tokens" at any single instant, and a static ceiling either fires too late on a
fast loop or kills a slow legitimate one. The check worth building is **spend since the last
recorded state change**, which Sparkle can already compute without new infrastructure: every
phase ends in a commit on the task's branch, so "N turns or $X spent since the last commit" is a
Tier 0 query over data that already exists, not a new tracking system (restated 2026-10-30; the
workflow ledger this once read was removed in Phase 97). High spend *with* commit movement is a
large phase; high spend *without* it is the runaway signature — the same "replace a judgment with a check"
move this roadmap's organizing principle already names, applied to cost instead of correctness.

- [ ] **Wire `--max-budget-usd` (and `--max-turns` as a fallback where a dollar figure isn't
      resolvable) into `benchmark/harness.py`'s `argv` builder**, config-driven per `RunConfig`,
      not hardcoded — the harness is the one place today that already launches `claude -p`
      programmatically, so this is the cheapest real deployment of the flag and doubles as the
      first evidence of what a sane default ceiling looks like.
- [ ] **Settle whether `--max-budget-usd`/`--max-turns` (or an equivalent) can be set for an
      interactive session**, not only a one-off `-p` launch — check `settings.json` and any
      session-scoped config surface before assuming a wrapper script is the only option. This is
      the harder half, and it blocks recommending the practice for Marc's own day-to-day
      interactive use, which is most of Sparkle's actual usage today.
- [ ] **Add the "spend since last commit" check as a Tier 0 script**, reading the task branch's
      commit times and the session's telemetry — advisory first (log to
      the futures ledger, Phase 5's precedent for "measure before gating"), promoted to a hard
      `PreToolUse` block once the false-positive rate is known, the same promotion path Phase 5
      itself declined to skip.
- [ ] **On a hard trip, halt at a step boundary with the work committed**, not a bare kill, so
      the plan view (`/sparkle:go`) shows the task in progress and the next run picks it up from
      its branch, with no second recovery path.
- [ ] **Declare a per-agent-dispatch advisory turn budget in agent frontmatter** (mirroring
      `tools:`/`model:`), surfaced through Phase 17's telemetry once it lands rather than gating
      on it — an agent that reliably overruns its own declared budget is itself a finding worth a
      roadmap item, the same way Phase 27's subagent roster audit already treats turn count as
      evidence.
- [ ] **Feed `/sparkle:reflect` an efficiency check grounded in `/usage`'s per-agent attribution,
      not a self-report.** `agents/reflection-agent.md` already asks the question — "Was
      navigation and discovery efficient?" (:93), "Were there any tool usage patterns that
      indicate inefficiency?" (:118), and a `Workflow Efficiency: Excellent / Good / Fair / Needs
      Improvement` rating (:264) — but the answer today is the reflecting agent's own impression
      of a session it just ran, with no data behind it. Once `/usage`'s per-skill/subagent/plugin
      breakdown is confirmed reachable (the open question two bullets above), reflect can compare
      *this task's* attribution against the historical norm for tasks of its shape and replace
      that self-rating with a measured one — the same "replace a judgment with a check" move the
      organizing principle names, and the same self-report-vs-evidence distinction Phase 22
      already draws, applied here to *efficiency* rather than *correctness*: Phase 22 objects to
      self-reported evidence backing agent-rule promotion; this objects to self-reported evidence
      backing a workflow-quality rating. Different consumer, same defect. **Scope this as
      efficiency signal only** — feeding it into the futures ledger (structural drift) or into
      agent-rule promotion (Phase 19/22) is a separate decision for whichever of those phases
      lands second, not an assumption to bake in here.

**Warn first, stop second (Marc, 2026-10-30).** Phase 89 now warns the human when a task passes
its token budget or misses Scout's estimate, and tells them a re-plan or re-scout is needed. That
is the same signal as this phase's ceiling, read at a lower threshold. Build it once: the warning
and the hard stop read the same numbers, and the hard stop is the backstop for a run nobody is
watching.

**Not worth building:** a bespoke token-counting/accounting layer inside Sparkle — the CLI and
API already report usage (`--output-format json`'s cost fields, `response.usage`), and
duplicating that is the same mistake Phase 33 already declines elsewhere (don't bundle what the
platform already gives you). Also not worth building: tripping on every individual tool call
inside a subagent's own turn — the granularity that matches how Sparkle actually loses money is
per-dispatch and per-phase, not per-`Bash`-call.

---

## Phase 44 — Agent-facing prose craft (Lens 5) and its lens for Phase 26's remaining shards

**Shipped 2026-08-24 — this phase is closed.** Lens 5 is in `docs/guiding-principles.md`
with all five checks, § Applying these principles maps it to Phase 26, and the lens was then
run as four shards over `agents/`, `context/*.md`, `context/{levels,build-steps,ignite,c4-steps}/`
and `templates/`. **The 43 findings those shards produced were all fixed the same day in
v4.26.2** (Phase 26, `CHANGELOG.md`). Kept below: why the lens exists and how it differs from
Lens 1, because Phase 26 reads against it.

Added 2026-08-23, from a review of [mattpocock/skills'
`writing-for-agents`](https://github.com/mattpocock/skills/blob/main/skills/productivity/writing-for-agents/SKILL.md),
its reference for writing any document an agent consumes — a skill, a `CLAUDE.md`, a doc reached
by a pointer. Checked against `docs/guiding-principles.md` rather than adopted on the source's
authority: four lenses already exist there (Context Economy, Agent-Security Posture, Vendor
Neutrality, Reviewer Load), each with a Principle/Why/How-to-check-it-holds template, each feeding
a named phase per the doc's own § Applying these principles. None of the four covers what this
source covers: not *should this load at all* (Lens 1) or *does the reader know where to look*
(Lens 4), but *given that a passage is in the file, is it placed correctly, and does every
sentence earn its place*.

---

## Phase 45 — Code review smell baseline: the missing nine

> **Re-scope after 7.2.0 (Phase 61) before starting.** The reviewer split moved open-ended
> design-taste smells (God object, feature envy, shotgun surgery, primitive obsession) **out**
> of `build-standards-agent` deliberately — an agent with no track record judging elegance is
> the weak thing Phase 61 removed; that call now sits with the human at the phase gate. So
> "add nine more Fowler smells to the agent" is no longer obviously right. The open question:
> do these nine belong in the standards agent as *near-mechanical* checks (Duplicated Code,
> Data Clumps, Message Chains arguably are), in the adversarial verifier's remit, or nowhere.
> Settle that first; the item below is written against the pre-split premise.

Added 2026-08-23, from a review of [mattpocock/skills'
`code-review`](https://github.com/mattpocock/skills/blob/main/skills/engineering/code-review/SKILL.md),
which carries a fixed 12-item Fowler smell baseline (citing *Refactoring* ch.3) as a fallback
whenever a repo documents no standards of its own. The old `build-code-reviewer-agent`'s
"Code Smell Detection" section carried 6 (God Object/Function, Shotgun Surgery, Feature Envy,
Primitive Obsession, Dead Code, Magic Numbers/Strings), three of which overlap the source's
dozen — leaving nine genuinely missing: Mysterious Name, Duplicated Code, Data Clumps, Repeated
Switches, Divergent Change, Speculative Generality, Message Chains, Middle Man, Refused Bequest.

- [ ] **Add the nine missing smells**, each phrased symptom → fix in the file's existing format.
      Cite the source skill (and, through it, *Refactoring* ch.3) as the catalog.
- [ ] **Make the judgement-call / repo-override framing explicit at the section's head, not
      implicit.** The source skill states both rules plainly: a baseline smell is *"a labelled
      heuristic, never a hard violation,"* and *"a documented repo standard always wins"* — where
      it endorses something the baseline would flag, the baseline is suppressed. This mirrors the
      file's own existing Step 0 framing (a documented `standards.md` pattern already overrides
      bare judgment elsewhere in the same agent) rather than inventing new severity vocabulary.
- [ ] **Sequence after Phase 23's `build-code-reviewer-agent` independence item settles** (give it
      exec ability, or shrink it and move its checks into a deterministic gate) rather than before
      — content added to a section that might get restructured is wasted work if Phase 23 lands
      first. If Phase 23 stalls, do the content addition standalone; it is additive to whatever
      shape the file ends up in either way.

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
      same "measure, don't assert" discipline Phase 21's effort sweep already requires: turns-to-
      plan and human back-and-forth, compared on a `hello-world`-scale brainstorm run on each side
      of the change.

---

## Phase 47 — Diagnosing-bugs: a loop-construction catalog for the Iron Law

**Shipped 7.5.0 (2026-09-10) — see `CHANGELOG.md`.** `context/iron-law.md` phase 1 now carries
the tagged-debug-log convention and the captured-artifact redaction rule inline, and points at
the new `context/iron-law/reproduction-catalog.md` — the ten-rung loop menu, the raise-the-rate
route for intermittent failures, and baseline-then-bisect for timing regressions — from
mattpocock/skills'
[`diagnosing-bugs`](https://github.com/mattpocock/skills/blob/main/skills/engineering/diagnosing-bugs/SKILL.md).

---

## Phase 48 — Wayfinder: fog of war for Level 4 planning

Added 2026-08-23, from a review of [mattpocock/skills'
`wayfinder`](https://github.com/mattpocock/skills/blob/main/skills/engineering/wayfinder/SKILL.md).
`context/levels/level4-planning.md` and `level4-implementation.md` (Phase 3: *"Break down into
sequential phases,"* *"Define milestones for each phase"*) pre-enumerate every phase before any
implementation begins. The source skill's **fog of war** handles work whose later shape genuinely
can't be known upfront: an explicit "not yet specified" holding area for questions that are
in-scope but not sharp enough to plan yet, graduating into real tickets as earlier work resolves
what they depended on.

**This is the one item from this review that is not a quick win.** It is a design question that
may touch the workflow graph's `build.phase-each` loop — and Phase 20 already proved once that a
loop can fail to fit the graph's provenance model (the recovery ladder stayed prose rather than
being forced into schema). Any change here follows that same caution, and needs Marc's sign-off
before it goes near `graph/workflow-graph.yaml`. Problem statement, the borrowed vocabulary, and
the staged path if the spike below confirms a real case: `docs/level4-fog-of-war-design.md`.

- [ ] **Spike first, don't design directly** — route through `/sparkle:research`, the same
      evidence-gated pattern Phase 30's Finding 5 already used for a comparable "should we adopt a
      planning notation" question. Does a real Level 4 task in this repo's own history actually
      hit the shape where later phases couldn't be scoped at plan time? If not, this solves a
      problem Sparkle hasn't had yet — defer.
- [ ] **If the spike finds a real case, prototype fog as prose first**: a `§ Not Yet Specified`
      section in `templates/task-template.md`, no graph change, mirroring the source skill's own
      map-body section of the same name.
- [ ] **Define the fog-or-phase test explicitly**, adapted from the source skill's fog-or-ticket
      test: a later phase gets planned now if its scope is already sharp even though it's blocked;
      it stays fog if the question can't yet be phrased precisely, regardless of how coarse or
      fine the eventual phase turns out to be.
- [ ] **Only after the prose-only version has been used on a real task**, evaluate whether
      `build.phase-each` needs a schema change to formally support graduating fog into a new phase
      mid-build — following Phase 20's exact precedent: a loop that doesn't fit the graph's
      provenance model stays prose, correctly, rather than being forced in.

---

## Phase 49 — Human-centered docs: verification signals, honest limitations, a generated reference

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
the subagent roster has never been benchmarked against its dispatch cost, Phase 27; that UAT
findings don't yet feed the learning loop, Phase 22) that a reader of the user guide never sees.

- [ ] **Add an "It's working if" subsection under each command group** in `user-guide.md` §8: 2-4
      observable signals a human can check without reading source. E.g. for `/sparkle:build`: it
      stopped for your review before committing; the task file has a Trust Ledger block for the
      phase; TDD showed RED before GREEN in the transcript.
- [ ] **Add a "Common questions" subsection per command group, sourced from `ROADMAP.md`'s own
      recorded findings, not invented.** Surfacing that the subagent roster has never been
      benchmarked against its dispatch cost (Phase 27) or that `/sparkle:uat` findings don't yet feed the learning loop
      (Phase 22, until fixed) is the same kind of candid limitation mattpocock's docs cite by
      GitHub issue number — Sparkle's equivalent citation is a `ROADMAP.md` phase name, which
      already exists for nearly every open gap worth admitting to a reader.
- [ ] **Build a generator** — mirroring `story-complete/tools/nsm_context.py`'s derivation of
      `docs/AUTHORING-GUIDE.generated.md` from `nsm/meta.*.yaml` — that produces §8's command-
      reference table from `commands/*.md` frontmatter descriptions alone (the graph's `does` lines it once also read
      were removed in Phase 97), so the table can't drift from the commands it describes. Stage this after the
      two content items above: the generator's job is keeping already-good content in sync, not
      writing it the first time.
- [ ] **Do not build 19 separate per-command pages.** The four-section template earns its place as
      a subsection within the existing single-file `user-guide.md` — matches this repo's own
      preference for removing surface area over adding it, and the content value (verification
      signals, honest limitations) is independent of whether it lives in one file or nineteen.

---

## Phase 50 — Test seam: a declared, human-confirmed test boundary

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
`commands/plan.md`, zero hits. `spec-writer-agent` goes straight from reading context to writing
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
      gate, not a redesign of `/sparkle:plan`'s existing review step; it adds one specific thing
      for the human to confirm rather than a new round of the process.
- [ ] **Bind `build-tdd-agent` to the declared test seam.** Tests get written at the test seam the
      spec named, not wherever is most convenient once the agent is in the code — the same
      discipline the source skill's `tdd` neighbor exercises.
- [ ] **Bind `build-code-reviewer-agent`'s Spec axis to the declared test seam.** A test at a
      different seam than the one the spec agreed to is a review finding, the same way Sparkle's
      Missing/Extra/Misunderstood check already treats other spec departures — this is a new
      instance of an existing check category, not a new category.
- [ ] **Route Lens 5's Leading Words worked example (Phase 44) here** once this ships — `test seam`
      becomes a real, checkable instance of the technique rather than a borrowed one described in
      the abstract.

---

## Phase 51 — A canonical registry of Sparkle's own leading words

**Now runs after Phase 65 (2026-09-03, Marc).** Writing the invented vocabulary into a
canonical dictionary *enshrines* it, so the audit of which coined terms should have been
industry words all along has to come first. What survives that filter is what this phase
documents — a smaller and far more defensible dictionary than the unfiltered one.

Added 2026-08-24, from the same review, extended beyond Phase 50's single term. mattpocock/skills
maintains its leading-word vocabulary (`tight`, `frontier`, `fog of war`, `handoff`, `harness`,
`human-in-the-loop`, `spec`, `ticket`, `session`, `seam`, and more) as a canonical, hyperlinked
dictionary (`aihero.dev/ai-coding-dictionary`) — every doc page across every skill links its
leading words to the same one-time definition, so a term's meaning can't drift between the 19
files that reach for it. Sparkle has no equivalent for its own vocabulary. It already coins and
reuses terms across 40+ agent files — `phase gate`, `blast radius`, `root cause`,
`falsifying observation`, `frontier` (once Phase 46 lands) — with nothing centrally defining them
or checking a file's usage against a canonical meaning. This is distinct from the C4 glossary
(Phase 16/35), which governs a *consumer project's* domain vocabulary, not Sparkle's own
meta-vocabulary for talking about its own workflow.

**Deliberately scoped smaller than Phase 44 or Phase 50** — a registry file and a lint check, not
a new subsystem. Marc asked for this to sit separately from Phase 44 specifically so the lens
document doesn't grow into a second deliverable.

- [ ] **Author `context/leading-words.md`**: one entry per term Sparkle already treats as a leading
      word (start from the four named above, plus `test seam` once Phase 50 ships), each with a
      short definition and the files that currently use it. Modeled on the source repo's dictionary
      entries, not copied verbatim — Sparkle's terms are its own. **Disambiguate `test seam` from
      Phase 18/19's capitalized `Seam 1`–`4` explicitly in its entry** — the one instance in this
      registry where Sparkle's own vocabulary collides with itself, and exactly the kind of drift
      this file exists to catch before it spreads further than the two roadmap phases that already
      have it.
- [ ] **Add a lint check, in the spirit of `scripts/glossary-lint.sh` (Phase 16) but scoped to this
      file rather than a consumer project's C4 glossary**: flag a term used in `agents/` or
      `context/` with a definition that contradicts (not merely doesn't cite) the registry entry.
      Advisory first, per this roadmap's own rollout discipline for every new gate — do not ship
      this as a hard block on the first pass.
- [ ] **Do not build a second glossary aggregator.** The C4 glossary already has one
      (`c4-glossary-aggregator-agent`); this registry is small enough, and changes rarely enough,
      to stay hand-maintained — building automation for it before it has ever drifted would be
      exactly the kind of unrequested infrastructure the maturity-not-factory instinct argues
      against.
- [ ] **Seed the first five entries from what this review already found**: `test seam` (Phase 50),
      `phase gate`, `blast radius`, `root cause`, and `frontier` (once Phase 46 ships) — five real
      terms already load-bearing across the agent surface, not five terms invented to fill the
      registry.

---

## Phase 52 — Lane-mirrored command structure

**Mostly shipped; five cleanup items remain.** Added 2026-08-26 and pulled to the front of the
queue in the same edit (Marc), following the precedent Phases 18 and 19 set: the number records
when it arrived, not where it sits. PR1–PR3 landed in `5.0.0`, `5.1.0` and `6.0.0` — the command
surface is already renamed and merged, so **the structural churn this phase warned about is
behind us**. What is left below is cleanup, and no longer blocks the phases that were sequenced
after it. Phases 61 and 62 shipped in `7.2.0` / `7.3.0` — the reviewer split and the trust
package the capability map (Phase 58, `7.1.0`) pointed at.

The full design, its three open decisions, and the PR-by-PR execution plan live in
[`docs/lane-mirrored-command-structure-design.md`](docs/lane-mirrored-command-structure-design.md)
— written as the design record so this section stays a queue entry rather than a second copy that
drifts. What follows is only what the queue needs to know.

Sparkle's workflow graph already models the command surface as lanes, but nothing in the file
system or the command names reflects it. What began as a rename pass became a taxonomy redesign
once each command was checked against what it actually does: `creative` and `spike` are jargon,
`uat-init` and `ux-ingest` exist as separate commands only because `/sparkle:ignite` never grew
subcommands, `verify` and `uat` are the same "prove it works" check in two files, and
`/sparkle:auto-build` has a real conflict with this repo's own guiding principles
(`docs/guiding-principles.md` Lens 2 Principles 6 and 7) that Phase 27 already records as an
unbenchmarked tier.

**Why it goes first:** it changes the surface every later phase edits. Phases 23, 26, 44, 45 and
50 all touch `commands/` and `agents/` file references; running them before the rename means
paying for those references twice.

**D1–D3 settled 2026-08-26 (Marc), before PR1.** D1: **the lane prefixes do not ship.**
`/sparkle:go` is already the documented entrypoint that infers the next action, so per-command
name discoverability is a second-order problem, and prefixes trade a one-time gain for
permanently longer names on every invocation. PR3 therefore shrinks to the two jargon fixes and
the graph lane renames they need; the prefixes become a separate, later decision judged on
whether the slash menu is actually the surface people use. D2: **if a prefix scheme ever ships
it is declared-partial** — a grouping affordance for the crowded lanes, not a total function,
and the design doc has to say so rather than leave the asymmetry looking like an oversight.
D3: **time-box a `skills/`-layout test before Phase 3 is scheduled** — PR1–PR3 do not depend on
the answer, Phase 3 entirely does, so it is a blocking prerequisite on that phase and nothing
earlier.

**PR1 shipped in v5.0.0 (2026-08-26)** — `/sparkle:auto-build` and its three agents are gone,
the `auto_build` branch is out of `entry.dispatch-fork`, and the benchmark harness runs again.
See `CHANGELOG.md` § [5.0.0].

**PR2 shipped in v5.1.0 (2026-08-26)** — `/sparkle:uat` is `/sparkle:verify uat`,
`/sparkle:uat-init` is `/sparkle:ignite uat`, `/sparkle:ux-ingest` is `/sparkle:ignite ux`. Both
merged commands are dispatchers into `context/verify/` and `context/ignite/`, so `init.md` fell
from 986 lines to 115 and `verify.md` from 344 to 137 rather than growing. `prove.uat-gate`,
`ops.uat-init` and `map.ux-ingest` stay distinct nodes; `entry.dispatch-fork`'s branch keys are
invocations now, not command names. See `CHANGELOG.md` § [5.1.0].

**PR3 shipped in v6.0.0 (2026-08-26)** — `/sparkle:creative` is `/sparkle:design`,
`/sparkle:spike` is `/sparkle:research`, and fifteen agent files moved with them. The graph
lanes are `entry` · `spec` · `build` · `verify` · `learn` · `land` · `ops`: `map` is
eliminated, and `map.spike` is now the lifecycle node `spec.research` with conditional
provenance, an `entry_points` declaration and `next: spec.intake`. Breaking twice over —
the old command names do not resolve, and every ledger recorded against a `shape.*` /
`make.*` / `prove.*` / `map.*` node fails check P2 until its ids are updated. See
`CHANGELOG.md` § [6.0.0] for the rename tables and the migration note. **Phase 52 closes
with PR3; the items below are what it deliberately did not do.**

- [ ] **Auto-build does not come back without the two things it never had.** The guiding
      principles argue for hardening rather than prohibition, and the call in PR1 was to cut
      now and rebuild compliant later — so this is the standing condition on any rebuild, in
      any form, under any name: a **blast-radius circuit breaker** that can stop an in-progress
      run when a phase's actual diff looks anomalous against the phase plan
      (`docs/guiding-principles.md` Lens 2 P7), and a **benchmark** showing the autonomous tier
      does better work than repeated `/sparkle:build`, not merely faster work (P6, and Phase 27's
      own "projected, not yet benchmarked"). The punch list from the four 2026-08-08 audit passes
      is preserved in § Dropped, under *Unattended-mode hardening for `/sparkle:auto-build`*; it
      is the starting spec, not a separate effort.
- [ ] **Finish the `creative` → `design` rename in the task-file schema, or decide it never
      moves.** PR3 renamed the command, its four agents and its graph node, and deliberately
      stopped at the schema: `## Creative Phases` and `**Creative Phase Required**` are entries
      in `taxonomy://TASK_SECTIONS` and `taxonomy://CREATIVE_PHASE_TYPE`, and `.sparkle/creative/`
      is the directory they name. Those three move together or not at all — renaming the
      directory alone splits one vocabulary across two names. The cost is what kept it out of
      PR3: `scripts/taxonomy-lint.sh` gates `/sparkle:plan` and `/sparkle:build`, so renaming a
      required section invalidates **every task file ever written**, not just in-flight ones —
      a strictly harder migration than the ledger one PR3 already imposed, and through a hard
      gate rather than an advisory one. Worth doing only alongside a migration helper, or worth
      recording as permanent. The reasoning is in `context/memory-manifest.md`; do not let a
      future rename sweep decide it by accident.
- [ ] **Stop `CLAUDE.md`'s command table from carrying a second copy of every command's
      description.** v6.0.1 rewrote all fifteen `description:` frontmatter lines and synced the
      table to match, but syncing preserves the defect it just fixed: two sources for one fact,
      which is exactly what `docs/guiding-principles.md` Lens 1 tracks. The proof it drifts is
      that the table had already lost `/sparkle:c4` and `/sparkle:rules-index` entirely before
      v6.0.1 restored them, and its wording had diverged from the frontmatter on all thirteen
      rows it did carry. Either generate the table from `commands/*.md` frontmatter, or add a
      guard check that fails when they disagree (the cross-check is ~15 lines of awk — a row per
      command file, purpose matching `description:` verbatim). The `Complexity` column is genuine
      extra information and has no home in the frontmatter, so deleting the table outright is not
      the answer.
      This is one instance of a general class — a restated fact (prose copy of a frontmatter
      field, a doc claim about what a script/check does) going stale independently of its source
      — that `docs/guiding-principles.md` Lens 1 already names and that `doctor` C8/C14/C15 and
      `scripts/reference-guard.sh`/`glossary-lint.sh` each already gate one narrow slice of
      (memory-file naming, glossary staleness, path existence). **Scope this fix to the one
      table**, not a general-purpose "document drift" checker/fixer command: Sparkle is
      low-adoption today, so new surface area is a cost to justify per instance, not something to
      build ahead of a second confirmed case. If a third restated-fact defect turns up elsewhere,
      that is the point to revisit whether a shared mechanism earns its keep — not before.

- [ ] **Make `scripts/agent-registry-guard.sh` recursive before any agent moves into a subfolder.**
      It globs `agents/*.md` non-recursively today, so moved agents would silently stop being
      checked rather than failing — the worse of the two outcomes, and invisible at runtime.
- [ ] **Time-box a `skills/`-layout test before scheduling Phase 3 (D3's blocking prerequisite).**
      One hour: move one low-traffic command to `skills/<name>/SKILL.md`, confirm Claude Code
      registers it and that it can bundle its own supporting files. If per-command directories
      win, Phase 3's reorg is a different shape entirely and the lane-folder classification never
      happens. Do not schedule Phase 3 on a guess.

---

## Phase 53 — Agentic Archaeology: why the code is shaped this way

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
inverted evidence gate. The spike-card contract's traceability rule (every finding carries an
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

**Why it sits behind Phase 52 rather than ahead of it:** it declares a command name and a graph
node that PR3 renames. Landing first means renaming the command, the agents, the node and every
test reference twice — Phase 52's own argument, applied to Phase 52.

- [ ] **PR1 — the history lane, standalone.** A new research agent treating `git log`/`log -S`/
      `blame`/`gh pr`/`gh issue` as graded evidence, with its own A–D rubric and its own
      degradation detection (shallow clone, squash-merge, no `gh`, vendored code — all detected at
      framing, never mid-run). Dispatchable from the existing `/sparkle:research` as a sixth lane, so
      **the whole bet is testable before any new command exists**: if git history doesn't yield
      gradable evidence in practice, nothing after this is founded — and the lane still earns its
      place in the forward pipeline.
- [ ] **PR2 — the taxonomy, the gate, and the command.** `CONSTRAINT` / `SCAR` / `DEBT` / `DRIFT` /
      `UNKNOWN`, the inverted evidence gate, the artifact template ordered by risk-if-changed-blind
      (Lens 4 *Route*), the graph node, and the `entry.dispatch-fork` branch key.
- [ ] **Fix the memory-manifest hole while adding to it.** `context/memory-manifest.md`
      § Canonical Directories does not list `.sparkle/research/` — verified by grep, no match — so
      every spike artifact already classifies as **STRAY** under the drift rule. It is advisory
      only, which is why nothing has failed and nobody has noticed. Adding an archaeology directory
      without fixing `research/` doubles the hole; both go in together.
- [ ] **PR3 — retarget the adversarial pass and feed the forward loop.** Point
      `research-adversarial-agent` at the deletion-licensing verdicts, and write the `/sparkle:plan`
      handoff (the `research-planning-handoff` shape) so a plan touching archaeologically-marked code
      inherits its `CONSTRAINT` rows automatically. **This is the payoff** — without it the artifact
      is a report nobody reads at the moment it matters.
- [ ] **Confirm the git-query path is shared with Phase 22, not duplicated.** Phase 22 already
      lists *"post-merge git archaeology"* as a ~zero-cost external signal ("git already knows").
      Same source, different question — one helper, not two.
- [ ] **Settle D1–D5 before PR1.** Distinct command vs. a mode of `research`; the command name
      (the design record recommends `/sparkle:why`, since Phase 52 is actively *removing* jargon
      names and shipping `archaeology` would contradict that in the same release); whether
      `UNKNOWN` counts as success (it must, and no later metric may reward verdict density);
      write-back scope; and the cost bound.
- [ ] **Code-annotation write-back stays deferred behind Phase 39 (citation staleness).** An
      annotation pointing from a code site at a finding is a citation like any other, and drifts
      like one.

---

## Phase 54 — Bug-hunt remediation: 30 verified defects in the executable surface

Added 2026-08-28 from an adversarial sweep of `scripts/`, `hooks/`, `benchmark/` and
`tools/`. All 30 were verified by a failing test, none a code-read guess. Findings, failure
scenarios and fix instructions live in
[`.untracked/bug-hunt-2026-08-28.md`](.untracked/bug-hunt-2026-08-28.md) — this entry is the
queue position, not a second copy.

**All 30 defects shipped, across PR1–PR5 (2026-09-01 → 2026-09-02) — see `CHANGELOG.md`
for what each changed.** `tests/bug-hunt/` is green un-gated (`all 72 passed`), `bug_gate`
is deleted, and `SPARKLE_BUGHUNT` gates nothing. The Windows suite is green too — 25
pre-existing failures fixed in `6.0.4`, of which five were real defects in shipped code that
a POSIX-only suite would have hidden.

**The lesson worth carrying to the next hunt.** Three of the hunt's own proposed fixes were
wrong, and all three failed the same way: each was checked against the defect it targeted
and not against the behaviour already pinned around it. The widened `subagent_type` pattern
needed a closing anchor per alternative or it matched a prefix and reported a documentation
placeholder as a real dispatch. BUG-28's `LIMIT * 2` dropped a 950-line file out of `huge`
and broke a test predating the hunt — the `-100` was deliberate softening, and being
*affine* was the defect, not its existence. And BUG-06's proposed idempotency contradicted a
pinned contract (a repeat request for the same branch must exit 1), passing locally only
because `pwd` and `git worktree list --porcelain` spell Windows paths differently, so the
check silently fell through to git's own error. **Do not apply a hunt's proposed fixes as
written.** Each one is a hypothesis about the defect, not about the tests around it.

- [ ] **Lift the `-C`/`.cwd` repo resolution into one helper the three hooks
      share.** The hunt document recommended this alongside BUG-23, on the
      grounds that three copies is how they came to disagree in the first place.
      PR1 did the per-file fix instead and left this open, for a reason worth
      recording: `protected-branch-guard.sh` and `secrets-scan-guard.sh` both
      state, in a comment, that there is deliberately no I/O above their fast
      path, and sourcing a helper puts a file read on every Bash call the agent
      makes. A shared helper has to be inlined at package time, or the fast path
      has to move — either is a real design decision, not a tidy-up, and it does
      not belong in a bug-fix PR.

- [ ] **Add a `shellcheck` gate to `.github/workflows/tests.yml`.** Infrastructure finding,
      not a defect: the repo is ~24 hand-written shell scripts, `# shellcheck` directives
      already appear in the source, and the tool is consulted by hand but never run. It
      would have caught BUG-17 outright (SC2064) and flagged BUG-20's vicinity (SC2086).
      One line in the workflow; it is a continuous gate, which is why it belongs in CI
      rather than in a hunt.
- [ ] **Run the suite on Windows in CI, or accept that nothing does.** Fixing the 25 above
      makes the suite green on Windows *today*; nothing keeps it that way. Every one of
      those failures existed because `.github/workflows/tests.yml` runs `ubuntu-latest`
      and nothing else. Adding `windows-latest` to a matrix is a few lines, but it was
      deliberately **not** bundled into the fix: the suite was verified green on this
      machine's Git Bash, and GitHub's Windows image is a different layout again
      (its `jq`, its Git Bash, its Python), so a job added blind would likely land red on
      the next PR — and a CI job people learn to ignore is worse than none. Verify the
      suite against that image first, then add the job. Until then `tests/README.md`
      states plainly that Windows is unverified by CI.

- [ ] **Dissolve `tests/bug-hunt/`.** Now unblocked and deliberately not bundled into
      PR5. Every gate is gone — all 30 defects shipped, `bug_gate` is deleted, and the
      tree is green un-gated — so by `tests/README.md`'s own rule the directory has
      served its purpose: the cases belong in `tests/scripts/` and `tests/hooks/` beside
      their siblings, and `gate.sh`'s remaining fixtures (`mk_bare_repo`,
      `mk_sparkle_repo`, `run_hook`, `current_branch`) belong in `tests/lib/assert.sh`.
      Kept separate because relocating 72 passing cases is a test-layout change with its
      own regression risk, and doing it inside a fix PR buries the fixes it ships with.

**Areas the sweep did not cover**, so a second pass has a starting point rather than
re-deriving one: `scripts/lib/graph-validate.awk` and `provenance-validate.awk` (641 lines,
the densest logic in the repo and the home of the fail-closed transition check),
`templates/claude_transcript_to_md.py`, `taxonomy-lint.sh`'s rule bodies, `glossary-lint.sh`,
and the `commands/`/`agents/` prose. Mutation testing was not run; scoped to `benchmark/` it
is the highest-signal targeting data for that second pass.

---

## Phase 55 — Grounding the feedback loops: vertical slices, and closing the open ends

Added 2026-08-31 from a review of where Sparkle takes in information from outside its own
inference. **This phase shares Phase 22 — Outcome-based evidence's thesis (the more grounded a
gate's verdict, the better) and its metric (the grounding ratio).** Phase 22 named the two
ungrounded ends — *deciding what to build* and *learning whether it worked* — and the cheap
signals the system already generates and discards. This phase is the structural companion: it
changes *when* the grounded signals become available, and wires the two loops Phase 22 did not
cover.

**Do Phase 22's two cheapest items first** — capture the human phase-gate verdict, and delete
the UAT learning exclusion (`context/verify/uat.md`: *"UAT findings are not pattern-extraction
targets"*). They are the external labels the items below assume exist; without them this phase
has nothing grounded to feed.

### Vertical slices as the default phase decomposition

**Independently corroborated 2026-09-03 (Marc, from the README review):** `README.md`'s own
"Multi-Phase Implementation with Human Gates" illustration was itself horizontal — schema,
then service, then endpoints, then frontend — directly contradicting the sentence beneath it
promising each phase is "a working, tested increment." The example was corrected to a steel
thread in the free tier; **the enforcement half is this item**, and a plan whose first phase
delivers no user-reachable path is the thing to flag.

`commands/plan.md` Step 5 asks each phase for "testable, demonstrable progress" but only
mandates that the *final* phase delivers the entry-to-success flow. `context/levels/level3-planning.md`
then frames decomposition as Component Analysis plus Work Items with dependencies
(`WI-001 → WI-002`), which invites horizontal layering — all the models, then all the
endpoints, then the UI. When phases are horizontal, `/sparkle:verify`, `/sparkle:verify uat`,
and any real "click it" human review cannot run until the last phase, so every grounded signal
arrives at maximum blast radius.

- [ ] **Make Phase 1 a full-stack slice by contract.** The thinnest working entry→success path
      through every layer the feature touches, demoable on its own; each later phase widens or
      deepens it. Planning-context edit — `context/levels/level{2,3,4}-planning.md`,
      `commands/plan.md` Step 5, `context/acceptance-criteria-requirements.md` — plus a
      `spec.plan-gate` check that Phase 1 names a
      concrete entry point and success indicator it makes *real*, not "the schema" or
      "scaffolding". SPIDR (the split INVEST's Negotiable is cut with, already cited in Phase 22
      and the determinism-ladder section) is the reference for cutting a slice thin without
      cutting it horizontal.
- [ ] **Let `verify` run between build phases.** Today `verify` is only reachable
      after the last phase. Add an optional, budget-bounded per-slice checkpoint after a phase's
      approval so a completed slice can be tested and UAT-walked before the next
      one starts — not a second mandatory gate.
- [ ] **Grow the UAT E2E spec incrementally.** `uat-e2e-spec-writer-agent` (`context/verify/uat.md`) runs once, PASS-only,
      at the end of build. With per-slice verify available, each slice's walker telemetry can
      extend the spec as it lands, so the E2E suite tracks the feature instead of being written
      after it.

Product framing (Sparkle is a maturity system, not a factory): this is not about shipping
faster. It shrinks the distance between a decision and the evidence that it was wrong — the
`replan` signal, which `docs/workflow-graph-design.md` calls "a learning event about the
planner… [that] fires mid-flight when the evidence is freshest", gets cheaper and earlier.

### The two loops Phase 22 did not cover

- [ ] **A `verify` → `spec` channel.** `/sparkle:verify` returns a test/build/lint verdict. A
      failure that is a *spec* defect — an untestable AC, a wrong success criterion — has
      nowhere to go but an ad-hoc manual replan. The `amend`/`replan`/`restart` machinery
      already exists and already points upstream at `/sparkle:plan`; it only fires from inside
      `build`. Let `verify` emit the same structured "spec defect, not code defect" signal,
      recorded as a deviation with the lesson captured.
- [ ] **Promote the reflection's ecosystem dimension.** Every reflection rates "Claude Code
      ecosystem effectiveness" (Dimension 2, `agents/reflection-agent.md`) into a document with
      no promotion path — Dimension 1's task learnings flow to `agent-rules/_learned/`,
      Dimension 2 flows nowhere. Aggregate Dimension 2 across tasks (a `git log` over
      `.sparkle/reflection/`, the same proxy style as Phase 22's git archaeology) so a recurring
      ecosystem complaint surfaces as a roadmap item instead of dying one reflection at a time.

### Standing rule

Phase 22's decision rule — *when choosing between two improvements, prefer the one that
raises the grounding ratio* — landed 2026-09-04 as `docs/guiding-principles.md` Lens 6
(Compounding: Ground, Close, Label), corroborated by an external framing (see § audit
provenance). It is now a standard changes are held to, not a line item. Every item in this
phase was found by applying it.

---

## Phase 56 — Deterministic context selection for the agentic code review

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

- `SYSTEM PATTERNS` (a `standards.md` excerpt) and the `NAMING CONVENTIONS` term pack are
  injected into the reviewer's dispatch prefix by the orchestrator — no agent judgment
  (`context/batched-context-loading.md` Rule 2, `context/build-steps/step8-code-review.md`).
- The glossary naming check (Step 0.5) runs `scripts/glossary-lint.sh` against the
  changed-files list — a script, not the agent's eye.

### Where it does not — the deliberate gap to revisit

`context/batched-context-loading.md` states the current choice explicitly: *"Conditional,
task-specific docs (user-journey, `api-*-requirements.md`, `canonical-taxonomy.md`) are NOT
pre-injected — the agent loads them itself because whether/which one is needed depends on the
task."* So `build-code-reviewer-agent.md` today has the sub-agent decide:

- which API checklist applies — it greps `tasks/<slug>.md` for `"REST API: Yes"` / GraphQL
  mentions and loads `context/api-rest-requirements.md` (or not);
- whether the observability checklist applies — *"any code that handles HTTP/GraphQL/gRPC…
  background workers…"* is a judgment call;
- which `agent-rules/` files match — *"based on file extensions, directory paths, topics
  from the task description"*;
- whether a `creative/<slug>-*-user-journey.md` doc exists and should gate the review.

The signals under those calls are **already structured**: the task file carries a
`REST API: Yes` line, the plan frontmatter records task type, a user-journey doc either
exists at a known path or does not. The decision is delegated to the agent for prefix
economy (`context/cacheable-prompt-layout.md` wants the injected block lean), not because
the signal is ambiguous.

### The move

- [ ] **Resolve the conditional set upstream.** Have the build orchestrator read the
      structured fields once (task type, `REST API` / `GraphQL` flags, user-journey doc
      presence, matched rule files) and inject *exactly* the matching checklists and rule
      files into the reviewer's dispatch prefix. The agent stops deciding what to load;
      it reads what it was handed. Injecting only what applies keeps the prefix lean, so
      this does not fight the cacheable-prompt-layout constraint — it is
      deterministic-and-lean, not deterministic-by-bloat.
- [ ] **Make the selection auditable.** The orchestrator emits the resolved context set
      (which checklists, which rule files, why each) into the phase record, so a review's
      inputs are inspectable after the fact and a missing checklist is a visible defect,
      not an invisible one.
- [ ] **Scope: the agentic reviewer specifically, not implementers.** An implementer
      pulling its own context is lower-risk — its output is checked by the tests it must
      pass and by the reviewer downstream. The reviewer is the last automated gate before a
      human, so its input selection is where non-determinism costs the most. Do not extend
      this to the TDD or batch-test agents without a separate reason.

Relation to other phases: shares `build-code-reviewer-agent.md` with **Phase 23**
(`build-code-reviewer-agent` independence, severity fast-path) and **Phase 45** (the missing
nine code-review smells) — sequence loosely after both, same file, redesign risk. Loosely
aligned with **Phase 22 / Phase 55**'s grounding thesis (a more grounded selection stage),
but not dependent on them.

---

## Blocked — real work, no order number until a prerequisite is settled

These are not deprioritized and not dropped. Each is blocked on a decision or an artifact that
does not exist, and giving them a queue position would imply they are ready.

### PR descriptions need a more human voice

**Unblocks when:** Marc names the other project with the pre-existing solution, so this can
port an approach that's already proven rather than re-deriving one.

Added 2026-08-12. `context/pr-conventions.md` § 1's `Intent` → `Story` → `Verification` shape
fixed the structural complaint (jargon checklist, buried intent) but Marc flagged separately
that the voice itself — the actual prose register the sections are written in — still isn't
where he wants it. Same shape as the now-dropped `base-standards-template.md` comment-style
item (§ Dropped): a real requirement, not yet actionable without something concrete to match
against.

- [ ] Identify the specific other project and what its solution actually does (a prompt, a
      style guide, a worked example) — Marc has one in mind but it isn't named here yet.
- [ ] Decide what "port" means: adopt its voice wholesale, extract a reusable technique, or
      use it only as a calibration reference while keeping `pr-conventions.md`'s own structure.

### NFR INVEST criteria — needs a task-native rewrite

Split 2026-08-08. The original finding stands for half of Sparkle's work and doesn't apply to the
other half: the criteria below reinvent Story Complete's already-shipped, versioned INVEST/SPIDR
gate (`meta.invest-gate.yaml` v1.1, `meta.spidr-gate.yaml` v1.0) — but only for `End-User Feature`
tasks, which route through Phase 19's Seam 4 tool call instead. Story Complete's own principles
disclaim `NFR/Infrastructure` work entirely, so there is no gate to duplicate for that half. The
`NFR/Infrastructure` criteria are legitimate, non-duplicative Sparkle-native work — but several
assume a `story.`/`scene.` graph those tasks will never have.

**Unblocks when:** the `[EUF]`-tagged criteria below are rewritten as task-native equivalents.

> **Split 2026-08-08, not simply deferred.** The original finding stands for half of Sparkle's work and doesn't apply to the other half: the criteria below reinvent Story Complete's already-shipped, versioned INVEST/SPIDR gate (`meta.invest-gate.yaml` v1.1, `meta.spidr-gate.yaml` v1.0) — but only for `End-User Feature` tasks. Story Complete's own principles disclaim `NFR/Infrastructure` work entirely ("does not manage implementation... does not manage code"), so there is no gate to duplicate for that half. Routing, not waiting:
>
> - **`End-User Feature` tasks:** do not build an INVEST/SPIDR gate in Sparkle. Once a task is linked to a Story Complete story (authored upstream, consumed via the Seam 4 tool call), `build-verifier-agent` calls Story Complete's already-active gate instead. This is integration work inside Seam 4, not a separate Sparkle mechanism — the criteria below tagged **[EUF]** describe what that call replaces, not what Sparkle builds.
> - **`NFR/Infrastructure` tasks:** the criteria tagged **[NFR]** below are legitimate, non-duplicative Sparkle-native work. Not yet buildable as drafted, though — several assume a `story.`/`scene.` graph NFR tasks will never have. **Open item, not done in this pass:** rewrite the [EUF]-tagged criteria into task-native equivalents before scheduling this half.

Today a task goes from `/sparkle:plan` to `/sparkle:build` with **no quality bar on the task itself**, and `/sparkle:plan`'s "Implementation Roadmap" splits work into phases with no named method — so split quality varies per run and nobody can review a decomposition against a standard.

[INVEST](https://en.wikipedia.org/wiki/INVEST_(mnemonic)) (Bill Wake, 2003) supplies the bar; [SPIDR](https://www.teamretro.com/guides/agile-estimation-guide/spidr-story-splitting/) (Mike Cohn) supplies the remedy when it fails. With the graph underneath, most of INVEST stops being a checklist and becomes a query — for the `End-User Feature` half; the `NFR/Infrastructure` half has no graph underneath it, ever.

- [ ] **Independent [Both]** — node-set intersection against every in-flight task. *Tier 1.* Sparkle already knows what is in flight (discovery off branch tips) but has never been able to answer *do these two tasks collide*, because prose task files have no comparable surface. This catches two people picking up colliding work before either starts. Task-native already — doesn't need the graph for either track.
- [ ] **Valuable [EUF]** — an edge exists from the task to a `story.`/`arc.` node, or it doesn't. *Tier 1.* No NFR equivalent drafted yet — "valuable" for infrastructure work isn't a graph-edge question.
- [ ] **Small [Both, two computations]** — blast radius under a threshold. *Tier 1.* **[EUF]** rides Seam 3/Seam 4 — graph blast radius (nodes touched, rules governing them, arc boundaries crossed), a Story Complete computation Sparkle calls. **[NFR]** is a separate, Sparkle-native computation (files/rules touched, no graph) — not yet specified.
- [ ] **Testable [EUF]** — every AC maps to a `scene.` node carrying assertions. *Tier 1.* NFR equivalent likely overlaps Phase 8's own field-presence checks (`Verification Method` block completeness) rather than needing new machinery — worth checking before building a second thing.
- [ ] **Estimable [Both]** — computable proxy: blast radius resolvable, no open `TAXONOMY_GAP`. *Tier 1→2.* Task-native for both tracks once each has its own blast-radius computation.
- [ ] **Negotiable stays Tier 3, both tracks.** It is about whether scope can still be discussed; there is no artifact to check. Do not mechanise it.
- [ ] Decide the **"Small" threshold and who owns it**, per track — a project config key, or derived from historical phase sizes once Phase 15/17 telemetry exists. Open question, see below.

`/sparkle:research` is already SPIDR's **S**, built months ago and never named as one fifth of a system. Naming it completes the set and gives the other four cuts a home. Everything below is **[EUF]** — it enumerates cuts from graph structure, which `NFR/Infrastructure` tasks don't have. An NFR-native decomposition method, if one is worth building, is a separate open item.

- [ ] **Enumerate candidate cuts from graph structure** rather than inventing a decomposition: **P**aths from `scene.`/journey nodes, **I**nterfaces from container boundaries, **D**ata from entity nodes, **R**ules from `rule.` nodes. *Tier 2 — traversal enumerates, the model chooses the seam.*
- [ ] **Wire the loop**: INVEST fails Small → SPIDR enumerates → model picks the seam → re-check INVEST. A task cannot enter build until it passes.
- [ ] **Record which cut was taken** on the task file, so a decomposition can be reviewed against a named method instead of taste.
- [ ] Re-check Independence at phase boundaries, not only at plan time — a task that discovers new nodes mid-build was checked against stale data.

### NFR quality dimensions — promoted to Phase 64

**Promoted 2026-09-17.** Surfaced 2026-08-08 from a stakeholder-reporting question, corroborated
2026-08-17 by Addy Osmani's ["Agentic Code Quality"](https://addyo.substack.com/p/agentic-code-quality)
("software quality isn't a single metric... a collection of signals of varying importance").
The prerequisite this was waiting on — *what does a checkable security/performance/
accessibility/reliability rule look like as a spec artifact* — is answered by industry standards
that already exist per dimension (WCAG, OWASP ASVS/API/LLM Top 10s, Apdex, SRE SLO/SLI), so
there is nothing left to decide before scheduling it. Full entry, the standard-by-standard
mapping, and where each one plugs into the existing pipeline now live at **Phase 64** and
`docs/nfr-quality-dimensions-design.md`. Distinct from § Blocked's separate *NFR INVEST
criteria* entry above, which is a different, still-open prerequisite (INVEST/SPIDR splitting,
not quality-dimension coverage) and stays blocked.

---

## Phase 60 — Work item types: five values, and modernization gets a home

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
- [ ] **Stop using complexity as a proxy for work type.** "Level 4 = architectural changes"
      conflates *blast radius* with *kind of work*; an architectural change can be small and
      a feature can be enormous. Let the level mean blast radius only. **Phase 19 Seam 3
      already proposes deriving complexity from blast radius** rather than asking for it —
      same fix from the other side, and the two should be checked against each other before
      either lands.
- [ ] **Edit surface, because this is the expensive one:** the closed set itself,
      `scripts/taxonomy-lint.sh`, the applicability table, `agents/spec-writer-agent.md`,
      `templates/task-template.md`, and the complexity/levels context. A closed set means a
      missed site fails a gate rather than degrading quietly, which is the good news.

---

## Phase 61 — Split the code reviewer: a standards agent and an adversarial verifier

**Shipped 7.2.0 (2026-09-07) — see `CHANGELOG.md`.** `build-code-reviewer-agent` became
`build-standards-agent` (conformance + security, `sonnet`/`low`) plus the new
`build-adversarial-verifier-agent` (`opus`/`high`, build Step 8b): mutation testing on the
phase diff plus adversarial edge-case tests it must prove discriminate, output is evidence
not opinion. `scripts/adversarial-guard.sh` enforces the "earns its place" bound. Phase 25's
mutation check lands here (once per phase, independent grader); its deferred survived-mutant
contract is resolved — log, don't block. The Trust Ledger persistence that Phase 62 consumes
shipped in the same release.

---

## Phase 62 — The trust package: make the human gate cheap

**Shipped 7.3.0 (2026-09-07) — see `CHANGELOG.md`.** `/sparkle:ship` now assembles a
one-screen `## Trust package` section into every PR body (`context/ship/trust-package.md`),
transcribed and cited from the `## Trust Ledger` blocks (Phase 61's persistence half), the
provenance ledger, the UAT report, and the reflection's deferred findings. It carries one
line per evidence class plus a mandatory `### Not covered` list — mutation survivors,
untested paths, deferred debt, still-open UAT findings, optional gates that never ran.
`scripts/pr-body-guard.sh --require-trust-package` (B4) fails the body if the section or its
`### Not covered` subsection is empty; the flag is mode selection, not an override, so the
guard stays § 1-universal. `context/pr-conventions.md` § 2.7 documents it.

---

## Phase 63 — Quality engineering: an implementation plan, not a decision record

Added 2026-09-03 from the README review. **Depends on Phase 60** — characterization testing
only has a home once `Technology` is a work item type that can require it.

`docs/quality-engineering-strategy.md` is named like a strategy and scoped like a decision
record: it answers exactly one question — why the file-classification test-presence gate was
removed on 2026-08-08 — and its § "Watching for the signal that trust is drifting" concedes
the honest gap. Marc's call, 2026-09-03: it needs a real implementation plan.

The gaps below were checked against the repo, not assumed. Each entry needs **where it plugs
in, which agent owns it, which gate it reports to** — or an explicit statement that it is out
of scope, with the reason.

**Design record for three of these gaps:**
[`docs/adversarial-technique-gating-design.md`](docs/adversarial-technique-gating-design.md)
(2026-09-08) answers *fault injection*, *contract testing*, and *characterization testing* as
gated passes added to the shipped `build-adversarial-verifier-agent` (Phase 61) rather than a new
subagent per technique — the roster stays flat, and Phase 61's existing clean-pass/variant-fail
bound generalizes across all three without a new script check. It also settles the *"say what is
deliberately out of scope"* bullet for two other gaps: *diff coverage* and *flake detection* are
Tier-0 facts about a test run, not adversarial attacks, and belong beside `build-verifier-agent`
or in a new script gate, not in this agent; *property-based testing* is not a fourth pass at all
but a candidate-generation strategy folded into the existing adversarial-test-authoring step. Not
built — see the doc's own § 9 open decisions and § 10 execution plan before starting PR1.

- [ ] **Mutation testing** — the diff-scoped per-phase check **shipped 7.2.0** in
      `build-adversarial-verifier-agent` (Phase 61): runs at build Step 8b, survivors logged to
      the Trust Ledger, `scripts/adversarial-guard.sh` bounds the tests it keeps. What this plan
      still owns: the full-codebase sweep for legacy code, and the hardening-run documentation
      standard (Phase 25's two open bullets). This entry is now "reference the shipped check and
      cover the sweep," not "the whole story of how Sparkle checks its tests." Also still owned
      here: the tool table (`build-adversarial-verifier-agent.md`'s Python / JS-TS / Java / Rust /
      Go list) covers five language ecosystems — any stack outside it silently falls to
      `mutation: n/a`, quietly losing Step 8b's core check. Extend the table as new stacks gain a
      real mutation tool rather than treating the current five as the permanent boundary (found
      2026-09-17, checking an external harness-pipeline lesson against this phase).
- [ ] **Fault injection testing** — nothing today, confirmed by search, and distinct from
      mutation testing above rather than a duplicate of it: mutation testing asks whether a
      test would catch a broken *implementation*; fault injection asks whether the *system*
      degrades correctly when something it depends on fails — a thrown exception, a timeout,
      a malformed response, a dropped connection. Needed wherever a phase's code adds an
      error-handling, retry, or fallback path, which `Architecture`/integration work does by
      definition. Scope it the same way Phase 25 scopes mutation testing: faults injected at
      the seam a single phase's code just introduced, checked against the tests that phase
      just wrote — not a standing chaos-engineering harness against a live system, which is a
      different, larger, and separately-justified piece of work if it's ever wanted.
- [ ] **Characterization / approval testing** — nothing today, and it is the gap that matters
      most once Phase 60 lands: the entire verification story for a framework upgrade is
      "behaviour did not change," and Sparkle currently has no vocabulary for that claim.
- [ ] **Contract testing** — nothing today. Needed the moment a task crosses a service
      boundary, which `Architecture` work does by definition.
- [ ] **Property-based testing** — nothing today.
- [ ] **Diff coverage rather than global coverage** — nothing today. Global coverage is a
      vanity number; coverage of the lines this phase just wrote is actionable, and it is the
      same scoping doctrine `context/affected-test-selection.md` already applies to test
      selection.
- [ ] **Flake detection** — nothing today.
- [ ] **Say what is deliberately out of scope, and why.** The doc's current value is that it
      stops the test-presence gate being re-proposed; the expanded version should stop each
      of these being re-proposed too, in whichever direction they are settled.

---

## Phase 64 — NFR quality dimensions as checkable rules

**Promoted 2026-09-17 from § Blocked** (Marc) — resolves the prerequisite decision itself:
industry standards already supply a checkable rule per dimension, so nothing new needs
inventing before this can be scheduled. History of the original finding (2026-08-08, Osmani
corroboration 2026-08-17) stays at the § Blocked pointer rather than being duplicated here.

**Depends on nothing new.** Reuses `taxonomy://VERIFICATION_METHOD_FIELDS`/T-005 (already
`NFR Infrastructure`-scoped), the `AC-PERF` prefix (already legal, never emitted),
`build-standards-agent`'s existing conditional context-loading step, the axe-core already
wired into `e2e-walker-agent.md`, and the Trust Package's existing "transcribe and cite,
compute nothing" report shape. Five gaps, four of which extend a mechanism already in the repo
rather than requiring a new one. Design record, with the full standard-by-standard mapping and
file-level edits: `docs/nfr-quality-dimensions-design.md`.

- [ ] **Accessibility — WCAG 2.2 AA.** Not a new scan — `e2e-walker-agent.md` already injects
      axe-core and classifies findings by `impact`. The gap is declaration (no target
      conformance level is named anywhere) and mandate (Phase 101 made `/sparkle:verify` required: ship
      needs its report or a human-written reason, so the mandate half is done). Surface the WCAG success-criterion tag
      axe already attaches to each violation rather than only its `impact` level.
- [ ] **Security (general) — OWASP ASVS.** Pin the existing hand-rolled Code-Level Security
      Checklist (`build-standards-agent.md`) to a named ASVS level (L1 default, L2 for
      auth/payment/PII work) — citation, not a rewrite; the checklist already covers most of
      ASVS L1's injection/validation chapters.
- [ ] **Security (API surface) — OWASP API Security Top 10.** Add its ten items to
      `context/api-rest-requirements.md` / `context/api-graphql-requirements.md`, already loaded
      conditionally by `build-standards-agent`'s API Context Loading step. No new trigger needed.
- [ ] **Security (LLM/agent surface) — OWASP Top 10 for LLM Applications.** Nothing today,
      confirmed by search. New `context/api-llm-requirements.md`, same shape as the two API
      files, triggered the same way Phase 63 § 6 resolves its technique table — a fact about the
      diff (known LLM/agent SDK import, tool-calling loop), not agent judgment.
- [ ] **Performance — Apdex and Core Web Vitals.** Backend/service latency fits the existing
      `### Verification Method` **Success metrics** field as-is (an Apdex target is a specific
      threshold). User-facing UI work should actually emit the already-legal, never-used
      `AC-PERF` acceptance-criteria prefix with a Core Web Vitals budget.
- [ ] **Reliability — SRE SLO/SLI.** Same declaration path as performance — `Success metrics`
      already fits an SLO number; the only missing piece is naming which standard it's drawn
      from (next item).
- [ ] **The one new field.** Add `**Standard**:` to `### Verification Method` and to
      `taxonomy://VERIFICATION_METHOD_FIELDS` — a citation field, not a new kind of information.
      T-005 already validates the field set generically; this needs a data-file change, not new
      script logic. `none — <reason>` is a legal value, satisfying the same "say what's out of
      scope, and why" discipline Phase 63 already requires.
- [ ] **Trust Package + release-facing rollup.** One more bullet in `trust-package.md`'s
      rendered section (`- **NFR** — <dimension>: <standard> — <measured> vs <threshold>`), and
      one markdown table per version boundary once the per-task data exists. **Distinct from
      Phase 29** (structural/architectural health at the same boundary) — same cadence, different
      axis; do not merge into one report.

**Not a dependency of Phase 60** — every dimension routes off the existing two-value
`taxonomy://WORK_ITEM_TYPE` plus a detected surface (API/LLM/UI), never off a `Technology` type,
unlike Phase 63's characterization-testing item. Loosely sequenced alongside Phase 63 (same
files, `build-standards-agent`/`build-verifier-agent`, redesign risk) and Phase 45/56 for the
same reason. See the design record § 9 for open scheduling questions — chiefly whether a
UI-surface task's phase gate should require a completed E2E walk, which is Phase 67's territory
as much as this one's.

**Sequencing with Phase 87 — a quality-dimension registry.** The five dimensions here become
that registry's first entries. If Phase 87 is scheduled, build it first (or alongside PR1) so
these PRs add registry entries and not more hard-wired sections in `build-standards-agent.md`.

---

## Phase 65 — Vocabulary audit, then the dictionary

Added 2026-09-03 from the README review. **Reorders Phase 51 — run this first.** Marc's
framing: *we're really inventing language here that isn't commonly used in industry.*

Phase 51 plans a canonical, cross-linked registry of Sparkle's own leading words, modelled on
mattpocock/skills' dictionary. Right instinct, aimed one step too late: **writing down the
invented vocabulary enshrines it.** The step before it is deciding which invented words should
have been industry words all along.

- [ ] **Audit every Sparkle-coined term against one test: does industry already have this
      word?** If yes, use theirs. Starting set, all in current use: *spike card*, *spike
      artifact*, *creative phase*, *archive*, *walker*, *synthesizer*, *Memory*. `7.0.0`
      already settled the first four — *evidence brief*, *options analysis*, and
      `.sparkle/completed/`; this phase is the general rule that catches the rest and the
      next ones.
- [ ] **Only what survives the filter earns a dictionary entry.** Then Phase 51 documents the
      survivors — which is a much smaller and much more defensible dictionary than the one it
      would have written unfiltered.
- [ ] **Record the rejects too**, with what they became. A term that was retired and then
      reintroduced by someone who did not know is the failure this is preventing.
- [ ] **This is the barrier-to-entry item.** Marc, 2026-09-03: the developer-experience layer
      should mirror the internal technical architecture — less black box, more legible. The
      architecture is designed; the naming layer accreted, out of four different vocabularies
      (leftovers, non-words, misnomers, internal mechanics). Someone arriving currently has
      to learn both, when learning the architecture should have taught them the names.

---

## Phase 66 — SPACE-native measurement: the human is the bottleneck, not the pipeline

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
Prologue, Not Fifteen," synchronous dispatch discipline, interruption recovery — all of it
Efficiency/Flow work, done without ever naming it that or measuring whether it holds. This
phase gives the existing bet an instrument.

- [ ] **A human-load ledger, sibling to `scripts/futures-ledger.sh`.** Count mandatory human
      touchpoints per task — clean-tree gate halts, the `gh`-missing/unauthenticated halt
      (`context/branch-routing.md`), `AskUserQuestion`-style confirmations, guard FAILs that
      require manual resolution. Roughly ten context files already name these halt points
      individually; none of them counts them. Append one reading per archived task, read
      straight from data the ledger's sibling already reads — the task's `## Workflow
      Provenance` entries and `## Guard & Recovery Log` (`agents/reflection-agent.md`) — no new
      instrumentation, same append-only / threshold-not-severity shape as Phase 5. This is the
      direct Efficiency/Flow instrument: it catches a task that is technically fast but keeps
      pulling the human back in at bad moments, which no DORA-shaped metric can see.
- [ ] **A satisfaction pulse in `/sparkle:reflect`.** `agents/reflection-agent.md` Dimension 2
      ("Claude Code Ecosystem Effectiveness") is entirely third-person — an agent grading its
      own tool-call logs — and never asks the human who ran the task whether it felt like flow
      or overhead. SPACE's own point is that this can't be inferred from the logs Dimension 2
      already reads. Add one optional, cheap capture — a 1-5 rating plus free text, "did this
      feel like flow or overhead, and where" — stored alongside Dimension 2 in the reflection
      doc. **This is the one SPACE dimension nothing in Sparkle touches today.**
- [ ] **Wire the pulse into Phase 55's existing promotion gap; don't duplicate it.** Phase 55
      already flags that Dimension 2 "flows nowhere" and plans to aggregate it across tasks so
      a recurring complaint becomes a roadmap item — but Dimension 2 today is agent-graded log
      analysis, not human self-report. The satisfaction pulse above is the missing subjective
      input that aggregation assumes exists; land this item before or alongside Phase 55's
      aggregation, or Phase 55 promotes a proxy instead of the real signal.
- [ ] **Don't let Activity stand in for Performance on the agent side either.** Standards Agent
      and Adversarial Verifier findings are Activity (agent output) Sparkle currently treats as
      self-evidently good. Track the ratio of findings that resolve automatically against
      findings that require human triage, per task — a high triage ratio means the agents are
      generating review burden, not removing it, a distinction DORA has no vocabulary for.

No dependency on Phase 14's harness or the workflow graph — the ledger item reads git/task-file
history the same way Phase 5 and Phase 22's "git archaeology" already do, and the reflection
pulse is one added field. Independent of Phase 22 and Phase 55's own items, though it feeds
Phase 55 per the third bullet above.

Product framing: Sparkle's own stated bet is that the human, not the pipeline, is the scarce
resource. DORA measures the pipeline. This phase measures the thing Sparkle actually claims to
be optimizing.

---

## Phase 67 — "UAT" is a misnomer: rename the lane to `e2e`, unify finding severity

**Shipped 2026-09-12 (8.0.0)** — see `CHANGELOG.md`.

Added 2026-09-08 (Marc). "UAT" names none of what the check does: no user drives the browser
(an agent does), it is more than acceptance (a build-failing gate that also emits regression
tests), and it bundles accessibility, UX-consistency and responsive checks under a label that
names none of them. A Phase 65 finding — a misnomer, one of that phase's four accreted
vocabularies — carried as its own phase because the blast radius is structural, not prose:
three graph nodes, a taxonomy token, a config section, a runtime directory, four agents. Same
class of work as Phase 52, and the same sequencing lesson applies (§ Sequencing below).

**The name is `e2e`, chosen against the alternatives.** It is the dominant web term for
driving the running app through a user flow, it aligns with the Playwright/Cypress frameworks
the generated spec already targets, and it is **already half the vocabulary here** —
`.sparkle/e2e-journeys/`, `templates/e2e-spec-template.md`, and `uat-e2e-spec-writer-agent`
all predate this phase. Renaming `uat` → `e2e` collapses two coined terms into one. Weighed
and rejected, recorded so they are not re-argued: **`acceptance`** (runner-up — it is what the
gate *means*, but carries the same "a stakeholder signs off" baggage as UAT and is a poor
umbrella for the a11y/responsive checks); **`ui`** (imprecise — often means component/visual
tests); **`ux`** (misleading — "UX testing" means humans observed using a product, the exact
thing being fixed); **`frontend`** (too broad — includes unit tests); **`browser`** (names the
mechanism, not the intent; only Chrome runs, so "cross-browser" would mislead too);
**`functional`** (excludes accessibility by definition); **`journey` / `walkthrough`**
(self-coined as a test category — the thing this phase is trying to stop doing).

Depth: **Option B** — rename the umbrella *and* give the bundled checks their real names.

### The rename

| Surface | From | To |
|---|---|---|
| Command | `/sparkle:verify uat` · `/sparkle:ignite uat` | `/sparkle:verify e2e` · `/sparkle:ignite e2e` |
| Graph nodes | `verify.uat-fork` · `verify.uat-gate` · `ops.uat-init` | `verify.e2e-fork` · `verify.e2e-gate` · `ops.e2e-init` |
| `entry.dispatch-fork` branch keys | `verify_uat` · `init_uat` · `uat_configured` · `uat_not_configured` | `verify_e2e` · `init_e2e` · `e2e_configured` · `e2e_not_configured` |
| Agents | `uat-walker-agent` · `uat-synthesizer-agent` · `uat-e2e-spec-writer-agent` | `e2e-walker-agent` · `e2e-synthesizer-agent` · `e2e-spec-writer-agent` (drops the doubled `e2e`) |
| UX walker | `uat-ux-walker-agent` | `ux-walker-agent` — drops the testing prefix entirely; it serves `ops.ux-ingest`, not the verify lane. Its command `/sparkle:ignite ux` is left to Phase 65. |
| Context files | `context/verify/uat.md` · `context/phase-gates/uat-gate.md` · `context/ignite/uat-init.md` | the same paths with `e2e` for `uat` |
| Templates | `templates/uat-config-template.md` · `templates/uat-report-template.md` | `e2e-config-template.md` · `e2e-report-template.md` |
| Config | `## UAT` section · `.sparkle/uat-config.md` · `uat_required_for_archive` | `## E2E` · `.sparkle/e2e-config.md` · `e2e_required_for_archive` |
| Runtime dir | `.sparkle/uat/` (reports, specs, `artifacts/`) | `.sparkle/e2e/` |
| Finding id prefix | `UAT-R-01` / `UAT-REC-…` / `UAT-OPT-…` | `E2E-BLK-…` / `E2E-MAJ-…` / `E2E-MIN-…` (per the severity merge below) |
| Commit prefix | `uat: <slug> …` | `e2e: <slug> …` |

### Finding classes (Option B)

The walker already tags findings by `source:` (`walker` / `axe-core` / `ux-pattern`). Promote
that to an explicit, industry-named `class`:

- [x] `functional` — journey step or Verify-checklist failure (was `source: walker`)
- [x] `accessibility` — axe-core violation (was `source: axe-core`)
- [x] `ux-consistency` — deviation from `ux-patterns.md` (was `source: ux-pattern`)
- [x] `responsive` — viewport-specific breakage (today folded into walker findings from the `mobile` section — give it its own class)

### Severity unification

Sparkle carries two 3-tier finding-severity vocabularies for one concept: `taxonomy://UAT_SEVERITY`
(Required / Recommended / Optional) and `build-standards-agent.md` Step 3 (BLOCKING / RECOMMENDED /
OPTIONAL). Merge them, industry-aligned.

- [x] New `taxonomy://FINDING_SEVERITY` = **Blocker / Major / Minor**. "Blocker" keeps the one
      semantic that matters — it fails the gate. Retire `taxonomy://UAT_SEVERITY`.
- [x] `e2e-synthesizer-agent` adopts it — the decision gate becomes "Blocker count > 0 → FAIL".
- [x] `build-standards-agent.md` adopts it — BLOCKING → Blocker, RECOMMENDED → Major, OPTIONAL → Minor.
- [x] `build-adversarial-verifier-agent.md` — its "exactly like a standards BLOCKING finding"
      language follows.
- [x] Leave `taxonomy://AC_PRIORITY` (MUST / SHOULD / COULD) alone — that is MoSCoW, an
      industry-standard *requirement-priority* scale, a different axis. `reflection-agent.md`'s
      High / Medium / Low follow-up priority can fold in later; not this phase.

### Tier 0 gate + test impact

- [x] `graph/workflow-graph.yaml` node ids; the `sparkle:verify uat` example in
      `scripts/lib/graph-validate.awk`'s comment and `tests/scripts/graph-validator.test.sh`.
- [x] Fixture node lists in `tests/scripts/{workflow-position,provenance-validator}.test.sh` and
      `tests/hooks/workflow-transition-guard.test.sh` (`verify.uat-fork` → `verify.e2e-fork`).
- [x] `scripts/reference-guard.sh` fails on every renamed `context/` path until the prose that
      points at it is updated in the same PR — the rename and its prose sweep are one PR.
- [x] `scripts/agent-registry-guard.sh`, `context/capability-shapes.md`, and
      `context/model-selection-strategy.md` agent rows.
- [x] **Not affected:** `scripts/taxonomy-lint.sh` does not read `UAT_SEVERITY` (agents apply it,
      the linter does not), so — unlike the parked `creative → design` schema rename (Phase 52) —
      this does **not** invalidate every task file ever written. Cheaper migration.

### Migration

- [x] `/sparkle:doctor` gains a check: `.sparkle/uat-config.md` present → rename to
      `e2e-config.md`, rewrite the `## UAT` config-section header, move `.sparkle/uat/` →
      `.sparkle/e2e/`. In-flight ledgers recorded against `verify.uat-*` / `ops.uat-init` fail
      provenance check P2 until rewritten — the same one-line node-id migration Phase 52 PR3
      shipped.
- [x] `CHANGELOG.md` gets the rename table. **Major** version bump — breaking on old command
      invocations, old node ids, and old config paths.

### Sequencing

- Same lesson as Phase 52: this changes a surface later phases edit. **Phase 55** and **Phase
  22's pulled-ahead item** both edit `context/verify/uat.md` (deleting the learning exclusion) —
  do this rename first, or that edit lands in `uat.md` and is moved anyway. **Phases 23, 45, 56,
  63** touch `build-standards-agent.md` — land the severity-vocab change with whichever of them
  goes first.
- Runs independently of **Phase 65** — the misnomer is already identified and the name agreed —
  but if 65 runs first it should treat this as its worked example rather than re-deriving it
  (the Phase 65 → Phase 51 relationship).
- **Separate finding, recorded so it is not lost:** `.claude-logs/` (observability logs, written
  by the walker / synthesizer / c4 / verifier) vs `.agent-logs/` (where the session-end hook
  installs) — two log directories, two names. Not a lane mismatch and not folded in here.

---

## Phase 68 — Golden-output regression evals for the Haiku roster

Added 2026-09-09 (Marc), from a Haiku-sufficiency analysis: `context/model-selection-strategy.md`
assigns Haiku to ~12 agents on one structural argument ("judgment upstream → transcription
downstream runs at Haiku") but nothing in the repo checks that any given agent's job actually
stays inside that contract. The one place this was ever tested against reality — a Haiku
`commit-guard` self-verification agent logging `prod=6 test=0 → C2=pass`, rubber-stamping its own
boolean rule (`docs/orchestrator-cost-findings.md`) — was found by a human noticing, not by a
test, and was fixed by removing the model from the decision entirely
(`scripts/commit-guard.sh`, now `model-selection-strategy.md` Rule 0). The eval-gate the docs
already promise (`model-selection-strategy.md`'s "eval-gate before lowering any agent") is
unmet infrastructure — Phase 14's harness has "produced no trustworthy number" — and even once
trustworthy, its Hello World fixture never reaches most of the Haiku roster (c4-code,
c4-annotator, c4-backlink, c4-verifier, the two aggregators, build-documentation-agent,
uat-e2e-spec-writer aren't on the `/sparkle:task → /sparkle:reflect → /sparkle:ship` path it
drives).

**What actually needs proving is narrower than "is Haiku smart enough."** Every one of those
agents' own methodology file states a "no synthesis" contract — pure lookup, merge, or template
substitution. That is a claim a deterministic script can check directly (Rule 0's own logic,
applied one level up: don't ask a model to judge whether Haiku's output was correct when the
correct output is fully computable in advance), without needing Phase 14's comparative
lifecycle harness or Phase 13's `claude plugin eval` wiring suite — both checked and confirmed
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
      `benchmark/agent-evals/README.md` lays out: `c4-annotator` next (same block-substitution
      shape as `c4-backlink`), then `c4-verifier` (a drift-detection check rather than a block
      diff), then the two aggregators and `build-documentation-agent`. Deliberately one fixture
      + `EXPECTED_*` dict + `grade()` per agent, not a shared abstraction yet — generalize once
      there are enough of them that the duplication actually hurts.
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
      gates anything. Sparkle has a ready source of true positives: each fixed defect in
      `tests/bug-hunt/` is a real bug with a known pre-fix commit. Start with five cases.
      Findings that match nothing are listed for a human to label, and left out of precision.

---

## Phase 69 — `/sparkle:ignite` produces disposable documentation: the root memory is a project profile, not a doc set

Added 2026-09-09 — from Marc's review of a `/sparkle:ignite` run against Sparkle itself
(`chore/sparkle-init`, generated to be read once and thrown away). The run was disposable; the
finding is not.

**Shipped with this entry — see `CHANGELOG.md`:** the `agent-rules/base-standards.md` scaffold
removal and the `entry.rules-check` recursive-glob fix — independent quick wins, one exposed
the other. The rest below is queued.

**`/sparkle:ignite` against a codebase that already has documentation re-writes that
documentation into `.sparkle/`.** In the Sparkle run: `architecture.md` is a re-synthesis of
`docs/technical-guide.md` (same content list — workflow graph, subagent tiering, memory/branch
routing); the 85-line block appended to `CLAUDE.md` restates `context/memory-manifest.md`,
`context/branch-routing.md`, and `context/complexity-evaluation.md`, then tells the reader
which of the now-duplicated headings is the operational one; `standards.md`'s Guiding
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

- [ ] Before any memory file is written, scan for existing docs: `README*`, `docs/`,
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
      (subagents get memory as one block and cannot read five scattered docs mid-task) —
      marked derived, sources listed.
- [ ] Retire `product.md` / `standards.md` / `architecture.md` / `technology.md` as authored
      prose. What survives: the profile, plus content that lives nowhere else and the user has
      confirmed (personas; the stage / "adoption is the blocker" framing) as clearly-marked
      non-derived sections.
- [ ] `context/memory-manifest.md` — rewrite the canonical structure around the profile;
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
      in `/sparkle:reflect`** (`/sparkle:ship` Step 4C.6). Closed by filling it or by an
      explicit dismissal recorded on the item. Init never finalizes a profile with a silent
      hole.
- [ ] No `[To be determined]` / `**Assessed**: no` written anywhere — omit the section.

### The `CLAUDE.md` merge

- [ ] Fresh-install (copy `templates/CLAUDE-template.md` whole) and brownfield-merge should
      differ. Merging into an existing rich `CLAUDE.md`, append only: the one-paragraph "this
      project uses Sparkle — run `/sparkle:go`" and the "where everything else lives" pointer
      table. Drop the Memory Files list, the Git Rules, and the Complexity Levels blocks — all
      `${CLAUDE_PLUGIN_ROOT}` pointers away.
- [ ] Never create duplicate headings in one file and then tell the reader which copy is
      operational (the current append does — a Lens 1 + Lens 5 violation in the plugin's own
      governing document).

### Proof

- [ ] Re-run against 3 differently-shaped real brownfield repos — e.g. a TS web app, an
      IaC/Terraform repo, a data/ML pipeline — not just Sparkle. Per run, measure: lines of
      generated prose, share of output derivable from an existing project doc, count of silent
      fabrications. Target: near-zero prose, zero fabrication.
- [ ] Extend `scripts/placeholder-scan.sh` into a **provenance scan** — for each memory file,
      the fraction that is (a) still template, (b) derivable from a discovered project doc with
      no pointer, (c) net-new fact with a named reader. (b)-heavy with no pointer is a finding.

### Sequencing

- Same lesson as **Phase 52** and **Phase 67**: this rewrites `context/memory-manifest.md`
  — read by `commands/doctor.md` and `context/ignite/ignite-flow.md` — and retires four templates
  other phases edit. Land it before any phase that adds a memory-file section.
- **Phase 34 (vendor neutrality)** is unaffected — the profile is more config-shaped, not less
  portable.
- Best run after **Phase 15 — prove it works**: a real end-to-end run shows which profile
  fields the readers actually consume.

---

## Phase 70 — The Iron Law on `/sparkle:task`'s bug-fix path, loaded only when it is a bug

Added 2026-09-10, found while shipping Phase 47 (7.5.0). `/sparkle:task`'s own description
leads with *"Fix a bug"*, but its fast path runs `build-tdd-agent` in its normal RED→GREEN
mode. That mode never reads `context/iron-law.md`, because the agent loads it only on fix-loop
re-entry (`agents/build-tdd-agent.md` § Handling Test Failures). So a Level 1 bug fix gets a
test and a patch, with no root cause required, no iteration record, and no
`scripts/investigation-guard.sh`. This is the one path where building a reproduction from
nothing (Phase 47's catalog) matters most, and it is the one path that never reaches it.

**Load it as needed, not always.** Typos and config changes are most of Level 1 and have no
defect to diagnose, so they keep today's path and pay nothing. This is the same
pay-only-when-fixing rule `build-tdd-agent` already follows on re-entry.

- [ ] **Route on the classification the command already makes.** `context/complexity-evaluation.md`
      Q1 already asks *"Is this a bug fix, typo, or simple config change?"* When the answer is
      *bug fix*, `/sparkle:task` tells the fast-path TDD dispatch that this is a defect. Typo and
      config answers dispatch exactly as today. This adds no new judgment to the command.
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
- [ ] **Decide what an escalation does on the fast path.** Today there is no fix loop to
      escalate out of. When the investigation escalates (the bug will not reproduce, or its
      cause lies outside the task's files), the fast path should stop before committing and
      say why, then offer `--full` (the complete `/sparkle:build` pipeline) or re-scoping as
      Level 2. It should not commit an unexplained patch.
- [ ] **Prove it on a real Level 1 bug-fix run**: confirm the defect-mode dispatch fires,
      the guard runs, and a typo task still takes the untouched path. `scripts/hello-world-check.sh`
      or a bug-fix variant of its fixture.

---

## Phase 71 — The Learner Loop: a second learning track, for the human

Added 2026-09-11, design promoted from `chronium/.untracked/plans/learning/sparkle-learner-loop.md`
(gitignored, local-only, written against Chronium as the validating target project) into
`docs/learner-loop-design.md`. Sparkle's agent-rules loop already learns from every task and
writes it back for the *next agent* (`_learned/` rules at `/sparkle:ship`); nobody gets that
feedback loop for the human running Sparkle. The design generalizes a bill-of-materials-backed
skill map — SBOM → skill area → scored arm — so a target project's own dependency graph, not a
hand-written list, defines what there is to learn, and threads a *watched / paired / drove* mode
through the existing plan → build → reflect → ship pipeline with no new stage the human waits on.
**Amended same day**: SBOM setup and refresh are decided to live in `/sparkle:ignite` rather than as
a manual pre-step, closing the "who regenerates it" gap the first draft left open (§ 4.0). Full
reasoning, the file layout, and the remaining open decisions are in `docs/learner-loop-design.md`.
**Step 0 shipped 2026-09-11** — see `CHANGELOG.md` [7.5.2]. Steps 1-4 below read the
`skill-map.yaml` Step 0 produces but are not started; each is gated on resolving § 8's open
decisions first, per the note below.

- [ ] **Step 1 — ship-time log entry.** `/sparkle:ship` writes one learner-log entry from the
      reflection's new Learner section and redraws the skill-map chart (§ 4, § 7 step 1).
- [ ] **Step 2 — plan-time preview + paired mode.** `/sparkle:plan` adds a learning preview from
      the SBOM mapping; `build-tdd-agent` can pause after RED in *paired* mode for a human-written
      GREEN (§ 4.1, § 7 step 2).
- [ ] **Step 3 — `/sparkle:learn` (new command).** On-request briefings, quizzes, and a periodic
      bundle for an external study tool, stealth/IP-checked the same way any other external upload
      is (§ 6, § 7 step 3).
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

## Phase 72 — The Dreaming Pass: consolidation beyond `_learned/`

Added 2026-09-11, sketch only — design in `docs/learner-loop-design.md` § 9. Surfaced while
reviewing Phase 71: asked whether Sparkle has any existing mechanism to refresh Memory or search
it for redundant, incomplete, or misleading content, the answer turned out to be narrow and
scattered — `/sparkle:ignite`'s Memory Refresh catches the four canonical files drifting from the
**codebase**, but nothing catches them drifting from **each other**. The one place this pattern
already works well is `commands/ship.md`'s `learn.rules-extract` (merge/expire/prune/promote for
`agent-rules/_learned/`, just hardened against treating low recurrence as low importance) — and it
works there for structural reasons (one writer, a bounded corpus with computable overlap,
retirement-not-deletion by default) that don't hold for free-prose Memory written by half a dozen
different commands.

**Needs a spike before it's more than a sketch** — unlike Phase 71's SBOM piece, "does two files'
prose actually agree" isn't mechanically checkable the way a package manifest diff is, and an
over-firing detector is worse than none (trains the human to ignore the report).

- [ ] **Spike first.** Run one read-across pass, by hand, on a real, mature project, and check
      whether it surfaces anything genuinely true and non-obvious before committing to a mechanism
      (`docs/learner-loop-design.md` § 9.5 — same posture `docs/level4-fog-of-war-design.md` takes
      on its own open question).
      **Attempted 2026-09-11, blocked — no target exists yet.** Checked every sibling project
      under `~/projects` (Chronium named in the design as the likely candidate, plus every other
      local project) for a `.sparkle/` directory — on any branch or worktree, and on Chronium's
      remote where fetchable — that would hold a real, mature project to read across. None
      exists: this repo isn't dogfooded on itself (`CLAUDE.md` says so), and no other local
      project has run `/sparkle:ignite` and accumulated real Memory content yet. Sparkle itself has
      no `.sparkle/` for the same reason. The spike stays blocked, not designed around — per the
      instruction that prompted this check, a blocked spike is reported as such rather than
      simulated. Re-attempt once a project has genuinely run Sparkle for a while.
- [ ] **If the spike holds up, fold detection into `/sparkle:ignite`'s Memory Refresh** as a new R4
      agent reading the four canonical files together rather than one at a time, on the same
      re-run cadence as Phase 71's SBOM diff — one clock for Memory freshness, not two (§ 9.4).
- [ ] **Report-only, human confirms, `high-stakes` exemption carries over** from the just-hardened
      `commands/ship.md` § Expire Stale Bullets — nothing here auto-edits, and nothing security-
      or data-integrity-relevant gets silently proposed for removal (§ 9.4).
- [ ] **Resolve before building**: reliability of a semantic prose read, refresh-cadence cost,
      whether scope extends past the four canonical files to `tasks/`/`creative/`/`research/`, and
      where a declined-or-pending proposal lives between runs (§ 9.5).

---

## Phase 73 — A dead-zone detector: the plugin's own reference graph

Added 2026-09-11, surfaced right after `reference-guard.sh` gained its R3 check (Phase 28's
numbered-step cleanup, `CHANGELOG.md` [7.5.3]): R1/R2/R3 already extract every "file A points at
file B" reference in the plugin as a by-product of validating that each one resolves — the same
extraction is an edge list, one inversion away from answering a different question nothing
currently asks: does every file have a referrer, or is something sitting in the repo that nothing
ever loads?

**A cheap spike already validated the idea, and surfaced the one real design hazard.** A throwaway
scan reusing R1/R2's own regexes over `commands/`, `agents/`, `context/`, `templates/`, `scripts/`,
`hooks/`, `skills/` found 14 files with zero incoming references — all 14 were `agents/*.md`, and
all 14 were false positives: `agent-registry-guard.sh` confirmed every one is genuinely dispatched,
just via a `subagent_type: "sparkle:<name>"` string in a Task-tool prompt, a **third edge kind**
neither R1/R2 nor a naive graph models. Restricted to the path-referenced-only surface
(`context/`, `templates/`, `scripts/`, `hooks/`, `skills/` — nothing there is ever name-dispatched)
the same scan found **zero** orphans, a real and checkable clean result, not a null one.

- [ ] **Merge three edge kinds, not two.** R1 (`${CLAUDE_PLUGIN_ROOT}/path`), R2 (backticked
      repo-relative path), and dispatch-by-name (`subagent_type: "sparkle:<name>"`, the edge kind
      `agent-registry-guard.sh` A2 already parses for `agents/`). Skipping the third produces
      confident, wrong output — proven live against this exact repo above.
- [ ] **A new script, not a mode on `reference-guard.sh`.** "Does this reference resolve" and
      "does this file have a referrer" are the inverse question, the same split that already
      exists between `reference-guard.sh` and `agent-registry-guard.sh` rather than one script
      doing both.
- [ ] **Report-only / advisory, never a hard Tier 0 gate.** An orphan detector's false-positive
      ceiling is structurally higher than a path check's (dynamic dispatch, a file intentionally
      kept ahead of its first reference) — the same "an over-firing detector is worse than none"
      principle Phase 72 above already names for the Dreaming Pass applies here without a spike
      needed to establish it; this one's spike already ran.
- [ ] **Share the extraction regexes rather than fork a third copy.** `reference-guard.sh`,
      `agent-registry-guard.sh`, and this script would all parse the same backtick/path/dispatch
      patterns independently otherwise; factor the shared patterns into `scripts/lib/` once this
      is a third consumer, the same threshold that already governs what lives there.
- [ ] **Optional graph output, not just an orphan list** — Mermaid or DOT, since Artifacts render
      Mermaid natively and a picture of the dependency shape (which files are hubs, which commands
      load the most context) is worth more than a flat list for spotting context-bloat risk, not
      just dead code.
- [ ] **Resolve before building**: what counts as a legitimate root beyond `commands/*.md` (is a
      `skills/*.md` file a root, since it's invoked by name via the Skill tool rather than
      path-referenced? does `hooks/hooks.json` need parsing as a fourth edge source, since it
      names `hooks/*.sh` scripts by config key rather than by prose reference?); whether `tests/`
      counts toward "referenced" (a script only ever cited from its own test would read as
      in-use and mask a real dead zone) or is excluded from the graph entirely; and on-demand only
      (mirrors `/sparkle:doctor`'s posture) versus wired into an existing command.

---

## Phase 74 — Close the orchestrator's access gap Phase 3 left open

Added 2026-09-17 from a harness-pipeline lesson
([agentic-academy.silverark.com/learn/harness/pipeline](https://agentic-academy.silverark.com/learn/harness/pipeline))
checked against the roadmap: its Orchestrator can't write code because its tool grant is
delegation-only — "the rule is held by access, the strongest guarantee on the ladder; the
wording only sets expectations." Phase 3's 2026-08-24 pass applied exactly this move to
`c4-verifier-agent` and `build-verifier-agent` (dropped `Write`/`Edit`/`Task`, accepted the
residual `Bash` risk) but never examined `build-orchestrator-agent`, which is `orchestrate`-shaped
per `context/capability-shapes.md:36` ("Holds no work of its own; the only shape granted `Task`")
yet carries `tools: Read, Write, Edit, Glob, Grep, Bash, Task, TodoWrite`
(`agents/build-orchestrator-agent.md:6`) — a broader grant than either agent Phase 3 tightened.
Its Rule 14 ("mechanical glue... do NOT narrate") and its ledger-write responsibilities
(`## Trust Ledger`, `## Guard & Recovery Log`) are real and need
`Write`/`Edit` — the gap isn't that it holds those tools, it's that nothing scopes them the way
Phase 3 scoped `c4-verifier-agent`'s `Write` grant to its own report path.

- [ ] Scope `build-orchestrator-agent`'s `Write`/`Edit` in prose (mirroring the Phase 3
      `c4-verifier-agent` precedent) to `.sparkle/tasks/<slug>.md` and its own ledger sections —
      never source, test, or config files, which route through the TDD Agent under Iron Law
      discipline.
- [ ] `Bash` carries the same residual risk Phase 3 accepted for the verify-shaped agents (a
      permitted command can still mutate the tree) — extend that same acceptance here rather than
      re-deriving a new position, unless the broader `Write`/`Edit` grant changes the risk
      calculus enough to revisit it.
- [ ] Update `scripts/agent-registry-guard.sh` / `context/capability-shapes.md` if the tightened
      grant changes what `--map` reports for the `orchestrate` shape.

---

## Phase 75 — Bounded fix-authority for read-only gate agents

Added 2026-09-17, same source lesson. Its QA agent fixes trivial mechanical findings itself
(formatting, a missed lint rule) and only routes behavioral defects upstream, "which keeps the
loop short." `build-standards-agent.md:6` is `verify`-shaped (`Read, Glob, Grep, Bash`, no
`Write`) by the same Phase 3/61 discipline that keeps conformance-checking separate from
mutation — correctly, for anything requiring judgment. But it means a purely mechanical Blocker
(a `naming`/RENAME finding under `glossary_enforcement: block`, §15, or a magic-number
extraction) pays for a full Step 8a → TDD Agent redispatch identically to a real defect, even
though `scripts/glossary-lint.sh` already computed the exact fix deterministically.

- [ ] For the closed set of findings the Standards Agent already derives mechanically from a
      script (glossary-lint's `RENAME` class is the clean case — the script names the exact
      `file:line` and the fix verbatim), let the orchestrator apply that specific, deterministic
      edit itself rather than re-dispatching the TDD Agent — the same Tier 2 pattern
      (`context/model-selection-strategy.md` Rule 0: "model proposes, script verifies") applied to
      the fix side instead of the check side.
- [ ] Do **not** grant `build-standards-agent` a general `Write`/`Edit` — that would blur the
      `verify`/`mutate` shape boundary Phase 3/61 deliberately drew. The fix stays
      orchestrator-applied and mechanical-only; anything requiring the agent's own judgment still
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
CONVENTIONS` into the cacheable prefix (Phase 56's exact mechanism — the orchestrator resolves
shared context once and injects it, rather than leaving discovery to the agent), but nothing
carries the *previous phase's actual interface* forward: a phase N+1 TDD Agent building a UI
against phase N's API gets "Phase description and requirements" from the task file, not phase
N's concrete endpoint shapes — it re-derives them by reading code, which is exactly the search
Brolly's pattern exists to avoid.

- [ ] Extend the orchestrator's existing prefix-injection machinery (Phase 56's mechanism,
      already used for `SYSTEM PATTERNS`/`NAMING CONVENTIONS`) with a **prior-phase interface
      block**: when phase N+1's task description references phase N's output, pull phase N's TDD
      Agent completion report (`Source Files Created/Modified`, any documented API/interface
      shape) forward into phase N+1's dispatch prompt. No new mechanism — this is the same
      injection pattern applied to a fourth block.
- [ ] Name the underlying planning heuristic explicitly in `context/levels/level2-implementation.md`
      (and 3/4): when a plan splits a feature across a service boundary (an API a later phase's UI
      or a different service consumes), sequence those as separate phases specifically so the
      interface gets written down and threaded forward, rather than splitting only by
      file/component convenience. This is Brolly's stated reason for running backend-then-frontend
      sequentially rather than in parallel — the contract discipline is the point, not the
      ordering.

---

## Phase 77 — Evidence and attention at the human gate

Added 2026-09-17, same source lesson. Three of its disciplines target the same problem from
different angles: don't let a verdict be a self-report, don't let a clean-looking gate hide what
it didn't check, and tell the human what's actually left for their judgment once the mechanical
checks are done. Phase 62's Trust Package already tackles the third of these structurally; the
other two are gaps this pass found underneath it.

- [ ] **Raw evidence, not a paraphrase, in the verifier's return.** `build-verifier-agent.md:26`
      explicitly says "Never paste full logs into your return" and returns a compact structured
      verdict the orchestrator trusts without re-running anything (`build-orchestrator-agent.md`
      Rule 13). That's the right token trade, but it makes the verdict itself an unverified
      self-report — exactly what the standing "grounded evidence, not a self-report" rule
      (`build-orchestrator-agent.md:311-313`) argues against elsewhere. Cheap fix: require the
      verifier to quote the test runner's own final summary line verbatim (e.g. `"142 passed, 0
      failed"`) alongside its structured counts, so a fabricated or arithmetic-wrong claim has one
      line of raw ground truth sitting next to it.
- [ ] **A third verdict state for what's currently folded silently into a PASS.**
      `build-verifier-agent`'s `preexisting_failures`, `build-standards-agent`'s Major findings and
      "PASS WITH DEFERRED UPGRADES," and `build-adversarial-verifier-agent`'s mutation survivors
      are all "not blocking, but worth surfacing" — as is Phase 18a's `spec: pass-with-warnings`
      (`nsm-validate`'s own `Overall: WARN`, which it exits 0 on) — today each is a different ad-hoc field inside
      an otherwise-binary PASS/FAIL or CLEAN/DEFECT_FOUND verdict. Add one shared `WARN` value
      (amber) alongside the existing `PASS`/`FAIL` (green/red) so these categories render as a
      real third state in the Trust Ledger instead of being reconstructed by a reader scanning
      sub-fields — extends Phase 61/62's shipped verdict shapes rather than replacing them; the
      deterministic Tier-0 gate scripts (`commit-guard.sh` et al.) keep their 0/1/2 exit-code
      semantics untouched, since those are code contracts, not the human-facing vocabulary this
      targets. **Considered and rejected:** renaming the shipped `PASS`/`FAIL` vocabulary itself to
      `GREEN`/`RED` — that would create a second parallel vocabulary alongside the ~46 files that
      use `PASS`/`FAIL` as literal, test-asserted exit-code strings (including a vendored
      third-party file, `vendor/axe.min.js`, that a naive sweep would have touched), for no
      functional gain. `WARN` as an addition, not a rename, gets the actual value — a real third
      state — without the churn.
- [ ] **Tell the human what's left, not just that everything is green.**
      `context/build-steps/completion-checklists.md:38-46`'s Phase Completion Checklist is a wall
      of `[x]` mechanical checks plus a `Next likely:` breadcrumb — nothing reframes what the
      checklist being green actually means for the reviewer. Add one line: mechanical checks
      (tests/build/lint/standards/adversarial) already passed; what's left is whether the
      decisions match intent. Directly serves Sparkle's own adoption problem (§ intro) — a wall of
      green checkmarks invites rubber-stamping, which defeats the human gate's purpose.
- [ ] **Name the adversarial verifier's own blind spot.** `build-adversarial-verifier-agent.md`
      logs mutation survivors honestly but never states the complementary limit: a clean
      mutation-kill score proves the tests catch a *broken* implementation, not that nothing was
      *missing* — a mutant can only be planted where code already exists. Add one sentence to its
      Hard Rules so a `CLEAN` verdict in the Trust Ledger isn't over-read as "nothing was missed."
- [ ] **One line per acceptance criterion in the Trust Package.** Added 2026-10-22 from Skill Bill's
      audit stage, which checks each criterion against the code and tests and repairs gaps. Checked
      on disk: `context/acceptance-criteria-requirements.md:167` tells the TDD agent to write a
      test for every criterion, but `context/ship/trust-package.md` never mentions acceptance
      criteria, so nothing reports afterwards which criterion has which passing test. Render
      `AC-id → test → result` from the task file and the test run, transcribed, nothing computed by
      a model. A criterion with no test is listed as such. This is the plain per-task version;
      Phase 18b's universe-side continuity stays blocked as before.
- [ ] **Capture the human's verdict on each finding, not only on the phase.** Added 2026-10-22 from
      Skill Bill's review telemetry. A reviewer answers per finding: fixed, accepted, rejected with
      a reason, or false positive. Record each in the Trust Ledger. That gives Phase 22 the
      per-finding outcome labels it lacks, gives Phase 88 a rejected-with-reason finding as a
      traceable source for a candidate rule, and makes per-agent precision a count you can read
      off the files (feeds Phase 68's labelled-findings eval). Report only; never a gate.

---

## Phase 78 — Whole-repo sweeps inside Sparkle: `/sparkle:futures`, `/sparkle:bug-hunt`, `/sparkle:docs-review`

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
| Each build phase, after the adversarial gate | The phase's diff (`structure-scan.sh --touched`) | No — recorded to the task's Trust Ledger and shown at the human gate | New (`build.futures-run`) |
| Ship | Repo-wide snapshot appended to `futures-ledger.md`, trend thresholds | No | Yes (Phase 5, `land.archive`) |
| Any time, `/sparkle:futures` | Whole repo | No | New |

None of the three blocks. That is the same rule `build.adversarial-gate` and the futures
ledger already follow: the first false positive that stops a ship is the day the mechanism
gets switched off. The scan is Tier 0 and cheap; the model only runs when the scan flags
something, as the original `/futures` did for small scopes.

**Shape, decided.** Each lens splits at the same seam. *Finding* is agent work: read-only,
whole-repo, context-heavy. *Deciding and fixing* is main-loop work: `docs-review` asks one
question per turn, which a subagent cannot hold. Nodes are `ops.futures`,
`ops.bug-hunt`, `ops.docs-review` (`graph/workflow-graph.yaml`, ops lane — no slug, no
ledger, like `ops.c4`), each with an `entry.*` branch key. The in-SDLC futures reading is a
lifecycle node, `build.futures-run`, between `build.adversarial-gate` and `build.phase-gate`.
Agents file under `context/capability-shapes.md`: futures and docs `verify`; bug-hunt
`mutate`, a half-fit like
`build-adversarial-verifier-agent` because it writes gated repro tests. The bug agent stays
separate from the adversarial verifier: whole-repo by blast radius versus one phase's diff.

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
- [ ] `build.futures-run` step: run the scan on the phase diff after
      `build.adversarial-gate`, record the reading and any detector hits to the Trust Ledger,
      surface them in the Trust Package at the human gate. Per-phase detectors run only on files
      the phase touched. Update `build-orchestrator-agent.md` and its gate list.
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
      originals do. Read `context/entry-lane.md` and `commands/doctor.md` to see what an
      ops command does without Sparkle memory. If it halts, decide whether these commands
      skip the memory-dependent steps. Blocks retiring the originals, and shapes 78a's entry
      lane.
- [ ] **Retire the personal originals after 78 ships.** Once the Sparkle version exists, the
      same tool lives in two places, and improving one leaves the other stale. Delete the
      originals, or replace each with a one-line stub that says "moved to `/sparkle:<name>`."
      Blocked by the item above: deleting them is only safe if the Sparkle version covers
      the projects that don't use Sparkle.

**Not in this phase.** A statement-deletion pass (dead versus untested) in
`build.adversarial-run`. It is a separate, smaller change to an existing agent, and the
evidence for it is Google's ([State of Mutation Testing at Google](https://research.google.com/pubs/archive/46584.pdf)).
The mutation-testing analogues for API, UI and abstraction simplification stay out: no
established practice was found for them. Also out: the subcommands Sparkle already has
(`verify e2e`, `verify --taxonomy`, `ignite ux`, `ignite e2e`) have the same discoverability
problem. That is Phase 79, with its own cost, since each is wired into the graph and the docs.

---

## Phase 79 — Retire subcommands: every task gets its own command

Added 2026-09-21 (Marc). A subcommand is invisible where people choose commands. The slash
menu, in Claude Code and in VS Code, shows a command's name and its `description:` and nothing
about the words that follow. `verify e2e`, `ignite ux`, `go cleanup` are secrets the user has
to already know. This phase gives each task that hides behind a mode word its own command.

**This reverses a recorded decision, under the condition that decision named.**
`docs/lane-mirrored-command-structure-design.md` D1 (2026-08-26) deferred menu-facing naming
because `/sparkle:go` is the entrypoint, "judged on whether the slash menu is actually the
surface people use." Marc says it is. That doc already set the precedent for reversals (it
records its own reversal of Phase 24); add the same dated note there. It also merged
`uat-init` and `ux-ingest` *into* `ignite` on purpose, to cut files, so this reverses that
merge too.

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
| `ignite e2e` | `/sparkle:ignite-e2e` | Sets up E2E config. Sorts beside `ignite`. |
| `ignite ux` | `/sparkle:ignite-ux` | Sets up the UX baseline. Sorts beside `ignite`. |
| `go status` | `/sparkle:project-status` | Where the project stands: team in-flight work, pending reviews. Becomes the visual in Phase 80. A standalone task, not a variant of `go`, so no prefix. |
| `go cleanup` | `/sparkle:cleanup` | Orphaned worktrees and files only (**narrowed 2026-10-30**): the ordinary cleanup runs at the end of close. Still a real write, so still visible. |
| `verify --taxonomy` | **Retire** (decided) | Capability stays reachable: `taxonomy-lint.sh` runs in `plan.md:459` and `brainstorm.md:189`, gates `build` (`phase-gates.md:90`), and runs directly as `bash scripts/taxonomy-lint.sh <task-file>`. |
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
- [ ] **Redirect, don't silently break.** For one major version, `/sparkle:verify e2e` and
      `/sparkle:ignite ux|e2e` print "moved to `/sparkle:<name>`" and stop.
- [ ] Update every reference. A grep for the literal invocations alone found at least 171
      across 40 files outside `CHANGELOG.md` and `ROADMAP.md`: agents, `context/`, templates,
      README, and the user and technical guides. Run
      `reference-guard.sh` after.
- [ ] **A check that keeps it fixed.** A test that fails when a command's `argument-hint:`
      offers a bare-word mode list (`[e2e|ux]`, `[continue | status | …]`), so subcommands
      cannot creep back in. Rules that rely on memory decay.
- [ ] Add the dated reversal note to `docs/lane-mirrored-command-structure-design.md` D1.
- [ ] Ship as a **major** bump: command names changed. Per `CLAUDE.md` § Updating the Plugin,
      move the change out of `[Unreleased]` in the same PR, and do the full docs pass against
      what is on disk. Run `bash tests/run.sh` and `bash scripts/hello-world-check.sh`.
- [ ] **Sequencing.** Both this phase and Phase 78 edit the README and `CLAUDE.md` command
      tables. Land one, then rebase the other.

**Decided (Marc, 2026-09-21):** the names `verify-e2e`, `ignite-e2e`, `ignite-ux`,
`project-status` and `cleanup`. Retire `--taxonomy`, `cd` and `continue`, provided each
capability stays reachable another way. The table names the route for each.

---

## Phase 80 — `/sparkle:project-status` shows the plan, not a list

Added 2026-09-21 (Marc); restated 2026-10-30 against the plan view (Phase 97). `/sparkle:go` now
reads the plan view, `scripts/scout-ready.sh`: one row per task in Scout's graph, either done,
in progress (with its branch, owner and step), ready or blocked, and a done task shows its model
and tokens. What nothing shows is the plan as a picture: which features sit in which version,
which task serves which feature, and how far along each one is. Marc wants a plan visualization.

**Name.** `project-status`, decided in Phase 79. `plan-status` reads as the status of the
`plan` command and covers less than this shows (roadmap, tasks, team). A single plan is a
drill-down: `/sparkle:project-status <slug>` narrows to it. A slug narrows the same task, so
it stays an argument, per Phase 79's rule.

**Shape, proposed.**
- **Data is Tier 0, not model work** (`context/model-selection-strategy.md` Rule 0). A script
  reads git, not memory files on a checkout: `.sparkle/roadmap/` for versions, features and
  each feature's `tasks:` graph, `scripts/scout-ready.sh` for each task's state, owner and
  updated-ago from discovery, open PRs via the provider CLI (skipped silently without one, as
  `go.md` already does). It emits structured data; nothing renders from a model's recall.
- **The plan is the map.** Columns come from the roadmap's versions, and each feature's tasks are
  drawn from its `tasks:` list with Scout's `blocked_by` as the arrows. Nothing is hardcoded.
  `scout-ready.sh` exists because a hand-kept status drifted; a hand-kept diagram would repeat that.
- **Three views in one file:** a roadmap board (versions as columns, feature cards with their
  tasks); each feature's task graph, coloured by state (done, in progress, ready, blocked); and
  the team panel (owner, updated-ago, pending review). Phase progress within an in-progress task
  (the `6/16` the text list shows) is the plan view's step column.
- **Output:** one self-contained HTML file in `.untracked/` (Marc's rule for HTML reports),
  plus a compact text summary and the file's path in the terminal, so nothing depends on a
  browser. It never opens itself.
- **Starting point:** Marc's `Projects/HTML Report Templates/` already has
  `11-status-report.html`, `16-implementation-plan.html`, `13-flowchart-diagram.html` and
  `18-editor-triage-board.html`. The plugin cannot reference that folder, so the chosen
  template is ported into `templates/`, the same constraint as Phase 78.

- [ ] Read `scout-ready.sh`'s output, a task file's plan and Trust Ledger sections and
      `.sparkle/roadmap/*.md` to fix the data contract before designing any view. Nothing here is
      built on assumed field names.
- [ ] `scripts/project-status.py` (or bash if the read stays small): data out, tested against
      a fixture repo with a roadmap and tasks in each of the four states.
- [ ] HTML template in `templates/`, filled in at run time from that data.
- [ ] `commands/project-status.md`: text summary always, HTML path, optional `<slug>` filter.
- [ ] Ship: `reference-guard.sh`, `bash tests/run.sh project-status`, `hello-world-check.sh`,
      changelog and minor bump. Land after Phase 79 so the rename is not done twice.

**Decided (Marc, 2026-09-21).** A text summary plus the untracked HTML file is enough: no
terminal diagram, and no publishing to an external page. The file reaches only its author.
Revisit sharing only if a teammate needs the view.

---

## Phase 81 — Decision maps: chart Level 4 work as a graph of open decisions

Added 2026-09-21 (Marc). Derived from the Wayfinder skill (`mattpocock/skills`). Level 4 work
is coming and Chronium is already at that scale, so this is scheduled now, not held until a
foggy effort forces it. **This reverses § 9 of `docs/story-complete-integration-design.md`**,
which tabled the idea on 2026-09-17; that section is rewritten in the same initiative and
carries the reasoning.

**The problem, from Chronium.** Its open work spans `roadmap/concern-intake.md`,
`architecture-initiatives.md`, `operational-readiness.md` and `rulings.md`. `WORK_INDEX.md`
(300 lines) exists only to say what colliding IDs mean: `C2` alone is four things, and every
kickoff doc restarts its open questions at `K-1`. Nothing answers "which open decision can I
resolve now?" `/sparkle:brainstorm`, `research`, `design` and `plan` each resolve one question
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
  appear where people already look, in `/sparkle:go` and in Phase 80's `project-status`, and
  each entry must name the next ticket *and* the command to run.
- *Ownership.* Tickets are how work moves, so their blocking links are Sparkle's. A ticket
  may also be blocked on a Story Complete node reaching `ratified`, answered by querying the
  universe, never by copying its schema (§ 9.2 of the design doc). The first version needs no
  universe: every blocker can be another ticket.

**Work.**
- [ ] Read Chronium's `ROADMAP.md`, its `roadmap/*.md` files and `WORK_INDEX.md`, and sort the
      open items into decisions and work, with what blocks what. The ticket schema comes from
      that real data, not from the skill.
- [ ] Ticket and map schema, and where the files live under `.sparkle/`. Update
      `context/memory-manifest.md` and `commands/doctor.md`'s drift check, and route the files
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
- [ ] Ship: graph node for the command, `reference-guard.sh`, `bash tests/run.sh`, changelog,
      minor bump.
- [ ] Sequencing: after Phase 80, which draws the map. Independent of Story Complete Seams 1–2.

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

---

## Phase 82 — Grounding guard: check that what an agent cites is true, not only that it cited

Added 2026-09-21 (Marc), from an audit of Sparkle against six hallucination-reduction
practices (low-hallucination model, tool calls over recall, retrieval, enforced citations, a
judge step, human review). Sparkle already meets most of them, and its own determinism ladder
(§ The organizing principle) states the missing move: **Tier 2, the model proposes and a script
verifies.** Agents are told to cite, and nothing computes whether the citation is real.

**The gap, verified on disk.** No script under `scripts/` resolves a `file:line` anchor.
`agents/build-standards-agent.md` and `agents/build-adversarial-verifier-agent.md` must anchor
every finding to a `file:line`; the orchestrator relays them unchecked. `agents/c4-code-agent.md`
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
| Phase 39 | Whether a cited line has *drifted* since it was written (git-date proxy) | This phase checks the anchor *exists and is in range* at the moment an agent emits it. Reuse Phase 39's `file:N` token grammar; do not define a second one. |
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
- [ ] Wire it where its siblings sit. The orchestrator runs it, never the agent being checked:
      after Steps 8a and 8b in `context/build-steps/`, after each `c4-code` agent returns in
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
- [ ] Correct Phase 56's agent name: it names `build-code-reviewer-agent`, which Phase 61
      replaced with `build-standards-agent`. The standards agent still loads its own conditional
      checklists and `agent-rules/` files (`agents/build-standards-agent.md` § Agent Rules (LOAD BEFORE REVIEWING)), so
      the gap Phase 56 describes is still open under the new name.
- [ ] Ship: `reference-guard.sh`, `bash tests/run.sh`, changelog, minor bump.
- [ ] Sequencing: with or after Phase 39, for the shared token grammar.

**Open.**
- [ ] **Level 1 has no independent judge.** `commands/task.md` § Fast Path runs one TDD agent,
      which writes the tests and the code in one context, then one affected-test run. No
      standards pass, no adversarial verifier, no phase gate. Tests written by the code's own
      author agree with it by construction. Options: leave it (Phase 70 adds the Iron Law to the
      bug-fix path, and the fast path exists for adoption), or add one cheap check. Marc to rule.
      Recommendation: leave it, and revisit if a Level 1 defect reaches a PR.
- [ ] **Trust package sums are model arithmetic.** `context/ship/trust-package.md` has the model
      "sum" verifier and adversarial fields across phases, from a Trust Ledger that is already
      structured YAML (`templates/task-template.md` § Trust Ledger). A script could render every
      line except `### Not covered`, and would replace a model step instead of adding one. The
      cost of the current approach is unmeasured: check a few shipped packages against their
      ledgers before building. Also check whether Phase 77's verbatim summary line makes it
      moot.
- [ ] **The phase-gate question carries no evidence.** `commands/build.md` Step 5 asks "Approve
      phase N?" with no survivors, no standards result, and no "not covered" list beside it; the
      trust package appears only at ship. Phase 77 covers the wording of the completion
      checklist. Whether the gate itself should show the phase's ledger block is not decided
      anywhere. Decide it there, not here.

---

## Phase 83 — Modernization-grade proof: what Sparkle should take from `code-modernization`

Added 2026-09-24 (Marc), from a read of Anthropic's
[`code-modernization` plugin](https://github.com/anthropics/claude-plugins-official/tree/main/plugins/code-modernization).
Marc's steer: most harnesses are built to *build*; Sparkle can build too, but is optimized for
**quality engineering** (see the maturity-system framing in `docs/guiding-principles.md`). So the
filter for this phase is *does it make a quality claim enforceable*, not *does it add capability*.

**What is not new, so not repeated here.** Characterization testing, the `Technology` work-item
type and its parity criteria are already Phase 60 and Phase 63, with the design record in
[`docs/adversarial-technique-gating-design.md`](docs/adversarial-technique-gating-design.md)
(Step 2c, gated on Phase 60). The plugin's `test-engineer` agent confirms the direction; it adds
nothing that plan lacks. **This phase adds only what those three do not cover.** It depends on
Phase 60 for the type it keys on.

**Taken (each one makes a claim checkable):**

| Idea, from the plugin | What it becomes in Sparkle | Owner / gate |
|---|---|---|
| **Equivalence by dual execution** — run the same characterization tests against the base ref and the change, and show the results match | Turns Step 2c's "variant = base-ref behavior" into a recorded pass/fail on both refs, written to the Trust Ledger, not asserted | Extends Phase 63's characterization pass; checked by `adversarial-guard.sh` |
| **Delta catalog** — list only the breaking changes *this* repo hits, not the release notes | A short section in a `Technology` task: each upstream change, the `file:line` that uses it, and the test that covers it. An uncovered row blocks the phase | `spec-writer-agent` writes it; a script checks every row has a resolvable anchor (reuse Phase 82's `citation-guard.sh --anchors`) |
| **Behavior contract** — Given/When/Then rule cards with `file:line` and a confidence rating, taken before the change | The "must not change" list Step 8a and 8b check against, so they attack something written down | `c4-code` extension or a `Technology` planning step; decide which |
| **Architecture critic** — a skeptical reviewer of a design, aimed at over-engineering | The design side of what the adversarial verifier does to code. Runs once per `/sparkle:design` at Level 3-4 | New pass in `design-architecture-agent`, not a new agent; roster stays flat |
| **Read-only zone** — a protected path the agent cannot edit | A `PreToolUse` hook beside `protected-branch-guard.sh`, for paths a task declares frozen | `hooks/`, Tier 0 |
| **Pilot first, then repeat** — migrate one unit, write down what worked, then fan out behind a stop-the-spend check | Multi-phase `Technology` work: phase 1 is a pilot and its notes gate phase 2 | Plan-time rule in `/sparkle:plan`; no new machinery |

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
      architecture-critic pass into Phase 81's design work if that lands first; treat the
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

## Phase 84 — Show the change: a checkable picture at the human gate

Added 2026-09-24 (Marc), from HumanLayer's
[`show-me` skill](https://github.com/humanlayer/skills/blob/main/plugins/show-me/skills/show-me/SKILL.md),
read in full. The skill is one page: pick *the smallest view that makes the key point clear*,
put it beside the sentence it supports, and cut everything the question doesn't need. It
carries a menu of six text views, each with an example: pseudocode, a call tree, a component
tree, a shallow file tree, a Mermaid sequence diagram, and `diff`-marked versions of the same
shapes (four diff examples: component, file layout, call tree, state/control flow). A seventh
option is a focused HTML file, opened for the reader with `open`. It is user-invoked
(`disable-model-invocation: true`) and scoped to "the current topic of conversation", including
"the options to resolve the current discussion point".

**Why it belongs, under the quality filter.** Sparkle's human gate is where a reviewer decides
whether the change matches intent. Phase 77 says the mechanical checks are done and what is left
is that judgment; Phase 62's trust package shows the evidence as text. Neither shows the *shape*
of the change, so a reviewer rebuilds it from a diff. The skill's diff views ("match the diff
shape to the topic") are the right form: they show what moved against a shape the reader
already knows, and they render as plain text or Mermaid, which GitHub displays in pull requests
([GitHub Docs: creating diagrams](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/creating-diagrams)),
so nothing needs a browser step.

**Two places, not one.** The skill's scope also covers *deciding*, not only *reviewing*. That
is Sparkle's `/sparkle:design` option comparison and Phase 81's decision maps: an option shown
as a before/after shape is easier to choose between than three paragraphs. Review is the
primary target; design options are the second.

**The catch.** Nothing in the skill says where a picture's contents come from. Every example is
drawn from the model's recall, and the file-tree comments (`# owns session state`) and call
trees are claims. A tidy call tree with an invented function in it is worse than no diagram,
because a reader trusts it on sight. The full file confirms the skill has no verification step
and relies on "use your judgement and don't overwhelm the user." So the value is only real if
the picture is checked like every other citation, which makes this a Phase 82 consumer and not
a standalone skill.

**What is mechanical and what is not.** This decides how much a script can do:

| View | Source | Checkable by |
|---|---|---|
| File-tree diff | `git diff --name-status` | Generated by script, no model (Rule 0) |
| Code diff for a state/control-flow change | the diff itself | Already the diff |
| Call-tree diff | changed call sites | Language-specific; only where a parser exists. Otherwise the model drafts and `--anchors` checks each name resolves |
| Sequence / flow Mermaid | model judgment | Node names resolved by `--anchors`; the arrows are not checkable and are labelled as the model's reading |
| Component tree, with `(path)` annotations | model plus paths | Paths resolve; prop and state claims do not |

**Take:**
- **The rule.** "Smallest view that makes the point; keep only the files, calls and states the
  question needs; each visual next to the text it supports." Review- and design-facing output only.
- **The diff-shaped views**, generated from the diff where a script can (top two rows above).
- **Every named file or function must resolve** at the commit, via `scripts/citation-guard.sh
  --anchors` (Phase 82). An unresolvable name sends the diagram back once, then escalates, as
  Phase 82 specifies. Prose comments in a tree are not checked and are kept out of the guard's scope.
- **A view chosen by work-item type** (Phase 60) where the skill leaves it to judgment: file-tree
  diff for restructures, call-tree diff for behavior changes, sequence for flow changes,
  dependency sketch for `Architecture`. This is Sparkle's addition; the skill has no such table.

**Leave out:**
- The skill as a user-invoked command. Nothing Sparkle-specific is gained over installing it.
- The HTML option. It ends with `open path/to/show-me-….html`, which opens a browser. Phase 80
  decided the HTML file never opens itself and never leaves the author's machine, and this phase
  does not reopen that. Text and Mermaid in the PR body cover the need.
- Diagrams for agents. This is for the human at the gate; agents read text.

**Work.**
- [ ] Placement: a `### Shape of the change` block in `context/ship/trust-package.md` beside
      `### Not covered`, or at the Step 5 phase gate in `commands/build.md`. Phase 77 leaves the
      gate's contents undecided, so settle it there first. Design-option views go in
      `agents/design-architecture-agent.md`'s output, coordinated with Phase 81.
- [ ] Script the file-tree diff from `git diff --name-status` (Tier 0). This is the one view that
      needs no model and no guard, so it can ship first, alone.
- [ ] Draft the view-per-type table in `context/ship/`, keyed on `taxonomy://WORK_ITEM_TYPE`.
      Until Phase 60 lands it keys on the diff alone (renames, added files, changed call sites).
- [ ] Wire `--anchors` over any model-drawn view before it is written into the PR body.
- [ ] Sequencing: file-tree diff first (no dependencies); everything model-drawn after Phase 82.
- [ ] Ship: `reference-guard.sh`, `bash tests/run.sh`, changelog, minor bump.

**Open.**
- [ ] **Is the Trust Package the right home, or does this bloat it?** Phase 62 shipped it as
      one screen with a length warning. A diagram adds height. Measure on two or three real
      shipped packages before committing. Marc to rule.
- [ ] **Should a richer, interactive view be linked from the PR, and is it worth reversing
      Phase 80's "never leaves the author's machine"?** Checked against GitHub's docs on
      2026-09-24, so this is what a link-out can and cannot rest on:
  - *Confirmed.* A PR body takes Mermaid
    ([creating diagrams](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/creating-diagrams))
    and `<details>` collapsed sections
    ([collapsed sections](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/organizing-information-with-collapsed-sections)),
    which covers "modular" without leaving the page. A check run can carry a `details_url`
    ("the URL of the integrator's site that has the full details of the check"), Markdown
    `summary` and `text`, and `images` "displayed in the GitHub pull request UI"
    ([check runs](https://docs.github.com/en/rest/checks/runs)). A deployment status takes an
    `environment_url`, "the URL for accessing your environment"
    ([deployment statuses](https://docs.github.com/en/rest/deployments/statuses)). A GitHub Pages
    site for a private repo can be limited to people with read access **only on GitHub
    Enterprise Cloud**
    ([Pages visibility](https://docs.github.com/en/pages/getting-started-with-github-pages/changing-the-visibility-of-your-github-pages-site)).
    Sparkle's repos are private, so on any other plan a Pages report would be public.
  - *Not confirmed, so do not build on it.* That a deployment's `environment_url` shows as a
    "View deployment" link on the PR page (the two docs pages that should say so did not);
    that a PR body strips scripts and iframes (the GFM tag filter's own tests list only `xmp`
    and `textarea`, and GitHub may sanitize further); that Pages has no built-in per-PR
    preview. Each needs a first-hand test on a throwaway PR before it goes in a design.
  - *Recommendation.* Keep the default in the PR body (text, Mermaid, `<details>`), which works
    on any plan and reaches every reviewer. Treat a hosted interactive view as opt-in for repos
    that can host it privately, and decide it on its own merits, not as a side effect of this
    phase. Marc to rule.

---

## Phase 85 — Bug-hunt: one lower-confidence note left open

Opened 2026-09-26 with 25 verified defects from an adversarial sweep of `hooks/`, `scripts/`,
`templates/`, `benchmark/` and `tools/`. All 25 are fixed and recorded in `CHANGELOG.md`, the
last eight in 9.1.7. BUG-42 below was never one of the 25: it is a lower-confidence
observation with no repro test, kept for the record.

- [ ] **BUG-42 — `hooks/auto-approve-plugin-reads.sh`:83, lower confidence.** The plugin-root
      boundary check (`"$NORMALIZED_PATH" == "$NORMALIZED_ROOT/"*`) interpolates
      `$NORMALIZED_ROOT` unquoted on the right of `[[ ]]`, so a glob metacharacter in
      `CLAUDE_PLUGIN_ROOT` would be read as a wildcard rather than a literal. Not included as
      a repro test: no realistic scenario was found where an attacker controls
      `CLAUDE_PLUGIN_ROOT` without already having equivalent access, and the traversal/prefix
      cases Phase 54's BUG-21/BUG-22 fixed were independently re-verified as still closed.
      Recorded for whoever picks up BUG-31/32/33 next, since it is the same file family.
      **Assessed 2026-09-26, left unfixed, entry kept open:** re-read against a live bash
      (5.x) — the cited line actually reads `"$NORMALIZED_PATH" == "$NORMALIZED_ROOT" ||
      "$NORMALIZED_PATH" == "$NORMALIZED_ROOT/"*`, and `$NORMALIZED_ROOT` IS double-quoted in
      both branches; only the trailing bare `*` is unquoted. Verified empirically
      (`NORMALIZED_ROOT="/tmp/pl?gin"` against both a glob-matching and a literal `?` path)
      that `[[ ]]` treats a quoted operand literally regardless of the characters it holds —
      no glob interpretation occurs. No exploit could be constructed because the premise
      doesn't hold against the code as written; left `[ ]` rather than checked off, since
      that means "not fixed" more precisely than "found safe by inspection."

## Phase 86 — Bug-hunt: done (9.1.5, 2026-09-27)

27 defects fixed and 10 enhancements shipped in one PR (#153), every fix mutation-checked
(68 mutants, 68 killed; 9.1.6 added four for its follow-ups, all killed —
`tests/bug-hunt/phase86-mutants.sh`, see `tests/README.md`). What
changed is in `CHANGELOG.md` 9.1.5; the calls made and questions left open, and how each was
settled, are in `docs/bug-hunt-2026-09-27-decisions.md`.

## Phase 87 — A quality-dimension registry: every dimension inspected, or its absence recorded

Added 2026-09-30 from a coverage assessment of software quality dimensions: 52 dimensions in
nine families, of which 7 are enforced on every build, 22 partial, 6 declared but never read,
and 17 have nothing. Full table, evidence per row, and a sketch of the target design:
`docs/quality-dimensions-coverage.md` (rendered copy: `docs/quality-dimensions-coverage.html`).
Families 1-7 follow
[ISO/IEC 25010:2023](https://www.iso.org/standard/78176.html)'s product quality model
loosely; families 8 (quality of the evidence itself) and 9 (AI-specific) are Sparkle's additions.

**Intent.** After this phase a project chooses which quality dimensions apply to it, and every
phase's evidence says, for each dimension, either what was measured against what threshold or
"not covered — <reason>". Today the dimensions are fixed sections inside
`agents/build-standards-agent.md` (1,032 lines), the `Assessed: yes/no` groups in
`templates/product-template.md` are read by no agent (the template's own comment says so), and
nothing reports which dimensions a build skipped. The gap is not only missing checks; it is that
there is no place to say what is checked, and no place to see what was not.

**Relationship to open phases.** Phase 64 (NFR quality dimensions) becomes the registry's first
five entries, unchanged in substance; it gains a home, not a rewrite. Phase 63 (quality
engineering) supplies checkers, not dimensions. Phase 56 (deterministic context selection) is the
natural resolver for `applies_when`. Phase 66 (SPACE-native measurement) is adjacent to delivery
health. Phase 77 (evidence at the human gate) is where the roll-call is read. Phase 71 (Learner
Loop) owns team comprehension. **Sequence the registry before more dimension-specific work lands
in `build-standards-agent.md`**, or each Phase 64 PR adds another hard-wired section this phase
then has to unpick.

**Constraint: this must replace surface area, not add it.** Sparkle's adoption problem is the
reason. The default topology must equal today's enforced set (the seven ● dimensions), so an
existing project sees no change until it opts in; and the net line count of
`build-standards-agent.md` must fall when the lenses move out.

- [ ] **Settle the dimension list and where it lives.** Start from the 52 in the assessment. Make
      it a closed set with the same discipline as `context/canonical-taxonomy.md`, so a linter can
      reject an unknown dimension id. Record which families come from ISO/IEC 25010:2023 and which
      are Sparkle's own.
- [ ] **The registry and its validator.** A YAML file, a closed set in the style of `context/canonical-taxonomy.md`.
      Per entry: `id`, `family`, `asks` (the one-line question), `applies_when` (a detected
      surface: UI, API, LLM, data store), `evidence` (`tier0` | `agent-lens` | `human-attested`),
      `checker` (a path), `default_standard`, `default_mode`. A Tier 0 validator fails when an
      entry names a checker that does not exist, the same class of check as
      `scripts/agent-registry-guard.sh` and `scripts/reference-guard.sh`.
- [ ] **A per-project topology.** Each dimension is `enforce`, `advise`, `off`, or
      `n/a — <reason>`, with a target standard (Phase 64's `Standard` field). `/sparkle:ignite`
      proposes defaults from the detected surface. Decide whether it supersedes the `Assessed`
      groups in `product.md` or reads them (open decision D1).
- [ ] **Make a declaration bite.** The Spec Writer turns each `enforce` dimension into acceptance
      criteria; plan lint (a generalization of T-005) fails when an `enforce` dimension has no
      verification method. Without this the topology is another set of groups nothing reads.
- [ ] **One evidence line per dimension per phase.** `dimension / checker / measured / threshold /
      verdict-or-skipped`, written to the task's `## Trust Ledger`. `context/ship/trust-package.md`
      prints every dimension, skips included, under its existing "transcribe and cite, compute
      nothing" rule. No composite quality score: same reason Phase 64 gives.
- [ ] **Move the standards agent's sections into registry-loaded lenses.** One lens per dimension
      the agent judges today (complexity, error handling, type safety, observability, API docs,
      journey compliance, naming, change scope). Land with Phase 56's resolver, or a stopgap that
      the resolver replaces. Acceptance: the agent file is shorter, and an unmodified project runs
      the same checks as before.
- [ ] **A `human-attested` evidence type.** A named attester and a linked artefact. This is the
      honest form of "inspects" for safety, regulatory compliance and user satisfaction, which no
      script can measure. The record must show who attested and what they looked at, or it is a
      rubber stamp.
- [ ] **Cheapest new Tier 0 checkers first.** A licence allow-list scan; complexity and file-size
      readings per phase from the existing `scripts/structure-scan.sh` (today repo-wide and
      advisory); a bundle-size or latency budget command run by `build-verifier-agent`. Diff
      coverage and flake detection stay with Phase 63. Added 2026-10-22: make the dependency
      audit a reading, not an agent's advisory note (known vulnerabilities by severity, and how
      many versions behind latest), and a tech-debt reading (for example TODO/FIXME count and
      files over the size limit, as a trend). Both change without any commit, so they take a
      `nightly` cadence in Phase 90, not `per-phase`.
- [ ] **Add `cadence` to each entry** (`per-phase`, `per-push`, `per-pr`, `nightly`, `weekly`,
      `release`), so Phase 90 can emit a pipeline from the registry. Added 2026-10-22.
- [ ] **Name candidate standards for family 9 (AI-specific), to verify before pinning.** The
      OWASP AI Testing Guide (a catalogue of tests, so a candidate for `agent-lens` evidence),
      the NIST AI Risk Management Framework (a risk process, not a pass/fail rule, so
      `human-attested`), and an AI bill of materials as an extension of Phase 71's SBOM (CycloneDX
      and SPDX 3 both have an AI/ML form; confirm against their specs, this is from memory).
      Pin a version per entry, as the "Standard drift" risk below requires. Added 2026-10-22.
- [ ] **A test subject for family 9.** Family 9 only means something against a project that embeds
      a model. Add a small fixture agent app with a checkpointer and one human interrupt (a
      LangGraph agent is the likely stack; see § Dropped for why it is a test subject and not
      Sparkle's engine). Added 2026-10-22.
- [ ] **A documentation-accuracy entry (family 7), because the docs are a delivery artifact.**
      Added 2026-10-22 (Marc). Today it reads "◐: memory docs and C4 are verified, the project's
      own user docs are not". Give it a spoke and a first checker made of parts that already
      exist: the paths, commands and links a README or guide names must resolve (the consumer-side
      twin of `scripts/reference-guard.sh`); Phase 39's citation staleness run over the project's
      docs, not only `ROADMAP.md`; API spec versus code (Phase 91); and a version stamp
      ("Covers X 1.2") that must equal the released version. Cadence `per-pr`. Sparkle's own docs
      are Phase 94.
- [ ] **Prove the default is unchanged.** A test asserts an unmodified project produces the same
      gate set before and after the registry lands. Then extend the Hello World fixture with two
      topologies (a small CLI; a UI plus API) and assert that an `enforce` dimension with no
      checker fails at plan time and an `off` dimension appears as "not covered".
      `skills/benchmark-compare` must show no cost regression for the default topology.
- [ ] **Say what is deliberately out of scope, and why.** In particular: no health score, no
      fleet-wide chaos or load harness, and no attempt to script dimensions that only a human can
      judge (they get `human-attested`, not a fake check).

**Prior art (assessed 2026-10-22): Skill Bill's platform packs.** Nine stack packs, each with a
manifest declaring its routing signals, review areas, add-ons and validation gate; routing reads
the manifests, so a pack is added without editing a list. Two rules worth copying for `applies_when`
and the validator: a pack that owns a path beats the generic fallback, with content signals
breaking ties between equal matches (this answers D4's resolution order); and the validator fails
when more than one pack claims to be the fallback (the registry's equivalent: fail when two
entries claim the same `id` or the same checker for different dimensions). Its ten review areas
include persistence, which this registry still lacks a data family for.

**Open decisions.** D1: does the topology live in `sparkle-config.md` (machine config), a new
`quality.md`, or in `product.md`'s NFR groups? D2: does `advise` ever block, or only report?
D3: who may set `n/a`, and does it need a reason a reviewer can challenge? D4: does an
`applies_when` misfire fail closed (run the check) or open (skip and log)? Recommendation for
D4: fail closed on security dimensions, open elsewhere, and log every resolution either way.

## Phase 88 — Learned rules are a backlog for checks, not a permanent instruction

Added 2026-10-22, from a discussion of whether agent memory still earns its place once the
deterministic gates are in. Conclusion: a lesson that two competent reviewers would always agree
on belongs in code that fails closed, not in prose an agent has to remember and obey — the
determinism ladder's placement test (above), applied to what `agent-rules/_learned/` holds. A
lesson that needs taste, or that records *why* a decision was made, cannot be a check and stays
as prose.

**Intent.** After this phase `/sparkle:ship` sorts every learned rule into "a script could decide
this" or "this is judgment". A rule in the first group is proposed as a check; once the check
lands and is proven, the prose rule is retired and stops loading. `_learned/` shrinks as the
project's checks grow, and what is left in it is the judgment that checks cannot hold.

**Today's gap.** `commands/ship.md` § Promote Validated Rules does one thing at
`evidence_count >= 3`: it raises `priority` from `low` to `medium`, so a rule that keeps proving
useful gets *louder* in the prompt rather than *replaced by code*. `agents/reflection-agent.md`
(§ Memory Corrections, and its guard-FAIL root-cause section) traces a guard failure to its cause
and then proposes an edit to a memory file — the lesson ends as prose again.

**Constraint: this must replace surface area, not add it.** The measure of success is the
learned-rule bullet count falling while checks rise. A proposal flow that only ever adds checks and
never retires a rule has failed.

- [ ] **Classify each rule.** Add a closed-set frontmatter field to `_learned/*.md` (draft:
      `kind: checkable | judgment`), assigned in `learn.rules-extract` by the placement test. The
      rationale for a `checkable` call is one line naming the artefact a script would read (a file,
      a diff, a git fact, a test result). Default for an unclassified legacy rule is `judgment`, so
      nothing changes until a rule is looked at.
- [ ] **Replace the `low`→`medium` bump for `checkable` rules with a check proposal.** At the
      promotion threshold (or at once for a `high-stakes` bullet) `/sparkle:ship` drafts the check:
      what it reads, what it fails on, and the violating example from the rule's own evidence.
      Report-only. A human confirms; nothing is written to the project's checks automatically.
      `judgment` rules keep today's behaviour.
- [ ] **Point the reflection agent at checks first.** When a guard FAIL's root cause is a missing
      or too-weak check, the Memory Corrections table gains a route "propose a check", ahead of
      "edit a prose rule". Prose is the fallback, not the default.
- [ ] **A check must fail on the lesson's original failure.** Same standard as the
      regression-test rule in `CLAUDE.md` § Running the Tests: the landed check is run against the violating
      example from the rule's evidence and must go red. A check that passes on the thing it was
      written to catch is not evidence.
- [ ] **Retire the prose rule only after the check exists.** On landing, set
      `superseded_by: check:<path>` and let `/sparkle:rules-index` drop the file from the index. A
      Tier 0 guard, in the same class as `scripts/reference-guard.sh`, fails when a `check:` target
      does not exist or the proof above was not recorded. Until the guard passes, the rule keeps
      loading, so there is never a window with neither. Git history keeps the retired rule.
- [ ] **Report the ratio at close-out.** One line in the close-out doc: learned rules by `kind`,
      checks landed this task, rules retired this task. Transcribed from the files, nothing
      computed by a model.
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

**Relationship to open phases.** Shares `_learned/` and the `learn.rules-extract` step with
Phase 72 (consolidation); sequence the two together or the same section of `commands/ship.md` is
edited twice. A landed check is a natural `checker` entry for Phase 87's registry. Phase 82's
grounding guard is the model for a guard that checks a claim about a target rather than the
claim's wording.

**Open decisions.** D1: where does a pending proposal live between runs — the rolling
`chore/sparkle-admin` PR, or a roadmap entry via the existing Promote Structural Observations
route in `land.archive`? D2: in a consumer project, does the check go in the project's own
linter/test suite (works without Sparkle installed) or in a Sparkle-run script?
Recommendation for D2: the project's own tooling, resolved through `technology.md`'s commands.
D3: is `kind` set once at extraction, or re-judged each time `evidence_count` moves?

## Phase 89 — Scout: read the code, split the request into a graph of session-sized tasks, and delete the levels

Added 2026-10-22 (Marc), from asking why a task's complexity level barely changes which model
runs it. Marc's position, recorded so it is not re-argued: model and effort should be assigned
from what the work actually is, not from a level; and no session should be planned to use more
than 40% of the context window.

Reframed 2026-10-29 (Marc), priority immediate: the request text cannot say how much work there
is, so the first step is **Scout**, which reads the real code, splits the request into tasks,
measures each, and links them into a graph. Each task is one session. **Scout replaces the
complexity levels, it does not feed them.** Resume and interruption recovery were removed in 11.0.0.

**Shipped.** 9.4.0: the script half (`scripts/scout-measure.sh`, `scripts/scout-graph-check.sh`,
the budget keys, `peak_context` telemetry). 10.0.0: the model half (`agents/scout-agent.md`,
`context/scout.md`), the graph in the roadmap feature file with one human approval gate,
`scripts/scout-ready.sh`, Scout as the front door of `/sparkle:task`, `/sparkle:brainstorm` and
`/sparkle:roadmap feature create`, and the complexity levels deleted (`context/complexity-evaluation.md`,
`context/levels/`, `taxonomy://COMPLEXITY_LEVEL`, `linked_tasks`). Each task carries a `route`
(D9). Model and effort come from Scout's interim rule (`context/scout.md` S3) — Sonnet at
`medium` for every task — until the model rule below is written.

**Restated 2026-10-30 (Marc).** Scout's job is to cut the work into executable chunks and give
each one a model and an effort. It reads the real files a task touches, so it has far more to go
on than the request text ever did. Comparing models on test tasks to pick a rule is dropped: quality
cannot be judged by a number, and cost alone ends at Haiku, which is the trap the complexity levels
were. Scout also does not write acceptance criteria; that is the Spec Writer's job, in
`/sparkle:spec` (Phase 101). The dropped items, with reasons, are in § Dropped under "Phase 89's
model sweep and what hung off it".

- [ ] **Write `context/model-map.md` as a design, not a measurement.** The rule that turns what
      Scout already measures (files touched, callers, covering tests, open design question,
      token estimate) into a model and an effort, with the reason for each line. Start at
      `medium`; name what makes Scout raise it (for example `xhigh` for the build agents on a task
      Scout flags as hard) and write why. Haiku does not run tasks. This replaces the interim
      rule in `context/scout.md` S3. `scripts/reference-guard.sh` declares the file missing until
      it exists.
- [ ] **Make dispatch read the fields, and warn on an override.** `/sparkle:plan` (soon
      `/sparkle:spec`) already passes the task's `model` to the Spec Writer. Next is the build path:
      the orchestrator's dispatches of the TDD and Batch Test agents. If the user's config picks a
      different model or effort, print a warning that says which was recommended and carry on. It
      never blocks. Leave other sites alone until that one has landed. Build Phase 34's
      `model-tier-lint.sh` here (it does not exist yet), diffing each agent's frontmatter against
      the map, and check that Phase 34 item off.
- [ ] **Run Scout on demand, not on every request.** Reverses the 2026-10-29 decision below that
      every request goes through Scout. A small request runs without a graph. Scout runs when the
      human asks for it, and where a graph is the point (`/sparkle:brainstorm`,
      `/sparkle:roadmap feature create`). Open: what a request with no Scout looks like at the
      front door of `/sparkle:task`. Settle it with Phase 100, which removes `fast` and `full`.
- [ ] **Warn on overruns and keep scouting reports.** When a task goes past its token budget,
      misses its Scout estimate (`scripts/closeout-usage.sh` already records `Peak context`
      against `Scout estimate`, with the ratio), or its session runs over, tell the human a
      re-plan or a re-scout is needed. A warning, not a stop; Phase 43's hard stop is the
      backstop and reads the same numbers. Record each miss as a scouting report that later Scout
      runs read as context, so the next split learns from this one. This replaces "calibrate the
      estimate after ten tasks": it learns from every miss. Where the reports live is the first
      thing to settle.
- [ ] **Say what is deliberately out of scope.** No splitting the TDD agent into a test designer
      and an implementer: RED gating GREEN in one warm context is the reason it was fused. No
      per-turn model switching inside an agent. No duration estimates. No running tasks in
      parallel: the graph gives an order, not a scheduler. No mid-run context guard until it is
      known whether an agent can read its own context use; if it cannot, the check is the
      telemetry after the fact, and the plan says so. No migration of existing multi-phase task
      files or old `linked_tasks` features: no project has a real history yet, and
      `/sparkle:roadmap feature scout` re-splits a feature that has no graph. No scoring of
      models by quality or cost to pick the rule. No re-measuring a task before it starts.

**Moved.** Deleting `/sparkle:plan` is now a rename and a trim, in Phase 101: the Spec Writer stays,
because someone has to write the acceptance criteria. Phase 98 still decides where the criteria
live, but nothing waits on it.

**Relationship to open phases.** Phase 34's model-tier route item is built here. Phase 21's
effort-sweep items are dropped with the sweep. Phase 98 (a home for acceptance criteria) no longer
gates anything here. Phase 101 owns the plan-to-spec rename. Phase 100 replaces the `route` field
with a list of steps. Phase 81's decision maps are a graph of open decisions with `blocked_by` and a
script-computed frontier; Scout's graph is the same shape over tasks, and `scripts/scout-ready.sh`
is its frontier script — Phase 81 should reuse it rather than build a second. Phase 43's spend
breaker is the hard stop; this phase's overrun warning is the same signal at a lower threshold, so
build the numbers once. Phase 56 is the natural way to inject the map into a dispatch.

**Decided 2026-10-29 (Marc).** One task is one session, and Scout sizes each task to fit. Scout's
output is the graph file; a human reviews, edits and approves it before any task starts, one gate,
because a wrong split costs every task after it (D6). The complexity levels are deleted, not
computed. Haiku does not run tasks. D9: a `route` field (`fast` or `full`) in each task's entry
picks `/sparkle:task`'s fast path (Phase 100 replaces it).

**Decided 2026-10-30 (Marc).** Scout runs on demand, not on every request. The model rule is a
written design, not a sweep. A task that passes its estimate or budget warns the human, who decides
whether to re-plan or re-scout (D3, answered). Scout does not write acceptance criteria.

**Open decisions.** D2: may the human at the gate override a field, and if so is that logged
(recommendation: yes, logged; an agent may never override it). Today the human may edit any
field and the gate re-runs, but nothing logs the edit. D4: is the 40% budget the task's working
context or the orchestrator's whole context including its overhead?

**Added 2026-10-22 from the [Opus 5.5 prompting guide](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-5#calibrate-effort):**

- [ ] **Keep model-specific prompt tuning out of the agent files.** Added 2026-10-22 from Skill
      Bill's `model-specific-phase-strategies.md`: every phase keeps one canonical prompt, and a
      short supplement for a named model is appended at dispatch (roughly 6-12 lines: what to
      keep, scope, finish line and block conditions, evidence and reporting). The supplement is
      chosen by the exact model id, recorded in the task's graph entry, and a rerun uses the
      recorded one, so a config change never changes a half-finished task. Phase 23's items were
      written for Opus 5 ("can widen a task", "narrates its corrections") and sit in every agent
      file; when the model changes they rot unseen. As supplements they are dated and deletable.
      Settle with the model map. Must fit `context/cacheable-prompt-layout.md` (stable prefix first,
      supplement last). Skill Bill's own supplement rules are a useful checklist: define "done"
      as an end state, name the only reasons to stop, list destructive actions as block
      conditions, ask for a short rationale and never for the model's reasoning.

---

## Phase 90 — The CI pipeline, emitted from the quality topology: one cadence per dimension

Added 2026-10-22 (Marc). **Depends on Phase 87** — it needs a registry to emit from, and a
dimension's `cadence` is a field on that registry entry.

**Intent.** After this phase a project that has declared its quality dimensions gets a CI workflow
generated from them, and each dimension runs at the pace that suits it: on every push, on every
pull request, nightly, weekly, or at release. Today every Sparkle check runs only inside a
`/sparkle:build` run on one developer's machine; if nobody runs a build, nothing is checked.

**Why one cadence for all does not work.** Some dimensions change without any commit. A dependency
gets a new CVE on a day when no code moved, so a per-commit scan misses it and a nightly one does
not. Flake detection means re-running the suite many times, which is too slow for every push. A
whole-codebase mutation sweep (Phase 63) is the same. Cheap facts about the diff (lint, secrets,
spec lint) belong on every push. So the cadence is a property of the dimension and is recorded
with it, not chosen once for the whole pipeline.

**Pipeline format.** The common pipeline definition formats are YAML for GitHub Actions, GitLab
CI, Azure Pipelines and CircleCI, a Groovy `Jenkinsfile`, and code-defined pipelines such as
Dagger. Sparkle supports GitHub only (Phase 37 records the GitLab/Bitbucket removal), so the
generator emits `.github/workflows/*.yml` and nothing else. Scheduled runs use the
[`schedule` event](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows)
(cron syntax; runs on the default branch only; disabled after 60 days without repository
activity in public repos, which a nightly job on a quiet repo must plan for).

**Constraint: this must replace surface area, not add it.** The generated workflow calls the same
scripts the build already runs (`bash scripts/<name>.sh`, or the project's own commands from
`technology.md`). It contains no check logic of its own, so a check has one definition, and a
check that works in the build works in CI.

- [ ] **Add `cadence` to the Phase 87 registry entry.** Closed set, in `context/canonical-taxonomy.md`
      style: `per-phase` (the build), `per-push`, `per-pr`, `nightly`, `weekly`, `release`. Each
      dimension gets a default (dependency and licence scans `nightly`; flake detection `nightly`;
      mutation sweep `weekly`; spec lint `per-pr`), and the project may override it.
- [ ] **A generator, not a template.** One script reads the project's topology and writes the
      workflow files: one file per cadence, one job per `enforce` or `advise` dimension. A Tier 0
      validator fails when a dimension's `checker` is missing from the generated file or the file
      names a checker the registry does not have (same class as `scripts/reference-guard.sh`).
- [ ] **A scheduled run needs a place to report.** Decide where a failed nightly lands: a GitHub
      issue (Phase 37 is one-way into Sparkle, so this is a new direction), a failing check on the
      default branch, or an entry in the rolling `chore/sparkle-admin` PR. Pick one; do not build
      all three.
- [ ] **Regenerate, never hand-edit.** The generated files carry a header naming their source and
      the topology hash. `/sparkle:doctor` reports drift between topology and workflow, the same
      way it already checks `sparkle-metadata-sync.yml` (`commands/doctor.md:158`).
- [ ] **CI parity: the local gate should run what the project's CI runs.** Added 2026-10-22 from
      Skill Bill's validation phase, which discovers the required checks from instructions, build
      files, scripts and CI rather than a fixed list. Checked on disk: build Step 7
      (`context/build-steps/step7-integration-verification.md`) finds checks by config file
      (`pyproject.toml`, `setup.cfg`, and so on) and never reads `.github/workflows/`, so a
      project whose CI runs a type check or a security scan that Step 7 does not know about can be
      reported green locally and red on the pull request. First version: list the `run:` commands
      in the project's workflows that Step 7 did not run, report-only, in the verifier's return.
      Phase 93 handles the failure after the fact; this prevents the common cause.
- [ ] **Say what is deliberately out of scope.** No other CI host. No deployment pipeline. No
      performance or load environment. No pipeline for a project that declared no dimensions
      (the default topology emits one `per-pr` job running the checks it already runs).

**Open decisions.** D1: is the generator part of `/sparkle:ignite`, run on each topology change,
or on demand? D2: who may change a cadence, and is the change logged? D3: does an `advise`
dimension fail the workflow or only annotate it (this is Phase 87's D2 again; settle it once).

---

## Phase 91 — API design conformance: a ruleset, the ten basic rules, and spec-versus-code drift

Added 2026-10-22 (Marc). Becomes a Phase 87 registry entry (`api-design`, family 6). **Related to
Phase 64** (OWASP API Security Top 10, which is about security, not design) and **Phase 63**
(contract testing).

**Intent.** After this phase an API change is checked against a written set of design rules by a
linter, not only by an agent reading a checklist, and a spec that has drifted from the code is
caught by a test.

**Today's gap, checked 2026-10-22.** `context/api-rest-requirements.md` mandates an OpenAPI file
and has a checklist line "OpenAPI spec validates" (line 355) and "matches implementation" (line
367), both read by an agent. It has no wording on versioning, status codes, idempotency, or rate
limiting (a search for those terms returned nothing), and mentions pagination only in a test table.

The ten rules Marc pasted, sorted by the determinism ladder's placement test (could two reviewers
disagree?):

| Rule | Checkable from the spec | Where it goes |
|---|---|---|
| Predictable endpoints | Yes: naming and path-shape rules | Linter ruleset |
| Version your APIs | Yes: a version in the path or server URL | Linter ruleset |
| Proper HTTP status codes | Partly: each operation declares its success and error codes | Linter ruleset |
| Paginate large responses | Partly: list operations declare page parameters | Linter ruleset |
| Rate-limit sensitive operations | Partly: a `429` response is declared | Linter ruleset; which operations are "sensitive" stays a judgment |
| Document your API contracts | Yes: descriptions, examples, schemas present | Linter ruleset |
| Make critical operations idempotent | Partly: an idempotency key on unsafe `POST`s | Custom rule; "critical" is judgment |
| Validate every input | Partly: schema constraints exist | Linter checks the schema; the code is the standards agent's |
| Log important requests | No | Existing observability checklist |
| Never trust the client | No | Phase 64's ASVS and API Top 10 text |

- [ ] **A spec linter in build Step 7 and in CI.** Spectral is the established OpenAPI linter: rules
      are YAML, there is a built-in `oas` ruleset, and custom rules are supported
      ([Spectral intro](https://blog.stoplight.io/introducing-spectral)). Run it when the diff
      touches an API surface and a spec exists. It checks design; the checklist's validity line
      does not. Output goes to the Phase 87 evidence line.
- [ ] **Write the ruleset once, project-owned.** The ten rules above as a `.spectral.yaml` that
      `/sparkle:ignite` offers to add. It lives in the project, so it works without Sparkle
      installed (Phase 88's D2 reasons the same way).
- [ ] **Put the missing rules into `context/api-rest-requirements.md`** for the parts no linter can
      read: which operations are sensitive or critical, and server-side validation.
- [ ] **Spec-versus-code drift as a test, not a checklist line.** Replace "matches implementation"
      with the contract test the file already describes (Prism proxy, lines 341-342). Build it
      with Phase 63's contract-testing item rather than twice.
- [ ] **Breaking-change detection between two versions of the spec.** Name the tool in the phase's
      first PR; do not pick one here.
- [ ] **Say what is deliberately out of scope.** GraphQL (Spectral reads OpenAPI and AsyncAPI, so
      GraphQL needs a different tool, to be named separately). Security rules (Phase 64).

**Drift in Sparkle's own docs is a different problem** and stays with Phase 39 (citation
staleness) and Phase 49 (generated reference). This phase is about the APIs of projects Sparkle
builds.

**Open decisions.** D1: Spectral or [OpenLint](https://github.com/openlint). OpenLint is a
community fork of Spectral run as an API Commons effort: a linter for JSON/YAML (OpenAPI 3.2 to
2.0, Arazzo 1.0, AsyncAPI 2.x), plus a normative ruleset specification with a JSON Schema, and a
`ruleset-documentation` ruleset for documentation quality. Read 2026-10-22: Apache-2.0, 11 stars on
the main repo, active that month, so early. Spectral is the default today because it is the
established tool with the larger rule ecosystem (for example the Dutch government's API design
rules linter is built on it). Before choosing, check whether a Spectral ruleset loads unchanged
in OpenLint; if it does, write the ten rules once and the choice stays reversible. Revisit when
OpenLint has a release a project could pin. D2: does a ruleset violation block or advise (Phase
87's D2).

---

## Phase 92 — The sparkle profile: a target on every dimension, and the shape the project has

Added 2026-10-22 (Marc), reshaped the same day after Marc defined the term. **Depends on Phase 87**
(the dimension list, the topology, and the evidence line).

**What "sparkle" means (Marc).** A project sparkles when it meets its desired quality on every
dimension it has chosen. Picture a radar chart (also called a spider or snowflake chart): one
spoke per dimension, a target ring drawn from each dimension's minimum, and the project's actual
shape drawn over it. The dimensions have different units (seconds, percent, counts, yes/no), so
the picture is abstract: each spoke shows how far that dimension is from its own target. The
project sparkles when its shape reaches the ring on every spoke.

**Intent.** After this phase a project can see, in one picture and one list, which dimensions meet
their target, which fall short and by how much, and which have no reading yet. Setting Sparkle up
in an existing repo produces the first picture (the baseline) and the gaps ordered by cost.
Nothing is switched on without asking.

**Rules that keep it honest.** These follow Phase 64's and Phase 87's "no composite score" and
the determinism ladder, and they are the part most likely to be got wrong.

- **The verdict is per spoke, and "sparkles" is all of them.** No average, no total, no single
  number. One failing spoke means the project does not sparkle, however good the rest look. A mean
  would let a strong spoke hide a weak one.
- **The drawn distance is for the eye; the verdict is not drawn.** Each registry entry declares its
  `unit`, its `threshold` and a `direction` (higher or lower is better). A script turns a reading
  into a 0-to-1 distance from target (1 means target met; for lower-is-better it is
  threshold over measured). Yes/no dimensions are 0 or 1. A model does none of this arithmetic.
- **A missing reading is a gap, not a zero.** A dimension with no checker, or whose last reading is
  older than its Phase 90 cadence, is drawn hollow and counts as not sparkling. It cannot be
  waved through; it can only be `n/a` with a reason (Phase 87's D3).
- **Targets are the project's, and lowering one is visible.** A target starts at the registry's
  standard-derived default. Setting it below the default is allowed, is marked as overridden on the
  chart, and shows in the diff for review. Otherwise the cheapest way to sparkle is to set every
  target to zero.
- **Human-attested spokes show who attested** (Phase 87), or stay hollow.

**Reading the chart.** Radar charts get hard to read past about a dozen spokes, and Phase 87 has
52 dimensions in nine families. Draw nine spokes, one per family, where a family's distance is
its weakest dimension (a minimum, not a mean), with a drill-down chart per family listing its own
spokes. Only the dimensions the project chose appear; `n/a` ones are listed with their reasons.

**Today's gap.** `docs/quality-dimensions-coverage.md` did this by hand, once, for Sparkle itself
(52 dimensions, evidence per row), as a table with no target and no picture. `/sparkle:ignite`'s
brownfield flow explores structure and stack but does not ask which dimensions the project already
covers. Phase 87 stores a threshold and a verdict per dimension per phase but nothing shows them
together.

**Constraint: this must replace surface area, not add it.** No new command. The chart is a
rendering of Phase 87's evidence lines, in the trust package and `/sparkle:go`'s status, plus a
step in the brownfield flow built on `templates/sparkle-probe.sh` (which already reads CI config,
lockfiles and test layout). If the Learner Loop (Phase 71) builds a snowflake renderer for its
skill chart (`docs/learner-loop-design.md` § snowflake), share it rather than write a second one.

- [ ] **Add `unit`, `threshold` and `direction` to the Phase 87 registry entry** (or confirm the
      entry's existing `default_standard` can carry them). The evidence line already has
      `measured` and `threshold`.
- [ ] **A renderer script (Tier 0).** Reads the latest evidence line per dimension and writes a
      deterministic SVG plus a text table of the same data. Output is checked in tests against a
      fixture with a known shape, including a hollow spoke and an overridden target.
- [ ] **The sparkle verdict as an exit code.** `0` when every chosen dimension is at target and
      fresh, `1` otherwise, listing the failing spokes. Usable as a CI step (Phase 90) and as the
      project-level counterpart to the per-phase gates. No override flag.
- [ ] **Read existing signals first, for the baseline.** Extend the probe so it records, per
      dimension, what the project already has (a coverage config, a `dependabot.yml`, a lint
      config, an OpenAPI file). A dimension the project already covers is reported as covered,
      never re-proposed.
- [ ] **Order the gaps by cost, not by dimension number.** Same rule the coverage document uses:
      the spokes furthest below target are not necessarily the next to fix.
- [ ] **Say what is deliberately out of scope.** No composite or overall score, no grade, no
      comparison between projects, no ranking. No changes written without a human saying yes.

**Open decisions.** D1: where the latest readings are stored so the chart can be redrawn
(the metadata branch, or only recomputed from CI runs). D2: how stale is too stale; recommendation:
twice the dimension's cadence, set in the registry. D3: may a project sparkle with a `human-attested`
spoke whose attester is its own author (Phase 87's rubber-stamp concern). D4: is "sparkles" shown
anywhere public, such as a README badge, or only inside the project?

---

## Phase 93 — After the PR: a failing check shows in the plan view, with a capped repair

Added 2026-10-22, from assessing Skill Bill, whose last stage watches CI and repairs failing checks.
**Related to Phase 90** (which gives a project CI worth watching) and **Phase 43** (spend cap).

**Intent.** After this phase `/sparkle:go` tells you when the pull request Sparkle opened has
failing checks, and offers the repair through the fix loop Sparkle already has, with a hard cap,
instead of the task simply ending at "PR opened".

**Today's gap, checked 2026-10-22.** A search of `commands/`, `context/`, `agents/` and `scripts/`
for PR check status (`gh pr checks`, check runs, a status rollup) found nothing. Sparkle's last act
on a task is to open the PR; what CI says afterwards is read by a human on GitHub. `gh pr checks
--json` exists (gh 2.86 here) and returns each check's `bucket` as `pass`, `fail`, `pending`,
`skipping` or `cancel`, so the fact is cheap and needs no model.

**Constraint: this must replace surface area, not add it.** No new command, no new agent, no
background watcher (`context/subagent-dispatch.md` forbids polling; the human runs `/sparkle:go`
after pushing, or uses `/loop`). It is one Tier 0 fact on an in-progress task's row in the plan view (restated 2026-10-30,
Phase 97) and a route into the existing Iron Law fix loop.

- [ ] **Report the PR's check state in `/sparkle:go`.** One read-only line: passing, failing (which
      checks), or pending. Read from the PR of the task's branch and shown on the task's row from
      `scripts/scout-ready.sh`, so the fact has one source.
- [ ] **Route a failure into the existing fix loop, capped at three attempts.** Each attempt cites
      the failing check and its log evidence and records a root cause first, under the same
      investigation guard as Steps 6-8. Same cap as every other bounded loop in the build.
- [ ] **Name the block conditions up front.** Stop and tell the human when: the cap is spent; the
      failure is outside the repo (an outage, a missing secret, a runner problem); or the fix would
      need a destructive step. Never force-push or rewrite the PR's history. The block report
      leads with what the human has to do.
- [ ] **Say what is deliberately out of scope.** No merge-conflict repair. No autonomous polling.
      No repair of a check that failed before the PR existed.

**Open decisions.** D1: where the repair re-enters the fix loop (at the Step 7 fix, or a step of its own).
D2: do CI attempts count against the Phase 43 budget (recommendation: yes, same ledger).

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

- [ ] **Sweep first.** Check the claims in `README.md`, `docs/user-guide.md`,
      `docs/technical-guide.md` and the new guide against disk (commands, counts, versions,
      behaviours). Record the drift rate and the classes here, as Phase 39 did. The sweep picks
      which of the next items are worth building.
- [ ] **Generate a copy rather than check it.** The command table in `CLAUDE.md` and `README.md`
      comes from frontmatter through Phase 49's generator; typed counts come from a script's
      output. The ROADMAP already tracks removing the table's duplication; do it once.
- [ ] **Version-stamp check.** A doc that says "covers X.Y.Z" must equal `plugin.json` when a
      version is released. This turns the stored preference "a major bump gets a full docs pass"
      into a failing check instead of a memory.
- [ ] **Reuse Phase 39 for citations.** Run its staleness check over `docs/` as well as
      `ROADMAP.md`; do not build a second one.
- [ ] **Spike: run `agnix` over this repo.** It is a linter for agent configuration files
      (`CLAUDE.md`, `AGENTS.md`, `SKILL.md`, hooks, MCP configs); Skill Bill ships an `.agnix.toml`.
      Reported rule counts vary from about 150 to 700 across versions, so pin one. Count what it
      flags in `commands/`, `agents/`, `hooks/` and `CLAUDE.md`, sort the flags into real problems
      and conflicts with Sparkle's own conventions, then decide adopt or skip. Do not adopt on
      the strength of its description.
- [ ] **Say what is deliberately out of scope.** Prose quality (Phases 26 and 44 own that). The
      docs of projects Sparkle builds (Phase 87).

**Open decisions.** D1: does the check run in `.github/workflows/tests.yml`, or only in
`/sparkle:doctor`. D2: who fixes a flagged claim, the author of the change that made it stale or
a periodic sweep.

---

## Phase 96 — Run the build orchestrator once, on a Level 1 `--full` task (E1a)

Added 2026-10-28. The E1a run is done (third attempt, 9.3.5; result in
`docs/orchestrator-cost-findings.md`): the orchestrator took 14.9% of the run and 11 turns, under
both thresholds. What is left is what the run left open.

**What is known, and how well.**

- One Level 1, single-phase run of `/sparkle:task --full` reached `build.phase-gate` with every
  worker dispatched except batch-test and documentation. One run is +/-25-35% noise.
- It cannot answer whether batch-test finds anything the TDD agent misses (design risk R4):
  batch-test was never dispatched, and the ledger still recorded `batch_green`. Commit-guard C6
  does not require batch-test.
- `metrics.py` reports 2 dispatches for each worker the orchestrator dispatched (9 in all
  against 5 real ones). `subagents` and the per-dispatch records are right; the dispatch counts
  are not.

- [ ] **Make the worker-dispatch record per phase, not per item.** The 9.3.5 record
      (`sparkle-dispatches.log`, commit-guard C6) shows each worker ran at least once for the
      item. On a multi-phase task a later phase could still skip a worker. Needs a per-phase
      boundary the model cannot move (for example, the commit that opens the phase).
- [ ] **Decide whether to drop the fold phase** (design Phase C). The rule says the fold buys
      little; this is a decision for Marc, not a measurement.
- [ ] **Fix `metrics.py`'s dispatch count** so a nested worker is counted once.
- [ ] **Decide whether C6 should also require batch-test, and how a skipped batch is recorded.**

---

## Phase 98 — A home for acceptance criteria: Sparkle's definition of done

Added 2026-10-29 (Marc), from Phase 89's review. Acceptance criteria are the core of what Sparkle
offers: a definition of done that a user can observe and a test can check. They should not end up as
one more field on Scout's graph. **Restated 2026-10-30:** this phase no longer gates a deletion.
`/sparkle:plan` is renamed `/sparkle:spec` (Phase 101) and the Spec Writer keeps writing the
criteria there, so nothing waits. What is left is the question of where the criteria live.

**Why it needs its own home.** Three things in Sparkle each say what "done" means, and each was
built separately:

- **Acceptance criteria**, written per task by the Spec Writer inside `/sparkle:plan`, to the
  standard in `context/acceptance-criteria-requirements.md`, with prefixes from
  `taxonomy://AC_PREFIX` and checked by `scripts/taxonomy-lint.sh`.
- **Quality dimensions** (Phase 87's registry, Phase 92's profile): a target per dimension per
  project, and evidence per phase of what was measured or why not.
- **The Story Complete universe**: rules, scenes and stories that `scripts/spec-gate.sh`
  validates (Phase 18a), and that Test Continuity (Phase 18b) would link tests to.

A task's criteria today live and die with the task file. A dimension target lives with the
project. A universe node lives with the domain. "Done" for one task is some of each, and nothing
connects them.

- [ ] **Map what exists.** For each of the three, where it is written, who writes it, what reads
      it, and what checks it. Note where they already overlap (an `NFR-` criterion and a quality
      dimension can say the same thing).
- [ ] **Decide the home, as a design record.** Candidates to weigh, none chosen yet: criteria as
      their own file per feature that tasks link to; criteria as nodes in the Story Complete
      universe; criteria split by kind, with behaviour in the universe and quality in the
      dimension registry. Record the choice in `docs/` with the reasons, the way
      `docs/story-complete-integration-design.md` records Seam 2.
- [ ] **Keep it working without Story Complete.** Story Complete is opt-in (`universe_path` in
      `sparkle-config.md`), so the home must work in a project that has no universe.
- [ ] **Point the writer and the checks at the new home.** `/sparkle:spec` (Phase 101) and the
      taxonomy lint that checks the criteria write to and read from wherever the decision above
      puts them.
- [ ] **Say what is deliberately out of scope.** No composite "done" score (Phase 87 and 92's
      rule). No change to how a test proves a criterion; that is Phase 18b.

**Relationship to open phases.** Phase 101's `/sparkle:spec` writes into whatever home this phase picks. Shares ground with
Phase 87 (dimensions), Phase 92 (profile), Phase 18 (the universe and Test Continuity) and Phase
22 (grounding what "it worked" means). Settle it before Phase 87's registry fixes its entry
shape, or the two will each define "done" separately.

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

**Relationship to open phases.** Feeds Phase 89: Scout is the map's first reader, and its
calibration item gets cheaper runs to measure. Phase 30 (C4 as the SDLC spine) and Phase 41
(schedule by locality) both need to know which C4 construct a task touches; the map can answer
that from file paths. Phase 30 has been restated against the plan flow and Scout's routes (above). Phase 53 (Agentic Archaeology) is meant to work on day
one in a new repo, and a map built at ignite is something it could start from.

---

## Phase 100 — Scout justifies the steps a task skips; "fast" and "full" go away

Added 2026-10-30 (Marc). Today Scout gives each task one of two fixed routes. `fast` (at most 3
files, no open design question) runs `/sparkle:task`: one TDD agent, one affected-test run, a
commit. `full` runs plan, design, build, reflect and ship. Marc's position, recorded so it is not
re-argued: tasks differ in more than one way, so two fixed routes are an oversimplification of
project plan patterns, and Sparkle should not prescribe them.

**Restated 2026-10-30 (Marc), with Phase 101.** The steps a task can keep or drop are the four
stages (`spec`, `build`, `verify`, `close`) plus `design`, and, inside build, the quality steps
named below. Where this phase says plan, reflect or ship, read spec, the capture inside build,
and close.

**Intent.** After this phase every task starts from the full set of steps, and Scout decides which
ones that task does not need and says why, in the graph the human approves. A step Scout cannot
justify dropping stays in. The steps that prove the work (tests first, the verifier, standards, the
adversarial verifier) are the default for every implementation; dropping one is a stated exception
the human approves, not a side effect of a route.

**First slice shipped (13.0.0).** Each task in Scout's graph carries `steps` and `dropped` (a
reason for every step it drops), the closed set of steps lives in `taxonomy://SCOUT_TASK_FIELDS`,
`scripts/scout-graph-check.sh` gates it (G11-G16), and the approval table shows a dropped quality
step in its own marked row. `route` is still in the graph, derived from `steps` and checked
against them (G16), because `/sparkle:task` reads it.

**Second slice shipped (14.0.0).** `/sparkle:task`'s fast path dispatches the build's own
verifier, standards and adversarial agents (plus the TDD agent) for every quality step its task
keeps (`context/task-quality-steps.md`), and `scripts/commit-guard.sh` C6 refuses a fast task's
commit when a kept step has no recorded dispatch.

**Third slice shipped (15.0.0).** The `route` field, `SCOUT_ROUTES` and G16 are gone, and "fast" and
"full" are no longer names for kinds of task. `/sparkle:task`, `/sparkle:spec`, `/sparkle:go` and
the plan view read `steps` / `dropped`: a task that keeps `spec` starts at `/sparkle:spec`, one that
drops it at `/sparkle:task`. `scripts/scout-ready.sh`'s third column now says `spec` or `task`.
`/sparkle:task --full` stays, as a flag. What is left:

- [ ] **Read the approved graph, not a copy of it, when the graph is not on the task branch.** C6
      prefers the task's graph entry when the feature file is in the checked commit's tree, and
      otherwise reads the `dropped:` line `/sparkle:task` copied into the task file, which the
      model wrote. A graph still waiting on the admin PR is therefore the one case where a quality
      step can be waived by editing the task file (with a reason, but not an approved one).
- [ ] **Finish the vocabulary in the benchmark.** `benchmark/README.md`, `benchmark/baselines/README.md`,
      `benchmark/harness.py` comments and the Hello World fixture's `CLAUDE.md` and `product.md` still
      say "one fast task" and "full-route". They are prose, nothing parses them, and they were left
      alone because the benchmark and the fixture have their own baselines. Rename them with the
      next change that re-runs the benchmark.
- [ ] **Give a small request a one-task graph, written silently (D4).** The schema holds it
      already (`dropped: []`); `/sparkle:task`'s front door does not write it yet.
- [ ] **Say what is deliberately out of scope.** No fixed catalogue of plan patterns: Scout derives
      the steps from the task, it does not pick from a menu.

**Decided 2026-10-30 (Marc).** D1: a closed set the linter knows (like
`context/canonical-taxonomy.md`): `spec`, `design`, `build`, `verify`, `close`, plus build's
quality steps (tests first, verifier, standards, adversarial). D2: Phase 98 does not gate this
phase any more; the Spec Writer stays under `/sparkle:spec`.

**Decided 2026-10-31 (Marc).** D3: the same human gate that approves the graph also approves
dropping a quality step. A dropped quality step is shown in its own clearly marked row in the table
the human approves, so it cannot be approved by accident. D4: a small request with no graph gets a
one-task graph written silently, carrying the full step list. Nothing special-cases "no graph", and
the human still sees the steps.

---

## Phase 101 — Four stages: spec, build, verify, close

Added 2026-10-30 (Marc), from asking what `/sparkle:plan`, `/sparkle:verify`, `/sparkle:reflect` and
`/sparkle:ship` each do once Scout owns the planning.

**Intent.** After this phase a user moves through four stages and each command's name says what it
does. `spec` writes the acceptance criteria. `build` proves the code works as it is written.
`verify` runs the finished thing the way a user would. `close` marks the task done and opens
the PR. Learning stops being a stage someone has to remember to run: it happens as a side effect of
the others. The five-lane vocabulary (`spec -> build -> verify -> learn -> land`) came from the
workflow graph that Phase 97 deleted, so this finishes what 97 started.

**Why these four.** Checked 2026-10-30 against the commands on disk.

| Stage | Command | What it does | What changed |
|---|---|---|---|
| **spec** | `/sparkle:spec` (was `plan`) | The Spec Writer drafts the acceptance criteria, the taxonomy lint checks them (retrying twice), a human approves. | Everything that split work or sized it is Scout's. The `--taxonomy` check runs at the end of spec instead of as a separate verify mode. |
| **build** | `/sparkle:build` | Unchanged. Tests first, batch tests, the Step 7 test/build/lint pass, standards, adversarial, human approval. | Nothing. All code verification stays here, as the code is written. |
| **verify** | `/sparkle:verify` | Runs the finished thing the way a user would: a browser for a web app, the real command for a CLI, a real request for an API. A default stage, not advisory. | The standalone lint/type/test mode repeats build's Step 7, so it goes. Verify gains a required place in every task's step list. |
| **close** | `/sparkle:close` (was `ship`) | Writes the close-out document the plan view reads as "done", promotes learned rules, opens the PR. | Worktree and orphan cleanup run on their own at the end. |

**Verify is required, and adapts (Marc, 2026-10-30).** Today `verify.md` says the e2e walk is
"advisory, not a hard gate" and ship proceeds regardless, and the walk needs an e2e config and a
running app, so many tasks skip it. That was how it was built, not a decision. After this phase
verify is in every task's step list. It adapts to the project: a web app gets the browser walk,
and a CLI, library or API gets its real entry point run the way a user would. A task can drop it
only the way Phase 100 lets Scout drop any step, with a one-line reason the human approves (a
docs-only change, say). Close proceeds when verify ran or has an approved reason for being dropped.

**Learn, folded in.** `/sparkle:reflect` is a separate Opus agent that is only recommended, so it
runs when someone remembers, after the details have gone cold. Its inputs already exist while the
work runs: the fix-loop logs, the trust ledger blocks, and the estimate against what happened
(`scripts/closeout-usage.sh`). So a short capture is written automatically from those, and it is
what Phase 89's scouting reports are made from. Turning the capture into learned rules happens at
close (Phase 88's checkable-or-judgment sort, Phase 71's learner log and Phase 72's consolidation
all attach there).

- [ ] **Put `verify` in the step list (waits on Phase 100).** Done so far: the non-web
      entry-point run, `technology.md`'s `### Running` subsection (D1), verify shown on both
      routes, and close's gate (a verify report that is not FAIL, or a human-written
      `**Verify dropped**: <reason>` line in the task file). Left: add `verify` to every task's
      step list once Phase 100 builds the list, make the dropped step's reason replace the interim
      line, and delete that line from `phase-gates.md`'s close gate.
- [ ] **Run the Hello World check and re-record its baselines.** Run
      `bash scripts/hello-world-check.sh` (it drives a real `claude` session). Then re-record the
      Hello World baselines in `benchmark/baselines/`: they were recorded with `reflect` in the
      sequence (`task -> reflect -> ship`), and the sequence is now `task -> verify -> close`, so
      their numbers are not comparable to a new run. Also run the full `bash tests/run.sh` once
      (hours on Windows) now that the docs pass and bump have landed.
- [ ] **Say what is deliberately out of scope.** No change to build's internals. No composite
      "done" score. Scout does not write acceptance criteria. No change to where criteria are
      stored (Phase 98).

**Done so far (released in 12.0.0, see CHANGELOG).** The automatic capture is written as
verify's last step (`context/verify/capture.md`, `scripts/capture-facts.sh`), to
`.sparkle/reflection/<slug>-capture.md`. `/sparkle:close`'s gate requires it, close takes its
learned rules and structural observations from it (and from a reflection too, when
`/sparkle:reflect` was run), and `scripts/scout-ready.sh` shows `verify` as a task's next step until
it exists. `/sparkle:reflect`'s own gate (the build is finished) is unchanged, since reflect stays
as the optional deeper look. `/sparkle:verify` is one job: the
browser walk. The default code mode (`context/verify/code-verification.md`) and `--taxonomy` are
gone, `verify e2e` prints a notice and runs the walk, and Phase 40's hooks now name build's Step 7.
`/sparkle:plan` is renamed
`/sparkle:spec` with a redirect stub, and `/sparkle:ship` is renamed `/sparkle:close` the same
way (`commands/ship.md` is the stub, `context/ship/` is `context/close/`). The stage-to-command
mappings (the `learn.*` and `land.*` ids, the lane table) are gone from live files, and the plan
view's step column says `close`. Worktree and orphan cleanup run on their own as the last step
of close; the orphaned-files gate stays ahead of the push, because it protects work a push or a
removal would lose. `/sparkle:cleanup` (Phase 79) is not built yet and stays the rare manual
command for orphans. `commands/spec.md` did not shrink: Steps 4-6 (test strategy,
Implementation Roadmap, new-source-file list) are what `/sparkle:build`, `commit-guard.sh`,
`phase-approval-check.sh` and `task-phases.awk` read, so cutting them changes build's input, which
this phase rules out. Moving them into build is a separate decision. The taxonomy lint now runs
twice: before the human sees the draft (where the Spec Writer retry loop belongs) and over the whole
file before commit (new Step 6). The docs pass and the major bump to 12.0.0 are done: README,
`CLAUDE.md`, the user, technical and Sparkle-and-Story-Complete guides and the `CLAUDE.md`
template follow the four stages, and the end-of-build and end-of-task `Next likely:` lines now
point at `/sparkle:verify`, not `/sparkle:reflect`.

**Decided (Marc, 2026-10-30).** Four stages, with learn folded into the others. The standalone
code check is retired. The first command is `/sparkle:spec`. `/sparkle:verify-e2e` is not
created. `/sparkle:cleanup` stays as a small manual command. The last command is `/sparkle:close`
(first named `land`; Marc changed it the same day because the command writes the close-out
document and never merges, which `land` implies), so a stage and its command share a name and the
mapping between them can go. `/sparkle:reflect`
stays as an optional deeper look. Verify is a required stage that adapts to the project, and the
capture runs at the end of it.

**D1, decided (Marc, 2026-10-30): the entry point lives in `technology.md`.** Add a
`### Running` subsection to `templates/technology-template.md` § Development Commands, beside
Linting, Type Checking and Building: how a user starts or calls the project (a CLI invocation, an
API start command with a sample request). It follows build Step 7's pattern. A command recorded
there is the one that runs. If the subsection is still at its placeholder, verify discovers one
from `package.json` (`bin`, `scripts.start`), `pyproject.toml` scripts, a `Makefile` or the
project's main file, and says what it found before it runs it. `/sparkle:ignite` fills the
subsection in once, so there is no per-task work. Scout does not carry an entry point per task,
and `sparkle-config.md` does not get a `verify_command` key.

**Relationship to open phases.** Phase 89's `/sparkle:plan` deletion becomes this phase's rename.
Phase 98 decides where criteria live and no longer gates anything. Phase 100's step list uses these
stage names. Phase 79 loses `verify-e2e` and narrows `cleanup`, and both phases edit the README and
`CLAUDE.md` command tables and `verify.md`, so land this one first and rebase 79. Phases 66, 71, 72
and 88 attach to the capture and to close. Phase 55's "verify to spec" channel gets simpler, since
verify is one thing now. Phase 22's observability loop belongs after close, not in reflect.

---

## Open questions

Carried from `.untracked/sparkle-determinism-design-2026-08-05.md`; each blocks a specific item above.

- [ ] **Does the graph carry enough to answer "Independent"?** Node-set intersection assumes tasks declare their nodes up front. Needs a re-check at phase boundaries if nodes are discovered mid-build. *(Blocks § Blocked — NFR INVEST criteria.)*
- [ ] **What is the "Small" threshold and who sets it?** Blast radius gives a number; the cut-off is policy. Config key, or derived from telemetry once Phases 15 and 17 land. *(Blocks § Blocked — NFR INVEST criteria.)*
- [ ] **C4's cost on large suites.** Cheap for unit tests, expensive if a fix touches an integration suite. *(Blocks Phase 2 (deterministic guardrails) scoping.)*

---

## Dropped — recorded so they are not re-derived

Not done, not scheduled, and deliberately so. Each was a real finding whose motivation was later
removed; the reasoning is kept because the alternative is someone re-discovering the item and
re-arguing it from scratch.

### Phase 89's model sweep and what hung off it (2026-10-30)

**Dropped 2026-10-30 (Marc).** Scout reads the real files a task touches, so it has far more to
choose a model and effort from than the request text did. Picking the rule by running test tasks
on different models would need a score for quality, and quality is not something a number can
judge. Scoring on cost alone ends at Haiku. That is the trap the complexity levels were, and the
sweep would have rebuilt it one step later. The model rule is a written design instead (Phase 89).

- ~~Price Scout against what it saves~~ — Scout runs on demand now, so it does not tax every
  request. It still scales down: a one-file request gets a one-file Scout.
- ~~Build two fixtures for the sweep (a multi-file feature and a known-hard task)~~ — nothing reads
  them. Phase 14's Hello World baseline stays as a regression check.
- ~~Run the sweep (Sonnet 5.5 at `medium` and `high`, Opus 5.5 at `low` and `medium`)~~ and settle
  Opus-at-low against Sonnet-at-high, the Sonnet-then-Opus cascade, and the `fast` route's
  3-file threshold. The cascade question goes with the model map. The threshold goes with Phase
  100, which removes the two routes.
- ~~Phase 21's effort-sweep items~~ (introduce `xhigh` for the build agents, sweep downward on the
  rest, reserve `max`) — the `xhigh` question is answered in the model-map design instead. Its two
  constraints (Haiku 5.5 takes `effort`; the C4 and UAT agents carry their own frontmatter) are now
  facts in `context/model-selection-strategy.md`, not constraints on anything.
- ~~Calibrate the estimate after the first ten tasks~~ — replaced by scouting reports, which learn
  from every miss (Phase 89).
- ~~Re-measure a task before it starts (D7)~~ — not required. `scripts/scout-graph-check.sh
  --drift` (9.4.0) stays in the script, unwired.
- ~~Phase 27 sharing the sweep's cost-per-finished-task measure~~ — Phase 27 measures turns
  removed, which does not depend on the sweep.


### The test-presence check and its dependents (was 16b / 16d)

**Both items below described work on the guard's file-classification and test-presence check.** That check ("C2") was removed entirely on 2026-08-08 (Marc's decision — see the note at the top of `scripts/commit-guard.sh`): Sparkle trusts the TDD mandate and `docs/quality-engineering-strategy.md` for test coverage instead of a script classifying files. There is no `SRC_RE`, no file classification, and no `--test-optional` string left to fix — the usage string was corrected as part of the same rewrite. Left here, struck through in spirit, so a reader doesn't wonder where this work went:

- ~~Extend `SRC_RE` beyond its 12 extensions~~ — moot, `SRC_RE` no longer exists.
- ~~`SRC_RE` matched case-sensitively~~ — moot, same reason.
- ~~Decide the default for unrecognized extensions~~ — moot, same reason.
- ~~Fix the stale `--test-optional` usage string~~ — done, as a side effect of the same rewrite that removed the check it referred to.

### Test-weakening as a `commit-guard.sh` check (was 17a)

**Flagged 2026-08-08, not decided.** This item was framed entirely as defense-in-depth for C2: *"C2 asks 'were tests added?'; [this] asks 'were tests weakened?' ... a phase can ... pass C2 cleanly by touching any test file."* C2 is gone, so there is no invariant left to cheaply attack this way — a phase can already delete assertions or add skips freely, same as it can already commit zero tests. Whether **test-weakening is worth catching on its own merits** (independent of ever having defended C2) is an open question for whoever owns the quality engineering strategy now, not something to build on the momentum of a check that no longer exists. Left here, not built, not scheduled:

- The underlying guardrail — **deleted tests, added skips/ignores, always-pass assertions, net-negative assertion delta** — is still fully computable from a diff, with exact `file:line`, if it's ever wanted.
- If built, it inherits the no-override convention regardless — a check either fails closed or doesn't exist; there's no middle "advisory C-something" that undermines the pattern the rest of the guard sets.

### The context-line preamble collapse (was 4a, item 4)

Superseded 2026-08-06 by Phase 7, which deletes the whole duplicated prologue (1,552 lines, not
just the three-line context-line instruction) by routing commands through `entry.*`. Doing both
is the same work twice.

### LangGraph (or any agent framework) as Sparkle's runtime

Considered 2026-10-22 (Marc asked how LangGraph would best be used). **Not scheduled as the
engine.** Sparkle's graph nodes are Claude Code commands and subagents. A LangGraph node would
have to shell out to `claude -p`, so LangGraph would be a state machine wrapped around Claude Code,
which is what Sparkle's workflow graph, its ledger and `scripts/workflow-position.sh` were
until Phase 97 removed them. Adopting it means a Python runtime dependency and a second copy of the graph to keep in
step with the first, for a property Sparkle chose to drop: LangGraph resumes from a saved checkpoint
and re-runs the interrupted node, so its [docs](https://docs.langchain.com/oss/python/langgraph/durable-execution)
tell authors to make nodes deterministic and idempotent; Sparkle's ledger resumed by re-entering
the node with an `entered` and no `completed` entry, under the same rule, before Phase 97 removed it.

**What would change the answer:** the Phase 34 port, if Sparkle ever has to run headless outside
Claude Code. At that point, compiling Scout's task graph (`tasks:` in the roadmap feature file) into a host's
graph engine is a reasonable spike, and it also tests whether that schema is host-neutral. Not before.

**Where LangGraph does earn a place:** as a test subject for Phase 87's AI-specific dimensions
(see that phase), because projects built with it are the ones those checks have to judge.

### Skill Bill — what was assessed and not taken

Assessed 2026-10-22 (Marc asked for every insight). [Skill Bill](https://github.com/Sermilion/SkillBill)
is a governed pipeline for coding agents (Claude Code, Codex, Cursor, Junie): intake, plan, then per
subtask implement, audit against the acceptance criteria, review, quality gate, history, commit;
then QA, PR and a CI monitor. MIT, Kotlin runtime, pre-1.0, 45 stars when read. It is a close
comparable to Sparkle, and it converges on the same shape: fresh context and one commit
per subtask, bounded review-and-fix rounds, model and effort per phase.

**Taken:** the post-PR CI loop (Phase 93); CI parity in the verifier (Phase 90); a line per
acceptance criterion and per-finding human verdicts (Phase 77); a labelled-findings eval (Phase 68);
model-keyed prompt supplements (Phase 89); manifest routing and a one-fallback validator for the
registry (Phase 87); an `agnix` spike (Phase 94).

**Not taken, with the reason:**

- *A local database as the source of run state.* Sparkle's ledger is committed markdown, which a
  teammate can read and review and which moves between machines with the branch.
- *Resume across agents (a run started in Claude, finished in Codex).* This is Phase 34's port, and
  the ledger being plain text keeps it possible. Not before there is a second host.
- *One `/skill-bill` entry with `phase:` and `operation:` forms.* Sparkle's `/sparkle:go` is the
  front door already; Phase 79 deliberately goes the other way on subcommands.
- *Confirmation tokens (`confirm:<token>`) for mutating operations.* A token printed in a tool
  result is visible to the model, so it can repeat it; it does not show that a human answered.
- *A desktop app, tray, IDE extensions and a cross-repository dashboard.* Surface Sparkle does not
  have the adoption to justify.
- *Anonymous telemetry to a relay.* Sparkle's telemetry stays local (Phase 17). Sending anything
  off the machine is a separate decision, and Skill Bill's per-field privacy document is the bar.
- *Nine stack-specific review packs and mobile device QA.* Maintenance Sparkle cannot carry; the
  routing idea was taken for Phase 87, the packs were not.
- *Generating each host's skill files from one source.* Phase 34 and Phase 49 already own the idea.

### Wardley Mapping

Recommended DEFER 2026-08-09, with the reasoning kept so the question isn't re-raised without new
evidence. The judgment Wardley's evolution axis formalizes — genesis / custom-built / product /
commodity, i.e. build vs. buy — is already made, qualitatively, by the spike system's **ADOPT /
BORROW / TRAP / DEFER** verdicts (`agents/research-synthesis-agent.md:30-37`, evidence-gated per
`:39-41`). Adding a third mapping notation on top of C4 (structure) and the glossary (vocabulary)
needs a concrete recurring question the spike system can't already answer, not a hypothetical one.

### Unattended-mode hardening for `/sparkle:auto-build` (was § Blocked)

**Dropped 2026-09-03: the command they constrain was removed in 5.0.0** (Phase 52, PR1), along
with its three agents. All four items below propose work *on* that command — gating its fourth
tier, adding an anomaly circuit breaker, adding a checkpoint mode, and moving its single
pre-flight human touchpoint — so none of them is buildable as written. They are kept here, not
deleted, because they are the reason the command was cut and would be the starting spec for any
rebuilt unattended mode. Phase 52's standing condition on such a rebuild already names the two
gates the first two items describe; that condition is the live item, this list is its evidence.

**The circuit-breaker item was checked for relocation before dropping, and stays here.** Its
thesis — nothing pauses an in-progress run when a phase's actual diff looks anomalous against
the phase plan — is close enough to Phase 43 to be worth the check, and Phase 43 answers it
directly: that phase is a *spend* circuit breaker with "different axis, different trigger
condition, no shared machinery with the blocked item beyond both being circuit breakers in the
Lens 2 §5 sense." A blast-radius check is still an unbuilt gap; it is just not Phase 43's, and
filing it there would have merged two different triggers under one name.

*File references below (`commands/auto-build.md`, `auto-build-orchestrator-agent.md`) point at
files v5.0.0 deleted. They are line-accurate against the code as it stood when the findings were
made; read them there via `git show v4.26.2:<path>`.*

**Original note, 2026-08-08 (Marc).** The default operating assumption going forward is a **human
in the loop**, not unattended autonomy — "we can always do [the nobody's-watching case] later."
These items apply specifically to the no-human-until-the-end mode and are real, but they are not
being built. `docs/guiding-principles.md` Lens 2 §7 is unaffected — the principle still states
what *should* be true of an unattended run; this note only says Sparkle isn't building toward it.

- ~~**Gate `/sparkle:auto-build`'s fourth tier behind the benchmark it's missing.**~~ Phase 27 (subagent roster audit) already records the tier as *"projected, not yet benchmarked"* and as the run where *"no human sees it until the end."* Until Phase 5/13a produce that measurement, default `auto-build` to a mode with a checkpoint between phases rather than none — the inverse of shipping an unproven capability as the autonomous flagship with no human checkpoint mid-run.
- ~~**Add an anomaly circuit breaker to unattended `auto-build` runs.**~~ Checked `auto-build-orchestrator-agent.md` and `context/phase-gates.md` for any blast-radius/diff-size check — none exists. Combined with the earlier finding that "no human sees it until the end" is by design, nothing would pause an in-progress run early if a phase's actual diff looked anomalous (far more files touched or deleted than the phase plan implied).

**Fourth pass, 2026-08-08 — assessed against `docs/guiding-principles.md` Lens 2 §7 (human-in-the-loop cadence), added that pass:**

- ~~**No checkpoint mode exists at all — the gap is the option, not the default.**~~ `commands/auto-build.md:3` — `argument-hint: <slug> [--offline] [--fresh]`, no flag to opt into a per-phase pause. `auto-build-orchestrator-agent.md` Step 3 states the design outright: *"No human pause between phases."* This sharpens the second-pass item above ("default auto-build to a mode with a checkpoint between phases rather than none") — there is currently nothing to default *to*; the mode itself doesn't exist yet.
- ~~**The one proactive human touchpoint fires before the run goes autonomous, never during.**~~ `auto-build-orchestrator-agent.md:188` names Step 2 (the pre-flight plan scan) *"the one human touch-point"* — and it only catches contradictions in the plan, not anything discovered while building. After that, Step 3 is explicit: *"No human pause between phases."*
- ~~**A halt with fixable Critical/Important findings burns its full retry budget before reaching a human, regardless of severity.**~~ `auto-build-orchestrator-agent.md:284–299` (Step 3.3, Halt Trigger 2): the phase-review gate always spends 3 remediation attempts before escalating — a credential leak found on remediation attempt 1 gets the identical three-strikes treatment as a formatting nit. This is the same defect the third pass already named for `build-code-reviewer-agent.md:955-964`, recurring one layer up: the phase-review gate had the identical non-severity-aware retry-before-escalate shape, so fixing the inner agent alone wouldn't have closed it at the orchestration layer.
- ~~**Final review reaches the human only after the entire run is over.**~~ `auto-build-orchestrator-agent.md:352-353`: Critical/Important findings from the whole-branch review were *"surfaced to the human in the return... they do NOT trigger further autonomous building (the run has ended)."* Consistent with the already-flagged missing anomaly circuit breaker — cadence was zero until full completion in every mode that existed, which is the terminal case Lens 2 §7 names directly.

These four are one finding at two altitudes, not four independent ones: **the checkpoint mode itself needs building** (item 1) **and severity needs a lane that bypasses it once built** (items 2–4) — sequence accordingly, checkpoint mode first, if a rebuild is ever scheduled.

### `base-standards-template.md`'s comment-style prose — rewrite in Marc's voice (was § Blocked)

**Dropped 2026-09-09: the file it targets was deleted wholesale** (Marc's call — see
**Phase 69 — `/sparkle:ignite` produces disposable documentation** and `CHANGELOG.md`). The
item was blocked on Marc supplying a voice sample to rewrite the `## Comments` section
against; there is no longer a section to rewrite. `templates/base-standards-template.md` was
scaffolded into every project at `priority: high` / `globs: ["**/*"]` and its content is
current-model no-ops ("meaningful variable names", "handle every exception", "parameterized
queries" in a Markdown/Bash repo) — deleting it removed the scaffold, not just the voice
mismatch. If the WHY-not-WHAT comment policy in that block is worth keeping, it is
plugin-wide agent-facing prose craft (**Phase 26** / **Phase 44**), not a per-project file —
the substance is recorded here so that call is made deliberately rather than by rediscovery.

---

## Deferred

- **A one-off `domain-modelling-analysis` run against Sparkle itself.** Distinct from Phase 28 (domain health at version boundaries), which builds the capability *into* the plugin for consumer projects — this is pointing the standalone skill at this repo. At 190 files, the open question a futures pass cannot answer is how much of the 62 context files and 40 agent prompts say the same thing in different words. Worth running once Phase 16 and 4a have settled, so it reads the shape you intend to keep, and worth sequencing near Phase 27 (subagent roster audit), which asks the same question about the agent roster from the cost side.
- **Whether `1.0.0` should be the last squashed commit.** The entire repo is one commit, so `git blame` returns the same answer for all 190 files and every "why is this line here?" has to be answered from prose. The `commit-guard.sh` regex incident survives only because someone wrote a four-line comment; nothing else about it is recoverable. Not worth rewriting history over — worth deciding going forward.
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
(two Phase 19s, two Phase 20s). Numbers are now positions in the queue. **This table always maps
straight to the current numbers — update these rows in place on the next resequence rather than
adding a parallel table**, so a reader never has to chain through more than one lookup to land on
what a reference means today. This table exists so references in `CHANGELOG.md`, git history,
PRs, and `docs/` still resolve.

| Old | New |
|---|---|
| 0.5 (prose contradictions) | 26 — Prose polish |
| 1 (model tiering) | 3 — Register the agents and bound their tools |
| 2 (effort levels) | 21 — Effort sweep and cache measurement |
| 3 (Opus 5 behaviors) | 23 — Behavioral prompt edits |
| 4a (lossless tokens) | 11 — Cut context weight |
| 4b (lossy tokens) | 21 — Effort sweep and cache measurement |
| 5 (prove it works) | 15 — Prove it works |
| 6 (large-codebase) | 17 — Telemetry · 33 — Large-codebase remainder |
| 6b (context engineering) | 11 — Cut context weight |
| 7 (agent descriptions) | 28 — Agent descriptions |
| 7b (copy quality) | 4 — Broken paths and stale references · 26 — Prose polish |
| 8 (Story Complete) | 18 — Seam 2 · 19 — Seams 1 and 4 |
| 9 (taxonomy linter) | 8 — The taxonomy linter as code |
| 10 (INVEST/SPIDR) | Blocked — NFR INVEST criteria |
| 11a (characterization) | 2 — Deterministic guardrails |
| 11b (fix loop) | 9 — The Iron Law fix loop |
| 12a (glossary teeth) | 16 — Glossary teeth |
| 12b (glossary invariant) | 35 — Glossary adherence as a graph invariant |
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
| 17g (reversibility) | 31 — Reversibility decay |
| 18a / 18b / 18c / 18d | 6 / 7 / 20 / 24 — Workflow graph I–IV |
| 19 (file naming) | 1 — Canonical memory-bank file names *(shipped 2026-08-11; see `CHANGELOG.md`)* |
| 19 (agent security) | 2 — Deterministic guardrails · 3 — Register the agents · 4 · 23 · Blocked |
| 20 (C4 / DDD / Structurizr) | 30 — C4 as the SDLC spine (progressive artifacts + Structurizr spike) |
| 20 (NFR quality) | 64 — NFR quality dimensions as checkable rules |
| 21 (mutation testing) | 25 — Mutation check in `build-tdd-agent` |
| 22 (vendor neutrality) | 34 — Vendor neutrality |
