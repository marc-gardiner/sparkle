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
judgment by deliberate choice in `context/batched-context-loading.md`.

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
| **11** | Cut context weight | **Lossless half shipped 2026-08-16/17/18.** `CLAUDE-template.md` cut 631→93 lines, box art deleted, the four >1,000-line files split, `output-token-discipline.md` wired to its 13 targets, section-scoped reads given to every bare `branch-routing.md`/`discovery.md`/`git-operations.md` load point (the exposure re-ranking's own methodology found two more the first pass missed), the Opus 5 cacheable-prefix floor audited (no actionable gap — already stable-prefix-first everywhere it applies), and `/sparkle:doctor` gained a real context-rightsizing check (C13). Open: the two bigger monolith-file refactors and the single-rule judgment test (blocked on Phase 14/15's eval gate). The lossy half is Phase 21. |
| **12** | Permission posture | **Shipped 2026-08-17.** ~365 lines of context removed (`dev-tool-permissions.md` deleted), and the allow list was never a safety boundary — `/sparkle:init` now writes only the 7-entry deny list and asks about `defaultMode` instead. The `Bash(bash -c *)` deletion rode along, since it was one of the removed allow entries. |
| **13** | Test the shipped executable surface | **Shipped 2026-08-18** (the shell/Python surface named by this phase; the separate `evals/` wiring-smoke item is still open). `claude_transcript_to_md.py` (505 lines, 45 pytest cases) and every named shell script now have coverage, including `tools/context-status-line/*.sh` (294 lines, 57 cases, session/HOME fixtures via a stub `claude` on a pinned `PATH` rather than a live session) — the earlier pass's path-boundary bug fix in `auto-approve-plugin-reads.sh` still stands. `claude_telemetry.py` (191 lines) stays the one deliberate gap, deferred to pair with Phase 17's OTEL work. |
| **14** | The benchmark harness | **Built 2026-08-17, first live run 2026-08-18, not yet baselined.** Phases 21, 22, 25, 27 and Phase 11's single-rule test all rest on it. The harness/metrics/compare tooling exists and is unit-tested, anchored on a new `hello-world` fixture (the `ai-portal` anchor is unreachable). The first live run (`task`→`reflect`→`archive`, 91 turns, ~14 min) uncovered and fixed a real bug — `RunConfig.from_json`'s `plugin_dir`/`settings_file` weren't resolved against the repo root, so `config.example.json`'s own documented values broke immediately (`claude` looked for them relative to the scratch SUT dir it runs in) — then completed clean end to end, confirming the command→agent→worktree→commit→archive chain and `metrics.py`'s transcript-location assumption both hold for real. Still open before promotion: a second run (`benchmark/baselines/README.md` requires ≥2, ±25–35% single-run noise per `docs/orchestrator-cost-findings.md`) and verified `RATES` pricing (`rates_verified` still `false`). |
| **15** | Prove it works | Nothing has ever run Sparkle end to end. Needs Phase 6 first, so the first run's fork inputs are captured rather than thrown away. |
| **16** | Glossary teeth | **Shipped 2026-08-18.** `scripts/glossary-lint.sh` (Tier 0, RENAME vs AMBIGUOUS) and `scripts/glossary-hash.sh` (the one canonical `terms_input_hash`, shared by the aggregator and doctor's new C14 staleness check) plus a `glossary_enforcement` config key (`off`/`warn`/`block`) wired into `build-code-reviewer-agent.md`'s new Step 0.5. Bounded-context exemption has a dedicated regression test. |
| **17** | Telemetry | Same setup session as Phase 15. Answers which agents ever fire, and which context files actually load. |
| **18** | Story Complete seam 2 — the gate | **Pulled forward 2026-08-13** (Marc): the driving goal right now is getting Sparkle ready to integrate with Story Complete, and this seam has no stated dependency on Phases 2–17 ahead of it — it was sequenced there, not blocked there. The highest-value structural change in the roadmap and one of the smallest. The whole enforcement thesis in one edit. |
| **19** | Story Complete seams 1 and 4 | **Pulled forward with 18, same reason.** Staged, each proven on real work before the next. Seam 1 supersedes Phase 11's loading fix — measure there, replace here. Seam 3 rides Seam 4's tool call. **Seam 4's authoring half stays blocked on Phase 22** even at this position — the move changes where the phase sits in the queue, not what it's allowed to start before. |
| **20** | Workflow graph III — the `make` lane | **Shipped 2026-08-18.** 11 new nodes give `batch-each`, the bundled `integration-fix-each`, and `review-gate`/`review-fix-each` explicit bodies and budgets; the recovery ladder was proven not to fit the schema and stays prose — see `docs/workflow-graph-design.md` §9d. |
| **21** | Effort sweep and cache measurement | Now has a baseline *and* a harness to sweep against. Both items are lossy — neither is safe before Phase 14. |
| **22** | Outcome-based evidence | Needs a run's worth of history to correlate against. **Blocks Phase 19's rule promotion** — do not wire self-reported evidence to a validator. |
| **23** | Behavioral prompt edits | Two of the five remaining items (verification scaffolding, delegation framing) were audited 2026-08-20 and found already resolved by other phases' rewrites — no edit needed. What's left (`build-code-reviewer-agent` independence, scope-discipline, corrections instruction, thinking-disabled path, severity fast-path) has no stated dependency on Phase 18. |
| **24** | Workflow graph IV — remaining lanes | **Shipped 2026-08-18.** Ended the numbering scheme on the command surface for the one command it applied to. The `learn`/`land` split answered the `/sparkle:archive` naming question structurally rather than by taste — renamed to `/sparkle:ship`. |
| **25** | Mutation check in both Iron Law fix loops | No hard dependency, but its own thesis is cost-boundedness — so measure it with the harness rather than asserting it. Absorbs Phase 2's characterization check as its parent-commit-revert special case. |
| **26** | Prose polish | **Was deliberately after the graph phases; both (7, 24) have since shipped, so that block is gone.** All three checklist items (subagent spelling, `Memory Bank` capitalization, the over-60-word sentence pass) are now closed — the last two shipped 2026-08-20. What's left is the unscoped remainder: the full prose read of `agents/` (~12,200 lines) and `context/` (~9,600), per `.untracked/full-prose-read-brief.md`. |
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
| **44** | Agent-facing prose craft (Lens 5) | Independent — one new lens doc, following the exact Lens 1-4 template already in `docs/guiding-principles.md`. Feeds Phase 26's still-open remaining shards, but doesn't block on them landing first. |
| **45** | Code review smell baseline — the missing nine | Loosely sequenced after Phase 23's `build-code-reviewer-agent` independence decision (same file, redesign risk) — otherwise independent and small. |
| **46** | Grilling — a shared batched-frontier interview primitive | Independent to build; full validation (turns-to-plan, before/after) rides Phase 14's harness once baselined. |
| **47** | Diagnosing-bugs — a loop-construction catalog for the Iron Law | Independent, additive to already-shipped Phase 9. No blocker. |
| **48** | Wayfinder — fog of war for Level 4 planning | Independent but explicitly not a quick win — gated behind its own spike, and any graph-schema question follows Phase 20's own caution against forcing a loop that doesn't fit the schema. |
| **49** | Human-centered docs — verification signals, honest limitations, a generated reference | Content half is independent and cheap; the generator half is more machinery, staged after — same lossless/lossy split as Phase 11. |
| **50** | Test seam — a declared, human-confirmed test boundary | Independent — touches `spec-writer-agent`, `build-tdd-agent`, and the reviewer's Spec axis, but adds one field and one checkpoint to each rather than a new mechanism. Feeds Phase 44's Leading Words worked example once shipped. |
| **51** | A canonical registry of Sparkle's own leading words | Independent and deliberately small — a hand-maintained file plus an advisory lint check, kept separate from Phase 44 so the lens document doesn't grow into a second deliverable. |
| **52** | Lane-mirrored command structure | **Next up — pulled to the front of the queue 2026-08-26 (Marc), following Phase 18/19's precedent.** Its number is its arrival order, not its position; nothing above it is a prerequisite. Cuts `/sparkle:auto-build`, merges 19 command files to 15, and renames the jargon commands, so it changes the surface every later phase edits — doing it after them means doing those phases' file references twice. Design record: `docs/lane-mirrored-command-structure-design.md`. |
| **53** | Agentic Archaeology — why the code is shaped this way | **The next new capability (Marc, 2026-08-26)**, and the first Sparkle command useful on day one in a repo that has never run Sparkle — every other command needs a task, a plan, or a completed build before it does anything. Sits directly behind Phase 52 rather than ahead of it: it declares a command name and a graph node that Phase 52's PR3 would immediately rename, which is Phase 52's own "pay for those references twice" argument applied to itself. Design record: `docs/agentic-archaeology-design.md`. |
| **55** | Grounding the feedback loops — vertical slices, `verify`→`spec`, ecosystem promotion | Extends Phase 22; its two cheapest items (human phase-gate verdict, delete the `uat.md` learning exclusion) are prerequisites, so it sits behind 22. The vertical-slice rule touches the same planning-context files as Phases 40 and 50 and adds one graph edge; take it after Phase 52's command-structure churn so the `verify`-reachability edge is not written twice. |
| **56** | Deterministic context selection for the agentic code review | Independent. Applies the determinism ladder's "replace a judgment with a check" to *context selection* rather than to a gate verdict: the orchestrator resolves which conditional checklists/rule files the reviewer needs from structured signals already in the task file, instead of the sub-agent deciding. Shares `build-code-reviewer-agent.md` with Phases 23 and 45 — sequence loosely after both (redesign risk, same file). No dependency on the harness; validation can ride Phase 14 once baselined but the reproducibility claim does not need it. |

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
**55 extends 22 (its two cheapest items are prerequisites) and rides 52's command-structure changes.**

**What needs no integration at all:** Phases 1b, 12, 13, 37, 44, 47 and 11's lossless half (2, 4,
5, 8 and 9 have shipped). They are the honest way to test the determinism ladder — and to bank
real token savings — before betting the architecture on it.

**New from the 2026-08-23 mattpocock/skills review — worth pulling forward alongside the list
above, not left at their number.** Phase 44 (one lens doc, following an existing template),
Phase 47 (additive content to an already-shipped file), and Phase 49's first two items (prose
only, no new machinery) share the same profile as the "no integration" list: no dependency on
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

- [x] **Wire the guard into CI.** *(Shipped 2026-08-16.)* `.github/workflows/pr-body.yml`,
      its own workflow so it can listen for `edited` — not in the default trigger
      set, and without it a failing body is only re-checkable by pushing a dummy
      commit. The body comes from
      the event payload (`github.event.pull_request.body`) rather than
      `gh pr view` — no token, no API call, and it works on fork PRs. It reaches
      the runner through `env:` and is quoted on use: a PR body is
      attacker-controlled text, and `${{ }}` inside `run:` would splice it into
      the shell. `fetch-depth: 0` supplies the `origin/<base>` B3 needs; `ref:`
      stays at its merge-commit default, which is fork-safe and is the state
      GitHub would actually land.
- [x] **Make `/sparkle:ship` run it before `gh pr create`.** *(Shipped
      2026-08-16.)* Step 5A.3b in `context/archive/merge-and-pr.md`, no
      `--skip-body-check`. **The body shape had to move first** — 5A.3 was still
      composing the pre-Phase-1b body (`What this changes` / `Summary` /
      `Implementation Phases` / `Risk Class`), which fails B1 outright, so the
      command would have gated itself into a permanent halt. It now composes
      § 1.2's three sections plus § 2.1's `Where it deviated`, and `gh` publishes
      that same file via `--body-file` so the checked bytes and the published
      bytes cannot diverge.
