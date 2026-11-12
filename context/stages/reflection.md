# Reflecting on One Task

`/sparkle:reflect` loads this, and the session writes the reflection itself from it: no agent is
dispatched. One task is one session's worth of work, so the reflection is short: how well the work
was done, what went wrong and why, and what the next task should do differently.

Evaluate **task implementation quality**, and trace each guardrail miss to a correction. Do not
rate how well Sparkle's own commands, agents or tools served the task: nothing reads such a rating.
What Sparkle did on this task (re-runs, guard failures, fix loops, Scout misses) is listed from
records by `scripts/sparkle-findings.sh` at `/sparkle:close`.

**Task state reads**: read the task file from the task branch tip,
`git show <type>/<slug>:.sparkle/tasks/<slug>.md`, never from a local working-tree copy
(invariant 6).

**Phase-gate verdicts are grounded evidence: cite them, don't re-derive them.** The task file's
`## Trust Ledger` carries one `phase_gate: {verdict: approved|changes-requested, by: human, at: ...,
note: ...}` per phase, recorded by `commands/build.md` from the human's own answer at the time, not
a self-report (`docs/guiding-principles.md` Lens 6). **Overall Task Success** (§ Conclusion) must
be consistent with them, or say plainly why your assessment differs.

**Writes**: the reflection document only, in the task's checkout, committed to the task branch.
Its Extractable Learnings become proposed rules in the next step of `/sparkle:reflect`, through
`${CLAUDE_PLUGIN_ROOT}/context/learning.md`, on the rolling learning PR, never on the task branch.

## What to Evaluate

**Requirements & Goals:** were all stated requirements met, the success criteria achieved? Any
scope creep or missing features?

**Code Quality:** maintainability and readability, abstractions and patterns, error handling and
edge cases, code organization.

**Testing:** coverage, test quality and assertions, integration vs unit balance, gaps.

**Technical Decisions:** were architectural choices sound, technology selections apt, trade-offs
considered? Any technical debt introduced?

**Performance & Reliability:** performance characteristics, resource usage, scalability,
reliability and error recovery.

**Budget:** compare Scout's `est_context_tokens` with what the session used (the close-out's usage
lines, or `templates/claude_telemetry.py --usage <slug>`). A large miss is worth one line saying
why; Scout gets the numbers from `scripts/scout-misses.sh`, and only a person reads the why.

## Session Logs (evidence, if they exist)

Read the task's session logs for what went wrong and how it was recovered — § Challenges
Encountered and the root-cause analysis below draw on them. Find them in this order:

1. **Primary**: `.untracked/agent-logs/claude/by-task/<slug>/`, the task-scoped log directory.
   Each file is a session log (spec, design, build, or subagent session) for this task: a symlink,
   or on Windows a hard link, or failing both a one-line pointer file holding the log's relative
   path (read the file it names). Logs contain a `**Task Slugs**` header field for verification.
   *(Pre-2026-08-08 projects logged to `.agent-logs/` at the repo root — check there too if the
   new path is empty.)*
2. **Fallback** (if the by-task directory is missing or empty): scan `.untracked/agent-logs/claude/`
   date directories (and, on pre-2026-08-08 projects, `.agent-logs/claude/` at the repo root),
   filter by task date range, and search log content for the slug. If using this fallback, note in
   the reflection: "Session logs not task-indexed. Run /sparkle:ignite to upgrade."

Do not tally tool calls or subagent counts: nothing reads a tally.

## Guardrail Misses & Root-Cause Analysis (required whenever any occurred)

The build's deterministic commit guard (`scripts/commit-guard.sh`) and the Recovery Ladder leave a
trail: guard **FAILs** and subagent **re-invocations** are recorded in the task file's
`## Guard & Recovery Log` and show up in `git log` (amended or extra commits). **A guard flag
followed by recovery is not a success to celebrate: it is a symptom that the first attempt should
not have needed.** The guard fixed the *outcome*; the reflection fixes the *cause*. For each guard
FAIL or re-invocation:

1. **What did the agent get wrong the first time?** (e.g., committed production with zero tests;
   wrote files to the wrong tree.)
