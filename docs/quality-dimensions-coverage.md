# Software quality dimensions: where Sparkle stands

**Status**: Re-assessment against Sparkle 20.0.0. The 2026-09-30 version, which rated Sparkle 9.3.0, is in git history. Every rating below is read from the code as it is now. The testability row and the default counts were updated for 24.0.0.
**Date**: 2026-11-10, against Sparkle 20.0.0
**Roadmap**: `ROADMAP.md` Phase 87 (the quality programme) built the registry, the checkers and the reports named here. Its open items, and the other open phases that touch a dimension, are in the last column of the map.
**Rendered copy**: [`quality-dimensions-coverage.html`](quality-dimensions-coverage.html) has the same content with filters and coverage bars. This markdown file is the source of truth; if the two disagree, this one wins, and the HTML should be regenerated or corrected.

## Bottom line

Sparkle knows 53 quality dimensions (`context/quality-registry.yaml`). It has a checker for **30** of them. **19** are ● Enforced and **11** are ◐ Partial. The other 23 have no checker: 12 are ○ Declared only and 11 are ✕ Nothing.

A project that has not written a `.sparkle/quality.md` gets 14 dimensions enforced and 4 advised. The other 35 are off until the project opts in. 12 of the 30 with a checker are in that off group.

Two cautions:

- **9 of the 14 enforced by default are judged by an agent.** The agent reads the change against a written checklist. Sparkle proves the checklist was handed over and the report agrees with itself. It cannot prove the judgment is right.
- **None of it has run on a real project yet.** The checkers are covered by Sparkle's own tests and the Hello World fixture. The first real run is `ROADMAP.md` Phase 15.

## How to read this

| Mark | Meaning |
|---|---|
| ● Enforced | A checker reads it and writes an evidence line, on every phase or on a schedule. A miss blocks when the project sets the dimension to `enforce`. It covers what the registry asks, within the limits the Evidence column states |
| ◐ Partial | A checker exists, but it covers part of the question (one slice, some stacks, some kinds of change), runs only on demand, or writes no reading a project could enforce |
| ○ Declared only | The registry names it, often with a pinned standard. Another check may touch it in passing. It has no checker of its own, so it has no reading and cannot be enforced |
| ✕ Nothing | Only the registry id. Nothing in Sparkle looks at it |

- **Default** is the mode a project gets with no `quality.md`: `enforce` blocks on a miss, `advise` reports and never blocks, `off` is not checked and shows as "not covered". The mark says what the checker can do. The Default column says whether it runs out of the box.
- **Script** means a script or a test run gives the reading. **Lens** means an agent judges, against a checklist pasted into its prompt. A script then proves the checklist was sent and the report is consistent.
- A reading that cannot be made says `not covered`. It is never a pass. Several checkers need a command the project declares (latency, evals, coverage). Without one, they read `not covered`.
- A config file is never a reading.

