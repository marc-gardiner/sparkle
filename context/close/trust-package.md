# The trust package — assembly

**Loaded by** `/sparkle:close` at the close-out, before it composes the PR body.
**Purpose**: turn the evidence a build already produced into one screen a human reads to
decide *"is this safe to merge?"* — the artifact `docs/guiding-principles.md` Lens 4
(Reviewer Load: Route, Prove, Bound) states.

**The rule: transcribe and cite, compute nothing.** Every line is a fact already settled by
a process that ran, with a pointer to where it was settled. A confident claim with nothing
behind it costs more trust than an honest gap (Lens 4 § Prove).

---

## Sources — all already on disk

| Source | Path | Contributes |
|---|---|---|
| Trust Ledger | `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task_branch> .sparkle/tasks/<slug>.md` § Trust Ledger | per-phase tests/build/lint, the `spec` result, standards result, mutation score, survivors, adversarial tests kept, `techniques_resolved` / `techniques_run`, `deliberately_not_tested`, phase-gate verdicts, and each phase's `quality:` evidence lines (read only through `scripts/quality-evidence.sh --render`, below) |
| Trust Ledger, `phase: -` | same file, § Trust Ledger (a task that drops `spec` has the one block, no phase number) | the same `quality:` evidence lines, through the same script |
| Guard & Recovery Log | same file, § Guard & Recovery Log (absent if the commit guard passed every phase) | commit-guard FAILs and the recovery taken |
| E2E report | `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task_branch> .sparkle/e2e/e2e-<slug>.md` (skip if absent) | `**Result**`, the Required/Recommended/Optional counts, `Sections Run`, any `— unverified` UX rows |
| Capture | `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task_branch> .sparkle/reflection/<slug>-capture.md` (and `<slug>-reflection.md` if `/sparkle:reflect` was run) | `### Technical Debt & Future Work`, and any deferred item under `### Extractable Learnings` |
| Sparkle profile | `scripts/quality-profile.sh --ref <metadata_branch> --task "$TASK_FILE"` (below) | where the project stands on every quality dimension it chose: the latest reading from every task file on `<metadata_branch>`, with this task's file laid over them as the newest (`docs/quality-programme-design.md` § 22) |

The Trust Ledger and capture reads are the same ones the learning step and the
close-out already make — no extra fetch.

---

## The rendered section

Goes in the PR body **after `Verification`** (it is § 2 Sparkle-harnessed —
`context/pr-conventions.md` § 2.7). One screen. One line per evidence class, then the
`### Not covered` list.

```markdown
## Trust package

Generated from `tasks/<slug>.md` § Trust Ledger, `e2e/e2e-<slug>.md`, and the reflection.
<N> phases, each gated by a human.

- **Tests** — <sum of the last phase's verifier line>, e.g. 148/148 pass
  (`build-verifier-agent`, phase <N>). <"K pre-existing failures carried" if any, with the file>.
- **Mutation** — <killed>/<total> mutants killed on the phase diffs
  (`build-adversarial-verifier-agent`). <"Survivor: auth.ts:44 — <what no test asserts>. Logged, not fixed." per survivor, or "no survivors">.
- **Adversarial tests** — <sum of adversarial_tests_kept> added, each proven to kill a
  variant. <sum of adversarial_tests_discarded> discarded as non-discriminating.
  Techniques run: <each phase's techniques_run, e.g. "mutation, edge-case; phase 2 also fault-injection">.
- **Standards** — <sum of rule_violations_fixed> rule violation(s) fixed in-loop; security
  review <PASS | "Blocker — see phase N">; <deferred_upgrades> dependency upgrade(s)
  deferred to the `security-debt` roadmap item.
<the QUALITY BULLET lines from `scripts/quality-evidence.sh --render`, verbatim>
- **E2E** — <Result> (`e2e-<slug>.md`). <sections run>. <"M Major findings open" if any>.
  (omit this bullet entirely if no E2E report exists)
- **Spec criteria** — <the ids on the task file's `**Covers**` line, e.g. SC-1, SC-2> each named by
  an acceptance criterion, and every acceptance criterion naming one (`scripts/taxonomy-lint.sh`
  T-011 and T-012, which the spec step and the build gate pass before any code is written).
  (omit this bullet entirely when the task file has no `**Covers**` line, or it says `none`)
- **Spec** — `nsm-validate` <PASS | PASS with warnings> on the Story Complete universe in
  every phase (`scripts/spec-gate.sh`, via `build-verifier-agent`). <"with warnings in
  phase N" if any phase recorded `pass-with-warnings`>.
  (omit this bullet entirely if every phase recorded `spec: n/a`)
- **Human gates** — <G>/<G> phase gates approved (dates in the Trust Ledger).
  <"1 gate returned changes-requested at phase N, then re-approved" if a block's
  `phase_gate` carries an `earlier` answer>

### Not covered

<one bullet per item, each citing its source; if this list would be empty, that is itself
suspect — re-check the sources below before shipping a green-only package>

- <each mutation survivor> — no test asserts it.
- <each technique a phase's techniques_resolved fired but its techniques_run leaves out> —
  resolved for phase N, not run.
- <each phase whose techniques_run has characterization> — parity at integration level is not
  covered until per-pr CI runs it; <its `n/a — <reason>` if the
  base ref would not build>.
- <each `deliberately_not_tested` entry across all phases> — <the phase's reason if given>.
- <each `### Technical Debt & Future Work` item from the reflection> — tracked in the reflection.
- <each still-open E2E Recommended/Optional finding, and each `— unverified` UX row>.
- <the NOT COVERED lines from `scripts/quality-evidence.sh --render`, verbatim>
- <only when the Spec bullet is present — these two lines, verbatim:>
  Spec coverage — `nsm-validate` checks that the universe is present and internally
  valid, not that the tests exercise it. Linking tests to the spec (Test Continuity) is not built.
  Known `nsm-validate` gaps, open in Story Complete — BUG-A04: an empty or null
  `resolution_note` clears a Rule #4 merge block; BUG-A06: a scene with a null
  `primary_character`/`location`/`object` passes clean. A spec PASS does not rule these out.

