# Sparkle's Quality Programme, in Plain Words

How Sparkle decides whether work is good, and how it proves it. Written for a developer who
has never seen Sparkle. If this page and the design record ever disagree, the design record is
right; open an issue against this page. Written 2026-11-08, and every count and script name below
was checked against Sparkle 20.0.0 on 2026-11-10.

**Not this document:**
- **The task lifecycle and the plugin's parts** -> [`docs/technical-guide.md`](technical-guide.md).
- **Every decision, with its reasons** -> [`docs/quality-programme-design.md`](quality-programme-design.md).
  Each section below names the part of that record behind it.
- **The standard Sparkle's own code is held to** -> [`docs/guiding-principles.md`](guiding-principles.md).

The programme is about craft. It asks whether the work is right, safe and easy to change, not
how much got done.

---

## What a quality dimension is

A **quality dimension** is one question about a piece of work. "Does the code do what its
acceptance criteria say?" is one. "Do the docs name files that exist?" is another.

Sparkle knows 53 of them, in nine families. All 53 sit in one file, `context/quality-registry.yaml`.
Each entry says what the dimension asks, what checks it, what it is measured in, and what a
project gets by default.

| Family | Dimensions |
|---|---|
| `behaves-correctly` | 6 |
| `performs-and-scales` | 4 |
| `stays-up` | 5 |
| `protects-people-and-data` | 8 |
| `usable-by-people` | 6 |
| `fits-surroundings` | 4 |
| `easy-to-change` | 8 |
| `evidence-quality` | 8 |
| `ai-specific` | 4 |

Why 53, and why nine:

- **The list is closed.** A project can only name an id the registry has. A typo is an error, not
  a new dimension.
- **It started as 52.** One entry, data integrity and migrations, split in two. The result is 53 ids.
- **Seven families follow ISO/IEC 25010:2023 loosely.** The last two are Sparkle's own, because
  the standard has no place for them: the quality of the *evidence* (did the tests prove
  anything, did every step run), and the AI-specific dimensions.
- **Nine is a fixed shape.** The profile (see "The profile, the verdict and the gaps") always shows nine families, so it keeps its
  shape when a project changes its choices.

Each dimension also says *how* it is checked. There are three kinds:

| Kind | Who decides | How many |
|---|---|---|
| a script | A script or a test run, pass or fail | 24 |
| a lens | An agent reads the change against a written checklist | 19 |
| a person | A named person signs off, with a linked artefact | 10 |

29 dimensions have a checker today. 24 do not. They are legal ids, so a project can set them
`off` or `n/a`, but nothing reads them yet.

