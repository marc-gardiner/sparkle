# The trust package — assembly

**Loaded by** `/sparkle:close` at the close-out, before it composes the PR body.
**Purpose**: turn the evidence a build already produced into one screen a human reads to
decide *"is this safe to merge?"* — the artifact `docs/guiding-principles.md § Reviewer Load`
(Route, Prove, Bound) states.

**The rule: transcribe and cite, compute nothing.** Every line is a fact already settled by
a process that ran, with a pointer to where it was settled. A confident claim with nothing
behind it costs more trust than an honest gap (`docs/guiding-principles.md § Prove`).

---

## Sources — all already on disk

| Source | Path | Contributes |
|---|---|---|
| Trust Ledger | `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task_branch> .sparkle/tasks/<slug>.md` § Trust Ledger | per-phase tests/build/lint and the runner's own summary line (`runner_summary`), the `spec` result, standards result, mutation score, survivors, adversarial tests kept, `techniques_resolved` / `techniques_run`, `deliberately_not_tested`, phase-gate verdicts, and each phase's `quality:` evidence lines (read only through `scripts/quality-evidence.sh --render`, below) |
| Trust Ledger, `phase: -` | same file, § Trust Ledger (a task that drops `spec` has the one block, no phase number) | the same `quality:` evidence lines, through the same script |
| Guard & Recovery Log | same file, § Guard & Recovery Log (absent if the commit guard passed every phase) | commit-guard FAILs and the recovery taken |
| E2E report | `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task_branch> .sparkle/e2e/e2e-<slug>.md` (skip if absent) | `**Result**`, the Required/Recommended/Optional counts, `Sections Run`, any `— unverified` UX rows |
| Capture | `bash "${CLAUDE_PLUGIN_ROOT}/scripts/show-at.sh" <task_branch> .sparkle/reflection/<slug>-capture.md` (and `<slug>-reflection.md` if `/sparkle:reflect` was run) | `### Technical Debt & Future Work`, and any deferred item under `### Extractable Learnings` |

The Trust Ledger and capture reads are the same ones the learning step and the
close-out already make — no extra fetch.

---

## The rendered section

Goes in the PR body **after `Verification`** (it belongs to the Sparkle-harnessed rules —
`context/pr-conventions.md § The trust package`). One screen. One line per evidence class, then the
`### Not covered` list.

```markdown
## Trust package

Generated from `tasks/<slug>.md` § Trust Ledger, `e2e/e2e-<slug>.md`, and the reflection.
<N> phases, each gated by a human.

- **Mutation and adversarial tests** — <killed>/<total> mutants killed and <sum of
  adversarial_tests_kept> adversarial tests kept (<sum of adversarial_tests_discarded> discarded)
  on the phase diffs, settled by `build-adversarial-verifier-agent` and recorded in the Trust
  Ledger's `adversarial:` fields (<techniques run>). The test runner said "<the last phase's
  `runner_summary`, verbatim>" (`build-verifier-agent`, phase <N>).
  (omit the runner sentence when the block has no `runner_summary`; survivors are not named here,
  they are in `### Not covered`)
<the QUALITY BULLET lines from `scripts/quality-evidence.sh --render`, verbatim>
- **E2E** — <Result> (`e2e-<slug>.md`). <sections run>. <"M Major findings open" if any>.
  (omit this bullet entirely if no E2E report exists)
- **Spec criteria** — <the ids on the task file's `**Covers**` line, e.g. SC-1, SC-2> each named by
  an acceptance criterion, and every acceptance criterion naming one (`scripts/taxonomy-lint.sh`
  `task-covers` and `ac-covers`, which the spec step and the build gate pass before any code is written).
  <!-- per-criterion lines, pasted from a script, go here -->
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
above marks it, word for word. It lists every dimension the phases recorded that was measured,
failed, is still pending, or was skipped because a step was dropped (each with its reason), and says
an alike result once for every phase. Dimensions that did not apply to the change fold into one line
that still names them ("5 did not apply to this change: `observability`, ..."). A skip caused by a
dropped step is never folded: it keeps its own line and its reason. The Not covered part lists every not-covered and
still-pending dimension, then how many other dimensions are off by default. A dimension whose
cadence is `verify` (latency, by default) is written `pending` at build and filled by
`/sparkle:verify`'s capture; one still `pending` here was never filled, and the script lists it as
`still pending: never filled at /sparkle:verify`, not covered. Do not fill it by hand, and do
not call it met. A task with no
evidence lines, or whose every dimension is off or n/a, gets a "No quality dimension was checked
for this task" line, never an empty or missing section. Exit 1 means a line is malformed
(the evidence-line checks): say so in the package and fix the task file; do not hand-write the bullet instead.
This replaces the NFR bullet an earlier design planned
(`docs/quality-programme-design.md § Evidence lines`).

**The known-gaps line is maintained here, by hand.** It names Story Complete bugs that are
still open in Story Complete itself. Drop a
bug from it in the Sparkle PR that raises the minimum Story Complete version past its fix —
not before, because a project may still run an older `nsm-validate`.

**Bound**: one screen. `pr-body-guard.sh --require-trust-package` (`trust-package`) checks the section is
present and non-empty and that `### Not covered` is non-empty; it warns (never blocks) if the
section runs long. The project-wide profile is not part of the task PR: `/sparkle:go status` shows
where the project stands. If `### Not covered` comes out genuinely empty after checking every source,
that is a signal about the change, not a formatting problem — say so in review rather than
deleting the heading.

One line of the template is a comment marking where per-criterion lines will be pasted once a
script prints them. It shows nothing in the PR and no check reads it.

**No new judgement.** Everything here is a field read from an artifact and a citation. The one
place discretion enters — whether a reflection debt item is worth a `Not covered` line — is
already the close-out's call (`context/close/structural-observations.md`); reuse its outcome, don't
re-decide it.
