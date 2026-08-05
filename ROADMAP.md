# Sparkle Roadmap

Forward-looking work only. Completed items move to `CHANGELOG.md`.

Audited 2026-08-05 across four tracks: model fit (Phases 1–5), native large-codebase features (6), prose quality (7, 7b), and the Story Complete spine (8).

**Phase 0 (delete backwards compatibility) shipped 2026-08-05** — see `CHANGELOG.md`. It removed 1,353 net lines across 51 files, which invalidated line references throughout this file. Refs in Phase 0.5 have been re-verified against disk; refs in Phases 6b and 7 into `commands/init.md`, `commands/doctor.md`, `agents/build-orchestrator-agent.md`, and `templates/CLAUDE-template.md` were corrected where cited. Verify any ref before acting on it.

## Execution order

Phases are grouped by theme; **this is the order to work in**. Two dependencies drive it.

| Order | Do | Why here |
|---:|---|---|
| 1 | **Phase 0.5** — internal contradictions | Five verified places where files disagree and an agent picks the wrong branch. Highest correctness-per-edit in the roadmap; four are single-block fixes. |
| 2 | **Phase 7b** — broken fence, broken paths, one stale v1 path | Correctness, not polish. What Phase 0 didn't delete still misdirects agents. Small. |
| 2 | **Phase 6b template cut** — `CLAUDE-template.md` 631 → ~80 lines | Ships into every consumer project and sits in context every turn. Highest context saving per hour of work in the roadmap, and independent of everything else. |
| 3 | **Phase 1** — register the 13 non-native agents | Cheap, independent, no blockers; removes a read round-trip that multiplies by directory count on C4 runs. |
| 3 | **Phase 5** — install and run it once | **The gate on all measurement.** Phases 2 and 4 are sweeps that need a live baseline; without this they are guesses. Also the first real evidence the plugin works at all. |
| 4 | **Phase 6 telemetry** — OTEL exporter + `skill_activated` | Same setup session as Phase 5. Answers which of the 40 agents ever fire. |
| 5 | **Phase 8 seam 2** — validator + citation audit in the gate | The highest-value structural change in the roadmap and one of the smallest. The whole enforcement thesis in one edit. |
| 6 | **Phase 2 + Phase 4** — effort sweep, cache measurement | Now they have a baseline to sweep against. |
| 7 | **Phase 3** — behavioral prompt edits | Deleting verification scaffolding is safer once Phase 8 seam 2 has installed a deterministic gate to replace it. |
| 8 | **Phase 7** — agent descriptions | Written once, against the final 40-agent roster Phase 0 settled. |
| 9 | **Phase 6 remainder** — worktree sparse-checkout, consumer provisioning | Larger, and worth doing once a real run has shown which parts bite. |
| 10 | **Phase 8 seams 1, 3, 4** | Staged, each proven on real work before the next. Seam 1 supersedes the Phase 4 loading fix — measure in Phase 4, replace here. |

**The two remaining dependencies, stated plainly:** nothing measurable happens before Phase 5; Phase 3's deletions want Phase 8 seam 2's gate in place first. (The third — prose work after Phase 0 — is now satisfied.)

---

## Phase 0.5 — Internal contradictions found by the prose read

Shard 1 of the full prose read (`commands/`, 19 files) completed 2026-08-05. **Five findings, all class 1 — grammatical prose that misdescribes the system.** Zero unclear antecedents, zero ambiguous instructions, zero awkward phrasing met the bar; 15 of 19 files were clean.

That distribution is the useful result. The writing is not the problem — **the files disagree with each other**, and each disagreement is a place an agent picks the wrong branch and does the wrong work. Fix these before any prose-polish pass.