Family names follow [ISO/IEC 25010:2023](https://quality.arc42.org/articles/iso-25010-update-2023) loosely; the Quality of the evidence itself and AI-specific families are additions the standard does not cover. **The ratings are my reading of the code, not test results.** For each of the 29 checkers I opened the script or lens and found where it is wired: the build steps, `quality-evidence.sh`, the generated CI. I did not run them on a real project. The last column says where the roadmap plans to close the gap. "No roadmap home" means no open phase covers it.

## Coverage at a glance

| Family | ● | ◐ | ○ | ✕ | Total |
|---|---|---|---|---|---|
| Behaves correctly | 2 | 1 | 1 | 2 | 6 |
| Performs and scales | 1 | 1 | 1 | 1 | 4 |
| Stays up and can be run | 1 | 2 | 1 | 1 | 5 |
| Protects people and data | 5 | 0 | 2 | 1 | 8 |
| Usable by people | 0 | 1 | 3 | 2 | 6 |
| Fits its surroundings | 2 | 0 | 1 | 1 | 4 |
| Easy to change | 2 | 5 | 0 | 1 | 8 |
| Quality of the evidence itself | 4 | 1 | 2 | 1 | 8 |
| AI-specific | 2 | 0 | 1 | 1 | 4 |
| **All** | **19** | **11** | **12** | **11** | **53** |

Of the 23 dimensions rated ○ or ✕, 11 have no roadmap home. 10 are judged by a person and wait on the parked attestation record (`ROADMAP.md` Phase 87, Wave 4). 2 (traceability and model cost and drift) have an open phase.

## The map

### Behaves correctly

*Does it do the right thing, and keep doing it?*

| Dimension | Today | Default | Evidence | Roadmap |
|---|---|---|---|---|
| Functional correctness | ● | enforce | Script. TDD red then green, then the verifier runs the affected tests each phase, and `/sparkle:verify` runs the full suite once. The reading is whether any test fails. `commit-guard.sh` refuses a commit when a kept step has no agent dispatch on record | no gap |
| Functional completeness | ◐ | enforce | Lens. Checks a user-facing feature can be used from its entry point to its success state, but only when the task has a journey design. The whole-spec check (Story Complete, `spec-gate.sh`) is opt-in | Phase 18b (blocked) |
| Solves the real problem | ○ | off | `/sparkle:spec`'s feature spec, research and design options ask it before build. Nothing reads a result after ship. A person judges it, and there is no checker | Parked: attestation record |
| Regression safety | ● | enforce | Script. The verifier runs the affected tests each phase and the full suite runs once at verify. The reading is the count of new failures, against 0. Failures listed in `profile.md` under Known Failures are not counted | no gap |
| Data integrity | ✕ | off | Nothing. No checker, no lens | No roadmap home |
| Migration safety | ✕ | off | Nothing. The technology template has a "Migration Notes" line, and nothing reads it | No roadmap home |

### Performs and scales

*Fast enough, small enough, cheap enough, big enough.*

| Dimension | Today | Default | Evidence | Roadmap |
|---|---|---|---|---|
| Latency | ● | off | Script. An API's check runs a command the project declares in `profile.md`, and `latency-apdex.sh` scores the response times by [Apdex 1.1](https://www.apdex.org/wp-content/uploads/2020/09/ApdexTechnicalSpecificationV11_000.pdf) (target 0.85 at T=300ms). Both halves run at `/sparkle:verify`, against the running app (cadence `verify`; build writes the line `pending` and the verify capture fills it): an API by `latency-apdex.sh --verify`; a UI from the browser run's Core Web Vitals (LCP, INP, CLS) at the 75th percentile, against [web.dev's "good" thresholds](https://web.dev/articles/vitals). No command, or no walk, reads `not covered` | no gap |
| Resource use (CPU, memory, size, energy) | ◐ | enforce | Lens. Looks for obvious performance faults by reading the change. Nothing measures memory, size or CPU | No roadmap home |
| Capacity and scalability | ○ | off | The options stage scores scalability when `/sparkle:spec`'s options stage runs. Nothing measures it | No roadmap home |
| Cost efficiency of the built product | ✕ | off | Sparkle tracks its own token cost, not the project's running cost | No roadmap home |

### Stays up and can be run

*Keeps working when things fail; people can operate it.*

| Dimension | Today | Default | Evidence | Roadmap |
|---|---|---|---|---|
| Availability and SLOs | ○ | off | The registry pins the [Google SRE book's SLO chapter](https://sre.google/sre-book/service-level-objectives/) and a 0.995 target. Nothing measures availability | Parked: attestation record |
| Fault tolerance | ◐ | enforce | Lens. Reads how the change handles its errors. When the diff has error-handling code, the adversarial check also writes fault-injection tests (`adversarial-techniques.sh`). A fleet-wide chaos harness is out of scope | Phase 15 (replay fault injection on a real bug) |
| Recoverability (rollback, backup) | ✕ | off | Nothing for the built product | Parked: attestation record |
| Observability | ● | enforce | Lens. The logs, trace and metrics checklist. Skipped when the change touches no service code | no gap |
| Operability (deploy, config, runbooks) | ◐ | enforce | Lens. The 12-factor config check only: configuration lives outside the code. No deploy or runbook check | No roadmap home |

### Protects people and data

*Security, privacy, legal, safety.*

| Dimension | Today | Default | Evidence | Roadmap |
|---|---|---|---|---|
| Code-level security | ● | enforce | Lens plus script. The lens is pinned to [OWASP ASVS 5.0.0](https://asvs.owasp.org/) (Level 1, Level 2 for auth, payment and personal-data work). The `secrets-scan-guard.sh` hook blocks a commit or push that carries a credential-shaped string | Phase 15 (a real review that cites an ASVS item) |
| API security | ● | enforce | Lens. The [OWASP API Security Top 10 2023](https://api-security.owasp.org/editions/2023/en/0x11-t10). Loads only when `api-surface.sh` says the change touches an API | Phase 15 (a real API phase) |
| LLM and agent security | ● | enforce | Lens. The [OWASP Top 10 for LLM Applications 2025](https://genai.owasp.org/llm-top-10/). Loads only when `llm-surface.sh` says the change touches a model call or agent | no gap |
| Supply chain (known vulnerabilities) | ● | off | Script, nightly. `dependency-audit.sh` runs [OSV-Scanner](https://google.github.io/osv-scanner/) over the lockfiles and counts vulnerabilities rated high or above. A manifest with no lockfile reads `not covered` | no gap |
| Licence compliance | ● | off | Script. `licence-scan.sh` reads CycloneDX SBOMs the verifier builds, one per folder and ecosystem, and counts dependencies whose licence is not on the project's allow-list. A lockfile it cannot read (Bun's binary `bun.lockb`) reads `not covered` | no gap |
| Privacy | ○ | off | The code-security lens flags sensitive data in logs, and counts it there. Privacy has no checker of its own | No roadmap home |
| Regulatory compliance (GDPR, SOC2, HIPAA) | ○ | off | An example row in `standards-template.md` names HIPAA and SOC 2. Nothing checks it | Parked: attestation record |
| Safety (harm to people) | ✕ | off | Nothing | Parked: attestation record |

### Usable by people

*Can real people, including those with disabilities, get their job done?*

| Dimension | Today | Default | Evidence | Roadmap |
|---|---|---|---|---|
| Accessibility | ◐ | off | `/sparkle:verify`'s browser run runs [axe-core](https://github.com/dequelabs/axe-core), and `wcag-criteria.md` names the [WCAG 2.2](https://www.w3.org/TR/WCAG22/) criterion behind each finding. It runs on demand and writes no evidence line, so enforcing it would read `not covered` | Phase 15 (a real UI run); no home for recording a reading |
| Usability and error prevention | ○ | off | Design agents ask it. The run reports confusing messages as findings. The registry names no checker | No roadmap home |
| UX consistency | ○ | off | The run checks `ux-patterns.md` and reports `ux-consistency` findings on demand. The registry names no checker, and no evidence line is written | No roadmap home |
| Internationalization | ✕ | off | Nothing | No roadmap home |
| Responsive and device fit | ○ | off | The run reports `responsive` findings on demand. The registry names no checker, and no evidence line is written | No roadmap home |
| User satisfaction and outcomes | ✕ | off | Nothing | Parked: attestation record |

### Fits its surroundings

*Works with other systems, platforms and versions.*

| Dimension | Today | Default | Evidence | Roadmap |
|---|---|---|---|---|
| Interoperability and contracts | ● | off | Script. `api-spec-lint.sh` counts the errors [Spectral](https://github.com/stoplightio/spectral) finds in the project's OpenAPI documents, against the project's own `.spectral.yaml`. No document, no ruleset or no `spectral` reads `not covered` | Phase 91 (spec versus code, for code-first projects) |
| API compatibility over time | ● | off | Script. `api-breaking.sh` counts the breaking changes [oasdiff](https://github.com/oasdiff/oasdiff) finds between HEAD's OpenAPI documents and the phase's. A project with no OpenAPI document reads `not covered` | Phase 91 (spec versus code, for code-first projects) |
| Browser and platform support | ○ | off | A "Browser/device support" line in `product-template.md`. The E2E runner only drives Chrome | No roadmap home |
| Portability and installability | ✕ | off | Nothing | No roadmap home |

### Easy to change

*Can the next person understand and modify it safely?*

| Dimension | Today | Default | Evidence | Roadmap |
|---|---|---|---|---|
| Readability and complexity | ◐ | advise | Script. `structure-scan.sh --per-file` counts changed files the phase pushed over 500 lines or 15 imports. That is size only, not complexity. The lens adds findings, but its count is not the reading | No roadmap home |
| Structure and drift | ● | enforce | Lens. Checks the change against the principles and architecture in `profile.md` | no gap |
| Code smells | ◐ | advise | Lens. A short list: library reinvention, type-safety escapes, dead code, magic numbers. Findings are Major, never Blocker. Open-ended structural critique is left to the human at the gate | None: Phase 45 (nine missing smells) was dropped 2026-11-10 |
| Testability | ◐ | advise | Script. `testability-scan.sh` counts the changed source files that no test names (the name match Scout's `tests` column uses). It does not say a test is good or that the file can run alone | No roadmap home |
| Documentation accuracy | ◐ | enforce | Script plus lens. `doc-accuracy.sh` counts paths, links, anchors and package scripts that the README, CONTRIBUTING and `docs/` name and the change leaves unresolved. It does not fetch URLs. The lens checks API docs on API work. Whether prose still matches the code is not checked otherwise | Phase 87 Wave 4 (line-citation check, API spec against code); Phase 82 |
| Tech debt and dependency freshness | ◐ | off | Script, nightly. `dependency-audit.sh` counts npm and NuGet packages a major version behind, and debt (TODO markers, oversize files) added since a reading 30 or more days old. Python and other ecosystems are not counted | No roadmap home |
| Naming and glossary consistency | ● | advise | Script. `glossary-lint.sh` counts known-wrong names against the glossary `/sparkle:c4` builds. No glossary reads `skipped` | no gap |
| Team comprehension | ✕ | off | Nothing measures it | No roadmap home |

### Quality of the evidence itself

*Are the tests and the process trustworthy?*

| Dimension | Today | Default | Evidence | Roadmap |
|---|---|---|---|---|
| Test effectiveness (mutation) | ● | enforce | Script plus agent. The adversarial check mutation-tests the phase's diff with [Stryker](https://stryker-mutator.io/) (.NET, JS/TS) or the Python equivalent, and `adversarial-guard.sh` refuses any kept test that has no proof (passes on the clean code, fails on a broken copy). Only .NET, JS/TS and Python are supported. Other stacks are listed but untested, and Bun's own test runner has no tool, so those record `n/a`. A weekly sweep of one suspect module is advise-only | no gap |
| Diff coverage | ● | off | Script. `diff-coverage.sh` reads the project's LCOV or Cobertura report and gives the share of changed lines a test ran (target 0.8). Needs a coverage command | no gap |
| Flake detection | ● | off | Script, nightly. `flake-scan.sh` runs the Full Suite 5 times and counts the runs whose result disagrees with the rest. It does not name the flaky test | no gap |
| Technique breadth (property, contract, fault injection, characterization) | ◐ | off | `adversarial-techniques.sh` picks the attacks the adversarial check runs: mutation and edge cases always, fault injection and contract tests when the diff calls for them. Characterization fires only for a `Technology` work item, and none exists yet. The registry gives it no target, so no evidence line is written | Phase 60 (the `Technology` type); Phase 15 |
| Traceability, requirement to test | ○ | off | Acceptance-criterion ids and `taxonomy-lint.sh` check the spec's shape. Nothing links a criterion to the test that proves it | Phase 18b (blocked) |
| Review quality at the human gate | ○ | off | The trust package puts the readings in front of the reviewer. Nothing records how good the review was | Phase 77; parked attestation record |
| Delivery health (DORA) | ✕ | off | Nothing | No roadmap home (Phase 66 is adjacent: it measures the human's load instead) |
| Process integrity | ● | enforce | Script. `commit-guard.sh`, `phase-approval-check.sh`, `investigation-guard.sh`, `standards-report-check.sh`, `pr-body-guard.sh`, the protected-branch hook and the dispatch record. None has an override flag | no gap |

### AI-specific

*Only when the project being built uses a model.*

| Dimension | Today | Default | Evidence | Roadmap |
|---|---|---|---|---|
| Output accuracy and evals | ● | off | Script. `eval-run.sh` runs the eval command the project declares in `profile.md` and reads its `pass` and `fail` lines. The reading is the pass ratio (target 0.9). A phase runs only the cases tagged `phase` (every case when none is tagged); a nightly job (`eval-nightly.sh`) runs the full set. Output in the wrong shape reads `not covered` | no gap |
| Grounding and hallucination | ● | off | Script. The same eval run, over the cases tagged `grounding` | no gap |
| Fairness and transparency | ✕ | off | Nothing. No standard is chosen yet | Phase 87 Wave 4 (pin the standard text; parked) |
| Model cost and drift | ○ | off | `eval-run.sh` accepts a `tokens=` field per case so a reading can be built later. Nothing reads it | Phase 87 Wave 4 (needs a real project with model calls) |

## What is left

1. **Run it on a real project.** Phase 15 is the first. Several exit checks wait on it: an ASVS item cited in a real review, an API phase, a WCAG finding from a real UI run, and fault injection replayed against a real bug. Its run is on Story Complete, which makes no model calls, so it cannot test the AI-specific family.
2. **The person-judged dimensions (10).** They have no checker and default to `off`. A dimension with no checker cannot be set to `enforce`. The attestation record is parked until one can be enforced.
3. **Dimensions with no checker and no plan (11).** Data integrity, migration safety, capacity, privacy, usability, UX consistency, internationalization, responsive fit, platform support, portability and delivery health. Some may stay empty on purpose: Sparkle is unused, and the standing preference is less surface, not more.
4. **Partial ratings with a known next step.** Documentation accuracy (line-citation check and spec against code), technique breadth (Phase 60), and accessibility (a reading per pull request, which nothing records yet).
5. **Partial ratings with no plan.** Resource use has no measured budget, only a reading of the diff. Operability stops at configuration. Readability measures size only. Testability checks only that a test names the file. Tech-debt freshness skips Python.

## How a reading is made

```
Registry  ->  Topology  ->  Spec + plan  ->  Checkers  ->  Evidence lines  ->  Profile and verdict
```

- **Registry** (`context/quality-registry.yaml`): every dimension, its question, checker, default mode, cadence and target.
- **Topology** (`.sparkle/quality.md`, optional): this project's choice per dimension, `enforce`, `advise`, `off` or `n/a — <reason>`. `quality-topology-check.sh` refuses an unknown id, an `n/a` with no reason, and `enforce` on a dimension with no checker. A change is judged by the base branch's file, so a pull request cannot loosen its own bar.
- **Spec + plan**: each dimension raised to `enforce` needs an acceptance criterion in the spec (`taxonomy-lint.sh`, its `verification-method` rule).
- **Checkers**: scripts, agent lenses, and (not yet) person-judged records. They run each phase (build), at `/sparkle:verify` on the running app, on each pull request in the generated CI, or nightly and weekly. A dimension whose cadence is nightly, weekly or release reads `skipped — runs <cadence>, not per phase` in build.
- **Evidence lines**: one per dimension per phase, written by `quality-evidence.sh` into the task file. Scheduled readings go to the `sparkle-readings` branch.
- **Profile and verdict**: `quality-profile.sh` shows each chosen dimension's latest reading. `--verdict` exits 1 when an enforced dimension is below target or has no fresh reading. There is no overall score.

**A project topology** (from `templates/quality-template.md`):

```yaml
dimensions:
  - id: diff-coverage
    mode: enforce
    threshold: "0.9"

  - id: availability-slo
    mode: off
    threshold: "0.999"

  - id: llm-security
    mode: "n/a — the product makes no model calls"
```

**An evidence line** (the format is the script's; the values are illustrative):

```
licence-compliance | enforce | scripts/licence-scan.sh — read: node | 0 | 0 | pass
latency | enforce | scripts/latency-apdex.sh | 0.71 | 0.85 | fail
platform-support | off | none | - | - | not covered — off in quality.md
```

`docs/quality-in-plain-words.md` explains the programme for a reader new to it, and `docs/quality-programme-design.md` records each decision.

## Risks and tensions

- **Adoption tension.** Sparkle is unused and the standing preference is to remove surface area, not add it. A 53-entry registry only pays off if projects use it. The default topology is what the build already checked, plus the advised `testability` reading, so an unmodified project sees one new line that never blocks.
- **Lens checks are judgment, not measurement.** 12 of the 30 checkers are lenses, and 9 of the 14 dimensions enforced by default are read from the standards agent's report. Putting them in a registry makes them visible. It does not make them reliable. Prefer a script where one can count.
- **Off by default.** 12 of the 30 checkers are off until a project opts in, among them licence, supply chain, latency, coverage and flake detection. `/sparkle:ignite` proposes them, and writes `quality.md` only on a yes.
- **Human attestation can become a rubber stamp.** A recorded sign-off proves someone clicked, not that the dimension was assessed. That is part of why the record is parked.
- **Surface detection is a heuristic.** Only API and LLM work have a fact script (`api-surface.sh`, `llm-surface.sh`). For a surface with none, a security dimension fails closed and loads, and any other dimension is skipped.
- **Standard drift.** The registry pins a version per standard: ASVS 5.0.0, the API Top 10 2023, the LLM Top 10 2025, WCAG 2.2, and a vendored axe-core whose rule table a test holds to the vendored copy. A newer version of any of them is not read until someone moves the pin.

## Basis and sources

- [ISO/IEC 25010:2023, product quality model](https://quality.arc42.org/articles/iso-25010-update-2023) (arc42's summary of what changed in the 2023 revision): nine characteristics, including safety, interaction capability and flexibility (flexibility replaced portability). Family names here follow it loosely; the Quality of the evidence itself and AI-specific families are additions.

**What I read in the repo:**

- `context/quality-registry.yaml`, and `scripts/quality-topology-check.sh --effective` for the defaults
- `docs/quality-in-plain-words.md` and `docs/quality-programme-design.md`
- `scripts/quality-evidence.sh`, `scripts/quality-lenses.sh`, `scripts/quality-ci.sh`, `scripts/quality-profile.sh` and the header of each checker script named in the map
- `context/lenses/` (all 14 lenses), `agents/build-verifier-agent.md`, `agents/build-adversarial-verifier-agent.md`, `agents/e2e-synthesizer-agent.md`
- `templates/quality-template.md`, `templates/product-template.md`, `templates/standards-template.md`
- `ROADMAP.md`: the queue, Phase 87's open Wave 4 items, and the phases named in the last column
- Keyword sweeps of `context/lenses`, `agents/` and `templates/` for migration, rollback, privacy, i18n, scalability and compliance
