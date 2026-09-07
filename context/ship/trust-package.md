# The trust package — assembly

**Loaded by** `/sparkle:ship` in `land.archive`, before it composes the PR body.
**Purpose**: turn the evidence a build already produced into one screen a human reads to
decide *"is this safe to merge?"* — the artifact `docs/guiding-principles.md` Lens 4
(Reviewer Load: Route, Prove, Bound) states and, until ROADMAP.md Phase 62, never shipped.

**The rule: transcribe and cite, compute nothing.** Every line is a fact already settled by
a process that ran, with a pointer to where it was settled. A confident claim with nothing
behind it costs more trust than an honest gap (Lens 4 § Prove).

---

## Sources — all already on disk

| Source | Path | Contributes |
|---|---|---|
| Trust Ledger | `git show <task_branch>:.sparkle/tasks/<slug>.md` § Trust Ledger | per-phase tests/build/lint, standards result, mutation score, survivors, adversarial tests kept, `deliberately_not_tested`, phase-gate verdicts |
| Provenance ledger | same file, § Workflow Provenance | which lifecycle nodes ran; **itinerary `nodes:` minus the nodes with a `provenance` entry** = optional gates that did not run; any `amend`/`replan`/`restart` event; any loop that hit its budget ceiling |
| Guard & Recovery Log | same file, § Guard & Recovery Log (absent if the commit guard passed every phase) | commit-guard FAILs and the recovery taken |
| UAT report | `git show <task_branch>:.sparkle/uat/uat-<slug>.md` (skip if absent) | `**Result**`, the Required/Recommended/Optional counts, `Sections Run`, any `— unverified` UX rows |
| Reflection | `git show <task_branch>:.sparkle/reflection/<slug>-reflection.md` | `### Technical Debt & Future Work`, and any deferred item under `### Extractable Learnings` |

The Trust Ledger and reflection reads are the same ones `learn.rules-extract` and
`land.archive` already make — no extra fetch.

---

## The rendered section

Goes in the PR body **after `Verification`** (it is § 2 Sparkle-harnessed —
`context/pr-conventions.md` § 2.7). One screen. One line per evidence class, then the
`### Not covered` list.

```markdown
## Trust package

Generated from `tasks/<slug>.md` § Trust Ledger, `uat/uat-<slug>.md`, and the reflection.
<N> phases, each gated by a human.

- **Tests** — <sum of the last phase's verifier line>, e.g. 148/148 pass
  (`build-verifier-agent`, phase <N>). <"K pre-existing failures carried" if any, with the file>.
- **Mutation** — <killed>/<total> mutants killed on the phase diffs
  (`build-adversarial-verifier-agent`). <"Survivor: auth.ts:44 — <what no test asserts>. Logged, not fixed." per survivor, or "no survivors">.
- **Adversarial tests** — <sum of adversarial_tests_kept> added, each proven to kill a
  variant. <sum of adversarial_tests_discarded> discarded as non-discriminating.
- **Standards** — <sum of rule_violations_fixed> rule violation(s) fixed in-loop; security
  review <PASS | "BLOCKING — see phase N">; <deferred_upgrades> dependency upgrade(s)
  deferred to `product.md`.
- **UAT** — <Result> (`uat-<slug>.md`). <sections run>. <"M Recommended findings open" if any>.
  (omit this bullet entirely if no UAT report exists)
- **Human gates** — <G>/<G> phase gates approved (dates in the ledger).
  <"1 gate returned changes-requested at phase N, then re-approved" if the ledger shows it>

### Not covered

<one bullet per item, each citing its source; if this list would be empty, that is itself
suspect — re-check the sources below before shipping a green-only package>

- <each mutation survivor> — no test asserts it.
- <each `deliberately_not_tested` entry across all phases> — <the phase's reason if given>.
- <each `### Technical Debt & Future Work` item from the reflection> — tracked in the reflection.
- <each still-open UAT Recommended/Optional finding, and each `— unverified` UX row>.
- <each optional gate the itinerary lists but the provenance never entered> — did not run
  (e.g. `verify.uat-gate` — this repo has no UAT configured).
- <any loop that hit its budget ceiling, or any amend/replan/restart event>.
- <load/perf, if the task declared no NFR criteria> — not measured.
```

**Bound**: one screen. `pr-body-guard.sh --require-trust-package` (B4) checks the section is
present and non-empty and that `### Not covered` is non-empty; it warns (never blocks) if the
section runs long. If `### Not covered` comes out genuinely empty after checking every source,
that is a signal about the change, not a formatting problem — say so in review rather than
deleting the heading.

**No new judgement.** Everything here is a field read from an artifact and a citation. The one
place discretion enters — whether a reflection debt item is worth a `Not covered` line — is
already `land.archive` § Promote Structural Observations' call; reuse its outcome, don't
re-decide it.