### Sparkle profile

<details><summary>Where the project stands on every dimension it chose, with this task counted</summary>

<the output of `scripts/quality-profile.sh`, verbatim>

</details>
```

**The Quality bullet is printed by a script, not written.** Run it on the task file as fetched
from the task branch:

```bash
TASKDIR=$(mktemp -d "${TMPDIR:-/tmp}/sparkle-task.XXXXXX")   # the file is named <slug>.md: scripts read the slug from it
TASK_FILE="$TASKDIR/<slug>.md"
bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task_branch> .sparkle/tasks/<slug>.md > "$TASK_FILE" || { rm -f "$TASK_FILE"; exit 1; }
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-evidence.sh --render "$TASK_FILE"
```

It prints a `QUALITY BULLET` part and a `NOT COVERED` part. Paste each where the template
above marks it, word for word. It lists every dimension the phases recorded, `skipped` (n/a, or
a dropped step) and `not covered` (off, or no reading) ones included, each with its reason, and
says an alike result once for every phase. The Not covered part lists every not-covered and
still-pending dimension, then how many other dimensions are off by default. A dimension whose
cadence is `verify` (latency, by default) is written `pending` at build and filled by
`/sparkle:verify`'s capture; one still `pending` here was never filled, and the script lists it as
`still pending: never filled at /sparkle:verify`, not covered. Do not fill it by hand, and do
not call it met. A task with no
evidence lines, or whose every dimension is off or n/a, gets a "No quality dimension was checked
for this task" line, never an empty or missing section. Exit 1 means a line is malformed
(QE1-QE5): say so in the package and fix the task file; do not hand-write the bullet instead.
This replaces the NFR bullet an earlier design planned
(`docs/quality-programme-design.md` § 14).

**The Sparkle profile is printed by a script, not written.** Run it from the project root, on the
same task file. The file must be named `<slug>.md`, as above: the script takes the task's slug
from the file name and lays the file over the metadata branch's copy of that task, so
any other name would count the task twice. `--as-of` is today's UTC date: a nightly or weekly
reading on the `sparkle-readings` branch is judged by its age against it, and the script reads
no clock (`docs/quality-programme-design.md` § 46).

```bash
Q=$(mktemp "${TMPDIR:-/tmp}/sparkle-quality.XXXXXX")
bash ${CLAUDE_PLUGIN_ROOT}/scripts/judged-quality.sh . "$Q" &&
bash ${CLAUDE_PLUGIN_ROOT}/scripts/quality-profile.sh --ref <metadata_branch> --quality "$Q" --task "$TASK_FILE" --as-of "$(date -u +%Y-%m-%d)" 2>&1
```

`judged-quality.sh` writes the `quality.md` the profile is judged by (the metadata branch's, never
the worktree's own). If it exits 2, treat that as the exit 2 case below: paste its message. Its one
`quality:` line on success is not part of the profile; leave it out.

- **Exit 0** → paste everything the profile script printed inside the `<details>` block, word for word. Nothing
  is summarised, rounded, reordered or added: there is no overall score,
  and a hollow or below dimension stays in the table.
- **Exit 1** → a task file's evidence lines, or the quality topology, fail their check.
  Paste the lines it printed under `### Sparkle profile` in place of the table (no
  `<details>`), and add this `### Not covered` bullet:
  "The sparkle profile — not shown: `scripts/quality-profile.sh` failed (below)."
  If the file it names is this task's, fix it as for `--render` above. If it is another task's
  file on `<metadata_branch>`, or `quality.md`, it is not this task's to fix: name it in that
  bullet.
- **Exit 2** → it could not run (for example, `<metadata_branch>` is not in this clone):
  paste its one line in place of the table, and add the same `### Not covered` bullet.

Never hand-write the table, and never drop the subsection.

**The known-gaps line is maintained here, by hand.** It names Story Complete bugs that are
still open in Story Complete itself. Drop a
bug from it in the Sparkle PR that raises the minimum Story Complete version past its fix —
not before, because a project may still run an older `nsm-validate`.

**Bound**: one screen. The Sparkle profile does not count against it: it sits after
`### Not covered`, folded in its `<details>` block, a click away. `pr-body-guard.sh --require-trust-package` (B4) checks the section is
present and non-empty and that `### Not covered` is non-empty; it warns (never blocks) if the
section runs long. If `### Not covered` comes out genuinely empty after checking every source,
that is a signal about the change, not a formatting problem — say so in review rather than
deleting the heading.

**No new judgement.** Everything here is a field read from an artifact and a citation. The one
place discretion enters — whether a reflection debt item is worth a `Not covered` line — is
already the close-out's call (`context/close/structural-observations.md`); reuse its outcome, don't
re-decide it.