- [ ] **`commands/init.md:59–67` — a duplicated section with contradictory instructions.** Two consecutive blocks both headed "Init-specific tolerances". The first says a non-git repo makes the probe report `is_git_repo: false` and init continues; the second says to **skip discovery entirely**. An agent reading top-to-bottom can follow either. The second block defeats the consolidated-probe design the preceding 30 lines exist to establish. Delete the second block.
- [ ] **`commands/task.md` — the command contradicts its own control flow, in three places.** The Fast Path section (lines 16–37) states that `/sparkle:task` runs the TDD agent **inline** by default, and only hands off to `/sparkle:build` under `--full`. But Step 5 prints `Next likely: /sparkle:build <slug>` — and in every other command in the plugin that breadcrumb is the last line before the command stops. The Workflow Summary diagram and Examples 1 and 3 likewise draw `/sparkle:build` as a separate user-invoked step. An agent following the diagram double-implements or stalls waiting for a step that already ran. Fix the breadcrumb (lines 344–353), the diagram (389–432), and both examples (438–447, 458–466) together — they share one root cause.
- [ ] **`commands/plan.md` — two different routing rules for the same edit.** Step 0.1 (lines 216–222) correctly routes the `roadmap/<feat-slug>.md` `linked_tasks` edit by COLLAPSED-vs-SPLIT mode, and states why: under SPLIT, a feature-branch edit lands on `dev` and is invisible to discovery. Step 2 (333–336) and Step 6 (753–756) then state unconditionally that the same edit "rides on the feature branch," with no SPLIT handling. Following them under SPLIT causes exactly the failure Step 0.1 was written to prevent. Apply Step 0.1's conditional in both places.
- [ ] **`commands/creative.md:639` — troubleshooting advice that contradicts the dispatch model.** It says to "resume the agent with its ID and ask it to complete the missing sections," while the same file (line 321, repeated at each dispatch block from 335) mandates synchronous dispatch and states there are no agent IDs to hold. Dispatch returns and the session is over; there is nothing to resume. Replace with re-dispatching a fresh agent carrying the missing-sections list.
- [ ] **`commands/reflect.md:422` — a hardcoded, usually-false authorship claim.** The commit template emits `Co-Authored-By: Claude Sonnet 4` on every `/sparkle:reflect` run regardless of which model executed it. It is the only hardcoded model name in a commit trailer anywhere in `commands/`, which marks it as a leftover rather than a convention. Drop the line or make it resolve to the executing model. *(Confirmed on disk.)*

**Remaining shards:** `agents/` (~12,200 lines), `context/` (~9,600), `templates/`. Per `.untracked/full-prose-read-brief.md`.

⚠️ **One reported finding was wrong and is recorded here so it is not re-raised.** The reviewing agent noted that the repo's `CLAUDE.md` still carries "Banyan Memory Bank"/`bmb` branding. It does not — the file's first line is `# Sparkle` and it contains zero matches for either term. The agent was working from stale context, not the file on disk. Verify before acting on any cross-shard aside.

---

## Audit baseline — what came back clean

Recording this so the same ground isn't re-covered. The prompt surface is **free of the classic dated-prompt patterns**: no `think step by step`, no `<scratchpad>` instructions, no assistant-turn prefills, no `budget_tokens`, no `temperature`/`top_p`/`top_k`, no deprecated `output_format`. Pressure language is moderate for a 32,000-line surface (24 `CRITICAL`, 174 `MUST`) and not the headline problem.

`context/model-selection-strategy.md` refers to tiers (Haiku / Sonnet / Opus) rather than pinned model IDs, so it did not rot across the 4.x → 5 transition. Keep that convention.

The real findings are about **fit to the current models**, not legacy cruft.

---

## Phase 1 — Model tiering is half-wired

The costliest gap, and the cheapest to close.

- [ ] **Migrate the 13 non-native agents to registered agents.** *Verified against `commands/c4.md:286–296`.* The nine `c4-*` and four `uat-*` files carry no frontmatter (`agents/c4-code-agent.md:1` opens with a heading), so they dispatch as `subagent_type: "general-purpose"` with the prompt instructing them to **read** `${CLAUDE_PLUGIN_ROOT}/agents/<agent>.md` from disk.

  The cost is **not** the model tier — that is set at the dispatch site (`model: "haiku"`), so the README's Haiku claim is honored. The cost is the **extra read turn on every dispatch**, which is exactly the round-trip the 2.0 native-agent work eliminated for the other 27 agents. On a C4 run that dispatches once per source directory, that hop multiplies by directory count. Secondary: no `description` field, which is the interface surface Claude uses to select an agent.

  Fix: add the frontmatter block the build agents use (`agents/build-tdd-agent.md:1–6`) to all thirteen, switch the dispatches to named `subagent_type`, and delete the "read your methodology" prompt lines.