Design record: [§ The dimension list](quality-programme-design.md#the-dimension-list);
[§ The registry entry](quality-programme-design.md#the-registry-entry).

---

## Choosing: `enforce`, `advise`, `off`, `n/a`

A project picks its own in an optional file, `.sparkle/quality.md`. One entry per dimension it
has a view on:

| Mode | What it means |
|---|---|
| `enforce` | Checked. A failure blocks. |
| `advise` | Checked and reported. **Never blocks.** |
| `off` | Not checked. Shown as not covered. |
| `n/a — <reason>` | Does not apply to this project. The reason is required, and the reviewer sees it. |

Sparkle checks that file before anything reads it, and the check has no override flag. These are refused:

- an id that is not in the registry;
- `n/a` with no reason;
- `enforce` on a dimension that has no checker. You cannot demand what nothing can measure;
- `enforce` on a nightly or weekly dimension until the generated workflow that records it exists.

**With no `quality.md`, you get the defaults.** They are what the build already checked before the
programme existed, plus one advised reading, `testability`. To see them, run
`bash scripts/quality-topology-check.sh --effective` in an empty folder:

```
enforce  (14)  functional-correctness  functional-completeness  regression-safety
               resource-use  fault-tolerance  observability  operability
               code-security  api-security  llm-security  structure-drift
               documentation-accuracy  test-effectiveness  process-integrity
advise   (4)   readability-complexity  code-smells  testability  naming-glossary
off      (35)  everything else
```

`api-security` and `llm-security` only apply when the change touches an API or a model call. On
any other change they read `skipped`, which is not a miss.

`/sparkle:ignite` proposes a `quality.md` from what the project is: every dimension that is off
by default, has a checker, fits (a UI, an API, a model call, a data store, package
dependencies) and can be read now, as `advise` unless you pick `enforce`. What cannot be read yet
is listed as "needs X first" (an allow-list, a coverage or eval command). It writes the file only when you say yes. It leaves out what a config file already
covers, such as a coverage config or Dependabot, because a config file is never a reading.

One more rule: **a change is judged by the rules on the base branch.** A pull request cannot
loosen its own bar by editing `quality.md`. The edit counts from the next pull request.

Design record: [§ Does advise ever block](quality-programme-design.md#does-advise-ever-block);
[§ Who may set n/a](quality-programme-design.md#who-may-set-na-and-who-may-attest);
[§ The baseline](quality-programme-design.md#the-baseline-what-a-project-already-covers-2026-11-05);
[§ Licence compliance, read from the SBOM](quality-programme-design.md#licence-compliance-read-from-the-sbom-2026-11-06);
[§ A change is judged by the base's quality rules](quality-programme-design.md#a-change-is-judged-by-the-bases-quality-rules-2026-11-07-19230).
The file's shape is in `templates/quality-template.md`.

---

## How a reading is proven

**A script writes the reading. A model's say-so is not one.**

For each dimension a project chose, after each build phase, `scripts/quality-evidence.sh` writes
one *evidence line* into the task file:

```
dimension | mode | checker | measured | threshold | result
```

`result` is one of these: `pass` or `fail` (the measured value against the threshold),
`skipped — <reason>` (the dimension did not apply), `not covered — <reason>`, or `pending` (a
reading that arrives later, such as latency). A `pending` line still pending when the task closes reads `not covered`.

**Not covered is its own answer.** If a reading cannot be made, it says so. It is never a pass.
The script gives these as examples:

- the flake check runs the test suite five times. A run that hangs, or a command the shell
  cannot run, reads `not covered`. Five failures are not a flake either: they read 0, with a note
  that the suite is red.
- a licence reading with no fresh dependency list, or over a lockfile Sparkle cannot read (Bun's
  binary `bun.lockb`), reads `not covered`.
- an eval run that prints a line in the wrong shape, or none, reads `not covered`.
- a checklist the agent was never sent reads `not covered — lens not delivered to the agent`.

Where a script can count, a script counts. `naming-glossary` is the output of `glossary-lint.sh`.
`readability-complexity` is `structure-scan.sh`'s count of changed files over the size limit.
`documentation-accuracy` counts doc references that point at nothing.
`licence-compliance`, `latency`, `diff-coverage` and the two eval dimensions are read from the
output of a script, too. For naming and readability, the agent's own count was dropped as a reading
once the script existed.

**The lens dimensions are the honest exception.** There, an agent does the judging: it reads the
diff against a written checklist. What a script proves is the shape around that judgment:

1. The checklist was pasted into the agent's prompt, and a hook logged that it was.
2. The agent's report agrees with itself (`standards-report-check.sh`). Each finding carries its
   lens, and the counts match the findings.
3. Only then does `quality-evidence.sh` read the value, and `commit-guard.sh` refuses the commit
   if a lens was not sent.

A model still decides whether the diff has a flaw. Sparkle can prove it was asked the right
question and answered in a form that can be checked. It does not claim more.

The ten dimensions that need a person (`solves-real-problem`, `safety`, `user-satisfaction`
and seven more) have no checker at all. The profile shows them as having no attestation record.

Design record: [§ Evidence lines](quality-programme-design.md#evidence-lines-2026-11-04);
[§ The standards agent's lenses](quality-programme-design.md#the-standards-agents-lenses-2026-11-04);
[§ The lenses are pasted](quality-programme-design.md#the-lenses-are-pasted-and-the-paste-is-proven-2026-11-05);
[§ Flake detection, nightly](quality-programme-design.md#flake-detection-nightly-2026-11-08);
[§ The eval runner](quality-programme-design.md#the-eval-runner-2026-11-08-19270).

---

## Where readings come from

A reading arrives one of four ways. They differ only in when they run. Each dimension has a **cadence** that says which: per phase (or per pull request, or per push), at verify, nightly or weekly, or at release.

```mermaid
flowchart LR
    subgraph Phase["Per phase: /sparkle:build"]
        S7["The verifier: affected tests, build, lint,<br/>and the scripts that need a run<br/>(phase-tagged evals, diff coverage)"]
        S8["The standards and adversarial checks:<br/>standards agent (lenses), adversarial verifier"]
        S10["Update Sparkle's files: quality-evidence.sh<br/>writes one line per dimension"]
        S7 --> S10
        S8 --> S10
    end
    S10 --> TL[("Trust Ledger<br/>in the task file,<br/>on the metadata branch")]

    subgraph CI["In CI: generated workflows"]
        PR["per-pr: project tests,<br/>plus the verdict job"]
        SCH["nightly / weekly:<br/>dependency-audit, flake-scan,<br/>mutation sweep"]
    end
    SCH --> RB[("sparkle-readings branch<br/>readings/&lt;id&gt;.tsv")]
    SCH -.->|"enforced and failing"| ISS["a GitHub issue,<br/>closed on the next pass"]

    TL --> PROF["quality-profile.sh"]
    RB --> PROF
    PR --> PROF
    PROF --> OUT["profile, gaps, verdict"]
```

**Per phase.** Each build phase runs its checks, then the update of Sparkle's files writes the evidence lines into that
phase's Trust Ledger, in the task file. A task that drops `spec` has one pass and no phases, so it writes one Trust Ledger block with no phase number.
The task files live on the *metadata branch*, the branch that holds Sparkle's own records.
Build reads the per-phase, per-pull-request and per-push dimensions. A dimension that runs nightly,
weekly or at release reads `skipped — runs <cadence>, not per phase` in build: its reading comes
from the scheduled run, not from the phase.

**At verify.** `latency` has the cadence `verify`, for both an API and a web UI. A phase writes
its `latency` line as `pending`, because the app is not running yet. `/sparkle:verify` then
measures it: Apdex for an API (`scripts/latency-apdex.sh --verify`, which for now starts its own
copy of the service with the command `profile.md` § Commands declares, not the app verify started), and
Core Web Vitals (LCP, INP and CLS) on each page for a UI, judged by `scripts/web-vitals.sh`.
The verify capture fills the pending line in with `quality-evidence.sh --verify`
(design record § Core Web Vitals, read from the browser walk). A line still pending when the task closes reads `not covered`.

**On every pull request.** `scripts/quality-ci.sh` generates `sparkle-quality-per-pr.yml`. It runs
the project's own test, build and lint commands, and a `sparkle-verdict` job that asks the
verdict question. `/sparkle:ignite` shows the file and writes it only on a yes.
`/sparkle:doctor` reports when it has drifted from `quality.md`.

**Nightly and weekly.** Some readings cannot come from a phase, because nobody is changing code
when they are due. The generated nightly and weekly workflows run these scripts:

- `dependency-audit.sh` reads `supply-chain` and `tech-debt-freshness`.
- `flake-scan.sh` reads `flake-detection`.
- `eval-nightly.sh` runs the full set of eval cases for `output-accuracy-evals` (and `grounding`).
  A phase runs only the cases tagged `phase` (every case, when none is tagged), so the nightly
  run is where the rest get read. The nightly job is given no API key yet, so an eval command
  that calls a model reads "not covered" there.
- `mutation-sweep.sh` mutation-tests one suspect module a week, the one with the most
  `fix:` commits in the last 28 days. It runs only when the project keeps `.sparkle/mutation.md`, and its result is
  always `advise`. It never blocks and never opens an issue.

Each run then appends its lines to `readings/<id>.tsv` on `sparkle-readings`, a branch of its own
that nothing merges. If an *enforced* dimension fails or cannot be read, a script opens one GitHub
issue for it. A repeat failure comments on the same issue. A pass closes it.

Design record: [§ The CI generator](quality-programme-design.md#the-ci-generator-who-runs-it-and-what-it-reports);
[§ The generated CI, first part](quality-programme-design.md#the-generated-ci-first-part-2026-11-05);
[§ Sparkle on the CI runner, and the verdict step](quality-programme-design.md#sparkle-on-the-ci-runner-and-the-verdict-step-2026-11-06);
[§ Scheduled readings get a home](quality-programme-design.md#scheduled-readings-get-a-home-2026-11-07);
[§ A failed scheduled run opens an issue](quality-programme-design.md#a-failed-scheduled-run-opens-an-issue-2026-11-08-19250);
[§ The weekly sweep](quality-programme-design.md#the-weekly-mutation-sweep-2026-11-08-19260).

---

## The profile, the verdict and the gaps

`scripts/quality-profile.sh` reads all of the above from git and answers one question: **for each
dimension the project chose, where does it stand?**

For each chosen dimension (`enforce` or `advise`) it shows the latest reading, how far it is from
the target, and whether the reading is still fresh. Each state means something exact:

- **met**: the latest reading meets the target.
- **below**: the latest reading misses it.
- **hollow**: there is no fresh reading. Hollow counts as *not met*.
- **not applied**: the dimension did not apply to the recent work, so it is not counted.

A reading goes stale when the two most recent tasks after it recorded nothing for that dimension. A
nightly reading goes stale after 2 days, a weekly one after 14. Release readings are hollow,
because nothing records them yet. A skipped task is not a miss.

The profile is shown to a human in two places. `/sparkle:close` puts it in the trust package, with
the task being closed laid on top. `/sparkle:go status` shows it for the whole project.

**The verdict** is the same data as a yes or no for CI: `quality-profile.sh --verdict`.

- It exits 0 when every `enforce` dimension that applies is met and fresh.
- It exits 1 otherwise, and names each dimension that is below or hollow.
- `advise` is never counted.
- With no reading anywhere it exits 0 and says `nothing measured yet — verdict not applied`. A
  brand new project is not failed for having no history.

**There is no overall score.** No total, no grade, no badge, and no "73 percent". A miss on
`code-security` is not made up for by a pass on `latency`. The verdict lists dimensions, one by one.

**Gaps are listed cheapest to close first.** The profile ends with the dimensions that are below
or hollow, ordered by *the kind of work it takes to close them*, not by how far from target they are:

```
rerun  ->  fix  ->  raise  ->  build
 |          |         |          |
 |          |         |          nothing can read it yet: build the checker
 |          |         below on a ratio (diff coverage, Apdex): raise a share
 |          below on a count or a yes/no: fix the findings it names
 hollow, and a checker exists: run it again
```

Inside a step: fewest findings first, then the one nearest its target, then id. No place in the
order has a number, and no cost is added up. This is what a fresh project with the default topology
prints (no task files yet), cut to its first lines:

```
GAPS, CHEAPEST TO CLOSE FIRST
| Dimension     | Family                   | Mode    | State  | To close it        | ...
| api-security  | protects-people-and-data | enforce | hollow | re-run its checker | ...
| code-security | protects-people-and-data | enforce | hollow | re-run its checker | ...
| code-smells   | easy-to-change           | advise  | hollow | re-run its checker | ...
```

The same machinery, kept apart, gives a **release rollup**. `/sparkle:roadmap` prints a table of a
version's closed tasks: per dimension, how many met, missed, skipped, or had no evidence. It never
blocks a release.

Design record: [§ The sparkle profile: where](quality-programme-design.md#the-sparkle-profile-where-readings-live);
[§ The sparkle profile, first part](quality-programme-design.md#the-sparkle-profile-first-part-the-rows-2026-11-05);
[§ The sparkle verdict](quality-programme-design.md#the-sparkle-verdict-2026-11-05);
[§ The release rollup](quality-programme-design.md#the-release-rollup-2026-11-08-19260);
[§ Gaps ordered by cost to close](quality-programme-design.md#gaps-ordered-by-cost-to-close-2026-11-08-19260).

---

## What is deliberately not measured

Each of these was a decision, with a reason.

| Not measured | Why |
|---|---|
| **An overall score or badge** | One number hides which dimension is weak, and lets a pass offset a miss. The programme rules it out ([§ The sparkle profile: where](quality-programme-design.md#the-sparkle-profile-where-readings-live)). |
| **A model's own count, where a script can count** | A model restating a number is not a reading. Naming and readability moved to scripts for this reason. |
| **A config file as proof** | A coverage config or a Dependabot file shows intent, not a result. It is never a reading ([§ The baseline](quality-programme-design.md#the-baseline-what-a-project-already-covers-2026-11-05)). |
| **Anything `advise` covers, as a block** | `advise` reports and never blocks. To make it block, `enforce` it ([§ Does advise ever block](quality-programme-design.md#does-advise-ever-block)). |
| **The ten person-judged dimensions** | They have no checker and no attestation record yet. They read as hollow. The record would show a name, and could not count or block anything ([§ The sparkle profile, first part](quality-programme-design.md#the-sparkle-profile-first-part-the-rows-2026-11-05)). |
| **Release-cadence dimensions** | Nothing records a release reading yet, so these cannot be `enforce`d. |
| **The mutation sweep as a gate** | It is a weekly trend on one module. Its line is always `advise` ([§ The weekly sweep](quality-programme-design.md#the-weekly-mutation-sweep-2026-11-08-19260)). |
| **Fairness, and model cost over time** | `fairness-transparency` is pinned to a standard and parked. `model-cost-drift` waits until the eval runner has run on a real project. Eval target is 0.9, not 1.0, because a model's answers vary between runs ([§ The AI-specific family, design pass](quality-programme-design.md#the-ai-specific-family-design-pass-2026-11-08)). |

The 24 dimensions with no checker (those ten and fourteen more) are listed in the registry with an
empty `checker`. They are not hidden. A project can set one to `advise`. It then shows as a gap,
last in the order, because building the checker is the most work. A dimension left `off` is not in
the profile at all.

---

## Reading this against the code

Check this page against the code:

```bash
bash scripts/quality-topology-check.sh --effective   # the 53 rows, as a project with no quality.md gets them
bash scripts/quality-topology-check.sh .sparkle/quality.md   # check your own choices
bash scripts/quality-profile.sh --ref <metadata_branch> --as-of "$(date -u +%Y-%m-%d)"
bash scripts/quality-profile.sh --ref <metadata_branch> --as-of "$(date -u +%Y-%m-%d)" --verdict
```

Run them from the project root. Each script's header comment says what it reads and when it refuses.