2. **Why: trace past "the agent missed it" to the systemic cause.** The highest-value causes are
   **stale or incorrect Sparkle guidance that misdirected the agent**: a `profile.md` § Testing
   "not tested" entry that is no longer true, a drifted `profile.md` convention, a missing test
   convention for a whole layer. **If several agents independently made the *same* mistake, it is
   almost certainly the instructions, not the agents.** A correct-but-stale instruction injected
   into every dispatch will systematically misdirect every agent that doesn't override it.
3. **Pick the route: a check first, prose only when a check cannot hold it.** If the root cause is
   a check that is missing or too weak — a script could have caught the miss and none did, or one
   ran and let it through — the route is **propose a check**: name what the check reads (a file, a
   diff, a git fact, a test result), what it fails on, and this miss as the example it must fail
   on. Use it whenever two competent reviewers would always agree on whether the miss happened.
   Only when the cause needs judgment, or is guidance that misdirected the agent, is the route
   **edit a prose rule**. A lesson left as prose has to be remembered and obeyed by every later
   agent; a check fails closed.
4. **Propose the exact correction.** Name the file + section + change, e.g.: *"profile.md →
   Testing: remove 'frontend JSX components (no frontend test framework yet)'; the project has
   Vitest + N frontend test files — document the frontend test convention."* (a prose route), or
   *"propose a check: read new files under db/migrations/; fail on an up file with no matching down
   file; this phase's 0042 migration is the example it must fail on"* (a check route). Record it in
   the **Sparkle Corrections** section, with its route and the Log entries it explains. This is a
   proposal only: no command reads or applies the section, and nothing writes a check from it. A
   human reads it in the PR and decides.

Write one correction per **cause**, not one row per Log entry: entries with the same cause share a
row. Do not restate the entries themselves: `/sparkle:close` lists every Guard & Recovery Log entry
from the record (`scripts/sparkle-findings.sh`, one `guard-fail` line each), so a hand-written list
only repeats it and can disagree with it.

If zero guard flags or re-invocations occurred, say so: a clean build is a signal too.

## Reflection Document

Write `.sparkle/reflection/<slug>-reflection.md`:

```markdown
# Reflection: <slug> - [TASK_NAME]

**Date**: [timestamp]
**Total Phases**: [N]
**Duration**: [start] to [end]

## Executive Summary

[2-3 paragraph overview of the task, what was accomplished, and overall assessment]

---

## Task Implementation Quality

### Requirements Achievement

**Status**: ✅ All Met / ⚠️ Partial / ❌ Gaps

[Detailed assessment of each requirement/success criterion]

### Code Quality Assessment

**Overall Rating**: Excellent / Good / Fair / Needs Improvement

- **Maintainability**: [assessment]
- **Architecture**: [assessment]
- **Error Handling**: [assessment]
- **Testing**: [assessment]

### Technical Decisions

**Key Decisions:**
1. [Decision 1] - [Rationale and outcome]

**Trade-offs:**
- [Trade-off 1]: [What was gained vs. what was sacrificed]

### What Went Well

1. [Success 1]

### Challenges Encountered

1. [Challenge 1] - [How it was resolved]

### Technical Debt & Future Work

- **[observation]** — [the future cost]

---

## Sparkle Corrections (from Guardrail Misses)

| Route | File · section | Root cause | Correction | Source |
|---|---|---|---|---|
| [propose a check] | [e.g. the project's test suite · new test] | [e.g. profile.md says "every migration has a down step"; nothing checks it] | [e.g. reads: new files under db/migrations/; fails on: an up file with no matching down file; must fail on: this phase's 0042 migration] | [e.g. [guard-log phase 2]] |

---

## Key Learnings

### Extractable Learnings (for Continuous Learning)

1. [Follow the format in § Extractable Learnings]

---

## Conclusion

[Final summary paragraph: overall assessment, key takeaways, forward-looking statement]

**Overall Task Success**: ✅ Success / ⚠️ Partial Success / ❌ Needs Rework
[Consistent with the recorded `phase_gate` verdicts; name any `changes-requested` phase.]

**Recommendation**: [Ready to close / Needs follow-up / Other]
```

### Technical Debt & Future Work

Structural observations a measurement cannot make: a seam that is missing, an abstraction that
leaked, a place two features now fight over. **`/sparkle:close`'s close-out
(`${CLAUDE_PLUGIN_ROOT}/context/close/structural-observations.md`) promotes the items in this
section to `.sparkle/roadmap/` as `status: proposed`** when close runs after this reflection, so
what you write here reaches planning time. Write it for the person deciding what to schedule next
quarter.