- [ ] Add a consistency check that every agent dispatched as `sparkle:<name>` resolves to an agent file declaring that `name`. This was written ad hoc during the rename and caught nothing — worth keeping as a permanent script precisely because nothing else checks the pairing.

## Phase 2 — Effort levels predate the current ladder

The repo tops out at `effort: high` (15 medium, 9 high, 3 low). Opus 5 and Sonnet 5 both support `xhigh`, and both name it the recommended setting for coding and agentic work.

- [ ] Introduce `xhigh` for the coding and agentic agents — the TDD agent, the batch-test agent, and both orchestrators are the candidates. Give `max_tokens` headroom at that level; the docs warn that `xhigh`/`max` truncate against a budget tuned for a lower level.
- [ ] Run an effort **sweep downward** on the rest. Opus 5's `low` and `medium` are unusually strong, and effort defaults carried over from an earlier model generation rarely transfer. This is a measurement task, not a guess — the sweep is the deliverable.
- [ ] Reserve `max` for nothing by default. It is documented as prone to overthinking and diminishing returns; adopt it only where a sweep shows it wins.

## Phase 3 — Behaviors that changed direction under Opus 5

These are the ones where guidance written for an earlier model now pushes the wrong way. Each is a prompt edit, not a code change.

- [ ] **Delete verification scaffolding.** Opus 5 verifies its own work unprompted, and instructions telling it to verify now cause over-verification — removing them is documented as a straight win with no capability regression. Sparkle has verification woven through `build-orchestrator-agent`, `auto-build-orchestrator-agent`, `commands/build.md`, and the whole `c4-verifier-agent`. Audit each: the *gate* (tests pass / build succeeds) stays, the *instruction to double-check* goes.
- [ ] **Cap delegation.** This one reversed direction: Opus 4.8 under-reached for subagents and needed encouragement; Opus 5 reaches for them freely. `build-orchestrator-agent` carries ~50 delegation references and `commands/creative.md` ~27. Any "delegate more" framing should come out, and an explicit spawn ceiling should go in.
- [ ] **Add a scope-discipline instruction** to the build and TDD agents. Opus 5 can widen a task beyond what was asked; the documented instruction reduces this to near zero without provoking excessive clarifying questions.
- [ ] **Add a corrections instruction** where output is user-facing. Opus 5 narrates its own self-corrections at length, which reads as thrash in a build log.
- [ ] **Check for any path that disables thinking.** With thinking off, Opus 5 can emit a tool call as plain text — the turn succeeds, the call silently never runs, and in an agentic loop that text pollutes later turns. Preferred fix is thinking on at lower effort, not thinking off.

## Phase 4 — Token efficiency

- [ ] Audit conditional loading of the four largest context files — `c4-iac-adapters.md` (21 KB), `observability-requirements.md` (20 KB), `phase-gates.md` (20 KB), `c4-term-extraction.md` (19 KB). Confirm each loads only for the commands that need it; a 21 KB file loaded speculatively is the most expensive kind of mistake in a progressive-loading design.
- [ ] Re-check what is cacheable. Opus 5 halves the minimum cacheable prefix to **512 tokens** (from 1024 on Opus 4.8), so prompt prefixes previously too short to cache now create entries with no code change.
- [ ] Verify cache hits empirically rather than by inspection — `usage.cache_read_input_tokens` at zero across repeated runs means a silent invalidator, and the existing `cacheable-prompt-layout.md` convention has never been measured against a live run.

## Phase 5 — Prove it works

The audit can only inspect. Everything above is a hypothesis until Sparkle runs.