- [ ] **Fill `Where it deviated` from provenance, not from the agent.** § 2.1
      makes the beat mandatory for Sparkle-harnessed projects but it is currently
      self-reported, which Phase 22 (outcome-based evidence) explicitly objects
      to. Once the workflow graph's provenance ledger exists, a body claiming
      three phases where the task file records four becomes a blocking failure.
      **Blocked on the workflow graph phases; do not wire self-reported
      deviations to a validator in the meantime.**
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
`auto-build-final-reviewer-agent`, `c4-verifier-agent`, and `build-verifier-agent` all state in
prose that they must not mutate the tree, and all three need `Bash` to do their jobs (`git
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
`/sparkle:init` template-based scaffolding.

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
`agents/auto-build-phase-reviewer-agent.md` already emits `MISSING:` and `MISUNDERSTOOD:` as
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

Two audits reaching the same files from different directions — the 2026-08-05 token-efficiency
pass and the 2026-08-05 context-engineering pass against
[The new rules of context engineering](https://claude.com/blog/the-new-rules-of-context-engineering-for-claude-5-generation-models).
Merged here because their targets overlap: the box-art deletion and the monolith rightsizing hit
the same four files, and doing them in separate passes means opening `c4.md` and `init.md` twice.

**Split by safety.** Lossy work trades capability for tokens and needs the eval gate
`context/model-selection-strategy.md:200` mandates — which is Phase 14. Lossless work removes
cost that carries no information; there is nothing to regress, so it needs no measurement. The
lossy half is Phase 21 (effort sweep and cache measurement).

- [x] **Re-rank the conditional-loading audit by size × load frequency, not size.** **Shipped.** Recomputed exposure (bytes × distinct referencing files, `context/*.md` and `context/*/*.md`, excluding `context/archive/`) directly rather than by inspection:

  | Exposure | Size | Refs | File |
  |---:|---:|---:|---|
  | 282,618 | 20,187 | 14 | `context/phase-gates.md` |
  | 278,065 | 14,635 | 19 | `context/branch-routing.md` |
  | 184,482 | 20,498 | 9 | `context/observability-requirements.md` |
  | 171,088 | 21,386 | 8 | `context/c4-iac-adapters.md` |
  | 151,624 | 6,892 | 22 | `context/entry-lane.md` |
  | 144,130 | 14,413 | 10 | `context/canonical-taxonomy.md` |
  | 138,905 | 10,685 | 13 | `context/discovery.md` |
  | 98,368 | 12,296 | 8 | `context/git-operations.md` |

  Confirms the item's premise: `branch-routing.md` and `discovery.md` are legitimately top-tier
  by exposure (#2, #7), and `git-operations.md` (#9) is close behind — all three were invisible
  to a size-only audit. It also surfaces two files the original audit never named at all
  (`phase-gates.md` — already fixed, see the entry below; `observability-requirements.md`,
  `c4-iac-adapters.md` — not in this item's scope, flagged for a future pass instead of
  fixed here). Acted on the three named files: the prior item in this phase fixed the
  *entry-lane* front door but missed two more bare (unscoped) load points this ranking's
  own methodology turned up — `commands/task.md`'s References list cited all three files with
  no `§` section (forcing a full read to find one table), and `context/branch-routing.md`
  itself cited `git-operations.md` bare. Both now scoped
  (`task.md` → `§ Routing Table + § Auto-Branching Sequence` / `§ Discovery Sequence + §
  Fetch Policy` / `§ Commit Operations`; `branch-routing.md` → `§ Worktree Operations`).
  `scripts/reference-guard.sh` (465 references, 165 files) still passes. **Not done**: a
  physical split of `phase-gates.md`/`observability-requirements.md`/`c4-iac-adapters.md` —
  out of scope for this item, which named only the three under-ranked files.
- [x] **Give section-scoped references section-scoped reads.** **Shipped.** `context/phase-gates.md`
  already showed the correct pattern: *"**Load**: …/phase-gates.md — execute the **Phase Gate:
  /sparkle:build** section."* Most `branch-routing.md` and `git-operations.md` citations already
  named a `§` section (that's what "cited by section twelve times" meant); the actual gap was the
  handful of **discrete load points** that named the file with no section at all, forcing a full
  read to reach one table. Fixed the real front-door instance: `context/entry-lane.md`'s
  `entry.branch-check` row named bare `branch-routing.md` for every mutating command's prologue —
  now scoped to `§ Routing Table + § Auto-Branching Sequence`, the two sections that step actually
  uses (`discovery.md`'s three entry-lane rows already had this scoping; `branch-routing.md`'s did
  not). Also scoped the two remaining bare `git-operations.md` load points:
  `commands/doctor.md`'s PR-CLI check (`§ Detect Git Provider`) and `context/context-line.md`'s
  default-branch fallback (`§ Detect Default Branch`). `scripts/reference-guard.sh` (448
  references, 157 files) still passes. **Not done**: a physical multi-file split — the cited
  "correct pattern" (`phase-gates.md`) is itself a single 20 KB file using annotation, not a
  split, so this item didn't require one either.
  **Split the files; do not use line ranges.** Line refs rot — see the warning at the top of this document, where Phase 0 invalidated them repo-wide. Per-section files match the `context/build-steps/` pattern already in use.
- [x] **Delete the ASCII box art.** **Shipped, with a correction.** The original audit's counts
  (9,730 glyphs / 39 files, `commands/init.md` alone at 1,130) were generated in a shell running
  the `POSIX` locale, where `grep -P`'s Unicode character classes silently degrade to
  byte-level matching — every multi-byte UTF-8 sequence (em dashes, checkmarks, arrows) false-
  matches as a box-drawing glyph. Re-run under `LC_ALL=C.utf8`, the real count is 1,296 glyphs
  across 44 files, and most of those are directory-tree diagrams (`├──`/`└──`) or table borders
  that carry real nesting/tabular information — not the decorative full-rectangle banners
  (`╔═…═╗` / `║ … ║` / `╚═…═╝`) the item actually targets. Converted every decorative banner to
  plain text (a markdown table replaced the one banner that embedded a real data table):
  `commands/init.md` (Step 5 final summary), `commands/archive.md` (Step 8 report — renamed `ship.md` at Phase 24, after this shipped),
  `commands/reflect.md` (both REFLECTION COMPLETE variants), `context/build-steps/step11-git-completion.md`
  (both phase-completion banners — loaded on every build phase), and
  `context/archive/orphaned-files-cleanup.md` (never loaded by any command, so zero runtime
  cost, but fixed for repo hygiene since the item named it explicitly). Zero decorative
  box-border glyphs (`║╔╗╚╝╠╣`) remain outside this one corrected mention. Directory-tree and
  table-border glyphs were deliberately left alone — `scripts/reference-guard.sh` and the full
  test suite (978 cases) still pass.
- [x] **Split the four files over 1,000 lines**, applying the same per-section pattern as the item above. **Shipped, partially by the time this ran.** Of the four named (`agents/build-orchestrator-agent.md` 1,059, `commands/c4.md` 1,054, `commands/init.md` 991, `agents/build-code-reviewer-agent.md` 990), three had already dropped under 1,000 lines in earlier phases — `init.md` and `build-code-reviewer-agent.md` were never actually over the line by current content (991/990 < 1,000; the audit's own numbers said so). Only `commands/c4.md` (1,053 lines, confirmed) still qualified. Extracted its largest section — Step 5 (Phase 3, Container Level: IaC globbing, master container dispatch, entity aggregation, glossary aggregation, per-container detail docs; 252 lines) — into new `context/c4-steps/step5-container.md`, following the exact `context/build-steps/step*.md` pattern this item cites, with a `Read: ... — execute this section in full` pointer left in `c4.md`. `commands/c4.md` is now 805 lines; all four named files are under 1,000. `scripts/reference-guard.sh` and the full test suite (978 cases) pass. The 22-files-over-500-lines remainder and the c4.md sentence-length overlap with Phase 25 are unstarted — this item's literal ask (the four files over 1,000) is what shipped.
- [x] **Wire the `output-token-discipline.md` lever into the agents it already names.** **Shipped.**
  Added a one-line reference to `${CLAUDE_PLUGIN_ROOT}/context/output-token-discipline.md` at
  each named target's completion-signal/return-contract section: `build-git-setup-agent.md`,
  `build-documentation-agent.md`, `build-batch-test-agent.md`, `build-verifier-agent.md`, and
  all nine `c4-*` agents (`c4-annotator`, `c4-backlink`, `c4-code`, `c4-component`,
  `c4-container`, `c4-context`, `c4-entity-aggregator`, `c4-glossary-aggregator`,
  `c4-verifier`) — 13 files, up from the 2 that referenced it before this item
  (`build-orchestrator-agent.md`, `model-selection-strategy.md`). Also fixed the concrete cost
  the item named: `build-code-reviewer-agent.md`'s Security/Observability/API Return template
  printed every section in full — "N/A" fields included — even when a section didn't apply.
  Reshaped the Observability and API sections to be **omitted entirely** when not applicable
  (no service code / no API work), removed their internal `N/A` field values, and added an
  explicit rule pointing at output-token-discipline.md's rule 2 ("a section's absence is the
  signal; printing it with every field set to N/A restates nothing while costing the same
  tokens as the real content"). `scripts/reference-guard.sh` and the full test suite (978
  cases) pass.
- [x] Re-check what is cacheable. **Shipped as an audit; no code change required.** Confirmed
  against Anthropic's prompt-caching docs
  ([platform.claude.com/docs/en/build-with-claude/prompt-caching](https://platform.claude.com/docs/en/build-with-claude/prompt-caching)):
  Opus 5 drops the minimum cacheable prefix to **512 tokens**; Opus 4.8/Sonnet 5 stay at
  **1,024** (unchanged for Sonnet — most of Sparkle's dispatch volume); Haiku 4.5 is
  **4,096**, *up* from Haiku 3.5's 2,048 — the opposite direction, noted for completeness,
  not actioned (vendor behavior, not a layout defect). Every dispatch's stable prefix splits
  into two parts: **(1)** the registered agent's own methodology file — framework-cached
  regardless of this floor, since every `agents/*.md` file is already far larger than 1,024
  tokens (unaffected by either threshold). **(2)** the per-dispatch `prompt` field's own
  stable-prefix segment, defined by `context/cacheable-prompt-layout.md` — measured directly:
  `build-tdd-agent`'s fixed text (`context/build-steps/step3-tdd.md:20-33`, before its
  injected SYSTEM PATTERNS/NAMING CONVENTIONS blocks) is ~150-200 tokens; with those
  project-sized injected blocks added it can land in the 512-1024 gap, and its rare Opus
  escalation path (Code-Reviewer-flagged complex refactoring) is exactly where the new floor
  can newly turn caching on — already stable-prefix-first, so the win is automatic, no edit
  needed. `build-batch-test-agent`'s own stable prefix
  (`context/build-steps/step6-test-execution.md:132-140`) is ~100-150 tokens with no injected
  block at all — below even the new 512 floor, so its Opus escalation path (pre-generation
  routing to hard failures) sees no benefit from this change; that's a size problem the floor
  change doesn't reach, not a layout defect (already correctly ordered). No dispatch prompt
  in `commands/` or `agents/` was found violating stable-prefix-first ordering, so there is no
  "wire it in" action available — the convention is already applied everywhere it's used, and
  the floor change is a free win where it applies and a non-event elsewhere.

> **Note on the shelf life of the two loading items:** the first two items dissolve under Phase 19's seam 1 — a derived pack cannot carry a stale load list. If seam 1 is near, do the box art and preamble items only and leave the loading items alone; if seam 1 is far, all of 4a is worth doing now.

Audited 2026-08-05 against [The new rules of context engineering](https://claude.com/blog/the-new-rules-of-context-engineering-for-claude-5-generation-models).

**Split result, and the split is informative.** Sparkle is ahead of the guidance on *structure* and behind it on *constraint*. Progressive disclosure is the spine of the design — `build-orchestrator-agent.md:799–814` carries a step-indexed table instructing "read ONLY the file for the step you are currently executing," and the single-placement rule appears almost verbatim at `commands/build.md:19` ("its methodology is its system prompt; do NOT restate the steps"). Both are things the article recommends and most tools don't do.

What it hasn't revisited is **how much constraint each loaded file carries**. Sparkle solved *when* context loads; the article is about *what shape* it should be in when it arrives.

- [x] **Cut `templates/CLAUDE-template.md` from 631 lines to roughly 80.** **Shipped.** Now 93 lines. It is ~30 KB written into **every consumer project**, where it sat in context on every turn of every session — whether or not Sparkle was being used that session. It was also the precise artifact the article names as the anti-pattern: a central repository of every known practice rather than a short file of codebase-specific gotchas. It carried the full C4 flag reference, the UAT severity rubric, the roadmap CLI table, an observability env-var table, the agent-rules frontmatter spec, and a 70-line Bash-usage lecture with BAD/GOOD blocks — each already duplicated in the command/agent file that owns it (`commands/c4.md`, `agents/uat-synthesizer-agent.md`, `commands/roadmap.md`, `context/observability-requirements.md`, `templates/base-standards-template.md`). Kept the memory-bank file map, the three git invariants, and the complexity routing table; everything else replaced with a "Where everything else lives" pointer table. The one section with no existing home — the Bash-usage lecture — moved lossless into new `context/tool-usage-conventions.md`, wired into `build-orchestrator-agent.md`, `build-tdd-agent.md`, and `build-batch-test-agent.md` (the heaviest bash users), rather than left orphaned. `scripts/reference-guard.sh` confirms every pointer in the new template resolves.
- [x] **Delete the per-language example dumps.** **Shipped.** `agents/build-documentation-agent.md:115–200` spent 85 lines of a Haiku agent's system prompt showing Python, JS, Go, and Rust comment syntax — teaching the model something it already knows, and per the article actively narrowing its exploration space. Replaced with one line: *follow the documentation convention already used in the file you are editing.* Also converted the file's decorative `┌─┐│└┘` DOCUMENTATION PRINCIPLES box to a plain numbered list while in the file (same defect as the box-art item above, just under the per-file threshold that survey used). File dropped from 780 to 739 lines.
- [x] **Resolve the metric that fights its own principle.** **Shipped.** The same agent was told "code should be self-documenting" and "don't comment obvious code" (`:60–61`, `:110–113`), then required to report `Added [N] comments` in its output contract (`:773`). A count metric rewarded exactly the behavior the principle forbids. Dropped the count, replaced with a one-line description of what was documented and why.
- [x] **Rightsize the monolithic entry files.** **Shipped for `build-orchestrator-agent.md`.** This item's own line refs (`:841–882`, `:884–937`, `:958–1059`) were against the 1,059-line file measured at audit time and had already drifted — the file was 922 lines by the time this ran, so `:958–1059` no longer existed. Relocated by heading instead: the Error Handling ladder (four escalation templates) → new `context/build-steps/error-handling.md`; the Parallel vs Sequential Execution section (step map + batch parallelization rules + spawn pattern) → new `context/build-steps/parallel-execution.md`; both the Phase Completion Checklist and Final Phase Completion Checklist (plus the shared `Next likely:` breadcrumb note) → new `context/build-steps/completion-checklists.md`. Each original location now carries a one-line `Read: ...` pointer, matching the file's own established `context/build-steps/step*.md` pattern. `agents/build-orchestrator-agent.md` dropped from 922 to 756 lines. `scripts/reference-guard.sh` shows no new broken references (its pre-existing FAILs are unrelated stale links inside `.untracked/` archive docs, confirmed present on `main` before this change too) and the full `tests/run.sh` suite passes. `c4.md` and `init.md` were already brought under 1,000 lines by item above (`:689`) and are not touched by this item.
- [x] **Collapse `build-orchestrator-agent.md`'s state-tracking section, not just relocate it.** **Audited 2026-08-23 — nothing left to collapse.** The triplicated `Current Build Step`/`Completed Steps` template this item named (`:232–315` at the time it was written, against the 1,059-line pre-rightsizing file) no longer exists in any form. The 2026-08-15 entry-lane consolidation (`b3de52a`, "the prologue was written fifteen times; now it is written once") replaced the whole mechanism, as a side effect of a broader rewrite this item didn't anticipate: the file's current `§ State Tracking Requirements` (`:246-292`) defines one canonical shape — the `## Workflow Provenance` ledger — and states explicitly that the old `Build Status`/`Current Build Step`/`Completed Steps`/`Can Resume` fields "are gone," naming why (`:250-253`). Checked for a second copy anywhere else in the file (`Can Resume`, `Build Status`, `Execution State Template`): none found outside that one explanatory sentence. Nothing edited this pass; the earlier consolidation had already done this item's work for unrelated reasons.
- [x] **Reconsider `/sparkle:doctor`.** **Shipped — added real context-rightsizing checks**
  rather than only documenting the collision. New **C13: Context weight**
  (`commands/doctor.md`): (1) flags a consumer project's root `CLAUDE.md` once it grows past
  280 lines (3× the shipped template's ~93-line target from this same phase's
  `CLAUDE-template.md` cut) — YELLOW, with a fix pointing excess detail at
  `.sparkle/standards.md`/`architecture.md`; (2) reports (ℹ INFO, never blocking) any of the
  four ambient memory files (`product.md`/`standards.md`/`architecture.md`/`technology.md`,
  read on every command per C12's own framing) over 20 KB — the same "worth auditing" cutoff
  this phase's own exposure ranking used — since size alone isn't a defect in files meant to
  hold real content, only a fact worth surfacing (Lens 1, `docs/guiding-principles.md`). The
  check's own header states explicitly why it exists (the naming collision this item named),
  so the ambiguity is resolved in the file itself, not left for a reader to infer.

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

**Where the article should not win.** Its recommendation to move from manual project memory to session auto-memory does not apply: Sparkle's git-backed memory bank is multi-user, branch-routed, and auditable, and auto-memory is none of those. That is a deliberate divergence, not a gap. The honest tradeoff is that maintaining it costs real context — which is exactly why the template and monolith items above matter more here than they would in a lighter tool.

**Also worth keeping:** `context/model-selection-strategy.md:56` moves the commit gate into `scripts/commit-guard.sh` with the rationale *"hard gates are code, not judgments"* — written after observing a model rubber-stamp the invariant. That is the article's "prefer code-based specs over markdown" recommendation, arrived at independently and from evidence.

Confirmed clean 2026-08-05: **no cache-busting volatile content in prefixes** (every timestamp / `run_id` found is in *output* templates, not cached prefixes); **`batched-context-loading.md` already handles the largest multiplier** (the orchestrator reads `standards.md` once and injects it, so N agents per phase do not each pay a cold read); **no unbounded memory-bank reads** (nothing reads all of `archive/**`; `_learned/` is capped); **retry paths are bounded** (recovery ladder once per artifact, remediation budget 3). `context/archive/` is live step files for `/sparkle:ship`, not dead weight.

---

## Phase 12 — Permission posture: keep the deny list, drop the allow list

**Shipped 2026-08-17.** `/sparkle:init` wrote ~55 allow entries and 7 deny entries into a project's `.claude/settings.local.json`, backed by ~590 lines of instruction (`context/init/permissions-setup.md` 231, `context/init/dev-tool-permissions.md` 366) plus ecosystem-detection logic to generate the dev-tool half. It now writes only the 7-entry deny list plus a `defaultMode` question, and `dev-tool-permissions.md` is deleted.

**Allow and deny are doing completely different jobs, and only one of them is worth the cost.**

Per the permissions reference, `defaultMode: auto` *"auto-approves tool calls with background safety checks that verify actions align with your request."* Rules evaluate **deny → ask → allow**, first match wins, and a deny rule beats a narrower allow rule.

So:

| List | Job | Under `auto` mode |
|---|---|---|
| **allow** (~55 entries) | Stop permission prompts | **Redundant** — auto mode already stops them |
| **deny** (7 entries) | Block specific actions | **Still load-bearing** — deny is evaluated first and beats auto-approval |

The deny list is the part `auto` cannot replace: `Bash(rm -rf *)`, `Bash(sudo *)`, `Bash(curl *)`, `Bash(wget *)`, `Edit(.env)`, `Edit(.env.*)`, `Edit(~/.ssh/**)`.

It contains arbitrary-execution grants — `Bash(bash -c *)`, `Bash(python3 *)`, `Bash(chmod +x *)`, `Bash(cd *)`. Removing it trades away no safety, because it never provided any.

- [x] **Delete `Bash(bash -c *)` regardless of what else is decided here.** **Shipped as part of dropping the whole allow list** (below) — `bash -c` is gone along with every other allow entry, so the bypass this item warned about (Claude Code parses shell operators and strips a fixed wrapper set, but `bash -c` was in neither list, so `bash -c "<anything>"` matched the rule as written with the inner command never decomposed) no longer has a rule to exploit.

- [x] **Drop the allow list** from `permissions-setup.md` and delete `dev-tool-permissions.md` entirely, along with the init step that runs ecosystem detection to populate it. **Shipped.** `context/init/dev-tool-permissions.md` (366 lines) deleted; `permissions-setup.md` Step 3.3 no longer writes a `permissions.allow` array or references Step 3.4 (deleted). Net ~365 lines of context gone (the file itself), plus the per-ecosystem ~55-entry generation logic it drove.
- [x] **Keep the deny list**, and keep the deep-merge rules — the *mechanics* (strict superset, never remove a user entry, preserve `defaultMode` and unknown keys) are genuinely good and should govern the deny-only write. **Shipped**, unchanged: the 7-entry deny list (`rm -rf`, `sudo`, `curl`, `wget`, `.env`, `.env.*`, `~/.ssh/**`) and the same superset-only merge rules, now governing a deny-only write.
- [x] **Detect `defaultMode` during init and let the user decide.** **Shipped.** `permissions-setup.md` § Step 3.3 now checks `permissions.defaultMode` before any bash runs (`commands/init.md` Step 0): already `auto` → proceed; `permissions.disableAutoMode: true` (org forbids auto) → proceed and say plainly that operations will prompt; anything else → ask the user whether to set `defaultMode: auto`, and honor either answer without silently writing an allowlist to route around a "no."
- [x] **Stop granting permissions on behalf of a user who chose to be asked.** **Shipped** — this is the same change as dropping the allow list: a project not in `auto` mode (and that declines the Step 0 offer) now gets the deny list and nothing else. No prompts are worked around. `scripts/reference-guard.sh` (447 references, 156 files) passes.

Phase 32 (large-codebase remainder) listed permission pre-provisioning under *"Already aligned — don't redo these,"* calling it better than the platform guidance asks for. That judged the **merge mechanics**, which are good, and never asked whether the merged content was needed. The distinction between allow (convenience) and deny (boundary) was not drawn, so a redundant list inherited the credit earned by a careful merge.

- [ ] Re-check the remaining "already aligned" entries against the same question: *is the mechanism good, or only the implementation of it?*

---

## Phase 13 — Test the shipped executable surface

Added 2026-08-06 from a whole-repo futures pass. Every prior audit read Sparkle's **prompts**; this one read its **code**. The repo shipped 1,245 lines of shell and Python with **zero automated tests** — a test:source ratio of 0.0. 16a has since covered the 91-line guard; **~1,155 lines remain uncovered** (16c).

That matters more here than in a normal project, for two reasons. The determinism ladder at the top of this document rests on the claim that *"hard gates are code, not judgments"* — a script is trusted precisely **because** it is deterministic. But a script is only deterministically *correct* if something checks that it is. And `templates/` + `hooks/` get **copied into consumer projects** by `/sparkle:init` and run on other people's machines, so a defect here escapes the repo.

**This is not hypothetical.** `scripts/commit-guard.sh` once had a bug where the test-path regex lacked an `(^|/)` anchor, so `git diff-tree`'s leading-slash-free paths never matched a repo-root `tests/` directory, and the guard's (since-removed) test-presence check false-failed **every commit** on any project keeping tests at top level. It was found by a human noticing builds break. That specific bug is now a named regression case; the rest of the executable surface still has no such backstop.

**The guard suite is done** — `tests/scripts/commit-guard.test.sh` and the test home it needed (`tests/`, `bash tests/run.sh`, CI) along with it. See `CHANGELOG.md`.

~1,155 lines, none of it tested, most of it running in someone else's project. **~964 of those now are** (`claude_transcript_to_md.py` 505 + `sparkle-probe.sh` 100 + `tools/context-status-line/*.sh` 294 + `auto-approve-plugin-reads.sh` 33 + `claude_hook_session_end.sh` 32), as of 2026-08-18. The one remaining gap is `templates/claude_telemetry.py` (191 lines), deliberately deferred to pair with Phase 17's OTEL work rather than tested standalone.

- [x] **`templates/claude_transcript_to_md.py` (505 lines)** — parses a JSON transcript format Anthropic controls and can change without notice. Highest-value target after the guard: it is the largest, the most logic-dense, and the one with an external dependency that moves. Its slug-detection logic was already fixed once (see `CHANGELOG.md` Unreleased → Fixed). **Shipped.** `tests/python/test_claude_transcript_to_md.py`, 45 cases covering every pure function (`trim_long_output`, `extract_task_slugs` against all three slug patterns plus the bare-kebab-word negative case, `format_tool_call`/`format_tool_result`, `parse_transcript` including malformed-line and missing-file error events, `group_into_turns` including the tool-result-with-no-current-turn edge, `generate_markdown`, `make_relative_to_home`) plus `get_repo_root`/`get_git_metadata` against real throwaway git repos (no mocking, matching the shell suite's own convention). `tests/python/conftest.py` puts `templates/` on `sys.path` without turning it into a package. `tests/run.sh` now runs pytest as a second step (same `FILTER` convention as the shell loop), and `.github/workflows/tests.yml` gained one `pip install pytest` line.
- [ ] **`templates/claude_telemetry.py` (191 lines)** — pairs with the Phase 17 (telemetry) OTEL work; test alongside it rather than separately. **Not done** — still deferred to Phase 17 as written.
- [x] **The shell surface (~459 lines)** — `tools/context-status-line/*.sh` (294), `templates/sparkle-probe.sh` (100), `hooks/auto-approve-plugin-reads.sh` (33), `templates/claude_hook_session_end.sh` (32). Smoke-level is enough: runs, exits 0, emits the expected shape. `sparkle-probe.sh` is the one worth more than smoke — `/sparkle:init` reads its output as fact. **Shipped.** `hooks/auto-approve-plugin-reads.sh` (7 cases) and `templates/claude_hook_session_end.sh` (4 cases, real transcripts through to a generated `.untracked/` log) had smoke coverage from the earlier pass — and that suite caught a real bug in the former: `"$PATH" == "$ROOT"*` had no path-separator boundary, so `/plugin/root-evil/secret` string-prefix-matched `/plugin/root` and was auto-approved to read outside the plugin's own directory. Fixed to require a `/` boundary or exact equality; regression case pins it. `sparkle-probe.sh` already had 4 cases pre-existing (`tests/templates/sparkle-probe.test.sh`) — not deepened further, it still deserves more than smoke per the note above. **`tools/context-status-line/*.sh` now covered** (57 cases, `tests/tools/context-status-line/{status-helper,context-poller,install}.test.sh`), closing the fixture gap this item named: `status-helper.sh`'s PID-walk session match is exercised by registering the *test file's own* `$$` in a scratch `$HOME/.claude/sessions/*.json` and invoking via redirection rather than `$(...)` (command substitution inserts an extra subshell PID between the test and the script, which would otherwise break the match) — no real Claude Code session involved. `context-poller.sh`'s one genuinely live dependency (`claude --resume <id> --fork-session --print`) is fixtured with a stub `claude` on a pinned `PATH` (stub bin + `/usr/bin` + `/bin`, so a real `claude` on the host is never reachable) that returns canned `Tokens:`/`**Model:**` text, covering the parse-success, dead-session-falls-back-to-plain-call, no-output, and unparseable-output paths, plus the deterministic bail/fresh-cache/held-lock/stale-lock branches that need no stub at all. `install.sh` gets a scratch-`$HOME` install/uninstall/backup-merge round trip. `bash tests/run.sh` — full shell suite (1,051 shell cases across 55 files, unrelated to the one pre-existing, environment-caused Python failure in `test_benchmark_compare.py`) — passes.
The test home is settled — `tests/`, `bash tests/run.sh`, `tests/README.md`. Python goes in `tests/python/` under pytest, invoked as a second step by the same runner.

- [ ] **A mechanical wiring smoke test, distinct from the above.** Everything else in this phase tests standalone scripts run outside Claude Code; nothing checks that the plugin's own surface — command → context load → agent dispatch — actually wires together when Claude Code loads it. `claude plugin eval` (early access) is the intended vehicle: a case is a `prompt.md` ("run `/sparkle:task` against a trivial fixture repo") plus a grader (`tool_used` — did it invoke the command at all), run in an isolated sandbox with only the plugin under test loaded. Grade for wiring, not build quality — a loose/zero threshold is correct here, since the point is "does it load and dispatch," not "is the output good." Route through `/sparkle:task` (Level 1, the simplest entrypoint), not `/sparkle:build` — a multi-phase production workflow is slow and non-deterministic, not a test harness, and a failure inside one wouldn't localize to which layer broke. Lives in a new `evals/` directory, additive to `tests/run.sh` rather than replacing it — the two check different layers (shell mechanics vs. plugin loading).

---

## Phase 14 — The benchmark harness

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

- [x] **Build the benchmark harness.** `benchmark/harness.py`, `metrics.py`, `compare.py`, `smoke.py`, `config.example.json`, `settings.template.json`, `README.md`, and `baselines/README.md` now exist and are unit-tested (`tests/python/test_benchmark_{harness,metrics,compare}.py`, 48 cases, synthetic fixtures, no live API calls). Runs against a Claude subscription only — the Anthropic API is not a supported path: `harness.py` unconditionally refuses to run under a stray `ANTHROPIC_API_KEY`/`ANTHROPIC_AUTH_TOKEN` (no override), never passes `--bare`, and has no `max_budget_usd`/`--max-budget-usd` (an API-billing-only concept). `skills/benchmark-compare/SKILL.md` rewritten to match the rebuilt interface.
- [ ] Reconcile the mandate with reality: `context/model-selection-strategy.md:200` requires an *"eval-gate before lowering any agent"*, and Phase 11 (cut context weight) cites that gate approvingly as an instinct to extend. **Phase 21's effort sweep and cache work, and Phase 11's single-rule test, are all measurement work resting on it.** The harness exists now, but no live run has produced a real number yet — see the still-open items below before treating this as unblocked.
- [ ] Add a check that paths referenced *inside skill bodies* resolve, not only `${CLAUDE_PLUGIN_ROOT}` references. The existing consistency check does not look inside `skills/`. **Generalised in Phase 4 (broken paths and stale references)** — the same sweep found a second missing component, now Phase 31.

> **Deviation from the rebuild spec below, decided during implementation:** the FEAT-013/`ai-portal` anchor is not reachable from this repo (external project, no access). Rather than block on it, the harness is anchored on a new fixture, `benchmark/fixtures/hello-world/` — a one-function CLI pinned at a fixed base commit, driven via `/sparkle:task` → `/sparkle:reflect` → `/sparkle:ship` (the sequence `benchmark/README.md` and `benchmark/smoke.py` actually implement; the original note said `/sparkle:auto-build`, which no longer exists). This **orphans the $119.94 FEAT-013 anchor** (see below) but makes repeat runs cheap enough to actually resolve the noise floor, which the original design needed and never had. See `benchmark/README.md` for the full rationale. The same fixture also backs a second, cheaper consumer this phase didn't originally ask for: `benchmark/smoke.py` / `scripts/hello-world-check.sh`, a fast mechanical pass/fail check (no cost analysis) for the command → agent → worktree → commit → PR-gate handoff chain, meant to run before a PR against this repo.

**Purpose, reverse-engineered from `skills/benchmark-compare/SKILL.md` and `docs/orchestrator-cost-findings.md`:**

> Answer one question: **did this change make Sparkle cheaper or faster without reducing the quality of what it builds?**

That question is why the component existed, and it is the thing that got rebuilt. The capabilities it implies:

- [x] **Drive the real phased workflow, not a shortcut prompt.** `harness.py` drives real `/sparkle:*` commands via headless `claude -p`/`--resume` (confirmed present via `claude --help`) — not the tmux/capture-pane pattern `docs/automation-notes.md` describes for TUI automation, and not a shortcut prompt.
- [x] **Measure from each message's `usage` block, never model self-report.** `metrics.py` parses the on-disk transcript JSONL the same way `templates/claude_telemetry.py` does, reading `usage` blocks directly. **Unverified in this pass:** the transcript-location assumption (`~/.claude/projects/<encoded-cwd>/<session_id>.jsonl`) has a glob fallback but hasn't been confirmed against a live run.
- [x] **Split `$/turn` × `turns` as a first-class output.** `metrics.py`'s `totals.cost_per_turn_usd` and `compare.py`'s `main_loop_cost_share_pct` keep this separate rather than collapsed into one number.
- [x] **A quality gate that can veto a cost win.** `compare.py --quality-gate` runs the SUT's test command (exit code) and a config-driven production-vs-test LOC delta via `git diff --numstat` — both deterministic (Tier 0/2 per CLAUDE.md's determinism ladder), not the manual checklist the surviving `SKILL.md` used to describe.
- [x] **Design against the noise floor.** Not solved by statistics — solved by making repeat runs cheap: the Hello World fixture is a Level-1 task, not a Level-3 `ai-portal` feature, so running it several times to resolve the ±25–35% single-run variance Part 8 measured is actually affordable. `compare.py`'s output carries a standing noise-floor reminder either way.
- [ ] **Versioned baselines with a documented anchor.** No baseline exists yet — `benchmark/baselines/` has only a `README.md` describing what's required (repeat runs + verified rates) before a run gets promoted to an anchor. This is the first genuinely open item: it needs a live run, which this pass deliberately didn't spend API budget on (see `benchmark/README.md` § What's still open).

**New capabilities this roadmap now requires of it** (the original did not need these):

- [ ] **Turns removed per dispatch**, so subagent value is measurable rather than argued. `metrics.py` has the field (`turns_removed_per_dispatch`) but leaves it `null` — it needs a paired delegated/non-delegated run to diff against, which doesn't exist yet. See Phase 26 (subagent roster audit).
- [ ] **Grounding ratio per run** (Phase 22 — outcome-based evidence). `metrics.py` has the field (`grounding_ratio`) but leaves it `null` — it needs Phase 22's machinery, which doesn't exist yet.
- [ ] **Serve as the eval gate** that `context/model-selection-strategy.md:200` already mandates, unblocking Phase 21's effort sweep and cache work and Phase 11's single-rule test. The mechanism exists; it hasn't produced a trustworthy number yet (rates unverified, no baseline) so nothing should cite it as unblocked until those close.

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
Phase 26's roster audit, and 32's remaining items do not.

- [ ] **Audit agent and command descriptions for shortening.** Claude picks a skill by reading every discovered name and description, and descriptions are truncated when there are many. Sparkle ships its whole command and agent roster into every consumer session. Descriptions must lead with the words a request would actually contain, and survive being cut.
- [ ] **Enable `OTEL_LOG_TOOL_DETAILS=1` — it answers two open questions at once, neither covered by `.agent-logs/`'s own telemetry today.** The OpenTelemetry logs exporter records `skill_activated` events with names verbatim plus what triggered each one, and structured tool-call events (including `Read` file paths). (1) **Which agents never fire** — the empirical answer to which of the 40 earn their slot, pairing with the Phase 5 telemetry baseline. (2) **How often a given context/doc file is actually loaded in a real session** — e.g. `docs/guiding-principles.md`, cited from only 3 files (`CLAUDE.md`, `ROADMAP.md`, `docs/quality-engineering-strategy.md`) and none of them a command or agent dispatch prompt, so it's read by judgment call, not by anything a static grep can confirm actually fires. `claude_telemetry.py` aggregates tokens/turns by model with no per-file breakdown — this is the lever that gets one without reimplementing what OTEL already does.

---

## Phase 18 — Story Complete seam 2 — the gate

A different axis from the model-fit and token phases: those make Sparkle *fit* the current
models, this gives it something the models cannot provide — an enforceable specification.
Sparkle's phase gate currently checks that tests pass, the build succeeds, and lint is clean. It
never checks whether the thing built is the thing specified.

**Layer, don't merge.** Story Complete stays an independent engine; Sparkle becomes a consumer
that requires a universe and refuses to build without one. The seam already exists —
`tools/mcp_server.py` exposes validation and serialization over stdio to any MCP client — so this
is wiring, not a codebase merge. Full reasoning, including why merging is the wrong move, the
seam-by-seam gain/risk breakdown, and the 2026-08-08 cross-check against real Chronium usage:
`docs/story-complete-integration-design.md`.

Build one seam at a time and use it on real work before starting the next. **Seam 2 is the one to
reach for if only one thing gets built.** Seams 1 and 4 are Phase 19.

- [ ] **Seam 2 — the gate.** Add `nsm validate` and the citation audit to `build-verifier-agent`'s
      exit criteria. It is small, and it is the difference between a harness that describes
      discipline and one that enforces it. Note it does *not* conflict with Phase 23's "delete
      verification scaffolding": that removes prose asking the model to double-check itself, this
      adds a deterministic checker the model cannot talk its way past. Deleting the instruction
      and adding the gate are the same fix from two directions.

**Boundary to write down before any of this starts:** the universe holds what must be true;
Sparkle holds how work moves. A phase is a workflow artifact and never becomes a node. Test
commands, runners, and framework specifics stay in project config — Story Complete forbids
concrete technology in nodes, and that line has to be explicit before someone tries to put a test
command in a rule.

---

## Phase 19 — Story Complete seams 1 and 4

**Pulled forward to sit alongside seam 2 (2026-08-13, Marc) — staged after it has been proven on
real work, same as before the move.** **Seam 4's authoring half is blocked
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

## Phase 21 — Effort sweep and cache measurement

Both halves are lossy — they trade capability for tokens — so neither is safe before Phase 14
gives them an eval gate and Phase 15 gives them a baseline.

The repo tops out at `effort: high`. Opus 5 and Sonnet 5 both support `xhigh`, and both name it the recommended setting for coding and agentic work.

- [ ] Introduce `xhigh` for the coding and agentic agents — the TDD agent, the batch-test agent, and both orchestrators are the candidates. Give `max_tokens` headroom at that level; the docs warn that `xhigh`/`max` truncate against a budget tuned for a lower level.
- [ ] Run an effort **sweep downward** on the rest. Opus 5's `low` and `medium` are unusually strong, and effort defaults carried over from an earlier model generation rarely transfer. This is a measurement task, not a guess — the sweep is the deliverable.
- [ ] Reserve `max` for nothing by default. It is documented as prone to overthinking and diminishing returns; adopt it only where a sweep shows it wins.

**Two constraints the sweep has to route around** *(both fixed or recorded 2026-08-06)*:

- **Haiku takes no `effort`.** The parameter is rejected on Haiku 4.5, the only Haiku in the current lineup, so the Haiku agents are already out of the sweep — the tier *is* their cost control, and "make it cheaper" means a shorter prompt, not a lower knob.
- **The C4 and UAT agents are now sweepable — Phase 3 unblocked them (shipped 2026-08-15).** They had no frontmatter at all and dispatched as `subagent_type: "general-purpose"`, so the definition file was never used as an agent definition: `model` came from the dispatch site, `effort` had nowhere to live, and on an Opus session the C4 fan-out ran at default `high` — the opposite of the cheap mechanical workers the design intends. They now carry `model` in their own frontmatter and dispatch as `sparkle:<name>`. Most of them are Haiku, which takes no `effort` at all, so the sweep's real surface here is smaller than this item assumed: the sonnet-tier C4 synthesis agents (`component`, `container`, `context`) and the two sonnet UAT walkers.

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

- [ ] **Do not wire rule promotion to the validator until `evidence_count` has an external signal.** This is the sequencing constraint on Phase 19's rule-promotion item, which the unification analysis calls the most defensible novel claim in the combined system.
- [ ] Re-base `evidence_count` on outcomes (13c) rather than on the reflecting agent's self-report.
- [ ] **Delete the `uat.md:84` exclusion.** UAT findings are the most grounded signal available and are currently the only one explicitly barred from learning.
- [ ] Confirm the injection scan in `/sparkle:rules-index` runs as a **write gate**, not a post-hoc index refresh (`commands/ship.md:321` runs it *after* the rules are written).

The cheapest reality is what the system already generates and discards. Ranked:

| | Source | Cost | Why |
|---|---|---|---|
| 1 | **Human gate verdict** | ~zero | The gate already stops and asks |
| 2 | **Post-merge git archaeology** | ~zero | Git already knows |
| 3 | **UAT findings** | one line | Already generated, explicitly excluded |
| 4 | **Production telemetry** | real work | Needs a query path and a timing fix |

- [ ] **Capture the human verdict at the phase gate.** `commands/build.md:39` stops for human review and nothing records the outcome; meanwhile `agents/reflection-agent.md:358` grades the task `Success / Partial / Needs Rework` — the agent grading itself. A field on the task file. **This is the smallest change in the roadmap with the largest downstream effect**: those verdicts are the labels that make 13a meaningful and give 13b an external signal.
- [ ] **Ask git the outcome questions.** Sparkle already treats git as its database and never queries outcomes: was the commit reverted, hotfixed, or were the same files re-touched by a fix commit within N days? One `git log`, no new infrastructure, and a usable proxy for "we got it wrong."
- [ ] **Close the observability loop.** The task file already carries the Observable Location. Something must come back *later* and check whether the expected signal appeared — `/sparkle:reflect` runs before merge and deploy, so production data does not exist yet. This needs a deferred check (`/sparkle:outcome <slug>` or a scheduled sweep), not a tweak to reflect.
- [ ] **Make the ratio visible.** Each gate records an `evidence:` class alongside its verdict; `/sparkle:doctor` reports the run's grounding ratio; a task completing with zero grounded gates outside the test loop is flagged. A metric only changes behaviour when it is shown.
- [ ] **Adopt the decision rule:** when choosing between two improvements, prefer the one that raises the grounding ratio. That rule alone would have surfaced 13a, 13b, and 13c.

---

## Phase 23 — Behavioral prompt edits

These are the ones where guidance written for an earlier model now pushes the wrong way. Each is a prompt edit, not a code change.

> **Settled by Phase 9 (2026-08-16): the batch-test agent's investigation step is not
> verification scaffolding and is out of scope for the deletion below.** It is a precondition on
> acting — evidence gathered *before* an edit exists — not a re-check of work already produced.
> The distinction to apply while working this phase: delete an instruction to confirm something
> the model just did; keep an instruction to find something out before it acts.

- [x] **Delete verification scaffolding.** **Audited 2026-08-20 — nothing left to delete in the four named files.** All three prose surfaces (`build-orchestrator-agent.md`, `auto-build-orchestrator-agent.md`, `commands/build.md`) were already rewritten by the graph phases (7's −920-line prologue deletion, 9's Iron Law, 20's node-granular `make` lane, 24's rename/restructure) into fixed pipelines where every "verify" hit is either a deterministic, script-backed gate (Step 7's dispatch to `build-verifier-agent`, the commit guard, the provenance-validator checks before Step 11) or an explicit prohibition against re-verifying a subagent's work — `commands/build.md:37` ("do not re-verify or re-run its work — the agent and the verifier already did") and `auto-build-orchestrator-agent.md:42` ("Do NOT re-read or re-verify a build subagent's work; its return is authoritative"). No self-directed "double-check what you just wrote" prose survives to remove; both files already state the opposite instruction. `c4-verifier-agent.md`, flagged as "the whole agent" rather than a line range, is structurally an independent re-discovery agent — it re-walks the source tree from scratch and recomputes hashes rather than trusting another agent's report, the same "survives on independence" test the next item uses to separate a legitimate gate from a cold read-only critic — so it stays as designed. Nothing edited; the earlier graph phases had already done this item's work as a side effect.
- [ ] **Re-examine `build-code-reviewer-agent` specifically.** The current Opus 5 delegation guidance says not to use subagents for review or verification, on the rationale that a cold critic re-derives context and returns *plausible* rather than *confirmed* findings. Most of Sparkle's reviewers survive that test on independence — the phase reviewer reads the committed diff and is told **not to trust any report**, the final reviewer reviews a whole-branch artifact no phase ever saw, and the spike adversarial agent reads only the file handoff. The code reviewer is the one that does not: it is by far the longest agent in the repo yet barely mentions running anything, so it is a read-only critic re-reading the diff its own pipeline just produced. Either give it the ability to execute — a reviewer that can run things earns its dispatch under any reading of the guidance — or shrink it and move the checks it performs into the deterministic gate. Settle it with 13d rather than in isolation. **External corroboration, 2026-08-17:** Addy Osmani's ["Agentic Code Quality"](https://addyo.substack.com/p/agentic-code-quality) makes the identical argument from the outside — a re-run of an agent-based review disagreeing with itself is "a coin flip," and a merge gate cannot be gated on one; the fix is the same one this item already proposes, moving the checkable subset into a deterministic gate and reserving the model for what only judgment can do.
- [x] **Cap delegation.** **Audited 2026-08-20 — the finding predates the current file content.** The ~50/~27 counts were of the word "delegat*"; it now appears once in `build-orchestrator-agent.md` (a heading) and zero times in `commands/design.md` — both files were rewritten since the original 2026-08-05 audit (same rewrites named in the item above) into fixed, closed-set dispatch pipelines: each step names its exact subagent, and `design.md` Step 3 dispatches only the phases the task file's own "Creative Phases" section lists, never an open-ended "as many as helpful" call. No encouragement language ("feel free", "as needed", "spawn additional/more") found in either file. An explicit numeric spawn ceiling was considered and not added: the dispatch surface is already a prescribed list rather than a judgment call, so a ceiling would duplicate a constraint the pipeline shape already enforces, not close a real gap. `commands/auto-build.md`'s existing "max 3 subagent levels" is a *depth* limit (nesting tiers) and answers a different question than the *fan-out* cap this item asked for — noted so it isn't mistaken for the same thing later.
- [ ] **Add a scope-discipline instruction** to the build and TDD agents. Opus 5 can widen a task beyond what was asked; the documented instruction reduces this to near zero without provoking excessive clarifying questions.
- [ ] **Add a corrections instruction** where output is user-facing. Opus 5 narrates its own self-corrections at length, which reads as thrash in a build log.
- [ ] **Check for any path that disables thinking.** With thinking off, Opus 5 can emit a tool call as plain text — the turn succeeds, the call silently never runs, and in an agentic loop that text pollutes later turns. Preferred fix is thinking on at lower effort, not thinking off.

- [ ] **Give severity a fast path to a human.** `build-code-reviewer-agent.md:955-964`: the only escalation triggers are iteration count (3) or "fundamental design flaw discovered" — nothing keys off *what kind* of finding it is. A hardcoded credential found on iteration 1 loops through the same automatic TDD-fix-retry as a formatting nit. Some findings should skip the retry loop and reach a human immediately, regardless of iteration count.

---

## Phase 24 — Workflow graph IV — remaining lanes

**Shipped 2026-08-18 — see `CHANGELOG.md`.** Modelled the genuinely-empty `map`/`ops` lanes
(10 nodes across `map.c4`, `map.spike`, `map.rules-index`, `map.ux-ingest`, `ops.init`,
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

Follows directly from the NFR quality-dimensions conversation (2026-08-08; see § Blocked). **External corroboration, 2026-08-17:** Addy Osmani's ["Agentic Code Quality"](https://addyo.substack.com/p/agentic-code-quality) names mutation testing directly as one of the constraint types that make agent-generated code trustworthy ("generate variations of code, run it against the same tests, and make sure that people aren't sneaking bugs in"), checked here against Sparkle's own scoping rather than taken on the article's authority. Mutation testing has no presence anywhere in Sparkle — confirmed by search — and appears exactly once in Story Complete's bug-hunt notes as "considered, not run" (`docs/plans/bug-hunt-remediation-2026-07-21.md:590`). The original framing treated it as too expensive for anything but a version-boundary sweep. That's wrong once the scope is corrected: a full-codebase sweep is expensive; checking whether the tests a single TDD cycle just wrote would catch a fault in the code that same cycle just wrote is not — the same shape as `context/affected-test-selection.md`'s already-adopted pattern of running only affected tests inside a phase's fix loop, not the full suite.

**Why authorship time, not release time.** `docs/quality-engineering-strategy.md` bets that the TDD mandate plus a human review cadence catch thin tests, and names "a build that 'just works' with suspiciously thin tests" as a judgment call, not a check. Per this roadmap's own determinism ladder: *"if two competent reviewers would always agree on the answer, it is not judgment — it is a check nobody has written yet."* Whether a mutant survives is exactly that kind of question, and fixing a weak assertion is cheap while the agent that wrote it still holds the context — expensive once the phase has closed and someone else has to reconstruct why the test was written that way.

**Family resemblance to two existing items — this absorbs one of them, do not duplicate machinery.** Phase 2 (deterministic guardrails)'s characterization check (C4) proved one specific mutation — reverting a fix — makes its test fail on the parent commit; **folded into this phase 2026-08-16** rather than built as separate `commit-guard.sh` machinery (see Phase 2's retired characterization section for the transferred design questions). The dropped test-weakening check (§ Dropped) (flagged, not built) wanted to catch tests being weakened after the fact — deletions, added skips. A scoped mutation check generalizes both: instead of one hand-picked revert or watching a diff for deletions, it directly measures whether the test just written would catch an arbitrary small break in the code just written, at the moment both exist together.

- [ ] **Reach both Iron Law fix-loop consumers, not just the RED→GREEN authoring path** — mirrors Phase 9's own same-day extension from one fix loop to both. `build-tdd-agent` gets the mutation step below on its normal RED→GREEN sequence *and* on fix-loop re-entry (Steps 7/8); `build-batch-test-agent` (Step 6) gets the equivalent step after its own fix is confirmed passing. This is what makes the C4 fold sound rather than a coverage regression: C4 fired on any fix commit touching a test file, so the mutation check needs to fire everywhere a fix can originate, not only on first-pass TDD authorship. A fix-loop re-entry's "parent state" — the code before this iteration's fix — is the same parent-commit revert C4 checked; no separate mutant needs generating for it.
- [ ] **Add a step 5 to `agents/build-tdd-agent.md`'s RED→GREEN sequence** (`:24-28`): after GREEN is confirmed, mutate the implementation just written and re-run only the tests just written against each mutant. Report `MUTATION: [N]/[M] mutants killed`, the same shape as the existing `RED CONFIRMED` / `GREEN` lines (`:36,39`) — one more deterministic fact about the code before the phase closes.
- [ ] **Scope strictly to the diff — never the full module or the full suite.** Mutate only the lines just implemented; run only the tests just written for it (or the smallest test file(s) covering them). This keeps the cost bounded to "one extra scoped test run per mutant" even summed across every mutant a fix or a TDD cycle generates, not a full-suite sweep repeated per mutant.
- [ ] **Pick the mutation tool per language, the same way Step 7 already resolves build/lint commands.** `mutmut` (Python) is the candidate Story Complete's own notes already name; Stryker (JS/TS), PIT (Java), `cargo-mutants` (Rust), `go-mutesting`/`gremlins` (Go) cover the rest. Discover by the same convention `context/build-steps/step7-integration-verification.md`'s language table already uses — do not invent a second lookup mechanism.
- [ ] **Decide the survived-mutant contract before wiring it in.** Candidates: block GREEN from being reported complete until survivors are addressed (Tier 0, no-override, matches commit-guard's own doctrine); or log survivors into the phase's Execution State as a code-review finding, non-blocking at first pass. The no-override precedent (`scripts/commit-guard.sh:13`, *"a gate the caller can self-waive is not a gate"*) argues for the former; the cost of a wrong call this early argues for proving it non-blocking first. Settle explicitly, don't default into either.
- [ ] **Keep this separate from the NFR quality-dimensions work in § Blocked.** That release report is about undeclared NFR dimensions across an entire version; this is a per-phase, per-test check that exists whether or not that work is ever built. Do not gate this item's progress on the NFR quality-dimensions work's prerequisite decision.
- [ ] **A full-codebase sweep remains a separate, secondary use** — auditing the existing suite's trustworthiness where no phase-scoped check ever ran (legacy code, or code written before this item exists). That's a one-off or periodic diagnostic, closer to how Story Complete's own bug-hunt notes used `mutmut` — aim it at a suspect module, not a standing gate. Worth a line in the NFR quality-dimensions report if that work gets built, but not a reason to wait on building it here.
- [ ] **Documentation standard for what a hardening run leaves behind — applies to the sweep above, whenever it's run.** Mutants are ephemeral: generated and killed in a throwaway context, then discarded, same as any other harness finding is never the raw scratch work. What persists is metadata about the run, mirroring how Phase 28 and the NFR quality-dimensions work in § Blocked already treat their own findings (report + log + trend, not code): a mutation score report (score, killed/survived counts, per-file breakdown) archived as a CI artifact, never committed as source; survivors as the actual signal — killed mutants just confirm existing coverage and are discardable, survivors get logged (line ref + diff snippet + what the suite missed) in the report or as a backlog item; a lightweight score-trend record per run/module, the same shape as a coverage trend line; and the mutation config itself (mutators, excluded files/lines, one justification per exclusion) as the only durable in-repo artifact. One narrow, explicitly bounded exception: a handful of curated survived-then-fixed mutants may be kept as regression tests, tagged `// regression: killed mutant that flipped this boolean` — not license to commit mutants at scale. No branch, worktree, or PR should ever carry the full generated-mutant set; combinatorial volume, no review value.

---

## Phase 26 — Prose polish

Mechanical correctness and register, deliberately scheduled after the graph phases: polishing
prose in files Phases 7 and 23 are about to restructure is rework, and 194 of the terminology
occurrences sit in text Phase 7 deletes.

**Grammar and syntax came back sound** — zero doubled words across the whole surface, no encoding
damage, no article-agreement errors. A sampled close read found complete sentences, consistent
tense, and correct punctuation. The defects are a different class than expected: unreadable
sentence length and terminology drift.

- [x] **`subagent` is spelled three ways.** **Shipped.** Standardized every hyphenated
  `sub-agent`/`Sub-Agent`/`Sub-agent` variant to `subagent`/`Subagent` across 53 files (243
  occurrences, more than the original 194 count since content had grown since it was taken) —
  Claude Code's own documentation uses `subagent`, so the prose now matches the platform it
  targets. Two things deliberately left untouched: `scripts/agent-registry-guard.sh`'s citation
  of the real doc URL `https://code.claude.com/docs/en/sub-agents.md` (the path is hyphenated;
  changing it would break the link), and `CHANGELOG.md`'s past entries (historical record, not
  rewritten for style). `docs/user-guide.md`'s `## 9.` heading and its TOC anchor moved together
  since both were the same literal substring.
- [x] **`Memory Bank` vs `memory bank`** — 112 capitalized against 56 lowercase. ~~Pick one: capitalized when naming the product concept, lowercase when describing the directory, applied consistently.~~ Moot: `docs/rebrand-memory-bank-to-sparkle-state` (2026-08-12) retired the term itself in favor of "Memory," applying the same capitalized-concept/lowercase-generic split to the replacement rather than fixing the original's inconsistency in place.

- [x] **95 sentences run over 60 words**, concentrated in `commands/c4.md` — the worst was line 991 at **169 words**, with three more above 75 in the same file. **Shipped, and mostly already gone by the time this ran.** The original count predates Phase 11's file-splitting (`c4.md` 1,054 → 805 lines, its largest section moved to `context/c4-steps/step5-container.md`) and Phase 7's prologue deletion (net −920 lines across `commands/`), both of which carried off most of the flagged length as a side effect. Re-scanning the three named files found only two sentences left over 50 words — `c4.md`'s Step 4 lifecycle-reconciliation bullet (56 words, four sequential actions run together) and `ship.md`'s `learn.rules-extract` Core-State-routing sentence (55 words, two branching cases run together) — both split into shorter sentences with no content lost; `build.md` had none over the threshold. These are grammatical, which is why no mechanical check flags them, but they are instructions a model has to parse precisely and a human has to maintain. The merely-long remainder was left alone, per the item's own scope.

Stated plainly so the coverage isn't overestimated. Mechanical detection catches doubled words, unbalanced fences, encoding damage, broken paths, terminology drift, and sentence length. It cannot catch awkward phrasing, unclear antecedents, subject–verb disagreement across a long clause, or a sentence that is grammatical but says the wrong thing. A genuine full-prose read of 32,000 lines is a separate, larger job — worth scoping only if the fixes above turn up more than they should.

Shard 1 of the full prose read (`commands/`, 19 files) completed 2026-08-05. **Five findings, all class 1 — grammatical prose that misdescribes the system.** Zero unclear antecedents, zero ambiguous instructions, zero awkward phrasing met the bar; 15 of 19 files were clean.

That distribution is the useful result. The writing is not the problem — **the files disagree with each other**, and each disagreement is a place an agent picks the wrong branch and does the wrong work. Fix these before any prose-polish pass.

Shard 1 of the full prose read (`commands/`, 19 files) completed 2026-08-05; its five contradiction findings are fixed — see `CHANGELOG.md`.

**The remaining surface (`agents/`, `context/`, `templates/`) is done, under Lens 5 (Phase 44) rather
than the original plain-grammar brief** — `.untracked/lens5-prose-read-brief.md` superseded
`.untracked/full-prose-read-brief.md` for these shards once the lens shipped, adding the no-op test,
negation pitfall, information hierarchy, context-pointer wording, and leading-words checks on top of
Shard 1's class-1 (grammatical-but-wrong) check. Four shards, all complete, none of their findings fixed
yet:

- [x] **Shard 1 (Lens 5) — `agents/`, 40 files.** 12 findings, all fixed. **Shipped 2026-08-24** — see
      `CHANGELOG.md`. Full findings (historical): `.untracked/lens5-shard1-agents-report.md`.
- [x] **Shard 2 (Lens 5) — `context/*.md` top-level, 36 files.** 8 findings, all fixed. **Shipped
      2026-08-24** — see `CHANGELOG.md`. Full findings (historical):
      `.untracked/lens5-shard2-context-top-report.md`.
- [x] **Shard 3 (Lens 5) — `context/{levels,build-steps,init,c4-steps}/`, 29 files.** 18 findings, all
      fixed. **Shipped 2026-08-24** — see `CHANGELOG.md`. Full findings (historical):
      `.untracked/lens5-shard3-context-subdirs-report.md`.
- [x] **Shard 4 (Lens 5) — `templates/`, 28 Markdown + 4 non-Markdown files.** 5 findings, all fixed.
      **Shipped 2026-08-24** — see `CHANGELOG.md`. Full findings (historical):
      `.untracked/lens5-shard4-templates-report.md`.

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
- [ ] **Evaluate `/sparkle:ship` as a decomposition candidate once the metric exists.** `commands/ship.md` (745 lines as of the Phase 24 rename/restructure — verify current count before acting) is a mechanical, well-defined pipeline that dispatches no subagent at all — its `learn.rules-extract` section (`:230–319`) extracts learnings from a reflection doc, merges overlapping rule files, expires stale bullets, promotes validated rules, prunes long files, and reindexes, entirely inline in the main conversation. That is the same shape of work already isolated elsewhere (`c4-glossary-aggregator-agent` for file-merging, `build-documentation-agent` for doc updates) — ship just never got one. A real candidate by the metric above (batch text-processing, easy to summarize on return), but **do not build it without the measurement** — same discipline as the line below.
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

- [ ] **Audit numbered-step density against how fragile each sequence is.** `build-orchestrator-agent` (30 step blocks) and `commands/init.md` (27) are orchestration and bootstrap where order genuinely matters — prescriptive scripts are correct there and should stay. `build-documentation-agent` at 36 numbered steps for what is largely writing files is the suspicious one: scripting a judgment task over-constrains it, and over-prescriptive scaffolding is documented to *reduce* output quality on the current models. Check each against the test: would the task break if the steps ran in a different order? If not, state the outcome and constraints instead.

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

- [ ] **Add an evaluative pass over `memory-bank/c4/*`** — duplication and near-duplication across components, conceptual unbundling candidates, shared-substrate opportunities, capability decomposition, Ubiquitous Language drift. A **consumer of existing artifacts, not a new codebase walker**; the expensive walking is already done and cached by content hash.
- [ ] **Emit markdown into the memory bank**, not HTML. A report Sparkle writes has to be readable by `/sparkle:plan`, diffable in a PR, and greppable — HTML is none of those. (The standalone skill's HTML form stays as-is; that is a human-consumption format and a different product.)
- [ ] **Hang it on the version boundary in `/sparkle:roadmap`.** `memory-bank/roadmap/versions/` already exists, and a domain-health pass at a version boundary produces exactly what the next version's roadmap takes as input — the same relationship 17c has to a single task, two altitudes up.
- [ ] **Feed Phase 16 (glossary teeth) from it.** The glossary-drift half of this analysis is the same question Phase 16 (glossary teeth)'s linter asks; the version-boundary pass is where newly-observed terms get proposed for ratification rather than accumulating as violations.

---

## Phase 30 — C4 as the SDLC spine: progressive artifacts gate discovery and development, not just the creative phase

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

**Where it sits on the graph.** Two new nodes, both schema-compatible with the already-shipped graph (`ROADMAP.md` Phases 6/7/20/24 — new node ids and edges, no change to the lane list or node-kind vocabulary in `docs/workflow-graph-design.md` §3):

- `spec.c4-gate` (kind: `gate`) — inserted between `spec.plan-gate` and `spec.design-fork`. Reads the task file's `**C4 Constructs**` field, resolves each slug against `.sparkle/c4/`. All resolve → continue. Any miss → route to `spec.c4-retrofit`. `skip_when: complexity_level_1` for the Container/Context check (Code-level linkage still runs, per the table above, but through `build.phase-gate`'s cheaper path, not this gate).
- `spec.c4-retrofit` (kind: `work`) — dispatches the bottom-up scoped walk or the top-down DSL seam per the linkage mechanism above, then loops back to `spec.c4-gate` for re-resolution. Bounded like every other loop in the graph (a ceiling, not an unbounded retry — same discipline `build.batch-each` already applies).
- `build.phase-gate` (existing node, `graph/workflow-graph.yaml:360`) gains a Component/Code-level refresh step: dispatch `/sparkle:c4 --refresh-from component --scope <phase's touched paths>` before the phase closes, piggybacking on `build-documentation-agent`'s existing post-phase memory-update dispatch rather than adding a new agent call.

**Review as a C4 stack — settled 2026-08-19, specified in `pr-conventions.md` § 2.6.** Not one summary beat but altitude-scaled, conditional content: each C4 level a change reached (Component / Container / Context — Code is what the existing diff already covers) gets its own minimum write-up, sourced from the `/sparkle:c4` manifest's before/after hashes, never hand-typed. A level the change never reached is **omitted, not stubbed** — the same convention `task-template.md` already uses for its Feature-Type-conditional blocks, which is what keeps this from being the four-heading-always-renders checklist shape `pr-conventions.md` § 1.3 already rejected once (`ROADMAP.md` Phase 1b's history). A routine bugfix renders nothing here; a new bounded context renders all three rows, deepest at whichever altitude the actual decision lived.

**Rollout discipline — advisory before hard gate, per Lens 1's own measurement requirement.** `spec.c4-gate` ships first as `halt_on_fail: false` — it reports an unresolved construct in the run output and lets `spec.c4-retrofit` fire automatically, but does not block a task that skips linkage entirely during the rollout window. Flipping to `halt_on_fail: true` is a **separate, later decision**, made only after Phase 14's benchmark harness has measured the added cycle time against the reviewer-load reduction Lens 4's Route section predicts — the same "name the turns-removed measurement, or record it as a candidate pending that measurement" discipline `guiding-principles.md` § Lens 1 already requires of any new decomposition. Added to the dependency spine: **30's hard-gate promotion is blocked on 14.**

- [ ] **Add a `**C4 Constructs**` header field to `task-template.md`**, alongside `**Roadmap**` — one or more slugs referencing `.sparkle/c4/c4-context.md` / `c4-container.md` / `c4-component-*.md` entries, or `N/A — Level 1 (code-level only)`.
- [ ] **Add taxonomy rule T-011** (`context/taxonomy-linter.md`, next available slot after T-010): the field must be present and non-empty for Level 2+ tasks; ERROR severity, same enforcement path as T-002/T-005 — a script check, not a reviewer's judgment call, per the determinism ladder's placement test.
- [ ] **Add `spec.c4-gate` and `spec.c4-retrofit` to `graph/workflow-graph.yaml`**, per the placement and `skip_when` rules above. Validate with `scripts/graph-validator.sh` before merging — the graph cannot mean one thing to the file and another to a reader.
- [ ] **Extend `build.phase-gate`'s dispatch to include the scoped Component/Code refresh**, reusing `build-documentation-agent`'s existing post-phase call rather than adding a new dispatch point.
- [ ] **Give `/sparkle:design`'s architecture agent a top-down C4 seam, authored as Structurizr DSL.** When a task's blast radius touches a new or existing bounded context (per the glossary), have `design-architecture-agent` draft or update the Context/Container structure for that work as DSL, **not** hand-written markdown — this is the direct fix for Finding 1/2 (decide the boundary before code) using the format Finding 3 identifies as the closest fit, rather than reinventing a second Context/Container authoring convention natively. This is `spec.c4-retrofit`'s top-down path.
- [ ] **Export DSL → Mermaid via `structurizr-cli` and embed the output in the existing C4 markdown templates.** No new format for any agent to read; the templates already contain the same Mermaid C4 macro vocabulary the exporter emits.
- [ ] **Reconcile forward-declared boundaries against the bottom-up walk, using the mechanism that already exists.** When C4 re-walks a directory the task touched, diff the inferred container/bounded-context against the one `/sparkle:design` declared going in via DSL. A mismatch is a real signal — feed it into `c4-verifier-agent`'s existing drift report rather than building a second one.
- [ ] **Spike the specific pattern above, not a generic "evaluate Structurizr."** Per Finding 3, what needs checking is narrower than a tool-adoption call: (a) the CLI/Java footprint in CI and local dev, (b) whether an LLM agent authors correct, buildable DSL reliably, (c) whether the exported Mermaid is a drop-in match for the templates' existing macro usage. Route through `/sparkle:research` and an ADOPT/BORROW/TRAP/DEFER verdict — this is exactly the evidence-gated decision that machinery exists for.
- [ ] **Do not use Structurizr, or any generation step, on the bottom-up brownfield walk (`c4-code`/`c4-component`).** That pipeline infers structure from code that already exists; Structurizr authors structure prospectively. The two are complementary, not substitutable — scope the spike to the top-down/creative seam only.
- [x] **Specify the altitude-scaled Architecture Impact block in `pr-conventions.md` § 2.6.** *(Documented 2026-08-19 — the convention, the per-level minimum-content table, and the omit-when-unreached rule are written; the generation source and the blocking check are not.)*
- [ ] **Wire body composition to actually populate § 2.6** once `spec.c4-gate`'s manifest-diff plumbing exists — `/sparkle:ship`'s body-assembly step (`context/archive/merge-and-pr.md`) reads the pre/post manifest hashes for the task's linked C4 Constructs and renders only the rows that changed.
- [ ] **Add the `pr-body-guard.sh` blocking check** — a claimed level must match the manifest diff, an omitted level must correspond to an actually-unchanged hash — only after the above is reliably derivable. Do not ship a checkable field before the thing that checks it exists.
- [ ] **Ship `spec.c4-gate` advisory-only first** (`halt_on_fail: false`); do not flip to a hard block until Phase 14 has measured it. This is the phase's single biggest cost risk, and the rollout is the mitigation, not a footnote.
- [x] **Record the Story Complete/C4 vocabulary question as an open item under Phase 19**, not a Phase 30 deliverable. **Done 2026-08-23** — relocated to Phase 19's own checklist; the resolution itself still waits on Seam 4 landing, tracked there now, not here.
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

- [ ] **Teach `/sparkle:init` to layer CLAUDE.md by directory.** `templates/CLAUDE-template.md` produces exactly one root file, with no mention of subdirectories, packages, or monorepos. That is the specific anti-pattern the guidance opens with: a single root file either grows to cover every subsystem or stays too generic to help. Init already detects project structure during brownfield exploration — it should offer a per-package file when it finds one.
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

Audited 2026-08-10, prompted by a vendor-lock-in assessment of the plugin against Claude Code and Anthropic's model lineup. `docs/guiding-principles.md` Lens 3 is the standard this phase checks against — a different axis from Lenses 1-2, neither of which asks what happens to Sparkle under a different model vendor or a different agentic harness. The core finding: the plugin's actual workflow content (git-based state, memory-bank schema, TDD/C4/UAT methodology prose) is already vendor-neutral; the coupling is concentrated in the dispatch control-flow contract, the packaging/hook mechanics, and unrouted vendor literals repeated across the file tree.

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
- [ ] **At archive (`commands/ship.md` / `context/archive/merge-and-pr.md`), include `Closes #<issue>` in the generated PR body** when the task has a linked issue, so GitHub's native auto-close does the completion sync — no polling, no webhook, no new failure mode to handle.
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
command a consumer project can already wire into `/sparkle:verify` Step 2a — no new Sparkle
mechanism needed, same reasoning Phase 33 applies to project-specific tooling generally.
Property-based testing is genuinely absent, but deciding *which* functions warrant a property
test (versus example-based) is a per-case judgment call, the kind this document's own placement
test reserves for Tier 3 — already `build-tdd-agent`'s and the code reviewer's job, not a new
gate. Real-time test generation before implementation is, verbatim, what `build-tdd-agent`'s
RED→GREEN sequence already does.

- [ ] **Promote OpenAPI/GraphQL schema validation from a self-reported checkbox to a Tier 0
      script check.** Resolve the validation command from `technology.md` (same resolution
      pattern `/sparkle:verify` Step 2 already uses for lint/build/test), run it in
      `build-verifier-agent`'s Step 7 pass, hard-block on non-zero exit — no override flag, same
      no-override convention as every other Tier 0 gate in this roadmap. Delete the two
      checkbox lines this replaces (`api-rest-requirements.md:355`,
      `build-code-reviewer-agent.md:332`) rather than leaving them to duplicate the script.
- [ ] **Add a dependency-direction check as a new, opt-in convention**, not a hardwired script —
      unlike file-existence or taxonomy checks, layering rules are project-specific (which
      layer may import which) and language-specific (dependency-cruiser for JS/TS,
      import-linter for Python, ArchUnit for Java, `go vet`/depguard for Go). Add a `## Layering
      Rules` field to `architecture-template.md` for a project to declare its rule and the tool
      that enforces it; when populated, `/sparkle:verify` and `build-verifier-agent` Step 7 run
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

- [ ] **Place the node between `spec.plan` and `spec.plan-gate`**, gated the same way
      `spec.design-fork` already is: a `spec.constraint-fork` (`decided_by: state`) deciding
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

**This is not the deprioritized "unattended `auto-build` hardening" item** (§ Blocked, below),
though it shares Lens 2 §5's vocabulary. That blocked entry is a *blast-radius* circuit
breaker — files touched/deleted looking anomalous mid-run — scoped to `/sparkle:auto-build`'s
no-human-until-the-end mode, and Marc deliberately deprioritized it 2026-08-08 because the
default is human-in-the-loop, not unattended autonomy. This phase is a *spend* circuit breaker,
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
  `hooks/workflow-transition-guard.sh` already uses as a backstop. A budget guard for the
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
  That is the same "position is recorded, not lost" property Sparkle's own workflow-graph
  provenance ledger already gives every interruption (`context/workflow-graph.md`) — a
  budget-triggered halt should be that, not a bare process kill.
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
workflow-graph node entry is timestamped in the work item's provenance ledger (Phase 6), so "N
turns or $X spent since the last `entered`/`completed` row" is a Tier 0 query over data that
already exists, not a new tracking system. High spend *with* ledger movement is a large phase;
high spend *without* it is the runaway signature — the same "replace a judgment with a check"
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
- [ ] **Add the "spend since last ledger movement" check as a Tier 0 script**, reading the same
      provenance list `scripts/provenance-validator.sh` already parses — advisory first (log to
      the futures ledger, Phase 5's precedent for "measure before gating"), promoted to a hard
      `PreToolUse` block once the false-positive rate is known, the same promotion path Phase 5
      itself declined to skip.
- [ ] **On a hard trip, halt the same way an interruption already halts** — an `entered`-no-
      `completed` provenance row, not a bare kill — so `/sparkle:go` resumption picks it up for
      free rather than needing a second recovery path.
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

**Not worth building:** a bespoke token-counting/accounting layer inside Sparkle — the CLI and
API already report usage (`--output-format json`'s cost fields, `response.usage`), and
duplicating that is the same mistake Phase 33 already declines elsewhere (don't bundle what the
platform already gives you). Also not worth building: tripping on every individual tool call
inside a subagent's own turn — the granularity that matches how Sparkle actually loses money is
per-dispatch and per-phase, not per-`Bash`-call.

---

## Phase 44 — Agent-facing prose craft (Lens 5) and its lens for Phase 26's remaining shards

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

- [x] **Add Lens 5 — Agent-Facing Prose Craft to `docs/guiding-principles.md`**, following the
      exact Lens 1-4 template. **Shipped.** Covers all five named checks — Context Pointers,
      Information Hierarchy, the no-op test, the negation pitfall, and Leading Words — each with
      the standard Principle/Why/How-to-check-it-holds template, plus the Scope line's lens count.
      Verified the source skill's actual text (not just the ROADMAP summary above) via
      `gh api repos/mattpocock/skills/contents/skills/productivity/writing-for-agents/SKILL.md`
      before writing each check, per `CLAUDE.md`'s citation rule. Leading Words uses `test seam`
      as the worked example, cites `Phase 50` (not yet shipped) as the forward-looking instance,
      and names the `Seam 1`–`4` collision explicitly as a live failure-mode example.
- [x] **Update § Applying these principles' step 6** (the lens-to-phase mapping) to add Lens 5 →
      Phase 26. **Shipped**, and also updated the header's `Related` line and Scope sentence to
      match (both were the same mapping restated a second place — left out of sync would have been
      the exact defect Lens 1's own Reduce principle flags).
- [x] **Apply Lens 5 as the analytical lens for Phase 26's still-open remaining shards**
      (`agents/` ~12,200 lines, `context/` ~9,600, `templates/`) rather than a plain grammar read.
      **Shipped 2026-08-24.** Four shards run per `.untracked/lens5-prose-read-brief.md`:
      `agents/`, `context/*.md` top-level, `context/{levels,build-steps,init,c4-steps}/`, and
      `templates/` — 43 findings total (30 class 1, 4 class 2, 5 class 3, 2 class 4, 0 class 5,
      0 class 6), logged against Phase 26 with per-shard summaries and pointers to the full reports.
      None of the findings are fixed yet — that is separate follow-up work, tracked in Phase 26.
- [x] **Do not duplicate Lens 1.** Lens 1 asks *should this load at all, for this command*; Lens 5
      asks *given that it loads, is it placed correctly and is every sentence earning its place* —
      a finer-grained question inside files Lens 1 has already scoped in, not a second pass over
      the same question. **Satisfied by construction**: Lens 5's own opening paragraph states this
      distinction explicitly, and Context Pointers/Information Hierarchy build directly on Lens 1's
      Reduce/Offload rather than restating them.

---

## Phase 45 — Code review smell baseline: the missing nine

Added 2026-08-23, from a review of [mattpocock/skills'
`code-review`](https://github.com/mattpocock/skills/blob/main/skills/engineering/code-review/SKILL.md),
which carries a fixed 12-item Fowler smell baseline (citing *Refactoring* ch.3) as a fallback
whenever a repo documents no standards of its own. `agents/build-code-reviewer-agent.md`'s own
"Code Smell Detection" section carries 6 (God Object/Function, Shotgun Surgery, Feature Envy,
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

Added 2026-08-23, from a review of [mattpocock/skills'
`diagnosing-bugs`](https://github.com/mattpocock/skills/blob/main/skills/engineering/diagnosing-bugs/SKILL.md).
`context/iron-law.md`'s Reproduce phase states the goal — narrow to the smallest command that
re-triggers the failure — but not a catalog of *how* to build one when none exists yet, which is
exactly where the source skill spends most of its own weight: *"Spend disproportionate effort
here... everything else is mechanical"* once the loop exists. This is additive to an already-
shipped phase, not a rewrite: the Iron Law's four-phase structure and its falsifying-observation
discipline are unchanged, and already stronger on hypothesis-elimination rigor than the source.

- [ ] **Add a numbered loop-construction menu** to the Reproduce phase, in roughly the source
      skill's own preference order: failing test at the nearest seam, curl/HTTP script, CLI +
      snapshot diff, headless-browser script, replayed capture, throwaway harness, property/fuzz
      loop, bisection harness, differential loop, human-in-the-loop script as last resort.
- [ ] **Add non-deterministic-bug guidance**: the target is a higher reproduction rate, not a
      clean repro — loop the trigger, parallelize, add stress, narrow timing windows, until the
      flake rate is high enough to debug against.
- [ ] **Add the perf-regression branch** as a named exception to "logs first": establish a
      baseline measurement, then bisect — logs are usually the wrong tool for a timing regression.
- [ ] **Add the tagged-debug-log convention** (a `[DEBUG-xxxx]`-style prefix on every debug log,
      so cleanup is one grep) and a **redaction discipline** for any captured artifact (HAR file,
      log dump, core dump) shown inside a fix loop's own record — write `<REDACTED>` in place of
      secrets, build against env vars so a credential never appears in captured output. This is
      genuinely new: nothing in the current Iron Law addresses secrets riding along in a captured
      artifact.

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
`/sparkle:auto-build`'s fourth tier is unbenchmarked, Phase 27; that UAT findings don't yet feed
the learning loop, Phase 22) that a reader of the user guide never sees.

- [ ] **Add an "It's working if" subsection under each command group** in `user-guide.md` §8: 2-4
      observable signals a human can check without reading source. E.g. for `/sparkle:build`: it
      stopped for your review before committing; the task file's Workflow Provenance ledger shows
      `entered`-then-`completed` rows, not `entered` with no `completed`; TDD showed RED before
      GREEN in the transcript.
- [ ] **Add a "Common questions" subsection per command group, sourced from `ROADMAP.md`'s own
      recorded findings, not invented.** Surfacing that `/sparkle:auto-build`'s fourth tier is
      unbenchmarked (Phase 27) or that `/sparkle:uat` findings don't yet feed the learning loop
      (Phase 22, until fixed) is the same kind of candid limitation mattpocock's docs cite by
      GitHub issue number — Sparkle's equivalent citation is a `ROADMAP.md` phase name, which
      already exists for nearly every open gap worth admitting to a reader.
- [ ] **Build a generator** — mirroring `story-complete/tools/nsm_context.py`'s derivation of
      `docs/AUTHORING-GUIDE.generated.md` from `nsm/meta.*.yaml` — that produces §8's command-
      reference table from `commands/*.md` frontmatter descriptions plus `graph/workflow-graph.yaml`'s
      `does` lines, so the table can't drift from the commands it describes. Stage this after the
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

**Next up.** Added 2026-08-26 and pulled to the front of the queue in the same edit (Marc),
following the precedent Phases 18 and 19 set: the number records when it arrived, not where it
sits. Nothing above it is a prerequisite.

The full design, its three open decisions, and the PR-by-PR execution plan live in
[`docs/lane-mirrored-command-structure-design.md`](docs/lane-mirrored-command-structure-design.md)
— written as the design record so this section stays a queue entry rather than a second copy that
drifts. What follows is only what the queue needs to know.

Sparkle's workflow graph already models the command surface as lanes, but nothing in the file
system or the command names reflects it. What began as a rename pass became a taxonomy redesign
once each command was checked against what it actually does: `creative` and `spike` are jargon,
`uat-init` and `ux-ingest` exist as separate commands only because `/sparkle:init` never grew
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
`/sparkle:uat-init` is `/sparkle:init uat`, `/sparkle:ux-ingest` is `/sparkle:init ux`. Both
merged commands are dispatchers into `context/verify/` and `context/init/`, so `init.md` fell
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
      is preserved below in § *Auto-build rebuild — the punch list, kept*; it is the starting
      spec, not a separate effort.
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
`tools/`. **All 30 are verified by a failing test, none is a code-read guess**, and every
repro is committed under `tests/bug-hunt/` and `tests/python/test_bughunt_*.py`, gated off
behind `SPARKLE_BUGHUNT=1` so the normal suite stays green. Findings, failure scenarios,
fix instructions and the two ⚑ decisions live in
[`.untracked/bug-hunt-2026-08-28.md`](.untracked/bug-hunt-2026-08-28.md) — this entry is
the queue position, not a second copy.

**PR1 jumps the queue.** Phase numbers are execution order everywhere else in this file,
but PR1 closes a bypass that lets a commit land on a protected branch and a credential land
in history, on Sparkle's own happy path. It should be done before anything currently
queued. PR2–PR5 take the position the number implies. This extends the family
Phase 2 — Deterministic guardrails closed on 2026-08-16; the guards it hardened are the
same three files, which is why the sweep started there.

**The un-gating step is the point.** Each fix deletes its own `bug_gate` line (or `skipif`
marker) so today's proof becomes tomorrow's regression test. When the last one is un-gated,
`tests/bug-hunt/gate.sh` is deleted and the cases move into `tests/scripts/` and
`tests/hooks/` beside their siblings.

- [x] **PR1 — the guard bypasses (BUG-01, 02, 03, 23).** **Shipped 2026-09-01** as
      `6.0.2`; see `CHANGELOG.md`. All four let a watched operation
      through unwatched. `VERB` in `protected-branch-guard.sh` and `secrets-scan-guard.sh`
      is derived by grepping a match string that *includes the `-C <path>` argument*, so a
      worktree path containing "push" or "rebase" — `task/add-push-notifications` is a
      realistic slug — mis-types a commit and exits 0. `workflow-transition-guard.sh` reads
      the branch from its own cwd and never looks at `-C` or the payload's `.cwd`, so it
      skips every `git -C "$WT" commit` the build orchestrator makes. And
      `secrets-scan-guard.sh`'s `^\+[^+]` line filter drops added lines whose own first
      character is `+`. One fixture family covers all four: assert each verb and each repo
      is resolved correctly when the path contains every other verb as a substring.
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
- [x] **PR2 — gates that fail open or measure nothing (BUG-13, 15, 18, 21, 22).**
      **Shipped 2026-09-01** as `6.0.3`; see `CHANGELOG.md`. A gate
      that cannot measure must fail closed, which is the rule the rest of this repo already
      follows. `compare.py`'s quality gate reports PASS when `git diff HEAD~1` errors and
      when the SUT is not Python (its globs are hardcoded at the call site despite a
      docstring promising they are config-driven). `taxonomy-sets.sh`'s `_tx_extract` never
      stops at its section boundary, so a taxonomy section with no block of its own adopts a
      later section's allow-list — and the load *succeeds*, because the guard only fires on
      an empty set, never a wrong one. `auto-approve-plugin-reads.sh` reads a payload shape
      no other hook in `hooks.json` uses, so it never fires at all; and when `realpath` is
      unavailable it approves `..` traversal out of the plugin root.
- [x] **PR3 — git path quoting, all four call sites (BUG-04, 05, 29).**
      **Shipped 2026-09-02** as `6.0.5`; see `CHANGELOG.md`. `git ls-files` and
      `git diff-tree` C-quote a non-ASCII path, and every consumer then used the quoted
      string as a filename. `commit-guard.sh` C3 false-*failed* a phase that touched an
      accented file; `glossary-hash.sh` and `structure-scan.sh` silently *dropped* it, so the
      glossary staleness signal never moved and the futures ledger's numbers were quietly
      wrong. Fix is the same everywhere — `-z` plus NUL-delimited reads — but three separate
      files, and the ones that fail silently are in tools nobody re-checks. **This entry
      used to say "all three call sites"; it is four.** `structure-scan.sh` reads git twice
      — once for `ls-files`, once for the `--touched` range that feeds `HOTSPOTS` — and the
      hunt only found the first. The second was found by grep during the fix and is now
      covered by a regression case of its own.
- [x] **PR4 — the benchmark harness under-measures (BUG-24, 25, 26, 14).**
      **Shipped 2026-09-02** as `6.0.6`; see `CHANGELOG.md`. This is the
      cost-measurement tool, so a measurement bug here is the equivalent of a money bug.
      `run_lifecycle` discarded the DECISION_NEEDED re-dispatch's result entirely, and an
      `is_error` on that turn was never checked, so a failed run reported success.
      `_find_status_marker` substring-matched, so a summary saying the run "did not halt"
      aborted it and "BUILD_COMPLETE was never reached" read as success. The rate-limit
      check misfired on any task whose *subject* is rate limiting. And `compare.py` emitted
      a bare `Infinity`, which is not valid JSON. **This entry used to say the re-dispatch's
      "cost and turns never reach the log", implying an under-count; that half is wrong.**
      The re-dispatch resumes the same session, so its spend always landed in the transcript
      `metrics.py` sums from, and nothing downstream reads the log's `cost_usd` at all —
      what was lost was the correctness checking and the phase window, not the money. **And
      it is five defects, not four**: `_find_status_marker` also resolved a two-marker result
      by the order of a hand-written constant rather than by the text, always in the
      false-success direction. That one was found by reading the function during the fix and
      now has a regression case of its own. Every Python repro is un-gated; `gate.sh` stays
      for PR5's shell cases.
- [x] **PR5 — the workflow-GPS misroute (BUG-12), false positives on no-override gates
      (BUG-06, 07, 10, 27), and the cosmetic tail (BUG-08, 09, 11, 16, 17, 19, 20, 28,
      30).** **Shipped 2026-09-02** as `6.0.8`; see `CHANGELOG.md`. BUG-12 led it: the
      duplicated `extract()` now lives once, at `scripts/lib/provenance-extract.awk`,
      because two byte-identical copies is *how* the missing `seeking` reset survived —
      a reader of one file has no reason to think there is a second, and the two scripts
      are explicitly required not to disagree. The four no-override false positives are
      fixed at the level of the wrong assumption rather than the symptom: heading
      comparison right-trims, the rolling-branch check matches a whole token, T-003/T-004
      reuse T-005's bullet prefix, and the worktree path disambiguates on collision
      instead of encoding around it. **Three fixes landed differently than the hunt
      proposed**, all recorded in the changelog: the widened `subagent_type` pattern
      needs a *closing* anchor per alternative or it matches a prefix (it reported the
      documentation placeholder as a dispatch of the non-existent agent `design-`), and
      BUG-28's threshold is a proportional 1.8x rather than the proposed `LIMIT * 2` —
      caught by the suite, not by review: `LIMIT * 2` drops a 950-line file at the default
      limit out of `huge` and fails `structure-scan.test.sh:176`, a test that predates the
      hunt. The `-100` was not a mistake; its being *affine* was, and 1.8x reproduces the
      default's 900 exactly while staying a strict subset of `large` at every limit.
      And BUG-06 is deliberately NOT idempotent for a repeat request on the same branch:
      the hunt proposed that half, an existing test pins the opposite (exit 1, with git's
      own error, because git refuses one branch in two worktrees), and it was caught by a
      full-suite run rather than in isolation — the occupant check only appeared to work
      because `pwd` and `git worktree list --porcelain` spell Windows paths differently
      (`/c/...` vs `C:/...`), so it silently fell through to git's error. **Three of the
      hunt's proposed fixes were wrong in the same way**: each was checked against the
      defect it targets and not against the behaviour already pinned around it. Worth
      remembering before the next hunt's fixes are applied as written.
      The whole `tests/bug-hunt/` tree is green un-gated: `all 72 passed (5 files)`.
- [ ] **Add a `shellcheck` gate to `.github/workflows/tests.yml`.** Infrastructure finding,
      not a defect: the repo is ~24 hand-written shell scripts, `# shellcheck` directives
      already appear in the source, and the tool is consulted by hand but never run. It
      would have caught BUG-17 outright (SC2064) and flagged BUG-20's vicinity (SC2086).
      One line in the workflow; it is a continuous gate, which is why it belongs in CI
      rather than in a hunt.
- [x] **The suite is not green on Windows at HEAD — 25 pre-existing failures.**
      **Shipped 2026-09-01** as `6.0.4`; see `CHANGELOG.md`. `bash tests/run.sh` now
      reports `all 1286 passed (33 files)` on Windows, from `25 failed, 1259 passed`.
      The POSIX-only escape hatch this item offered turned out not to be available:
      only 20 of the 25 were fixture problems (`jq` assumed to be in `/usr/bin`, 19;
      the interpreter named `python3` rather than `sys.executable`, 1). The other five
      were **three defects in shipped code** — `shutil.rmtree` unable to delete a staged
      git repo on Windows, `find_transcript`'s cwd encoding a no-op there, and
      `make_relative_to_home` emitting a mixed-separator home-relative path — and a suite
      declared POSIX-only would simply have hidden them. This item's original diagnosis
      ("`tests/python/` 6 — path separators") was right about two of the six.
      `tests/README.md` gains the platform section either way, because the load-bearing
      fact is that CI checks Linux only.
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
- [x] **Settle the remaining ⚑ decision.** **Settled 2026-09-02 in PR5: hard failure**,
      the hunt's own recommendation and the same verdict the guard already gave. It is
      free, as measured: all 18 `subagent_type` dispatches in the repo are double-quoted,
      so no existing site changes verdict. The implementation needed one correction the
      hunt did not anticipate — each alternative in the widened pattern must be *closed*
      (a quote, or end of line for the bare form), because an open-ended
      `sparkle:[a-z0-9-]+` matches a prefix and reported the documentation placeholder
      `subagent_type: "sparkle:design-<phase>-agent"` as a dispatch of a non-existent
      `design-` agent. The other ⚑ was settled in PR2: when a project supplies no coverage
      globs the quality gate fails closed, reporting `coverage_measured: false` rather
      than defaulting to Python's patterns.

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
- [ ] **Let `verify` run from inside `build.phase-each`.** Today `verify` is only reachable
      after the build loop. Add an optional, budget-bounded per-slice checkpoint edge from the
      phase loop to `verify` so a completed slice can be tested and UAT-walked before the next
      one starts — not a second mandatory gate.
- [ ] **Grow the UAT E2E spec incrementally.** `uat-e2e-spec-writer-agent` (`context/verify/uat.md`) runs once, PASS-only,
      at the end of build. With per-slice verify available, each slice's walker telemetry can
      extend the spec as it lands, so the E2E suite tracks the feature instead of being written
      after it.

Product framing (Sparkle is a maturity system, not a factory): this is not about shipping
faster. It shrinks the distance between a decision and the evidence that it was wrong — the
`replan` signal, which `context/workflow-graph.md` already calls "a learning event about the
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

- [ ] **Adopt Phase 22's decision rule as a roadmap-wide principle, not a Phase 22 line item:**
      when choosing between two improvements, prefer the one that raises the grounding ratio.
      Every item in this phase was found by applying it.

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
where he wants it. Same shape as the `templates/base-standards-template.md` comment-style
item already in this file: a real requirement, not yet actionable without something concrete
to match against.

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

### NFR quality dimensions — needs the "what is a checkable NFR rule?" decision

**Unblocks when:** the first bullet's prerequisite decision is made — and it is the same
prerequisite the NFR INVEST criteria above are blocked on. Solve it once, not twice.

Surfaced 2026-08-08, from a stakeholder-reporting question. **External corroboration, 2026-08-17:** Addy Osmani's ["Agentic Code Quality"](https://addyo.substack.com/p/agentic-code-quality) — "software quality isn't a single metric... think of it as a collection of signals of varying importance to you and your team" — names the same gap from the outside: correctness is one dimension among several (maintainability, performance, security, efficiency, comprehensibility), and none of them collapse into one check. Nothing in Sparkle, or in Story Complete's Continuity arm once Phases 18 and 19 land, produces evidence of software quality across the dimensions a release actually has to answer for — security, performance, accessibility, reliability. `docs/quality-engineering-strategy.md` documents how Sparkle verifies *correctness* (the TDD mandate plus a human review cadence); Continuity (Phase 8 Seam 4) will produce an audited coverage/pass report per story. Both are scoped to functional conformance against a spec. Neither is a security scan, a performance budget, an accessibility check, or a reliability measure, and neither produces anything a stakeholder could read as proof of craftsmanship for a given version.

The gap is real on both sides of the Story Complete seam, not just Sparkle's. Story Complete's own principles disclaim `NFR/Infrastructure` work ("does not manage implementation... does not manage code"), and the `[NFR]`-tagged criteria in § Blocked — *NFR INVEST criteria, needs a task-native rewrite* — are already flagged "not yet buildable as drafted" for the identical reason. There is currently no mechanism, on either side, for declaring that a release was checked for security, performance, accessibility, or reliability — let alone proving it after the fact.

- [ ] **Decide where each NFR dimension gets declared as a checkable rule, before building any report.** Continuity's Layer 3 already covers `rules_in_effect` NFR checks *if* a spec declares them (`object.test-continuity.md`) — but nothing today defines what a security, performance, accessibility, or reliability rule looks like as a spec-checkable artifact, on the Sparkle side or the Story Complete side. This is the same prerequisite the NFR INVEST criteria above are already blocked on; solve it once, not twice.
- [ ] **Do not build a health score before the underlying checks are deterministic.** A composite number over undeclared, unmeasured dimensions is exactly the impressive-looking-but-ungrounded report the original stakeholder question was probing for. If a score ever ships, it must decompose to its components — the same discipline 17b's futures ledger already insists on ("record the components, not just the score") — not hide them behind one number.
- [ ] **Distinguish this from Phase 28.** That phase is structural/architectural health (duplication, coupling, glossary drift) at a version boundary. This phase is verification health (security, performance, accessibility, reliability) at a release boundary. Same cadence, different axis — do not merge them into one report just because both fire at a version boundary.
- [ ] **Scope a release-facing report as the eventual consumer, once the underlying checks exist.** One document per version, written into `memory-bank/`, git-diffable — what was checked, what passed, what's known-untested — not a dashboard. Mirrors 17d's own "markdown into the memory bank, not HTML" call, for the same reason: it has to be readable by Sparkle commands and diffable in a PR, not just presentable.

No queue position until the first bullet's prerequisite decision is made.

---

### Auto-build rebuild — the punch list, kept

**The command itself was removed in v5.0.0 (Phase 52, PR1).** These findings are the reason it
was cut and the specification for bringing it back, so they are kept verbatim rather than
deleted with the code. Every item below still describes a gap a rebuilt unattended mode would
have to close before it ships; nothing here is scheduled.

**Original note, 2026-08-08 (Marc).** The default operating assumption going forward is a **human
in the loop**, not unattended autonomy — "we can always do [the nobody's-watching case] later."
These items apply specifically to `/sparkle:auto-build`'s no-human-until-the-end mode and are
real, but they are not being built now. Left in place rather than deleted because the findings
don't expire — they are the punch list for whenever unattended-mode hardening is prioritized
again, and re-deriving them cold would cost more than leaving them here. `docs/guiding-principles.md`
Lens 2 §7 is unaffected — the principle still states what *should* be true of an unattended run;
this note only says Sparkle isn't building toward it yet.

*File references below (`commands/auto-build.md`, `auto-build-orchestrator-agent.md`) point at
files v5.0.0 deleted. They are line-accurate against the code as it stood when the findings were
made; read them there via `git show v4.26.2:<path>`.*

- [ ] **Gate `/sparkle:auto-build`'s fourth tier behind the benchmark it's missing.** Phase 26 (subagent roster audit) already records the tier as *"projected, not yet benchmarked"* and as the run where *"no human sees it until the end."* Until Phase 5/13a produce that measurement, default `auto-build` to a mode with a checkpoint between phases rather than none — the inverse of shipping an unproven capability as the autonomous flagship with no human checkpoint mid-run.
- [ ] **Add an anomaly circuit breaker to unattended `auto-build` runs.** Checked `auto-build-orchestrator-agent.md` and `context/phase-gates.md` for any blast-radius/diff-size check — none exists. Combined with the earlier finding that "no human sees it until the end" is by design, nothing would pause an in-progress run early if a phase's actual diff looked anomalous (far more files touched or deleted than the phase plan implied).
**Fourth pass, 2026-08-08 — `/sparkle:auto-build` assessed against `docs/guiding-principles.md` Lens 2 §7 (human-in-the-loop cadence), added this pass:**

- [ ] **No checkpoint mode exists at all — the gap is the option, not the default.** `commands/auto-build.md:3` — `argument-hint: <slug> [--offline] [--fresh]`, no flag to opt into a per-phase pause. `auto-build-orchestrator-agent.md` Step 3 states the design outright: *"No human pause between phases."* This sharpens the second-pass item above ("default auto-build to a mode with a checkpoint between phases rather than none") — there is currently nothing to default *to*; the mode itself doesn't exist yet.
- [ ] **The one proactive human touchpoint fires before the run goes autonomous, never during.** `auto-build-orchestrator-agent.md:188` names Step 2 (the pre-flight plan scan) *"the one human touch-point"* — and it only catches contradictions in the plan, not anything discovered while building. After that, Step 3 is explicit: *"No human pause between phases."*
- [ ] **A halt with fixable Critical/Important findings burns its full retry budget before reaching a human, regardless of severity.** `auto-build-orchestrator-agent.md:284–299` (Step 3.3, Halt Trigger 2): the phase-review gate always spends 3 remediation attempts before escalating — a credential leak found on remediation attempt 1 gets the identical three-strikes treatment as a formatting nit. This is the same defect the third pass already named for `build-code-reviewer-agent.md:955-964`, recurring one layer up: the auto-build phase-review gate has the identical non-severity-aware retry-before-escalate shape, so fixing the inner agent alone won't close it at the orchestration layer.
- [ ] **Final review reaches the human only after the entire run is over.** `auto-build-orchestrator-agent.md:352-353`: Critical/Important findings from the whole-branch review are *"surfaced to the human in the return... they do NOT trigger further autonomous building (the run has ended)."* Consistent with the already-flagged missing anomaly circuit breaker — cadence is zero until full completion in every mode that exists today, which is the terminal case Lens 2 §7 names directly.

These four are one finding at two altitudes, not four independent ones: **the checkpoint mode itself needs building** (item 1) **and severity needs a lane that bypasses it once built** (items 2–4) — sequence accordingly, checkpoint mode first.

**Deprioritized 2026-08-08 (Marc).** The default operating assumption going forward is a **human in the loop**, not unattended autonomy — "we can always do [the nobody's-watching case] later." These four items apply specifically to `/sparkle:auto-build`'s no-human-until-the-end mode and are real, but they are not being built now. Left in place rather than deleted because the findings don't expire — they're the punch list for whenever unattended-mode hardening is prioritized again, and re-deriving them cold would cost more than leaving them here. Guiding-principles.md Lens 2 §7 is unaffected by this — the principle still states what *should* be true of an unattended run; this note only says Sparkle isn't building toward it yet.

---

### `base-standards-template.md`'s comment-style prose — needs Marc's voice, not a generic one

**Unblocks when:** Marc supplies a voice sample to write to — existing prose of his the section should sound like, or a direct description of register/tone — so the rewrite has something concrete to match instead of guessing.

Added 2026-08-12. `templates/base-standards-template.md` (scaffolded into every project by `/sparkle:init` as of this same change) states a formal WHY-not-WHAT comment policy — the previous `## Documentation` section was three generic bullets and said nothing about when a comment is warranted or what it should read like. The replacement fixes the substance gap but is written in a generic formal-standards voice, not Marc's. He asked for it in his own voice and deferred that specifically to this item rather than blocking the scaffolding work on it.

- [ ] Capture a voice sample from Marc (pointer to existing prose he wants mirrored, or an explicit tone/register description).
- [ ] Rewrite `templates/base-standards-template.md`'s `## Comments` section to match; re-sync `docs/agent-rules-examples.md`'s copy of the same block so the two don't drift.

---

## Open questions

Carried from `.untracked/sparkle-determinism-design-2026-08-05.md`; each blocks a specific item above.

- [ ] **Does the graph carry enough to answer "Independent"?** Node-set intersection assumes tasks declare their nodes up front. Needs a re-check at phase boundaries if nodes are discovered mid-build. *(Blocks § Blocked — NFR INVEST criteria.)*
- [ ] **What is the "Small" threshold and who sets it?** Blast radius gives a number; the cut-off is policy. Config key, or derived from telemetry once Phases 15 and 17 land. *(Blocks § Blocked — NFR INVEST criteria.)*
- [ ] **C4's cost on large suites.** Cheap for unit tests, expensive if a fix touches an integration suite. *(Blocks Phase 2 (deterministic guardrails) scoping.)*
- [x] **Does the Iron Law restructure fight Phase 23's "delete verification scaffolding"?** **Settled 2026-08-16, no.** The line that decides it: Phase 23 deletes an instruction to confirm something the model *just did*; Phase 9 adds an instruction to find something out *before it acts*, when there is no output to re-check yet. Where the two touch — replacing the prose "address root cause not symptoms" with a script that checks the record — they agree, because that is Phase 23's own "the gate stays, the double-check goes." Recorded as a scoping note at the head of Phase 23 so the deletion pass reads it in place.

---

## Dropped — recorded so they are not re-derived

Not done, not scheduled, and deliberately so. Each was a real finding whose motivation was later
removed; the reasoning is kept because the alternative is someone re-discovering the item and
re-arguing it from scratch.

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

### Wardley Mapping

Recommended DEFER 2026-08-09, with the reasoning kept so the question isn't re-raised without new
evidence. The judgment Wardley's evolution axis formalizes — genesis / custom-built / product /
commodity, i.e. build vs. buy — is already made, qualitatively, by the spike system's **ADOPT /
BORROW / TRAP / DEFER** verdicts (`agents/research-synthesis-agent.md:30-37`, evidence-gated per
`:39-41`). Adding a third mapping notation on top of C4 (structure) and the glossary (vocabulary)
needs a concrete recurring question the spike system can't already answer, not a hypothetical one.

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
| 20 (NFR quality) | Blocked — NFR quality dimensions |
| 21 (mutation testing) | 25 — Mutation check in `build-tdd-agent` |
| 22 (vendor neutrality) | 34 — Vendor neutrality |