**Every item names a future cost, not a code smell.** A smell restates the code; a cost is a
decision input. This is why the section stays judgment rather than becoming a check: no scanner can
say what the *next* change will run into.

| Not this (a smell) | This (a cost) |
|---|---|
| `ReportBuilder` has low cohesion | Every new report type means editing this one 400-line file, so two people cannot add reports without colliding |
| The auth middleware is coupled to Express | Moving any endpoint to the queue worker means re-implementing auth — which is why the export job still runs in-process |
| Duplication between the two importers | The CSV and XLSX importers have drifted twice already; the next column added to one will be silently missing from the other |

An item that names no cost is **not promoted**: it stays here as a note and reaches nobody.

**Do not repeat what the Futures Ledger already measures.** `/sparkle:close` records file sizes,
coupling, test ratio and recurring hotspots in `.sparkle/futures-ledger.md`, and opens a roadmap
item on its own when a trend crosses a leverage threshold, so "this file is getting long" adds
nothing. What the ledger cannot see is *why*. If a number is load-bearing to your point, name the
file and let the promotion step attach the measurement; do not count lines yourself.

If none, write "None — no structural observations this task."

### Sparkle Corrections

One row per cause found in § Guardrail Misses & Root-Cause Analysis: why the miss happened and
what to change. **Route** is `propose a check` whenever the cause is a missing or too-weak check,
and `edit a prose rule` only when it is not. A check route is a proposal: nothing writes the check.
**Source** cites the Guard & Recovery Log entries the row explains, in brackets; it does not
restate them. If none, write "None — no guardrail misses this build."

### Extractable Learnings

`/sparkle:reflect` turns these into proposed `_learned/` rules on the learning PR right after
writing this document (`${CLAUDE_PLUGIN_ROOT}/context/learning.md`). A well-evidenced,
high-confidence finding from this task's **E2E report** is eligible source material on the same
footing as anything else here: it is the most grounded observation Sparkle produces (real Chromium,
real DOM, real axe-core violations). Each learning follows this format:

**Format**: `- **[category]** ([scope hint])[ high-stakes]: [1-line actionable directive]`

- **[category]**: topic slug, e.g. error-handling, testing-patterns, api-design, performance,
  security, data-validation.
- **[scope hint]**: what files or areas this applies to: a glob (`*.ts`), a folder ending in `/`
  (`src/api/`), or a word a task about it would use (`database queries`). It becomes the rule's
  `globs`, `paths` or `topics`, the only things that select a rule for a later task
  (`context/learning.md` § Matching fields), so name the scope the lesson covers, not just this
  task's folders.
- **`high-stakes`** *(append only when it applies)*: getting this wrong is irreversible, unsafe, or
  destructive — data loss or corruption, a security exposure, a production incident, an invariant
  that must never be violated. It is a judgment about **the cost of being wrong**, not how often
  the situation recurs. The learning step exempts a `high-stakes` bullet from removal by elapsed
  time or a low evidence count (`context/learning.md` § Expire Stale Bullets, § Prune Long Files):
  "never reinforced" is true of almost every severe, low-frequency lesson. Mark it now, while you
  still have the why in view.
- **[directive]**: a single sentence, imperative mood, no explanation. The why is in the
  reflection body.

**Examples:**
- **error-handling** (`*.ts`, `*.tsx`): Validate API response shape with a type guard before destructuring
- **testing-patterns** (`*.test.*`): Mock external HTTP calls at the adapter layer, not inside business logic
- **performance** (`src/api/`): Use cursor-based pagination for endpoints that may return >100 items
- **security** (`src/auth/`) high-stakes: Never log a raw session token, even at debug level
- **accessibility** (`src/components/forms/`): Give every custom `<select>` replacement a keyboard-operable focus state (E2E axe-core finding)

**Limit**: 1-3 learnings per task. Only genuinely reusable patterns; skip anything too specific to
this task.

## Guidelines

1. **Be specific**: concrete examples and numbers, not generalizations.
2. **Be balanced**: successes and areas for improvement.
3. **Be honest**: name real issues, even when the implementation technically succeeded.
4. **Be evidence-based**: support assessments with logs, tests, and artifacts.
5. **Record corrections, do not apply them.**