- [ ] Install into one real project and complete a full task lifecycle. Nothing has ever run it; every confidence in this repo is design confidence.
- [ ] Capture telemetry from that run (`templates/claude_telemetry.py` already appends per-session token/turn/latency records) and use it as the baseline for the Phase 2 effort sweep and the Phase 4 cache work.
- [ ] Re-run this audit after the first real run. Prompts are per-model artifacts; each new model release is the trigger to run it again.

## Phase 6 — Adopt the native large-codebase features

Audited against [Set up Claude Code in a monorepo or large codebase](https://code.claude.com/docs/en/large-codebases) on 2026-08-05. Sparkle is a plugin, so every item lands twice: on Sparkle's own 32,000-line repo, and — more importantly — on what Sparkle *provisions into consumer projects*. A consumer running Sparkle on a monorepo inherits Sparkle's choices.

**Six native features have zero references anywhere in the repo:** `claudeMdExcludes`, `worktree.sparsePaths`, `worktree.symlinkDirectories`, `permissions.additionalDirectories`, `--add-dir`, and path-scoped `.claude/rules/`. Sparkle reimplements parts of what these do in prose, and skips the rest.

### Worktrees — the sharpest gap

- [ ] **Sparse-checkout the worktrees Sparkle creates.** `context/git-operations.md` shells out to `git worktree add` for every `feature/*` and `task/*` branch, producing a **full tree copy per concurrent feature** under `~/sparkle-wt/<repo-slug>/`. On a large repo with several features in flight that is the single largest disk and setup-time cost in the workflow. ⚠️ Note the native `worktree.sparsePaths` setting **will not fix this on its own** — it governs worktrees *Claude Code* creates (the `--worktree` flag, subagent isolation), not ones a plugin creates by shelling out. Sparkle has to either call `git sparse-checkout` itself after `worktree add`, or hand worktree creation to the native mechanism and inherit the setting.
- [ ] **Symlink heavy dependency directories** rather than duplicating them per worktree (`node_modules`, `vendor`, `.venv`). Same reasoning, same fix location.

### Consumer-project provisioning

- [ ] **Teach `/sparkle:init` to layer CLAUDE.md by directory.** `templates/CLAUDE-template.md` produces exactly one root file, with no mention of subdirectories, packages, or monorepos. That is the specific anti-pattern the guidance opens with: a single root file either grows to cover every subsystem or stays too generic to help. Init already detects project structure during brownfield exploration — it should offer a per-package file when it finds one.
- [ ] **Add `Read` deny rules for checked-in generated and vendored code.** Init's permissions merge is otherwise exemplary (deep-merge, never overwrite, preserves user entries), and it already writes a `deny` array — but nothing blocks `dist/`, `build/`, `*.generated.*`, or vendored SDKs that are committed rather than gitignored.
- [ ] **Recommend a code-intelligence plugin during init.** Symbol lookup through a language server replaces many file reads and greps. Init already detects the ecosystem for dev-tool permissions, so it knows which language server applies.
- [ ] **Handle cross-package access.** Nothing in Sparkle references `additionalDirectories` or `--add-dir`, so a task spanning two packages in a consumer monorepo hits a permission wall the workflow has no answer for.

### Mechanisms Sparkle reinvented

- [ ] **Evaluate `agent-rules/_learned/` against native path-scoped rules.** Native `.claude/rules/` files carry a `paths:` glob and load automatically when Claude touches a matching file. Sparkle's learned rules load only because `context/agent-rules-loading.md` instructs an agent to read them — prose-driven where the native mechanism is conditional and free. Not a pure duplicate: Sparkle's carry `evidence_count` and `superseded_by`, which native rules don't. The likely answer is a hybrid — keep the evidence frontmatter, emit them as path-scoped rules — not wholesale replacement.
- [ ] **Add a `SessionStart` hook.** Sparkle has `PermissionRequest` and `SessionEnd` hooks but nothing at session start. Anything a `SessionStart` hook prints enters context before the first prompt — the natural place for `/sparkle:go`'s orientation line, which currently costs a command invocation.
- [ ] **Consider a `Stop` hook for rule capture.** The guidance describes a Stop hook that reviews the session transcript and proposes CLAUDE.md updates while the gap is fresh. That is Sparkle's reflection-to-learned-rules loop, done natively and without waiting for an explicit `/sparkle:reflect`.

### Skill discoverability

- [ ] **Audit agent and command descriptions for shortening.** Claude picks a skill by reading every discovered name and description, and descriptions are truncated when there are many. Sparkle ships 20 commands and 40 agents into every consumer session. Descriptions must lead with the words a request would actually contain, and survive being cut.
- [ ] **Instrument which agents never fire.** Enabling the OpenTelemetry logs exporter with `OTEL_LOG_TOOL_DETAILS=1` records `skill_activated` events with names verbatim, plus what triggered each one. That is the empirical answer to which of the 40 agents earn their slot — and it pairs directly with the Phase 5 telemetry baseline.

### Already aligned — don't redo these

Recording so the ground isn't re-covered. Sparkle already follows four of the guidance's core recommendations, two of them unusually well:

- **Subagents for investigation**, so file reads stay out of the main conversation — this is the plugin's central design, not an afterthought.
- **Save the plan to a file before editing.** The guidance calls this out specifically because long sessions compact and conversation history may not survive; Sparkle's task files do exactly this and predate the advice.
- **Packaging conventions as a plugin** is the guidance's stated endgame for when per-directory layering stops scaling. Sparkle is already there.
- **Permissions pre-provisioning** with a true deep-merge that never overwrites a user's `settings.local.json` — this is better than the guidance asks for.

## Phase 6b — Context engineering for the Claude 5 generation

Audited 2026-08-05 against [The new rules of context engineering](https://claude.com/blog/the-new-rules-of-context-engineering-for-claude-5-generation-models).

**Split result, and the split is informative.** Sparkle is ahead of the guidance on *structure* and behind it on *constraint*. Progressive disclosure is the spine of the design — `build-orchestrator-agent.md:799–814` carries a step-indexed table instructing "read ONLY the file for the step you are currently executing," and the single-placement rule appears almost verbatim at `commands/build.md:19` ("its methodology is its system prompt; do NOT restate the steps"). Both are things the article recommends and most tools don't do.

What it hasn't revisited is **how much constraint each loaded file carries**. Sparkle solved *when* context loads; the article is about *what shape* it should be in when it arrives.

- [ ] **Cut `templates/CLAUDE-template.md` from 631 lines to roughly 80.** The highest-leverage item in this phase and arguably in the roadmap. It is ~30 KB written into **every consumer project**, where it sits in context on every turn of every session — whether or not Sparkle is being used that session. It is also the precise artifact the article names as the anti-pattern: a central repository of every known practice rather than a short file of codebase-specific gotchas. It currently carries the full C4 flag reference (`:317–329`), the UAT severity rubric (`:269–283`), the roadmap CLI table (`:112–127`), an observability env-var table (`:91–105`), the agent-rules frontmatter spec (`:574`), and a 70-line Bash-usage lecture with BAD/GOOD blocks (`:505–558`). Keep the memory-bank file map, the three git invariants (`:50–52`), and the complexity routing table. Move the rest into `context/` files the relevant commands already load on demand — the machinery exists, the template just doesn't use it.
- [ ] **Delete the per-language example dumps.** `agents/build-documentation-agent.md:115–200` spends 85 lines of a Haiku agent's system prompt showing Python, JS, Go, and Rust comment syntax — teaching the model something it already knows, and per the article actively narrowing its exploration space. Replace with one line: *follow the documentation convention already used in the file you are editing.*
- [ ] **Resolve the metric that fights its own principle.** The same agent is told "code should be self-documenting" and "don't comment obvious code" (`:60–61`, `:110–113`), then required to report `Added [N] comments` in its output contract (`:773`). A count metric rewards exactly the behavior the principle forbids. Drop the field.
- [ ] **Rightsize the monolithic entry files.** `agents/build-orchestrator-agent.md` is 1,059 lines loaded in full as a system prompt for *every* phase; `c4.md` (1,054) and `init.md` (991) load whole on invocation. Progressive disclosure applies downstream of these files but not *to* them. Apply the orchestrator's own pattern to itself: move the error-handling ladder (`:841–882`), the parallel-vs-sequential section (`:884–937`), and the two completion checklists (`:958–1059`) into `context/build-steps/` files read at point of use.
- [ ] **Reconsider `/sparkle:doctor`.** It is 249 lines of git and config health checking, with no context-sizing checks — while occupying the `doctor` name that the article uses for exactly that purpose. Either add context-rightsizing checks or accept the collision knowingly.

**On rule density — a deliberate narrowing.** The audit counts 233 `NEVER`/`ALWAYS`/`MUST`/`FORBIDDEN` directives across 69 files and grades this a violation of the article's rules-to-judgment shift. Phase 7 reached the opposite conclusion from a different lens: without provenance you cannot distinguish a tested, scoped emphasis from a first-draft one, so a blanket de-emphasis pass is unjustified. **Both hold.** The density itself isn't the defect; specific places where a categorical rule replaced judgment *in an agent that needs judgment* are. So:

- [ ] **Test one rule, not all 233.** Take the highest-friction case — the categorical file-extension resolution ladder at `agents/build-tdd-agent.md:227–248` — restate it as judgment ("match the dominant convention of the target directory for files of the same role"), and check whether the regression it was written to prevent actually recurs. Sparkle already has the right instinct here: `model-selection-strategy.md:183–186` requires an eval gate before *lowering* an agent's model. The same gate should apply to *removing* a constraint.

**Where the article should not win.** Its recommendation to move from manual project memory to session auto-memory does not apply: Sparkle's git-backed memory bank is multi-user, branch-routed, and auditable, and auto-memory is none of those. That is a deliberate divergence, not a gap. The honest tradeoff is that maintaining it costs real context — which is exactly why the template and monolith items above matter more here than they would in a lighter tool.

**Also worth keeping:** `context/model-selection-strategy.md:50` moves the commit gate into `scripts/commit-guard.sh` with the rationale *"hard gates are code, not judgments"* — written after observing a model rubber-stamp the invariant. That is the article's "prefer code-based specs over markdown" recommendation, arrived at independently and from evidence.

## Phase 7 — Prose and prompt-engineering quality

A full prompt audit of the ~32,000-line instruction surface, run 2026-08-05 against the four anti-pattern groups. **The surface is in better shape than expected, and the one systemic finding points the opposite way from intuition: the prose needs to get longer, not shorter.**

Cruft is not length. Every item below is a specific dated or under-specified instruction, not a word count.

### The systemic finding — agent descriptions are under-written

Every agent description follows one boilerplate shape and runs 17–26 words, roughly a single sentence:

> `Code quality + security review for the /sparkle:build workflow. Dispatched by sparkle commands — not for general use.`

Three separate problems compound here, and descriptions are load-bearing: they are how Claude chooses which of 40 agents to dispatch.

- [ ] **Add trigger conditions.** Every description says what the agent *is*; none says *when to call it*. Prescriptive "call this when…" descriptions are documented as giving measurable lift over descriptions that only state function — and the lift is larger on the current models, which reach for tools more conservatively than their predecessors. This is the single highest-value prose change available.
- [ ] **Reach the documented minimum.** Three to four sentences is the floor for a tool or agent description; these are at one. Under-description is the most common failure mode in tool definitions, and the fix is **more** text: what it does, when to use it, when *not* to, and what it does not return.
- [ ] **Cut the repeated boilerplate — for a reason that isn't tidiness.** *"Dispatched by sparkle commands — not for general use"* appears in ~27 descriptions. Descriptions are truncated when many skills are discovered, so this shared tail is exactly the text that survives while the distinguishing words get cut. Lead with what discriminates this agent from its neighbours; the routing note earns its place only if the truncation budget allows.

Worked shape for the rewrite:

> `Reviews a completed build phase for correctness, security, and pattern compliance before commit. Call this after the TDD and batch-test agents report green and before anything is pushed. Returns a structured verdict with Critical/Important/Minor findings keyed to file and line. Do not call it for design review or for work that has not yet compiled.`

### Step choreography — judge by fragility, not count

- [ ] **Audit numbered-step density against how fragile each sequence is.** `build-orchestrator-agent` (30 step blocks) and `commands/init.md` (27) are orchestration and bootstrap where order genuinely matters — prescriptive scripts are correct there and should stay. `build-documentation-agent` at 36 numbered steps for what is largely writing files is the suspicious one: scripting a judgment task over-constrains it, and over-prescriptive scaffolding is documented to *reduce* output quality on the current models. Check each against the test: would the task break if the steps ran in a different order? If not, state the outcome and constraints instead.

### Clean — recorded so it isn't re-audited

- **Prohibition clusters: zero.** No runs of unconditional "never / don't / avoid" bullets anywhere.
- **Hedges: eight total** across the whole surface (`try to`, `if possible`, `where possible`). Negligible.
- **No trait claims** (`you tend to…`, `don't be too verbose`) and no grader vocabulary. The `rubric` matches are legitimate domain usage — a code-review rubric, an A/B/C/D source-grading rubric — not "you will be graded on."
- **No output-shaping choreography**: no forced update cadences, no numeric word ceilings.
- **Pressure language is moderate** for the surface size (24 `CRITICAL`, 174 `MUST`, 40 `NEVER`). Flagged at low confidence only — without provenance there is no way to tell a tested, scoped emphasis from a first-draft one, and the audit's own rule is that a finding you cannot tie to a reason is not a finding. Revisit opportunistically when touching a file for another reason; do not run a dedicated de-emphasis pass.

### Method note

Descriptions and behavioral prose are different surfaces and should not be edited by the same rule. Routing text — an agent's `description`, a skill's frontmatter — may legitimately carry calibrated urgency, because that text competes for a dispatch decision. Body text should explain rather than shout. A grep cannot tell them apart; classify by what the text is *for* before rewriting it.

---

## Phase 7b — Copy quality: syntax, grammar, and stale references

A separate sweep for mechanical correctness of the prose itself. **Grammar and syntax came back sound** — zero doubled words across the whole surface, no encoding damage from the rename pass, no article-agreement errors (every `a UI` / `a URL` hit is correct; the `A only` hits are grade letters from a source-grading rubric). A sampled close read found complete sentences, consistent tense, and correct punctuation.

The defects are a different class than expected: **stale references and unreadable sentence length, not bad grammar.**

### Stale v1 conventions still live in the instructions

Phase 0 cleared `task_id`, `TASK-XXX`/`FEAT-XXX`, and `activeContext` from `commands/`, `agents/`, `context/`, and `templates/`. One item survives, because it is a live naming question rather than back-compat:

- [ ] `agent-rules-index` — 26 occurrences pointing at `memory-bank/agent-rules-index.md`, while the documented structure is `memory-bank/agent-rules/_learned/`. Confirm which is real and make the prose match. (`/sparkle:rules-index` is a shipped command, so this is not simply stale — decide what the file is before editing the prose.)

Note that `docs/` still carries v1 vocabulary by design: those are dated design records, deliberately left as written when Phase 0 ran.

### Broken markup and references

- [ ] `docs/superpowers/plans/2026-06-18-sparkle-brainstorm-command.md` has an **odd number of code fences** (49). Everything after the unclosed fence renders as a code block. It is the only file in the repo with unbalanced fences.
- [ ] **Two broken `${CLAUDE_PLUGIN_ROOT}/context/agents/` paths** — agents live at `agents/`, not under `context/`. `context/ecosystem-evaluation-guide.md:90` and `templates/CLAUDE-template.md:78` (the latter ships into every consumer project). These are the only broken plugin-root paths; a scripted check of all 330 references confirmed every other one resolves.

### Terminology inconsistency

- [ ] **`subagent` is spelled three ways**: `sub-agent` (110), `subagent` (76), `Sub-agent` (8). Claude Code's own documentation uses `subagent` — standardize on that and the prose matches the platform it targets.
- [ ] **`Memory Bank` vs `memory bank`** — 112 capitalized against 56 lowercase. Pick one: capitalized when naming the product concept, lowercase when describing the directory, applied consistently.

### Sentence length

- [ ] **95 sentences run over 60 words**, concentrated in `commands/c4.md` — the worst is line 991 at **169 words**, with three more above 75 in the same file. These are grammatical, which is why no mechanical check flags them, but they are instructions a model has to parse precisely and a human has to maintain. Split the worst offenders in `c4.md`, `archive.md`, and `build.md`; leave the merely long ones alone.

### What this sweep cannot see

Stated plainly so the coverage isn't overestimated. Mechanical detection catches doubled words, unbalanced fences, encoding damage, broken paths, terminology drift, and sentence length. It cannot catch awkward phrasing, unclear antecedents, subject–verb disagreement across a long clause, or a sentence that is grammatical but says the wrong thing. A genuine full-prose read of 32,000 lines is a separate, larger job — worth scoping only if the fixes above turn up more than they should.

## Phase 8 — Run on Story Complete

A different axis from Phases 1–5: those make Sparkle *fit* the current models, this gives it something the models can't provide — an enforceable specification. Sparkle's phase gate currently checks that tests pass, the build succeeds, and lint is clean. It never checks whether the thing built is the thing specified.

**Layer, don't merge.** Story Complete stays an independent engine; Sparkle becomes a consumer that requires a universe and refuses to build without one. The seam already exists — `tools/mcp_server.py` exposes validation and serialization over stdio to any MCP client — so this is wiring, not a codebase merge. Full reasoning, including why merging is the wrong move: `.untracked/unification-analysis-2026-08-05.md`.

Build one seam at a time and use it on real work before starting the next.

- [ ] **Seam 1 — context.** Replace Sparkle's curated per-command context loading with a universe-traversal pack compiler. Highest value per hour, proves the seam, and the effect is measurable immediately in token cost. **Supersedes the Phase 4 conditional-loading audit** — a derived pack cannot drift from the spec the way a hand-maintained load list does, so do Phase 4's measurement first as a baseline, then let this replace the mechanism rather than fixing it twice.
- [ ] **Seam 2 — the gate.** Add `nsm validate` and the citation audit to `build-verifier-agent`'s exit criteria. **This is the one to reach for if only one thing gets built.** It is small, and it is the difference between a harness that describes discipline and one that enforces it. Note it does *not* conflict with Phase 3's "delete verification scaffolding": that removes prose asking the model to double-check itself, this adds a deterministic checker the model cannot talk its way past. Deleting the instruction and adding the gate are the same fix from two directions.
- [ ] **Seam 3 — routing.** Derive the complexity level from graph blast radius (nodes touched, rules governing them, arc boundaries crossed) instead of asking for or inferring an L1–L4 rating. Removes a guess, and makes the authoring requirement computed rather than declared — which is the only kind of exemption that doesn't rot.
- [ ] **Seam 4 — authoring.** Point `spec-writer-agent` at `meta.schema.yaml` so it authors typed nodes instead of prose acceptance criteria. Largest and most invasive; only worth it once seams 1–3 have proven out. Its existing `TAXONOMY_GAP` halt survives the change — it just becomes a schema failure rather than a self-reported one.
- [ ] **Later — rule promotion.** A `_learned/` entry with sufficient `evidence_count` graduates into a `rule.` node, at which point the validator enforces what was previously a suggestion. The most novel mechanism in the combined system, and the best argument for the whole design — but it needs a real evidence corpus first, which seams 1–3 produce.

**Boundary to write down before any of this starts:** the universe holds what must be true; Sparkle holds how work moves. A phase is a workflow artifact and never becomes a node. Test commands, runners, and framework specifics stay in project config — Story Complete forbids concrete technology in nodes, and that line has to be explicit before someone tries to put a test command in a rule.

---

## Deferred

- **`docs/comparison-sparkle.md`** describes an 11-command / 15-agent version of this plugin against competitors. It is a hand-maintained mirror of machine-readable truth and has already drifted. Regenerate it or delete it; do not hand-patch.
