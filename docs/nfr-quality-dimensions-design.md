# NFR quality dimensions — pinning five existing gaps to five existing standards

**Status**: Not built. This is the design record for `ROADMAP.md` Phase 64 (NFR quality
dimensions as checkable rules), promoted 2026-09-17 from § Blocked — *NFR quality dimensions,
needs the "what is a checkable NFR rule?" decision*. Nothing below has shipped.
**Date**: 2026-09-17
**Roadmap**: `ROADMAP.md` Phase 64. Depends on nothing new — extends `taxonomy://VERIFICATION_METHOD_FIELDS`
(T-005), the already-legal-but-unused `AC-PERF` prefix, `build-standards-agent`'s existing
conditional context loading, and `build-verifier-agent`/the Trust Package's existing report
shape. Sibling to Phase 63 (testing *technique* coverage) — this phase is quality *dimension*
coverage; the two share `build-standards-agent`/`build-verifier-agent` as plug-in points but
extend different parts of them.
**Decision driver**: Marc asked whether industry standards exist that answer the blocked
prerequisite — what does a checkable security/performance/accessibility/reliability rule look
like as a spec artifact — rather than Sparkle inventing one. They do, one per dimension, and
this document is the concrete mapping plus where each one plugs into the pipeline that already
exists.

---

## 1. The question

The § Blocked entry this promotes named the gap correctly (citing Addy Osmani's "Agentic Code
Quality": *"software quality isn't a single metric... a collection of signals of varying
importance"*) but left it unscheduled because nobody had decided what a checkable rule for each
signal looks like. That decision turns out to already exist, external to Sparkle, for every
dimension the blocked entry named — plus two more surfaces Marc flagged since (API-specific and
LLM-specific security) and a second performance standard (Apdex) alongside Core Web Vitals.
This document answers, per dimension: which standard, what threshold shape, and which existing
agent/gate it plugs into — checked against the repo, not assumed.

## 2. What already exists (reuse inventory)

Checked against the repo before proposing anything new:

| Capability needed | Where it already exists | Reusable as-is? |
|---|---|---|
| A field on the task file that's mandatory for NFR work and lint-enforced | `templates/task-template.md` `### Verification Method` (Test method / Success metrics / Observable at / Verification frequency), gated on `Work Item Type: NFR Infrastructure`, enforced by `scripts/taxonomy-lint.sh` T-005 via `taxonomy://VERIFICATION_METHOD_FIELDS` | Yes — needs one more required field, not a new block (§ 4) |
| A closed-set AC prefix for a performance threshold | `taxonomy://AC_PREFIX` → `AC-PERF` ("performance thresholds, latency/throughput targets"), already legal, **never actually emitted by the Spec Writer** | Yes — the taxonomy slot exists; only the usage is missing |
| Conditional checklist loading keyed to a detected surface | `agents/build-standards-agent.md` § "API Context Loading (MANDATORY for API work)" — loads `context/api-rest-requirements.md` / `context/api-graphql-requirements.md` when the diff is API-shaped | Yes — same pattern extends to an LLM-surface checklist (§ 3.3) |
| A security checklist the standards agent already runs | `context/lenses/code-security.md` (Code-Level Security Checklist; in the standards agent's § "Security Review (MANDATORY)" until 18.13.0) | Exists, but hand-rolled and not pinned to a named, versioned external standard — that's the actual gap (§ 3.2) |
| A live browser + accessibility scanner already wired into a walk | `agents/e2e-walker-agent.md` § 4b — injects vendored `axe-core` 4.10.2 after every navigation, emits `class: accessibility` findings, severity mapped from axe `impact` (`agents/e2e-synthesizer-agent.md`) | **Already built.** The gap is declaration and mandate, not scanning (§ 3.1) |
| A report that transcribes evidence without computing a score | `context/ship/trust-package.md` — "transcribe and cite, compute nothing" | Yes — one more bullet, same rule |
| A structural/architectural health report at a version boundary | Phase 29 (domain health) | Explicitly a different axis — do not merge (§ 6, carried over from the § Blocked entry's own warning) |

**Conclusion**: four of five dimensions extend a mechanism that already exists in this repo.
Nothing here proposes a new subagent, a new gate script, or a new report format.

## 3. The five dimensions, standard by standard

### 3.1 Accessibility — WCAG 2.2 AA, via the axe-core already wired in

**Not a new scan.** `e2e-walker-agent.md` already injects axe-core and classifies findings by
`impact`. Three real gaps, all about *mandate and naming*, not mechanism:

1. **No declared target.** Findings are collected and severity-ranked, but nothing says which
   WCAG conformance level the project is checking against — a `moderate` violation is a
   judgment call on severity today, not a stated non-conformance with a numbered success
   criterion.
2. **Not mandatory** *(changed by Phase 101, 2026-10-30)*. `/sparkle:verify` was on-demand when
   this was written, so a task could ship with a UI surface and never run the walker that would
   have caught an axe violation. Ship now requires a verify report, or a human-written reason
   for dropping it.
3. **Not named in the release-facing evidence.** The Trust Package's "E2E" bullet cites the
   walk's `Result` and finding counts, never "WCAG 2.2 AA" by name.

**Fix, in order of cost:** declare the target level once, per project, in `technology.md` or
`sparkle-config.md` (default `WCAG 2.2 AA` — the number virtually every industry accessibility
policy already cites); have `e2e-synthesizer-agent.md`'s existing severity mapping cite the
specific WCAG success criterion axe already reports per violation (axe's own violation objects
carry `tags` including WCAG SC numbers — no new lookup, just surface a field already present in
`window.__axe_last`); and make a UI-surface task's phase gate require at least one completed
walk before ship, rather than leaving `/sparkle:verify e2e` fully optional for such tasks. That
third item is the one open scheduling question (§ 9, D1) — it changes when the E2E lane runs,
which is Phase 67's territory as much as this one's.

### 3.2 Security (general) — OWASP ASVS

`build-standards-agent.md`'s Code-Level Security Checklist (Input Validation, and the categories
after it) is real and already `MUST`-level ("non-negotiable... Blocker severity unless trivial
to fix"), but it is not pinned to a named, versioned standard — it is one team's list, unaudited
against anything external. **Fix:** declare an ASVS level (L1 default, L2 for anything handling
auth/payment/PII — the same risk-weighting `docs/quality-engineering-strategy.md` § 2 already
asks a human reviewer to apply) in the task's NFR declaration (§ 4), and add the ASVS
requirement ID next to each existing checklist item as a citation, not a rewrite — the checklist
content already covers most of ASVS L1's V1 (encoding/injection) and V2 (validation) chapters;
this closes the citation gap, it does not reinvent the checklist.

### 3.3 Security (API surface) — OWASP API Security Top 10

`context/api-rest-requirements.md` and `context/api-graphql-requirements.md` are already loaded
conditionally by `build-standards-agent.md`'s "API Context Loading" step whenever the diff is
API-shaped. **Fix:** add the OWASP API Security Top 10 (2023) items — broken object-level
authorization, broken authentication, broken object-property-level authorization, unrestricted
resource consumption, and the rest — as an explicit checklist section in both files, the same
shape as their existing "Documentation Requirements" sections. No new load condition; the
trigger already exists and already fires on exactly the surface this standard targets.

### 3.4 Security (LLM/agent surface) — OWASP Top 10 for LLM Applications

Nothing today, confirmed by search — there is no `context/api-llm-requirements.md` and no
LLM-specific trigger in `build-standards-agent.md`'s context-loading step. This matters both for
projects Sparkle builds that embed an LLM call or agent loop, and reflexively for Sparkle's own
subagent surface (prompt injection via a task file's own content is a real instance of LLM01).
**Fix:** new `context/api-llm-requirements.md`, same shape as the two API files (When to Load /
Documentation Requirements / a checklist section), covering prompt injection, insecure output
handling, excessive agency, and the rest of the OWASP LLM Top 10. Load condition, resolved
upstream the same way Phase 63 § 6 resolves its technique table (a fact about the diff, not
agent judgment): the diff imports a known LLM/agent SDK, adds a tool-calling loop, or the task's
declared surface names an LLM integration.

### 3.5 Performance — Apdex and Core Web Vitals

Two different shapes for two different surfaces, both reducible to "measured number vs. declared
threshold":

- **Backend/service latency — Apdex.** A declared `T` (target response time) and a satisfied/
  tolerating/frustrated bucket count, rolled into one 0–1 score. This is exactly the shape
  `### Verification Method`'s existing **Success metrics** field already asks for
  ("[specific thresholds]") — an Apdex target *is* a specific threshold, not a new field type.
- **User-facing UI — Core Web Vitals** (LCP, INP, CLS). This is what the already-legal, never-
  emitted `AC-PERF` prefix is for. **Fix:** have `agents/spec-writer-agent.md` actually emit an
  `AC-PERF-N` block (Given/When/Then, per `taxonomy://AC_PREFIX`'s existing format) with a Core
  Web Vitals budget whenever a task's Acceptance Criteria include a rendered page. This is not a
  new taxonomy entry — `AC-PERF` has "never had a stated restriction" per `canonical-taxonomy.md`
  § 5 item 5 — it is turning on a switch nobody had flipped yet.

Either way, the **measurement** is a `build-verifier-agent` Step 7 concern (it already runs
commands and reports pass/fail; a load-test or Lighthouse/CWV command is one more command in the
same shape as test/build/lint), not a new agent.

### 3.6 Reliability — SLO/SLI (Google SRE model)

Same declaration path as performance: `### Verification Method`'s **Success metrics** field
already fits an SLO ("99.5% success over the verification window") without a new field. What's
missing is the *name* — nothing says "this number is an SLO," so it reads as an arbitrary
threshold rather than a citable industry practice. That naming gap is exactly what § 4's one new
field closes, for every dimension at once rather than one at a time.

## 4. The one new mechanism: a `Standard` field

Across all five dimensions, the actual missing primitive is the same one: **a citation, not a
new kind of information.** `### Verification Method` already asks for a threshold
(`Success metrics`) and a method (`Test method`); it never asks which external standard the
threshold is drawn from. Add one field:

```
### Verification Method
- **Test method**: [exact command/tool]
- **Success metrics**: [specific thresholds]
- **Standard**: [named external standard + level/threshold, e.g. "OWASP ASVS L1",
                 "WCAG 2.2 AA", "Apdex ≥0.85 @ T=300ms", "SLO 99.5%" — or
                 "none — <reason>" if this task has no NFR-checkable surface]
- **Observable at**: [dashboard/log location]
- **Verification frequency**: [one-time | continuous | on-deploy]
```

Mechanically: add `**Standard**:` to `taxonomy://VERIFICATION_METHOD_FIELDS` (four fields
becomes five); `scripts/taxonomy-lint.sh` T-005 already validates "all of
`taxonomy://VERIFICATION_METHOD_FIELDS` present" generically — it needs zero new logic, only the
data-file change, the same way `taxonomy://APPLICABILITY` becoming data instead of prose let one
script read two facts at once (`canonical-taxonomy.md` § "It used to be a clause on each line").
An explicit `none — <reason>` value satisfies T-005 (present, non-empty) while recording the
"say what is deliberately out of scope, and why" Phase 63 already requires — the same discipline,
reused rather than re-specified.

This field only exists on `NFR Infrastructure` tasks today (the block's own scope). `End-User
Feature` tasks with an NFR-relevant surface (a UI, an API endpoint, an LLM call) don't get a
`Verification Method` block at all — for those, declaration is implicit in the *detected
surface* and enforcement runs structurally through `build-standards-agent`'s conditional context
loading (§§ 3.3–3.4) and `build-verifier-agent`'s Step 7 (§§ 3.1, 3.5), not through a field a
human fills in. Both tracks end at the same Trust Ledger shape (§ 5).

## 5. Reporting — the existing shape, one more bullet

**Superseded (2026-11-04).** The NFR bullet below was never built. Phase 87, Wave 2 item 4
replaced it with one evidence line per dimension per phase, printed by
`scripts/quality-evidence.sh --render` (`docs/quality-programme-design.md` § 14).

`context/ship/trust-package.md`'s own rule: *"transcribe and cite, compute nothing."* Add one
bullet to the rendered section, same shape as the existing five:

```
- **NFR** — <dimension>: <standard> — <measured> vs <threshold> — PASS/FAIL, per declared
  dimension. <"none declared — <reason>" moved to ### Not covered, one line per dimension>
```

Sourced from: the Verification Method's `Standard`/`Success metrics` fields for NFR tasks
(already read from the same task file trust-package.md sources everything else from — no new
fetch); `build-standards-agent`'s ASVS/API/LLM checklist results for security; the E2E report's
axe-core violations tagged with a WCAG success criterion for accessibility (§ 3.1); and
`build-verifier-agent`'s Apdex/CWV measurement for performance, when declared. A task with all
five dimensions `none` reports a five-line "Not covered" block, not a hidden gap — matching the
Blocked entry's own instruction not to build a health score before the underlying checks are
deterministic.

**Release-facing rollup**, once per version boundary: one markdown table, one row per shipped
task, columns = the five dimensions, cell = standard/threshold/result or `none`. Lives beside
Phase 66's SPACE reporting. **Explicitly not merged with Phase 29** (domain/structural health at
the same boundary) — same cadence, different axis, per the promoted entry's own original
warning.

## 6. Fit with the rest of Sparkle

- **Phase 63 (quality engineering — testing technique coverage)** — sibling, not a dependency
  either direction. That phase asks "would a test catch this kind of break"; this phase asks
  "does the shipped code meet a named external bar on this axis." Both extend
  `build-standards-agent`/`build-verifier-agent`; sequence loosely together since both touch the
  same files (redesign risk), same caution Phase 45/56 already state for that agent.
- **Phase 45 (code review smell baseline)** and **Phase 56 (deterministic context selection)** —
  both also touch `build-standards-agent.md`'s conditional-loading logic. The LLM-surface
  trigger (§ 3.4) is a new instance of exactly the pattern Phase 56 wants to make structural
  rather than agent-judged; worth building with Phase 56's eventual resolver in mind, but this
  phase does not need to wait for it (same non-blocking relationship Phase 63's own design
  record states for the same pair).
- **Phase 60 (work item types)** — **not a dependency.** Every dimension here routes off the
  *existing* two-value `taxonomy://WORK_ITEM_TYPE` (`End-User Feature` / `NFR Infrastructure`)
  plus a detected surface (API/LLM/UI), never off a `Technology` type. This phase is buildable
  today, unlike Phase 63's characterization-testing item.
- **Phase 66 (SPACE-native measurement)** — the release-facing rollup (§ 5) is this phase's
  concrete input to whatever "quality" signal SPACE's Performance dimension eventually wants;
  cited as a future consumer, not a blocker either way.
- **Phase 67 (rename `uat` → `e2e`)** — owns whether/how the E2E lane's optionality changes for
  UI-surface tasks (§ 3.1, open decision D1 below). This phase supplies the "what to check
  against" (WCAG level); Phase 67 or a human decision owns "how often it's forced to run."

## 7. Open decisions

*Decided 2026-11-03. D1 was already settled by Phase 101; D2-D4 took the recommendations below.
See [`docs/quality-programme-design.md`](quality-programme-design.md) § 11, which also corrects
D4: `AC-PERF` is labelled a project extension today, and Wave 2 relabels it.*

**D1 — Does a UI-surface task's phase gate require a completed E2E walk, or stay advisory?**
Making it mandatory is a real behavior change to when `/sparkle:verify e2e` runs, and overlaps
Phase 67's own scope (it renames and restructures that lane). *Recommendation: land the WCAG
citation and Trust Package bullet first (cheap, no behavior change), and decide the mandate
question together with Phase 67 rather than as a unilateral change here.*

**D2 — Where does the Apdex/CWV measurement actually run?** `build-verifier-agent` already runs
commands and reports pass/fail, so a perf-test command fits its existing shape; but a
Lighthouse/CWV run needs a live rendered page, which is closer to the E2E walker's territory than
Step 7's "run tests, build, lint" scope. *Recommendation: backend Apdex (no browser needed) runs
in `build-verifier-agent` now; UI Core Web Vitals rides whichever agent D1 settles the mandatory
E2E walk onto, so it isn't built twice.*

**D3 — Signal precision for the LLM-surface trigger (§ 3.4).** A keyword/import grep is a
heuristic, same caveat Phase 63's own design record states for its fault-injection/contract
triggers (D1 there). *Recommendation: identical answer — ship the heuristic, log every
resolution decision, revisit only if the benchmark harness (Phase 14) shows a real false-rate.*

**D4 — Does `AC-PERF` need an `APPLICABILITY` entry once it's actually emitted?** Today it's
legal in both Work Item Types by omission. *Recommendation: leave it omitted (legal in both)
until real usage shows a reason to restrict it — per `canonical-taxonomy.md` § 5's own rule,
"add a row to constrain a token; do not add a row to record that it is unconstrained."*

## 8. Execution plan

Smallest and most independent first; none block each other:

**PR1 — the `Standard` field.** Add `**Standard**:` to `taxonomy://VERIFICATION_METHOD_FIELDS`
and the task template's `### Verification Method` example. Zero new script logic — T-005 already
generalizes. Backward compatible: existing task files without the field fail T-005 the same way
a missing `Observable at` does today (ERROR, blocks build) — acceptable, since the field is
cheap to backfill and the point is closing the citation gap now, not grandfathering it.

**PR2 — API and LLM security checklists.** OWASP API Security Top 10 into the two existing API
requirement files (§ 3.3); new `context/api-llm-requirements.md` plus its load-condition line in
`build-standards-agent.md` (§ 3.4). Independent of PR1.

**PR3 — ASVS citations on the existing security checklist** (§ 3.2) — citation-only edit to
`build-standards-agent.md`'s Security Review section, no behavior change.

*Done for `AC-PERF` in 18.12.0, as Phase 87 Wave 2 item 5 (`docs/quality-programme-design.md`
§ 15): the budget names the standard's "good" band rather than numbers, and is written only
while `latency` is `enforce` or `advise`.*

**PR4 — `AC-PERF` actually emitted** by `spec-writer-agent.md` for UI-surface tasks (§ 3.5),
plus the WCAG success-criterion citation surfaced from axe's existing `tags` field (§ 3.1) —
grouped because both are "use data that's already there," not "build something new."

**PR5 — Trust Package bullet + release-facing rollup** (§ 5), once PR1–PR4 give it something
real to transcribe.

**Deferred, pending D1/D2:** the mandatory-E2E-walk gate change and the UI Core Web Vitals
measurement — both wait on that scheduling decision rather than being blocked technically.

## 9. What would prove it works

1. **T-005 still passes every existing NFR task file** once `Standard` is added, via the
   `none — <reason>` escape hatch — no existing task file should newly fail the lint gate solely
   because this field didn't exist when it was written (backfill separately, don't retroactively
   fail old files).
2. **An API task's standards review cites a specific OWASP API Top 10 item** by ID on at least
   one finding, on a phase that actually touches an endpoint — proving the checklist addition is
   read, not just present in the file.
3. **A UI task's E2E walk report names a WCAG success criterion**, not just an axe `impact`
   level, on a real accessibility violation.
4. **The Trust Package's NFR bullet renders correctly for a task with zero declared dimensions**
   (all `none`) — a five-line "Not covered" block, not an empty or hidden section — confirming
   the "no health score before checks are deterministic" rule holds even in the all-`none` case.
