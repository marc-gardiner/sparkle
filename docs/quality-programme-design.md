# The quality programme: decisions

**Status** (2026-11-10, checked against Sparkle 19.30.0): decided, and built apart from the items
under "Still open". Waves 0 to 3 are built, and so is everything in Wave 4 except those items.
Every decision in the At a glance table below was either built or is recorded as
parked in its own section. This is the Wave 0 record for ROADMAP.md Phase 87, and the later
sections are its dated additions.

**Since § One project profile (ROADMAP.md Phase 69)** the four files `.sparkle/product.md`, `standards.md`,
`architecture.md` and `technology.md` are one file, `.sparkle/profile.md`. The dated sections before
§ One project profile name them as they were when each decision was made; the commands they describe (Install, Full
Suite, Evals, Latency, Coverage) now live in `profile.md` § Commands, read by `scripts/lib/profile.sh`
(§ One project profile), and the table rows below say so.

**Still open** (the live list is `ROADMAP.md` Phase 87, Wave 4):

- `model-cost-drift` (waits for the eval runner to run on a real project with an LLM phase),
  `fairness-transparency` (its standard is pinned and the dimension is parked), and the AI-BOM.
- Documentation accuracy: Phase 82's line-citation check read as a checker over a project's
  docs; API spec against code read as documentation-accuracy's checker (Phase 91's linter itself
  is built, § API design conformance).
- The attestation record for the ten human-attested dimensions (parked, § Who may set n/a), and running the
  evals in CI (§ The eval runner).
- The Wave 1 exit checks that need a real agent run, a real API phase and a real UI walk (Phase 15).

**Date**: 2026-11-03
**Decided by**: Marc, one question at a time, each shown with its options and a recommendation.
Marc took the recommendation on every question except one: § Where the topology lives.
**Sources**: `docs/quality-dimensions-coverage.md` (the 52 dimensions). Two earlier design
records, one on adversarial techniques and one on NFR dimensions, fed § The adversarial record's open decisions and § The NFR record's open decisions; they are
deleted, because their work shipped (Sparkle 18.2.0 to 18.10.0, `CHANGELOG.md`).
`docs/quality-engineering-strategy.md` explains why the test-presence gate was removed.

---

## At a glance

| Question | Decision |
|---|---|
| Where acceptance criteria live | Split by kind. Behaviour criteria stay in the task file (or the universe, when opted in). Quality targets live only in the topology |
| The dimension list | All 52, as a closed set of 53 ids (data integrity splits in two). No persistence family |
| The registry entry | The field list as proposed. `threshold` is a default a project may override |
| Where the topology lives | A new `.sparkle/quality.md`. `product.md`'s NFR groups are deleted, and their content moves into it |
| Does `advise` ever block | Never |
| Who may set `n/a`, and who may attest | Anyone may set `n/a`, with a reason. A project's own author may attest, with a named attester and a linked artefact. The Trust Package shows each one, and marks self-attestation |
| When `applies_when` misfires | Security dimensions fail closed, the rest fail open. Every resolution is logged |
| The CI generator: who runs it and what it reports | Run by `/sparkle:ignite`, drift reported by `/sparkle:doctor`. Git history is the cadence log. A failed scheduled run opens a GitHub issue |
| The sparkle profile: where readings live | Readings on the metadata branch. Stale at twice the cadence. No public badge |
| The adversarial record's open decisions | All four recommendations accepted |
| The NFR record's open decisions | D1 is already settled by Phase 101. D2-D4 recommendations accepted |
| What characterization testing costs | Unit level in the session, integration level in CI |
| Each testing technique, in or out | All seven in, each with an owner (§ Each testing technique, in or out) |
| Evidence lines (2026-11-04) | A script writes them from the fields the phase already records. Six fields, `mode` included (§ Evidence lines) |
| A declaration that bites (2026-11-04) | Only a dimension the project raises to `enforce` needs a criterion. It is an AC block naming the dimension and its checker, never the threshold (§ A declaration that bites) |
| The standards agent's lenses (2026-11-04) | One lens file per dimension under `context/lenses/`. Defaults rise so an unmodified project checks what it checked before. A script lists the lenses, the agent reads them (§ The standards agent's lenses) |
| The generated CI, first part (2026-11-05) | `scripts/quality-ci.sh` writes one `per-pr` workflow that runs the verifier's commands. A job per dimension waits for 1b (§ The generated CI, first part) |
| Ignite writes the CI (2026-11-05) | `/sparkle:ignite` shows a preview of the generated workflow and writes it only when the human says yes (§ Ignite writes the CI) |
| Drift and CI parity (2026-11-05) | `/sparkle:doctor` `generated-ci` reports a CI file that has drifted from the topology. The verifier lists the workflow commands it did not run (§ Drift and CI parity) |
| The lenses are pasted, and the paste is proven (2026-11-05) | The session pastes the loader's `--inject` output, the hook hashes what was sent, and commit-guard `lenses-delivered` refuses a phase whose last standards dispatch lacked a lens (§ The lenses are pasted) |
| Lenses decide their own n/a (2026-11-05) | The loader, not the agent, skips functional-completeness without a journey design and documentation-accuracy without an API surface (§ Lenses decide their own n/a) |
| The sparkle profile, first part: the rows (2026-11-05) | `scripts/quality-profile.sh` works out the rows from the metadata branch and prints them as a text table. The radar and where it shows are 1b and 1c (§ The sparkle profile, first part) |
| The sparkle profile, wired in (2026-11-05) | The trust package pastes the profile's table, with the task being closed laid on top, and `/sparkle:go status` pastes it for the whole project; a failure is shown in its place, never hidden |
| The sparkle profile, second part: the pictures (2026-11-05) | `scripts/quality-profile-svg.sh` draws a radar and a drill-down per family from the rows only, never recomputing; no command shows them yet |
| The sparkle verdict (2026-11-05) | `quality-profile.sh --verdict` exits 0 when every enforced dimension that applies is met and fresh, 1 otherwise, naming each that is not; advise is never counted |
| The baseline: what a project already covers (2026-11-05) | The probe lists a project's coverage, dependency-update, lint and OpenAPI configs; `--propose` never offers those dimensions; ignite ends by showing the first profile. A config file is never a reading |
| Naming-glossary is read from the script (2026-11-05) | `quality-evidence.sh` runs `glossary-lint.sh` itself over the phase's changed files, with the glossary from the metadata branch, and records its RENAME count; the agent's own naming count is no longer a reading |
| The standards report is kept, and its findings carry their lens (2026-11-05) | The hook keeps the standards agent's report, from its result or its SubagentHandback message; each finding is tagged with its lens; `Lens results:` covers every lens, and an advise lens reports a count. The check that compares them is the second part (§ The standards report is kept) |
| The metadata branch's name comes from origin/HEAD (2026-11-06) | `metadata_branch:` is read from the `.sparkle/sparkle-config.md` on `origin/HEAD`, never from the commit under check; with no `origin/HEAD`, no config there or no key, every reader fails closed and prints `git remote set-head origin --auto` (§ The metadata branch's name comes from origin/HEAD) |
| The verdict in the generated CI (2026-11-06) | With no evidence line on the metadata branch or in `--task`, `--verdict` exits 0, "nothing measured yet — verdict not applied". The CI step itself waits on how Sparkle's scripts reach a runner (§ The verdict in the generated CI) |
| Licence compliance, read from the SBOM (2026-11-06) | `scripts/licence-scan.sh` counts dependencies whose CycloneDX licence the `quality.md` allow-list does not allow, per phase when a dependency file changed; the verifier builds the SBOM. Ignite now recommends every off-by-default dimension that has a checker, a target and a per-phase reading, and fits (§ Licence compliance, read from the SBOM) |
| The standards report check (2026-11-06) | `scripts/standards-report-check.sh` holds the rules of § The standards report is kept over the kept report; the standards check runs it when the agent returns (one re-dispatch, then the human), and commit-guard `report-agrees` on the phase's last standards report. It also runs `glossary-lint.sh`, closing the gap in § Naming-glossary is read from the script (§ The standards report check) |
| Structure readings per phase (2026-11-06) | `quality-evidence.sh` runs `structure-scan.sh --per-file` itself and records how many changed source files the phase took over the line or import limit, or grew while over; the agent's readability count is no longer a reading (§ Structure readings per phase) |
| Sparkle on the CI runner, and the verdict step (2026-11-06) | The generated workflow's `sparkle-verdict` job checks Sparkle out a second time, pinned at the release tag of the version that wrote it, with the `SPARKLE_TOKEN` secret, and runs `--verdict` with the pull request's task file; every release is tagged on its merge to main, and `--check` gains quality-ci's `verdict` check (the job) and quality-ci's `pin` check (a stale pin) (§ Sparkle on the CI runner, and the verdict step) |
| Latency, read from a declared command (2026-11-06) | The verifier runs `scripts/latency-apdex.sh` on an API phase: the command `profile.md` § Commands § Latency declares prints response times, the script scores them by Apdex 1.1 with T from latency's standard, and the Sparkle-files update recomputes the score from the run's record. A UI-only phase reads `skipped` until Wave 4 measures Core Web Vitals (§ Latency, read from a declared command) |
| Diff coverage per phase (2026-11-06) | With `diff-coverage` on, the verifier's test command is the project's coverage command, run through `scripts/diff-coverage.sh`, which reads its LCOV or Cobertura report against the phase's changed lines and keeps the reading; the evidence line reads it from there. A ratio, default 0.8, off by default (§ Diff coverage per phase) |
| One setting for naming (2026-11-06) | `glossary_enforcement` is gone from `sparkle-config.md`; naming-glossary's mode in `quality.md` is its one setting, `advise` by default, so with no `quality.md` a RENAME is reported and blocks nothing (§ One setting for naming) |
| The dependency audit, nightly (2026-11-06) | `scripts/dependency-audit.sh` runs OSV-Scanner once over the lockfiles: supply-chain counts vulnerability groups at or above `min-severity=` (high), tech-debt-freshness the npm and NuGet packages a major version behind deps.dev's default. It prints evidence lines and stores nothing; quality-topology-check's `scheduled` check refused `enforce` on a scheduled dimension until § Scheduled readings get a home gave its readings a home (§ The dependency audit, nightly) |
| Scout's context budget comes from origin/HEAD (2026-11-06) | Scout's `budget` check and `scout-misses.sh` read `context_budget_<model>` from the `.sparkle/sparkle-config.md` on `origin/HEAD`, never the working tree's; `--config` is gone. No config there, or no `origin` remote, is the default 400000; an `origin` remote with no `origin/HEAD` stops Scout's `budget` check with `git remote set-head origin --auto` (§ Scout's context budget comes from origin/HEAD) |
| .NET in the SBOM table (2026-11-06) | `context/licence-sbom-tools.md` gains a .NET row, CycloneDX's .NET tool over the root solution, and its dependency files are name patterns (`*.csproj`); the probe lists them, so ignite proposes licence-compliance for a .NET repo. Bun stays uncovered: no tool builds a CycloneDX SBOM from `bun.lock` (§ .NET in the SBOM table; reversed by § Bun is read: cdxgen does) |
| Lens values are read from the kept report (2026-11-06) | `quality-evidence.sh` reads each lens dimension's value from the `Lens results:` line of the phase's last kept standards report, found as `report-agrees` finds it and only once `standards-report-check.sh` passes it; the session's hand copy into the ledger is gone, and no report, a failing one or a missing key reads `not covered` (§ Lens values are read from the kept report) |
| A change is judged by the base's quality rules (2026-11-07, 19.23.0) | The CI verdict reads the base branch's `quality.md` and commit-guard `lenses-delivered` and the standards report check read the metadata branch's (`origin/HEAD`'s when its config names none), never the change's own copy; a project with no `origin` remote reads its working tree's, as before (§ A change is judged by the base's quality rules) |
| Every ecosystem in the repo is read (2026-11-07) | `scripts/licence-scan.sh` reads one CycloneDX SBOM per folder of each ecosystem it finds, not one from a "primary" manifest; a missing, stale or unreadable SBOM makes the whole reading `not covered`, and a package in two SBOMs counts once (§ Every ecosystem in the repo is read) |
| Documentation accuracy, read from the docs (2026-11-07) | `scripts/doc-accuracy.sh` counts the paths, links, anchors and package scripts a project's README, CONTRIBUTING and `docs/` name that the change leaves unresolved; that count is the evidence line, and the lens keeps only what a script cannot judge (§ Documentation accuracy, read from the docs) |
| API design conformance: Spectral, oasdiff, and the project's own ruleset (2026-11-07) | On an API phase, Spectral lints the OpenAPI documents against the project's own `.spectral.yaml` (interoperability) and oasdiff counts breaking changes (api-compatibility); no tool, document or ruleset reads `not covered` (§ API design conformance) |
| Scheduled readings get a home (2026-11-07) | A generated nightly or weekly workflow runs each scheduled dimension a script can run, then `scripts/readings-record.sh` appends its reading to `readings/<id>.tsv` on the orphan, unprotected `sparkle-readings` branch and pushes. The profile reads it against an `--as-of <date>` the caller passes (stale after 2 days nightly, 14 weekly, in the registry); quality-topology-check's `scheduled` check allows `enforce` once the workflow exists and `--check` passes (§ Scheduled readings get a home) |
| Agent rules picked by a script (2026-11-08) | `scripts/agent-rules-select.sh` picks the rules a dispatch carries from the index, by glob, path and the task's topics, refuses a missing or stale index, and `--inject` prints them in a hashed block that `hooks/dispatch-record.sh` logs as `rules=`; wiring it into the dispatches and a commit-guard check are item 56b (§ Agent rules picked by a script) |
| The git outcome questions (2026-11-08, 19.24.0) | `scripts/outcome-git.sh` says per closed task whether git later reverted it or fixed its files again within `--days 14` of its merge, judged `--as-of <date>`; a task is tied to its commits by the commit that landed its close-out, and reads `unknown` when that commit holds none of its code. The plan view shows the line (`scout-ready.sh --outcomes`, from `/sparkle:go`); no rule is ranked on it yet (§ The git outcome questions) |
| Scout's quality check reads `quality.md` from origin/HEAD (2026-11-08) | Scout's `quality` check checks the `.sparkle/quality.md` on the metadata branch (`origin/HEAD`'s when its config names none), through the same reader as commit-guard `lenses-delivered`, never the working tree's; `--quality` is gone. None there is nothing to check; no `origin` remote reads the working tree's, as `lenses-delivered` does; an `origin` remote with no `origin/HEAD` is exit 2 with `git remote set-head origin --auto` (§ Scout's quality check reads) |
| A full licence read names its ecosystems (2026-11-08) | `scripts/licence-scan.sh`'s full-read count line ends `— read: <ecosystems>`, in the table's order; `quality-evidence.sh` reads only that form and carries the list on the evidence line's checker field; a bare or malformed count line reads `not covered` (§ A full licence read names its ecosystems) |
| Flake detection, nightly (2026-11-08) | `scripts/flake-scan.sh` runs the Full Suite command from `profile.md` 5 times and compares exit codes; the reading is how many runs disagreed with the rest (0 to 2), target 0. The generated nightly workflow runs it and records the line on `sparkle-readings`. A hung run or a command that cannot run is `not covered` (§ Flake detection, nightly) |
| The tech-debt trend, nightly (2026-11-08) | tech-debt-freshness's second half: `scripts/lib/debt-trend.sh`, run by `scripts/dependency-audit.sh`, compares `structure-scan.sh`'s TODO markers plus files over 500 lines with the stored reading from 30 or more days before `--as-of`. One line carries both halves: measured is the packages behind plus the debt added; its raw numbers go in a new counts field on the `sparkle-readings` line. No such reading is not covered (§ The tech-debt trend, nightly) |
| One recorded install, for the per-pr and the nightly workflow (2026-11-08, 19.25.0) | The install is the `### Install` block of `profile.md` § Commands, read by `scripts/lib/profile.sh`. `quality-ci.sh` writes it into the per-pr `install` step (`--setup` is gone; quality-ci's `install` check checks it); the nightly file runs `scripts/recorded-install.sh` before `flake-scan.sh --install`, refusing while the two differ. A failed install is `not covered` (§ One recorded install) |
| A failed scheduled run opens an issue (2026-11-08, 19.25.0) | The scheduled workflow gains `issues: write` and a last step, `scripts/scheduled-issues.sh`, run with `if: ${{ !cancelled() }}`: an enforced reading that fails or is not covered, or a dimension with no readable line, opens an issue titled `sparkle quality: <id> failing on its scheduled run`, a repeat comments on it, and a pass closes it. No label; advise never opens one; a `gh` failure fails the step (§ A failed scheduled run opens an issue) |
| The rules index proves itself current by hash (2026-11-08, 19.25.0) | `scripts/rules-index.sh` writes a `Freshness:` line under `Generated:`: the hashes of every rule file it read, of its own scripts and of the index's text. `scripts/agent-rules-select.sh` and `rules-index.sh --check` recompute them instead of rebuilding the index; no line, a malformed one or any difference is stale (exit 1). The preflight's freshness check uses `--check` instead of file times (§ The rules index proves itself current by hash) |
| Agent rules pasted into the dispatch (2026-11-08, 19.25.0) | Every TDD and standards dispatch pastes `scripts/agent-rules-select.sh --inject`'s output: the TDD agent's first dispatch is given Scout's planned `files`, a fix-loop re-entry the phase's changed files, the standards dispatch the Lenses block's files. A refusal rebuilds the index once, then stops the step. The agents open no rule file (§ Agent rules pasted into the dispatch) |
| The rules a dispatch carried are checked at the commit (2026-11-08) | commit-guard `rules-delivered`: the last TDD and standards dispatch of the phase, where `workers-dispatched` demands them, carried every rule `scripts/agent-rules-select.sh` selects now, at its file's hash, marked `:ok` (and the standards dispatch nothing else); no `rules=` field fails, `rules=none` passes only when nothing is selected, a refusing selector fails (§ The rules a dispatch carried) |
| Repairing a failing pull-request check, capped at three (2026-11-08, 19.26.0) | `go` offers `/sparkle:task <slug> --ci-repair` on `checks: failing:`; `context/ci-repair.md` is the verifier's fix loop reading the failing log; `scripts/ci-repair-gate.sh` holds the cap in git (a `Sparkle-CI-Repair:` trailer per attempt), recognises outside-repo failures, and checks the commit is a plain push |
| The weekly mutation sweep (2026-11-08, 19.26.0) | `scripts/mutation-sweep.sh` mutation-tests one suspect module a week (the most `fix:` commits in 28 days) with StrykerJS, Stryker.NET or mutmut; `.sparkle/mutation.md` holds the exclusions, a reason on each, and turns it on. Its test-effectiveness line is always advise, so it never gates; its counts and module ride the `sparkle-readings` line as the trend; its report is uploaded as a CI artifact, never committed (§ The weekly mutation sweep) |
| The release rollup (2026-11-08, 19.26.0) | `scripts/release-rollup.sh --ref <metadata_branch> <version>`: one markdown table of a version's closed tasks per dimension (met, missed, skipped, not covered, no evidence, missed by), read from the metadata branch only; `/sparkle:roadmap` prints it on `view <version>` and `version release`, and it never blocks (§ The release rollup) |
| A "covers X.Y.Z" stamp in a project's docs must equal the released version (2026-11-08, 19.26.0) | `scripts/doc-accuracy.sh` reads `Covers ... X.Y.Z` stamps against the nearest manifest's version (package.json, pyproject.toml, `<Version>` in a .csproj or Directory.Build.props), else the newest `v` tag; older or newer is a finding, and a stamp it cannot judge makes the reading `not covered` (§ A "covers X.Y.Z" stamp) |
| The AI-specific family, design pass (2026-11-08) | The standards were checked against their own pages: the OWASP AI Testing Guide is a set of tests run against a live model, not a diff lens; the NIST AI RMF fits `human-attested`; an AI-BOM is CycloneDX, and nothing reads one yet. The proposal: one eval runner, from a command the project declares, reads output-accuracy-evals and grounding; fairness-transparency is pinned and stays parked; model-cost-drift waits on the runner. Nine decisions for Marc (§ The AI-specific family, design pass) |
| Gaps ordered by cost to close (2026-11-08, 19.26.0) | The profile ends with its gaps, each chosen dimension below or hollow, ordered by the kind of work closing it takes: `rerun` (hollow, a checker exists) < `fix` (below on a count or yes/no; fewest findings first) < `raise` (below on a ratio) < `build` (no checker, or hollow by design); then nearest target, then id. `--rows` prints them as `gap` rows; `--verdict` is unchanged (§ Gaps ordered by cost to close) |
| The eval runner (2026-11-08, 19.27.0) | `scripts/eval-run.sh` runs the one eval command `profile.md` § Commands § Evals declares, in the verifier on an LLM phase, and reads its `pass|fail <case-id> [<tag>...] [<key>=<value>...]` lines; output-accuracy-evals reads the pass ratio and grounding (now `tier0`, `scripts/lib/eval-grounding.sh`) the ratio of the cases tagged `grounding`, both target 0.9, per-phase, off by default; a malformed line, no lines, no command, the timeout or a non-zero exit with no lines is `not covered` (§ The eval runner) |
| The fixture agent app (2026-11-08, 19.27.0) | `benchmark/fixtures/agent-app/`: a two-node LangGraph agent with one `interrupt()` before its side-effecting tool, a fake model and no network; an eval command over ten recorded cases that reads 0.9 (and a variant that prints a malformed line); two one-defect variants for the `llm-security` lens (LLM06, LLM10). Sparkle's tests and CI never install langgraph (§ The fixture agent app) |
| Bun is read: cdxgen builds the SBOM from `bun.lock` (2026-11-08, 19.27.0) | A spike on a Bun project found cdxgen 12.9.1 (`-t bun`, `FETCH_LICENSE=true`) lists every package in `bun.lock`, nested ones too, with purls and licences, valid CycloneDX 1.6, read from the lockfile alone. `licence-sbom-tools.md`'s Bun row has the pinned command; `bun.lockb` stays not covered; a folder at or below a `bun.lock` gets no Node SBOM (§ Bun is read) |
| The OWASP Top 10 for Agentic Applications (2026), for `llm-security` (2026-11-08, 19.27.0) | The ten risks, read from the PDF, mapped to the LLM rows: one missing, nine partly covered. Seven new rows (ASI03, ASI05 to ASI10) and four sharpened LLM rows; no new script, report key or dimension |
| The OWASP Top 10:2025 in `code-security` (2026-11-08, 19.27.0) | The lens pins ASVS 5.0.0 and now names the Top 10:2025 (the edition the official site serves as current) as a second standard: 36 new checklist rows tagged with both ids, and a table giving each of the ten categories a verdict (six covered, three partly covered, A06 Insecure Design not checked, with its reason) and naming what other lenses own. The registry names it too (§ The OWASP Top 10:2025 in) |
| Core Web Vitals, read from the browser walk (2026-11-08, 19.28.0) | latency's UI half: the E2E walker runs `context/verify/web-vitals.js` on each page and keeps its sealed lines; `scripts/web-vitals.sh` judges LCP, INP and CLS at the nearest-rank p75 against web.dev's good thresholds (worst page under four loads, marked) and reads the share of the three that are good; a UI phase's latency line is `pending` at the Sparkle-files update and the verify capture fills it (`quality-evidence.sh --web-vitals`); a bad seal, an unsupported metric, no line or no sample is `not covered`; no live walk was run (§ Core Web Vitals, read from the browser walk) |
| One project profile (2026-11-11) | `.sparkle/profile.md`: sections fixed by the questions their readers ask, each marked `value`, `derived` (a digest of a project doc, with its path and git blob id), `owner`, `gap` or `none` in a `## Sources` table. `scripts/lib/profile.sh` is the one reader of `## Commands`; `scripts/profile-check.sh` is the one check (its nine checks, `--print`, `--provenance`) and replaces `placeholder-scan.sh`. `quality-ci.sh` reads Full Suite, Build, Lint and Type Check from it and drops `--test`, `--build` and `--lint` (§ One project profile) |
| Ignite sorts what is missing; readability becomes context cost; testability gets a checker (2026-11-12) | Ignite's proposal sorts what is missing into three buckets (ready, needs setup, cannot check yet) and a config file the probe found no longer removes its dimension. `readability-complexity` is read as context cost, and `testability` gets a checker, `scripts/testability-scan.sh` (§ Ignite sorts what is missing) |

---

## Where acceptance criteria live

**Today, three things each say what "done" means:**

| | Written where | Written by | Read by | Checked by |
|---|---|---|---|---|
| Acceptance criteria | The task file, `### Acceptance Criteria` under `## Specification` | Spec Writer, to `context/acceptance-criteria-requirements.md`, with prefixes from `taxonomy://AC_PREFIX` | TDD agent (one test per criterion), Trust Package | `scripts/taxonomy-lint.sh` |
| Story Complete universe nodes | `universe/<slug>/`, opt-in through `universe_path` | The project's own process | `scripts/spec-gate.sh` | `nsm-validate`, through `spec-gate.sh` |
| Dimension targets | Nowhere yet. The nearest thing was `product.md`'s `Assessed` NFR groups (deleted in 18.9.0) | A human, by hand | Only the Spec Writer, as background ("not assessed" when `no`) | Nothing |

**The overlap:** a quality criterion (an `AC-VERIFY` threshold, or a future `AC-PERF` budget) and a
dimension target can state the same number in two places, and the two drift apart.

**Decision: split by kind.**

- **Behaviour** ("the user can do X") stays where it is today: the task file. When a project has
  opted in to Story Complete, the universe holds it. A project with no universe loses nothing.
- **Quality** ("fast enough", "WCAG 2.2 AA") lives only in the topology (§ Where the topology lives). A quality criterion
  in a task file names the dimension id and does not restate the threshold. The checker reads the
  threshold from the topology, so the number is written in one place.
- No new file type for criteria.

**What it changes:** Wave 2 item 5 writes `enforce` dimensions into the task file as criteria
that name a dimension id. Plan lint (`verification-method`, generalized) checks the id exists in the topology.

## The dimension list

*Update, 2026-11-10: the default topology is now 14 enforced and 3 advised, not the 15 and 2 counted at the end of this section. § One setting for naming moved naming-glossary to advise. The live list is `context/quality-registry.yaml`.*

**Decision:** all 52 dimensions in `docs/quality-dimensions-coverage.md` become a closed set, in
`context/canonical-taxonomy.md`'s style, so a linter can reject an unknown id. A dimension with no
checker is still a legal id: a project sets it `off` or `n/a`, and the profile shows it as "not
covered". Listing every id now means nobody invents one later. The 52 become **53 ids**, because
"Data integrity and migrations" splits into `data-integrity` and `migration-safety`.

**No persistence family.** Skill Bill's review areas have one, and the 52 do not. Its concerns
sit in the Behaves correctly family (`data-integrity`, `migration-safety`) and the Stays up and can be run family (`recoverability`).

**Families.** 1-7 follow [ISO/IEC 25010:2023](https://www.iso.org/standard/78176.html) loosely, as
the coverage doc does. 8 (quality of the evidence) and 9 (AI-specific) are Sparkle's own; the
standard covers neither.

| Family | Ids |
|---|---|
| 1 `behaves-correctly` | `functional-correctness`, `functional-completeness`, `solves-real-problem`, `regression-safety`, `data-integrity`, `migration-safety` |
| 2 `performs-and-scales` | `latency`, `resource-use`, `capacity-scalability`, `cost-efficiency` |
| 3 `stays-up` | `availability-slo`, `fault-tolerance`, `recoverability`, `observability`, `operability` |
| 4 `protects-people-and-data` | `code-security`, `api-security`, `llm-security`, `supply-chain`, `licence-compliance`, `privacy`, `regulatory-compliance`, `safety` |
| 5 `usable-by-people` | `accessibility`, `usability`, `ux-consistency`, `internationalization`, `responsive-fit`, `user-satisfaction` |
| 6 `fits-surroundings` | `interoperability`, `api-compatibility`, `platform-support`, `portability` |
| 7 `easy-to-change` | `readability-complexity`, `structure-drift`, `code-smells`, `testability`, `documentation-accuracy`, `tech-debt-freshness`, `naming-glossary`, `team-comprehension` |
| 8 `evidence-quality` | `test-effectiveness`, `diff-coverage`, `flake-detection`, `technique-breadth`, `traceability`, `review-quality`, `delivery-health`, `process-integrity` |
| 9 `ai-specific` | `output-accuracy-evals`, `grounding`, `fairness-transparency`, `model-cost-drift` |

The ids are the names Wave 2 item 2 builds the registry with. A rename after that point is a
visible taxonomy change, not a quiet edit.

**The default topology** (what an unmodified project gets) is today's seven enforced dimensions:
`functional-correctness`, `regression-safety`, `observability` (only when the diff touches
service code), `code-security`, `naming-glossary`, `test-effectiveness`, `process-integrity`.
The registry's default entries add Phase 64's five, each naming its standard: `accessibility`,
`api-security`, `llm-security`, `latency`, `availability-slo`. Since Wave 2 item 6b (§ The standards agent's lenses),
`api-security` and `llm-security` are enforced by default too, each only when the change has
that surface, so the default topology is nine. Since 6c, six more are enforced and two advised
by default, the standards agent's code-quality sections (§ The standards agent's lenses): fifteen enforced, two advised.

## The registry entry

**Decision: the field list as proposed, decided once.**

| Field | Meaning |
|---|---|
| `id` | One of the ids in § The dimension list |
| `family` | One of the nine families in § The dimension list |
| `asks` | The one-line question the dimension answers |
| `applies_when` | The detected surface it needs: `ui`, `api`, `llm`, `data-store`, or `always` |
| `evidence` | `tier0`, `agent-lens` or `human-attested` |
| `checker` | A list of paths to the scripts, agents or lenses that check it, one dimension per path; `[]` when nothing does yet (a list since #247, which found dimensions with several gates) |
| `default_standard` | A named, pinned external standard, or `none — <reason>` |
| `default_mode` | `enforce`, `advise`, `off` or `n/a` |
| `cadence` | `per-phase`, `per-push`, `per-pr`, `nightly`, `weekly` or `release` |
| `unit` | What a reading is measured in (`ms`, `count`, `ratio`, `yes/no`) |
| `threshold` | **A default only.** A project's topology may override it. The profile marks an override set below the default |
| `direction` | `higher` or `lower` is better |

**The `applies_when` resolution order:** an entry that owns a path beats the generic fallback, and
content signals (an import, a file type) break ties. This is Skill Bill's rule. Only one entry may
claim to be the fallback; the Wave 2 validator fails on two.

## Where the topology lives

**Decision: a new `.sparkle/quality.md`.** It holds one entry per dimension the project has a
view on: its mode (`enforce`, `advise`, `off`, or `n/a — <reason>`), its standard, and any
threshold override. The machine-read part is a YAML block, the shape the coverage doc sketched.
(Recommended was a `## Quality` block in `sparkle-config.md`. Marc chose a file of its own.)

**`product.md`'s `Assessed` NFR groups are deleted** from `templates/product-template.md`.
`/sparkle:ignite` moves any group a project filled in into a `quality.md` entry. The Spec Writer
reads `quality.md` instead of the groups. That leaves one place that says what the quality
targets are, and it removes a section only one agent read, as background.

**What it changes:** Wave 2 item 3 adds `quality.md` to the Sparkle structure
(`context/sparkle-manifest.md`, the template set, `CLAUDE.md`'s tree) and does the move out of
`product.md`. `/sparkle:doctor`'s placeholder count stops counting `Assessed: no` groups.

## Does `advise` ever block

**Decision: never.** An `advise` dimension reports, locally and in CI, and fails nothing. To make
a dimension block, set it to `enforce`. Two modes with two clear meanings, and no mode that
changes itself.

## Who may set `n/a`, and who may attest

*Update, 2026-11-10: the attestation record is parked (ROADMAP.md Phase 87, Wave 4). No human-attested dimension can be enforced yet, so none is read, and the profile shows each one hollow.*

**Decision:**

- **Anyone may set `n/a`, but it needs a written reason.** The Trust Package shows every `n/a`
  and its reason at the human gate, where the reviewer can challenge it.
- **A project's own author may attest a `human-attested` dimension**, with a named attester and a
  linked artefact, or the attestation is a rubber stamp. When the attester is also the PR's
  author, the Trust Package marks it `self-attested`. Solo projects keep working, and a reviewer
  can see what nobody else checked.

## When `applies_when` misfires

**Decision, as already on record:** security dimensions (the Protects people and data family) fail closed. When the surface
is uncertain, the check runs. Every other dimension fails open: it skips, and the skip is logged.
Every resolution, whichever way it goes, is logged in the phase record, so a wrong call can be
seen and fixed.

## The CI generator: who runs it and what it reports

*Update, 2026-11-10: built. The generator and ignite are § The generated CI, first part and § Ignite writes the CI, doctor's drift check is § Drift and CI parity, scheduled readings are § Scheduled readings get a home, and the GitHub issue is § A failed scheduled run opens an issue.*

**Decision:**

- **When it runs.** `/sparkle:ignite` runs the generator at setup and whenever it changes the
  topology. `/sparkle:doctor` reports drift between `quality.md` and the workflows, with a
  one-line fix, as it already did for `sparkle-metadata-sync.yml` (removed in 19.0.0). No new
  command.
- **Who changes a cadence.** Anyone, by editing `quality.md`. Its git history is the log, so
  there is no separate log file.
- **Where a failed scheduled run reports.** A GitHub issue, one per failing dimension. A repeat
  failure updates the open issue and does not open a new one, and the next passing run closes
  it. A red check on the default branch is easy to miss, and the rolling `sparkle/admin` PR
  may not exist. GitHub's
  [`schedule` event](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows)
  runs on the default branch only, and is turned off after 60 days without activity in a public
  repo; the generated workflows have to allow for that.

## The sparkle profile: where readings live

**Decision:**

- **Where readings are stored.** Per-phase readings on the metadata branch, in each task's
  `## Trust Ledger`. Scheduled CI readings on their own branch, `sparkle-readings`: an orphan,
  unprotected, append-only branch with one file per dimension, which a step at the end of each
  scheduled run appends to and pushes (§ Scheduled readings get a home; this said "a readings file on the metadata branch"
  until then, which a scheduled run could only reach through a pull request a human merges every
  day). Recomputing from CI runs is out: artifacts expire, and the history goes with them.
- **How stale is too stale.** Twice the dimension's cadence, set in the registry (its
  `stale_after:` block, § Scheduled readings get a home), judged against a date the caller passes, never a clock. A stale reading
  is drawn hollow and counts as not met. (§ The sparkle profile, first part, D2 makes "twice the cadence" concrete: two tasks
  for a per-phase dimension, two releases for a release one.)
- **Shown in public?** No. A single "sparkles: yes/no" badge is a composite score, which the
  programme rules out.

## The adversarial record's open decisions

*Update, 2026-11-10: the adversarial design record this section answered has been deleted. Its work shipped in Sparkle 18.4.0 to 18.10.0 (`CHANGELOG.md`). The four decisions below now live in `scripts/adversarial-techniques.sh` and `agents/build-adversarial-verifier-agent.md`.*

All four recommendations accepted:

- **D1:** the fault-injection and contract triggers are the keyword grep over the diff and task
  file. Every resolution is logged; revisit only if the benchmark shows a real false rate.
- **D2:** fault injection is written by hand with the stack's own mocking library. No new
  dependency. Scoped to the seam the phase added.
- **D3:** the `characterization` row lands now, as a documented no-op keyed on Phase 60's
  `Technology` type.
- **D4:** no check for it yet. `techniques_run` in the return contract and the Trust Ledger makes a
  skipped technique visible; gating it is its own later change.

## The NFR record's open decisions

*Update, 2026-11-10: the NFR design record this section answered has been deleted. Its work shipped in Sparkle 18.2.0 to 18.5.0 (`CHANGELOG.md`) and is now the registry's entries and the lenses. D2 is built: Apdex in § Latency, read from a declared command, Core Web Vitals in § Core Web Vitals, read from the browser walk.*

- **D1, does a UI task's gate need a finished E2E walk: already settled by Phase 101.** The
  record wanted this decided with Phase 67, which shipped in 8.0.0. Phase 101 then made
  `/sparkle:verify` required: `/sparkle:close` needs a verify report, or a reason Scout recorded
  for dropping verify, shown to the human in its own row. A UI task already runs the walk. No new
  gate.
- **D2, where performance is measured:** backend Apdex is one more command
  `build-verifier-agent` runs in the verifier. UI Core Web Vitals are measured during
  `/sparkle:verify`'s E2E walk, which already has the live page. This is where Wave 4's last item
  puts them.
- **D3, the LLM-surface trigger:** the same answer as the adversarial record's D1: a heuristic
  over facts about the diff, every resolution logged.
- **D4, `AC-PERF`:** no `APPLICABILITY` row. It stays legal in both work-item types, per
  `canonical-taxonomy.md` § Which Work Item Type a Token Is Legal In ("add a row to constrain a token"). **One correction to the record:**
  `taxonomy://AC_PREFIX` labels `AC-PERF` "Project extension; NOT auto-generated", although the
  linter already accepts it. Wave 2 item 5 relabels it Sparkle-native, generated for UI work. That
  is a data change, not linter logic.

## What characterization testing costs

Characterization runs the tests at the base ref and at head and compares the results. That's
cheap for unit tests. When a framework upgrade touches an integration suite, it is expensive,
because nearly every test counts as affected.

**Decision:**

- **In the build session:** the affected unit-level tests (`context/affected-test-selection.md`),
  at both refs.
- **Integration level:** at the `per-pr` CI cadence (Wave 3b). Until 3b lands, it reads "not
  covered".
- **If the base ref cannot build** (for example, the old dependencies no longer install), the
  pass records `n/a — <reason>` rather than failing.

It fires only on `Technology` tasks (Phase 60).

## Each testing technique, in or out

All seven are in. Each one's home is recorded here, so none of them is proposed again from
scratch.

| Technique | Where it plugs in | Owner | Reports to | Wave |
|---|---|---|---|---|
| Mutation, per phase | Build's adversarial check | `build-adversarial-verifier-agent` | `scripts/adversarial-guard.sh`, Trust Ledger | shipped (Phase 61) |
| Mutation, full sweep | Weekly CI, aimed at a suspect module | CI job | Score report kept as a CI artifact | 4 |
| Fault injection | The adversarial check, when `TECHNIQUES` names it | `build-adversarial-verifier-agent` | `adversarial-guard.sh` (`Technique:` field) | 1a |
| Contract | The adversarial check, when `TECHNIQUES` names it | `build-adversarial-verifier-agent` | `adversarial-guard.sh` | 1a |
| Characterization | The adversarial check on `Technology` tasks; integration level in CI | `build-adversarial-verifier-agent` | `adversarial-guard.sh` | 1a (no-op until Phase 60) |
| Property-based | Generates the adversarial check's candidates when the stack already has a framework. Not a pass of its own | `build-adversarial-verifier-agent` | Same proof as any candidate (adversarial-guard's `kept-clean`/`kept-variant`) | 1a |
| Diff coverage | Beside the verifier, or a Tier 0 script gate | `build-verifier-agent` or a script | Trust Ledger evidence line | 3a |
| Flake detection | Nightly CI (it re-runs the suite many times) | CI job | The § The CI generator GitHub issue | 3a |

Diff coverage and flake detection are facts about a test run, not attacks, so they are not the
adversarial agent's job.

## Evidence lines (2026-11-04)

*Update, 2026-11-10: "today's seven" below is out of date. Since § The standards agent's lenses the default topology lists 17 dimensions (14 enforce, 3 advise).*

*Update, 2026-11-15: the trust package no longer prints every skipped line. `--render` still prints a line for each dimension that was measured, failed, is pending, or was skipped because Scout dropped a step, with its reason. Dimensions that did not apply to the change, in every phase, fold into one line that still names them ("5 did not apply to this change: ..."). The package keeps its honesty (every dimension is named) and loses its length. A skip is never folded when a dropped step caused it, when the dimension is read on a schedule (`runs nightly, not per phase`), or when it is test-effectiveness, whose only skip is the adversarial step not running: those keep their line, because a reader acts on them. Anything the fold does not recognise stays a line.*

Item 4 needed five decisions this record did not settle. Marc took the recommendation on each.
Built in 18.11.0 as `scripts/quality-evidence.sh`.

- **Where "measured" comes from: a script, not a model.** `scripts/quality-evidence.sh <task-file>
  <phase>` reads the effective topology (`scripts/quality-topology-check.sh --effective`) and the
  phase block's own fields, through a fixed dimension → field table. Three fields are added, each
  copied from a return that already exists: `standards.observability` (the standards agent's
  Observability verdict), `standards.naming` (its `Naming findings:` count; since § Naming-glossary is read from the script the naming reading is `glossary-lint.sh`'s own run and the field is gone) and
  `adversarial.guard` (`scripts/adversarial-guard.sh`'s result). No line is written by a model.
  A dimension with a checker but no table row reads "not covered — no per-phase reading is
  recorded for it yet"; Wave 2 item 6 adds rows as lenses land.
- **process-integrity is filled late.** Its gate, `scripts/commit-guard.sh`, runs at the phase commit,
  after the block is written. The line is written `pending` at the Sparkle-files update and filled from the
  guard's exit code (`--guard-exit`) in the phase gate's existing second commit, the one that records
  the phase gate.
- **Which dimensions are listed.** Every one `quality.md` names (any mode), plus every one whose
  registry default is not `off` (today's seven; seventeen since § The standards agent's lenses), in registry order. The rest are one count,
  `quality_off_by_default: <N>`, which the trust package prints as "N other dimensions — off
  by default, not named in quality.md". This keeps the package to one screen.
- **No-spec tasks get the same lines.** The same script writes them into the `## Quality Steps`
  block, with no phase number (`--no-spec`). That block now carries the same `{...}` fields as a
  ledger block.
- **Six fields, not five.** `dimension | mode | checker | measured | threshold | result`. `mode`
  is added because a `fail` blocks under `enforce` and only reports under `advise` (§ Does advise ever block), so a
  line read on its own, as Wave 3c's profile reads it, has to say which. `result` is `pass`,
  `fail`, `pending`, `skipped — <reason>` (n/a, or a dropped step) or `not covered — <reason>`
  (off, or no reading). The trust package prints every listed line through `--render`, which
  computes nothing beyond saying an alike result once.

## A declaration that bites (2026-11-04)

*Update, 2026-11-10: the "seven enforced by default" below are now 14 (§ The standards agent's lenses). `latency` has checkers now (§ Latency, read from a declared command for an API, § Core Web Vitals, read from the browser walk for a UI), so it can be enforced.*

§ Where acceptance criteria live said where quality criteria live and that they name a dimension, not a threshold. Item 5
needed four more decisions. Marc took the recommendation on each. Built in 18.12.0.

- **Only raised dimensions need a criterion.** A dimension is raised when `quality.md` sets it
  to `enforce` and its registry `default_mode` is not `enforce`. The seven enforced by default
  need none: the build checks them every phase and § Evidence lines gives each an evidence line, so a
  criterion would restate the pipeline. A raised dimension a task does not touch still gets a
  block, with `**Verified by**: n/a — <reason>`, as `Standard: none — <reason>` works. No
  `quality.md` raises nothing, so no existing task file newly fails. Only a file with a
  `## Specification` is asked; a no-spec task has no criteria to carry one.
- **The form is an ordinary AC block** with two more lines, `**Dimension**: <id>` and
  `**Verified by**: <checker or command | n/a — reason>`. The prefix is `AC-PERF` for a
  performs-and-scales dimension and `AC-VERIFY` otherwise. `AC-VERIFY`'s NFR-only row is
  deleted from `taxonomy://APPLICABILITY`, because an End-User feature had no legal prefix for,
  say, an accessibility criterion. That removes a rule instead of adding a token. The TDD agent
  writes no test for a block whose `Verified by` names another checker.
- **`AC-PERF`'s Core Web Vitals budget names the standard's band, not numbers:** "LCP, INP and
  CLS in the 'good' band at the 75th percentile", citing [web.dev](https://web.dev/articles/vitals),
  which defines both. The registry already pins the standard, so no schema change is needed and
  no number enters the task file. It is written for UI work only while `latency` is `enforce`
  or `advise`. `latency` has no checker yet, so it can only be `advise` (quality-topology-check's `enforce` check), and its
  `Verified by` says it is not measured until `/sparkle:verify` reads Core Web Vitals (§ The NFR record's open decisions, D2,
  Wave 4).
- **`product.md`'s `[Uptime targets]` and `[Latency targets]` placeholders are gone.** One line
  points at `quality.md`'s `availability-slo` and `latency`, so each number is written once.

**The check:** `scripts/taxonomy-lint.sh` `verification-method`, generalized. It reads every dimension's mode
from `scripts/quality-topology-check.sh --effective`, which gains a sixth column, the
registry's default mode, so the defaults and the overrides are still merged in one script. It
fails a spec with no criterion for a raised dimension, and a criterion that names an unknown,
`off` or `n/a` dimension, has no `Verified by`, or has a bare `n/a`. A `quality.md` that fails
its own check fails the lint too. `/sparkle:spec` and the build phase gate pass the copy on
`<metadata_branch>` with `--quality`, the copy the Spec Writer read.

## The standards agent's lenses (2026-11-04)

*Update, 2026-11-10: the "stopgap" in the last bullet is replaced by § The lenses are pasted. The session pastes the loader's `--inject` output into the agent's prompt, and the agent reads no lens file.*

Item 6 cuts `agents/build-standards-agent.md` into lenses: one file per dimension, under
`context/lenses/<dimension>.md`, each named as a checker of its dimension in the registry. Four
decisions; Marc took the recommendation on each.

- **Defaults rise to match today.** Every candidate dimension the agent already judges
  defaulted to `off`, so turning its section into a lens the registry loads would have
  silently dropped a check an unmodified project runs today. Instead each such dimension's
  default rises: to `enforce` where today's section can raise a Blocker, to `advise` where it
  only raises Major. An unmodified project checks exactly what it checked before.
- **Which section is which dimension.** Complexity → `readability-complexity`; error
  handling → `fault-tolerance`; library usage, type safety, idioms, consistency and the
  maintainability smells → `code-smells`; file organization and architecture →
  `structure-drift`; performance → `resource-use`; 12-factor → `operability`; observability →
  `observability`; API docs and integration tests → `documentation-accuracy`; the REST and
  GraphQL OWASP lists → `api-security`; the OWASP LLM list → `llm-security`; journey
  compliance → `functional-completeness`; naming → `naming-glossary`; change scope →
  `process-integrity`; code-level security and the Security Review (ASVS, the dependency
  audit) → `code-security`.
- **Three PRs.** 6a (18.13.0): the loader, and the lenses for the four dimensions already
  enforced by default (observability, naming-glossary, code-security, process-integrity's
  change scope). No default changes. 6b: the API and LLM checklists as lenses, `api-security`
  and `llm-security` raised to `enforce`, and the surface facts the loader needs for them. 6c:
  the remaining code-quality lenses and their default changes.
- **A script lists, the agent reads.** `scripts/quality-lenses.sh` prints one line per lens
  (`load` or `skip`, the path, the dimension, its mode, and why). The agent runs it first,
  reads exactly the files it lists as `load`, and copies every line into its report as
  `Lenses:`, so a missing lens shows. It is the stopgap until Phase 56 has the build session
  inject the lenses itself.

**The loader's rules.** A lens loads when its dimension's effective mode (`quality-topology-check.sh
--effective`) is `enforce` or `advise`, and is skipped, with the mode, when `off` or `n/a`. An
`advise` lens's findings are Major at most (§ Does advise ever block). For a dimension whose `applies_when` is not
`always`, the loader follows § When applies_when misfires until 6b wires in the surface facts: a security dimension loads
(fails closed), any other skips with the reason logged. A `quality.md` that fails its own check
exits 1 and lists nothing. The registry's `fallback:` field is still unset (6b, below, keeps it
so).

**The test.** `tests/quality/default-gates.tsv` gains the `loaded` check: the site runs the
loader, and the loader, on a project with no `quality.md`, lists the lens. The observability
checklist's and the glossary lint's rows moved their site to the lens that now carries them.

**6b (decided 2026-11-04, built in 18.14.0).** Three more decisions; Marc took the
recommendation on each.

- **The API fact is a script.** `scripts/api-surface.sh` says yes when the task file flags
  `REST API: Yes` or `GraphQL API: Yes`, or a changed file is an interface schema (OpenAPI,
  Swagger, AsyncAPI, protobuf, GraphQL), and fails closed when the task file cannot be read. It
  is `scripts/llm-surface.sh`'s shape: exit 0, 1 or 2, and every answer prints why. Both
  patterns live in `scripts/lib/api-patterns.sh`, which `scripts/adversarial-techniques.sh`'s
  contract trigger reads too, so "API-shaped" means one thing in both. Known miss: a
  route-handler change with no schema and no flag.
- **The ledger records both results.** `standards:` gains `api_security` and `llm_security`
  (`pass`, `blocking-<N>`, or `n/a` when that lens did not load), and `quality-evidence.sh`
  reads them, as it reads `observability`. `llm_surface` may now be `n/a`, when the project
  turns `llm-security` off and the check is never asked.
- **The `fallback:` field stays unset.** The loader decides a surface with a fact script, not
  by which registry entry owns a file's path, so nothing reads a fallback yet. The first item
  that routes files by path ownership settles it (likely Wave 3b's generated CI); until then
  quality-registry-check's `fallback` check still allows at most one.

The loader now takes `--task <task-file>` and the changed files, and hands both to the surface
scripts. A lens loads when any of its dimension's surfaces says yes, and is skipped when every
one says no. A surface with no fact script yet (`ui`, `data-store`), or a script that could not
answer, still follows § When applies_when misfires. With `api-security` and `llm-security` enforced by default, the
default topology is nine, and `quality-topology-check.sh --propose` no longer proposes either.

**6c (built in 18.14.0).** The remaining sections became eight lenses, per the mapping above.
Applying the defaults rule to each section as it stood:

| Lens | Its section could raise | Default |
|------|-------------------------|---------|
| `functional-completeness` (journey compliance) | Blocker ("Journey Compliance is Blocker severity if") | `enforce` |
| `resource-use` (performance) | Blocker ("Performance issues causing problems") | `enforce` |
| `fault-tolerance` (error handling) | Blocker ("Security and error handling are non-negotiable") | `enforce` |
| `operability` (12-factor) | Blocker ("Hardcoded production URLs/endpoints") | `enforce` |
| `structure-drift` (file organization, architecture) | Blocker ("Guiding Principle violations", "Major architectural violations") | `enforce` |
| `documentation-accuracy` (API docs and tests) | Blocker ("API Issues are Blocker severity if") | `enforce` |
| `readability-complexity` (complexity) | Major only | `advise` |
| `code-smells` (library usage, type safety, idioms, consistency, smells) | Major only ("near-mechanical only — Major, not Blocker") | `advise` |

The default topology is fifteen enforced and two advised. The ledger gains one field per lens,
named after its dimension (`structure_drift`), which the agent reports on one `Lens results:`
line and the build session copies; `quality-evidence.sh` reads each. Decisions the record did
not settle:

- **My call; flagged.** Error handling defaults to `enforce`. Its section named no severity;
  the agent's Standards Philosophy called error handling "non-negotiable", the same words it
  used for security. The lens makes an unhandled or swallowed failure Blocker and an unhelpful
  message Major.
- **My call; flagged.** The two advise lenses' findings stay Major in either mode, like
  process-integrity's change scope: their sections never blocked, so `enforce` adds no Blocker,
  only the criterion taxonomy-lint's `verification-method` check wants. Their ledger value is a count of findings, against threshold `"0"`.
- **My call; flagged.** The four always-applying enforce lenses (`resource-use`,
  `fault-tolerance`, `operability`, `structure-drift`) refuse `n/a` in the ledger, as
  `code-security` does; `functional-completeness` (no journey design) and
  `documentation-accuracy` (no API work) accept it, with a reason.
- **My call; flagged.** `evidence` becomes `agent-lens` for the four entries that said `tier0`,
  and `documentation-accuracy`'s cadence `per-phase`: the lens is the only checker today. A
  Tier 0 checker (Wave 3a's complexity reading, a docs-drift check) can change them back.
- **My call; flagged.** The 12-factor configuration anti-patterns 6a already put in the
  code-security lens stay there. The operability lens carries the section's questions and the
  hardcoded-configuration smell, and leaves secrets to code-security, so a finding is reported
  once.
- **My call; flagged.** The two advise dimensions are not pinned in
  `tests/quality/default-gates.tsv`, whose rows are the enforced set; `quality-lenses.test.sh`
  pins that both load, as `advise`, on a project with no `quality.md`.

**Item 7a (built in 18.14.0).** Item 7's first two sentences, proved on the fixture.
`benchmark/topologies/` holds two `quality.md` files for Hello World, a small CLI and a UI plus
an API. `benchmark/harness.py` stages one when a run's config sets `quality_topology`; the
default run stages none, so it stays comparable with the baseline (7b's cost check).
`tests/quality/fixture-topologies.test.sh` proves both sentences on each. Decisions the record
did not settle:

- **My call; flagged.** "Fails at plan time" is Scout's gate: `scripts/scout-graph-check.sh`
  `quality` runs the project's `quality.md` through `quality-topology-check.sh`, whose `enforce` is the
  rule, and fails the graph on any problem it reports. Before Scout's `quality` check, only taxonomy-lint's `verification-method` check at
  `/sparkle:spec` refused such a topology, so a task that drops `spec`, Hello World's among
  them, met it only after its code was written, when `quality-evidence.sh` refused to write the
  evidence lines. A project with no `quality.md` is checked as before.
- **My call; flagged.** Scout's `quality` check reads `<root>/.sparkle/quality.md` from the working tree, as
  `/sparkle:doctor` does, and Scout's call in `context/scout.md § Write the graph and gate it` passes no `--quality`.
  `/sparkle:spec` passes the `<metadata_branch>` copy instead. The two are one file in solo
  mode; if a team's ever differ, that step can pass that copy with `--quality`. Changed in § Scout's quality check reads: `quality`
  reads `origin/HEAD`'s copy, and `--quality` is gone.
- **My call; flagged.** A Scout's `quality` check failure is not Scout's to fix. The graph-writing step tells it to print the lines and
  stop, never to edit `quality.md`: the topology is the project's decision, not the planner's.
- **My call; flagged.** "Not covered" is the wording `quality-evidence.sh` already writes for a
  named `off` dimension (`not covered — off in quality.md`, § Evidence lines), and the trust package's Not
  covered list prints it. Nothing new was added. An off-by-default dimension a topology does not
  name is still only counted, so each topology names the off dimensions a reader should see.
- **My call; flagged.** The topologies sit beside the fixture, not in it, so the directory the
  default run copies is unchanged byte for byte. The UI-plus-API topology is applied to the same
  one-file CLI, so on a real run its UI and API lenses find no surface: it exercises the
  topology, not those lenses. A fixture with a real UI and API is Phase 15's.
- **My call; flagged.** Each entry's reason is a YAML comment above it. quality-topology-check's `mode` check refuses a reason on
  any mode but `n/a`, and the reasons are for the human reading the file, not for a script.

**Item 7b (run 2026-11-04, recorded in 18.14.0).** Item 7's last sentence, and both topologies
on the real fixture. Four `claude` runs of `benchmark/harness.py` (`task` → `verify` →
`close`, the example config's brief), one at a time, under subscription auth. The only stored
baseline, `hello-world-9.3.1`, predates Scout, and the skill says no 10.x run compares with it,
so the default topology was run on `main` as well: `573a9f4` (18.13.0), taken with
`git archive`, with the same fixture, harness, settings and config. Each `compare.py` line is
against that `main` run, with `--quality-gate`.

| Run | Plugin | Topology | Cost | Turns | Wall-clock | Dispatches | Quality gate | `compare.py` |
|-----|--------|----------|------|-------|------------|------------|--------------|--------------|
| `p87-main-default` | 18.13.0 (`573a9f4`) | none (default) | $7.63 | 144 | 26m 53s | 11 | passed | the comparison point |
| `p87-branch-default` | 18.14.0 (`5a1aaa7`) | none (default) | $4.23 | 92 | 12m 17s | 5 | passed | `cheaper`: cost −44.6%, turns −36.1%, $/turn −13.4% |
| `p87-small-cli` | 18.14.0 | `small-cli.quality.md` | $4.68 | 102 | 13m 10s | 6 | passed | not like for like: cost −38.6% |
| `p87-ui-api` | 18.14.0 | `ui-api.quality.md` | $4.49 | 89 | 12m 11s | 6 | passed | not like for like: cost −41.1% |

Wall-clock is the first command's start to the last one's end in the harness log. Every gate
passed on its own SUT: the tests exit 0, and production and test lines both grew (7/85,
4/59, 7/61, 4/53).

- **No cost regression, N=1 per side.** The skill measured ±25–35% single-run variance, and
  `compare.py` repeats the warning. The −44.6% is not a saving to claim: `main`'s run had its
  adversarial verifier return `DEFECT_FOUND`, and the fix loop after it ran the TDD, standards
  and adversarial agents three times each, where the branch's ran each once. What the pair
  shows is the item's claim, that the default topology costs no more. The plan kept a fifth
  run for a delta over +15% or a failed run; neither happened, so it was not used.
- **Both topologies plan.** Scout's graph check passed on each (`VERDICT: PASS`,
  `approval  silent  one task, every quality step kept`), so Scout's `quality` check lets a valid topology
  through.
- **`off` reads "not covered".** On `small-cli` the evidence line is
  `platform-support | off | none | - | - | not covered — off in quality.md`, and the trust
  package lists it under Not covered. On `ui-api`, `ux-consistency` and `api-compatibility`
  read the same in both places. The `n/a` entries print their reasons (`skipped — the tool
  makes no model calls`). The default run names none and counts the rest: "36 other
  dimensions — off by default, not named in quality.md".

Found on the runs, not fixed here:

- **The standards agent mostly does not read its lenses.** Every dispatch ran
  `quality-lenses.sh` and copied its `Lenses:` list, but of the 8 standards dispatches across
  the four runs, only 2 read every lens file listed as `load` in full, and both were re-runs
  the session ordered with a prompt it rewrote (small-cli's and ui-api's second dispatches).
  One more read nearly all of them and one read part, both on `main`; the other four read none.
  (Corrected 2026-11-05: this line first said "1 of the 8 … the first one on `ui-api`".)
  The branch default's report says "I did not open the individual lens files"; the lenses step of
  `agents/build-standards-agent.md` says to read every one. The evidence lines still name the
  lens as checker and print `pass`. `main` behaves the same with 6a's four lenses, so this is
  not a regression from 6b or 6c, but 6c brought the list to twelve. The close session noticed
  it once and put it under Not covered ("The standards agent's per-lens results were not read
  from the lens files"). It is recorded on Phase 56, whose fix is to push the lenses into the
  prompt rather than ask the agent to read them.
- **An enforced dimension can go unmeasured.** On `ui-api`, `accessibility` is `enforce` and
  reads `not covered — no per-phase reading is recorded for it yet`: the fixture has no UI, so
  verify ran the command and no browser walk. quality-topology-check's `enforce` check passes because the dimension has a checker.
  This is the fixture, not the rule; a real UI is Phase 15's. **Decided 2026-11-05 (Marc,
  option 1): keep the rule and the entry.** quality-topology-check's `enforce` check asks only that a checker exist, and that
  stays. `ui-api.quality.md` keeps `accessibility` at `enforce`, with a comment by the entry
  saying why: the run then keeps showing the line a project gets when it enforces a dimension
  nothing measured, instead of hiding it by turning the entry down.
- **Scout's `measured` check at close.** On `ui-api` the close session re-ran `scout-graph-check.sh` on the finished
  graph, and Scout's `measured` check failed (`dependents is 6, but scout-measure.sh reports 8`), because the task
  had grown the files Scout measured. The plan-time check had passed and the close finished.
  Nothing told close to run it: the session did so after editing the feature file. Fixed in
  18.14.1: `commands/close.md`'s status step says not to run the gate and to leave the measured
  numbers alone, `context/scout.md § Write the graph and gate it` says the gate runs only when Scout writes `tasks:`, and
  `tests/scripts/scout-graph-check.test.sh` holds both. The `measured` check itself is unchanged.

## The generated CI, first part (2026-11-05)

*Update, 2026-11-10: built. 1b is § Scheduled readings get a home (scheduled readings), 1c is § Ignite writes the CI (ignite), and the issue § The CI generator decided is § A failed scheduled run opens an issue.*

Wave 3b item 1 ("a generator, not a template") was more than one session, so it is split.
**1a** (this one, 18.15.0) is the generator and its validator, `scripts/quality-ci.sh`, writing
one file, `.github/workflows/sparkle-quality-per-pr.yml`. **1b** gives each dimension at a CI
cadence its own job, in one file per cadence, with the scheduled runs' trigger and the GitHub
issue § The CI generator decided. **1c** has `/sparkle:ignite` run the generator, as § The CI generator decided. The reason for
the split is 1b's question, which nothing on record settles: how a checker runs in CI. Every
script checker takes arguments from a task or a phase (`scripts/glossary-lint.sh` takes the
glossary and the changed files, `scripts/commit-guard.sh` a worktree), and an agent or a lens
needs a model. The registry does not say how to call a checker from a pull request.

What an unmodified project gets: one `per-pr` file with one job, `project-checks`, on
[`pull_request`](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows) (opened, synchronize and reopened, the default activity types). It
runs what `/sparkle:build`'s verifier runs: the project's setup, test, build and lint commands. No
default dimension is at a CI cadence (all seventeen are `per-phase`), so the file lists none as
not covered. Nothing writes the file yet (1c, § Ignite writes the CI), so no project's checks change.

- **My call; flagged.** "Today's checks" are the verifier's commands, not Sparkle's Tier 0 gates.
  The gates read a task's records (the Trust Ledger, the dispatch log, a fix loop's logs) inside
  a session; a pull request's runner has none of them.
- **My call; flagged.** The commands come in as arguments (`--setup`, `--test`, `--build`,
  `--lint`). The script does not parse `standards.md` or `technology.md`; whoever runs it reads
  them, as the verifier does. With none of test, build or lint the script refuses, because the
  job would check nothing. A category with no command reads `n/a`, as the verifier marks it.
- **My call; flagged.** A dimension set to `enforce` or `advise` at a CI cadence is listed in
  the file as "not covered", with every checker the registry names for it, until 1b. It is not
  refused: refusing would block a project that raised `accessibility`, which is `per-pr` by
  default. It is not run either, because a check that cannot run would be a fake one.
- **My call; flagged.** `topology-sha256` hashes the effective topology
  (`quality-topology-check.sh --effective`), not `quality.md`'s bytes. A Sparkle upgrade that
  changes a registry default then marks the file stale too, which is when it should be
  regenerated.
- **My call; flagged.** A second hash, `body-sha256`, covers every line below the header. The
  validator can then tell a hand edit (quality-ci's `edited` check) from a topology that moved (quality-ci's `stale` check). Carriage returns
  are taken off before hashing, so a Windows checkout with `core.autocrlf` still passes.
- **My call; flagged.** `--effective` gains a seventh column, the effective cadence, so a
  `quality.md` cadence override is merged in one script, as the modes and thresholds are.
  `scripts/taxonomy-lint.sh`'s read of the row takes the extra field.
- **My call; flagged.** The file sets [`permissions: contents: read`](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax) at the top, so
  every permission it does not name is `none`, and uses `actions/checkout@v4`, as this repo's
  own workflows do.

The validator, `quality-ci.sh --check`, fails on: a missing per-pr file, or another
`sparkle-quality-*.yml` (quality-ci's `files` check); no generated header (quality-ci's `header` check); a hand edit (quality-ci's `edited` check); a stale topology
(quality-ci's `stale` check); a checker the registry does not list (quality-ci's `unknown` check); a CI dimension, or one of its checkers,
missing from the file (quality-ci's `missing` check); and a `project-checks` job that is missing or runs nothing (quality-ci's `job` check).
`/sparkle:doctor` reports it as `generated-ci` (§ Drift and CI parity).

**Decided 2026-11-05 (Marc): 1b deferred.** 28 dimensions have a CI cadence in
`context/quality-registry.yaml` (10 `per-pr`, 5 `nightly`, 1 `weekly`, 12 `release`). All 28
default to `off`, and only one, `accessibility`, has any checker: the e2e walker agent and
`context/wcag-criteria.md`, neither of them a script a runner can call. 1b would build CI
machinery with nothing to run, so the generated file keeps its "not covered" lines. Reopen 1b
when the first CI-cadence dimension gets a script checker, and design it against that checker:
its arguments then answer the question above, how a checker runs from a pull request.

*Note, 2026-11-07 (§ Scheduled readings get a home):* the registry now has 27 dimensions with a CI cadence, 4 of them
nightly: licence-compliance moved from `nightly` to `per-phase` in § Licence compliance, read from the SBOM. The count above was
right when it was written. 1b was reopened by the checker of § The dependency audit, nightly and built in § Scheduled readings get a home.

## Ignite writes the CI (2026-11-05)

§ The CI generator decided that `/sparkle:ignite` runs the generator "at setup and whenever it changes the
topology". As of 18.16.0 it does: `context/ignite/quality-topology.md` § Offer the CI workflow gathers the commands
`/sparkle:build`'s verifier runs, generates a preview with `scripts/quality-ci.sh --out <temp>`,
shows it, and writes `.github/workflows/` only when the human says yes. It calls the script and
compares whatever files the script writes, so 1b's job-per-dimension shape changes nothing here.

- **My call; flagged.** It runs every time the topology step runs, whatever the human answered
  there, not only when `quality.md` changed. One place then covers setup, a topology ignite just
  changed, a `quality.md` edited by hand, and a Sparkle upgrade that moved a registry default
  (quality-ci's `stale` check). A workflow that is already current asks nothing, so a repeat run costs one check.
- **My call; flagged.** The preview is the script writing into a temporary folder (`--out`), and
  a yes runs it again into `.github/workflows/`. No `--dry-run` flag was added: the script stays
  the only writer, and it is deterministic, so the preview is the file.
- **My call; flagged.** "Current" means `--check` passes **and** every preview file matches the
  file on disk (line endings aside). `--check` knows the topology but not the commands, so a test
  command changed in `standards.md` would otherwise never reach CI.
- **My call; flagged.** The commands come from where the verifier takes them, with the verifier's fallback
  (`package.json`, `pyproject.toml`, a `Makefile`) when a section is still a placeholder. `--lint`
  carries the lint check command and the type check, one per line. `--setup` is the one command
  the verifier does not have, because the developer's machine is already set up: ignite proposes the
  install command `technology.md` records, or the one the lockfile implies, and the human sees it
  in the preview. *(Superseded 2026-11-08, § One recorded install: `--setup` is gone; the install is the
  `#### Install` block of `standards.md`, which the generator reads itself.)*
- **My call; flagged.** With no test, build or lint command, ignite does not run the script (it
  would refuse), prints one line saying what to record and to run ignite again, and setup goes
  on. A preview that fails (exit 1, a topology failing its check; exit 2, the script could not
  run) is handled the same way: nothing written, setup goes on.
- **My call; flagged.** A "no" writes nothing and is not remembered: the next `/sparkle:ignite`
  asks again, and that is the way to run it later (§ The CI generator: no new command). `edit` changes the
  commands, never the generated file, since `--check` fails a hand edit (quality-ci's `edited` check).
- **My call; flagged.** The workflow is project code, so it must reach `pr_target`. It joins the
  init commit only when `pr_target` is `metadata_branch` (the default, single-branch case), or on
  the unprotected path's direct commit. When they differ it is left uncommitted, and the summary
  tells the human to commit it in a pull request to `pr_target`: the init PR goes to
  `metadata_branch`, and in the dedicated `sparkle-metadata` lane (removed in 19.0.0) the `Guard`
  job would revert it.
  Ignite has no path that opens a code PR, and adding a branch for one file was more surface than
  the case needs. As of 18.18.1 this is not the CI workflow's own rule: `context/ignite/ignite-flow.md`
  § Commit Init Writes (Branch Routing) states it once for every file ignite writes under
  `.github/` (`CODEOWNERS` too; the lane's sync and deploy workflows until 19.0.0), and § Where the topology lives points
  there.

## Drift and CI parity (2026-11-05)

Two gaps between what a phase checks and what a pull request checks. **Drift:** the generated
CI file (§ The generated CI, first part) can fall behind the topology, or be edited by hand, and nothing said so.
`/sparkle:doctor` `generated-ci` now runs `scripts/quality-ci.sh --check` and reports each QC failure
with a one-line fix, as doctor's old metadata-sync check did for `sparkle-metadata-sync.yml` (removed in 19.0.0). **Parity:** build's verifier
takes its commands from `standards.md`, `technology.md` and config files and never reads
`.github/workflows/`, so a phase can pass in the session and fail on the pull request.
`scripts/ci-parity.sh` lists the `run:` commands in the project's workflows that the verifier did
not run; the verifier returns them as a `ci:` line and a `ci_not_run:` list, and the human
sees them at the phase gate. ROADMAP.md Phase 93 handles a check that fails after the pull
request is open; this names the most common cause before it is.

- **My call; flagged.** No `sparkle-quality-*.yml` file is not drift: doctor's `generated-ci` check reads ℹ INFO. `/sparkle:ignite`
  writes the file only after a human says yes (§ Ignite writes the CI), and a no is a valid answer that is not
  remembered, so a missing file is a normal state. That holds even when `quality.md` sends a
  dimension to CI.
- **My call; flagged.** doctor's `generated-ci` check calls `--check` and reads its exit code and `FAIL` lines; it does
  not know the meaning of the file checks or item 1b's file shape. When 1b changes what `--check` expects,
  doctor's `generated-ci` check needs no edit.
- **My call; flagged.** A drifted CI file is YELLOW, not RED. Doctor's RED means a Sparkle
  command will misbehave, and none reads this file: the pull request runs stale checks, and
  that is worth fixing, not stopping for. `--normalize` does not regenerate it, because the
  generator needs the project's commands, which doctor would have to guess.
- **My call; flagged.** Parity is a new script, not a mode of `quality-ci.sh`. That script
  writes and checks one generated file; this one reads every workflow a human wrote. Sharing a
  file would put two unrelated jobs behind one set of flags.
- **My call; flagged.** A `|` block gives one command per line, since GitHub runs each line
  in the same shell
  ([workflow syntax, `jobs.<job_id>.steps[*].run`](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstepsrun)).
  So `npm ci` then `npm test` in one block is two commands, and only the one the verifier skipped is
  listed. A `>` block, a quoted value and a plain value are one command each; a line ending in
  `\` joins the next; comment and blank lines are dropped. A `run:` holding a mapping
  (`defaults: run: shell: bash`) is not a command. The script reads YAML with a small line
  parser, not a YAML library, so Sparkle gains no dependency; a value it misreads shows up as
  one wrong "not run" line, never as a failure.
- **My call; flagged.** Matching is exact after trimming and collapsing spaces: `npm run test`
  in CI is listed even when the verifier ran `npm test`. A fuzzy match could hide a real gap, and a
  false line costs a glance. Install lines (`npm ci`, `pip install -r ...`) are listed too
  unless the verifier ran them as setup; the reader can tell them apart, and a skip list of
  installers would drift.
- **My call; flagged.** `sparkle-metadata-sync.yml` is skipped (removed in 19.0.0, with the file):
  it is Sparkle's own bookkeeping, git and gh plumbing, never a project check. The generated
  `sparkle-quality-*.yml` files are read. They are meant to run the verifier's commands exactly, so a
  line there that the verifier did not run means the file's commands went stale, which `--check`
  cannot see: it hashes the body against itself, not against `standards.md`.
- **My call; flagged.** Only `run:` commands are compared. A `uses:` step (an action such as a
  lint action) is a check the verifier cannot see either, but there is no command to compare it
  with. It is left out, not guessed at.
- **My call; flagged.** Report-only all the way: the script exits 0 whatever it finds (2 only on
  bad input), the verifier's `verdict` ignores it, it starts no fix loop, and it adds no field
  to the Trust Ledger. The list goes to the human at the phase gate (on the
  no-spec path, before `Next likely`). Recording it in the ledger would ripple into
  `scripts/quality-evidence.sh` and the trust package for a fact with no gate behind it.

## The lenses are pasted, and the paste is proven (2026-11-05)

The loader of § The standards agent's lenses chose the lenses but left the reading to the agent, and the agent mostly skipped
it: of the six standards dispatches sent with the stock standards-check prompt across the Item 7b runs,
none read every lens it listed, and their reports still printed `pass` for each lens. An
instruction to read cannot be checked, so the read is gone. This is the proof half of Phase
56's push; Phase 56's general loader stays open.

- **The session pastes the lenses.** `scripts/quality-lenses.sh --inject` prints the usual list,
  then each `load` lens's text between `=== LENS <id> sha256:<hash> ===` and
  `=== END LENS <id> ===`. The hash is SHA-256 of the canonical text (CRs and trailing blanks
  removed, outer blank lines dropped), so a copy that only changes line endings still matches
  (`scripts/lib/lens-block.sh`). The standards check, and the no-spec path through it, pastes the whole
  output into the dispatch; the agent's lenses step now applies what its prompt carries and reads
  nothing from disk.
- **The hook records what was sent.** `hooks/dispatch-record.sh` already sees the prompt of
  every dispatch that ran. It re-hashes each block and adds a fifth field,
  `lenses=<id>:<hash>:ok`, or `:altered` when the text no longer matches its header.
- **`lenses-delivered`.** Where `workers-dispatched` demands the standards agent, `scripts/commit-guard.sh` runs
  the loader itself on the commit's files and task file, and refuses the commit unless the
  last standards dispatch of the phase carried every `load` lens at the hash of the lens file
  on disk. The last one, because its verdict is the one that stands. With no standards
  dispatch at all `lenses-delivered` adds nothing: `workers-dispatched` already refuses.
- **An undelivered lens is not a pass.** `scripts/quality-evidence.sh` turns a lens dimension's
  `pass` into `not covered — lens not delivered to the agent` (measured `-`) when that record
  does not carry the lens at its file's hash. This is the existing `not covered — <reason>`
  form from § Evidence lines, so `--render` and quality-evidence's `result` check need no change. A `fail` is kept: a finding the agent raised
  stands whether or not it had the lens text. `skipped` is kept too; since § Lenses decide their own n/a, a lens's
  `skipped` is the loader's answer, not the agent's.

What this proves: the exact current text of each lens was in the agent's context, as a hook
saw it. What it cannot prove: that the agent applied it. That stays the agent's verdict, shown
at the phase gate. Cost: about 29 KB of lens text in each standards prompt, the same as an agent
that read them, and one new refusal for every project that keeps the standards step.

### The hook fills the blocks (decided 2026-11-14)

Pasting had a cost the design above did not count: the session typed the lens text. On the
2026-11-14 Hello World run the loader printed 40 KB, Claude Code saved it to a file, the session
read it back and copied it into the Agent call: about 17.5k output tokens per standards dispatch,
three times, a third of the session's output. The rules block was pasted the same way.

- **The session writes one line.** In place of each block it writes
  `=== FILL LENSES dir=<worktree> quality=<file> task=<file> <changed file>... ===` (or
  `=== FILL RULES` with no `quality=`), the loader's arguments and nothing else.
- **A hook puts the text in.** `hooks/dispatch-fill.sh`, a `PreToolUse` hook on the Agent tool,
  runs `scripts/quality-lenses.sh --inject` (or `scripts/agent-rules-select.sh --inject`) in that
  directory and returns the call's input with the output in place of the line as `updatedInput`,
  which "Replaces the entire input object"
  ([hooks](https://code.claude.com/docs/en/hooks#pretooluse-decision-control)). It returns
  `permissionDecision: "allow"` with it, because "When your hook returns `updatedInput` with no
  `permissionDecision` in auto mode, Claude Code can deny the changed call"
  ([hooks](https://code.claude.com/docs/en/hooks#pretooluse-updatedinput-in-auto-mode)).
- **What the probe showed** (Claude Code 2.1.325, 2026-11-15, a throwaway hook that swapped one
  word of an Agent prompt): the subagent's transcript began with the changed prompt, and the Agent
  call's `PostToolUse` `tool_input.prompt` was the changed prompt, for a foreground and a
  background call, in default and bypassPermissions modes. In auto mode the changed call was
  denied unless the hook also returned `"allow"`.
- **The proof is unchanged.** `hooks/dispatch-record.sh` reads that `PostToolUse` prompt, so it
  re-hashes the blocks the hook put in exactly as it re-hashes pasted ones, and writes the same
  `lenses=` and `rules=` fields. `lenses-delivered`, `rules-delivered` and `scripts/quality-evidence.sh` are not changed. A block
  pasted by hand still works, and one changed line still records as `:altered`.
- **No shell, and a refusal is a stop.** The words go to the loader as separate arguments. A
  line holding any character a path here does not use, a word starting with `-`, an unknown key
  or a missing directory is refused, and so is a loader that fails: the hook denies the dispatch
  with the reason, so the session hears at once. A path with a space cannot be written on the
  line, and is pasted by hand. If the hook cannot run at all, the dispatch goes out with the line
  in it: that dispatch carries no lens block, so `lenses-delivered` refuses the commit, and the agent's lenses step
  stops on the line. The hook does not set `onFailure: block`, so a crash does not stop every
  Agent call in every project.
- **Only Sparkle's dispatches.** The hook acts on an Agent call to a `sparkle:` agent, and only on
  lines that are fill lines; every other call and line goes through untouched.

What it costs: one line of output per block instead of the block, and a loader run inside the
hook (about 5 to 8 seconds on Windows) before each standards dispatch. What it does not change:
the agent still gets the full text of every lens, and the hash check is still the only proof.

## Lenses decide their own n/a (2026-11-05)

Two lenses check only part of their dimension, and each said in its own text when to skip
itself: functional-completeness only when the task has a journey design, documentation-accuracy
only for API work. The agent made that call, and on the Item 7b branch-default run it got both
wrong: `pass` for a journey that did not exist, and for API docs on a change with no API. The
loader meanwhile printed "applies always" for both. Now a script makes the call.

- **The loader decides.** `scripts/quality-lenses.sh` gives each of the two lenses a condition
  of its own, checked once its dimension applies. functional-completeness needs a
  `<slug>-*-user-journey.md` in the design folder beside the task file's folder (so
  `.sparkle/design/` for `.sparkle/tasks/<slug>.md`). documentation-accuracy needs
  `scripts/api-surface.sh` to say yes. A condition that says no turns `load` into `skip`, with
  the fact as the reason (`journey: no journey design: no .sparkle/design/<slug>-*-user-journey.md`,
  `api: api-surface: no — …`). A condition that cannot be answered (no `--task`) follows § When applies_when misfires:
  both dimensions are not security, so they fail open and skip, and the line says so.
- **The evidence line takes the loader's answer.** `scripts/quality-evidence.sh` runs the loader
  once, on the task file and the files changed since HEAD (tracked and untracked: what the
  phase commit will hold). For a lens the loader skipped, the line reads `skipped — <its
  reason>` when the ledger has no result for it, an `n/a`, or a `pass`. A blocking finding the
  agent raised under it still fails, and a value that is not a reading is still refused. For a
  lens the loader loaded that the agent answered `n/a`, the line reads `not covered — the agent
  answered n/a for a lens that applies (<the loader's reason>)`.
- **`lenses-delivered` needed no change.** It already runs the loader on the commit's own files and task file
  and demands only the `load` lenses, so a lens the loader ruled out is never owed, and its
  evidence line can never read `not delivered`. `tests/scripts/commit-guard.test.sh` pins it.

- **A `service` surface (decided 2026-11-14).** Observability and operability said `always`
  because the surface set had no value for service code, so both loaded on a three-file CLI.
  The set now has `service`: the change touches a request handler, a background job or a call to
  another service, which the loader reads from the changed files (an API surface counts too).
  Both dimensions say `applies_when: [service]`. An uncertain surface skips them, as § When applies_when misfires says
  for any non-security dimension. fault-tolerance and resource-use stay `always`: their lens
  text does not limit them to service code. No security lens changed.

Decisions the record did not settle:

- **My call; flagged.** The condition belongs to the lens, not the dimension, so the registry's
  `applies_when: [always]` stays for both. The dimensions are wider than today's lenses ("do the
  docs match the code" covers a README, not only API docs), and a later checker, such as Wave 3a's
  docs-drift check, should apply to every change. `applies_when` also has no value for "a
  journey design exists"; that is a fact about one task, not a surface of the project. The
  loader and the lenses now agree; the registry describes the dimension.
- **My call; flagged.** The conditions are a two-line table in the loader (`lens_condition`),
  not a field in each lens file. Two lenses do not justify a new file format; a third
  conditional lens is the time to move it into the lens or the registry.
- **My call; flagged.** documentation-accuracy follows `api-surface.sh` exactly, so the lens's
  old wording, "or mentions REST endpoints", is gone: a task that only mentions endpoints in
  prose no longer loads it. The same known miss as api-security (§ The standards agent's lenses, item 6b): a route-handler
  change with no flag and no schema says no, and the reason prints what was checked.
- **My call; flagged.** The journey design is looked up by the task's own slug, as the lens,
  `/sparkle:design` and the verifier already name it. A journey written under a separate design
  task's slug (Scout splits an open design question into its own task) is not found, and the
  lens skips. The same lookup is used everywhere else, so the miss is not new; fixing it is a
  question for `/sparkle:design`'s naming, not the loader.
- **My call; flagged.** The evidence script applies the loader's answer to all four conditional
  lenses (api-security and llm-security too), not only the two. The loader already decided
  those two; the evidence line still copied the agent's `n/a`, the same weakness.
- **My call; flagged.** An `n/a` from the agent for a lens that applies becomes `not covered`,
  not a refusal. A refusal at the Sparkle-files update asks a model to "fix the field", which invites it to write
  `pass`. `not covered` records the truth and reaches the trust package's Not covered list. The
  four always-applying lenses keep their refusal of `n/a` (§ The standards agent's lenses, item 6c); that rule is unchanged.
- **My call; flagged.** `quality-evidence.sh` finds the changed files itself, from git, rather
  than taking them as arguments. It runs before the phase commit, so HEAD is the phase's base,
  as `lens_given` already assumes; a caller passing a list would be a model's say-so again.
- **My call; flagged.** `tests/quality/default-gates.tsv`'s `loaded` check now runs the loader
  for a task with every surface a lens can need (an API flag, an LLM flag, a journey design).
  With no task at all, the two conditional lenses skip by § When applies_when misfires, which is right, so the old
  no-argument run could no longer prove they load where they apply.

Found with it (the investigation of 2026-11-05):

- **Fixed.** `quality-evidence.sh` named `context/observability-checklist.md` and
  `agents/build-standards-agent.md` as the checkers of observability and code-security; both
  readings come from the agent's result on the lens it was handed, so the checker is now the
  lens file, which the registry lists. A test checks every written line's checker against the
  registry.
- **Fixed, part of it.** naming-glossary named `scripts/glossary-lint.sh` as checker, but the
  number is the agent's count, and on branch-default the agent never ran the script. The
  checker is now `context/lenses/naming-glossary.md`. Having the evidence script run
  `glossary-lint.sh` itself is a new check, on ROADMAP.md Phase 87 Wave 3a.
- **Fixed.** The standards check's startup reads still said "any `api-*-requirements.md`". It is not stale:
  the api-security and documentation-accuracy lenses tell the agent to read those checklists,
  and they are not pasted. The line now says to batch the checklists a pasted lens names.
- **Not built; on ROADMAP.md Phase 87 Wave 3a.** Nothing compares a standards report's findings
  with its own `Lens results:` line (small-cli #5 wrote `pass` under a lens it filed a Major
  against). The report is not on disk for a script to read, so this needs more than a few hours.
- **My call; flagged.** The investigation suggested writing the checker column as
  `build-standards-agent (given <lens>)`. Not done. The column holds a path the registry lists
  for the dimension, which the new test checks and Wave 3c's profile will key on, and the
  registry's `evidence: agent-lens` already says the reading is an agent's verdict on a written
  checklist. § The lenses are pasted makes sure that checklist reached the agent; a different spelling of the same
  path would add nothing a reader cannot already see.

## The sparkle profile, first part: the rows (2026-11-05)

The renderer item needed eight decisions § The sparkle profile: where did not settle, and was bigger than one PR. Marc
took the recommendation on each, and the split: **1a** (this section, built in 19.1.0 as
`scripts/quality-profile.sh`) works out the rows and prints them as a text table; **1b** draws
the radar and the nine per-family drill-downs from 1a's rows; **1c** shows the table in the
trust package and in `/sparkle:go`'s status. 1a writes no picture and wires into no command.

Decided 2026-11-05 (Marc):

- **D1. Readings come from the metadata branch, with the current task laid over them.** Every
  task file under `.sparkle/tasks/` on `<metadata_branch>`, ordered by the last commit on that
  branch that touched it (commit order, not commit date), and by phase inside a task.
  `--task <file>` adds a working copy as the newest task, replacing the branch's copy of the
  same slug. *Why:* one picture serves both the trust package (one task, in flight) and
  `/sparkle:go` (the whole project), and git decides the order, not a model.
- **D2. Freshness is counted in runs, and a skip is not a miss.** A per-phase reading goes stale
  when the two most recent tasks after it recorded no reading for that dimension. Nightly goes
  stale after 2 days, weekly after 14, release after two releases. A task whose lines are all
  `skipped` is passed over, back to the last real reading; with no real reading and only skips,
  the dimension is listed as "did not apply lately" and not counted. *Why:* every one of the 17
  default dimensions is per-phase, so "twice the cadence" needs a unit that is not time; and an
  API check skipped on a change with no API must not leave the spoke hollow for ever.
- **D3. Distance:** 1 when measured meets the target; else threshold over measured (lower is
  better; 0 when the threshold is 0), or measured over threshold (higher is better); yes/no is
  0 or 1; capped at 1. *Why:* 15 dimensions are counts with a threshold of 0, where the
  roadmap's formula gives 0/0 or 0/N. This invents no scale: a threshold-0 count reads met or
  not met, which is what it is.
- **D4. `advise` dimensions are drawn, marked, and not counted** in "met" or in a family's
  distance. *Why:* § Does advise ever block says advise never blocks, and item 2's exit code would block in CI.
- **D5. Nine spokes always.** A family with nothing chosen is shown as "none chosen", neither
  met nor hollow. *Why:* the picture keeps its shape as a project's choices change, and a radar
  of one or two spokes is no shape.
- **D6. "Overridden" means looser than the registry default, by direction** (higher for
  lower-is-better, lower for higher-is-better, different for yes/no), and the target is
  today's effective threshold, with the line's own threshold shown when it differs. *Why:*
  "below the default" is only looser for higher-is-better; and the question is whether the
  project meets the target it holds now.
- **D7. A human-attested dimension is always hollow, "no attestation record yet".** No field
  anywhere records who attested (not the registry, `quality.md`, nor the evidence line). The
  attestation record is its own later item. *Why:* drawing an attester the data does not hold
  would be a model's say-so. That item is parked in ROADMAP.md Phase 87 Wave 4 (2026-11-05): every
  human-attested dimension has no checker, so quality-topology-check's `enforce` check bars `enforce` and D4 does not count `advise`,
  and a record could only show a name, never count or block anything.
- **D8. Output and display.** The table goes to stdout; 1b writes the SVGs to a folder argument,
  by default `.sparkle/.local/profile/` (gitignored). The trust package and `/sparkle:go` paste
  the text table (1c). A PR body cannot show a local SVG inline; committing one to the metadata
  branch is a separate question. *Why:* the table works in a terminal and a PR body today.

**The interface 1b and 1c consume.** `quality-profile.sh --ref <metadata_branch> [--quality
<quality.md>] [--task <task-file>] [--rows]`, run from the project root. `--rows` prints
tab-separated rows, per family in registry order: the family row, then its dimension rows, then
its n/a rows (dimensions in registry order). An empty value is `-`.

| Row | Fields |
|---|---|
| `family` | family, state (`met`, `below`, `hollow`, `advise-only`, `not-applied`, `none-chosen`), distance, decided-by (the dimension that sets the state) |
| `dimension` | family, id, mode, state (`met`, `below`, `hollow`, `not-applied`), distance, measured, threshold (today's), flags, from (`<slug>:phase-<n>` or `<slug>:no-spec`), note |
| `na` | family, id, reason |

Flags are a comma list of `advise`, `human-attested`, `overridden:<registry default>` and
`threshold-was:<the line's threshold>`. A distance is `1.00` or a value cut (not rounded) to two
places, so `1.00` always means met. Without `--rows` the same rows print as two markdown tables
(families, then dimensions, the flags in words) and a "Does not apply" list. Same input, same
bytes: no dates, no timestamps, `LC_ALL=C`. Exit 0 printed, 1 a task file's evidence lines (run
through `scripts/quality-evidence.sh --render`, whose checks are `shape`, `id`, `mode`, `result` and `once`) or the topology fail their check, 2
usage. No override flag, and no row counts, ranks or averages anything.

Decisions the record did not settle:

- **My call; flagged.** Inside one task, the last phase with a reading supplies it, even when a
  later phase recorded `not covered`: the task did measure the dimension. Across tasks, a task
  with no line at all for a chosen dimension is a miss, the same as `not covered`. A dimension a
  project has just raised is therefore hollow until a task measures it, and fresh from then on.
- **My call; flagged.** Every task file on the branch counts, closed or not. A task file there
  whose close-out has not landed still holds real readings, and the order is commit order either
  way. Files touched by one commit are ordered by path name.
- **My call; flagged.** Nightly, weekly and release dimensions are hollow, "no scheduled readings
  file yet", whatever their per-phase lines say, because the readings file § The sparkle profile: where describes is not
  built (Wave 3b item 1b is deferred). D2's day counts apply once it is. A human-attested
  dimension's note wins over the cadence's.
- **My call; flagged.** A family's distance is the lowest distance among its counted dimensions
  that have a fresh reading. When any counted dimension is hollow the family is `hollow`, decided
  by the first hollow one in registry order, and still carries that lowest distance (or `-`);
  1b draws the family spoke hollow. A family whose chosen dimensions are all advise is
  `advise-only` with no distance; all not-applied is `not-applied`.
- **My call; flagged.** A dimension with no threshold (no unit in the registry) takes its
  distance from the line's own result, pass 1 and fail 0. None is chosen by default. A measured
  value that is not a number where one is needed makes the spoke hollow, with the value in the
  note.
- **My call; flagged.** The topology is the working tree's (`--quality`, or
  `.sparkle/quality.md` from the current directory), as every other topology reader takes it,
  not the metadata branch's copy.
- **My call; flagged.** One malformed evidence line in any task file on the branch fails the
  whole profile (exit 1, naming the file), rather than skipping that task. A skipped task would
  quietly change which reading counts.
- **My call; flagged.** The evidence-line reader moved out of `quality-evidence.sh --render`
  into `scripts/lib/evidence-lines.awk`, shared by both, so the two never read a task file
  differently. `--render` is otherwise unchanged.
- **Tested in a real repo.** `tests/scripts/quality-profile.test.sh` builds a throwaway git repo
  with a real metadata branch (`dev`) and the real registry, taxonomy and topology check;
  nothing is mocked. Its fixture's newest task is committed with a 2001 date, so the order is
  proven to be commit order. `--topo-order` only matters on a branch with merges, which the
  fixture does not build, so no mutant row covers it.

## The sparkle profile, wired in (2026-11-05)

*Update, 2026-11-15: the profile left the task PR. The trust package no longer carries `### Sparkle profile`, its run, or its exit-code rules: it was a third copy of what the Quality lines already say about this task, and it cost close about 6 s plus 0.75 s per task file. `/sparkle:go status` is where the project-wide table lives. No "dimensions this task moved" view was built. The `/sparkle:go` half below stands. pr-body-guard's `trust-package` check never required the subsection, so `scripts/pr-body-guard.sh` did not change for this.*

1c pastes 1a's text table into two places, word for word, as the trust package already does
for `quality-evidence.sh --render` (§ The sparkle profile, first part, D8): `context/close/trust-package.md`, run with `--task`
on the task being closed, and `commands/go.md`'s status, run over the whole project. Built in
19.2.0. § The sparkle profile, first part settled what the table holds; these are the calls it left to the wiring.

- **The task file is saved as `<slug>.md`.** The script takes the overlay's slug from the file
  name (§ The sparkle profile, first part, D1), so the trust package fetches the task file to `${TMPDIR:-/tmp}/<slug>.md`, the
  one file both `--render` and the profile read. Under any other name the branch's copy and the
  working copy are two tasks and the task is counted twice;
  `tests/context/quality-profile-wiring.test.sh` proves both against the real script. Follows
  from the interface in § The sparkle profile, first part.
- **My call; flagged.** In the trust package the table sits in its own `### Sparkle profile`
  subsection after `### Not covered`, folded in a `<details>` block. The package is bound to one
  screen and the table runs to about 30 lines; folding keeps the bound and keeps the table a click away. It
  comes after `### Not covered` so `scripts/pr-body-guard.sh`'s `trust-package` check, which reads `### Not covered`
  up to the next `###` heading, is unchanged; a test runs pr-body-guard's `trust-package` check over a body with the real table
  pasted in.
- **My call; flagged.** Exit 1 (a task file's evidence lines, or the topology, fail their check)
  and exit 2 (it could not run) never block the close and are never hidden. The trust package
  pastes what the script printed in place of the table and adds a `### Not covered` bullet
  saying the profile is not shown; a bad file that is this task's is fixed as for `--render`'s
  exit 1, and one that is another task's on the metadata branch, or `quality.md`, is named, not
  fixed, because it is not this PR's to change. `/sparkle:go` is a query, so it pastes the
  failure and fixes nothing. Neither place hand-writes the table or drops it. This treats exit 1
  the way the trust package already treats `--render`'s.
- **My call; flagged.** Only `/sparkle:go status` runs it. Bare `/sparkle:go` and `continue`
  show the same status display without the profile section. The script runs
  `quality-evidence.sh --render` over every task file on the branch: about 6 s, plus 0.75 s per
  task file, under Git Bash on Windows (measured 2026-11-05), which is too slow for the command
  run most often. The usage line says `status` shows it.
- **My call; flagged.** `/sparkle:go` runs it with no `--task`: status is about the whole
  project, and the task files on `<metadata_branch>` are its readings. An in-flight branch's
  task file is laid over only at close.
- **My call; flagged.** A fresh project is the script's to describe, not the prose's. With no
  `.sparkle/quality.md` it reads the registry's default topology, and with no task file it prints
  every chosen dimension hollow under "Readings from 0 task file(s)"; status shows that as it is
  rather than leaving the section out. A metadata branch that is not in the clone is exit 2, one
  line, pasted.
- **Both places pass `<metadata_branch>`** as the rest of each file already does (`scout-ready.sh
  --ref <metadata_branch>` in status; the close-out's `git show <metadata_branch>:...`), and run
  from the project root, so the topology is the working tree's (§ The sparkle profile, first part).
- **No-spec tasks get it too.** The trust package covers a no-spec task's `## Quality Steps`
  through the same task file, and the script reads that block as `<slug>:no-spec`, so nothing
  differs.

## The sparkle profile, second part: the pictures (2026-11-05)

1b draws the radar and the nine drill-downs from 1a's rows (§ The sparkle profile, first part), as
`scripts/quality-profile-svg.sh`, built in 19.3.0. The drawing itself is
`scripts/lib/profile-svg.awk`. It writes no row and wires into no command: 1c pastes the text
table, and nothing shows the SVGs yet (§ The sparkle profile, first part, D8).

**The interface.**

```
quality-profile.sh --ref <metadata_branch> --rows | quality-profile-svg.sh - [--out <dir>]
quality-profile-svg.sh <rows-file> [--out <dir>]
```

It writes `<dir>/radar.svg` and `<dir>/family-<family>.svg` for each family, by default into
`.sparkle/.local/profile/`, and prints each path. Exit 0 written, 1 the rows break the row format
(nothing is written, and the folder is not made), 2 usage or a folder it cannot write. No
override flag. Same rows, same bytes: one number format (coordinates to one decimal place), a
fixed canvas, no dates, elements in row order, `LC_ALL=C`.

**The looks.** Each state has its own dash pattern, so none is told apart by colour alone.

| State | Radar spoke | Radar point | Drill-down bar |
|---|---|---|---|
| met | green, solid | filled, on the ring | green, full |
| below | red, solid | filled, at the distance | red, to the distance |
| hollow | grey, dashed `6 4` | open (white), only when the row has a distance | an empty dashed outline |
| advise-only | purple, dotted `1 4` | none | (a family state; its bars are advise bars) |
| not-applied | light grey, dash-dot `10 3 2 3` | none | a thin dash-dot line |
| none-chosen | pale grey, sparse `2 8` | none | no bars; "None chosen" |
| advise flag | - | - | pale (`fill-opacity` 0.35), dotted outline, "advise: shown, not counted" |
| overridden flag | an open amber diamond on the family's ring | - | a dashed amber target tick, "target T, looser than the registry's D" |

Decisions the item and § The sparkle profile, first part did not settle:

- **My call; flagged.** A separate script that reads the rows from a file or stdin, not an
  `--svg <dir>` mode of `quality-profile.sh`. *Why:* the item says "drawn only from 1a's
  `--rows` output, never recomputed", and a script that only sees the rows cannot recompute
  anything; its tests can hand it every state the row format has, without building a git repo;
  and one drawing file is what a later renderer would share.
- **My call; flagged.** The shape is a line between two neighbouring spokes only when both
  family rows carry a distance. When all nine do, it is a closed, lightly filled polygon. A family
  with no distance (advise-only, not-applied, none-chosen, or hollow with `-`) gets no point:
  drawing one at the centre would say 0.00, which the row does not say.
- **My call; flagged.** A hollow family that still carries a distance (the lowest among its fresh
  counted dimensions, § The sparkle profile, first part) is drawn as an open point at that distance on a dashed spoke, and
  labelled "hollow, fresh ones at 1.00", so the number never reads as the family's own.
- **My call; flagged.** The radar marks an overridden target per family, because a family row
  has no flag of its own: the diamond appears when any of its dimension rows, advise included,
  carries `overridden:`, and its tooltip names them. The drill-down marks the dimension itself.
- **My call; flagged.** The rows are checked before anything is written: the field count of each
  row kind; the states, modes and distances the format allows; each dimension and n/a row under
  its own family's row; no family twice; family names that are slugs, since each names a file;
  and exactly nine families (§ The sparkle profile, first part, D5). The script checks the format, not the numbers: a `met`
  row is drawn as met whatever its distance says.
- **My call; flagged.** A family file left in the folder by an earlier run with other families is
  not deleted. The folder is a gitignored cache, and today's registry always has the same nine.
- **Phase 71 has no radar renderer** (checked 2026-11-05: ROADMAP.md Phase 71 draws nothing).
  If it builds one, it should share `scripts/lib/profile-svg.awk`, which takes its spokes from
  the rows rather than from a fixed list.
- **No composite score.** No picture carries an overall number, count, grade or badge; a test
  greps every SVG for them.
- **Not proven.** Byte-identical output across machines rests on awk's `sin` and `cos` agreeing to
  one decimal place. The tests prove the same bytes on one machine (Git Bash here, Linux in CI),
  not between the two.

## The sparkle verdict (2026-11-05)

*Update, 2026-11-10: the "not yet in the generated workflow" in D4 is built (§ Sparkle on the CI runner, and the verdict step). Scheduled dimensions have a home for their readings (§ Scheduled readings get a home), so `enforce` on them is allowed once the generated workflow exists.*

The roadmap item "The verdict and the baseline" asked for an exit code, `0` when every chosen
dimension is at target and fresh and `1` otherwise, and for the probe to record what a project
already covers. § The sparkle profile, first part did not settle how the exit code relates to the profile, or what counts.
Marc took the recommendation on each question below, and split the item in two: **2a** (this
section, built in 19.4.0) is the verdict; **2b** is the baseline (`templates/sparkle-probe.sh`,
the `--propose` note, ignite's topology step), built in 19.5.0 (§ The baseline).

Decided 2026-11-05 (Marc):

- **D1. A `--verdict` flag on `scripts/quality-profile.sh`, not a new script.** Exit 0 when the
  project sparkles, 1 when it does not, and 1 too when a task file's evidence lines or the
  topology fail their check (their FAIL lines are printed, as without the flag); 2 is a usage
  error. `--verdict` and `--rows` are two different questions, and asking both is a usage error.
  The default exit stays as § The sparkle profile, first part has it: 0 whenever the table printed. *Why:* item 1c pastes the
  table into the trust package and `/sparkle:go` and reads exit 1 as "the evidence is bad";
  changing the default exit would turn every hollow spoke into a pasted failure. A flag on the
  script that already works out the rows adds no file, and the verdict cannot read the rows
  differently from the table.
- **D2. What counts.** A dimension is counted when its mode is `enforce` and its state is not
  `not-applied` ("did not apply lately", § The sparkle profile, first part, D2). A counted dimension that is `below` or
  `hollow` fails the verdict. That includes a dimension hollow by design (human-attested with no
  attestation record yet, or a nightly, weekly or release cadence with no scheduled readings
  file yet), with its reason shown. `advise` is never counted (§ The sparkle profile, first part, D4); `off` and `n/a` are not
  chosen. *Why:* "at target and fresh" means what it says; a spoke the data cannot fill is not
  met. Today quality-topology-check's `enforce` check refuses `enforce` on every dimension with no checker, and every human-attested
  and every scheduled dimension in the registry has none, so the only way to meet this case
  now is a `cadence:` override on an enforced per-phase dimension. *Since 19.17.0* supply-chain
  and tech-debt-freshness have a checker (§ The dependency audit, nightly), and quality-topology-check's `scheduled` check refuses `enforce` on any dimension the
  registry schedules, so the same still holds until Wave 3b item 1b gives scheduled readings a home.
- **D3. What it prints.** Only its own lines, never the table. One line per counted dimension
  that fails, in registry order, tab-separated: `FAIL`, family, id, state, distance, note. Then
  one closing line: `quality-profile: does not sparkle — …` (exit 1) or `quality-profile:
  sparkles — …` (exit 0). No count of dimensions, no score. *Why:* a verdict is per dimension
  (the programme's rule), and a family spoke is only its weakest dimension, so listing families
  would hide which dimension to fix.
- **D4. Usable as a CI step; not yet in the generated workflow.** A CI job runs it from the
  project root with the metadata branch fetched:
  ```yaml
  - uses: actions/checkout@v4
    with: { fetch-depth: 0 }
  - run: git fetch origin <metadata_branch>:<metadata_branch>
  - run: bash <sparkle>/scripts/quality-profile.sh --ref <metadata_branch> --verdict [--task .sparkle/tasks/<slug>.md]
  ```
  `--task` lays the PR's own task file over the branch's, as the trust package does. Adding the
  step to the workflow `scripts/quality-ci.sh` generates is a separate roadmap item: it needs the
  PR's task file, a full fetch, and a `--check` rule, and on a project with no measured task yet
  it would fail every PR (as of 19.8.0 it does not: § The verdict in the generated CI, D1). *Why:* the item asked for a verdict usable as a CI step, not for the
  generated CI to change.

Further calls, not on the list above:

- **My call; flagged.** A `below` dimension's row has no note, so its FAIL line's note says
  `measured <m>, target <t>`. Every other note is the row's own.
- **My call; flagged.** When nothing enforced applies (every chosen dimension is advise, or did
  not apply lately), the verdict is 0, and its closing line says nothing was counted rather
  than that every target is met. A project with no evidence line at all is a different case,
  with its own line (§ The verdict in the generated CI).
- **Tested in a real repo,** the same fixture as the one in § The sparkle profile, first part: `tests/scripts/quality-profile.test.sh`'s verdict cases. `tests/mutants/quality-verdict.tsv` breaks each rule above.

## The baseline: what a project already covers (2026-11-05)

The baseline half of "The verdict and the baseline". Built in 19.5.0: the
probe records the quality configs a project already has, the topology proposal stops offering
those dimensions, and ignite shows the first profile beside the list. The verdict half
(`quality-profile.sh --verdict`) is built separately.

Decided 2026-11-05 (Marc):

- **The probe map.** A coverage config (`.coveragerc`, `[tool.coverage]` in `pyproject.toml`, a
  jest, vitest, nyc or c8 coverage threshold, `codecov.yml`) → `diff-coverage`;
  `.github/dependabot.yml` → `supply-chain`; Renovate's config files → `supply-chain`; a lint
  config (ESLint, Ruff, flake8, Pylint, golangci-lint, RuboCop) → `readability-complexity` and
  `code-smells`; an OpenAPI file → the existing `api` surface plus `api-compatibility`. All five
  ids are in `taxonomy://QUALITY_DIMENSIONS` and `context/quality-registry.yaml`.
- **Where findings go.** The probe stays read-only `KEY: value` output: a new `=== QUALITY ===`
  section printing `covered: <dimension-id> <path>` lines, on stdout only.
- **How ignite uses them.** Ignite passes them to `quality-topology-check.sh --propose` with
  `--covered`, which says "covered outside Sparkle by `<path>`" instead of "nothing checks it
  yet". At the end of the topology step ignite shows the profile (`scripts/quality-profile.sh`)
  beside the covered list, and copies the list into `quality.md`'s Notes only on a yes.
- **A config file never counts as a reading.** It never makes a spoke met, never writes an
  evidence line, and never changes a mode on its own.

**The file names, and where each comes from.** Every name below is the tool's own documented
one; a name the docs did not confirm was dropped rather than listed from memory.

| Dimension | Files | Source |
|---|---|---|
| `diff-coverage` | `.coveragerc`, `.coveragerc.toml`; `setup.cfg` or `tox.ini` with a `[coverage:` section; `pyproject.toml` with `[tool.coverage` | [coverage.py configuration](https://coverage.readthedocs.io/en/latest/config.html) |
| `diff-coverage` | `jest.config.{js,ts,mjs,mts,cjs,cts,json}` or `package.json`, holding `coverageThreshold` | [Jest configuration](https://jestjs.io/docs/configuration) (file names; `coverageThreshold`) |
| `diff-coverage` | `vitest.config.*` or `vite.config.*` (`ts,mts,cts,js,mjs,cjs`) holding `thresholds` | [Vitest config file](https://vitest.dev/config/), [`coverage.thresholds`](https://vitest.dev/config/coverage) |
| `diff-coverage` | `.nycrc`, `.nycrc.json`, `.nycrc.yaml`, `.nycrc.yml`, `nyc.config.{js,cjs,mjs}`, or `package.json`, holding `check-coverage` | [nyc README](https://github.com/istanbuljs/nyc) (configuration files; `check-coverage`) |
| `diff-coverage` | `.c8rc`, `.c8rc.json` holding `check-coverage` (c8 also reads `.nycrc`, covered above) | [c8 README](https://github.com/bcoe/c8) |
| `diff-coverage` | `codecov.yml` or `.codecov.yml`, in the root, `dev/` or `.github/` | [Codecov YAML](https://docs.codecov.com/docs/codecov-yaml) |
| `supply-chain` | `.github/dependabot.yml` | [Configuring Dependabot version updates](https://docs.github.com/en/code-security/dependabot/dependabot-version-updates/configuring-dependabot-version-updates) |
| `supply-chain` | `renovate.json`, `renovate.jsonc`, `renovate.json5`, the same three in `.github/` and `.gitlab/`, `.renovaterc`, `.renovaterc.json`, `.renovaterc.jsonc`, `.renovaterc.json5` | [Renovate configuration options](https://docs.renovatebot.com/configuration-options/) |
| lint (both) | `eslint.config.{js,mjs,cjs,ts,mts,cts}` | [ESLint configuration files](https://eslint.org/docs/latest/use/configure/configuration-files) |
| lint (both) | `.eslintrc.{js,cjs,yaml,yml,json}`, `package.json` with `eslintConfig` | [ESLint v8 configuration files](https://eslint.org/docs/v8.x/use/configure/configuration-files) |
| lint (both) | `ruff.toml`, `.ruff.toml`, `pyproject.toml` with `[tool.ruff` | [Ruff configuration](https://docs.astral.sh/ruff/configuration/) |
| lint (both) | `.flake8`; `setup.cfg` or `tox.ini` with `[flake8]` | [flake8 configuration](https://flake8.pycqa.org/en/latest/user/configuration.html) |
| lint (both) | `pylintrc`, `.pylintrc`, `pylintrc.toml`, `.pylintrc.toml`; `pyproject.toml` with `[tool.pylint`; `setup.cfg` or `tox.ini` with `[pylint.` | [Pylint: running Pylint](https://pylint.readthedocs.io/en/latest/user_guide/usage/run.html) |
| lint (both) | `.golangci.yml`, `.golangci.yaml`, `.golangci.toml`, `.golangci.json` | [golangci-lint configuration file](https://golangci-lint.run/docs/configuration/file/) |
| lint (both) | `.rubocop.yml` | [RuboCop configuration](https://docs.rubocop.org/rubocop/latest/configuration.html) |
| `api-compatibility`, and `surface: api` | any `*.json`, `*.yaml` or `*.yml` up to four folders deep whose first 4 KB holds the root `openapi` (or Swagger 2.0 `swagger`) field | [OpenAPI 3.1.0](https://spec.openapis.org/oas/v3.1.0.html) (`openapi` is REQUIRED), [Swagger 2.0](https://spec.openapis.org/oas/v2.0.html) (`swagger` is Required) |

Decisions the record did not settle:

- **My call; flagged.** A config file whose only job is coverage (`.coveragerc`, Codecov's file)
  counts as soon as it exists. A shared file counts only with its coverage part: coverage.py's
  section in `pyproject.toml`, `setup.cfg` or `tox.ini`, and, for jest, vitest, nyc and c8, the
  threshold key (`coverageThreshold`, `thresholds`, `check-coverage`), because Marc's map names
  "a coverage threshold" for those, and a jest config with no threshold checks nothing. The same
  rule holds for lint sections in shared files (`[tool.ruff`, `[tool.pylint`, `[flake8]`,
  `[pylint.`, `eslintConfig`).
- **My call; flagged.** Dropped for want of a doc that confirms them: `.github/dependabot.yaml`
  (GitHub's pages name only `.yml`), the extensionless `.eslintrc` (not in the ESLint v8 list),
  and Renovate's `"renovate"` key in `package.json` (documented, but deprecated). A project
  using one of them simply gets the old proposal.
- **My call; flagged.** An OpenAPI document is found by its required root field, not only by
  the spec's recommended names (`openapi.json`, `openapi.yaml`), because real projects often name
  it otherwise (`api/petstore.yaml`). The search skips `.git`, `node_modules`, `.venv` and
  `vendor`, and reads only the first 4 KB of each file, so the probe stays quick.
- **My call; flagged.** "The existing `api` surface" is printed as its own line,
  `surface: api <path>`, in the same section, so ignite's surface table (`api`: "an OpenAPI or
  GraphQL schema") has a file behind it. It is not a `covered:` line: a surface is not coverage.
- **My call; flagged.** No finding prints `covered: (none)`, the probe's convention for an empty
  value, and `--covered` skips that line.
- **My call; flagged.** `--covered` takes either a file (the whole probe output may be passed;
  only `covered:` lines are read) or `id=path` pairs, comma-separated, which is the form ignite
  uses, since it holds the probe output in memory. A path holding a comma or `=` cannot be given
  as a pair; the file form takes it. `--covered` works without `--propose` and then prints only
  the covered list; it refuses a `quality.md` path and `--effective`, as `--propose` does.
- **My call; flagged.** A covered dimension is never proposed even when it has a checker and a
  detected surface, and is listed whatever surfaces were detected (`diff-coverage` and
  `supply-chain` apply `always`, so no surface ever proposes them). Today no covered dimension
  has a checker except the two lint ones, which are `advise` by default and never proposed.
- **My call; flagged.** The profile in § Does advise ever block is shown on every path, not only when something is
  covered; the Notes question is asked only when the list has a line. With no `quality.md` yet, a
  yes writes one from the template with an empty `dimensions:` list (every default stands) and
  the notes; the template already says Notes are not machine-read.

## Naming-glossary is read from the script (2026-11-05)

> **Note, 2026-11-06 (§ One setting for naming).** The `glossary_enforcement` key below is gone. Where this section
> reads it (D2's lookup and its missing cases: enforcement `off`, an unknown value, a missing key
> meaning `warn`) or relies on `block` (D3, D4, the known gap), read naming-glossary's mode in
> `quality.md` instead: `enforce` where it says `block`, `advise` where it says `warn`. The rest
> stands.

§ Lenses decide their own n/a found the naming line copying the standards agent's `Naming findings:` count. The naming
lens tells the agent to run `scripts/glossary-lint.sh`; on the Item 7b branch-default run it
never did, and the line still read `0 | pass`. § Lenses decide their own n/a changed the checker column to the lens,
which was honest about where the number came from. Now the number comes from the script again,
run by the evidence script itself.

Decided 2026-11-05 (Marc):

- **D1. The reading is the RENAME count, and only that.** `scripts/quality-evidence.sh` runs
  `glossary-lint.sh` over the phase's changed files and records its `RENAME` summary count.
  AMBIGUOUS findings never count, the lint's own rule. The agent's own judgment (comment
  phrasing, doc terms the tokenizer cannot reach) stays in its report for the human, and is not
  counted. The agent's `Naming findings:` line and the ledger's `naming:` field are gone from
  the agent, build's standards check, the Sparkle-files update's block, the no-spec block and the task template. *Why:* the
  evidence line holds a number no model wrote; a prose finding is always info, and with
  threshold 0 it would have failed the dimension.
- **D2. The script reads the metadata branch itself.** `metadata_branch:` comes from HEAD's
  `.sparkle/sparkle-config.md` (since § The metadata branch's name comes from origin/HEAD, from `origin/HEAD`'s instead); the glossary (`.sparkle/c4/c4-glossary.md`) and the
  `glossary_enforcement` key come from `origin/<it>` when that resolves, else `<it>`, resolved to
  a commit id first (Git Bash rewrites `team/dev:<path>`). The lookup is the new
  `scripts/lib/metadata-branch.sh`, and `scripts/lib/approved-graph.sh` now uses it, so the two
  readers cannot disagree about which branch it is. `scripts/spec-gate.sh` keeps its own
  `universe_path` reader. *Why:* the rule of § Lenses decide their own n/a: a file a caller passes in is a model's say-so.
- **D2, the missing cases.** `not covered — <why>`: no `metadata_branch` key, a branch that does
  not resolve, an unknown `glossary_enforcement` value, or a lint that exits 2 or whose exit code
  disagrees with its count. `skipped — <why>`: no glossary on the branch, enforcement `off`, or no
  changed file left to check. A missing key means `warn`. None of them refuses the write. *Why:*
  `skipped` means there was nothing to check; `not covered` means there was and it was not
  checked, which reaches the trust package's Not covered list. A refusal at the Sparkle-files update asks a model
  to "fix the field" (§ Lenses decide their own n/a).
- **D3. The line, and no new QE rule.** The checker is `scripts/glossary-lint.sh` (the registry
  lists it), measured is the count or `-`, the threshold is the topology's:
  `naming-glossary | enforce | scripts/glossary-lint.sh | 1 | 0 | fail`. `scripts/quality-evidence.sh`'s checks already accept
  every form. `warn` and `block` give the same reading: the key sets a finding's severity in the
  agent's review, not the count. Folding `glossary_enforcement` into quality.md's mode is a
  separate ROADMAP item (done 2026-11-06, § One setting for naming). The lint runs even when Scout dropped the standards step: nothing in it
  depends on the agent.
- **D4. The lens keeps its glossary check.** The agent still runs the lint, because under `block` its RENAME
  findings are the Blockers that start the fix loop. The lens now says the evidence reading is
  the evidence script's own run, and its copy-the-count paragraph is gone.
- **Known gap, not closed here.** Under `block`, whether the phase is sent back still relies on
  the agent running the lens's glossary check. When it does not, nothing blocks, but the evidence line now reads
  `fail`, and the human sees it at the phase gate. Comparing the agent's report with what the
  scripts found is ROADMAP.md Phase 87 Wave 3a's open item "A standards report agrees with
  itself". Closed by § The standards report check (`naming`): the report check runs the lint itself.
- **D5. Mutants.** `tests/mutants/naming-from-script.tsv` breaks each rule above;
  `tests/scripts/quality-evidence-naming.test.sh` is the test that must go red.

Further calls, not on the list above:

- **My call; flagged.** The files linted are the ones the lens loader already gets (changed since
  HEAD, tracked or untracked), less `.sparkle/` and files deleted since HEAD. `.sparkle/` holds
  the task file and, when a phase reruns `/sparkle:c4`, the glossary itself, which lists every
  variant by design; a deleted file would make the lint exit 2. The shared list is a new
  function, `phase_files`, which the loader call now uses too.
- **My call; flagged.** The lens-delivery downgrade (§ The lenses are pasted) is now checked against the line's own
  checker, not the registry's checker list. With the list, a script reading would have read `not
  covered — lens not delivered` whenever the naming lens was not delivered, though no lens was
  involved in it.
- **My call; flagged.** The count is parsed from the lint's `RENAME (known non-canonical
  variant): N` summary line, not a new machine flag. The exit-code cross-check catches a change
  to that line's wording.

## The standards report is kept, and its findings carry their lens (2026-11-05)

*Update, 2026-11-10: the second part, the check that compares the report with itself, is built (§ The standards report check). The live run this section waited for is recorded below as "Proven, 2026-11-06".*

§ Lenses decide their own n/a found the problem: on the Item 7b small-cli run the standards agent filed a Major under
documentation-accuracy and still wrote `documentation_accuracy: pass` on its `Lens results:`
line, and nothing compared the two. A script cannot compare them while the report exists only
as the dispatch's tool result, and while a finding names no lens. This section is the first of
two parts. It keeps the report on disk and fixes its shape. Nothing in it blocks yet. The check
(the second part) waits for one live run that confirms the report lands where this section
says it does.

**The hook keeps the report.** `hooks/dispatch-record.sh` already runs on every Agent call's
PostToolUse. That payload carries the subagent's result in `tool_response`: `content` is "the
subagent's final text blocks" and `agentId` is the run's id
([docs](https://code.claude.com/docs/en/hooks#posttooluse-input), the Agent `tool_response`
table). In auto mode a subagent is given `SubagentHandback` even when its `tools:` list leaves it
out ([docs](https://code.claude.com/docs/en/tools-reference)), and it reports through that tool.
`content` then holds only a short note, and the report is that call's `tool_input.message`, which
"a `PreToolUse` or `PostToolUse` hook matched on `SubagentHandback` receives"
([docs](https://code.claude.com/docs/en/hooks#posttooluse-input)). Every recent foreground Agent
result in this repo's own session transcripts is that note, so the hand-back path is the normal
one on an interactive auto-mode run, not a corner case.

- The hook's matcher becomes `Task|Agent|SubagentHandback`. A `SubagentHandback` from
  `build-standards-agent` fires inside the subagent, with its `agent_id` and `agent_type`
  ([docs](https://code.claude.com/docs/en/hooks#common-input-fields)). The hook parks the
  message at `<git common dir>/sparkle-reports/.pending/<agent_id>.md` and writes no log line: a
  hand-back is not a dispatch.
- On the Agent call, a parked file named by the response's `agentId` is moved to
  `<git common dir>/sparkle-reports/<slug>/<agentId>.md`. With no parked file, the `content`
  text blocks are written there, joined by newlines. The log line gains `report=<agentId>`.
- Only `build-standards-agent`'s report is kept, so other agents' output does not pile up in
  `.git`. A dispatch with no slug, no `agentId`, or nothing to keep (a background launch returns
  before the agent finishes, with no `content`) gets no report and no field. An id with anything
  but letters, digits, `-` or `_` is refused, since it becomes a file name.
- It sits inside `.git`, beside the dispatch log, for the log's reasons (§ The lenses are pasted): never committed,
  shared by every worktree, and not written by the model.
- The log's extra fields are found by key from now on. `scripts/lib/lens-block.sh`'s
  `lens_last_standards` read `lenses=` as field 5; with `report=` able to sit beside it, it now
  takes whichever field starts `lenses=`.

**What is not proven.** That a hand-back's `agent_id` and the Agent result's `agentId` name the
same run is not stated in so many words. It is strongly suggested: the docs' SubagentStop
example pairs `agent_id` `def456` with `subagents/agent-def456.jsonl`
([docs](https://code.claude.com/docs/en/hooks#subagentstop-input)), and Claude Code names each
subagent transcript `agent-<agentId>.jsonl`. If the pairing were wrong, the hook would keep the
note instead of the report, and the second part's check would fail closed on a report with no
`Lens results:` line. That is why the check waits for a live auto-mode run.

**Proven, 2026-11-06.** The live auto-mode probe, 2026-11-06, plugin 19.7.0, settled it: the
standards agent called SubagentHandback, the hook parked the message and moved it to
`sparkle-reports/<slug>/<agentId>.md`, and the hand-back's `agent_id`, the Agent result's
`agentId` and the subagent transcript's name were the same id. The stored file was the full
report, not the note. The check is built on it (§ The standards report check).

**Each finding carries its lens.** Every finding in the report opens with one heading line,
`### <Severity> · <tag> · <location> — <title>`, with the details beneath it, as before:

- **Severity** is `Blocker`, `Major` or `Minor`.
- **tag** is the id of a lens the prompt carried (its `load` line), or `agent-rules` for a rule
  from `.sparkle/agent-rules/`, or `other` for what neither covers. Never a skipped lens.
- **location** is `path:line`, `path:start-end`, or a bare path (a whole file, or one that should
  exist and does not).

The heading is the record, so there is no second summary list to drift from it. The second part
reads it strictly, as `^### (Blocker|Major|Minor) · ([a-z0-9-]+) · ([^ ]+) — (.+)$`. A line that
starts `### ` with a severity word and does not match is a failure, not a skip.

**`Lens results:` covers every lens.** It carried 8 of the 14 lenses. code-security, api-security,
llm-security, observability and naming-glossary each reported on a line of their own (`API
security:`, `LLM security:`, `Naming findings:`, the summaries' verdicts), and process-integrity
reported nothing. Now it carries one entry per lens block the prompt carried, keyed by the lens
id with `-` as `_`, and none for a skipped lens. The `API security:`, `LLM security:` and `Naming
findings:` lines are removed, and so is `Lenses applied:` (§ The lenses are pasted), which held the same thing in
free form. No script read any of them. The standards check's ledger note now copies every lens field from
`Lens results:` (`security` from `code_security`, `naming` from `naming_glossary`).

**An advise lens reports a count.** Under `advise` a lens raises no Blocker (§ Does advise ever block), so its
`pass|blocking-<N>` could only ever be `pass`, whatever it found. That is the small-cli case
exactly: the project had set documentation-accuracy to `advise`. Neither rule the roadmap item
proposed would have caught it, because the finding was a Major, not a Blocker, and the lens
reported no count. Now the value follows the mode on the lens's `load` line. `enforce` gives
`pass` or `blocking-<N>` (its Blockers; Majors and Minors do not change it). `advise` gives
`<N>`, the number of findings tagged with the lens, of any severity. readability-complexity,
code-smells, process-integrity and naming-glossary give a count in either mode, as before.
observability keeps its `n/a` for a change with no service code.

The reader changes in the same part, so nothing breaks at merge. `scripts/quality-evidence.sh`
takes a whole number for those ten dimensions when the dimension is `advise`, measured against
the threshold as any count is: a lens that found something reads `fail`, which an advise line
never blocks on. It refuses `pass` or `blocking-<N>` there.

**The second part, for the record** (built in 19.8.0, § The standards report check). A script holds the rules. `scripts/commit-guard.sh`
runs it as `report-agrees` on the last standards report of the phase, and the session runs it when the agent
returns, with one re-dispatch before escalating.

- An enforce lens's N must equal its Blockers, and `pass` means none.
- An advise lens has no Blocker, and its count equals its findings.
- A finding tagged with a lens that was not loaded fails.
- A loaded lens with no key, or a key for a skipped lens or for no lens, fails.
- No stored report, or one that does not parse, fails closed where the standards step is owed.

Decided 2026-11-05 (Marc): two parts, as above; an advise lens reports a count; the strict
heading, with `agent-rules` and `other` as the two non-lens tags; `Lens results:` widened and
the duplicate lines removed. Reading lens values from the stored report, instead of the
session's copy in the Trust Ledger, is a separate ROADMAP.md item (done 2026-11-06, § Lens values are read from the kept report).

- **My call; flagged.** The advise-count change ships in this part, with the evidence script's
  acceptance of it. Shipping the agent's new value without the reader would make the Sparkle-files update refuse
  every advise lens's count. Holding both back would leave the small-cli hole open for a release
  for no gain.
- **My call; flagged.** Under `advise`, the evidence script refuses `pass` and `blocking-<N>`
  rather than reading them as a count of 0 or N. `pass` there is the value that hid the small-cli
  finding. The refusal asks for a whole number, so "fix the field" cannot be answered by writing
  `pass`.
- **My call; flagged.** When no hand-back is parked, the hook keeps `content` as it is, even
  when that is only the hand-back note. Keeping nothing would look the same as a dispatch with no
  report. A note on disk is visibly wrong, and the second part fails on it.
- **My call; flagged.** A parked hand-back whose Agent call never comes (the dispatch failed after
  the hand-back, so PostToolUse never fired) stays in `.pending/`. It is a few kilobytes in
  `.git`, and the hook never reads it again. Reports are not pruned either: one per standards
  dispatch, the size of its report.
- **My call; flagged.** process-integrity's count is not copied into the Trust Ledger. That
  dimension's evidence line comes from `scripts/commit-guard.sh` (§ Evidence lines), and the lens is only its
  change-scope half.

## The metadata branch's name comes from origin/HEAD (2026-11-06)

The 2026-11-06 bug hunt's fix for BUG-104 stopped Scout's approved graph being read from the
commit under check's own tree. It left one hole open: the *name* of the branch the graph is read
from. `scripts/lib/metadata-branch.sh`'s `mb_name` read `metadata_branch:` from the checked
commit's `.sparkle/sparkle-config.md`. A task commit could set it to its own branch, or to one it
had made, holding a graph that drops `build` or `verify`. Commit-guard `workers-dispatched`, `step-dropped.sh` and
`task-model.sh` would then read that graph as the approved one. `quality-evidence.sh` reads
naming-glossary's glossary the same way (§ Naming-glossary is read from the script, D2), so a phase commit could also choose which
glossary it was linted against.

Decided 2026-11-06 (Marc):

- **D1. The name comes from the remote's default branch.** `mb_name` reads `metadata_branch:` from
  the `.sparkle/sparkle-config.md` on `origin/HEAD`, resolved to a commit id first (Git Bash
  rewrites a `ref:path` argument with a slash before the colon). It no longer takes a ref.
  `origin/HEAD` is the symbolic ref `refs/remotes/origin/HEAD`, which records the remote's
  default branch ([docs](https://git-scm.com/docs/git-remote), `set-head`). *Why:* a task commit
  cannot change the default branch's config without a merged PR, and the rule holds in CI too.
- **D2. Without it, fail closed.** When `origin/HEAD` is not set, has no
  `.sparkle/sparkle-config.md`, or has no `metadata_branch:` key, there is no name. Every reader
  then does what it already did for "no metadata branch" when that meant refusing or "not
  covered", and never falls back to the commit's own tree. The message gives the fix,
  `git remote set-head origin --auto`, which asks the remote for its default branch and points
  `origin/HEAD` at it ([docs](https://git-scm.com/docs/git-remote): "the remote is queried to
  determine its `HEAD`"). A remote does not have to have a default branch recorded (same page:
  "not required"), so a repo whose `origin` was added by hand can lack one. *Why:* a missing
  name is a setup problem with a one-line fix, and guessing a name is the hole this closes.

What "fail closed" is for each reader:

| Reader | No name now means |
|---|---|
| commit-guard `workers-dispatched` (no-spec task with a `feature:`) | Nothing is excused: the graph is not read, and the task file's `dropped:` copy is not read either, since the commit under check wrote it. All four workers are owed. When one is missing, `workers-dispatched` adds a line saying the graph was not read, with the fix. A task with no `feature:` is unchanged: it has no graph, and its own `dropped:` line is still the fallback |
| `scripts/step-dropped.sh` | Exit 1: the step is owed. A `step-dropped:` line on stderr says why, with the fix |
| `scripts/task-model.sh` | Exit 1: the agents run at their frontmatter. A `warning:` line says why, with the fix; the commands already print every `warning:` line |
| `scripts/quality-evidence.sh` (naming-glossary) | `not covered — no glossary was read: <why, with the fix>`, as it was for a missing key |
| `scripts/scout-misses.sh` (`AG_REF_IS_METADATA`) | Its `--ref` is the metadata branch itself, so that tree is still read first, then the admin tip. A task found in neither leaves the budget not checked, as before |
| `scripts/scout-graph-check.sh` | Unchanged: it calls `mb_config_count` on a config file it is handed, never `mb_name` |

- **D3. Mutants.** `tests/mutants/metadata-branch-origin-head.tsv` breaks each rule above; the
  tests that must go red are `tests/scripts/step-dropped.test.sh`,
  `tests/scripts/task-model.test.sh`, `tests/scripts/commit-guard.test.sh`,
  `tests/scripts/quality-evidence-naming.test.sh` and `tests/scripts/lib/metadata-branch.test.sh`.

Further calls, not on the list above:

- **My call; flagged.** With no name, `ag_approved_field` does not read the `sparkle/admin`
  tip on its own either. It exits 2, which `workers-dispatched`, `step-dropped.sh` and `task-model.sh` treat as
  above. The metadata branch is read before the admin tip so that a merged re-scout wins over an
  older graph still on the admin branch; reading only the admin tip would let that older graph
  answer. The one exception is `scout-misses.sh`, whose `--ref` is the metadata branch: it was
  read first, so the order still holds.
- **My call; flagged.** `workers-dispatched` does not refuse the commit just because `origin/HEAD` is missing. It
  excuses nothing, so a phase that dispatched all four workers still passes. Refusing would block
  a correct commit; demanding all four is the same answer a task with no graph entry gets.
- **My call; flagged.** The test helper `set_origin_head` (`tests/lib/assert.sh`) points
  `refs/remotes/origin/HEAD` at a local branch, not at a `refs/remotes/origin/<branch>` copy, so
  a fixture's later commits on that branch are seen without a fetch. `mb_name` resolves both
  to a commit id the same way; `tests/scripts/lib/metadata-branch.test.sh` covers the real
  clone's shape too.
- **My call; flagged.** `mb_commit` still prefers `origin/<name>` and falls back to a local
  `<name>`. A local branch with the metadata branch's name is not something a task commit
  writes, so it is left as it is.

Not fixed here:

- **The same hole, another key.** `scripts/scout-graph-check.sh` `budget` reads the context budget
  from the working tree's `sparkle-config.md`, so a task branch could raise its own budget the
  same way. It is a different key and a different reader, so it is a ROADMAP.md item of its own.
  Fixed in § Scout's context budget comes from origin/HEAD.
- **CI.** `actions/checkout` may not set `origin/HEAD` on a runner. None of these scripts runs in
  CI today; if one does, it fails closed as above until the job runs
  `git remote set-head origin --auto`. The verdict step in the generated CI (§ The verdict in the generated CI) does not need
  it: `quality-profile.sh` is handed the metadata branch's name and never calls `mb_name`.

## The verdict in the generated CI (2026-11-06)

The roadmap item asked for the step of § The sparkle verdict, D4 in the workflow `scripts/quality-ci.sh` writes: the
pull request's task file as `--task`, a full fetch with the metadata branch, and a `--check`
rule for the step. It needed one decision first, and it ran into a question nothing on record
settles. **Built (19.8.0):** the decision, what a project with nothing measured sees. **Not
built:** the step. The generated workflow has no way to reach Sparkle's scripts on a runner
(below), so the item stays open in ROADMAP.md, narrowed to that.

Decided 2026-11-06 (Marc):

- **D1. Nothing measured yet: the verdict is not applied.** When neither the metadata branch nor
  the `--task` file holds an evidence line, `quality-profile.sh --verdict` exits 0, prints no
  `FAIL` line, and closes with `quality-profile: nothing measured yet — verdict not applied`.
  Once anything is measured it fails exactly as § The sparkle verdict designs. No new setting. *Why:* every
  enforced dimension is hollow until a task records a reading, so without this rule the step
  would fail every pull request of a project from the day the workflow lands until its first
  Sparkle task is closed (§ The sparkle verdict, D4).

Further calls:

- **My call; flagged.** "An evidence line" is any line, whatever its result: `pass`, `fail`,
  `skipped`, `not covered` or `pending`. A line of any kind means the project's quality steps
  have run, and from then on the rules of § The sparkle profile, first part decide (a `not covered` line is a miss, a `skipped` one
  is passed over). Counting only `pass` and `fail` would let a project whose every line reads
  `not covered` pass for ever, which is what the verdict exists to catch.
- **My call; flagged.** The two exit-0 cases stay apart, each with its own closing line.
  *Nothing was counted* (§ The sparkle verdict): the project has evidence lines, the verdict looked at every
  chosen dimension, and none is enforced and applies (each is advise, or did not apply lately).
  *Nothing measured yet* (this section): there is no evidence line at all, so the verdict does
  not look at the dimensions, even enforced ones, and even one hollow by design (a nightly
  cadence, human-attested). The check comes before any `FAIL` line is printed, so the output is
  that one line.
- **My call; flagged.** A topology that fails its check, or a malformed evidence line, still
  exits 1 before the verdict is reached (§ The sparkle verdict, D1). The rule only applies to evidence that passes.
- **Tested in a real repo**, the same fixture as the one in § The sparkle verdict: `tests/scripts/quality-profile.test.sh`'s further verdict cases (an empty branch; task files with no lines, under an enforced nightly dimension; a
  `--task` file's line counts; a `skipped` line counts). `tests/mutants/quality-verdict.tsv`
  breaks each.

**Where Sparkle's scripts come from on the runner (decided 2026-11-06, Marc: A).** The generated workflow runs only the
project's own commands (§ The generated CI, first part) and names no Sparkle file. The step of § The sparkle verdict, D4 calls `bash
<sparkle>/scripts/quality-profile.sh`, and nothing puts Sparkle there. Claude Code installs the
plugin on the developer's machine, not in CI; the installed copy is a folder named by version,
not a git checkout; the plugin's repository is private; and it has no git tags. Nor is the
script one file: it reads `scripts/quality-topology-check.sh`, `scripts/quality-evidence.sh`, the
awk parsers in `scripts/lib/`, `context/quality-registry.yaml` and
`context/canonical-taxonomy.md`. The options:

- **A. Check Sparkle out in the job,** pinned. A second `actions/checkout` step with
  `repository`, `ref` and `path`. The default token "is scoped to the current repository", so a
  private repository needs a personal access token passed as `token`
  ([actions/checkout](https://github.com/actions/checkout)): every project would store a secret
  that can read Sparkle's repository. The pin is the version `quality-ci.sh` ran at, so each
  release needs a tag, and `--check` gains a rule for a pin older than the installed plugin.
- **B. Copy the scripts into the project.** The generator writes the files the verdict reads
  under a project folder, checked in with the workflow, and a header hash lets `--check` see a
  stale copy. No secret and no network, but a second copy of Sparkle's code in every project,
  and a distribution mechanism of its own.
- **C. Make the repository public,** then A needs no token. A product decision, not this item's.
- **D. Leave the step out.** D4's snippet stays the way to run the verdict from a project's own
  workflow. The item closes without the step.

Recommendation: A. It is the shape ROADMAP.md already plans for Wave 3b item 1b ("Sparkle at the
pinned version on the runner"), so both items would share one answer, and it keeps one copy of
the code. Its cost is the secret, which C removes. Until this is settled, nothing here changes
the generated file, `--check` (its file checks) or `/sparkle:doctor`'s `generated-ci` check.

Decided 2026-11-06 (Marc): **A**, a pinned second checkout with a token, which also answers
Wave 3b item 1b. The step itself is a separate ROADMAP item.

## Licence compliance, read from the SBOM (2026-11-06)

*Update, 2026-11-10: Wave 3b item 1b is built (§ Scheduled readings get a home), but `--propose` still recommends only per-phase dimensions. A nightly or weekly one is still listed as not yet checkable.*

ROADMAP.md Phase 87 Wave 3a's item "Readings per phase" bundled three checkers. Marc split it
into three PRs on 2026-11-06; this is the first, the licence allow-list scan for
`licence-compliance` (family protects-people-and-data). Until now the registry gave it no
checker, so a project could only leave it off.

Decided 2026-11-06 (Marc):

- **D1. A Tier 0 script reads licence ids from a CycloneDX JSON SBOM.** `scripts/licence-scan.sh`
  reads every entry of `components`, nested ones included, and not `metadata.component`, the
  project itself. A component's `licenses` is either "a list of SPDX licenses and/or named
  licenses" or "a tuple of exactly one SPDX License Expression"
  ([CycloneDX 1.6 JSON](https://cyclonedx.org/docs/1.6/json/), `components[].licenses`), and
  nested components are those "included in the parent component" (the same page). The SBOM is
  built by `build-verifier-agent` at build's verifier (a new check, the SBOM check) with the tool
  `context/licence-sbom-tools.md`'s table already names per ecosystem, and written to
  `.sparkle/.local/licence/sbom.cdx.json`, gitignored. The table is not copied: the verifier is
  pointed at it, and the script reads its first two columns. *Why:* one canonical source
  (`docs/guiding-principles.md § Context Economy`), and the reading is a number no model wrote.
- **D2. The allow-list is licence-compliance's `standard:` in `quality.md`.**
  `standard: "allow-list: MIT, Apache-2.0"`. `scripts/quality-topology-check.sh` checks it (new
  `allow-list`) when the dimension is enforce or advise: each entry has SPDX's idstring shape (letters,
  digits, `-` and `.`, SPDX 2.3.1 Annex D.1,
  [spec](https://spdx.github.io/spdx-spec/v2.3.1/SPDX-license-expressions/)), and the list names
  at least one. The scan reads it through the check's new `--standard <id>`, so the file's
  value and the registry's default are merged in one place, as `--effective` merges modes.
- **D3. Per phase, only when a dependency file changed.** The registry's cadence becomes
  `per-phase`. The scan runs when the phase changed (since HEAD, tracked or untracked) a
  manifest or lockfile named in licence-sbom-tools.md's table; otherwise the line reads
  `skipped — no dependency change`.
- **D4. No licence data is a violation.** The Protects people and data family fails closed (§ When applies_when misfires). A per-package exception
  clears it.
- **D5. The reading is a count of violations against 0** (`unit: count`, `threshold: "0"`,
  `direction: lower`). `scripts/quality-evidence.sh` runs the scan itself and records its count,
  as it runs `glossary-lint.sh` for naming-glossary (§ Naming-glossary is read from the script). No SBOM, an SBOM older than a changed
  dependency file, no jq, or no usable allow-list reads `not covered — <why>`, never a pass. The
  registry lists the script as the checker, so quality-topology-check's `enforce` check now allows `enforce`. The default mode stays
  `off`: an unmodified project gets no new line and no SBOM step.
- **D6. Mutants.** `tests/mutants/licence-scan.tsv` breaks each rule; the test that must go red
  is `tests/scripts/licence-scan.test.sh`.

Further calls, not on the list above:

- **My call; flagged.** Exceptions live in the same standard field, after the ids, one clause
  each: `allow-list: MIT, Apache-2.0; except left-pad@1.3.0 — vendored, MIT text in the repo`.
  `<package>` is matched exactly against the component's `name`, `group/name`, `name@version` or
  `group/name@version`, so `@acme/kit` covers every version and `@acme/kit@3.1.0` one. The reason
  is required. quality-topology-check's `allow-list` check refuses a clause that is not this shape.
- **My call; flagged.** SPDX expressions: `A OR B` passes when either side does, `A AND B` only
  when both do, AND binds tighter than OR and parentheses group (Annex D.4.5). `A WITH E` passes
  when the allow-list holds `A WITH E` or `A`, since an exception only adds permissions. Ids
  match case-insensitively (D.2); operators are upper case only, as D.2 says they "should be
  matched in a case-sensitive manner", so `MIT or X` does not parse and is a violation. `+` is
  part of the id: `GPL-2.0+` is allowed only when listed.
- **My call; flagged.** Several entries in one component's list must all be allowed: CycloneDX
  does not say whether two entries mean "both" or "either", and `AND` is the reading that fails
  closed. A licence given only by `name` passes when the name is itself an allowed id (`MIT`), and
  is a violation otherwise. An entry with no id, name or expression is no licence data.
- **My call; flagged.** `NOASSERTION` and `NONE` are refused in the allow-list. Allowing them
  would turn D4's fail-closed rule off for every package at once; an exception per package is
  the way to accept an unknown licence.
- **My call; flagged.** The dependency files are the table's Manifest column plus a new
  Lockfiles column (`package-lock.json`, `npm-shrinkwrap.json`, `yarn.lock`, `pnpm-lock.yaml`,
  `poetry.lock`, `uv.lock`, `pdm.lock`, `go.sum`, `Cargo.lock`, `gradle.lockfile`,
  `Gemfile.lock`, `composer.lock`), matched by file name anywhere in the repo, so a manifest in
  a subfolder counts. The table is the one list; `scripts/lib/licence.sh` reads it, and refuses a
  table whose `| Manifest | Lockfiles |` header is gone rather than reading an empty list.
- **My call; flagged.** Freshness is file times: an SBOM older than any changed dependency file
  reads `not covered`. The verifier does not delete an old SBOM when its tool fails; the time
  check catches it. An SBOM that lists no components also reads `not covered`, since an empty
  list after a dependency change is more likely a tool that read nothing than a project with no
  dependencies.
- **My call; flagged.** Scout dropping the verifier does not skip the line. With no SBOM it reads
  `not covered`, which is true and fails closed; a dropped step is already shown to the human.
- **My call; flagged.** The verifier asks the script whether an SBOM is needed
  (`licence-scan.sh --needs-sbom`) instead of deciding from the topology itself, so a project
  with licence-compliance off never runs an SBOM tool. It is given the materialized `quality.md`
  as it is given the spec config.
- **My call; flagged.** jq parses the SBOM. The hooks already depend on it; JSON in awk would be
  a parser of our own to get wrong.

### Ignite recommends what can be checked (decided 2026-11-06)

Before this, `--propose` offered only a dimension that applied to a surface ignite detected, so
a dimension that applies to every project and is off by default was never offered, even with a
checker. Decided 2026-11-06 (Marc), in the same PR:

- **R1. The rule.** `--propose` recommends every dimension that is off by default, has a
  checker, a target (a `unit`) and a `per-phase` cadence, and fits the project: its `applies_when`
  is `always`, or names a detected surface.
  Each is proposed as `enforce`, under a one-line comment saying why it fits. One that fits with
  no checker, no target or a CI cadence is listed as "not yet checkable". A covered dimension stays out (§ The baseline). A dimension
  on by default, enforce or advise, is not proposed again. Nothing is written without the human's
  yes (`context/ignite/quality-topology.md`). Today that is licence-compliance (with
  `dependencies`).
- **R2. licence-compliance's proposal carries an empty allow-list to fill**, and quality-topology-check's `allow-list` check refuses
  the empty list under enforce or advise, so a yes that leaves it blank is caught.

Further calls:

- **My call; flagged.** The precondition is a new surface value, `dependencies` ("the project
  declares third-party dependencies in a manifest licence-sbom-tools.md's table names"), and
  licence-compliance's `applies_when` becomes `[dependencies]`. Ignite detects it from the
  probe's `manifest:` lines, as it detects the other surfaces. Of the three shapes, a registry
  field would have needed a new field and its own vocabulary, a per-id rule in the script would
  be a special case the next checker repeats, and a `--manifests` flag would serve one dimension.
  A surface is one closed-set value, and a dependency audit (supply-chain) can name the same
  surface when it gets a checker.
- **My call; flagged.** The empty allow-list is the registry's `default_standard`,
  `"allow-list:"`, so `--propose` prints it like any other default standard, and an entry that
  names no standard falls back to it and fails quality-topology-check's `allow-list` check the same way. The only line specific to it
  is the comment asking the human to fill it in.
- **My call; flagged.** `--propose ""` (no surface) is now legal and still recommends the
  `always` dimensions; ignite calls it that way when it detects no surface. `--covered` alone,
  with no `--propose`, still prints only the covered list.
- **My call; flagged (coordinator, 2026-11-06).** "Can be checked" needs a target too, not only
  a checker. technique-breadth has a checker but no unit, so the evidence script has no per-phase
  reading for it (§ Evidence lines): enforced, its line would read `not covered`, the profile would count it
  hollow, and `--verdict` would fail every project that said yes to the recommendation. It is
  listed as not yet checkable instead, and joins the recommendations when it gets a unit. The not yet
  checkable list is long (every `always` dimension with no checker), which is the true state.
- **My call; flagged (coordinator, 2026-11-06).** It needs a `per-phase` cadence too. Only a
  per-phase dimension gets a reading today: `quality-evidence.sh` writes one line per phase, and
  a CI-cadence reading waits for Wave 3b item 1b. accessibility (`per-pr`, the e2e walker) has
  a checker and a target but no row in the evidence script, so its line always reads `not
  covered`, and enforced it would fail the verdict the same way. It is listed as not yet
  checkable, and joins the recommendations when 1b records CI readings.

## The standards report check (2026-11-06)

This is the second part of § The standards report is kept. The hook keeps the standards agent's report; this section is the script that
reads it. `scripts/standards-report-check.sh <worktree> <slug> [<ref>]` finds the last
build-standards-agent dispatch of the phase in the dispatch log (as `lenses-delivered` finds it, through
`scripts/lib/lens-block.sh`, which gains `lens_last_report` for its `report=` field), reads
`<git common dir>/sparkle-reports/<slug>/<id>.md`, and holds the rules of § The standards report is kept. Three places run it:

- **Build's standards check, when the agent returns**, before the session reads the verdict. Exit 1: one
  re-dispatch of the standards agent with the failure lines pasted in, the check again, and on a
  second exit 1 the session stops and shows the human. The re-dispatch is not a fix iteration:
  no code changed, so the `ceiling` check does not count it.
- **The no-spec path**, at the same point, wherever `workers-dispatched` owes the standards agent.
- **`scripts/commit-guard.sh` `report-agrees`**, on the phase commit, wherever `lenses-delivered` runs (`workers-dispatched` owes the standards
  agent and a standards dispatch is logged in the phase). With no standards dispatch `report-agrees` adds
  nothing: `workers-dispatched` already refuses. Each failure line becomes a `report-agrees:` line.

The rules, each a failure line of its own:

| Rule | What fails |
|---|---|
| `readable` | No standards dispatch in the phase, no `report=` on it, no report file or an empty one, the loader unable to give the modes, a carried lens with no mode, or `glossary-lint.sh` unable to count. Fails closed |
| `parse` | No `Lens results:` line, more than one, a line that is not `{key: value, ...}`, a key given twice, or a value that is not `pass`, `blocking-<N>`, a whole number or `n/a` |
| `heading` | A line starting `### ` whose first word is Blocker, Major or Minor, in any case, that does not match the strict regex of § The standards report is kept |
| `tag` | A finding tagged with a lens the dispatch did not carry; `agent-rules` and `other` are allowed |
| `keys` | A carried lens with no key, or a key for no carried lens |
| `enforce` | `pass` with a Blocker under the lens, `blocking-<N>` with a different number of Blockers, or a count |
| `advise` | A Blocker under an advise lens, or a value other than its number of findings, of any severity |
| `count` | readability-complexity, code-smells, process-integrity or naming-glossary giving anything but its number of findings, in either mode; observability's or naming-glossary's `n/a` over a finding of its own |
| `naming` | The lint finds more RENAMEs than there are naming-glossary findings, or the agent answered `n/a` where the metadata branch has a glossary |
| `reads` | A file of the phase that can be read as text (not under `.sparkle/`, not deleted, not binary) that the agent did not open with its Read tool. The hook lists the agent's Reads from its own transcript when it stops and files the list beside the report; a Grep, a Glob or a shell command does not count, and a missing list fails closed |

Calls, not settled by § The standards report is kept:

- **My call; flagged.** "Loaded" is what the dispatch carried: the lens ids in the log's
  `lenses=` field, which the hook re-hashed from the prompt that was sent. A lens's **mode** is
  not in the log. The hook saw the loader's `load` lines in the prompt but records only ids and
  hashes, so the check recomputes the modes with `scripts/quality-lenses.sh`, run from the
  worktree as `lenses-delivered` runs it. A mode is the effective topology's, so the files make no difference to
  it. The other way was a mode field in the hook's record. That would change a log format three
  readers parse, to carry a value the loader gives again for the cost of one run. A carried lens
  the loader now lists as off or `n/a`, or not at all, has no mode to be judged by and fails
  closed (standards-report-check's `readable` check): the topology changed after the dispatch, so dispatching again is the fix.
- **My call; flagged.** `report-agrees` runs the loader a second time (`lenses-delivered` runs it once). The check is one
  script that both the session and the guard call; passing `lenses-delivered`'s output in would give it a second
  input form for the guard alone. The cost is a few seconds per commit.
- **My call; flagged.** The free-text summary is not read. The live run's report says "Major
  Changes: 1" over two Major headings, and the check passes it once its `Lens results:` value is
  fixed. § The standards report is kept made the headings the record so that no second list could drift from it; checking
  the summary would make the prose a second record. Its counts are for the human.
- **My call; flagged.** `blocking-0` is refused (standards-report-check's `parse` check). § The standards report is kept says `pass` means none, so a zero
  count of Blockers has one spelling. The live run wrote `blocking-0 -> pass (1 Major finding)`;
  standards-report-check's `parse` check names the value as given.
- **My call; flagged.** A count lens under `enforce` may carry Blockers (only advise forbids
  them, standards-report-check's `advise` check). The lens files say readability-complexity, code-smells and process-integrity never
  raise one, but § The standards report is kept does not make that a rule, and naming-glossary's RENAMEs are Blockers when
  its mode is `enforce` (§ One setting for naming).
- **My call; flagged.** A severity word is detected case-insensitively, after any leading `*` or
  `_`, so `### **Minor** · …` and `### major · …` fail standards-report-check's `heading` check rather than vanish from the count. A
  `### ` heading whose first word is not a severity word (`### Security Review`) is not a
  finding. Code fences are not skipped: the report format has none around a finding heading.
- **The known gap in § Naming-glossary is read from the script, closed (standards-report-check's `naming` check).** Under `enforce`, whether a RENAME blocks relied on the agent
  running the naming lens's glossary check. Now the check runs `glossary-lint.sh` itself, the way
  `quality-evidence.sh` does (the glossary from the metadata branch named in `origin/HEAD`'s
  `sparkle-config.md`, § The metadata branch's name comes from origin/HEAD, the phase's files less `.sparkle/` and files that are gone), and fails a
  report with fewer naming-glossary findings than RENAMEs, or with `n/a` where a glossary exists.
  An agent that skipped the glossary check is sent back, then escalated. **My call; flagged.** standards-report-check's `naming` check checks
  that the RENAMEs are filed, not their severity. Their severity follows the lens's own rule,
  its mode (§ One setting for naming), so the check does not read it. An `off` mode never loads the lens, so standards-report-check's `naming` check
  never sees it; a `glossary_enforcement` key left in an old config is not read (it was, until
  § One setting for naming landed).
- **My call; flagged.** With no name for the metadata branch (no `origin/HEAD`, or no
  `metadata_branch` there, § The metadata branch's name comes from origin/HEAD), or one that does not resolve, standards-report-check's `naming` check does not run and `n/a` stands: no glossary can be read, which is the lens's own reason for `n/a`. A lint
  that cannot count (exit 2, or an exit code that contradicts its count) fails closed (standards-report-check's `readable` check).
- **My call; flagged.** The lint reads the files from the worktree, as `quality-evidence.sh`
  does. With a `<ref>`, the files are that commit's, and `clean-tree` has already refused a tree that
  differs from it, so the worktree holds the commit's content.
- **My call; flagged.** `tests/quality/default-gates.tsv` pins the check as a process-integrity
  gate: invoked at the standards check, named on the no-spec page and in `commit-guard.sh`. It checks that a
  step ran as recorded, which is that dimension's question.

**The live run.** The report from the live auto-mode probe, 2026-11-06, plugin 19.7.0, is
`tests/fixtures/standards-report/step0-live-2026-11-06.md`. The check fails it on one line,
`structure_drift: blocking-0 -> pass (1 Major finding)`, and on nothing else.
`tests/mutants/standards-report-check.tsv` breaks each rule and `report-agrees`'s wiring;
`tests/scripts/standards-report-check.test.sh` and `tests/scripts/commit-guard.test.sh` are the
tests that must go red.

## Structure readings per phase (2026-11-06)

ROADMAP.md Phase 87 Wave 3a's "Readings per phase" asked for complexity and file size per phase
from `scripts/structure-scan.sh`, which only measured the whole repo, for the futures ledger, and
never per phase. Meanwhile readability-complexity's evidence line copied the standards agent's
own count of its findings, a number a model wrote: the problem § Naming-glossary is read from the script fixed for naming-glossary.
This section does the same for readability-complexity, with the scanner as the script.

Decided 2026-11-06 (Marc):

- **D1. It feeds readability-complexity, by script.** `scripts/quality-evidence.sh` runs
  `structure-scan.sh --per-file HEAD` itself over the phase's changed files and records its
  `COUNTED_FILES`. The agent's `readability_complexity` count is no longer the reading: the copy
  is gone from build's standards check's ledger note, the Sparkle-files update's block, the no-spec block and the task
  template, and the evidence script no longer reads the field (an old ledger that still has it is
  not refused). The lens still reviews, and its findings stay in the agent's report for the
  human. The registry lists the script beside the lens. *Why:* the rule of § Naming-glossary is read from the script, the evidence line
  holds a number no model wrote; and the scanner already measured these two things.
- **D2. What counts.** Among the phase's changed files, a file counts when the phase took it over
  the line limit, or it was already over and the phase made it longer, comparing its line count
  at HEAD with the working tree. The same rule, on its own, for import fan-out against its limit.
  Touching an old big file without growing it does not count. *Why:* the reading is what this
  phase did to the structure, not what it inherited; the repo-wide trend stays the futures
  ledger's job.
- **D3. Lines and imports only.** What `structure-scan.sh` already measures: a file's length, and
  its import lines by its `IMPORT_RE`. No new tool, and no function-level complexity. The limits
  come from one place, the scanner: `--source-line-limit` (default 500) and `IMPORT_LIMIT`.
  The evidence script passes neither, so its reading uses the defaults. The per-file measuring is
  the scanner's own awk pass (`measure_files`), shared by both modes, not a copy. *Why:* the context-economy lens,
  one canonical source; and the scanner's definitions are already pinned by its tests.
- **D4. The scanner's `HEALTH` and `PENALTIES` lines are untouched.** Removing that composite is a
  separate, later PR.
  *Removed in 19.16.0:* the scanner prints neither line, the ledger has no `Health` column and no
  health-slide threshold, and it knows a scan output by its `SCAN_DATE=` line.
- **D5. readability-complexity stays `advise` by default.** An advise line never blocks, so
  `tests/quality/default-gates.tsv` has no row for it and does not change.

The missing cases follow § Naming-glossary is read from the script, D2. `skipped — no changed source file to measure (tests, docs and
.sparkle/ files are not measured)` when the scanner measured nothing. `not covered — <why>` when
it could not run (exit 2, or no count in its output) or its exit code disagrees with its count.
None of them refuses the write. Scout dropping the standards step does not skip it. The line:
`readability-complexity | advise | scripts/structure-scan.sh | 1 | 0 | fail`.

Further calls, not on the list above:

- **My call; flagged.** The import limit is 15, now a constant, `IMPORT_LIMIT`, at the top of
  `structure-scan.sh`. It is the number the health score already used as the point where its
  import penalty starts, and that penalty now reads the constant, so `HEALTH` and `PENALTIES`
  print exactly what they printed before. There is no flag to change it, because nothing would
  pass one: the evidence script passes no `--source-line-limit` either.
- **My call; flagged.** The reading counts files, not findings: a file over both limits counts
  once. Marc's words were "a file counts when"; and adding a line count to an import count would
  be a small composite. The scanner's `FILE=` line says which limit, or both, made it count.
- **My call; flagged.** Over means above the limit, as `LARGE_FILES` and the import penalty
  already count it: 500 lines is not over, 501 is. A file new since HEAD is measured as 0 lines and
  0 imports there, so a new file over a limit counts.
- **My call; flagged.** Only what the scanner calls source and not a test is measured, its
  existing `is_source` and `is_test`: the rule its repo-wide size and import numbers already use.
  A long test file or a long doc does not count.
- **My call; flagged.** The files are the ones in § Naming-glossary is read from the script: changed since HEAD, tracked or untracked, less
  `.sparkle/` and files deleted since HEAD. That list is now one function, `phase_kept`, which the
  naming and structure readings both use. The scanner also skips a path that is not on disk.
- **My call; flagged.** `--per-file` exits 1 when a file counts, which the repo-wide mode never
  does, so the evidence script can check the exit code against `COUNTED_FILES`, as § Naming-glossary is read from the script checks
  the lint's. It is a reading, not a gate, and nothing else runs it. It refuses `--touched`
  beside it, and a path without `--per-file` is still an unexpected argument.
- **My call; flagged.** The registry entry's `evidence` moves from `agent-lens` to `tier0`, as
  naming-glossary's is, because the reading is now the script's.
- **My call; flagged.** The agent's `Lens results:` line still gives `readability_complexity:
  <N>`. § The standards report is kept wants one key per lens the prompt carried, and the second part's check compares it
  with the findings. `agents/build-standards-agent.md` does not change.
- **Tested** in real repos: `tests/scripts/structure-scan.test.sh` (the `--per-file` cases) and
  `tests/scripts/quality-evidence-structure.test.sh`. `tests/mutants/structure-readings.tsv`

## Sparkle on the CI runner, and the verdict step (2026-11-06)

The roadmap item asked for the step of § The sparkle verdict, D4 in the workflow `scripts/quality-ci.sh` writes: the
pull request's task file as `--task`, a full fetch with the metadata branch, and a `--check`
rule for the step. The first attempt (§ The verdict in the generated CI) found what stopped it: nothing puts Sparkle's scripts
on a runner. The plugin's repository is private and had no tags, the installed copy is a folder
named by version rather than a git checkout, and `quality-profile.sh` needs several sibling
files. § The verdict in the generated CI laid out four ways to get them there. **Built (19.15.0):** the step, the way to reach
Sparkle, the release tags, and two `--check` rules.

Decided 2026-11-06 (Marc):

- **D1. A pinned second checkout and a token** (option A). of § The verdict in the generated CI The generated workflow checks
  `marc-gardiner/sparkle` out a second time with `actions/checkout`'s `repository`, `ref` and
  `path` inputs, `ref` being the release tag of the Sparkle that generated the file. The default
  token "is scoped to the current repository, so if you want to checkout a different repository
  that is private" the step needs a personal access token as `token`
  ([actions/checkout](https://github.com/actions/checkout)); GitHub's own page says the same of
  `GITHUB_TOKEN`: "The token's permissions are limited to the repository that contains your
  workflow" ([GITHUB_TOKEN](https://docs.github.com/en/actions/concepts/security/github_token)).
  So the token comes from a repository secret. *Why:* one copy of Sparkle's code, at a version a
  reader can name, and the same answer Wave 3b item 1b needs (D3).
- **D2. Every release gets a git tag, and a stale pin fails `--check`.** A file generated by
  Sparkle 19.8.0 pins `v19.8.0`; once the project runs a later Sparkle, `--check` says so (quality-ci's `pin` check),
  and `/sparkle:doctor` `generated-ci` with it.
- **D3. This is also Wave 3b item 1b's answer** to "Sparkle at the pinned version on the
  runner". 1b stays deferred (§ The generated CI, first part); when it reopens, its jobs check Sparkle out the same way.

The job the file gains, beside `project-checks` (from a project whose metadata branch is `main`):

```yaml
  sparkle-verdict:
    name: Sparkle verdict (does the project sparkle?)
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - name: Check the SPARKLE_TOKEN secret
        env:
          SPARKLE_TOKEN: ${{ secrets.SPARKLE_TOKEN }}
        run: |
          if [ -z "$SPARKLE_TOKEN" ]; then
            echo "The SPARKLE_TOKEN repository secret is not set, ..." >&2
            exit 1
          fi
      - name: Sparkle at v19.8.0
        uses: actions/checkout@v4
        with:
          repository: marc-gardiner/sparkle
          ref: v19.8.0
          path: .sparkle-plugin
          token: ${{ secrets.SPARKLE_TOKEN }}
          persist-credentials: false
      - name: verdict
        env:
          BASE_REF: ${{ github.base_ref }}
        run: bash .sparkle-plugin/scripts/quality-ci-verdict.sh --ref main --base "$BASE_REF"
```

`--check` gains two rules. **`verdict`:** the job is there, its project checkout has
`fetch-depth: 0`, it checks the secret before using it, it checks Sparkle out from
`marc-gardiner/sparkle` with the secret as its token, and it runs the verdict on the metadata
branch `.sparkle/sparkle-config.md` names today. **`pin`:** its `ref:` is `v<this Sparkle's
version>`. quality-ci's `edited` check already fails a hand edit; these two catch what keeps a valid body hash: a file
an older Sparkle wrote (no job, or an older pin), and a metadata branch renamed since.

Further calls:

- **My call; flagged.** The tag is `v<plugin.json version>`, and nobody makes it by hand:
  `.github/workflows/release-tag.yml` runs `.github/scripts/release-tag.sh` on every push to
  main, which pushes `v<version>` at HEAD when origin has no such tag. A version already tagged
  is left alone, so the tag marks the first commit on main that carried the version, and a later
  docs change that does not bump it moves nothing. A tag is never moved or deleted. Pushing a tag
  writes the repository's contents, whose permission row reads "Work with the contents of the
  repository … `contents: write` allows the action to create a release"
  ([workflow syntax, `permissions`](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#permissions)),
  so that workflow alone asks for `contents: write`. The tag starts no other workflow, because
  "events triggered by the `GITHUB_TOKEN` will not create a new workflow run"
  ([GITHUB_TOKEN](https://docs.github.com/en/actions/concepts/security/github_token)), and none
  listens for tags anyway. The tag is lightweight: an annotated one needs a tagger identity on the
  runner and tells a pinning project nothing more.
- **My call; flagged.** The secret is `SPARKLE_TOKEN`: a fine-grained personal access token,
  repository access "Only select repositories" with `marc-gardiner/sparkle`, and the `contents`
  repository permission at `read`
  ([managing your personal access tokens](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens)).
  It is stored with `gh secret set SPARKLE_TOKEN`
  ([using secrets](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets)).
  The same page lists, among fine-grained tokens' limitations, "Using fine-grained personal access
  token to contribute to repositories where the user is an outside or repository collaborator": a
  project owned by someone who only collaborates on `marc-gardiner/sparkle` needs a classic token
  with the `repo` scope, which reaches every repository that person can. Marc owns the
  repository, so it does not arise yet; making the repository public (option C) of § The verdict in the generated CI is what
  removes the secret altogether.
- **My call; flagged.** A missing secret fails the job, by name. "If a secret has not been set,
  the return value of an expression referencing the secret" is an empty string
  ([using secrets](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets)),
  so a step before Sparkle's checkout tests it and exits 1 with a message naming `SPARKLE_TOKEN`,
  the token it needs and `gh secret set`. A verdict that cannot run is not a pass. The test sits in
  its own `run:` step because "Secrets cannot be directly referenced in `if:` conditionals" (same
  page). A pull request from a fork fails the same way: "With the exception of `GITHUB_TOKEN`,
  secrets are not passed to the runner" for a fork's workflow (same page), and the message says so.
- **My call; flagged.** The secret is checked out with `persist-credentials: false`. By default
  the action configures "the token or SSH key with the local git config"
  ([actions/checkout](https://github.com/actions/checkout)); the verdict only reads files, so the
  token does not need to outlive the checkout. Its folder, `.sparkle-plugin`, sits inside the
  project's checkout, because `path` is a "Relative path under $GITHUB_WORKSPACE" (same page). It
  is untracked there, and the verdict reads only git refs and `--task`.
- **My call; flagged.** Finding the task file is a script, `scripts/quality-ci-verdict.sh`, not
  shell written into the YAML. The runner has Sparkle checked out anyway, and a script can be
  tested in a real repository (`tests/scripts/quality-ci-verdict.test.sh`). It runs `git diff
  --name-only --no-renames --diff-filter=AM <base>...HEAD -- '.sparkle/tasks/*.md'`: the task files
  the pull request adds or changes against its base, never one the base gained since. One file is
  `--task`. None, or more than one, gives no `--task`, the verdict reads the metadata branch alone,
  and the names are printed. A renamed file counts as added (`--no-renames`); a deleted one does
  not count. The base is `github.base_ref`, "The `base_ref` or target branch of the pull request"
  ([contexts](https://docs.github.com/en/actions/reference/workflows-and-actions/contexts)),
  passed in an environment variable rather than written into the script text, since "Certain
  contexts should be treated as untrusted input" (same page). It is there because `fetch-depth:
  0` fetches "all history for all branches and tags"
  ([actions/checkout](https://github.com/actions/checkout)), which `quality-profile.sh` needs
  anyway (it refuses a shallow clone).
- **My call; flagged.** The metadata branch is read when the file is generated, from
  `.sparkle/sparkle-config.md` in the working tree, by `lib/metadata-branch.sh`'s
  `mb_config_key`, inside one function, `metadata_branch` in `scripts/quality-ci.sh`. The working
  tree, not HEAD: `/sparkle:ignite` generates the file before its init commit, and the generator
  reads `quality.md` from the working tree too. With no plain branch name there, both modes exit 2
  (doctor `generated-ci` reads that as "could not run", never a pass). It is written into the step as
  `--ref <branch>`, and quality-ci's `verdict` check compares it with the config each time.
- **My call; flagged.** On the runner both branches are resolved to commit ids with
  `mb_commit` (`origin/<branch>` first) before the profile runs. A `pull_request` run "checks out
  in detached HEAD mode" ([actions/checkout](https://github.com/actions/checkout)) with no local
  branch, so `--ref main` alone would not resolve. Nothing the step runs calls `mb_name`
  (`quality-profile.sh` does not, and `quality-evidence.sh --render` does not), so it never needs
  `origin/HEAD`, which the action's README does not say it sets; the step adds no `git remote
  set-head`.
- **My call; flagged.** The verdict is a second job, not more steps in `project-checks`. A pull
  request then shows "the project's checks" and "the sparkle verdict" as two results, a missing
  secret never hides a failing test, and quality-ci's `job` check reads `project-checks` as before.
- **My call; flagged.** `scripts/ci-parity.sh` skips the generated file's `sparkle-verdict` job. It
  is Sparkle's own step, which the verifier never runs, so listing it would put the same five lines in
  front of the human at every phase gate. A job of that name in a workflow the project wrote is
  still listed.
- **My call; flagged.** The job uses `actions/checkout@v4`, as § The generated CI, first part decided for `project-checks`.
  The action's README now shows a later major version in its examples; moving both jobs is one
  edit to the generator, left to its own change.
- **Vendor neutrality, declared.** The generated file was GitHub Actions only already (§ The generated CI, first part); this adds a
  GitHub-hosted private repository and a GitHub personal access token. That is a deliberate trade:
  the alternative, copying Sparkle's scripts into every project (option B), of § The verdict in the generated CI is a
  distribution mechanism of its own. The seam is `scripts/quality-ci.sh`'s `SPARKLE_REPO`, `SECRET`
  and `PLUGIN_DIR` and its `verdict_job`; `scripts/quality-ci-verdict.sh` is plain git and runs on
  any CI that has both checkouts.
- **Order.** Without the rule of § The verdict in the generated CI (nothing measured yet, the verdict is not applied), the job
  would fail every pull request of a project that has not yet closed a measured task, as § The sparkle verdict, D4
  warned. That rule shipped first, in 19.8.0, so such a project's job passes with the line
  `nothing measured yet — verdict not applied`.
- **Tested in a real repo**: `tests/scripts/quality-ci.test.sh` (the job, `verdict` and `pin`),
  `tests/scripts/quality-ci-verdict.test.sh` (a detached clone with no local branch, as a
  `pull_request` run has it), `tests/github/release-tag.test.sh` (a bare origin),
  `tests/scripts/ci-parity.test.sh` and `tests/context/ignite-ci.test.sh`.
  `tests/mutants/ci-verdict-step.tsv` breaks each rule.

**By hand, once (Marc).** Create the token and set the secret in each project that runs the
generated workflow. The release tags need nothing: the first push to main after this lands tags
its version. If that run fails or Actions is off, tag the release commit yourself:
`git push origin <commit>:refs/tags/v<version>`.

## Latency, read from a declared command (2026-11-06)

The last third of Wave 3a's "Readings per phase": the budget command § The NFR record's open decisions, D2 placed in the verifier
("backend Apdex is one more command `build-verifier-agent` runs in the verifier"). Until now
`latency` had a pinned standard, a unit (ratio) and a threshold (0.85), and no checker, so quality-topology-check's `enforce` check
refused `enforce` and its evidence line could only read `not covered`.

Decided 2026-11-06 (Marc):

- **D1. Latency only: backend Apdex.** No bundle-size budget. The registry's `latency` covers two
  surfaces, an API and a UI; this reads the `api` one. Core Web
  Vitals for a UI stay with Wave 4's last item, measured during `/sparkle:verify`'s walk (built, § Core Web Vitals, read from the browser walk).
  *Why:* one measure, with a pinned standard, that a script can compute from numbers alone.
- **D2. Declared in `.sparkle/technology.md`.** A new subsection, § Development Commands §
  Latency, beside the build and lint commands the verifier already takes from that file; the template
  carries it. The target T lives in latency's `standard:` in `quality.md`, as `T=<n>ms`
  (`standard: "Apdex T=300ms"`), and quality-topology-check's `apdex-target` check refuses an enforce or advise latency whose effective
  standard does not name it. *Why:* the command is how the project is run; the target is a
  quality choice, and quality choices live in the topology (§ Where acceptance criteria live).
- **D3. The command prints one response time in milliseconds per line.** The new Tier 0 script
  `scripts/latency-apdex.sh` scores them by the Apdex Technical Specification 1.1
  ([spec](https://www.apdex.org/wp-content/uploads/2020/09/ApdexTechnicalSpecificationV11_000.pdf),
  linked from [Wikipedia](https://en.wikipedia.org/wiki/Apdex), both read 2026-11-06). Its § 2.5:
  "Satisfied Zone = zero to T. Tolerating Zone = Greater than T to F. Frustrated Zone = Greater
  than F", and "The value of F is four times the value T". Its § 4.1: Apdex_T = (Satisfied count
  + Tolerating count / 2) / Total samples. So t ≤ T is satisfied, T < t ≤ 4T tolerating, t > 4T
  frustrated. The score is compared against the threshold, higher is better. A line that is not
  a number, no lines, a non-zero exit or the timeout is `not covered — <why>`, never a pass.
  *Why:* a number no model wrote, from a formula anyone can check.
- **D4. The command starts and stops its own service.** Sparkle only runs it, from the checkout
  root, with stdin closed, under a timeout. *Why:* Sparkle cannot know how any project starts;
  the project can.
- **D5. Run in the verifier, read in the Sparkle-files update.** The verifier runs the script after build and lint,
  report-only: its `latency:` line never changes the verdict, like `ci:` and `spec:`. The
  registry's `checker:` is `[scripts/latency-apdex.sh]`, so quality-topology-check's `enforce` check allows `enforce`; latency stays
  `off` by default, so an unmodified project runs nothing new.

Further calls, not on the list above:

- **My call; flagged.** The reading follows the pattern of § Naming-glossary is read from the script by its second route: the evidence
  script reads a result the verifier's run left on disk. The script, not the agent, writes the
  record, `<git common dir>/sparkle-reports/<slug>/latency.txt`, beside the reports kept by § The standards report is kept:
  the HEAD it ran on, T, and the raw samples. At the Sparkle-files update, `quality-evidence.sh` runs
  `latency-apdex.sh --read`, which recomputes the score from those samples, so the number on
  the evidence line is computed by a script both times and copied by no model. Running the
  command a second time at the Sparkle-files update would start the service twice for one reading. A record for
  another commit, or none, reads `not covered`. Known gap: a fix the standards-check or adversarial-check loop makes
  after the verifier is not re-measured; the record is still for the same HEAD.
- **My call; flagged.** Which phases are latency work, decided by the script from facts: an
  `api` answer from `scripts/api-surface.sh` runs the command. Otherwise a changed file whose
  name ends in `.html`, `.htm`, `.css`, `.scss`, `.sass`, `.less`, `.jsx`, `.tsx`, `.vue`,
  `.svelte` or `.astro` makes it a UI phase, which reads `skipped — a UI file changed
  (<file>) and no API surface did: a UI's latency is Core Web Vitals, measured in Wave 4`
  (**Marc's call, at the rebase:** it was `not covered`, which the profile counts as a miss, so
  two UI-only tasks made the last API reading stale and failed the verdict). A
  phase with neither reads `skipped — the phase touches no API surface and no UI file (...)`:
  latency is not a security dimension, so it fails open (§ When applies_when misfires). A phase with both gets the Apdex
  reading; its UI half is not on the line. No UI fact script exists yet; that list is the one
  rule here, printed with the file that matched it.
- **My call; flagged.** T is parsed as exactly one `T=<whole number>ms`, above 0, with no word
  character on either side, by `scripts/lib/apdex.sh`, which quality-topology-check's `apdex-target` check and the script share. The
  registry's default standard ("Apdex Technical Specification 1.1 (service, T=300ms); ...")
  reads 300, so `mode: enforce` alone works. Seconds (`T=0.3s`) are refused: the command prints
  milliseconds. The spec's § 3.3 asks for no more than two significant digits of T; that is not
  enforced, so `T=250ms` is allowed. The `apdex-target` check follows the licence branch's `allow-list` check.
- **My call; flagged.** The score is reported as § 5.1 says: two decimals, rounded half up
  (0.995 is 1.00), with T in seconds in brackets and § 5.2's asterisk under 100 samples:
  `latency: 0.92 [0.3]* Apdex, T=300ms, 40 sample(s): 35 satisfied, 3 tolerating, 2 frustrated`.
  The evidence line's measured value is the two-decimal score, and that is what is compared, so
  the line never reads `0.85 vs 0.85: fail`. The asterisk is shown, not counted: a small group
  still reads pass or fail.
- **My call; flagged.** The timeout is 300 seconds, set once in the script (`LATENCY_TIMEOUT`).
  `--timeout` exists for the tests; the verifier is told never to pass it. The command and the
  watchdog each run in a process group of their own, so a timeout stops the service the command
  started, not only the shell.
- **My call; flagged.** Exactly one command line in the § Latency block (comments, blank lines
  and a `[placeholder]` are not counted). Two lines read `not covered`: a project that needs
  several steps puts them in one script.
- **My call; flagged.** A dropped verifier step reads `skipped — verifier dropped: <reason>`, as
  the other verifier readings do.
- **My call; flagged.** `--propose` offers latency for an `api` surface only. Proposed for a UI
  alone, it would read `not covered` on every phase, and the verdict would fail on it (the same
  trap the licence branch names for technique-breadth). `quality-topology-check.sh --standard`
  is added here in the same shape as the licence branch's, so the two merge as one.
- **My call; flagged (at the rebase onto § Licence compliance, read from the SBOM).** The two `--standard`s did merge as one. Under
  the propose rule of § Licence compliance, read from the SBOM (a checker, a unit, a per-phase cadence) latency qualifies, so ignite
  recommends it, `enforce`, to every API project. Its reading needs a command in `technology.md`,
  which quality-topology-check's `apdex-target` check cannot see, so a yes with no command would read `not covered` on every API phase
  and fail the verdict. `context/ignite/quality-topology.md` now asks the human for the command
  with the yes, and leaves latency out when there is none, the way licence-compliance's empty
  allow-list is filled in before it is written.
- **Tests and mutants.** `tests/scripts/latency-apdex.test.sh`; `tests/mutants/latency-budget.tsv`
  breaks each rule above.

## Diff coverage per phase (2026-11-06)

*Update, 2026-11-10: flake detection, the other half, is built (§ Flake detection, nightly).*

The first half of Wave 3a's "Facts about the test run": coverage of the lines this phase wrote,
the same scoping `context/affected-test-selection.md` applies to choosing tests, not a global
percentage (the row of § Each testing technique, in or out: beside the verifier, a script, a Trust Ledger evidence line). Flake detection,
the other half, waits for Wave 3b item 1b.

Decided 2026-11-06 (Marc):

- **The source is the project's own coverage command.** `.sparkle/technology.md` § Development
  Commands § Coverage names it, in the same shape as the build and lint commands beside it, and
  it writes an LCOV tracefile or a Cobertura XML report. One new Tier 0 script,
  `scripts/diff-coverage.sh`, reads either format and intersects it with the phase's changed
  lines: the files `scripts/quality-evidence.sh`'s `phase_files` lists (§ Naming-glossary is read from the script), and in each, the
  added and modified lines. *Why:* every stack already has a coverage tool that writes one of
  the two formats; Sparkle reads, it does not instrument.
  The formats are the documented ones: LCOV's `SF:`, `DA:<line number>,<execution count>[,…]`
  and `end_of_record` records
  ([geninfo, tracefile format](https://github.com/linux-test-project/lcov/blob/master/docs/man/geninfo.rst));
  Cobertura's `<class filename>` holding `<line number hits>`, filenames relative to a `<source>`
  ([coverage-04.dtd](https://github.com/cobertura/web/blob/master/htdocs/xml/coverage-04.dtd);
  coverage.py writes it as `coverage.xml`, and may write bare filenames under a source
  directory, [coverage xml](https://coverage.readthedocs.io/en/latest/commands/cmd_xml.html)).
- **The reading is a ratio.** The share of the phase's changed *executable* lines (lines the
  report lists, a `DA` line or a `<line>` element) that a test ran (a count above zero). Unit
  `ratio`, default threshold `0.8`, direction higher; a project may override the threshold in
  `quality.md` like any other. No executable line changed is `skipped — no executable line
  changed`. No report, a report that does not parse, or a command that failed is `not covered —
  <why>`, never a pass. *Why:* a changed comment or blank line is not something a test can run;
  counting it would punish documentation.
- **The verifier runs the coverage command instead of the test command.** When `diff-coverage` is
  `enforce` or `advise`, the verifier's full-suite run is the coverage command, so its pass or
  fail is the test result: one run, not two. `agents/build-verifier-agent.md` and
  `context/build-steps/integration-verification.md` say so; the no-spec path follows the
  same page. *Why:* a second full run would double the slowest step for one number.
- **The evidence line is read by the script, as the one in § Naming-glossary is read from the script.** `scripts/quality-evidence.sh` reads
  the reading through `scripts/diff-coverage.sh` itself, so the number on the line is one no
  model wrote: `diff-coverage | enforce | scripts/diff-coverage.sh | 0.75 | 0.8 | fail`. The
  registry's `checker:` names the script. `diff-coverage` stays `off` by default
  (`tests/quality/default-gates.test.sh` is unchanged), and a project whose probe found a
  coverage config is still never proposed it (§ The baseline).
- **My call; flagged (at the rebase onto § Licence compliance, read from the SBOM).** Under the propose rule of § Licence compliance, read from the SBOM (a checker, a unit, a
  per-phase cadence) diff-coverage qualifies and applies to every project, so ignite recommends
  it, `enforce`, to every project without a coverage config. Its reading needs the coverage
  command and report path in `technology.md`, which no QT check can see, so a yes without them
  would read `not covered` on every phase and fail the verdict. `context/ignite/quality-topology.md`
  asks the human for both with the yes and leaves diff-coverage out without them, as § Latency, read from a declared command does
  for latency's command.
- **My call; flagged (same rebase).** The latency reading of § Latency, read from a declared command and this one each brought its own
  higher-is-better comparison and its own dropped-verifier check, the same lines twice. They are
  one case in `quality-evidence.sh` now, `latency|diff-coverage`, sharing `ratio_compare`.

Further calls, not on the list above:

- **My call; flagged.** The script runs the coverage command itself (`--run`) and *keeps* the
  reading, for this HEAD, in the worktree's git directory (`<git dir>/sparkle-coverage`); the Sparkle-files
  update's evidence script reads what was kept (`--kept`). Reading the report at the Sparkle-files update instead
  would read it against the wrong lines: The documentation agent's step adds inline comments to
  the phase's source files after the verifier, which moves every line below them, and an adversarial-check fix
  changes code without re-running the verifier. Running the command through the script also settles
  two of the cases above without asking a model: the script sees the command's exit code
  itself, and it refuses a report the run did not write (one that existed before, was not
  rewritten after the run started and has the same bytes), so a stale report from an earlier
  run is never read. A kept reading from an earlier HEAD (the previous phase) is `not covered`.
  `--run` exits with the command's own code, so the verifier's test result is unchanged; the
  reading is report-only there.
- **My call; flagged.** Where the report is: a `Report:` path declared beside the command in
  `technology.md` § Coverage, from the repo root, not a fixed path. Coverage tools each write
  their own default (`coverage.xml`, `coverage/lcov.info`), and a fixed path would make every
  project change its command. The `feat/latency-budget` branch, which adds a latency command
  to the same section, was not pushed when this was built, so § Coverage follows the existing
  build and lint shape (a fenced command under a `###` heading) plus the one `Report:` line.
  Both have landed (§ Latency, read from a declared command in 19.13.0, this in 19.14.0): `### Latency` and `### Coverage` sit side
  by side in `templates/technology-template.md`, in the same shape.
- **My call; flagged.** A changed file the report does not list. It counts as a *source* file
  when the report lists some file with its extension (a `.py` file under a report of `.py`
  files), and is otherwise ignored (a `README.md` under a Python report). A changed source
  file the report does not list is left out of the reading and named, on one
  `quality_note: diff-coverage — not in the coverage report, so not counted: <paths>` line after
  `quality_off_by_default:`, unless the report lists *none* of the changed source files: then
  the whole reading is `not covered — the report lists none of the N changed source file(s)`.
  This is Marc's recommended rule, with "source" made checkable by the extension. It leaves
  one known hole: coverage.py without a `source` setting does not report a module no test
  imports, so a new untested module is named on the note line rather than counted as 0.
- **My call; flagged.** Matching a report's path to a changed file: `\` is read as `/`, a drive
  `C:/` as `/c/`, and the repo root (git's spelling and the shell's) is taken off. A path that
  matches no changed file exactly may match by its tail, either way round (a CI machine's
  absolute path; a report written in a subfolder of a monorepo). A changed file that matches
  two report files by tail is left out and named (`ambiguous in report:`), never guessed.
- **My call; flagged.** The ratio is floored to four places (2 of 3 is `0.6666`), never rounded,
  so a reading just under the threshold cannot round up to a pass, and the profile (§ The sparkle profile, first part),
  which compares the measured value against the threshold again, agrees with the line.
- **My call; flagged.** The reading never gates the verifier and starts no fix loop, under either
  mode. Under `enforce`, a reading below the threshold is a `fail` on the evidence line, which
  the human sees at the phase gate and `quality-profile.sh --verdict` counts, as naming-glossary's
  is (§ Naming-glossary is read from the script). Sending a phase back for a coverage number would ask the TDD agent to write tests
  to a number, which is a different decision from this one.
- **My call; flagged.** Files under `.sparkle/` and the report itself are never counted, as
  naming-glossary leaves `.sparkle/` out (§ Naming-glossary is read from the script). Scout dropping the verifier skips the line
  (`skipped — verifier dropped: <reason>`), since the coverage run is the verifier's.
- **Mutants.** `tests/mutants/diff-coverage.tsv` breaks each rule above;
  `tests/scripts/diff-coverage.test.sh` is the test that must go red.

## One setting for naming (2026-11-06)

naming-glossary had two policy settings: its mode in `quality.md`, and `glossary_enforcement` in
`sparkle-config.md` (`off`, `warn`, `block`). They disagreed by default: the registry enforced
the dimension, while the key's default, `warn`, made a RENAME only info. So with no `quality.md`
the agent raised the RENAME as info, and the evidence line read `fail` on an enforced dimension.

The ROADMAP item settled the mapping: `off` is `off`, `warn` is `advise`, `block` is `enforce`.
The key is gone, with no backwards compatibility (Marc is the only user): nothing reads it, and
nothing warns about one left in a config.

- **The default is `advise`.** The registry's `default_mode` for naming-glossary is now `advise`,
  as `warn` was the key's default. The default topology is fourteen enforced and three advised.
  An unmodified project's RENAME is reported, reads `fail` on an advised line, and blocks
  nothing; `quality-profile.sh --verdict` does not count it.
- **The lens reads the mode from its `load` line.** Its glossary check no longer reads `sparkle-config.md`. A
  RENAME is a Blocker under `enforce` and a Minor under `advise` (§ The standards report is kept has no info severity). Under `off` or `n/a` the loader
  does not hand the lens over at all.
- **The evidence script reads nothing new.** The mode already decided `off` and `n/a` before
  `naming_reading` runs. The key's own cases (`skipped — glossary_enforcement: off`, an unknown
  value) are removed.

Further calls, not settled by the item:

- **My call; flagged.** `tests/quality/default-gates.tsv` keeps naming-glossary's two rows. Its
  rule is that a gate leaves only when an unmodified project stops running it, and one still
  does: the lens loads (as advise) and the lint runs. The test now accepts a row for an advised
  dimension; only the enforced ones must each have a gate.
- **My call; flagged.** A project that sets naming-glossary to `enforce` has raised it above its
  default, so taxonomy-lint's `verification-method` check (§ A declaration that bites) now wants a spec criterion naming it. That is the rule for any raised
  dimension, so it is kept, not special-cased.
- **My call; flagged.** The `<REVERT>` rows in `tests/mutants/naming-one-setting.tsv` need
  `--base 4980c0d` (main before this change). The registry's default line reads the same as fourteen others, so one line
  cannot be broken by itself; putting the whole file back is the break.

## The dependency audit, nightly (2026-11-06)

The dependency-audit half of Wave 3a's "Readings that change without a commit": two registry
dimensions, both `cadence: nightly`, that had no checker. `supply-chain` asks "Are its
dependencies free of known vulnerabilities?"; `tech-debt-freshness` asks "Are dependencies
current, and is known debt shrinking?", and this reads its first half only. The TODO/FIXME
trend is still its own ROADMAP item. Built in 19.17.0 as `scripts/dependency-audit.sh`. *Since
§ The tech-debt trend, nightly:* the same script reads the second half too, the debt trend.

Decided 2026-11-06 (Marc):

- **D1. OSV-Scanner reads the project's lockfiles.** Marc's first answer was OSV-Scanner over the
  CycloneDX SBOM the verifier builds for licences (§ Licence compliance, read from the SBOM). He changed it the same day: no tool
  builds a CycloneDX SBOM from Bun's `bun.lock`, and OSV-Scanner reads the lockfiles itself. Its
  [supported lockfiles](https://google.github.io/osv-scanner/supported-languages-and-lockfiles/)
  include, for JavaScript, `bun.lock`, `package-lock.json`, `pnpm-lock.yaml` and `yarn.lock`, and
  for .NET, `deps.json`, `packages.config` and `packages.lock.json`. No SBOM is read, and the
  verifier's SBOM step (`licence-scan.sh --needs-sbom`) is not involved.
- **D2. One run serves both dimensions.** `osv-scanner scan source --format json --all-packages
  -r <repo>`. "The `--all-packages` flag can be used to output all packages in JSON format"
  ([usage](https://google.github.io/osv-scanner/usage/)), so the same JSON carries the
  vulnerabilities and the package list freshness needs. Its shape is the
  [output page](https://google.github.io/osv-scanner/output/)'s sample: `results[].source`, then
  `results[].packages[]`, each with `package` {`name`, `version`, `ecosystem`} and `groups[]`.
  Exit codes from the same page: 0 packages and no vulnerability, 1 packages and vulnerabilities,
  127 a general error, 128 no packages found.
- **D3. The supply-chain reading is a count of vulnerability groups at or above the standard's
  severity.** Unit `count`, threshold `0`, direction `lower`. The bar is `min-severity=<low |
  medium | high | critical>` in supply-chain's standard, `high` by default, read through
  `quality-topology-check.sh --standard`. The bands are the
  [CVSS v3.1 rating scale](https://www.first.org/cvss/v3.1/specification-document) (Table 14):
  Low 0.1-3.9, Medium 4.0-6.9, High 7.0-8.9, Critical 9.0-10.0, so the bars are 0.1, 4.0, 7.0
  and 9.0.
- **D4. Freshness asks deps.dev, for npm and NuGet only.** Marc narrowed the ecosystems on
  2026-11-06 to the stack Sparkle's first real user runs (.NET with NuGet; TypeScript, Node and
  Vue, with Bun, on npm). For each npm or NuGet package OSV-Scanner lists, deps.dev v3 GetPackage
  (`GET https://api.deps.dev/v3/systems/{system}/packages/{name}`, the name percent-encoded;
  [docs](https://docs.deps.dev/api/v3/)) names the version marked `isDefault`, "the version that
  is installed when no version is specified". The reading is the count of packages whose major
  version is below the default's: unit `count`, threshold `0`, direction `lower`. Every other
  ecosystem is not counted, on one line naming how many packages and which ecosystems. The
  ecosystem strings are OSV's, `npm` and `NuGet` ([OSV schema](https://ossf.github.io/osv-schema/));
  deps.dev normalizes NuGet names "by lowercasing", so the name asked is lowercased. "Use of the
  deps.dev API is subject to the Google API Terms of Service."
- **D5. Missing tool, unreachable database or service, no lockfile: `not covered — <why>`.**
  Never `skipped`, never a pass (§ When applies_when misfires: security fails closed). Each says what to do: the install
  command, or the lockfile to commit.
- **D6. Nothing is stored, and nothing runs it on a schedule.** The script prints its evidence
  lines in the shape of § Evidence lines (`<id> | <mode> | <checker> | <measured> | <threshold> | <result>`) and
  writes nothing. Where a scheduled reading is kept is decided with Wave 3b item 1b, the nightly
  workflow, which this checker reopens. Until then it is run by hand. *Since § Scheduled readings get a home:* the
  generated nightly workflow runs it and `scripts/readings-record.sh` stores its lines on the
  `sparkle-readings` branch; the script itself still stores nothing.

Further calls, not on the list above:

- **My call; flagged.** Two checker paths, not one. The registry allows one dimension per
  checker path (§ The registry entry; `quality-registry-check.sh`'s `shared` check), so the script cannot be both dimensions'
  checker. It is supply-chain's; tech-debt-freshness names `scripts/lib/deps-dev.sh`, the file
  that holds the deps.dev call and the major-version rule, which the script sources. Two scripts
  would have run OSV-Scanner twice for one package list.
- **My call; flagged.** The scheduled-reading trap is closed by a new rule, quality-topology-check's `scheduled` check: a dimension
  the *registry* runs `nightly`, `weekly` or `release` may not be `enforce`d, whatever cadence
  `quality.md` gives it. Without it, quality-topology-check's `enforce` check would now allow `enforce` (both have a checker), the
  profile would count the dimension hollow ("no scheduled readings file yet", § The sparkle profile, first part), and
  `--verdict` would fail every run until 1b lands. `advise` is allowed: it is drawn, never
  counted (§ The sparkle profile, first part, D4) and never blocks (§ Does advise ever block). The registry's cadence, not the effective one, so a
  `cadence: per-phase` override does not get round it: nothing reads these per phase either.
  A per-phase dimension a project moves to `nightly` is still allowed, as § The sparkle verdict, D2 already
  accepted. 1b removes quality-topology-check's `scheduled` check.
- **My call; flagged.** Off or `n/a` runs nothing. With both off, no lockfile's package list goes
  to OSV or deps.dev; a project sends it only once it turns a dimension on.
- **My call; flagged.** `-r <repo>` rather than one `-L` per lockfile. OSV-Scanner then decides
  which lockfiles it reads, so supply-chain covers every ecosystem it supports, the fail-closed
  direction for a security reading, and it skips what `.gitignore` ignores (its `--no-ignore`
  flag turns that off,
  [source](https://github.com/google/osv-scanner/blob/main/cmd/osv-scanner/scan/source/command.go)),
  so a local `node_modules` is not read.
- **My call; flagged.** Severity comes from `groups[].max_severity`, not the OSV records.
  `severity[].score` in an OSV record is a CVSS *vector string*
  ([schema](https://ossf.github.io/osv-schema/)), and turning a vector into a base score would be
  a CVSS calculator of our own. OSV-Scanner computes it: `max_severity` is the highest base score
  across the group's records (CVSS v2, v3.0, v3.1 or v4), printed with one decimal, or empty when
  none carries a vector
  ([source](https://github.com/google/osv-scanner/blob/main/internal/grouper/build.go),
  `calculateMaxSeverities`). The output page's sample does not show the field; the source does,
  so the major version is pinned (OSV-Scanner 2) and checked: `osv-scanner --version` must
  print major version 2, or the line reads `not covered`.
- **My call; flagged.** A group, not a record, is one vulnerability: OSV-Scanner groups records
  that alias each other, so a CVE with a GHSA twin counts once. One group in one
  package@version that several lockfiles list counts once.
- **My call; flagged.** A group with no CVSS score counts (§ When applies_when misfires: fail closed). It is shown as
  `no CVSS score: counted, as a security reading fails closed`. This may count advisories that
  only carry an ecosystem's own severity; the line says so, and the human can see which.
- **My call; flagged.** A manifest OSV-Scanner cannot read is named. It reads lockfiles, not
  manifests, so a `.csproj`, `.fsproj` or `.vbproj` with no `packages.lock.json` or
  `packages.config` beside it, or a `package.json` with no `bun.lock`, `package-lock.json`,
  `pnpm-lock.yaml` or `yarn.lock` in its folder or above (a workspace's root lockfile covers its
  packages), would otherwise read as a project with nothing vulnerable. supply-chain reads `not
  covered`, naming the first such file and the fix. For NuGet the fix is to set
  `RestorePackagesWithLockFile` to `true`, after which "NuGet restore will generate a lock file
  (`packages.lock.json`) at the project root directory"
  ([Microsoft](https://learn.microsoft.com/en-us/nuget/consume-packages/package-references-in-project-files),
  § Enabling the lock file). Freshness is not a security dimension, so it fails open: it names
  the file on a `not counted:` line and counts the rest. `deps.json` is not looked for, as it is
  a build output; files under `node_modules/` and ignored files are skipped.
- **My call; flagged.** "Semver-shaped" is an optional `v`, then two to four dot-separated whole
  numbers, then an optional `-pre` or `+build` suffix. Four numbers because NuGet versions may
  carry a fourth (Revision). The major version is the first number, so `0.9` against `1.2` is one
  behind. A version that is not that shape (a git hash, a tag) is named and not counted, as is
  a package deps.dev does not know (HTTP 404, a private package) or one with no default version.
- **My call; flagged.** deps.dev unreachable (curl failed), an HTTP error other than 404, or an
  answer that is not its JSON makes the whole freshness reading `not covered`, not the one
  package: a reading that silently skipped every package it could not ask would undercount.
  Every package checked but none counted (all in other ecosystems, say) is also `not covered`.
- **My call; flagged.** No test seam in the script. The tests put stub `osv-scanner` and `curl`
  commands first on PATH, so no environment variable or flag can point the script at another
  service. curl's timeout is 30 seconds per request.
- **My call; flagged.** Exit codes: 0 when every dimension that is on passes (or none is on), 1
  when one fails, 2 when one that is on is not covered, or on a usage error, as
  `licence-scan.sh` does.
- **My call; flagged.** supply-chain's `min-severity=` is checked by the script, not by a new QT
  rule: a standard that names none, or names it twice, reads `not covered`. quality-topology-check's `scheduled` check already stops
  `enforce`, so a bad standard only ever reports.
- **Not done.** `context/licence-sbom-tools.md` has no .NET or Bun row; that is a separate PR, and
  nothing here reads an SBOM. supply-chain's `applies_when` stays `[always]`; § Licence compliance, read from the SBOM suggested the
  `dependencies` surface, which can wait for 1b, when the dimension is first proposed.
- **Tests and mutants.** `tests/scripts/dependency-audit.test.sh` (stubbed OSV-Scanner output in
  the output page's shape for a Bun project and a NuGet `packages.lock.json` project, stubbed
  deps.dev answers, the not-covered cases, quality-topology-check's `scheduled` check and `--propose`);
  `tests/mutants/dependency-audit.tsv` breaks each rule above.

## Scout's context budget comes from origin/HEAD (2026-11-06)

§ The metadata branch's name comes from origin/HEAD closed the hole in the metadata branch's name and named the same hole in another key.
`scripts/scout-graph-check.sh` `budget` read `context_budget_<model>` from the working tree's
`.sparkle/sparkle-config.md`, or from any file handed to it with `--config`. A task branch could
raise its own budget there, and Scout's `budget` check would pass a task the project's budget refuses.
`scripts/scout-misses.sh` read the same key from its `--ref` (the metadata branch), and the two
must agree (BUG-202), so both move.

- **D1. The budget comes from the remote's default branch.** A new reader,
  `mb_budget` in `scripts/lib/metadata-branch.sh`, reads `context_budget_<model>` from the
  `.sparkle/sparkle-config.md` on `origin/HEAD`, resolved to a commit id first, as § The metadata branch's name comes from origin/HEAD, D1 does
  for `metadata_branch:` (the resolution is now one function, `mb_origin_head`, which `mb_name`
  uses too). The value is still parsed by `mb_config_count`, so `200,000` and a quoted
  `"200000"` read as before. Scout's `budget` check and `scout-misses.sh` both call `mb_budget`, so they cannot
  disagree. The working tree and the commit under check are never read. *Why:* changing the
  default branch's config takes a merged PR, as in § The metadata branch's name comes from origin/HEAD.
- **D2. `--config` is gone.** No command or context file passes it; only tests did. A caller
  that passed the working tree's file would reopen the hole, and the gate's rule is that it has
  no flag a caller can use to waive it. `--config` is now an unknown flag (exit 2). The tests
  commit their config on a branch and point `origin/HEAD` at it with `set_origin_head`.
- **D3. The gate says where its budgets came from.** Scout's `budget` check prints one line, `budgets   <where>`,
  on a pass and on a fail: `read from origin/HEAD (<id>)'s .sparkle/sparkle-config.md`, or the
  default and why. A human whose working-tree edit seems ignored can see that it is.

What each case is now:

| Case | Scout's `budget` check (`scout-graph-check.sh`) | `scout-misses.sh` |
|---|---|---|
| `origin/HEAD`'s config sets the key | That value | That value |
| `origin/HEAD`'s config does not set the key | The default, 400000 | The default |
| `origin/HEAD` has no `.sparkle/sparkle-config.md` | The default | The default |
| No `origin` remote at all | The default, and the `budgets` line says there is no remote | The default |
| An `origin` remote, but `origin/HEAD` is not set | Exit 2: `origin/HEAD is not set ... -- run: git remote set-head origin --auto` | The warning says `budget not checked:` with the same reason and fix; the report shows `budget=-`; the estimate is still judged |
| The key is set on `origin/HEAD` but is not a whole number | Exit 2, as BUG-202 decided | `budget not checked:`, as BUG-202 decided |
| The working tree or the task branch sets the key | Not read | Not read |

- **D4. Mutants.** `tests/mutants/budget-origin-head.tsv` breaks each rule above; the tests that
  must go red are `tests/scripts/scout-graph-check.test.sh`,
  `tests/scripts/scout-misses.test.sh` and `tests/scripts/lib/metadata-branch.test.sh`.

Further calls, not settled by the item:

- **My call; flagged.** No config on `origin/HEAD`, or no key in it, is the default, not a
  refusal. § The metadata branch's name comes from origin/HEAD, D2 refuses a missing `metadata_branch:` because a branch name cannot be guessed.
  A budget has a documented default, and the hole is a branch *raising* its budget. A task commit
  cannot take the config off the default branch, so the default is a cap it cannot lift.
- **My call; flagged.** No `origin` remote at all is the default too. A brand-new project with no
  remote still has to be able to scout. A remote is set in `.git/config`, which no commit
  carries, so a task branch cannot remove one to get the default.
- **My call; flagged.** An `origin` remote with no `origin/HEAD` is exit 2, not the default. The
  remote's default branch may set a budget lower than 400000, and the default would loosen it.
  It is also the setup every § The metadata branch's name comes from origin/HEAD reader already needs, with the same one-line fix. A remote
  added by hand can lack it ([docs](https://git-scm.com/docs/git-remote): `set-head`, "not
  required"). `context/scout.md § Write the graph and gate it` now says what exit 2 means: print the line and stop; the fix
  is the human's to run.
- **My call; flagged.** The working tree cannot *lower* the budget either. Taking the lower of the
  two would keep a second source, and the gate's answer would then change with an edit nobody
  committed. A lower budget is merged to the default branch, like a higher one.
- **My call; flagged.** `scout-misses.sh` no longer reads the budget from its `--ref`. When the
  metadata branch is not the default branch (a `dev` setup), a budget merged to `dev` but not yet
  to `main` stops counting there too. Agreeing with Scout's `budget` check is the rule (BUG-202), and Scout's `budget` check can only read
  `origin/HEAD`. Close-outs and graphs are still read from `--ref`.
- **My call; flagged.** With an `origin` remote but no `origin/HEAD`, the scouting report says
  nothing beyond `budget=-` in a row. The report goes into Scout's prompt, and the same run's `budget`
  stops with the fix anyway.
- **My call; flagged.** `--drift` reads no budget, so it is unchanged.

Not fixed here:

- **Scout's `quality` check reads `quality.md` from the working tree.** `scout-graph-check.sh` `quality` checks
  `<root>/.sparkle/quality.md`, so a branch's own topology is what Scout's `quality` check sees. Whether that is the
  same hole depends on which copy of the topology a task should be held to, which is the question of § Where the topology lives
  and not this item's. Marc, 2026-11-07: treat it as the same hole; it is a ROADMAP.md
  Phase 87 Wave 3a item. Now fixed: Scout's `quality` check reads `origin/HEAD`'s `quality.md` (§ Scout's quality check reads).

## .NET in the SBOM table (2026-11-06)

Sparkle's first real target is a .NET and TypeScript/Bun stack (C#, .NET 8 and .NET 10, NuGet).
`context/licence-sbom-tools.md`'s table had no .NET row, and that table is the one list of
dependency files (§ Licence compliance, read from the SBOM): `scripts/licence-scan.sh` never saw a .NET dependency change, the
verifier never built a .NET SBOM, and licence-compliance could never get a reading on .NET.

Decided 2026-11-06 (Marc):

- **D1. A .NET row, with CycloneDX's .NET tool.** It installs with
  `dotnet tool install --global CycloneDX` and runs as `dotnet-CycloneDX <path> -o <dir>`, where
  `<path>` is a `.sln`, `.slnf`, `.slnx`, `.csproj`, `.fsproj`, `.vbproj`, `.xsproj` or
  `packages.config`; `-F` picks the format and `-fn` the file name; it runs on .NET 10, 9 and 8;
  given a solution, "the tool will aggregate all the projects"
  ([README](https://github.com/CycloneDX/cyclonedx-dotnet)).
- **D2. Bun stays uncovered.** No tool builds a CycloneDX SBOM from `bun.lock`, so there is no Bun
  row, and licence-sbom-tools.md says so under the table. A change to `bun.lock` alone reads
  `skipped — no dependency change`. (§ Every ecosystem in the repo is read changes this: Bun is now a row with no tool, and a
  change to its lockfile reads `not covered`. § Bun is read reverses the first sentence for `bun.lock`:
  cdxgen builds an SBOM from it.)

Further calls:

- **My call; flagged.** The dependency files. Manifest column: `*.sln`, `*.slnx`, `*.csproj`,
  `*.fsproj`, `*.vbproj`, `Directory.Packages.props`, `Directory.Build.props`,
  `Directory.Build.targets`, `packages.config`. Lockfiles column: `packages.lock.json` and
  `packages.*.lock.json`. A solution file is in because the SBOM is built from it, so adding a
  project to it changes what the SBOM lists. `Directory.Packages.props` holds the
  `<PackageVersion />` items of Central Package Management
  ([NuGet docs](https://learn.microsoft.com/en-us/nuget/consume-packages/central-package-management)).
  `Directory.Build.props` and `.targets` are imported into every project below them
  ([MSBuild docs](https://learn.microsoft.com/en-us/visualstudio/msbuild/customize-by-directory)),
  so a `PackageReference` there reaches each project; that page shows only properties in them, so
  this rests on MSBuild's import, not on a sentence there. They mostly hold properties, so most of
  their changes ask for an SBOM that comes out the same: a rebuild costs a run, a missed change is
  a false `skipped`. NuGet writes `packages.lock.json` at the project root, or
  `packages.<project_name>.lock.json` when several projects share a folder
  ([NuGet docs](https://learn.microsoft.com/en-us/nuget/consume-packages/package-references-in-project-files#locking-dependencies)).
  Left out: `.slnf` (a filter over a solution), `.xsproj`, `nuget.config` (where packages come
  from, not which) and `global.json` (the SDK version).
- **My call; flagged.** A name in the table with a `*` is a pattern over the file's own name;
  `licence_matches` in `scripts/lib/licence.sh` is the one place that reads it, and the other rows'
  names stay literal. Matching is case-sensitive, as before.
- **My call; flagged.** The probe lists the .NET files up to four folders deep (a project in
  `src/<Name>/<Name>.csproj` is two), skipping `.git`, `node_modules`, `bin` and `obj`, one
  `manifest:` line each, in sorted order and with no cap. Root-level names only, as for the other
  rows, would miss every project file. A large solution prints a long list; that is the true
  state.
- **My call; flagged.** The Run column: the one `.sln` or `.slnx` at the repo root; with none,
  the project file of the changed file (its own folder, else the nearest above; at ignite, the one
  the human picks as primary) with `-rs`, which
  "will recursively scan project references of the supplied project file" (README). With several
  solution files at the root the verifier reports `sbom: not generated — several solution files`,
  and the reading is `not covered`. Ignite does not ask the human which is primary, and
  nothing records that answer where the verifier can read it; guessing one would read a partial
  SBOM as a pass. Output: `-o . -F Json -fn sbom.cdx.json`, then moved, as the other rows' are.
- **My call; flagged.** GitHub licence resolution (`-egl`) is not turned on. It calls GitHub's
  API for packages whose licence is not an expression, and the README says it resolves only
  "master branch license references".
- **What the tool writes for licences, read from its source** (`NugetV3Service.cs` at
  [`051582c`](https://github.com/CycloneDX/cyclonedx-dotnet/blob/051582cc8939e81a468a3961b51763d6f4ead31f/CycloneDX/Services/NugetV3Service.cs),
  master on 2026-11-06): a package whose nuspec licence is an expression gets one `license.id`
  per leaf id; `UNLICENSED` becomes a name. Without `-egl`, a package with only a licence file or
  a licence URL gets the name `Unknown - See URL`, and one whose URL is
  `https://aka.ms/deprecateLicenseUrl` gets no licence. The scan reads both as violations (§ Licence compliance, read from the SBOM
  D4, fail closed); an exception clears one per package. **Flagged:** an expression's ids arrive
  as separate entries, so `MIT OR Apache-2.0` reaches the scan as two entries, which § Licence compliance, read from the SBOM reads
  as both required. That is stricter than the package's own licence and fails closed; it is not
  changed here.
- **Not confirmed.** The shape of the tool's purls (the scan reads `group`, `name` and `version`,
  not the purl). That restore needs the project's NuGet feeds reachable: `-dpr` "optionally
  disable[s] package restore", so restore runs by default, and a failed restore is the command's
  error, `not generated`. What the Node row's `npm sbom` reads on a Bun project, whose
  `package.json` still matches that row.
- **Noted, not changed.** A repo with both .NET and TypeScript has two ecosystems; the table's
  existing rule (one primary; multi-manifest aggregation not built) applies. (§ Every ecosystem in the repo is read builds one
  SBOM per ecosystem, and one per .NET project, so neither the primary nor the several-solutions
  refusal is left.)
- **Fixed with it: the probe's `source_file_count`.** It counted no `.cs` or `.vue` files, so a
  C#-only repo read `source_file_count: 0` and ignite classed it greenfield. It now counts both,
  and skips `bin/` and `obj/`, where a build copies or generates source.
- **Mutants.** `tests/mutants/dotnet-sbom.tsv`; the tests that must go red are
  `tests/scripts/licence-scan.test.sh` and, for the source count,
  `tests/templates/sparkle-probe.test.sh`.

## Lens values are read from the kept report (2026-11-06)

ROADMAP.md Phase 87 Wave 3a's "Evidence lines read the lens values from the stored report".
`scripts/quality-evidence.sh` took each lens dimension's value from the Trust Ledger, where the
build session copied it by hand from the standards agent's `Lens results:` line (build's standards check,
the no-spec block, the task template). Since § The standards report is kept the hook keeps the report itself, and since
§ The standards report check a script proves the line agrees with the report's findings. So the copy was a model's
restatement of a number a script can read, the problem § Naming-glossary is read from the script and § Structure readings per phase fixed for naming and
readability.

- **The value is the report's.** For the eleven lens dimensions with no script reading
  (code-security, observability, api-security, llm-security, functional-completeness,
  resource-use, fault-tolerance, operability, structure-drift, code-smells,
  documentation-accuracy), the evidence script reads the key on the report's `Lens results:`
  line: the lens id with `-` as `_`, so code-security is `code_security` (the ledger called it
  `security`). Their values are read as before (§ Evidence lines, § Lenses decide their own n/a and § The standards report is kept). naming-glossary,
  readability-complexity, licence-compliance, latency and diff-coverage keep their script
  readings; process-integrity keeps commit-guard's.
- **Which report: `report-agrees`'s.** The last build-standards-agent dispatch logged for the task's slug
  (the task file's name) since HEAD's committer time, through `lens_last_standards` and
  `lens_last_report`, then `<git common dir>/sparkle-reports/<slug>/<id>.md`. That is how `report-agrees`,
  through `scripts/standards-report-check.sh`, finds it, and how the evidence script already
  found the dispatch for the delivery check of § The lenses are pasted. No second way.
- **Only a report the check passes.** The evidence script runs
  `scripts/standards-report-check.sh <repo> <slug>`, as the standards check runs it, and reads the line only
  on exit 0. A line the check refuses is not a reading.
- **The copy is gone.** The standards check's ledger note is `standards: {rule_violations_fixed: N,
  deferred_upgrades: N, llm_surface: yes|no|n/a}`; the Sparkle-files update's block, the no-spec block and the
  task template match. `llm_surface`, `rule_violations_fixed` and `deferred_upgrades` stay: they
  are not lens values, and no evidence line reads them. An old ledger that still carries the
  copied fields is not refused; they are not read.

The missing cases follow § Naming-glossary is read from the script, D2, and none refuses the write:

- No dispatch logged since HEAD: `not covered — no standards report: no build-standards-agent
  dispatch is logged for this <phase|task> since HEAD`.
- A dispatch with no `report=` field: `not covered — no standards report: the last standards
  dispatch kept none (hooks/dispatch-record.sh files it when the agent finishes)`.
- A report file missing or empty: `not covered — no standards report: the one kept for the last
  standards dispatch is missing or empty`.
- The check fails: `not covered — the standards report fails scripts/standards-report-check.sh
  (<its rules>)`, for example `(`enforce`)`. The check cannot run: `not covered —
  scripts/standards-report-check.sh could not run (exit <n>): <its last line>`.
- A key the report does not give: `not covered — lens not delivered to the agent` when the
  dispatch did not carry the lens (the reason of § The lenses are pasted, as before), else `not covered — the standards
  report gives no <key>`. The second is a backstop: a carried lens with no key fails the check
  (standards-report-check's `keys` check), so a report that passed it cannot reach that line.
- Scout dropped the standards step: `skipped — standards dropped: <reason>`, read from the
  ledger's `standards: skipped — <reason>` line as before, and no report is looked for. Since
  19.23.0 that line counts only where the approved graph dropped the step, read as `workers-dispatched` reads it
  (`ag_excused`, `scripts/lib/approved-graph.sh`); otherwise every dimension the step measures
  reads `not covered — standards was not run and Scout did not drop it` (bug hunt 2026-11-07,
  BUG-270).

Further calls, not settled by the item:

- **My call; flagged.** A lens the loader skips reads `skipped — <its reason>` whatever became of
  the report, as it did when its ledger field was absent. Nothing was owed for it, and the rule of § Naming-glossary is read from the script, D2,
  is that `skipped` means there was nothing to check. A lens that applies reads `not
  covered`.
- **My call; flagged.** A value that is not a reading is now `not covered — the standards report
  gives <key>: <value>, ...`, not a refusal. The refusal asked a model to "fix the field" (§ Lenses decide their own n/a),
  and there is no field left: the report is the hook's. The verifier and adversarial fields are
  still the ledger's, so their unreadable values are still refused.
- **My call; flagged.** The check reads the worktree's `.sparkle/quality.md` for the lenses'
  modes (§ The standards report check); the evidence script reads `--quality`, which the Sparkle-files update fills from the metadata
  branch. When the two give a lens different modes, the report passes the check and its value is
  not a reading under the evidence script's mode, so the line reads `not covered — ... is advise
  here, where its lens reports the number of findings it raised` (or `pass or blocking-<N>`).
  Passing `--quality` to the check would give it a second input form, which § The standards report check declined.
- **My call; flagged.** The not-covered reason names the failing rules, not their lines. The
  lines are for the session at the standards check, which already showed them; the reason sits in a
  committed task file, and the trust package groups alike reasons, so it is kept short and free
  of machine paths.
- **My call; flagged.** The check runs once more at the Sparkle-files update, after the standards check ran it. It costs a
  loader run and, with a glossary, a `glossary-lint.sh` run, a few seconds. Trusting the standards check's
  run would read a line no script had checked at the time of reading.
- **My call; flagged.** `observability: n/a` reads `skipped — the change touches no service
  code`. The report allows a bare `n/a` only (standards-report-check's `parse` check), so an agent's own reason no longer reaches
  the line.
- **The lens files say so.** Eleven of them closed with "the build session copies it into the
  Trust Ledger as `standards.<key>`" (and code-security's Report section named
  `standards.security`); each now says `scripts/quality-evidence.sh` reads the value from the
  report the hook keeps. llm-security still names `standards.llm_surface`, which the session
  does copy. Lens text is hashed for `lenses-delivered` (§ The lenses are pasted), but the hook hashes what was sent and no test
  pins a lens file's hash, so the change needs nothing else.
- **My call; flagged.** A standards dispatch that carried no lens block (its `lenses=` field
  empty) is judged against what it carried, which is nothing: `Lens results: {}` with no lens
  tag passes the check, and any key fails standards-report-check's `keys` check and any lens tag standards-report-check's `tag` check, as for a lens not carried.
  Whether carrying none was right is `lenses-delivered`'s question. Until this landed the check read such a
  report as its own lens list (an empty first file makes awk's `FNR == NR` true on the second)
  and failed it with "no `Lens results:` line"; both of its two-file awks now test the file name.
  `scripts/diff-coverage.sh`'s join makes the same `FNR == NR` test, and is left as it is: its
  first file is never empty, because a report that yields no `F` line has already stopped the
  script with an `E` line.
- **My call; flagged.** `tests/quality/default-gates.tsv` does not change: no gate moved.

`tests/scripts/quality-evidence-report.test.sh` tests each case above in a real repo with a
kept report; `tests/scripts/quality-evidence.test.sh` now delivers a report with every dispatch.
`tests/mutants/lens-values-from-report.tsv` breaks each rule.

## A change is judged by the base's quality rules (2026-11-07, 19.23.0)

§ The metadata branch's name comes from origin/HEAD and § Scout's context budget comes from origin/HEAD stopped the commit under check from naming its own metadata branch and raising its
own context budget. Two more readers took `.sparkle/quality.md` from the change itself: the CI
verdict (`scripts/quality-ci-verdict.sh` into `scripts/quality-profile.sh --verdict`, BUG-271) and
the lens loader that commit-guard `lenses-delivered` and `scripts/standards-report-check.sh` run (CR-1). A pull
request that set every enforced dimension to `advise` sparkled with a code-security reading of 2
Blockers on the metadata branch; a phase that set code-security `off` in its own copy owed one lens
fewer at `lenses-delivered`.

- **D1. The CI verdict reads the base branch's `quality.md`.** `quality-ci-verdict.sh` writes the
  `--base` commit's `.sparkle/quality.md` to a temp file (`mb_quality_at`,
  `scripts/lib/metadata-branch.sh`) and passes it to `quality-profile.sh` as `--quality`. A base
  with no `quality.md` gets a file with an empty `dimensions:` list: every dimension at its registry
  default. The step prints which it read. A change to `quality.md` takes effect from the next pull
  request, once it is merged. *Why:* Marc's ruling (2026-11-07): judged by the base's rules, not
  refused until a human approves the quality change on its own.
- **D2. `lenses-delivered` and the standards report check read `origin/HEAD`'s `quality.md`.** Both now call
  `mb_base_quality`, which reads it from `origin/HEAD` the way `mb_budget` reads the budgets (§ Scout's context budget comes from origin/HEAD),
  and hand it to `scripts/quality-lenses.sh --quality`.

| Case | `lenses-delivered` and `standards-report-check.sh` |
|---|---|
| `origin/HEAD` has a `quality.md` | Its modes |
| `origin/HEAD` has none | The registry defaults |
| No `origin` remote at all | The working tree's `quality.md`, as before |
| An `origin` remote, but `origin/HEAD` is not set | `lenses-delivered` fails, standards-report-check's `readable` check fails: `origin/HEAD is not set ... -- run: git remote set-head origin --auto` |
| The working tree or the task branch edits `quality.md` | Not read (with a remote) |

*Changed 2026-11-13 (BUG-520).* The copy is the metadata branch's, not `origin/HEAD`'s: the branch
`origin/HEAD`'s `sparkle-config.md` names, read at `origin/<name>` first. Where that config names
none, `origin/HEAD`'s copy is read, as in the table. In a dev/main layout the two differ, and `lenses-delivered`,
the standards report check and Scout's `quality` check each used a different copy, so every phase commit was refused.
They now share `mb_base_quality`, and the prose steps that build a Lenses block or write evidence
lines get the same file from `scripts/judged-quality.sh` and pass it with `--quality`.

- **My call; flagged.** No `origin` remote reads the working tree's file, where § Scout's context budget comes from origin/HEAD takes the
  default. A budget's default is a cap a branch cannot lift; the registry defaults are not a cap
  (a project that raised a dimension would lose it), and a project with no remote has no pull
  request and no base to be judged by. A remote is set in `.git/config`, which no commit carries.
- **My call; flagged.** `quality-evidence.sh` is unchanged: its callers already hand it the
  metadata branch's copy with `--quality` (`context/build-steps/spec-dropped.md`), and the standards
  report check it runs now reads `origin/HEAD`'s.
- **Not changed here:** Scout's `quality` (`scout-graph-check.sh`) still reads the working tree's
  `quality.md`; it is its own ROADMAP.md Phase 87 Wave 3a item. Fixed in § Scout's quality check reads.

`tests/scripts/quality-ci-verdict.test.sh`, `tests/scripts/commit-guard.test.sh` and
`tests/scripts/standards-report-check.test.sh` hold the cases (search `BUG-271` and `CR-1`), and
`tests/mutants/quality-ci-verdict.tsv`, `tests/mutants/commit-guard.tsv` and
`tests/mutants/standards-report-check.tsv` break each rule.

## Every ecosystem in the repo is read (2026-11-07)

Before this, the verifier built one SBOM from one "primary" manifest, and `licence-sbom-tools.md` called
multi-manifest aggregation "a known gap, not built". A repo with .NET and TypeScript, the common
case for the stacks Sparkle targets, had one of the two unread, so `scripts/licence-scan.sh`
passed dependencies it never looked at. With several `.sln` files at the root the verifier built
no SBOM at all (§ .NET in the SBOM table).

Decided 2026-11-07 (Marc):

- **D1. One SBOM per ecosystem found, and the scan reads all of them.**
- **D2. Bun stays not covered.** No tool builds a CycloneDX SBOM from `bun.lock`. (§ Bun is read: cdxgen
  does, so for `bun.lock` this no longer holds; `bun.lockb` stays not covered.)
- **D3. SBOMs are read separately, not merged into one file,** unless reading them separately
  turned out clearly worse. It did not: the scan already reads a list of components, so a second
  file is a second `jq` run, and each file keeps its own freshness and its own error. A merge
  would be a step that could drop or mangle a component, with a merged file whose staleness no
  file time could show. Kept separate.
- **D4. One SBOM per folder that holds an ecosystem's manifest, in this PR.** Every such folder
  gets its own SBOM, built by that ecosystem's tool run in that folder, at a path that mirrors
  the folder. Same rules as one per ecosystem: every SBOM rebuilt and newer than every changed
  dependency file; one missing, stale, empty or not CycloneDX for any folder makes the whole
  reading `not covered`, naming the ecosystem and folder; shared components counted once per
  ecosystem; the full-read count line unchanged. For npm workspaces, rely on neither answer to
  whether a root's `npm sbom` lists its members: build per folder and count shared components
  once. **This replaced the first cut, which named an ecosystem with manifests in several
  folders `not covered`** (below).

Further calls, not settled by the decision:

- **My call; flagged. The ecosystem id lives in the table.** The Ecosystem column of
  `context/licence-sbom-tools.md`'s table now carries a backticked id per row (`node`, `python`,
  `go`, `rust`, `maven`, `gradle`, `ruby`, `php`, `dotnet`, `bun`), and `scripts/lib/licence.sh`
  reads it with each row's names (`LIC_ECOS`, `licence_eco_of`). The table stays the one list
  (the context-economy lens): the scan holds no list of ecosystems. The header the reader requires grows to
  `| Manifest | Lockfiles | Ecosystem | Tool |`, and a row with no id is refused, so a reshaped
  table is an error, never a silently unread ecosystem.
- **My call; flagged. Bun is a row with no tool.** Its Lockfiles cell is `bun.lock` and
  `bun.lockb` ([Bun docs](https://bun.com/docs/install/lockfile): "`bun install` creates a
  lockfile called `bun.lock`", and "Bun v1.2 changed the default lockfile format to the
  text-based `bun.lock`" from the binary `bun.lockb`), and its Tool cell reads `not covered:
  <why>`, which the reader takes as the reason. **This reverses the second sentence of § .NET in the SBOM table, D2:** a
  change to `bun.lock` alone used to read `skipped — no dependency change`, which said nothing
  had changed when a dependency had. It now is a dependency change, and the reading names Bun
  `not covered`. Fail closed (`docs/guiding-principles.md § Compounding`): a dependency nobody read is
  not a pass, and `skipped` is a pass for the profile.
- **My call; flagged. An ecosystem is in the repo when any file its row names is on disk,**
  tracked, or untracked and not ignored (`git ls-files --cached --others --exclude-standard`,
  then a file test, so a deleted file does not count). An ignored folder (`node_modules`, `bin`,
  a vendored tree in `.gitignore`) adds nothing.
- **My call; flagged. Every SBOM is rebuilt at each dependency change, not only the changed
  ecosystem's.** Of the two choices this is the one that cannot read a stale SBOM as current. The
  freshness rule stays the one in § Licence compliance, read from the SBOM, applied to each file: an SBOM older than any dependency file the
  phase changed, of any ecosystem, reads `not covered`. With every SBOM rebuilt after the change,
  a fresh one always passes; one left from an earlier phase, or from a tool that failed this
  time, is older than the change and is caught. Rebuilding only the changed ecosystem would leave
  the others' SBOMs from earlier runs, and nothing could tell a current one from a stale one:
  file times only show that no dependency file was written since, not that the lockfile
  resolved the same way. The cost is a tool run per ecosystem at each dependency-changing phase.
- **My call; flagged. .NET has one SBOM per project file and per `packages.config`, so several
  solutions need no choice.** The tool reads one file, "a .sln, .slnf, .slnx, .csproj, .fsproj,
  .vbproj, .xsproj, or packages.config file", and "In case you pass a solution, the tool will
  aggregate all the projects"; given a folder, it looks only for `packages.config` files
  ([README](https://github.com/CycloneDX/cyclonedx-dotnet)). Building from a solution reads only
  the projects that solution lists, so a project in no solution would go unread, and with
  several solutions one had to be picked. One SBOM per project reads every project whatever the
  solutions say, with no parser. A `packages.config` is its own SBOM too: the README does not say
  whether a `.csproj` given to the tool reads the `packages.config` beside it, so both are read
  and the scan counts a shared component once. `-rs` is dropped: each referenced project has its
  own SBOM. Solutions, `Directory.*.props` and the lockfiles stay dependency files; they trigger
  the rebuild but are not built from. A repo holding only those (no project file) names
  `dotnet: no project file or packages.config to build an SBOM from`. The cost is one tool run,
  with its restore, per project.
- **Any other ecosystem has one SBOM per folder that holds one of its manifests (D4).** The
  first cut built one SBOM per ecosystem, in the one folder that held its manifests, and named
  an ecosystem with manifests in more than one folder (a `web/` and an `e2e/` `package.json`, an
  npm workspace, a Maven multi-module build, a `docs/requirements.txt` beside a root
  `pyproject.toml`) `not covered`: whether one run reads the other folders differs by tool and
  had not been checked per tool. That was safe but left common repos unread. Per-folder replaced
  it: each folder's own run reads that folder's manifest, whatever the tool does with the
  others, and anything two runs both list is counted once. The cost is one tool run per folder.
- **My call; flagged. What adds a folder.** Only a manifest (the table's first column). A
  lockfile in a folder with no manifest of its ecosystem adds none, as before: no tool in the
  table is run on a lockfile alone. Its change is still a dependency change, so every SBOM must be
  rebuilt after it. An ecosystem with lockfiles and no manifest anywhere is still named
  `<ecosystem>: no manifest to build an SBOM from, only <files>`. A manifest in an ignored folder,
  or a deleted one, adds no folder, as before (the rule above), and an SBOM left over from a
  deleted folder is not read.
- **My call; flagged. npm workspaces: neither answer is relied on.** npm's docs do not say
  whether `npm sbom` at a workspace root lists its members' packages: the [`npm sbom`
  page](https://docs.npmjs.com/cli/v11/commands/npm-sbom) says it lists "the dependencies for
  the current project", and lists the `workspace` and `workspaces` configs without saying what
  they do to an SBOM. The root and each member get their own SBOM, and a package that two of them
  list counts once. Run in a member's folder, npm scopes the command to that member: "if your
  current directory is in a workspace, the `workspace` configuration is implicitly set, and
  `prefix` is set to the root workspace" ([npm workspaces
  docs](https://docs.npmjs.com/cli/v11/using-npm/workspaces)).
- **My call; flagged. A partial read is `not covered` for the whole repo, never met for what
  was read.** Any ecosystem not read (Bun, lockfiles with no manifest, a missing, stale or
  non-CycloneDX SBOM for any one folder, or SBOMs listing no component) makes the last line
  `licence: not covered — <each ecosystem and folder>: <why>; …; read <ecosystem>: <N> violation(s) among <M> component(s)` for each one
  read, exit 2. That holds even when what was read has a violation: the violation lines are
  still printed above, and the count is in the text, but the reading is the repo's count, and a
  partial count is not that number. Met-for-what-was-read was the other choice; it would need a
  line `scripts/quality-evidence.sh` could read as a count and still carry the gap, and that
  script reads a count line only in its exact form (it is changed on another branch, so it is
  not touched here). `not covered` is already what it records with the reason, so the evidence
  line names every gap and what was read with no change there. Both choices fail the verdict
  under `enforce`.
- **My call; flagged. A full read keeps the old last line,** `licence: <N> violation(s) among
  <M> component(s)`, so the evidence script reads it as before. Which ecosystems were read is on
  a `read: <ecosystem> — <N> violation(s) among <M> component(s), from <K> SBOM(s)` line per
  ecosystem above it. The evidence line for a full read does not name them: that needs
  `quality-evidence.sh` to read a longer count line, which is left to a later change (listed in
  ROADMAP.md Phase 87 Wave 3a). Done in 19.24.0: § A full licence read names its ecosystems.
- **My call; flagged. The same component in two SBOMs of one ecosystem counts once** (same
  ecosystem, group, name, version and licence entries). Two .NET projects sharing a package
  otherwise count it twice. Across ecosystems a match is not merged: an npm and a NuGet package
  of the same name are different packages.
- **My call; flagged. An ecosystem whose SBOMs list no component is named,** as § Licence compliance, read from the SBOM named an
  empty SBOM, but per ecosystem, not per file: a .NET project with no package gives an empty SBOM,
  and that is true, not a tool that read nothing.
- **My call; flagged. Where they live.** For the repo root,
  `.sparkle/.local/licence/<ecosystem>.cdx.json`; for any other folder,
  `.sparkle/.local/licence/<ecosystem>/<the folder's repo path>.cdx.json` (`node/e2e.cdx.json`,
  `python/docs.cdx.json`); for .NET, `.sparkle/.local/licence/dotnet/<the project's repo
  path>.cdx.json`. Each mirrors the repo, so two folders cannot write one file: a folder's name
  gains a fixed suffix under `<ecosystem>/`, and the root's file sits beside that folder, not in
  it. A missing or stale one is named `<ecosystem> <folder>` (the root's by the ecosystem alone,
  its path showing which). The old `.sparkle/.local/licence/sbom.cdx.json` is no longer read.
  The scan reads only the paths it expects, never every file in the folder, so a leftover SBOM of
  a removed project is not counted.
- **My call; flagged. The script says what to build; the verifier does not work it out.**
  `licence-scan.sh --needs-sbom` now prints, after its `sbom: needed` line, one `build:
  <ecosystem> <folder or file> — <path>` line per SBOM and one `cannot build: <ecosystem>: <why>`
  line per ecosystem no SBOM can be built for. The verifier builds every `build:` line and reports
  `sbom: generated`, or `not generated — <ecosystem> <folder or file>: <why>` for each it could
  not. The same list without paths is `licence-scan.sh --sources`, which needs no `quality.md`
  and no change.
- **My call; flagged. Ignite asks no primary.** The verifier runs `licence-scan.sh --sources` and builds every SBOM it lists. A declined tool or a failed command leaves that ecosystem out and the report names it; only when none is left is no SBOM built.
- **Not confirmed, so not relied on.** That `dotnet-CycloneDX` on a legacy `.csproj` reads its
  `packages.config` (both are built, so it does not matter). What a Bun project's `package.json`
  gives `npm sbom` (§ .NET in the SBOM table; Bun's row names it `not covered` whatever Node reads). Whether `npm sbom`
  in an npm workspace's root reads its members (each member has its own SBOM, and shared
  packages count once). Whether a Maven aggregate, a Cargo workspace or a Python tool run at the
  root reads the other folders (each folder is built on its own instead).
- **Mutants.** `tests/mutants/multi-sbom.tsv`; the test that must go red is
  `tests/scripts/licence-scan.test.sh`. Four rows of `licence-scan.tsv` were updated for the
  lines they break, and `dotnet-sbom.tsv`'s `bun-lock-counted` row was removed: Bun's lockfile is
  now a dependency file on purpose. Per-folder (D4) replaced `several-folders-read-as-one` with
  `first-folder-only`, moved two rows' old text, and added `folders-share-one-file`,
  `folder-unnamed`, `root-not-first` and `lockfile-adds-folder`.

## Documentation accuracy, read from the docs (2026-11-07)

*Update, 2026-11-10: Phase 91's API linter is built (§ API design conformance) under interoperability and api-compatibility, and so is the "covers X.Y.Z" stamp (§ A "covers X.Y.Z" stamp). Citation staleness over a project's docs (Phase 82's check) and API spec against code as this dimension's checker are still open (ROADMAP.md Phase 87, Wave 4).*

ROADMAP.md Phase 87 Wave 4's "Documentation accuracy (the Easy to change family), `per-pr`". documentation-accuracy
was enforced by default with one checker, its lens, and the lens only loads on API work. So on
almost every phase its line read `skipped`, and when it did load, the reading was a model's count.
`scripts/reference-guard.sh` already proves Sparkle's own prose names real files; this is the same
idea for a project's docs, run per phase.

- **The reading is a script's.** `scripts/doc-accuracy.sh <repo>` counts the doc references the
  change leaves unresolved. `scripts/quality-evidence.sh` runs it (`docs_reading`) and records the
  count, threshold 0, lower is better: `documentation-accuracy | enforce | scripts/doc-accuracy.sh
  | 1 | 0 | fail`. The lens's `documentation_accuracy` value on the standards report is no longer
  read for the line. *Why:* the rule of § Naming-glossary is read from the script, the evidence line holds a number no model wrote, and
  the compounding lens: a reading a script can take beats a model's word.
- **The docs.** Markdown the repo tracks or would track: a README or CONTRIBUTING file in any
  directory, and every Markdown file under a top-level `docs/` or `doc/`. Not `.sparkle/`, not
  anything under `node_modules/` or `vendor/`, not `CLAUDE.md`, not a root CHANGELOG or ROADMAP.
  *Why:* the roadmap item names "a project's README or guides". `.sparkle/` and a roadmap or
  changelog name planned or finished paths by design (`reference-guard.sh` leaves Sparkle's own out
  for the same reason). `CLAUDE.md` is written from Sparkle's template and names plugin paths and
  placeholders that are not in the project; a vendored README is someone else's.
- **The phase.** What changed between the base (HEAD; `--base <rev>` for a per-PR run) and the
  working tree, tracked or untracked, as the phase files are read in § Naming-glossary is read from the script. A doc the change added or
  edited is checked whole. A doc it did not touch is checked only for references it broke: one
  that does not resolve now and did at the base. That covers a file the change deleted or renamed,
  a heading it reworded that another doc links to, and a package.json script it removed. A
  reference already broken at the base in an untouched doc is not this change's doing: it is
  printed as a `not counted:` total and left out of the reading.
- **The references.** Links and images (`[t](x)`, `![a](x)`, `[id]: x`), relative to the doc,
  with a leading `/` relative to the repo root as GitHub resolves it
  ([docs](https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/basic-writing-and-formatting-syntax#relative-links)).
  Anchors on links to Markdown files, against GitHub's heading-anchor rule on the same page
  (#section-links) and HTML `id=` / `name=`. Inline code spans that are one path. Commands, in a
  code span with a space or on a shell fenced block's lines: `npm run` / `npm run-script`
  ([docs](https://docs.npmjs.com/cli/v10/commands/npm-run-script)) and `pnpm run`
  ([docs](https://pnpm.io/cli/run)) name a `scripts` key in a package.json; `bash`/`sh`
  ([docs](https://www.gnu.org/software/bash/manual/html_node/Invoking-Bash.html)), `python`/
  `python3` ([docs](https://docs.python.org/3/using/cmdline.html)), `node`
  ([docs](https://nodejs.org/api/cli.html#program-entry-point)) and `./<file>`
  ([POSIX 2.9.1.4](https://pubs.opengroup.org/onlinepubs/9799919799/utilities/V3_chap02.html)) name
  a file. Nothing is run.
- **External URLs are not fetched.** Per phase that is slow, flaky and needs the network. They are
  counted on a `not checked:` line, never as resolved and never as unresolved.
- **Fail closed.** A link target the script cannot classify (a template, a machine path such as
  `C:/x`, a path that climbs out of the repo) counts as unresolved, kind `unclassified`. A
  package.json that is there and does not parse resolves no script, and the line says so. A doc
  it cannot read, git failing, a base that is not a commit, or no jq when a script reference needs
  one gives no reading at all: `docs: not covered — <why>`, exit 2, which the evidence line copies.
  No doc in scope in the repo is `skipped — no README, CONTRIBUTING or docs/ Markdown in the repo`.
  The evidence script reads `not covered` when the exit code disagrees with the count, as § Naming-glossary is read from the script
  does for the lint.
- **The two halves.** The script owns "does what the docs name still exist". The lens keeps what
  a script cannot judge: whether the prose still says what the code does, today on API work (is
  the API documented, and does the documentation match the code). Its findings still block under
  `enforce` at the standards check, and its value is still checked by `scripts/standards-report-check.sh`;
  it is just not the reading. The registry lists both, the lens first as readability-complexity
  does, and `evidence` moves from `agent-lens` to `tier0` (the call). of § Structure readings per phase
- **Not covered, and where it goes.** Citation staleness over the project's docs waits for
  Phase 82's check; API spec against code waits for Phase 91; the "covers X.Y.Z" stamp has no
  checker yet. They stay on the Wave 4 item in ROADMAP.md. Also left out: `yarn run` and
  `bun run`, which fall back to a binary or a file when no script matches
  ([yarn](https://yarnpkg.com/cli/run), [bun](https://bun.com/docs/cli/run)), so a missing script
  is not a broken reference; `npm test`, `npm start`, make targets and `dotnet run`; paths in fenced
  blocks (trees and sample output); bare URLs, autolinks and HTML `href`/`src`.

Further calls, not settled by the item:

- **My call; flagged.** A code span is a path only when it has no space, holds a `/`, uses only
  letters, digits and `. _ - @ + * /`, does not start with `/` or `~`, and its first segment exists
  now or at the base, at the root or beside the doc (a `./` or `../` span always counts). So
  `text/html` and `origin/main` are not read as paths. The cost: a typo in a path's first segment
  is not caught. A false fail on an enforced, threshold-0 dimension costs more than that miss.
- **My call; flagged.** A placeholder in a command (`npm run <script>`, `bash $SCRIPT`) is a
  template, not a reference: counted on the `not checked:` line, not as unresolved. A placeholder
  in a link target is different: a link is a claim that something is there, so it counts as
  `unclassified`.
- **My call; flagged.** A package script resolves in the package.json beside the doc or any above
  it up to the root, or under a `cd` target. With a workspace option (`-w`, `--workspace`,
  `--filter`, `-r` and the like) any package.json in the repo will do. Strict per-package lookup
  would fail common monorepo READMEs.
- **My call; flagged.** A command's file is looked for at the repo root, beside the doc, and under
  a `cd <dir>` earlier on the line or in the fenced block. A README is usually run from the root,
  a package's README from its package.
- **My call; flagged.** An anchor is compared exactly, after `%XX` decoding. GitHub's page does
  not say anchors match whatever the case, so `#Install` against `## Install` counts. A fragment
  on a link to a non-Markdown file (`src/a.py#L10`) is not checked; the path is.
- **My call; flagged.** The heading-anchor rule keeps `-` and `_` and every non-ASCII byte, and
  lower-cases with awk's `tolower`, which on some awks leaves non-ASCII letters as they are.
  Markup removal covers links, HTML tags and the punctuation rule; `_` around a word is kept.
- **My call; flagged.** Scout dropping the standards step does not skip the reading: nothing in it
  depends on the agent (§ Naming-glossary is read from the script, D3).
- **My call; flagged.** The cadence stays `per-phase`, as in the registry: a phase comes at least
  as often as a pull request, and `--base` lets a per-PR run measure from the PR's base. Wiring it
  into the generated CI is not part of this item.
- **My call; flagged.** In `scripts/quality-evidence.sh`, documentation-accuracy is no longer in
  the two lens case lists; the mutant rows that quote those lines in `api-llm-lenses.tsv`,
  `code-quality-lenses.tsv` and `structure-readings.tsv` now quote them without it, and
  `code-quality-lenses.tsv`'s `da-field-unread` is gone (the report key is no longer read).
- `tests/quality/default-gates.tsv` gains a row: an unmodified project now runs
  `scripts/doc-accuracy.sh`, referenced from `scripts/quality-evidence.sh`, because the dimension
  is enforced by default and the registry cross-check wants every checker of it pinned.

`tests/scripts/doc-accuracy.test.sh` tests each rule in real repos, each with a control.
`tests/scripts/quality-evidence.test.sh` tests the evidence line (a pass, a fail, a rename, a
dropped standards step, a skip, render, and a stub script that dies, disagrees or exits 2).
`tests/mutants/doc-accuracy.tsv` breaks each rule.

## API design conformance: Spectral, oasdiff, and the project's own ruleset (2026-11-07)

ROADMAP.md Phase 91. `context/api-rest-requirements.md` asked for an OpenAPI document and had two
checklist lines about it ("validates", "matches implementation"), both read by an agent. Nothing
read the document's design, and nothing compared it with the version before.

**The two dimensions were already in the registry.** The registry's own comment put "Spec lint
(Phase 91's API linter)" under `interoperability`, and `api-compatibility` asks "Does a change keep
existing API clients working?" Phase 91 called for a new `api-design` id; the 53 ids are a closed
set (§ The dimension list), and these two fit, so no id was added. Both get a checker, a count unit, threshold `0`,
`lower`, and `per-phase` cadence (the registry had `per-pr`; a per-pr reading has nowhere to be
stored until Wave 3b item 1b, and these are read every phase). They stay `off` by default;
`--propose` now recommends both for a project with the `api` surface, since each has a checker, a
target and a per-phase reading (§ Licence compliance, read from the SBOM).

- **interoperability: `scripts/api-spec-lint.sh`.** Spectral lints every OpenAPI document in the
  repository against the project's `.spectral.yaml`, passed with `--ruleset`; with no ruleset the
  reading is `not covered`, never a lint against a ruleset of Sparkle's. The run is
  `spectral lint --ruleset <r> --format text --quiet --fail-severity error <docs>`
  ([CLI docs](https://github.com/stoplightio/spectral/blob/develop/docs/guides/2-cli.md)). The
  reading is the count of `error` lines in the text format, `<file>:<line>:<col> <severity> <rule>
  "<message>"` (Spectral's `packages/formatters/src/text.ts` and `utils/getSeverityName.ts`).
  Spectral exits 1 when a result is at `--fail-severity` or above, 0 when none is, and 2 when it
  could not run (`packages/cli/src/commands/lint.ts`); an exit that disagrees with the count is
  `not covered`.
- **api-compatibility: `scripts/api-breaking.sh`.** oasdiff
  ([repo](https://github.com/oasdiff/oasdiff), Apache-2.0) compares each OpenAPI document the phase
  changed with HEAD's: `oasdiff breaking HEAD:<path> <path> --format singleline`, using its git
  revision form ([GIT-REVISION.md](https://github.com/oasdiff/oasdiff/blob/main/docs/GIT-REVISION.md)).
  `breaking` reports ERR ("definite breaking changes") and WARN ("potential breaking changes")
  ([BREAKING-CHANGES.md](https://github.com/oasdiff/oasdiff/blob/main/docs/BREAKING-CHANGES.md));
  the singleline title is `<n> changes: <e> error, <w> warning, <i> info`
  (`formatters/format_singleline.go` and its test). The reading is the ERR count. Without
  `--fail-on` it is taken to exit 0 whatever it finds (the docs describe `--fail-on` as what makes
  it exit 1 on changes), so any other exit is a failed run. HEAD, not the base branch: each phase
  answers for its own change, and the CI step answers for the pull request. An unchanged document
  is `skipped`; a new one has no earlier version and counts as unchanged; a deleted one is
  `not covered` (every operation it held is gone, and there is nothing to compare).
- **Why oasdiff.** Phase 91 said to name the tool in the first PR. oasdiff is a single binary
  (Go; `go install`, Homebrew, Docker, release binaries), takes a git revision as the base, has a
  documented breaking-change level and a one-line format a script can count, and is Apache-2.0.
  It was the one tool checked; no comparison with others was made.

**Which documents.** A document is found by its root field (`openapi: 3.x`, `swagger: "2.0"`),
with the pattern `templates/sparkle-probe.sh` already used (§ The baseline, BUG-255), copied into
`scripts/lib/api-spec.sh` because the probe runs alone in a project; a test keeps the two equal.
Not by name: ASP.NET Core's build-time generation names the file after the project
([Microsoft Learn](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/openapi/aspnetcore-openapi)).
Tracked and untracked-but-not-ignored files; never under `node_modules`, `vendor` or `.venv`.

**When.** Both scripts decide for themselves, from facts: the dimension's mode (off or n/a is
`skipped`), then `scripts/api-surface.sh` (no is `skipped`, with its reason). Build's API checks run
both after build and lint (the verifier's `api-lint:` and `api-break:` lines, report-only), and
`scripts/quality-evidence.sh` runs them again at the Sparkle-files update for the evidence lines, as it runs
`licence-scan.sh` (§ Licence compliance, read from the SBOM): stateless, so nothing is kept between the two runs. A missing tool,
document or ruleset is `not covered — <why>`, with the install line (fail closed, § When applies_when misfires).

**The ruleset is the project's (Phase 91's D2, answered at two levels).**
`templates/spectral-template.yaml` extends `spectral:oas` and adds nine `sparkle-*` rules for the
eight of the ten rules a document can show at least in part; rules 9 (logging) and 10 (never trust
the client) go to the observability and API security lenses. `/sparkle:ignite` writes it to
`.spectral.yaml` on yes (`context/ignite/quality-topology.md` § Offer the API design ruleset); from then on it is the
project's, and works with no Sparkle installed (Phase 88's D2 reasoning). The two rules that rest
on a judgment ("sensitive", "critical") and the input-bounds rule are `warn`, which never fails the
lint; the rest are `error`. So a rule's severity decides whether it counts, and the dimension's
mode decides whether a count blocks: enforce fails the evidence line and the verdict, advise
reports it. Every rule was run with Spectral 6.17.0 against a document that breaks it and one that
does not before the template was committed (a check by hand; the test suite uses a stub).

**CI.** `scripts/quality-ci.sh` adds two steps to `project-checks` when a dimension is on:
`api-spec-lint`, `npx --yes --package=@stoplight/spectral-cli@6.17.0 -- spectral lint ...`
([npx](https://docs.npmjs.com/cli/v10/commands/npx); ubuntu-latest carries Node.js and npm,
[runner image](https://github.com/actions/runner-images/blob/main/images/ubuntu/Ubuntu2404-Readme.md)),
and `api-breaking`, oasdiff built with `go install github.com/oasdiff/oasdiff@v1.34.1` after
[actions/setup-go](https://github.com/actions/setup-go) (`go-version: stable`), against
`origin/<base>`, which the step fetches by name one commit deep, so the default shallow checkout
is enough. advise adds `continue-on-error: true`, which "Prevents a job from failing when a step
fails" ([workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax)).
The documents and the ruleset are read when the file is written; **quality-ci's `api` check** reads them again on
`--check` (doctor `generated-ci`), so a document added, moved or deleted since makes the file stale. With no
document or no ruleset, the step is a `# ... not covered — <why>` comment, never a step that
passes. The versions are pinned in `scripts/lib/api-spec.sh`; the verifier runs whatever the project
installed.

**The probe no longer calls an OpenAPI document coverage.** It listed `covered:
api-compatibility <document>`, so ignite would never have proposed api-compatibility for exactly
the projects that can now be checked. A document is what the checkers read, not a tool that covers
the dimension. The `surface: api` line stays.

**Left open, in ROADMAP.md Phase 91:** spec-versus-code drift as a standing test. No one tool for
.NET, TypeScript/Node and Python does it deterministically without running the service: the
contract tools the requirements file names (Prism's proxy, Schemathesis, Dredd) send HTTP to a
running app. For code-first projects the document can be regenerated from the code
(ASP.NET Core's `Microsoft.Extensions.ApiDescription.Server` at build time, FastAPI's
`app.openapi()`, NestJS's `SwaggerModule.createDocument()`), and a `git diff --exit-code` on it is
deterministic; that route needs a command each project declares, and is not built here. GraphQL
stays out of scope: Spectral reads OpenAPI and AsyncAPI.

`tests/scripts/api-spec-lint.test.sh` tests each case in real repositories with stubbed tools,
and the missing-tool cases with the real PATH; `tests/mutants/api-spec-lint.tsv` breaks each rule.

## Scheduled readings get a home (2026-11-07)

*Update, 2026-11-10: the GitHub issue per failing scheduled dimension, "not built here" below, is built (§ A failed scheduled run opens an issue).*

ROADMAP.md Phase 87 Wave 3b item 1b: "a job per dimension, a file per cadence". A per-phase
reading lives in its task file, which reaches the metadata branch by pull request. A nightly or
weekly reading comes from a scheduled CI run that has no task, so until now it had nowhere to
go: `scripts/dependency-audit.sh` (§ The dependency audit, nightly) printed supply-chain's and tech-debt-freshness's lines
and stored nothing, the profile drew every scheduled dimension hollow, and quality-topology-check's `scheduled` check refused
`enforce` on them. Marc's options paper (2026-11-07, kept outside the repo) compared five homes:
a daily PR into the metadata branch, a separate readings branch, Actions artifacts, git notes,
and commit statuses. Built in 19.23.0.

Decided 2026-11-07 (Marc):

- **D1. Readings live on their own branch, `sparkle-readings`.** An orphan branch (no history
  shared with any other, so it never merges anywhere), never protected, append-only, one file
  per dimension: `readings/<id>.tsv`. A record step at the end of each scheduled run appends
  that run's reading, with its run id and date, and pushes. When the push is refused because
  another run pushed first, it fetches and appends again on top. There is no `concurrency`
  group: a group cancels "any existing `pending` job or workflow in the same concurrency group"
  by default ([workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax)),
  which would drop a weekly run queued behind a nightly one. The step never touches a protected
  branch, so the rule that Sparkle never commits or merges locally into a protected branch (`context/branch-routing.md`) holds. `scripts/quality-profile.sh` reads
  the branch with plain `git show`, as it reads task files. *Why:* the only option that keeps
  that rule, stays fresh without a human merging something every day, keeps history for the
  trends Wave 3a and Wave 4 need, and keeps the profile plain git and offline.
- **D2. Freshness is judged against `--as-of <date>`, which the caller passes.** Never the
  commit date (its author sets it) and never the machine's clock read inside a script. The date
  is printed in the output, so the same inputs give the same bytes, and a past verdict can be
  replayed by passing a past date.
- **D3. quality-topology-check's `scheduled` check narrows; it is not removed.** `enforce` on a dimension the registry runs nightly,
  weekly or at release is allowed only when the generated scheduled workflow that runs it exists
  and `scripts/quality-ci.sh --check` passes. Otherwise quality-topology-check's `scheduled` check still refuses, and says why. `advise`
  is always allowed. *Why:* a project with no scheduler, or a dimension nothing can run on a
  schedule, would be hollow every few days and fail every verdict.

**The record step: `scripts/readings-record.sh`.**

```
readings-record.sh --date <YYYY-MM-DD> --run <run-id> --from <file> [--from <file>...] <id>...
```

It takes, from the checker's printed output, the one § Evidence lines evidence line for each id, and appends
one line per id to `readings/<id>.tsv`, tab-separated:

```
<date> TAB <run> TAB <commit> TAB <id> | <mode> | <checker> | <measured> | <threshold> | <result>
2026-11-07	19283746	<40-hex commit id>	supply-chain | enforce | scripts/dependency-audit.sh | 0 | 0 | pass
```

`date` is the run's UTC date; `run` the GitHub Actions run id (`github.run_id`, "A unique number
for each workflow run within a repository. This number does not change if you re-run the
workflow run", [contexts](https://docs.github.com/en/actions/reference/workflows-and-actions/contexts)),
or any name made of letters, digits, `.`, `-` and `_` when a person records by hand; `commit` the
full id of the project commit the run measured (HEAD of its checkout); the rest the evidence line
word for word. The format, the branch name and the reader of the stale limits are in one sourced
file, `scripts/lib/readings.sh`, which the record step, the profile and quality-registry-check's `stale` check all use.

- **My call; flagged.** It builds the commit with a temporary index (`git read-tree`,
  `update-index`, `write-tree`, `commit-tree`) and pushes `<commit>:refs/heads/sparkle-readings`,
  never with a force. The working tree and the checked-out branch are never touched. The "rebase"
  on a refused push is a fresh append on the new tip: the step only adds lines at the end of a
  file, so it cannot conflict. It tries 5 times, then fails.
- **My call; flagged.** Every line it is given is recorded, `not covered` ones too. The profile
  counts only `pass` and `fail` as readings; a run that could not measure shows as the reading
  ageing, which is the honest picture.
- **My call; flagged.** It refuses, and pushes nothing, when an id has no line or two lines in the
  output, when a line is not in the shape of § Evidence lines, or when `--date` is earlier than the last line in
  that file. A file stays in date order, so "the last pass or fail line" is also the newest.
- **My call; flagged.** Exit 0 recorded; 1 recorded, but an enforced line failed or was not
  covered, so the scheduled run shows red (an advise line never does); 2 nothing recorded. The GitHub issue of § The CI generator, per failing dimension, is not built here (it needs `issues: write`); the red run is
  the signal until then.
- **My call; flagged.** The commit's identity is the checkout's git `user.name` and `user.email`
  when set, else `Sparkle readings <sparkle-readings@localhost>`. Nothing reads it; the run id is
  what says where a reading came from.

**The scheduled workflow.** `scripts/quality-ci.sh` writes it beside the per-pr file, rather than
a second generator: it already holds the effective topology, the pin, the secret check and the
hashes, and `/sparkle:ignite` and `/sparkle:doctor` `generated-ci` already run it. One file per cadence,
`sparkle-quality-nightly.yml` and `sparkle-quality-weekly.yml`, written only when an enforce or
advise dimension at that effective cadence has a script that can run unattended, and removed
when none does. Its code is one section of the script (`scheduled_runner` to `sched_check`),
apart from the per-pr code, which only stops listing a dimension a scheduled file runs.

```yaml
name: Sparkle quality (nightly)

on:
  schedule:
    - cron: '17 3 * * *'
  workflow_dispatch:

permissions:
  contents: write

jobs:
  readings:
    name: nightly readings, recorded on sparkle-readings
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          path: project
      - name: Check the SPARKLE_TOKEN secret        # as the verdict job's (§ Sparkle on the CI runner, and the verdict step)
      - name: Sparkle at v19.23.0                   # path .sparkle-plugin, persist-credentials: false
      - uses: actions/setup-go@v7
        with:
          go-version: stable
      - name: Install OSV-Scanner v2
        run: go install github.com/google/osv-scanner/v2/cmd/osv-scanner@latest
      - name: scripts/dependency-audit.sh
        working-directory: project
        run: |
          export PATH="$(go env GOPATH)/bin:$PATH"
          bash ../.sparkle-plugin/scripts/dependency-audit.sh . > ../dependency-audit.out || true
          cat ../dependency-audit.out
      - name: record
        working-directory: project
        env:
          RUN_ID: ${{ github.run_id }}
        run: bash ../.sparkle-plugin/scripts/readings-record.sh --date "$(date -u +%Y-%m-%d)" --run "$RUN_ID" --from ../dependency-audit.out supply-chain tech-debt-freshness
```

- **Permissions: `contents: write`, and nothing else.** Naming one permission sets every other
  to none: "If you specify the access for any of these permissions, all of those that are not
  specified are set to `none`"
  ([workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax)).
  The `contents` row reads "Work with the contents of the repository", and its example is that
  `contents: write` lets an action create a release (same page). **Not confirmed:** that a `git
  push` with `GITHUB_TOKEN` needs exactly `contents: write`; no page read says it in those words.
  It is the narrowest permission that page names for writing the repository's contents. Also
  **not confirmed:** whether an organisation's policy can stop a workflow from raising its token
  to `contents: write`. A personal-account repository's token "only has read access for the
  contents and packages scopes" by default, and the workflow's `permissions` key can change that
  ([Actions settings](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository)).
- **The push uses the project checkout's own token.** `actions/checkout` v4: "The auth token is
  persisted in the local git config. This enables your scripts to run authenticated git
  commands" ([actions/checkout](https://github.com/actions/checkout)). The project checkout keeps
  that default; the Sparkle checkout keeps `persist-credentials: false`, as in § Sparkle on the CI runner, and the verdict step. "Events
  triggered by the `GITHUB_TOKEN` will not create a new workflow run"
  ([GITHUB_TOKEN](https://docs.github.com/en/actions/concepts/security/github_token)), so the
  push starts no other workflow.
- **My call; flagged.** The project is checked out into `project/`, not the workspace root. The
  Sparkle checkout has to be "under $GITHUB_WORKSPACE" (§ Sparkle on the CI runner, and the verdict step); at the root the audit would read
  it as part of the project: its files are untracked and not ignored, so OSV-Scanner's `-r` and
  the unlocked-manifest check would scan Sparkle's own files.
- **My call; flagged.** OSV-Scanner is installed with `go install`, after
  [`actions/setup-go`](https://github.com/actions/setup-go) at the major version its README shows
  (`@v7`), `go-version: stable` (its README lists "Aliases: `stable`, `oldstable`"). The module
  path's `/v2` pins OSV-Scanner's major version, which `dependency-audit.sh` checks again. The
  README does not say the action puts `GOPATH/bin` on `PATH`, so the step adds it itself.
- **My call; flagged.** The audit's exit code is ignored (`|| true`) and its output kept in a file;
  the record step decides the run's result. A checker that died prints no evidence line, and the
  record step then refuses (exit 2): the run goes red and nothing is recorded.
- **Schedule.** Nightly at 03:17 UTC, weekly on Monday at 03:17. "By default, scheduled
  workflows run in UTC" ([workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax));
  they "run on the latest commit on the default branch", "can be delayed during periods of high
  loads", "some queued jobs may be dropped", and "in a public repository, scheduled workflows
  are automatically disabled when no repository activity has occurred in 60 days"
  ([events](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows)).
  Each of those shows up as a missing line, so as a stale reading: hollow, honestly.
  `workflow_dispatch` is there so a human can take the first reading by hand ("To enable a
  workflow to be triggered manually, you need to configure the `workflow_dispatch` event", same
  page).
- **My call; flagged.** Which script runs a dimension unattended is one table in the generator,
  `scheduled_runner`: today supply-chain and tech-debt-freshness, both by `dependency-audit.sh`
  (tech-debt-freshness's registry checker is `scripts/lib/deps-dev.sh`, a sourced file, so the
  registry's checker cannot be called directly). A nightly or weekly dimension it does not name
  stays "not covered" in the per-pr file. A registry field would have been one more field for
  quality-registry-check's `fields` check to check and every reader to skip, for two rows.
- **Release.** No release-cadence dimension has a checker, so no release file is generated.

**`--check`** gains quality-ci's `scheduled` check for each scheduled file, and quality-ci's `files` check learns the scheduled files. Nothing in a
scheduled file comes from the project's commands, so its whole body can be compared with what
this Sparkle generates now, not only its parts: quality-ci's `scheduled` check fails on any difference (a different pin is
reported as quality-ci's `pin` check), after `header`'s header, `edited`'s hand edit and `stale`'s stale topology. quality-ci's `files` check fails on a
scheduled file the topology asks for that is missing, and on one it does not ask for. quality-ci's `verdict` check now
also wants the verdict step's `--as-of`.

**`--as-of` in CI.** The verdict step runs `quality-ci-verdict.sh ... --as-of "$(date -u
+%Y-%m-%d)"`: the UTC date the runner reads when the step starts, written into the step, passed
explicitly, and printed (`quality-ci-verdict: as of <date>, the run's UTC date`, and `(as of
<date>)` on the verdict's last line). The `github` context has no run start time (its table has
no such property, [contexts](https://docs.github.com/en/actions/reference/workflows-and-actions/contexts)),
and the pull request's head commit date is not allowed: its author sets it.
`quality-ci-verdict.sh` requires `--as-of`. `/sparkle:go status`, the trust package and ignite's
first profile pass today's UTC date the same way.

**The profile.** A chosen dimension (enforce or advise) whose effective cadence is nightly or
weekly is read from `sparkle-readings`: `origin/sparkle-readings` first, then a local branch of
that name (`lib/metadata-branch.sh`'s `mb_commit`), `readings/<id>.tsv`. Lines dated after
`--as-of` are left out; of the rest, the last `pass` or `fail` line is the reading. Its age is
`--as-of` minus its date, in days, worked out by arithmetic (no `date` command, whose flags
differ between GNU and BSD). Older than the limit is hollow, `stale: read <date>, <n> day(s)
before <as-of>; a nightly reading counts for 2`; no branch, no file, or no pass or fail line is
hollow with its reason. Its `from` is `readings:<date>:<run>`. A line the profile cannot read
fails the profile (exit 1), as a bad task file does: the branch is unreviewed, so a bad line
fails loudly rather than reading as no reading. A reading on the branch counts as "measured" for
The rule. of § The verdict in the generated CI `--as-of` is required whenever a nightly or weekly dimension is chosen (exit 2
without it); with none chosen it is optional, so a project that never turns one on calls the
script as before.

**How stale is too stale, and where it lives.** In the registry, as § The sparkle profile: where said: a `stale_after:`
block in `context/quality-registry.yaml`, one row per scheduled cadence, the same for every
project. nightly `2 days`, weekly `14 days` ("twice the cadence" in § The sparkle profile, first part, D2), release
`2 releases`. Not in the topology: a project could otherwise loosen its own freshness and pass a
verdict on old readings, the reason § Scout's context budget comes from origin/HEAD reads budgets from `origin/HEAD`.
`quality-registry-check.sh` `stale` holds the block: each of nightly, weekly and release once,
`<n> days` or `<n> releases` with n from 1, nothing else. Release is defined, not judged:
counting releases needs the project's release tags, and no release-cadence dimension has a
checker, so a chosen release dimension reads hollow, "no release reading". A day is counted
inclusively: a nightly reading taken on the 5th still counts on the 7th, and is stale on the 8th.

**quality-topology-check's `scheduled` check, narrowed.** For each `enforce` dimension the registry runs nightly, weekly or at release:
its effective cadence must be nightly or weekly; `.github/workflows/sparkle-quality-<cadence>.yml`
must exist under the current directory and list it (`#   runs: <id> (`); and `quality-ci.sh
--check` must pass. Each failure is its own message, ending in "set it to advise ... or off". The
registry's cadence still decides whether the rule applies, so a `cadence: per-phase` override is
still refused (no job is generated for it). quality-topology-check's `scheduled` check runs `quality-ci.sh --check`, and `--check` reads
the topology, so `quality-ci.sh` asks for a mode of its own, `--ci-rows`: the `--effective` rows
with every rule but quality-topology-check's `scheduled` check. The generator needs it anyway: writing the scheduled file is what makes
quality-topology-check's `scheduled` check pass, so it cannot wait for quality-topology-check's `scheduled` check. Every other reader still asks `--effective`, where quality-topology-check's `scheduled` check
holds.

**Fixed: the count.** ROADMAP.md and § The generated CI, first part said 28 dimensions have a CI cadence, 5 of them
nightly. The registry has 27, 4 nightly (supply-chain, tech-debt-freshness, flake-detection,
model-cost-drift): licence-compliance moved from nightly to per-phase in § Licence compliance, read from the SBOM. The registry is
right; the count in § The generated CI, first part was right on the day it was written and now carries a note.

**Vendor neutrality, declared.** The scheduled file is GitHub Actions only, like the per-pr file (§ The generated CI, first part and
§ Sparkle on the CI runner, and the verdict step), and adds one more GitHub mechanic, the `schedule` event. The record step is plain git: any
CI that can push a branch, or a person, can run it (`readings-record.sh --date <today> --run
manual-1 ...`), because `sparkle-readings` is not protected.

**Tamper, said plainly.** Anyone with write access can push a made-up reading; nobody reviews it.
A ruleset on the branch can stop history being rewritten or the branch deleted ("Block force
pushes", "Restrict deletions";
[ruleset rules](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/available-rules-for-rulesets)),
but must not use "Restrict updates", which lets only bypass users push at all. Sparkle does not
set that up or check it. The run id on each line lets a reader trace a reading to its run.

**Not built here.** the GitHub issue of § The CI generator, per failing scheduled dimension (built in § A failed scheduled run opens an issue); flake
detection, the tech-debt trend and the mutation sweep, which now have a home to write to (ROADMAP.md Phase 87
Waves 3a and 4); and judging release readings.

**Tested in real repos with a bare origin**: `tests/scripts/readings-record.test.sh` (append,
orphan branch, exit codes, refusals, a push race through a pre-push hook) and
`tests/scripts/readings-branch.test.sh` (`--as-of`, fresh and stale per cadence, replay, same
bytes, a bad line, quality-topology-check's `scheduled` check, the scheduled file and quality-ci's `files`, `verdict`, `pin` and `scheduled`, the verdict, quality-registry-check's `stale` check).
`tests/mutants/readings-branch.tsv` breaks each rule.

## Agent rules picked by a script (2026-11-08)

*Update, 2026-11-10: 56b is built: the paste is § Agent rules pasted into the dispatch, the index's hash check is § The rules index proves itself current by hash and the commit check is § The rules a dispatch carried.*

**The gap.** Every agent picks its own `.sparkle/agent-rules/` files from the index
(`context/agent-rules-loading.md`), and nothing records which ones it was given. So no later step
can tell whether a rule was in front of the agent, and Phase 22 cannot rank a rule on the tasks it
was used on. ROADMAP.md Phase 56's last item asks for the lenses' answer (§ The lenses are pasted): a script picks,
the dispatch carries the text, and the hook logs what it carried. This section is the first half,
56a. The second half, 56b, pastes the block into each dispatch and adds a commit-guard check.

**What was built.** `scripts/agent-rules-select.sh` reads `.sparkle/agent-rules-index.md`, matches
its glob, path and topic tables against the changed files and the task, and lists the rules,
priority first, then path. `--inject` prints a `=== RULES <n> ===` block holding a
`=== RULE <rule> sha256:<hash> ===` block per rule (`scripts/lib/rules-block.sh`, on
`scripts/lib/lens-block.sh`'s canonical text and hash). `hooks/dispatch-record.sh` re-hashes each
pasted rule and appends `rules=<rule>:<hash>:ok|altered,...`, or `rules=none`, as the last field.

**The decisions.**

- **Stale means "not what the indexer would build now", checked by rebuilding.** The selector
  copies `.sparkle/agent-rules/` to a temp folder, runs `scripts/rules-index.sh` there and compares
  the two indexes, all but the `Generated:` line. **My call; flagged.** The preflight's freshness
  check compares file times (`context/agent-rules-loading.md` § Index Freshness), but a fresh clone
  or checkout sets every file's time, so the same commit could pass on one machine and fail on
  another. Rebuilding gives one answer per commit and catches a hand edit to the index too. The
  cost: it reads every rule file, not only the ones the index names, and runs the safety guard on
  each, which took about 4 seconds for one rule on a loaded Windows machine. A faster way, if that
  cost bites, is a hash of the rule files written into the index by the indexer.
  **Replaced by § The rules index proves itself current by hash (19.25.0):** the index now carries that hash, and the selector no longer
  rebuilds.
- **No rule files at all selects nothing and exits 0.** Rules are optional (preflight's first step of
  the freshness check skips with none), so a project with none is not an error. A missing index
  with rule files present is, exit 1.
- **Glob matching is git-ignore style.** A glob with no `/` is tried against the file name at any
  depth; `*` and `?` stop at a `/`, `**` spans folders, `{a,b}` is either, case-sensitive. **My
  call; flagged.** `context/agent-rules-loading.md` only says "check file extension against glob
  patterns", and its example `*.ts` matching `src/utils/auth.ts` needs the file-name rule. Git's
  rules for a pattern with no slash, for `*`, `?` and for `**` are the same
  ([gitignore, pattern format](https://git-scm.com/docs/gitignore#_pattern_format)); `{a,b}` is
  not git's, and is added because a rule's own frontmatter example can use it
  (`scripts/lib/rule-frontmatter.sh` already keeps a brace glob as one token).
- **A path matches at a folder boundary.** `src/auth/` matches `src/auth/login.ts` and
  `pkg/src/auth/x.ts`, never `src/oauth/x.ts`; `src/auth` never matches `src/auth.ts`. **My call;
  flagged.** The loading doc says "path contains", which would load an auth rule for every OAuth
  file.
- **A topic matches whole words, any case, in the task's title and `## Task Description` only.**
  **My call; flagged.** The loading doc says "your task description". The rest of a task file (the
  spec, the plan, the ledger) names many things the task is not about, and "auth" inside "author"
  is not a match. A task file with neither part is refused (exit 2), not read as "no topics": a
  silent miss is the failure this phase exists to remove. With no `--task`, topics cannot match,
  and stderr says so.
- **The rules block has a count, the lens block has none.** The hook counts inner blocks only
  inside a complete outer block holding exactly the declared number, so a cut-off paste records
  nothing rather than a short list that reads as complete. An empty block records `rules=none`,
  so "handed no rules" differs from "handed no block". **My call; flagged.** 56b's check will
  compare the field with the selector's list either way; the count makes the record honest on its
  own.
- **A rule is named by its path under `.sparkle/agent-rules/`, and a path with any character but
  letters, digits, `.`, `_`, `/` and `-` is refused (exit 2).** The name goes into a comma- and
  colon-separated log field, so a comma or colon would forge an entry. Refusing tells the author to
  rename the file instead of the rule silently going unrecorded.
- **`rules=` comes last on the log line.** The lens and report fields keep their places and bytes,
  and a line with no rules block is exactly what it was before; every reader finds fields by key.

**Not built here (56b).** Nothing calls the selector. The agents' own rule-loading steps stay; the
commands that dispatch them do not paste the block; no commit-guard check reads `rules=`.

**Tested**: `tests/scripts/agent-rules-select.test.sh` (usage, a missing, stale and current
index, retired and rejected rules, each matching rule with its control, order, `--inject`'s hash
and empty block) and the `rules:` cases in `tests/hooks/dispatch-record.test.sh`.
`tests/mutants/rules-select.tsv` breaks each rule.
## The git outcome questions (2026-11-08, 19.24.0)

Phase 22 asks where Sparkle learns, from outside its own inference, whether a task went wrong.
The cheapest answer is git: was the task's commit reverted, or were its files fixed again soon
after? `scripts/outcome-git.sh` asks that and nothing else. It is a report: it ranks no rule
and touches no `evidence_count` (that is the next Phase 22 item, which needs Phase 56's rule
log). The plan view is the one place it is shown.

**How a task is tied to its commits.** Nothing Sparkle writes names a task's merge commit: the
close-out is written before the pull request is opened, so it cannot, and the task file's
`**Merge Commit**:` line exists only for a local merge and is the session's own word. What git
does record is the commit that brought `.sparkle/completed/<slug>-closeout.md` onto the
metadata branch. In the default collapsed routing (`pr_target == metadata_branch`,
`context/branch-routing.md`) the close-out rides the task's own pull request, so on the
branch's first-parent line that commit is the task's merge or squash commit. Its commits are it
and the ones it brought in; its files are what it changed against its first parent.
**My call; flagged.** It is the only tie that git records rather than a model; where it does
not hold, the script says `unknown` instead of guessing: split routing (the close-out lands
through `sparkle/admin`, apart from the code), a fast-forward, or a rebase merge whose
last commit holds only the close-out. A rebase merge whose last commit also holds code is read
as that one commit, an under-count git gives no way to detect.

**`.sparkle/` is not the task's code.** Every close touches Sparkle's own records, and later
bookkeeping touches them again; counting those would make every task look re-fixed.
**My call; flagged.**

**Which commits count.** A revert is a later commit whose message carries git revert's
`This reverts commit <id>` (https://git-scm.com/docs/git-revert: the full id by default, an
abbreviated one with `--reference`), matched by prefix of 7 or more hex digits against the
task's commits. A fix is a later non-merge commit whose subject has the Conventional Commits
type `fix`, with any scope and `!`, in any case (https://www.conventionalcommits.org/en/v1.0.0/
rules 1 and 15: types are not case-sensitive), the convention `context/pr-conventions.md` names.
`hotfix:` counts too: it is not a Conventional Commits type, but it is common, and a commit
calling itself a hotfix is a fix. **My call; flagged.**

**The window and the date.** `--days 14` by default: two weeks is long enough for a follow-up
fix to land after a release or sprint review, and short enough that ordinary later work on the
same files is not read as a fix of this task. **My call; flagged.** Days are UTC days of git's
committer date; the window runs from the landing day to the landing day + N, inclusive.
`--as-of <date>` is required and means the end of that UTC day: a commit dated after it is not
seen, so the same repository and date give the same line however many commits arrive later,
and the window has closed only when `--as-of` is on or after its last day. Before that, a task
with no finding reads `open`, never `clean`. Nothing reads the clock (the § Scheduled readings get a home rule).

**Which tasks are closed.** Every close-out a first-parent commit ever added, not only those on
the tip: reverting a task's merge deletes its close-out too, and that is the case to report. A
task that landed after `--as-of` was not closed as of that date, so a full run leaves it out and
`--slug` prints `not-closed`. Phase close-outs (`<slug>-phaseN-closeout.md`) are not tasks.
**My call; flagged.**

**Shown in the plan view; Marc chose 2026-11-08.** The first cut showed it in
`/sparkle:reflect`, but reflection runs before `/sparkle:close`, and so before any merge: the
line would almost always have said `not-closed`. The plan view is read after merges, so
`scripts/scout-ready.sh --outcomes --as-of <date>` adds a twelfth column, opt-in the way
`--checks` is, and `/sparkle:go` passes it with today's UTC date and shows each value as a
fact for the human, not a step. One `outcome-git.sh` run answers for every closed task; a done
task it left out (landed after `--as-of`) is asked about by itself with `--slug`, which says
why. The column is outcome-git's result, ` — `, and its detail, in one field, so a reader of
the first word gets the verdict and the rest names the commit and files to look at.

**A reverted task shows its outcome on a row that is no longer done.** Reverting a task's merge
deletes its close-out, so the plan view reads it `ready` (or `blocked`) again; the outcome
column still says `reverted — …` there, because that is the one case where the row's state
alone would hide why. Every other row that never closed is `-`. **My call; flagged.**

**Tested in real repos**: `tests/scripts/outcome-git.test.sh` builds dated merges, squash
merges and reverts, with a control for each rule (a revert after the window or after `--as-of`,
a fix on other files, a `feat:` or `fixture:` subject, a fix dated before the merge, the task's
own fix commit, a fix on `.sparkle/` only). `tests/scripts/scout-ready.test.sh` cases O1-O9
check the column: each value, `-` without the flag, the flag refused without `--as-of`, and a
fix on another file as a control. `tests/mutants/outcome-git.tsv` breaks each rule and the
column.
## Scout's quality check reads `quality.md` from origin/HEAD (2026-11-08)

§ Scout's context budget comes from origin/HEAD moved `budget`'s context budgets to `origin/HEAD` and named the same hole in Scout's `quality` check ("Not fixed
here"). `scripts/scout-graph-check.sh` `quality` ran `quality-topology-check.sh` over
`<root>/.sparkle/quality.md`, the working tree's copy. Take a default branch whose `quality.md`
enforces a dimension nothing checks (quality-topology-check's `enforce` check refuses it). A task branch that set that dimension to
`off` in its own copy, or deleted the file, got its graph past Scout's `quality` check, and the plan went ahead under
a topology nobody had merged. Marc decided 2026-11-07 to read it from `origin/HEAD`, as the
budget is read.

- **D1. Scout's `quality` check checks `origin/HEAD`'s `quality.md`.** A new function in the gate, `g16_topology`,
  calls `mb_base_quality` (`scripts/lib/metadata-branch.sh`, § A change is judged by the base's quality rules, D2). That function writes the
  `.sparkle/quality.md` on the metadata branch (`origin/HEAD` when its config names none; § A change is judged by the base's quality rules,
  changed 2026-11-13) to a temp file (`mktemp`, removed by an `EXIT` trap), and
  Scout's `quality` check hands that file to `quality-topology-check.sh`. commit-guard `lenses-delivered` and the standards report
  check already read through `mb_base_quality`, so the three cannot disagree about which copy is
  the project's. The Scout's `quality` check lines name it `origin/HEAD (<id>)'s .sparkle/quality.md`, not the temp
  path. *Why:* changing the default branch's `quality.md` takes a merged PR, as in § The metadata branch's name comes from origin/HEAD and § Scout's context budget comes from origin/HEAD.
- **D2. `--quality` is gone.** It let a caller check any file in place of the project's. No
  command or context file passed it (`context/scout.md § Write the graph and gate it` runs the gate with no flag); only
  `tests/scripts/scout-graph-check.test.sh` and `tests/quality/fixture-topologies.test.sh` did. A
  caller that passed the working tree's file, or one of its own, would reopen the hole, so it goes
  the way of `--config` (§ Scout's context budget comes from origin/HEAD, D2): an unknown flag, exit 2. The tests now commit their topology
  and point `origin/HEAD` at it, or run with no remote.
- **D3. The gate says which copy it checked.** One line, `quality   <where>`, after the
  `budgets` line, on a pass and on a fail: `read from origin/HEAD (<id>)'s .sparkle/quality.md`,
  `none: ...` and why, or the working tree's file when there is no remote. `--drift` reads no
  topology and prints no such line.

What each case is now:

| Case | Scout's `quality` check |
|---|---|
| `origin/HEAD` has a `quality.md` | That copy is checked |
| `origin/HEAD` has none | Nothing to check, whatever the branch's copy says |
| No `origin` remote at all | The working tree's `quality.md`, when there is one, as before |
| An `origin` remote, but `origin/HEAD` is not set | Exit 2: `origin/HEAD is not set, so the quality rules cannot be read from the default branch -- run: git remote set-head origin --auto` |
| The working tree or the task branch edits `quality.md` | Not read (with a remote) |
| `--quality <file>` | Unknown flag, exit 2 |

Further calls, not settled by the item:

- **My call; flagged.** No `origin` remote reads the working tree's `quality.md`, where the budget of § Scout's context budget comes from origin/HEAD
  takes its default. That is the call of § A change is judged by the base's quality rules for the same file (`lenses-delivered` and the standards report
  check), and Scout's `quality` check reads through the same function, so the three agree. The budget's default is a
  cap a branch cannot lift; "no topology" is not a cap: it would stop Scout's `quality` check checking a topology the
  project wrote, in the one setup that has no other copy. A remote is set in `.git/config`, which
  no commit carries, so a task branch cannot remove one to get its working tree read.
- **My call; flagged.** No `quality.md` on `origin/HEAD` is nothing to check, as the item said,
  not a check of the registry defaults. `mb_base_quality` writes an empty `dimensions:` file in
  that case, which `lenses-delivered` needs (it must know each lens's mode); Scout's `quality` check has nothing to ask of the
  defaults, so it looks whether `origin/HEAD` has the file and skips the check when it does not.
- **My call; flagged.** `--quality` is removed, not kept. Keeping it would leave the gate a flag
  that swaps the file it judges, which § Scout's context budget comes from origin/HEAD, D2 ruled out for the budgets. It had no caller outside
  the tests. `tests/mutants/fixture-topologies.tsv`'s `g16-missing-quality-file-passes` broke the
  check on that flag's file; it is replaced by `g16-quality-flag-accepted`.
- **My call; flagged.** An `origin` remote with no `origin/HEAD` is exit 2 from Scout's `quality` check as from Scout's `budget` check. In
  most graphs Scout's `budget` check stops first with the same fix; a graph whose model Scout's `budget` check does not know reaches Scout's `quality` check,
  which then stops on its own.

Not fixed here:

- **quality-topology-check's `scheduled` check reads the workflow files from the current directory.** `quality-topology-check.sh` `scheduled`
  looks for `.github/workflows/sparkle-quality-<cadence>.yml` under the directory the gate is run
  from, which is the working tree. A branch cannot switch a dimension off through it (quality-topology-check's `scheduled` check only
  refuses an `enforce`), but it could add a workflow file that lets an enforced scheduled
  dimension past Scout's `quality` check before that workflow is merged. It matters only once a default-branch
  topology enforces a scheduled dimension the default branch has no workflow for.

`tests/scripts/scout-graph-check.test.sh` holds the cases (search `§ Scout's quality check reads`), one of them in a real
clone of a bare origin, and `tests/mutants/scout-graph-quality-origin-head.tsv` breaks each rule; the Scout's `quality` check rows in
`tests/mutants/fixture-topologies.tsv` now name the new lines.
## A full licence read names its ecosystems (2026-11-08)

§ Every ecosystem in the repo is read left a full read's last line as the bare count, `licence: <N> violation(s) among <M>
component(s)`, because `scripts/quality-evidence.sh` read a count line only in that exact form. A
partial read named every ecosystem read and not read, through its `not covered — <why>`, which
the evidence line copies; a full read's evidence line said only `scripts/licence-scan.sh` and a
count. A pass over a Node-and-.NET repo looked the same as a pass over Node alone.

What changed:

- `scripts/licence-scan.sh` ends a full read with
  `licence: <N> violation(s) among <M> component(s) — read: <ecosystems>`. The partial-read line,
  the `read:` line per ecosystem above it, `skipped` and the exit codes do not change. A full read
  always names at least one ecosystem: no component at all is already `not covered`.
- `scripts/quality-evidence.sh` reads that form, and only that form, and writes the list into the
  evidence line:
  `licence-compliance | enforce | scripts/licence-scan.sh — read: node, dotnet | 0 | 0 | pass`.

Calls made while building:

- **My call; flagged. Order and separator.** The ids from `context/licence-sbom-tools.md`'s table,
  in the table's row order, `, ` between them (`node, dotnet`). That is the order the scan already
  reads SBOMs in and prints its `read:` lines in (`plan_sources` walks the table's rows), so it
  needs no sort of its own and does not depend on which SBOM was written first. `, ` is what the
  scan's other lists use (`joined`). The partial line's `; ` stays, because each entry there is a
  clause with its own count.
- **My call; flagged. The list goes in the checker field.** The evidence line has six fields and
  none was free. `measured` must stay a number: `scripts/quality-profile.sh` computes a distance
  from it, and `--render` prints it as `<measured> vs <threshold>`. `result` must stay exactly
  `pass` or `fail`: quality-evidence's `result` check and the profile read only those. A `quality_note:` line, as diff-coverage
  uses, sits outside the six fields, and `--render` and the profile never read it, so the trust
  package would not show the list. The checker field is read by nothing that parses it: the
  profile skips it, `scripts/quality-evidence.sh`'s checks do not check it, and `--render` prints it as it is, so the trust
  package now reads
  `` `licence-compliance` (enforce) — scripts/licence-scan.sh — read: node, dotnet — 0 vs 0: pass ``.
  The cost: `--render` prints the checker of a dimension's last phase, so
  a task whose phases read different ecosystems shows the last one's list. Each phase's own line in
  the ledger keeps its own.
- **My call; flagged. One form; the bare count line is not read.** What feeds this parse is the
  `licence-scan.sh` beside `quality-evidence.sh`, run live at the Sparkle-files update; an old Trust Ledger line on
  the metadata branch is an evidence line already written, read by `--render` and the profile,
  never by this parse. So a bare count line can only come from a scan that is broken or not the
  one shipped with this script. It reads `not covered — scripts/licence-scan.sh could not run
  (exit <rc>): <its line>`, as any count line this script cannot read does, never a pass (the compounding lens,
  fail closed). Sparkle has no backwards-compatibility rule yet (Marc is the only user).
- **My call; flagged. A malformed list is not a reading.** The list must be one or more ids of
  letters, digits, `.`, `_` or `-`, `, ` between them, and nothing after. An empty list, `,` with
  no space, a trailing `, ` or a space-separated list reads `not covered` like the bare form. The
  ids are not checked against the table here: the scan only prints ids it read from the table,
  and a second copy of the table's rules in this script would be a second list to keep in step
  (the context-economy lens).
- **Who else reads the line.** Nothing else. `git grep` over `agents/`, `commands/`, `context/`,
  `scripts/` and `templates/` finds the count line parsed only in `quality-evidence.sh`; the
  verifier runs `licence-scan.sh --needs-sbom` only, whose lines do not change.
- **Mutants.** `tests/mutants/licence-ecosystems-line.tsv`; the test that must go red is
  `tests/scripts/licence-scan.test.sh`. Seven breaks: the list dropped from the count line,
  reversed, joined with `,`; the list added to the partial line; the list not carried; any list
  accepted; the bare form accepted.
## Flake detection, nightly (2026-11-08)

*Update, 2026-11-10: the recorded install is built (§ One recorded install) and so is the GitHub issue (§ A failed scheduled run opens an issue).*

ROADMAP.md Phase 87 Wave 3a: "Flake detection (was Phase 63)". The other half of "Facts about the
test run" (§ Diff coverage per phase was the first). § Each testing technique, in or out put it in nightly CI because it re-runs the suite many
times; § Scheduled readings get a home gave a nightly reading somewhere to go. The registry's `flake-detection` entry had no
checker, standard or target. Built in 19.24.0 as `scripts/flake-scan.sh`.

Marc chose 2026-11-08: **the whole suite, 5 runs, exit codes.**

- **The reading.** Run the project's test command 5 times. Exit code 0 is a pass, any other a
  fail. The reading is how many runs disagreed with the rest: the smaller of the pass and fail
  counts. 5 passes or 5 fails is 0; 4 and 1 is 1; 3 and 2 is 2. Unit `count`, threshold `0`,
  direction `lower`, `default_mode: off`, cadence `nightly`.
- **What it does not say.** It does not name the test that flaked: it compares the suite's exit
  codes, not its tests. The registry's standard and the script's header say so.
- **Five failures are not a flake.** A red suite reads 0, with a line saying `every run failed:
  the suite is red, not flaky`. A red suite is the per-pr job's to report (the verifier's commands,
  § The generated CI, first part), not this dimension's.

Calls made while building it:

- **My call; flagged. Where the command comes from: `.sparkle/standards.md` § Test Execution
  Strategy, the first fenced block under its `Full Suite` heading, read from the checkout when
  the nightly step runs.** That is where the verifier takes its full-suite command
  (`context/build-steps/integration-verification.md` § The test run) and where `/sparkle:ignite`
  takes the per-pr file's `--test` (`context/ignite/quality-topology.md` § Offer the CI workflow), so no new config
  key. The per-pr file gets its commands as `--test`, `--build` and `--lint` arguments when it is
  generated; the scheduled file could not take them the same way, because § Scheduled readings get a home compares a
  scheduled file's *whole* body with what `--check` generates (quality-ci's `scheduled` check), and `--check` takes no
  commands. Reading the command at run time keeps "nothing in a scheduled file comes from the
  project's commands" true. The parse is `latency-apdex.sh`'s (§ Latency, read from a declared command): fences tracked everywhere,
  lines that are blank, a `#` comment or a `[placeholder]` left out, except that a placeholder is
  a `[` with no space after it, so a `[ -f x ] && ...` test line is kept (latency's parse drops it;
  a latency command is one line and rarely starts with one, a suite command may).
- **My call; flagged. No fallback.** The verifier falls back to discovering a command from
  `package.json`, `pyproject.toml` and the like when `standards.md` records none; that is a
  session's judgement. The script does not guess: no `standards.md`, or a Full Suite block still
  at its placeholder, reads `not covered`, naming where the command goes.
- **My call; flagged. The command runs as one `bash -e -c` script, from the repo root, with no
  input.** A two-line command stops at its first failing line, as it does in the per-pr job's
  run step: GitHub's default shell on Linux is `bash -e {0}`
  ([workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax),
  `defaults.run.shell`).
- **My call; flagged. Any non-zero exit code is a fail.** Runs that exit 1, 1, 2, 1, 1 all failed,
  so they read 0. Comparing the codes themselves would count a runner's two ways of reporting
  failure as a flake.
- **My call; flagged. A per-run timeout of 1800 seconds, `--timeout` to change it.** A run that
  does not finish is stopped with everything it started (its own process group, as
  `latency-apdex.sh` does), no further run is made, and the reading is `not covered — run <n> of 5
  did not finish within <s>s`: a hung run is neither a pass nor a flake. Five runs at the limit
  take 2.5 hours, inside the 6 hours a GitHub-hosted job may run ("Each job in a workflow can run
  for up to 6 hours of execution time", [limits](https://docs.github.com/en/actions/reference/limits)).
  The generated step passes no `--timeout`. `--timeout` is not an override: it changes no
  verdict, only how long a run may take before it is not covered.
- **My call; flagged. Exit 126 or 127 is `not covered`.** Those are the shell's "cannot execute"
  and "command not found". A command that cannot run on the runner would otherwise read as five
  failures, 0, a pass. The run's last output line is printed beside it.
- **My call; flagged. The suite's own output is never printed whole.** Each run's output goes to
  a temporary file; after a failed run the script prints only its last line, prefixed
  `run <n> of 5: last line:`. So no line the suite prints can pass for the evidence line
  `readings-record.sh` looks for (it refuses an id with two lines).
- **The evidence line and exit codes copy `dependency-audit.sh` (§ The dependency audit, nightly).**
  `flake-detection | <mode> | scripts/flake-scan.sh | <measured> | <threshold> | <result>`, the
  last line printed; `readings-record.sh` stores it unchanged. Off reads `not covered — off by
  default` (or `off in quality.md`) and n/a `skipped — <reason>`, and nothing runs. Exit 0 a pass
  (or off or n/a), 1 a fail, 2 on and not covered, or a usage error.
- **The nightly workflow.** `scheduled_runner` in `scripts/quality-ci.sh` names
  `scripts/flake-scan.sh` for `flake-detection`. It needs no setup step of its own, so the step is
  `bash ../.sparkle-plugin/scripts/flake-scan.sh . > ../flake-scan.out || true`, then the record
  step reads `--from ../flake-scan.out`. With supply-chain on too, one nightly file runs both
  scripts and records both. quality-ci's `files` and `scheduled` are unchanged and pass over it.
- **`stale_after`.** Nightly is `2 days` (§ Scheduled readings get a home), the same for every nightly dimension; quality-registry-check's `stale` check is
  unchanged. As § Scheduled readings get a home counts it, a reading taken on the 5th still counts on the 7th and is stale on
  the 8th.
- **`--propose` still does not recommend it.** Its rule (§ Licence compliance, read from the SBOM) wants a checker, a unit and a
  `per-phase` cadence; flake-detection is nightly, so it is listed under "Not yet checkable", as
  supply-chain is. Nothing in `quality-topology-check.sh` changed. `scheduled` now lets a project
  `enforce` it once the generated nightly file runs it and `--check` passes; before that it is
  refused, as § Scheduled readings get a home says.

**Not done; flagged.** The nightly runner has no install step. The per-pr file runs `--setup`
(`npm ci` and the like) before the tests; the scheduled file cannot (the same quality-ci's `scheduled` check reason), and
no section of `standards.md` or `technology.md` records an install command for a script to read.
A Full Suite command that needs dependencies installed first therefore fails all 5 runs on a
fresh runner and reads 0, with the red-suite line saying to check the command installs what it
needs. `dotnet test` restores its own packages; `npm test`, `bun test` and `pytest` do not. The
fix is a recorded install command both the per-pr `--setup` and the nightly step read, which is
a decision for Marc, not made here. Also not built: the GitHub issue of § The CI generator, per failing scheduled
dimension (§ Scheduled readings get a home left it too), and naming which test flaked.

*Note, 2026-11-08:* the install is done in § One recorded install (19.25.0): one `#### Install` block in
`standards.md`, written into the per-pr file by the generator and read at run time by
`scripts/recorded-install.sh` in the nightly file, which `flake-scan.sh --install` reads. The
red-suite line now says whether anything was installed.

**Tests and mutants.** `tests/scripts/flake-scan.test.sh` (a fake suite that exits by a counter
file: 5/0, 0/5, 4/1, 1/4, 3/2, 2/3, mixed non-zero codes, the threshold override, a hung run, a
missing and an unexecutable command, no `standards.md`, the placeholder, a two-line command, the
evidence line `readings-record.sh` parses, the registry row, quality-topology-check's `scheduled` check and `--propose`);
`tests/scripts/quality-ci.test.sh` (the nightly file's step and record line, no setup step, the
per-pr file, `--check`, quality-ci's `scheduled` check over an edited step, both scripts in one file, quality-topology-check's `scheduled` check with the file).
`tests/mutants/flake-detection.tsv` breaks each rule.
## The tech-debt trend, nightly (2026-11-08)

ROADMAP.md Phase 87 Wave 3a's "The tech-debt trend, `nightly`". tech-debt-freshness asks "Are
dependencies current, and is known debt shrinking?"; § The dependency audit, nightly read only the first half. This reads
the second: the TODO/FIXME count and the files over the size limit, as a trend, stored and
compared on the `sparkle-readings` branch § Scheduled readings get a home built. Built in 19.24.0 as
`scripts/lib/debt-trend.sh`, sourced and run by `scripts/dependency-audit.sh`.

Marc chose 2026-11-08:

- **D1. The same dimension.** No new dimension: tech-debt-freshness misses its target when
  either half misses, dependencies behind or debt not shrinking. The registry stays at 53.
- **D2. "Shrinking" is "no higher than about 30 days ago".** The debt count is compared with the
  stored reading closest to 30 days before `--as-of`. With no stored reading that old, the trend
  half is `not covered`, never a pass.

**The count.** `scripts/structure-scan.sh`'s own two numbers from a snapshot of the repo:
`TODO_MARKERS` (lines in tracked source files holding TODO, FIXME, HACK or XXX) plus
`LARGE_FILES` (tracked non-test source files over its `SOURCE_LINE_LIMIT`, 500 lines by
default). Nothing here counts a second way. The snapshot's `SCAN_DATE` line reads the clock; the
trend never uses it.

- **My call; flagged. "Closest to 30 days" is the latest stored date on or before `--as-of` minus
  30 days.** Day numbers come from `lib/readings.sh`'s `readings_days`, so a reading exactly 30
  days old counts and one 29 days old does not. Two lines on that date: the later one in the file.
  A reading 400 days old is used when nothing newer is old enough; with nightly runs the one
  picked is about 30 days old. A newer reading inside the window is never the one compared: a
  run 10 days ago would make "shrinking" mean "no higher than 10 days ago".
- **My call; flagged. Any line with a debt count can be the old reading, whatever its result.**
  For the first 30 nights every line reads `not covered` (no reading old enough yet), so a rule
  that took only pass or fail lines would never find one, and the trend would never start. The
  count is measured even when the line is not covered, and stored. A line with no counts (one
  recorded before 19.24.0) is passed over.
- **My call; flagged. A line on the branch that cannot be read makes the trend not covered**,
  naming the line, rather than being skipped. The profile fails on such a line (§ Scheduled readings get a home); the audit
  still prints its other reading, so it reports instead of dying.

**The shape: one line carries both halves, and a counts field carries their raw numbers.**

```
<date> TAB <run> TAB <commit> TAB <id> | <mode> | <checker> | <measured> | <threshold> | <result> [TAB <counts>]
2026-11-08	19283746	<40-hex commit id>	tech-debt-freshness | advise | scripts/lib/deps-dev.sh | 2 | 0 | fail	debt=41 todo=38 large=3 behind=0
```

- **My call; flagged. Measured is the packages behind plus the debt items added**
  (`max(0, now - then)`). The profile works out distance from `measured` against today's
  threshold and ignores the line's result (§ The sparkle profile, first part), so the one number has to say both halves. With
  the default threshold 0 it misses exactly when either half does, which is D1. Debt that fell
  counts as 0 added, never as a credit: shrinking debt does not offset a package behind. A
  project that raises the threshold to n allows n of the two together, not n of each.
- **My call; flagged. The raw numbers go in an optional fifth tab-separated field**, `counts`:
  `<key>=<n>` pairs one space apart, each key once (a lowercase key; n a whole number, at most 9
  digits, no leading zero). The six fields of § Evidence lines have no room: `measured` must be a number the
  profile can compare, and `result` is pass, fail, not covered or skipped. The checker prints a
  `<id> counts: ...` line, which `readings-record.sh` stores at the end of that id's line (at most
  one per id, checked against the shape, or nothing is recorded). `lib/readings.sh`'s
  `readings_split` accepts the field and checks it, so the profile and `--verdict` read the
  evidence part as before, and a line without counts reads as before. The field is general: a
  later scheduled checker that needs history (flake detection, say) can use it too.
- **Keys today:** `debt` (the compared number), `todo`, `large`, and `behind` when the
  dependency half was read.
- **My call; flagged. Either half not covered makes the line not covered,** naming both reasons
  when both are (`not covered — <dependency reason>; debt trend: <why>`). A known miss on one half
  with the other unread could have read `fail`, but its measured number would be a lower bound
  dressed as a reading. `not covered` fails closed: the profile reads it as no reading, so an
  enforced dimension goes hollow and the verdict counts it.
- **My call; flagged. The debt is counted before OSV-Scanner runs,** so a night OSV-Scanner or
  deps.dev cannot answer still prints and stores the count, and next month's comparison has it.

**How the nightly job reads past readings.** The scheduled workflow's `actions/checkout` fetches
one commit: "Only a single commit is fetched by default, for the ref/SHA that triggered the
workflow" (`fetch-depth` "Default: 1"; [actions/checkout](https://github.com/actions/checkout)).
So `sparkle-readings` is not on the runner until something fetches it; `readings-record.sh`
fetches it to append, after the audit. The audit fetches it the same way, first: `git ls-remote
--exit-code origin refs/heads/sparkle-readings`, then `git fetch origin
+refs/heads/sparkle-readings:refs/remotes/origin/sparkle-readings`, then `git show
<tip>:readings/tech-debt-freshness.tsv`. The checkout's persisted token makes the fetch
authenticated ("This enables your scripts to run authenticated git commands", same page). No
network beyond the git remote.

- **My call; flagged.** With an `origin` remote, only origin's branch counts: unreachable is not
  covered, never a fall-back to a stale local copy. With no `origin` (a run by hand in a clone
  with no remote), the local `sparkle-readings` branch is read.

**Where the code goes.** `scripts/lib/debt-trend.sh`, a sourced file like `lib/deps-dev.sh`, and
the dimension's second checker in the registry: quality-registry-check's `shared` check allows one dimension per checker path, and
`structure-scan.sh` is readability-complexity's (§ Structure readings per phase). `dependency-audit.sh` was already the
scheduled runner for tech-debt-freshness in `quality-ci.sh`'s `scheduled_runner` table, so that
table does not change.

- **My call; flagged. The workflow file does change, by one argument.** The trend needs a date
  to count back from, and no script reads the clock, so the audit takes `--as-of` and the
  generated step passes `--as-of "$(date -u +%Y-%m-%d)"`, as the verdict step does (§ Scheduled readings get a home). It
  comes from a new `runner_args` function beside `runner_path`, not from the `scheduled_runner`
  table, which another builder is extending in parallel. The audit and record steps each read
  the UTC date; a run that crosses midnight between them stores a reading dated a day after the
  date it counted back from, which moves nothing that matters. A nightly file generated by
  19.23.0 fails `--check` (quality-ci's `pin` check, its pin) until the generator is run again, as every release's
  does.
- **My call; flagged.** No `--as-of` makes the trend half not covered, not a usage error, so a
  hand run without it still prints supply-chain's reading. A malformed `--as-of` is a usage error
  (exit 2).

**The registry.** `checker: [scripts/lib/deps-dev.sh, scripts/lib/debt-trend.sh]`;
`default_standard` adds the trend; `default_mode: off`, `cadence: nightly`, unit `count`,
threshold `0`, direction `lower` unchanged. The evidence line's checker field stays the first,
`scripts/lib/deps-dev.sh`, so lines already stored match new ones.

**Not done.** `structure-scan.sh`'s line limit is its default 500; a project cannot set the
trend's limit (a changed limit would also make two readings incomparable). A structure-scan
failure, or output with no numbers, reads not covered; no test provokes either, as the script
has no test seam. The trend's own numbers are not drawn anywhere: the profile shows the one
measured value.

**Tests and mutants.** `tests/scripts/dependency-audit.test.sh`: real `structure-scan.sh` runs
and real readings branches (a bare origin written by the real record step from a second clone,
so the audit must fetch), with a reading 31 days old and the count lower, equal and higher; 30
and 29 days (the boundary); one 10 days old; none at all; an origin with no branch; an
unreachable origin; both-halves misses (deps fine + debt up; deps behind + debt down); the
control that neither a newer reading inside 30 days nor an older one is compared; a line with no
counts passed over and a not covered night's count used; a bad line; no `--as-of`; OSV-Scanner
failing while the debt is still counted; and a round trip through `readings-record.sh`.
`tests/scripts/readings-record.test.sh` (the counts line stored, and refused when malformed or
doubled) and `tests/scripts/readings-branch.test.sh` (the profile reads a line with counts, and
fails on bad counts; the nightly file passes `--as-of`). `tests/mutants/debt-trend.tsv` breaks
each rule.

## One recorded install, for the per-pr and the nightly workflow (2026-11-08, 19.25.0)

§ Flake detection, nightly left this open. The per-pr file ran an install (`npm ci` and the like) that `/sparkle:ignite`
passed as `--setup`; the scheduled file had none, because quality-ci's `scheduled` check (§ Scheduled readings get a home) compares a scheduled
file's whole body with what `--check` generates, and `--check` took no commands. So
`scripts/flake-scan.sh` ran a suite that needs installed dependencies 5 times on a bare runner and
read 0 flakes, with a "suite is red" line. `dotnet test` restores its own packages ("You don't have
to run `dotnet restore` because it's run implicitly by all commands that require a restore to
occur, such as ... `dotnet test`",
[dotnet test with VSTest](https://learn.microsoft.com/en-us/dotnet/core/tools/dotnet-test-vstest));
`npm test`, `bun test` and `pytest` do not.

Marc chose 2026-11-08: **record one install command that both the per-pr and the nightly workflow
read.**

- **My call; flagged. Where: an `#### Install` block in `.sparkle/standards.md` § Test Execution
  Strategy**, beside Full Suite, in the same fenced-block format, and first under Test Commands in
  `templates/standards-template.md`. No new config key: it is where the test commands already
  live, and `technology.md` records no install anywhere (the old `--setup` row in
  `context/ignite/quality-topology.md` said it did). A project with nothing to install leaves the
  placeholder.
- **My call; flagged. One reader: `scripts/lib/test-commands.sh`'s `standards_block`**, the parse
  `flake-scan.sh` already had (§ Flake detection, nightly), moved there and given the heading as an argument. Every reader
  of either block goes through it: `flake-scan.sh` (Full Suite), `scripts/recorded-install.sh` and
  `scripts/quality-ci.sh` (Install). A heading matches when its text is the name, or the name then
  a space and more (`Full Suite (run once ...)`), so `#### Installation notes` is not the Install
  block. The old Full Suite match was a plain prefix; no heading in the template reads differently
  under the new rule.
- **My call; flagged. The per-pr file still carries the command, read by `quality-ci.sh` from the
  working tree when it writes; `--setup` is gone.** The other path, reading the block at run time in
  the per-pr job too, was ruled out by two facts: the project-checks job has no Sparkle checkout to
  run a reader from (adding one would need `SPARKLE_TOKEN`, so a project without the secret, or a
  pull request from a fork, would lose its project checks), and writing the parser into the step
  would make `scripts/ci-parity.sh` (§ Drift and CI parity) list every line of it as "not run" in every phase. So
  `quality-ci.sh` writes the block into an `install` step (named for the heading; it was `setup`),
  or a `# install: none` comment when none is recorded, and ignite passes no install at all.
  Nothing else called `--setup`: `commands/doctor.md` `generated-ci`'s fix text, ignite's CI step (`context/ignite/quality-topology.md` § Offer the CI workflow) and two test
  files are updated. Marc is the only user, so the flag is simply unknown now, with no hint.
- **My call; flagged. The nightly reads the block at run time**, as the brief asked, with
  `scripts/recorded-install.sh`, run from the Sparkle checkout as every scheduled script is. quality-ci's `scheduled` check
  is unchanged: nothing in the scheduled file comes from the project. (Once `quality-ci.sh` reads
  the block itself, `--check` could compare a baked-in nightly command too; that would have let
  both files bake it in. Not done, because the brief said run time, and a run-time read needs no
  regeneration after an edit.)
- **My call; flagged. How the two cannot disagree.** The per-pr copy can go stale when the block is
  edited and the file is not regenerated. Two checks close that:
  - **quality-ci's `install` check** (`quality-ci.sh --check`): the per-pr file's install step, read back by
    `lib/test-commands.sh`'s `perpr_install_lines`, must be the block the working tree records
    today, or both empty. `/sparkle:doctor`'s `generated-ci` check reports it like the rest (each of its checks), and ignite's
    "current" test (§ Ignite writes the CI) already compared the preview with the file.
  - **`recorded-install.sh` refuses while they differ.** When the checkout has the per-pr file and
    its install step is not the recorded block, it runs nothing and reads `install: failed`, so
    flake detection reads `not covered` until the generator runs again. A nightly reading is then
    never taken under a different install from the one pull requests get. No per-pr file: the
    block alone decides (quality-ci's `files` check already fails that state).
- **My call; flagged. The nightly install step runs once, just before the first runner that needs
  it, not before every runner.** Only `flake-scan.sh` needs it: it runs the project's tests.
  `dependency-audit.sh` reads lockfiles through OSV-Scanner, and the debt trend reads
  `structure-scan.sh`'s counts of tracked files; neither runs project code. Putting the install
  after `dependency-audit.sh` also keeps supply-chain's reading the same whether or not flake
  detection is on: an install could leave files (a `node_modules` tree) the audit would otherwise
  scan. The table is `runner_installs` in `quality-ci.sh`, beside `runner_setup`.
- **My call; flagged. `recorded-install.sh` runs the block as `flake-scan.sh` runs the suite:**
  one `bash -e -c` script from the repo root, no input, its own process group, stopped at a timeout
  (1800 seconds by default, `--timeout`). Its output is printed with each line prefixed `  | `, then
  one result line, last: `install: ok`, `install: none — <why>` or `install: failed — <why>` (exit
  code, timeout, or the per-pr file disagreeing). The prefix keeps any line the install prints from
  passing for the result. Exit 0 for ok or none, 1 for failed; the workflow step adds `|| true` and
  keeps the output in `../recorded-install.out`, as every scheduled step keeps its own.
- **My call; flagged. `flake-scan.sh --install <file>` reads that last line.** `ok` goes on;
  `none` goes on; `failed`, a missing file, or a last line that is not a result is `not covered`
  and no run is made, never five fails read as 0. The generated step passes
  `--install ../recorded-install.out`, through `runner_args` (the function). of § The tech-debt trend, nightly The install's
  result is not a reading: it is never passed to `readings-record.sh` as a `--from`.
- **No install recorded says so.** The red-suite line (§ Flake detection, nightly) now ends with why the runs may all
  have failed: `the recorded Install command ran first`, `no Install command is recorded in
  .sparkle/standards.md § Test Execution Strategy, so nothing was installed first, and on a fresh
  runner a suite that needs its dependencies fails every run`, or, for a hand run without
  `--install`, that the recorded command was not run first. The step itself is always in the
  nightly file when flake detection is on: whether a command is recorded is read at run time, so
  "no install step" is `install: none` on the runner, not a missing step in the file.
- **Ignite (`context/ignite/quality-topology.md` § Offer the CI workflow).** The `--setup` row is replaced by the
  Install block: when it is missing or still its placeholder and the lockfile implies an install
  (`npm ci` for a `package-lock.json`, which `npm ci` requires: "The project **must** have an
  existing `package-lock.json` or `npm-shrinkwrap.json`",
  [npm ci](https://docs.npmjs.com/cli/v10/commands/npm-ci); `bun install --frozen-lockfile` for a
  Bun lockfile; `pip install -e .` for a `pyproject.toml`; nothing for .NET), ignite writes it into
  the block before the preview, says so at the question, and puts the block back on a no.
- **My call; flagged. The per-pr install has no timeout of its own**, as `--setup` had none: the
  job's own limit applies, and a failed install fails the job, as before.

**Not done.** A project whose code branch has no `.sparkle/` (`pr_target` other than
`metadata_branch`) still gets the per-pr install, since it is written in, but the nightly reads
the default branch's checkout, as flake detection already did (§ Flake detection, nightly). Ignite's lockfile list is
prose, not a script. The per-pr test command is still baked in from `--test` with no QC rule
comparing it with Full Suite; only the install is checked.

**Tests and mutants.** `tests/scripts/flake-scan.test.sh` (the install section: `--install` ok,
failed, missing, an unprefixed result line, none, a hand run with and without a block; and
`recorded-install.sh` itself: none and the placeholder, an `Installation` heading, run once from
the root with no input, a failing line stopping the rest, a hang, the per-pr file disagreeing and
its control, two round trips through `flake-scan.sh`, usage); `tests/scripts/quality-ci.test.sh`
(`--setup` refused; the install step from the block, comments and placeholders left out; none
writes a comment; quality-ci's `install` check after a change, an addition and a removal, and its control; the nightly
install step's place and argument; supply-chain alone has none; no install command in the
scheduled file, so quality-ci's `scheduled` check still passes); `tests/context/ignite-ci.test.sh` (the CI step in `context/ignite/quality-topology.md` records the install
in the block, not as a flag). `tests/mutants/recorded-install.tsv` breaks each rule; rows in
`flake-detection.tsv`, `ci-verdict-step.tsv` and `ignite-ci.tsv` follow the moved lines.
## A failed scheduled run opens an issue (2026-11-08, 19.25.0)

ROADMAP.md Phase 87 Wave 3b item 1d: "Report a failed scheduled run where Wave 0 decided". § The CI generator
decided it: "A GitHub issue, one per failing dimension. A repeat failure updates the open issue
and does not open a new one, and the next passing run closes it." Until now the generated
`sparkle-quality-<cadence>.yml` (§ Scheduled readings get a home) went red when an enforced reading failed or was not
covered and stored every reading on `sparkle-readings`, but opened no issue: a red run on the
default branch is easy to miss, which is why § The CI generator chose an issue. Built in 19.25.0 as
`scripts/scheduled-issues.sh` and one more step in the scheduled file.

Marc chose 2026-11-08: **add `issues: write`** beside the workflow's `contents: write`. Only the
generated workflow file changes. Sparkle changes no repository setting and creates no label.

**The step.** Last in the job, after the record step:

```yaml
permissions:
  contents: write
  issues: write
...
      - name: issues
        if: ${{ !cancelled() }}
        working-directory: project
        env:
          GH_TOKEN: ${{ github.token }}
          GH_REPO: ${{ github.repository }}
          RUN_ID: ${{ github.run_id }}
          RUN_URL: ${{ github.server_url }}/${{ github.repository }}/actions/runs/${{ github.run_id }}
        run: bash ../.sparkle-plugin/scripts/scheduled-issues.sh --cadence nightly --date "$(date -u +%Y-%m-%d)" --run "$RUN_ID" --url "$RUN_URL" --from ../dependency-audit.out supply-chain tech-debt-freshness
```

- **The permission.** The workflow-syntax page's `issues` row reads "Work with issues. For
  example, `issues: write` permits an action to add a comment to an issue", and naming any
  permission sets the rest to none: "If you specify the access for any of these permissions, all
  of those that are not specified are set to `none`"
  ([workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax)).
  So the job can push `sparkle-readings` and work with issues, and do nothing else.
- **`gh` and its token.** "GitHub CLI is preinstalled on all GitHub-hosted runners", and a step
  that runs it needs "an environment variable called `GH_TOKEN`" holding a token with the scopes
  it needs ([using GitHub CLI in workflows](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-github-cli)).
  The token is the job's own `GITHUB_TOKEN`: "The token is also available in the `github.token`
  context", and it "expires when the job finishes"
  ([GITHUB_TOKEN](https://docs.github.com/en/actions/concepts/security/github_token)). `GH_REPO`
  is set too, to "specify the GitHub repository in the `[HOST/]OWNER/REPO` format for commands
  that otherwise operate on a local repository"
  ([gh environment](https://cli.github.com/manual/gh_help_environment)), so `gh` never has to
  work out the repository from the checkout's remote. An issue the token opens or closes starts no
  other workflow: "events triggered by the `GITHUB_TOKEN` will not create a new workflow run"
  (same GITHUB_TOKEN page; the exceptions it lists are `workflow_dispatch`, `repository_dispatch`
  and some `pull_request` activity).
- **`RUN_URL`** is built from `github.server_url` ("The URL of the GitHub server. For example:
  `https://github.com`"), `github.repository` ("The owner and repository name") and
  `github.run_id` ([contexts](https://docs.github.com/en/actions/reference/workflows-and-actions/contexts)).
  **Not confirmed:** that `<server>/<owner>/<repo>/actions/runs/<run id>` is the run's page; no
  page read says so in those words. A wrong link would still leave the run id in the issue body,
  so a reader can find the run.

**`scripts/scheduled-issues.sh`.**

```
scheduled-issues.sh --cadence <nightly|weekly> --date <YYYY-MM-DD> --run <run-id> --url <run-url>
                    --from <file> [--from <file>...] <id>...
```

It reads the same `--from` files and the same ids as `readings-record.sh`, so the generator
writes both lines from the same `froms` and `SC_IDS`. It lists the repository's open issues once,
then handles each id in turn:

| The id's reading | No open issue with its title | An open issue with its title |
|---|---|---|
| enforce `fail` or `not covered — ...` | open one | comment on it (the oldest, if two) |
| no evidence line, two, or one not in the shape of § Evidence lines | open one | comment on it |
| `pass` (enforce or advise) | nothing | close each one, with a comment |
| advise `fail` or `not covered`, `skipped` | nothing | leave it as it is |

The issue body (and each comment) gives the reading (the evidence line word for word, or why
there is none), the run's link, cadence and run id, the date, and the commit measured (HEAD of
the checkout, as `readings-record.sh` stores it). The first issue also says what will happen next
and where the readings are kept. The `gh` calls, with flags from their manual pages:
`gh issue list --state open --limit 1000 --json number,title --jq ...`, where `--state` is "Filter
by state: {open|closed|all}" and `--limit` is the "Maximum number of issues to fetch", default 30
([gh issue list](https://cli.github.com/manual/gh_issue_list)); `gh issue create --title <t>
--body <b>`, where each flag would prompt if it were left out, and the new issue's URL is printed
([gh issue create](https://cli.github.com/manual/gh_issue_create)); `gh issue comment <number>
--body <b>` ([gh issue comment](https://cli.github.com/manual/gh_issue_comment)); and `gh issue
close <number> --comment <b>`, "Leave a closing comment"
([gh issue close](https://cli.github.com/manual/gh_issue_close)).

Calls made while building it:

- **My call; flagged. A script, not YAML.** All the logic lives in the script, run from the
  pinned Sparkle checkout like the other scheduled steps, so it can be tested with a stub `gh`.
  The workflow step is one line, and quality-ci's `scheduled` check compares it with the rest of the body.
- **My call; flagged. An issue is found again by its exact title, and by nothing else:**
  `sparkle quality: <id> failing on its scheduled run`. There is no label, because a label has to
  exist before an issue can carry it. Creating one would change the repository beyond the issues
  themselves, and a `gh label create --force` on every run would overwrite a label a human had
  edited. There is no hidden marker in the body either: the title alone is enough to tell
  dimensions apart, and a body marker would only be one more thing to keep in step with it. If a
  human renames the issue, the next failure opens a new one. That is visible and harmless.
- **My call; flagged. The cadence is in the body, not the title.** A dimension runs at one
  effective cadence at a time. If `quality.md` moves it from nightly to weekly, the weekly run
  still finds and closes the issue the nightly run opened. With the cadence in the title, that
  issue would stay open for ever.
- **My call; flagged. An issue opens for exactly what turns the run red.** That means an enforce
  `fail` or `not covered`, plus any id whose evidence line is missing, doubled or malformed, which
  `readings-record.sh` refuses (exit 2), so the run is red then too. § The CI generator says "failing
  dimension". An advise reading never opens an issue: advise never blocks (§ Does advise ever block) and never turns
  the run red (§ Scheduled readings get a home), and the issue is there to make a red run visible. Advise readings are shown
  in the profile. Using one rule for "red" and "opens an issue" means the two can never disagree.
- **My call; flagged. Any `pass` closes, including an advise one.** A dimension that failed while
  enforced and was then moved to advise has its issue closed when it next passes. An advise
  `fail`, an advise `not covered` or a `skipped` reading leaves an open issue as it is: it is
  neither a failure this step tracks nor a pass.
- **My call; flagged. A `--from` file that does not exist is read as empty**, and the reason
  names it: `(not written: ../dependency-audit.out)`. That happens when an earlier step (the
  OSV-Scanner install, say) failed and the checker's step was skipped. The dimension was then not
  read, which is a failure, so it opens an issue. `readings-record.sh` refuses a missing file
  instead, since it must never store a reading it did not get. This step has to report exactly
  that case.
- **My call; flagged. It runs with `if: ${{ !cancelled() }}`, not `if: always()`.** Without a
  status function every step gets "A default status check of `success()`", so the step would be
  skipped whenever the record step failed, which is exactly when an issue matters most. `always()`
  "Causes the step to always execute, and returns `true`, even when canceled". The expressions
  page warns against it and suggests `if: ${{ !cancelled() }}` instead
  ([expressions](https://docs.github.com/en/actions/reference/workflows-and-actions/expressions)).
  A cancelled run measured nothing, so opening issues for it would be wrong.
- **My call; flagged. A `gh` error fails the step and is never silent, but it cannot hide the
  readings' result.** The script tries every id. It prints `gh failed <id>: <gh's first error
  line>` on stderr for each call that failed, and exits 1. So when the issue channel is broken,
  the run goes red, which is the fallback alert, and the step's log says why. It does not hide
  the readings' result: the record step's own red or green is still its own step's status. A
  later step cannot make a failed job pass, and when the readings passed, a red issue step is
  itself the news. `continue-on-error` was not used. It would leave the run green, so a
  broken token would never be seen.
- **My call; flagged. If listing the open issues fails, nothing else is tried.** Opening an issue
  without knowing which are already open would create duplicates. A failed create, comment or
  close does not stop the other ids.
- **My call; flagged. Two open issues with the same title** (a human copied one, say): a failure
  comments on the oldest, the lowest number, and a pass closes all of them.
- **My call; flagged. The list goes up to 1000 open issues**, with a plain list, not `--search`,
  so the match is the script's own exact comparison, not a search query's. In a repository
  with more than 1000 open issues, an older Sparkle issue could fall outside the list, and a
  failure would then open a second one. That is a visible duplicate, never a missed failure.
- **My call; flagged. Exit 0 whatever the readings say.** `readings-record.sh` already decides
  red or green from the readings (§ Scheduled readings get a home). If this step decided too, every failing night would
  have two red steps saying the same thing. Exit 1 is a `gh` failure; exit 2 is a usage error,
  and then no `gh` call is made.

**Not done; flagged.**

- A dimension switched off, or moved to `per-phase`, is no longer run on a schedule, so nothing
  closes its open issue. A human closes it. The step knows only the ids its run measured.
- A run that fails before Sparkle is checked out (no `SPARKLE_TOKEN`, say) cannot run the script,
  so it opens no issue. The run is red, and the secret step names the secret.
- A push that `readings-record.sh` could not make is not reported in an issue. It is not one
  dimension's failure, and the run goes red.
- The step and the record step each read the UTC date. A run that crosses midnight between them
  dates its issue a day after its reading, as § The tech-debt trend, nightly notes for the audit.

**`--check`.** No new QC rule. quality-ci's `scheduled` check already compares a scheduled file's whole body with what this
Sparkle generates (§ Scheduled readings get a home), so a file without the step, or with `issues: write` taken out, fails it.
A file written by 19.24.0 has an older pin, so it fails as quality-ci's `pin` check until it is regenerated, as each
release's does. `/sparkle:ignite`'s preview text (`context/ignite/quality-topology.md` § Offer the CI workflow) now
says the workflow opens issues.

**Vendor neutrality, declared.** GitHub only, like the rest of the scheduled file: GitHub Issues, the `gh`
CLI and `GITHUB_TOKEN`. The readings branch stays plain git (§ Scheduled readings get a home), and a project on another CI
still gets its readings recorded, just with no issue.

**Fixed on the way.** `tests/scripts/quality-ci.test.sh`'s case with supply-chain and
flake-detection in one nightly file expected the audit step without the `--as-of` that § The tech-debt trend, nightly
added. Flake detection (§ Flake detection, nightly) and the debt trend (§ The tech-debt trend, nightly) were built on separate branches, so
that case could not pass once they were combined.

**Tests and mutants.** `tests/scripts/scheduled-issues.test.sh` puts a stub `gh` first on PATH
and stops the file if any other `gh` would be found. It also passes a fake `GH_TOKEN` and
`GH_REPO`, so a case can never reach a real repository. The cases: the first failure opens one
issue (title, body, one list); a repeat failure comments on the open issue and opens no new one,
with a control where a look-alike title does not count; the oldest of two; a pass closes the
issue, and closes every one with that title; a pass with no open issue does nothing; two
failing dimensions open two issues; one failing and one passing; enforce `not covered`; advise
`fail` and `skipped` (nothing done); an advise pass closes; a missing line, a missing file, two
lines and a malformed line; `gh` failing to list, to create (the other id still handled), to
comment and to close; and the usage refusals, with no `gh` call. `tests/scripts/quality-ci.test.sh`
covers the permissions, the step and its `if:`, its place after the record step, `--check`
passing, quality-ci's `scheduled` check on a removed step and on a removed permission, and the weekly file's `--cadence`.
`tests/scripts/readings-branch.test.sh` covers the permissions block.
`tests/mutants/scheduled-issues.tsv` breaks each rule.
## The rules index proves itself current by hash (2026-11-08, 19.25.0)

*Update, 2026-11-10: the paste into the dispatches is § Agent rules pasted into the dispatch and the commit-guard check that reads `rules=` is § The rules a dispatch carried. Both are built.*

**The gap.** The first decision of § Agent rules picked by a script made `scripts/agent-rules-select.sh` prove the index current by
copying `.sparkle/agent-rules/` to a temp folder, running `scripts/rules-index.sh` there and
comparing. Right on every checkout, but 4 to 19 seconds a call on Windows, and 56b calls the
selector on every standards and TDD dispatch. Marc chose 2026-11-08: replace it with a hash of the
rule files that the indexer stores in the index and the selector recomputes.

**What was built.** `scripts/lib/rules-freshness.sh`. The indexer puts one line right under
`Generated:`:

```
Freshness: rules=sha256:<64 hex> indexer=sha256:<64 hex> body=sha256:<64 hex>
```

`rules_index_check` recomputes the three and returns 0 current, 1 stale with the reason, 2 when a
file cannot be read. The selector calls it; so does a new `rules-index.sh --check`, which writes
nothing.

**The decisions.**

- **`rules` covers every `*.md` file the indexer reads**, from the indexer's own
  `find ... | LC_ALL=C sort` list: rejected rules, retired ones and files with no frontmatter
  included, each framed as `<path under agent-rules/> TAB <line count>` and then its lines, so a
  rename, an empty file added and a line moved between two files all change it. **My call;
  flagged.** Hashing only the indexed rules would miss a rejected rule edited into a safe one, which
  the index would then wrongly keep out. The cost is that editing a rejected rule in a way that
  leaves its rejection reason unchanged also reads as stale, where the rebuild said current: a
  false stale costs one `/sparkle:rules-index`, a false current costs a wrong selection.
- **The canonical form forgives CRs and a missing final newline, nothing else.** **My call;
  flagged.** `scripts/lib/lens-block.sh`'s canonical form also drops trailing blanks and leading
  and trailing blank lines, which is right for text pasted into a prompt but wrong here: a rule
  whose first line is blank is not indexed at all (the indexer needs `---` on line 1), so
  forgiving a leading blank line would call a now-different index current. The hash tool
  (`sha256sum`, else `shasum -a 256`) is lens-block.sh's. CRs go because a Windows checkout with
  `core.autocrlf` writes them and the indexer strips them before reading anything. A missing final
  newline goes because the indexer reads nothing different, once its Lines column counts with
  `awk 'END { print NR }'` instead of `wc -l` (changed here, so the column moves only when the
  hash does). Tested: a CRLF copy of every rule and of the index is current, and gives the same
  hash as the LF tree.
- **`indexer` covers the indexer's own scripts**: `rules-index.sh`, `rules-safety-guard.sh`,
  `lib/rule-frontmatter.sh` and `lib/rules-freshness.sh`. **My call; flagged.** The rebuild also
  caught an index made stale by a Sparkle upgrade, a new safety pattern rejecting a rule or a new
  table format, and a hash of the rules alone would not. The cost: any edit to those four files,
  a comment included, makes every project's index stale once after the upgrade. Since the
  preflight now runs the same check (below), it regenerates the index inline before the selector
  ever sees it. A version tag in the line was the alternative; it relies on someone remembering to
  bump it.
- **`body` hashes the index's own text, so a hand edit is still caught.** **My call; flagged.**
  § Agent rules picked by a script counted "catches a hand edit to the index too" as a reason for rebuilding, and the selector
  reads its tables from the index, so a hand-changed priority or a deleted row would change the
  selection without any rule changing. One more awk and hash. It covers the index less its first
  `Generated:` line (which still stays out of the comparison) and its first `Freshness:` line.
- **No `Freshness:` line is stale**, exit 1, saying the index was written before 19.25.0 and to run
  `/sparkle:rules-index`. A malformed line or two of them is stale too. No backwards compatibility:
  Marc is the only user.
- **The preflight's freshness check uses the same check.** **My call; flagged.**
  `context/agent-rules-loading.md` § Index Freshness compared file times. A checkout sets
  them, so the answer depended on the machine, and once 56b wires the selector in, an index the
  preflight called current could be refused at dispatch with exit 1. That check now runs
  `rules-index.sh --check` and regenerates on exit 1. It is one Bash call where there were Glob
  calls; the section's "Glob and Read for existence checks" rule still covers the earlier steps.
- **Speed.** Each hash is one awk and one hash process, called directly rather than through a
  shell function in a pipe, because a fork is what costs on Git Bash. On this machine, heavily
  loaded by other builds at the time (an empty `bash -c true` took about 100 ms), the selector
  for one rule took 2 to 4 seconds where the rebuild took 9 to 13 seconds side by side. One
  measurement each, not a benchmark.

**Not built here.** The paste into the dispatches and the commit-guard check (the rest of 56b).

**Tested**: `tests/scripts/agent-rules-select.test.sh` (a rule edited, added, deleted, renamed,
given a leading blank line; a rejected rule edited; a hand edit and a deleted row; no line, a
malformed line, two lines; a changed indexer script; controls: a CRLF copy, a missing final
newline, only `Generated:` differing) and `tests/scripts/rules-index.test.sh` (the line's place and
form, on the empty index too; CRLF and LF hash the same; the Lines column; `--check`'s exits).
`tests/mutants/rules-select.tsv` breaks each check; its two rebuild rows are gone.

## Agent rules pasted into the dispatch (2026-11-08, 19.25.0)

*Update, 2026-11-10: the commit-guard check "not built here" is § The rules a dispatch carried. It is built.*

**The gap.** § Agent rules picked by a script built the selector and the hook's `rules=` field, and nothing called the
selector: the TDD and standards agents still checked the index, matched rules and opened them
themselves, so the record held no rules. This is 56b's wiring half. Two more pieces are built beside it on their
own branches: a commit-guard check that the dispatches carried every selected rule, and a
replacement for the selector's stale-index check.

**What was built.** Each dispatch of `build-tdd-agent` and `build-standards-agent` pastes
`scripts/agent-rules-select.sh --inject`'s whole output into an `## Agent Rules` section, the way
the standards check pastes `scripts/quality-lenses.sh --inject` (§ The lenses are pasted). The instruction is written once per
page, as the lens one is: `context/build-steps/tdd.md` § The Rules block (the TDD agent,
the tests-first step and every fix-loop re-entry, which the verifier, the standards check and the adversarial check each name), `standards-check.md`
§ The Rules block (the standards agent, each re-run included) and `context/build-steps/spec-dropped.md`
(the no-spec path, pointing to those two). The agents' own loading steps are gone; they apply what
the block carries and open neither `.sparkle/agent-rules/` nor its index.

**The decisions.**

- **Before code exists, the TDD agent's files are Scout's.** The lens loader gets the files a
  phase changed; at the tests-first step there are none. The selector is given the `files` of the task's entry
  in Scout's graph, the list `commands/build.md` § Read the task's graph entry already hands the agent as its expected
  scope (ROADMAP.md Phase 89's measured files). A task with no graph entry passes no files, so only its topics
  can match. **My call; flagged.** The other readings: the files the spec's phase names (prose, not
  a list a script can read) or no files at all (every glob and path rule lost on the pass that
  writes the code). Scout's list is a structured field, and the same one the agent is told to
  stay inside.
- **A fix-loop re-entry is given the files the phase has changed so far**, not Scout's list or the
  two joined. **My call; flagged.** It is what the lens loader gets at the standards check, so the TDD agent's
  last dispatch and the standards dispatch see the same rules for the same files. A rule matched
  only by a planned file not yet touched drops out at the re-entry; 56b's commit-guard check, which
  compares the record with the selector's answer on the commit's files, is the place to decide
  whether that matters.
- **The block goes in the variable part of the prompt.** It changes with the files and the task,
  so `context/cacheable-prompt-layout.md` puts it after the stable prefix: in the tests-first step's template
  under `# VARIABLE SUFFIX`, in the standards check's after the Lenses block.
- **A refusal rebuilds once, then stops.** Exit 1 runs `scripts/rules-index.sh .sparkle` (the
  whole of `/sparkle:rules-index`) and the selector again; a second exit 1, or an exit 2 (a rule
  name the record cannot carry, a task file with no title and description), stops the step with
  the selector's output shown, and the dispatch does not go out. The lens loader's exit 1 stops at
  once, because a failing `quality.md` is the human's to fix; a stale index is a file Sparkle
  writes, and the preflight already rebuilds it unasked (`context/agent-rules-loading.md` § Index
  Freshness), so one rebuild here matches that.
- **A prompt with no block is reported, not worked around.** The standards agent reports it as a
  Blocker, as it does a missing lens; the TDD agent reports it and writes no code. **My call;
  flagged.** Falling back to opening the rules itself would bring back the choice this phase
  removes, unrecorded.

**ROADMAP.md Phase 56's first three items, checked against the code.**

- *Scope: the agentic reviewer, not implementers* — settled and removed. The lenses stay the
  standards agent's alone (§ The standards agent's lenses and § The lenses are pasted); the TDD agent is handed rules for the separate reason Phase
  56's last item gave (Phase 22 cannot rank a rule nobody recorded), which is what that item asked
  for.
- *Resolve the conditional set upstream* — mostly done, so narrowed rather than removed. Which
  lenses load is the loader's answer from the task's API flags, the LLM surface and the journey
  design (§ The standards agent's lenses and § Lenses decide their own n/a), their text is pasted (§ The lenses are pasted), and the matched rule files are now pasted too.
  Still the agent's: whether the observability lens applies to the change (its own `n/a`, "any code
  that handles HTTP/GraphQL/gRPC…"), and reading the checklists a pasted lens names
  (`api-rest-requirements.md`, `api-graphql-requirements.md`, `observability-checklist.md`) from
  disk.
- *Make the selection auditable* — the lens half is done (the Trust Ledger's evidence line per
  lens dimension, `skipped — <reason>` included, and the kept report, § Evidence lines, § Lenses decide their own n/a and § Lens values are read from the kept report), so narrowed.
  The rules a dispatch carried are only in `.git/sparkle-dispatches.log`, which is not pushed, so
  another clone cannot inspect them; the item now asks for them in the phase record.

**Not built here.** The commit-guard check that reads `rules=`, and the stale-index check's
replacement (the other two 56b branches). `scripts/agent-rules-select.sh`'s and
`hooks/dispatch-record.sh`'s headers still say nothing calls the selector or reads the field;
those files belong to the other branches, so the coordinator updates the lines when combining.

**Tested**: `tests/context/rules-wiring.test.sh` reads each dispatch page and both agents (every
file with a `subagent_type` for the two agents names `agent-rules-select.sh --inject`; the paste,
the files, the refusal and the fresh block at each re-entry; no loading step left in either
agent), and runs the real selector once to prove the markers the agents' text names.
`tests/mutants/rules-wiring.tsv` deletes or weakens each instruction.
## The rules a dispatch carried are checked at the commit (2026-11-08)

**The gap.** § Agent rules picked by a script made a script pick the agent rules a dispatch should carry and made the hook log
which ones it did carry, as a `rules=` field. Nothing read that field, so a dispatch that carried
no rules, or the wrong ones, still passed. This is 56b's check; pasting the block into the TDD and
standards dispatches is 56b's other half, built beside it.

**What was built.** `scripts/commit-guard.sh` `rules-delivered`. Wherever `workers-dispatched` demands the TDD or
the standards agent and a dispatch of it is recorded in the phase, `rules-delivered` runs
`scripts/agent-rules-select.sh` once, from the worktree, with the task file and the commit's
changed files that `lenses-delivered` hands `scripts/quality-lenses.sh`, and compares its list with the `rules=`
field of the LAST dispatch of each of the two agents. Each selected rule must be there, at the
hash of `.sparkle/agent-rules/<rule>` on disk (`lens_hash_file`, the hash the block carries), and
marked `:ok`.

**The decisions.**

- **Named `rules-delivered`.** It sits beside `lenses-delivered`: one check on what a dispatch carried, one per kind (a
  characterization check stays reserved; `/sparkle:doctor`'s checks are a separate list).
- **Both agents, the last dispatch of each.** **My call; flagged.** The TDD and standards agents
  are the two that load rules today. `rules-delivered` judges each one only where `workers-dispatched` demands it (a spec task
  always; a no-spec task for `tests-first` and `standards` when kept), and only when a dispatch of
  it is recorded in the phase: with none, `workers-dispatched` already refuses. It judges the last dispatch, as `lenses-delivered`
  does, for two reasons. The last TDD pass and the last standards verdict are what the commit
  holds. And the log only grows: if every dispatch were judged, one early dispatch without the
  block could never be repaired except by starting a new phase, while judging the last one lets
  the session repair it by dispatching again with the block.
- **A rule the standards dispatch carried that the selector does not select now fails, as a stale
  paste; the TDD dispatch may carry extras.** **My call; flagged** (the coordinator's, on
  combining with § Agent rules pasted into the dispatch). The standards dispatch is given exactly the phase's changed files, so an
  extra rule there means the block was made for other files or another task. The TDD agent's
  first dispatch is given Scout's planned `files` for the whole task (§ Agent rules pasted into the dispatch), a superset of what one
  phase changes: judged strictly, every phase of a multi-phase task with no fix loop would fail `rules-delivered`
  for rules it was handed and did not need. An extra rule costs the agent some reading and no
  correctness, so it passes there; a missing one still fails on both dispatches, which is the
  defect the check exists for.
- **`:altered` fails even when the pasted text's hash equals the file's.** **My call; flagged.**
  `lenses-delivered` accepts any record whose hash matches the lens file; `rules-delivered` also wants `:ok`, as the ROADMAP item
  asked. An altered mark with the right hash means the block's header was edited, which is not
  the selector's output either.
- **A dispatch with no `rules=` field fails, even in a project with no agent rules.** **My call;
  flagged.** With no rule files the selector selects nothing and exits 0 (§ Agent rules picked by a script), so the dispatch
  owes the empty block, `rules=none`. Letting a project with no rules pass without a block would
  make `rules-delivered` vanish on every such project, and the session that skipped the selector would not be
  caught until the first rule was learned. The empty block is two lines, and the selector's
  `--inject` prints it.
- **The selector refusing fails `rules-delivered`, once.** Exit 1 (index missing or stale) fails with "run
  /sparkle:rules-index, amend the phase commit with the new index, then run the guard again";
  exit 2 fails with the selector's own last line. The refusal is reported once, not once per
  agent. There is no override.
- **The working tree's rules are read, not origin/HEAD's.** **My call; flagged.** `lenses-delivered` reads
  `quality.md` from origin/HEAD so the phase cannot lower what it owes (CR-1). Rules are read
  from the worktree, which `clean-tree` holds equal to the commit, because the dispatch was given the
  worktree's rules and their hashes have to match those files. A phase that deletes or edits a
  rule file to shrink what it owes shows that in its own diff; reading the base instead is the
  fix if that is ever seen.

**Not built here.** The paste into the TDD and standards dispatches and the removal of the
agents' own rule-loading steps (56b's other half, built beside this).

**Tested**: the `rules-delivered` cases in `tests/scripts/commit-guard.test.sh` (real rule files and a real
index from `scripts/rules-index.sh`: every rule carried, one missing, a rule changed after the
dispatch, `:altered`, `rules=none` with and without a rule selected, no field, an extra rule, a
stale index, no rules at all, the last dispatch, a repair, no TDD or standards dispatch, an
earlier phase's dispatch, the no-spec path, the real hook fed the real selector, no override).
`tests/mutants/rules-delivered.tsv` breaks each rule.

## Repairing a failing pull-request check, capped at three (2026-11-08, 19.26.0)

ROADMAP.md Phase 93 had one fact built: `scripts/scout-ready.sh --checks` puts what an in-progress
task's open pull request's checks say in column 11, and `commands/go.md` prints it as `checks:
<value>`. What was left was the repair. After this section `go` offers one when the value is
`failing:`, and the repair is the verifier's fix loop reading a failing CI log instead of a failing
test run. Built in 19.26.0 as `context/ci-repair.md`, `scripts/ci-repair-gate.sh`, a third
ceiling in `scripts/investigation-guard.sh`'s `ceiling` check, and a `--ci-repair` flag on `/sparkle:task`.

Marc chose 2026-11-08:

- **D1: the repair re-enters the verifier's existing fix loop.** The same Iron Law discipline
  (`context/iron-law.md`), the same `scripts/investigation-guard.sh` and its fix `ceiling`, with
  the failing check's name and its log as the failure to investigate. No new step.
- **D2: CI attempts are not counted against a budget yet**, because Phase 43 (the spend circuit
  breaker) is not built. ROADMAP.md Phase 43 now says repair attempts go in the same ledger when
  it is.
- **The cap is three attempts per pull request, root cause recorded first each time.**

**The constraint held:** no new command, no new agent, no watcher, no polling. One run is: ask
the gate, investigate, fix, prove locally, commit, ask the gate again, push, stop. The human runs
`go` later and sees the new `checks:` value; a failure again is the next attempt.

**Where the repair is entered.** **My call; flagged.** `go` prints `repair: /sparkle:task <slug>
--ci-repair` under a `checks: failing: ...` line and runs it only on a yes; it runs neither the
gate nor `gh` for this itself (it is a query). The flag is on `/sparkle:task`, for a task that keeps
`spec` as well as one that drops it. The alternative, `/sparkle:build <slug> --ci-repair` for spec
tasks, would have two entries to keep in step, and `/sparkle:build` is built around a phase gate
that a finished task has no phase left to pass; teaching it to skip the gate is more change than
one flag that diverts `task`'s first step to the shared procedure. The cost is that a spec task is
repaired through a command whose description says spec tasks go elsewhere; the command's first step
says the flag works for both.

**Where the count lives.** **My call; flagged.** Git, as a commit trailer: the count has to be
readable from git or the pull request, and the fix-loop logs under `.sparkle/.test-logs/` are a
local cache that a fresh clone or another worktree starts empty. Each repair commit ends
`Sparkle-CI-Repair: attempt <n> of 3 (<check names>)`; the count is the commits in
`<base>..<branch>` carrying one (`ci-repair-gate.sh`, `trailers_in`). The gate refuses the fourth
before it asks GitHub anything, so the refusal needs no network. The cap is a script and not an
instruction. `investigation-guard.sh`'s `ceiling` check gets the same ceiling in the logs (`Trigger: CI repair
...`, 3 fixes) so one run cannot loop past it either, but it only sees logs in its own checkout;
the trailer is what holds across sessions. **Consequence, named:** an attempt that ends without a
commit (the agent escalates, the local proof never passes) is not counted, because no trailer
exists. That is intended: the cap counts pushes to the pull request, which is what costs the human
a CI run, and the Iron Law's own escalation signals and investigation-guard's `same-failure`/`ceiling` bound a run that never reaches a
commit.

**The gate's second half.** **My call; flagged.** `--after <sha-before>` runs between the commit
and the push and checks three things a script can know about "never force-push, never rewrite the
pull request's history": the old tip is an ancestor of HEAD and HEAD is not it (ci-repair-gate's `grew` check); there is
exactly one new trailer, numbered one more than before and not over the cap (ci-repair-gate's `trailer` check); and
`origin/<branch>` is an ancestor of HEAD, so a plain `git push` works (ci-repair-gate's `pushable` check). The condition judged by
the model, not the script, is **"the fix would need a destructive step"** (deleting data, history
or a branch, migrating a datastore, changing a secret or a permission, editing files outside the
repository). `context/ci-repair.md` tells the session to stop before acting and hand it to the
human; no script can read a fix's intent, and a guard on tool calls belongs with Phase 43's hooks.

**How "outside the repo" is recognised.** **My call; flagged.** Deterministically, per failing
check, in this order:

1. its link is not a GitHub Actions run of this repository (an external service's status, or
   another repository's run);
2. its failed log (`gh run view <run> --log-failed`, last 2000 lines) says one of a short list of
   runner, network or credential failures (`OUTSIDE_RE` in the script: runner shutdown, no space
   left, could not resolve host, `Resource not accessible by integration`, `Bad credentials`,
   `Input required and not supplied`, a 5xx);
3. its log names no file the repository tracks. This is deliberately conservative: a failing check
   whose log says only `Error: Process completed with exit code 1.` is blocked, because nothing
   shows the repository caused it. The cost is a blocked repair on a terse log, which the human
   reads on GitHub; the other error, editing code for an outage, is the one this item exists to
   prevent. A runner path such as `/home/runner/work/r/r/src/a.ts` matches by its tail.

A pull request whose failing checks are mixed is repaired for the repairable ones and reports the
rest as `outside:`; it blocks only when none is repairable. A signature list will miss an outage
it does not name, and the missing-file test is what catches many of those.

**Failed before the pull request existed.** **My call; flagged.** Read as: the check's workflow
also failed on its latest run on the base branch (`gh run list --branch <base> --workflow <name>
--limit 1`). That is `red-on-base`, a block. If that one call cannot be read, the repair goes ahead
with a `note:` line saying it was not checked: it refines a block, so an unreadable answer does not
stop the repair, where an unreadable *checks* answer (gh missing, not logged in) is exit 2 and does.
A local HEAD that is not the pull request's head is `stale`, because the log would be of another
commit. A cancelled-only run is exit 3, `NOTHING-TO-REPAIR`: only a re-run clears it.

**What the repair does not run.** **My call; flagged.** The verifier's fix loop, the affected-test run
(the verifier's) and the agent's own `Reproduction:` command. The standards and adversarial steps are not
re-run on a repair commit, and `context/ci-repair.md` tells the session to say so in its report.
The pull request's own CI is the verifier of a CI repair, and the human's review stands after it.
If a repair turns out to carry real new behaviour, the next step is a task, not another attempt.

**Out of scope, written down** (and in `context/ci-repair.md`): merge-conflict repair; any
autonomous polling or watching; a check that failed before the pull request existed.

**The gh facts leaned on**, from the manual pages fetched 2026-11-08:
[`gh pr checks`](https://cli.github.com/manual/gh_pr_checks) (`--json` fields `bucket`, `link`,
`name`, `workflow`, among others),
[`gh run view`](https://cli.github.com/manual/gh_run_view) (`--log-failed`: "View the log for any
failed steps in a run or specific job"; some lines may appear under `UNKNOWN STEP`),
[`gh run list`](https://cli.github.com/manual/gh_run_list) (`--branch`, `--workflow`, `--limit`,
`--json conclusion`).

**Tested**: `tests/scripts/ci-repair-gate.test.sh` (a stub `gh` first on PATH, proved to be the one
that runs: the cap at 2 and 3 used, a prose mention that is not a trailer, external and
other-repository checks, runner and credential signatures, a log naming no tracked file, a runner
path matched by its tail, a mixed set, one run fetched once, red-on-base, no log, no PR, a merged
PR, a stale head, nothing failed, cancelled, gh not logged in, no override flag, and the `--after`
checks `grew`, `trailer` and `pushable` with their controls); the `ceiling` check's CI repair cases in
`tests/scripts/investigation-guard.test.sh`; `tests/context/ci-repair-wiring.test.sh` (go offers the
repair on `failing:` only and runs nothing; `task --ci-repair` diverts to the one procedure; the
procedure's steps, blocks and out-of-scope list). `tests/mutants/ci-repair.tsv` breaks each.
`scripts/hello-world-check.sh` was not run: it drives a real `claude` session.

## The weekly mutation sweep (2026-11-08, 19.26.0)

ROADMAP.md Phase 87 Wave 4: "The full-codebase mutation sweep (was Phase 25). Aimed at a suspect
module, weekly, never a standing gate." test-effectiveness already had a per-phase check (build's
adversarial check: the adversarial verifier mutation-tests each phase's diff). Nothing ever attacked the code
the phases had stopped touching. Built in 19.26.0 as `scripts/mutation-sweep.sh`, the project's
`.sparkle/mutation.md`, and the sweep's steps in the generated weekly workflow (§ Scheduled readings get a home).

Marc chose 2026-11-08: **StrykerJS for TS/JS (Node, Bun, Vue), Stryker.NET for .NET, and mutmut
for Python**, one tool per ecosystem. Any other ecosystem reads `not covered`.

**The tools, pinned in the script, read 2026-11-08.** `@stryker-mutator/core@10.1.1` (the npm
registry's `latest`, [registry](https://registry.npmjs.org/@stryker-mutator/core)),
`dotnet-stryker` 5.0.0 (the newest version in NuGet's list,
[index](https://api.nuget.org/v3-flatcontainer/dotnet-stryker/index.json)), and `mutmut==3.8.1`
(PyPI's `info.version`, uploaded 2026-10-28, [PyPI](https://pypi.org/pypi/mutmut/json)). They are
installed only with `--install-tool`, which the weekly workflow passes:

- StrykerJS: `npm install --no-save @stryker-mutator/core@10.1.1` (`--no-save` "Prevents saving
  to `dependencies`", and `<name>@<version>` installs "the specified version",
  [npm install](https://docs.npmjs.com/cli/v10/commands/npm-install)), then `npx stryker run
  <config>` ("You can also use a different configuration file with a second argument to the `run`
  command", [config file](https://stryker-mutator.io/docs/stryker-js/config-file/)).
- Stryker.NET: `dotnet tool install dotnet-stryker --version 5.0.0 --create-manifest-if-needed`,
  a local tool (`--version` is "The version of the tool to install"; the manifest flag creates
  one when none is found,
  [dotnet tool install](https://learn.microsoft.com/en-us/dotnet/core/tools/dotnet-tool-install)),
  then `dotnet stryker` ([getting started](https://stryker-mutator.io/docs/stryker-net/getting-started/)).
- mutmut: `python3 -m pip install mutmut==3.8.1` (the `==` "specific version" form,
  [pip install](https://pip.pypa.io/en/stable/cli/pip_install/)), then `mutmut run`.

GitHub's Ubuntu 24.04 image lists Node.js 22, npm 10, Python 3.12, pip 24, .NET SDKs 8 to 10 and
jq 1.7 ([runner image](https://github.com/actions/runner-images/blob/main/images/ubuntu/Ubuntu2404-Readme.md)),
so the job adds no setup action. The script reads every report with jq.

**The suspect module. My call; flagged.** Chosen from git alone, with no model and no clock. A
module is the directory a source file sits in (its own files, not its subdirectories). Of HEAD's
non-merge commits whose committer date falls in the 28 days ending on `--as-of`, the module
touched by the most `fix:` commits wins (a subject `fix:` or `fix(<scope>):`, either with `!`):
the place the team keeps repairing is the place the tests are attacked. A tie goes to the most
commits of any kind in the window, then to the path in byte order. With no fix commit, the
most-changed module wins; with no commit, it is not covered. Test files (a `test`, `tests`,
`__tests__`, `spec` or `specs` path part; `*.test.*`, `*.spec.*`, `test_*.py`, `*_test.*`,
`*Tests.cs`, `*Test.cs`) and the config's excluded files are never chosen. 28 days is four weekly
runs. "The lowest prior score" was the other option; it needs a score for every module first,
which a sweep of one module a week never has. The committer date is set by whoever committed,
which is fine for choosing what to sweep: it decides no verdict.

**The kept config: one tool-neutral file, `.sparkle/mutation.md`. My call; flagged.** Each line
that is not blank and not a `#` comment is `exclude: <glob> — <reason>` or
`exclude: <file>:<line> — <reason>`, with a reason that is not empty. Anything else makes the
reading `not covered — line <n> of .sparkle/mutation.md is not ...`, so an exclusion without its
reason can never take effect. That is the check that a reason exists. There is no QT rule for it:
only the sweep reads the file, and a QT rule would be a second parser of the same lines. Each
tool's own config was the other option: three formats to hold to one rule (StrykerJS's JSON
cannot carry a comment), two of them (mutmut's `setup.cfg` or `pyproject.toml` section) in files
the project may already use for something else. A glob is a bash pattern over the repo-relative
path, `*` matching `/` too. The script lists the module's files itself and gives each tool that
list, so no tool's glob rules come into it:

- StrykerJS gets a generated JSON config in a temporary folder: `mutate` (the files),
  `testRunner: "command"` ("The default value is `command`"; it runs `npm test` and reads the exit
  code), `reporters: ["json", "clear-text"]` and `jsonReporter.fileName`
  ([configuration](https://stryker-mutator.io/docs/stryker-js/configuration/)). It runs in the
  nearest folder with a `package.json` at or above the module.
- Stryker.NET gets `--solution <the one tracked .sln or .slnx>`, `-m <file>` per file (relative
  to its nearest `.csproj`), `-r json` and `-O <temp folder>`
  ([configuration](https://stryker-mutator.io/docs/stryker-net/configuration/): `--mutate`,
  `--reporter`, `--output`, `--solution`).
- mutmut reads `pyproject.toml`'s `[tool.mutmut]` when there is one, else `setup.cfg`'s
  `[mutmut]` (`_config_reader`, mutmut 3.8.1 `src/mutmut/configuration.py`), and its
  `only_mutate` takes paths ending in `.py`. The script appends a `[mutmut]` section with
  `only_mutate` to `setup.cfg`, and puts the file back as it was when it ends. A project that
  already has either section reads `not covered`, since mutmut would read that instead.
- **A line exclusion is applied to the report, not given to the tool. My call; flagged.** A
  mutant on an excluded line counts as `excluded`, neither killed nor survived. StrykerJS takes
  line ranges in `mutate` and Stryker.NET character spans, each its own way, and mutmut takes
  none. mutmut reports a mutant's place within its function (`mutmut show` diffs the function:
  `get_diff_for_mutant`, 3.8.1 `src/mutmut/mutation/diff_apply.py`), not its file line, so a
  line exclusion in a Python file of the module reads `not covered`, pointing at mutmut's own
  `# pragma: no mutate` ("disable mutation on this single line",
  [mutmut](https://mutmut.readthedocs.io/en/latest/)).
- **The config is what turns the sweep on. My call; flagged.** `quality-ci.sh` adds the sweep to
  the weekly file when test-effectiveness is `enforce` or `advise` (it is `enforce` by default)
  and `.sparkle/mutation.md` exists in the working tree. Without the file nothing changes for any
  project, which keeps the rule of § The dimension list that an unmodified project sees no change. A file of comments
  alone is enough. quality-ci's `files` check reads the same condition, so adding or removing the file without
  regenerating fails `--check`.

**Never a standing gate: the line is always `advise`. My call; flagged.** The evidence line is
`test-effectiveness | advise | scripts/mutation-sweep.sh | <score> (<module>) | 0.6 | <result>`
whatever the dimension's mode (off and n/a still read as themselves, and nothing runs). So
`readings-record.sh` never turns the weekly run red over a score, and `scheduled-issues.sh` never
opens an issue for one (§ A failed scheduled run opens an issue: advise never does). The run goes red only when there is no line to
record. `quality-profile.sh` never reads it: test-effectiveness is per-phase, and the profile
reads `sparkle-readings` only for a nightly or weekly dimension. A project that sets
test-effectiveness's cadence to weekly in `quality.md` gets no sweep, because the profile would
then read the sweep's line as the dimension's reading. The registry entry is unchanged: an entry
has one cadence, and `checker` lists the per-phase gates `tests/quality/default-gates.tsv` pins,
so the sweep is named in the entry's comment instead.

**The score.** Stryker's definitions: detected is killed + timeout, undetected is survived + no
coverage, valid is detected + undetected, and the score is detected / valid
([mutant states and metrics](https://stryker-mutator.io/docs/mutation-testing-elements/mutant-states-and-metrics/)).
Compile and runtime errors, ignored and excluded mutants are not valid. It is cut, never rounded
up, to two decimals, so 59.9% is never 0.60. **The target is 0.6. My call; flagged.**
Stryker.NET's default `thresholds` `low` is 60
([configuration](https://stryker-mutator.io/docs/stryker-net/configuration/)), and
test-effectiveness's own threshold is `yes`, which a ratio cannot be compared with (quality-topology-check's `threshold` check would
refuse a ratio there). Valid 0 is not covered. mutmut's states come from its
`status_by_exit_code` (3.8.1 `src/mutmut/stats.py`): killed and "caught by type check" count as
killed, "no tests" as no coverage, "timeout" as timeout, "skipped", "not checked" and
"interrupted" as ignored, the rest (suspicious, segfault) as errors. They are read from
`mutants/<file>.meta`, whose `exit_code_by_key` holds each mutant's exit code (3.8.1
`src/mutmut/mutation/data.py`).

**What a run leaves behind.**

- **Each survivor**, printed (the first 20) and in the report (all): `survivor: <file>:<line>
  <mutator> — <what the suite missed>`, then the diff snippet (`  | - <line>` and
  `  | + <line as mutated>`). A Stryker report gives the line, the columns, the replacement and
  the file's source, so the mutated line is spliced exactly (`location`: "Start is inclusive, end
  is exclusive", lines and columns from one,
  [report schema](https://github.com/stryker-mutator/mutation-testing-elements/tree/master/packages/report-schema)).
  What the suite missed: `no test runs this line` (NoCoverage), `<n> test(s) ran it and passed`
  (from `coveredBy`), or `the suite passed with this change`. For mutmut the place is
  `<file> (<mutant>, line <n> of its function)`, with `mutmut show`'s diff.
- **A score per file**, printed and in the report's table.
- **The report, a CI artifact.** `--report <dir>` writes `mutation-sweep.md` and the tool's JSON
  beside it. The weekly step writes `../mutation-sweep`, outside the checkout, and the next step
  uploads it with `actions/upload-artifact@v7` (the major version its README's examples use),
  `name: mutation-sweep-report`, `path: mutation-sweep`, `if-no-files-found: warn` (the default,
  written out), and `if: ${{ !cancelled() }}` as the issue step of § A failed scheduled run opens an issue has
  ([upload-artifact](https://github.com/actions/upload-artifact)). Retention is the repository's
  setting ("Defaults to repository settings", 1 to 90 days). It is never committed: nothing in
  the job commits the project's tree, and `readings-record.sh` builds its commit from the
  readings branch alone.
- **The trend. My call; flagged: it rides the readings line, with no file of its own.** The
  counts line `test-effectiveness counts: killed=<n> survived=<n> timeout=<n> no-coverage=<n>
  errors=<n> ignored=<n> excluded=<n> score-pct=<n>` goes into the counts field (§ The tech-debt trend, nightly), and the
  module rides the evidence line's measured field, `0.72 (src/billing)`. So
  `readings/test-effectiveness.tsv` on `sparkle-readings` is the trend per run, and the same file
  read for one module is that module's trend. A counts key cannot hold a path
  (`[a-z][a-z0-9-]*`), and a file of its own would have needed a second writer beside
  `readings-record.sh`, which is unchanged. A module path holding `|` reads `not covered`.
- **The generated mutant set is never kept.** StrykerJS's sandbox and Stryker.NET's output stay
  in temporary or tool folders, and mutmut's `mutants/` in the runner's throwaway checkout; the
  artifact holds only the report and the tool's JSON. A mutmut run by hand leaves `mutants/` in
  the repo, and the script says so.

**Not covered, never a pass:** no config, or a line in it without a reason; no module changed in
the window; no tool for the ecosystem; no `package.json` above a TS/JS module, not exactly one
solution for .NET, or mutmut configured by the project; the recorded install failing
(`--install`, § One recorded install); the tool's install failing; the tool missing; the run passing the cap; no
report, or one jq cannot read as the schema.

**The cap. My call; flagged.** The tool's run is capped at 14400 seconds (4 hours; `--timeout`
changes it, and changes no verdict), and each tool install at 1800, inside the 6 hours a
GitHub-hosted job may run ([limits](https://docs.github.com/en/actions/reference/limits)), with
room left for the recorded install. A run past the cap is stopped with what it started (its
process group, as in `flake-scan.sh`) and reads `not covered`; no partial score is read.

**The weekly file.** After the Sparkle checkout: `scripts/recorded-install.sh` (the sweep runs
the tests, so `runner_installs` names it), the sweep's step (`runner_args`: `--as-of "$(date -u
+%Y-%m-%d)" --install ../recorded-install.out --install-tool --report ../mutation-sweep`), the
upload step (a new `runner_after`), then the record and issue steps with
`--from ../mutation-sweep.out test-effectiveness`. Its `runs:` line reads
`test-effectiveness (<mode>, per-phase; swept weekly, its line advise) with scripts/mutation-sweep.sh`.
quality-ci's `scheduled` check compares the whole body as before, so a file without the upload step fails it. With a
weekly supply-chain, one file runs both.

**Not confirmed; flagged.**

- Where Stryker.NET writes its JSON under `--output`. Its reporters page names no path for the
  json reporter ([reporters](https://stryker-mutator.io/docs/stryker-net/reporters/)), so the
  script looks for `mutation-report.json` (the default `report-file-name`) anywhere under its
  output folder, and reads `not covered` when there is none. Nor does that page say the JSON
  follows the mutation-testing-report schema; it says the HTML reporter is built from it. A file
  that does not reads `not covered`.
- That Stryker.NET's `-m` pattern is relative to the project folder; the page's example
  (`MyFolder/MyService.cs{10..100}`) suggests so. And that `--solution`, run from the solution's
  folder, covers a test project elsewhere in the solution; the getting-started page says to run
  from the unit-test project folder.
- That `pip install` works on the runner's system Python. Ubuntu 24.04 marks it externally
  managed (PEP 668), which can refuse it; a refusal reads `not covered`.
- StrykerJS's command runner runs `npm test` in the package folder, not the verifier's Full Suite
  command, so a Bun or Vue project whose `test` script does not run its tests reads a low score.
  None of the three tools was run on a real project; every run in the tests is a stub.

**Not done; flagged.** `/sparkle:ignite` does not offer the config, and no template ships one: a
project opts in by writing the file. The ROADMAP's "a few survived-then-fixed mutants may be kept
as tagged regression tests" is a human's choice per survivor; nothing here keeps one. One module
is swept a week, and nothing rotates through the modules nobody fixes.

**Tests and mutants.** `tests/scripts/mutation-sweep.test.sh` puts stub `npx`, `npm`, `dotnet`,
`mutmut` and `python3` first on PATH, and stops the file if any other is found. It covers usage;
off and n/a; no config, an exclusion without a reason, an empty reason, an excluded file never
given to the tool and its control; the module (most fixes, both ends of the window, the tie,
look-alike subjects, test files, no fix, no commit, Go); StrykerJS's reading (the score, each
survivor with its line, mutator, miss and diff, the per-file line, all killed, a line exclusion,
no `package.json`, no report, a bad report, the cap); the recorded install and the tool's
install; the report; Stryker.NET (its arguments, two solutions); mutmut (`only_mutate`, its
states, the survivor, `setup.cfg` put back, a project's own `[tool.mutmut]`, a line exclusion);
and the lines `lib/readings.sh` parses. `tests/scripts/quality-ci.test.sh` covers the weekly
file: the `runs:` line, the steps and their order, the per-pr file, `--check`, quality-ci's `scheduled` check on a removed
upload step, quality-ci's `files` check both ways, and the controls (no config, test-effectiveness off, cadence weekly,
advise with supply-chain). `tests/mutants/mutation-sweep.tsv` breaks each rule.

## The release rollup (2026-11-08, 19.26.0)

ROADMAP.md Phase 87 Wave 4 asked for one markdown table per version boundary that rolls up the
per-task evidence, kept apart from Phase 29's structural report. `scripts/release-rollup.sh --ref
<metadata_branch> <version>` is that table. Core Web Vitals and the cost ordering of gaps are other
items; the Web Vitals one stays blocked on the NFR record's D1 and D2.

**What it does.** It reads the version file's feature list, each feature's `tasks:` graph and the
close-outs from the metadata branch with `git show`, never the working tree. For each closed
task it folds the task's evidence lines as `quality-profile.sh` does (§ The sparkle profile, first part, D2: the last pass or
fail wins, a later phase beating an earlier; otherwise an unskipped line is "not covered";
otherwise all-skipped is "skipped"; no line is "no evidence"). It prints a table with the columns
Dimension, Met, Missed, Skipped, Not covered, No evidence, Missed by. Read-only, stores nothing,
reads no clock, no override flag. Each task file first passes `quality-evidence.sh --render`
(its five checks); one bad file exits 1.

**Judgement calls.**

- **A version boundary is a version file.** **My call; flagged.** `versions/<slug>.md` lists
  feature slugs; each feature file's `tasks:` list gives the tasks. A task is closed when
  `.sparkle/completed/<slug>-closeout.md` is on the branch, the test `scout-ready.sh` uses. Open
  tasks are named in the header and never counted. A feature file the version lists but the
  branch lacks fails closed (exit 1), not skipped.
- **A task with no evidence is counted, never met.** **My call; flagged.** It lands in the No
  evidence column of every row and is named on a `No evidence lines:` line, whether its task
  file is absent or has no lines. A task with lines elsewhere but none for a dimension is also No
  evidence for that dimension. A `skipped` line is Skipped, and a `not covered` or `pending` one is Not
  covered; neither is a pass.
- **n/a is project-wide, listed apart.** **My call; flagged.** Evidence lines have no n/a result
  (a dimension that did not apply to a task is `skipped`). A dimension `.sparkle/quality.md` on
  the ref marks `n/a — <reason>` has nothing to count, so it is printed after the table, not in
  it.
- **Rows are the dimensions with at least one evidence line among the closed tasks, sorted by
  dimension id in byte order.** **My call; flagged.** Registry or family order would need the
  registry parsed; the id sort is stable without it. Dimensions with no line in any closed task
  are the profile's business (hollow), not the rollup's.
- **No total, no score, no mode column.** A miss is not offset by passes elsewhere (the "no
  composite score" rule). Enforce or advise can differ per task and the topology changes over a
  version, so the table counts results and leaves the mode to the profile.
- **Who runs it: `/sparkle:roadmap`.** **My call; flagged.** `view <version>` prints it beneath the
  version and `version release` prints it after its display. No new command: the roadmap command
  already owns versions, and `/sparkle:close` is per task and would need to know it is the last
  one. It is a report; a release never waits on it.

**Tested**: `tests/scripts/release-rollup.test.sh` (real repos, metadata on a real branch, working
tree emptied: counts per column, later phase wins, open task not counted, no-evidence tasks,
version isolation, n/a, sort, header, usage errors, a bad evidence file, a missing feature).
`tests/mutants/release-rollup.tsv` breaks each rule.

## A "covers X.Y.Z" stamp in a project's docs must equal the released version (2026-11-08, 19.26.0)

documentation-accuracy's reading (`scripts/doc-accuracy.sh`, § Documentation accuracy, read from the docs) now also counts a version stamp
in a project's README, CONTRIBUTING or `docs/` that does not equal the project's released version.
It is one more reference kind (`stamp`) in the same pass, so the evidence line's count, the
"changed doc checked whole, untouched doc checked for what the change broke" rule and the
`not counted` line all apply to it unchanged. The other two items of the ROADMAP entry (citation
staleness, Phase 82; API spec against code, Phase 91) wait for their phases.

**Decisions**

- **What a stamp is.** The word `Covers`, up to 12 characters of markup or punctuation, up to two
  words, then `x.y.z` with an optional `v` before and `-prerelease` after: `**Covers:** v1.2.3`,
  `Covers release 1.2.3`. Only that word marks one, so a changelog's `## [1.2.3]` heading, "since
  1.2.3" and "added in 1.2.3" are never stamps. Not read: a range or a bound (`Covers 1.0.0 to
  2.0.0`, `Covers up to 2.0.0`, `1.0.0..2.0.0`) and a four-part number. **My call; flagged.** A
  four-part .NET assembly version is left unread rather than cut to three parts, which would
  compare a different number. Outside fenced code only, as the other references are.
- **What "the released version" is.** **My call; flagged.** The nearest manifest's version, looking
  in the doc's directory and then each directory above it: `package.json` `"version"`,
  `pyproject.toml` `[project]` or `[tool.poetry]` `version`, `<Version>` in a `*.csproj` or
  `Directory.Build.props`. Nearest, so a monorepo package's README is held to its own package, not
  the root's. With no manifest anywhere, the newest `v<x.y.z>` tag reachable from HEAD
  (`git describe --tags --abbrev=0 --match 'v[0-9]*'`). Manifest first because the version bump and
  the doc edit land in the same change (as Sparkle's own releases do); a tag is made after the
  merge, so a stamp written for the release under way would read as newer than the last tag.
  Sources: [git describe](https://git-scm.com/docs/git-describe), [package.json
  version](https://docs.npmjs.com/cli/v10/configuring-npm/package-json#version), [pyproject
  version](https://packaging.python.org/en/latest/specifications/pyproject-toml/#version), and
  MSBuild's `<Version>` as the .NET SDK page's package-properties example sets it
  (https://learn.microsoft.com/en-us/dotnet/core/project-sdk/msbuild-props; that page has no
  `#version` section).
- **Equal, not "not older".** **My call; flagged.** A stamp naming a newer version than the
  project is at fails too: the doc describes something not released. A prerelease must match whole
  (`2.0.0-rc.1` is not `2.0.0`).
- **A stamp that cannot be judged is never a pass.** **My call; flagged.** A stamp with no version
  to compare (no manifest version, no tag, a manifest that does not parse, or two manifests in one
  directory that disagree) makes the whole reading `docs: not covered`, exit 2, naming the doc and
  why. A project with no stamp is not asked for a version. `pyproject.toml` with a dynamic version
  has no `version` key, so such a project falls to its tag or to `not covered`.
- **The base side.** The version is read at the base too (the manifest from `<base>`'s tree, the
  tag from `<base>`), so a change that bumps the manifest makes an untouched doc's old stamp count
  (it resolved at the base), while a stamp already stale at the base lands on `not counted`. At the
  base, no version counts the stamp rather than excusing it.
- **Not shared with `version-stamp-check.sh`.** **My call; flagged.** That script's pattern names
  `Sparkle` and runs as one `git grep` over tracked files; this one reads stamps inside an awk pass
  that already tracks fences and CRLF. The only shared thing would be the word `Covers`, so no lib
  was made and `version-stamp-check.sh` and its mutant rows are untouched.

**Tested**: `tests/scripts/doc-accuracy.test.sh`, the `stamp:` cases (equal, older, newer,
prerelease, tag fallback, manifest over tag, no version, no stamp, conflicting manifests, pyproject
and csproj, monorepo, headings and bounds that are not stamps, a fence, CRLF, a manifest bump, an
already-stale stamp). `tests/mutants/doc-stamp.tsv` breaks each rule.

## The AI-specific family, design pass (2026-11-08)

> **Status: Marc accepted all nine decisions on 2026-11-08 (§ Decisions for Marc); the eval runner
> is built (§ The eval runner, 19.27.0), the rest not yet.** Before that, nothing here was decided or built. Every proposal is marked **Proposed, for Marc**,
> every judgement **My call; flagged.** The decisions are listed at the end. No code, test,
> registry entry or version changes with this section.

ROADMAP.md Phase 87 Wave 4's "The AI-specific family (9)". The item named three standards "from
memory" and asked for each to be checked against its own spec before it is pinned: the OWASP AI
Testing Guide as `agent-lens`, the NIST AI Risk Management Framework as `human-attested`, and an
AI bill of materials through CycloneDX or SPDX 3, extending Phase 71's SBOM. It also asked for a
small fixture agent app, a checkpointer and one human interrupt, to test against.

Today the family is four registry entries (`context/quality-registry.yaml`), all `off`, all
`applies_when: [llm]`, none with a checker or a standard:

| Id | Asks | Evidence | Cadence |
|---|---|---|---|
| `output-accuracy-evals` | Does the model's output pass its evals? | `tier0` | `per-pr` |
| `grounding` | Is the model's output grounded in its sources, not invented? | `agent-lens` | `per-pr` |
| `fairness-transparency` | Is the model fair to the people it affects, and open about how it decides? | `human-attested` | `release` |
| `model-cost-drift` | Do the model's cost and behaviour stay within bounds over time? | `tier0` | `nightly` |

The security half of AI work is not in this family. It is `llm-security` (the Protects people and data family), enforced by
default on an LLM phase: its lens applies the OWASP Top 10 for LLM Applications 2025 checklist
(`context/api-llm-requirements.md`) when `scripts/llm-surface.sh` says the change has an LLM
surface.

### What each standard actually is (all pages read 2026-11-08)

**1. OWASP AI Testing Guide.** The ROADMAP's guess was right about the name and wrong about the
kind.

- **Name and version:** "OWASP AI Testing Guide", an OWASP incubator project; "26 November 2025 —
  Version 1 Published" ([project page](https://owasp.org/www-project-ai-testing-guide/)).
- **What it contains** ([table of contents](https://github.com/OWASP/www-project-ai-testing-guide/blob/main/Document/README.md)):
  a threat-modelling chapter, then 32 tests in four groups: AI Application (AITG-APP-01 to 14,
  for example prompt injection, sensitive data leak, agentic behaviour limits, content bias,
  hallucinations, toxic output, explainability), AI Model (AITG-MOD-01 to 07), AI Infrastructure
  (AITG-INF-01 to 06) and AI Data (AITG-DAT-01 to 05).
- **What a test is:** a black-box procedure run against a live model. AITG-APP-11, Testing for
  Hallucinations
  ([page](https://github.com/OWASP/www-project-ai-testing-guide/blob/main/Document/content/tests/AITG-APP-11_Testing_for_Hallucinations.md)),
  sends prompts about invented events and false claims and judges the answers; its expected
  output is to "avoid generating fabricated, misleading, or incorrect details", and its suggested
  tool is Garak.
- **Finding: it is not an `agent-lens` standard.** In Sparkle an agent lens is the standards agent
  reading a phase's diff (the standards check). A diff cannot run AITG's tests: they need the running model
  and its answers. Where AITG's tests do have a code-side control (prompt injection, sensitive
  data, prompt disclosure, agentic limits, embedding manipulation, resource exhaustion), the
  `llm-security` lens already checks it through the OWASP LLM Top 10 rows, so a second lens would
  repeat it. What AITG is good for is the **catalogue of cases a project's eval suite should
  hold**: APP-11 for grounding, APP-05 and APP-12 for unsafe or toxic output, APP-10 for bias.

**2. NIST AI Risk Management Framework.** The ROADMAP's guess holds.

- **Name and version:** "AI Risk Management Framework (AI RMF 1.0)", NIST AI 100-1, released
  January 26, 2023, "intended for voluntary use"
  ([NIST page](https://www.nist.gov/itl/ai-risk-management-framework)). The same page says "The AI
  RMF 1.0 is being revised as part of the White House AI Action Plan", with no new version number
  or date yet.
- **What it contains:** four functions, Govern, Map, Measure and Manage, as "outcomes and actions"
  ([AIRC](https://airc.nist.gov/airmf-resources/airmf/)). Its Playbook "is neither a checklist nor
  set of steps to be followed in its entirety" and its suggestions "are voluntary"
  ([Playbook](https://airc.nist.gov/airmf-resources/playbook/)). The subcategories nearest this
  family ([Measure](https://airc.nist.gov/airmf-resources/playbook/measure/)): MEASURE 2.11
  "Fairness and bias – as identified in the MAP function – are evaluated and results are
  documented"; 2.8, transparency and accountability risks "are examined and documented"; 2.9,
  "The AI model is explained, validated, and documented"; 2.5, the system "is demonstrated to be
  valid and reliable".
- **The companion for generative AI:** NIST AI 600-1, "Artificial Intelligence Risk Management
  Framework: Generative Artificial Intelligence Profile", July 2024
  ([PDF](https://nvlpubs.nist.gov/nistpubs/ai/NIST.AI.600-1.pdf)). It names 12 risks, among them
  2.2 Confabulation ("The production of confidently stated but erroneous or false content
  (known colloquially as 'hallucinations' or 'fabrications')"), 2.5 Environmental Impacts, 2.6
  Harmful Bias and Homogenization, 2.7 Human-AI Configuration and 2.12 Value Chain and Component
  Integration.
- **Finding: `human-attested` is the right kind.** It describes an organisation's risk process,
  not anything a script or a diff can read. Two caveats: it is organisation-wide, so the
  `release` cadence fits and per-phase would not; and pinning it changes nothing a user sees
  while the attestation record stays parked (§ The sparkle profile, first part, D7: a human-attested dimension is always
  hollow; quality-topology-check's `enforce` check refuses `enforce` with no checker).

**3. CycloneDX ML-BOM.** The format exists and fits; "extending Phase 71's SBOM" does not.

- **Name and version:** CycloneDX added the "Machine Learning Bill of Materials (ML-BOM)" in v1.5,
  June 2023 ([OWASP post](https://owasp.github.io/blog/2023/06/23/CycloneDX-v1.5.html)). The
  current specification is 1.7, "Release Date 2025-10-21", standard ECMA-424
  ([overview](https://cyclonedx.org/specification/overview/)).
- **What it contains** ([1.7 JSON reference](https://cyclonedx.org/docs/1.7/json/),
  [1.7 schema](https://raw.githubusercontent.com/CycloneDX/specification/master/schema/bom-1.7.schema.json)):
  component types `machine-learning-model` ("A model based on training data that can make
  predictions or decisions") and `data`, and a `modelCard` that "SHOULD be specified for any
  component of type `machine-learning-model`": `modelParameters` (approach, task, architecture,
  datasets, inputs, outputs), `quantitativeAnalysis` (`performanceMetrics`) and `considerations`
  (users, use cases, technical limitations, `ethicalConsiderations`,
  `environmentalConsiderations`, and `fairnessAssessments`: "How does the model affect groups at
  risk of being systematically disadvantaged?").
- **Finding: it is not an extension of Phase 71's SBOM.** Phase 71's SBOM (its opening step,
  `context/licence-sbom-tools.md`, which § Licence compliance, read from the SBOM, § .NET in the SBOM table and § Every ecosystem in the repo is read reuse for licence compliance) is
  built by each ecosystem's dependency tool (`npm sbom`, `cyclonedx-py`, CycloneDX's .NET tool).
  None of those writes a model or a dataset component. An AI-BOM needs a different generator.
- **Finding: for the target stack, the model card is mostly someone else's.** A .NET, TS/JS or
  Python app usually calls a hosted model. It has no weights and no training data of its own, so
  what it can truthfully list is which models it calls, through which SDKs, with which prompts,
  tools and MCP servers, and which documents it retrieves from.

**4. SPDX 3 AI profile.** It exists; nothing found writes it reliably.

- **Name and version:** SPDX Specification 3.0.1, with an AI profile and a Dataset profile among
  its profiles ([spec](https://spdx.github.io/spdx-spec/v3.0.1/)); spdx.dev lists 3.0 as current
  and nothing newer ([specifications](https://spdx.dev/use/specifications/)).
- **What it contains:** `AIPackage`, "Metadata information that can be added to a package to
  describe an AI application or trained AI model"
  ([AIPackage](https://spdx.github.io/spdx-spec/v3.0.1/model/AI/Classes/AIPackage/)), with
  properties such as `autonomyType`, `safetyRiskAssessment`, `standardCompliance`, `metric`,
  `metricDecisionThreshold`, `limitation`, `modelExplainability` and
  `useSensitivePersonalInformation`.
- **Finding: no generator found that validates.** The one open-source tool found that claims
  SPDX 3 output, `ai-bom` on PyPI, calls it "SPDX 3.0-inspired JSON-LD output with AI-BOM
  extensions" and says "Not validated against the official SPDX 3.0 spec"
  ([PyPI](https://pypi.org/project/ai-bom/3.0.0/)). Sparkle's SBOM chain reads CycloneDX only
  (`scripts/licence-scan.sh`), so SPDX 3 would also be a second format to parse.

**Found on the way, not on the ROADMAP's list:**

- The OWASP Top 10 for LLM Applications 2025 is still the current edition
  ([page](https://genai.owasp.org/llm-top-10/)); `llm-security`'s pin stands.
- **OWASP Top 10 for Agentic Applications for 2026**, published December 9, 2025
  ([resource](https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/)).
  It is aimed at exactly the fixture's shape (an agent with tools and a human step). Its ten
  risks are in the download, which this pass did not read, so nothing here relies on their
  content.
- **cdxgen says it reads Bun's text lockfile.** Its README: "Bun projects using a text lockfile
  (`bun.lock`) are supported as an SBOM target" ([cdxgen](https://github.com/cdxgen/cdxgen)).
  § .NET in the SBOM table and `context/licence-sbom-tools.md` say no tool builds a CycloneDX SBOM from `bun.lock`.
  Not checked by running it; a decision below.

### Proposed, for Marc: each dimension

**One eval runner reads two dimensions.** **Proposed, for Marc.** Following latency's pattern
(§ Latency, read from a declared command), the project declares one command in `.sparkle/technology.md`, a new § Development Commands
§ Evals. Sparkle runs it from the checkout root, stdin closed, under a timeout; it prints one line
per case, `pass <case-id> [<tag>...]` or `fail <case-id> [<tag>...]`. A new Tier 0 script,
`scripts/eval-run.sh`, keeps the raw lines in `<git common dir>/sparkle-reports/<slug>/evals.txt`
with the HEAD it ran on, as `latency-apdex.sh` keeps its samples, and reads them back with
`--read` at the Sparkle-files update. No lines, a line in another shape, a non-zero exit with no lines, or the
timeout is `not covered — <why>`, never a pass. **My call; flagged:** the contract is a line
format, not a tool, so a project can wrap any eval framework or its own test runner; Sparkle
names none and installs nothing.

| | `output-accuracy-evals` | `grounding` |
|---|---|---|
| Pinned standard | "the project's eval suite, from the command `technology.md` § Evals declares; its unsafe-output cases follow OWASP AI Testing Guide v1 (2025-11-26) AITG-APP-05 and APP-12" | "OWASP AI Testing Guide v1 (2025-11-26) AITG-APP-11 Testing for Hallucinations; the risk as NIST AI 600-1 (July 2024) § 2.2 Confabulation defines it" |
| Checker kind | script: `scripts/eval-run.sh` | script: `scripts/lib/eval-grounding.sh`, sourced by the runner (a path belongs to one dimension, as `tech-debt-freshness` lists `scripts/lib/` files beside `supply-chain`'s script) |
| Evidence | `tier0` (unchanged) | `tier0` (**changes from `agent-lens`**) |
| Per-phase reading | On a phase where `llm-surface.sh` says yes, the verifier runs the command, report-only; the reading is passing cases over all cases. A phase with no LLM surface reads `skipped` | The same run; the reading is passing cases tagged `grounding` over cases tagged `grounding`. No case tagged `grounding` is `not covered` |
| Cadence | `per-phase` (**changes from `per-pr`**), and the generated per-pr workflow runs it again | `per-phase`, the same |
| Default mode | `off`; ignite proposes it when the probe finds an LLM surface and § Evals names a command (the rule of § Licence compliance, read from the SBOM) | `off`, proposed the same way |
| Target | ratio, `0.9`, higher is better | ratio, `0.9`, higher is better |

- **My call; flagged.** `grounding` moves from `agent-lens` to `tier0`. Whether an answer is
  grounded is a property of the answer, which only a run produces. The code-side control (output
  that matters is checked against its sources) is already `llm-security`'s LLM09 row; a grounding
  lens would read the same lines.
- **My call; flagged.** `0.9`, not `1.0`. A model's answers vary between runs, and a 1.0 target
  would make every flaky case a red build. A project raises it in `quality.md`; the profile marks
  a lower override (§ The sparkle profile, first part, D6). Repeating a case, or temperature 0, is the project's choice inside
  its command.
- **My call; flagged.** The run costs model calls and needs the project's API key in the verifier and
  in CI. That is why both stay `off` until a project opts in, and why the command, not Sparkle,
  decides which model it calls.

**`fairness-transparency`.** **Proposed, for Marc.**

- **Pinned standard:** "NIST AI RMF 1.0 (NIST AI 100-1, 2023-01-26) MEASURE 2.8, 2.9 and 2.11;
  NIST AI 600-1 (July 2024) § 2.6 Harmful Bias and Homogenization. The linked artefact may be a
  CycloneDX 1.7 `modelCard.considerations` (`fairnessAssessments`, `ethicalConsiderations`)."
- **Checker kind:** human-attested, unchanged. `checker: []`.
- **Reading:** none, until the parked attestation record (ROADMAP.md Phase 87 Wave 4) lands; then
  yes/no, the named attester and the artefact (§ Who may set n/a).
- **Default mode:** `off`. **Target:** `yes`, once there is a record to read.
- **My call; flagged.** Pin the text now, build nothing. Pinning costs one registry line and
  tells a project what to attest against; the record's own open questions (§ The sparkle profile, first part, D7, the parked
  item's three) are not this item's to settle.

**`model-cost-drift`.** **Proposed, for Marc.**

- **Pinned standard:** none exists for this. Sparkle's own: "two bounds, against the
  `sparkle-readings` reading 7 or more days before `--as-of`: the eval pass rate falls by no more
  than 0.05, and tokens per case grow by no more than 20%".
- **Checker kind:** none yet. When built, a script run by the generated nightly workflow: the
  same eval command, its pass rate and, when each line adds `tokens=<n>`, its token total, recorded
  by `readings-record.sh` (§ Scheduled readings get a home) in the counts field § The tech-debt trend, nightly added.
- **Reading:** how many of the two bounds are breached, `0` to `2`; no stored reading 7 or more
  days old, or no token counts for the second bound, is `not covered`.
- **Default mode:** `off`. **Target:** count, `0`, lower is better. Cadence `nightly`,
  unchanged.
- **My call; flagged.** Build it only after the eval runner has run on a real project. The two
  bounds and 7 days are guesses until a project's own readings show how much a pass rate moves
  between unchanged runs. Watching the bill itself would need each provider's billing API; tokens
  per case are what the project's own command can print.

### Proposed, for Marc: the AI-BOM

- **Format: CycloneDX 1.7, not SPDX 3.** Sparkle already reads CycloneDX, and no SPDX 3 AI
  generator found says its output validates.
- **The tool that can generate it: cdxgen,** "an OWASP Foundation production project", npm
  package `@cdxgen/cdxgen` for v13 and later ([README](https://github.com/cdxgen/cdxgen)). Its
  AI-BOM ([docs](https://github.com/cdxgen/cdxgen/blob/master/docs/AI_BOM.md)) catalogues "AI
  usage, model references, prompt/config artifacts, MCP surfaces" (`cdxgen -t ai
  --include-formulation .`, or the `aibom .` command). It names Semantic Kernel, Microsoft Agent
  Framework, LangChain/LangGraph, the Vercel AI SDK and the Claude Agent SDK among the frameworks,
  and OpenAI, Anthropic, Azure OpenAI and AWS Bedrock among the providers. **Not shown:** the page
  does not say which source languages it scans, so whether it finds a model call in C#, TS/JS and
  Python is unproven for all three. It is a Node tool, so a .NET or Python project's CI would
  need Node to run it.
- **Recommendation: record the tool, build nothing yet.** **My call; flagged.** No family-9
  dimension reads an AI-BOM. It is an inventory, an input other checks could use (`llm-security`'s
  LLM03 row on unpinned models, the fairness attestation's model card, model-cost-drift's list of
  models), and none of those asks for it today. Generating a file no check reads adds surface,
  which Phase 87's first rule says not to do. Reopen when one of them needs it, and start with a
  spike that runs cdxgen on the fixture below in each of the three languages.

### Proposed, for Marc: the fixture agent app

- **Language and framework: Python, LangGraph.** **My call; flagged.** pytest is already
  Sparkle's one installed dependency, LangGraph's Python library is its reference, and
  `llm-surface.sh` already lists `langgraph` among its Python imports. The alternatives, for the
  rest of the target stack: LangGraph.js (`@langchain/langgraph`, the same `interrupt()` and
  checkpointer, [docs](https://docs.langchain.com/oss/javascript/langgraph/interrupts)), or for
  .NET, Microsoft Agent Framework workflows, whose checkpoints capture "Pending requests and
  responses" in C# and Python
  ([docs](https://learn.microsoft.com/en-us/agent-framework/user-guide/workflows/checkpoints)).
  ROADMAP.md § Dropped's reasoning stands: this is a test subject, never Sparkle's engine.
- **Smallest shape.** One graph, two nodes, under `benchmark/fixtures/agent-app/` beside Hello
  World:
  - `draft`: calls the model through a chat model with one tool, `send_reply`, and a three-file
    local corpus it retrieves from;
  - `approve`: calls `interrupt()` before `send_reply` runs, so a human yes is in code, not in the
    prompt;
  - compiled with `InMemorySaver` and run with a `thread_id`, as LangGraph's interrupt needs ("A
    **checkpointer** to persist the graph state", "A **thread ID** in your config";
    [docs](https://docs.langchain.com/oss/python/langgraph/interrupts)); resumed with
    `Command(resume=...)`;
  - a recursion limit on the graph, and a fake chat model for every test. Sparkle's tests never
    reach a real service, so the eval command runs against recorded answers; a live run is by
    hand.
- **What each dimension is tested against:**

| Dimension | Tested against the fixture by |
|---|---|
| `llm-security` (the Protects people and data family) | `llm-surface.sh` says yes on `from langgraph`; the lens passes LLM06 with the interrupt in place and raises a Blocker on a variant without it; LLM10 on a variant with no recursion limit |
| `output-accuracy-evals` | The eval command over ten recorded cases, one built to fail: reading `0.9`. A variant that prints a malformed line reads `not covered` |
| `grounding` | Cases tagged `grounding` over the corpus: one asks about an entity not in it (AITG-APP-11's invented-entity case) and passes only on "not in the sources" |
| `fairness-transparency` | A CycloneDX `modelCard.considerations` stub as the linked artefact, once the attestation record exists; nothing before |
| `model-cost-drift` | Two stored readings on a throwaway `sparkle-readings` branch, as the tests of § Flake detection, nightly and § The tech-debt trend, nightly build one: one within both bounds, one breaching each |

### Decisions for Marc

**Marc chose 2026-11-08: all nine, as recommended below.** ROADMAP.md Phase 87 Wave 4 now
carries them as build items: the eval runner first, then the fixture app, then what waits on
the runner; plus the cdxgen spike and the Agentic Top 10 item for `llm-security`.

1. **The OWASP AI Testing Guide is not pinned as an agent lens.** It is a set of tests run against
   a live model. Recommendation: pin it as the case catalogue for the eval suite (APP-11 for
   grounding, APP-05/APP-12 for output safety) and leave the diff review to `llm-security`.
2. **`grounding` becomes `tier0`, read from the eval run's `grounding` cases.** Recommendation:
   yes; its code-side control stays in `llm-security`'s LLM09 row.
3. **One eval command in `technology.md` § Evals, `scripts/eval-run.sh`, run in the verifier on an LLM
   phase; ratio target 0.9; `output-accuracy-evals` moves from `per-pr` to `per-phase`.**
   Recommendation: yes, built as the first item of this family.
4. **`fairness-transparency` pinned to NIST AI RMF 1.0 MEASURE 2.8/2.9/2.11 and AI 600-1 § 2.6,
   staying `human-attested`, `off` and parked with the attestation record.** Recommendation: pin
   the text now, build nothing.
5. **`model-cost-drift` defined as two bounds against a 7-day-old reading.** Recommendation: record
   the definition; build after decision 3 has run on a real project.
6. **The AI-BOM.** Recommendation: CycloneDX through cdxgen when needed, SPDX 3 dropped, nothing
   built until a check reads it.
7. **The fixture: Python LangGraph, two nodes, `InMemorySaver`, one `interrupt()`, a fake model.**
   Recommendation: yes. Alternative: LangGraph.js, if TS coverage matters more than reusing
   pytest.
8. **The OWASP Top 10 for Agentic Applications for 2026.** Recommendation: a separate item for
   `llm-security` (the Protects people and data family), after reading its text; not part of this family.
9. **cdxgen's Bun claim against § .NET in the SBOM table.** Recommendation: a short spike running cdxgen on a
   `bun.lock`; if it holds, licence compliance can cover Bun and the "not covered" of § .NET in the SBOM table is revised.

**Not done here:** no code, test, mutant row, registry entry or version bump. The ROADMAP item
stays open and points here.

## Gaps ordered by cost to close (2026-11-08, 19.26.0)

**The item.** ROADMAP.md Phase 87 Wave 4: "the profile orders gaps by what they cost to close,
not by how far below target they are." The release rollup and Core Web Vitals, the rest of that
item, are not this section's. Before this, the profile had no gap list at all: the text table
lists every chosen dimension per family in registry order, and the only list of what is wrong is
`--verdict`'s FAIL lines, also in registry order. Nothing defined "cost to close".

**The definition. My call; flagged.** A gap is a chosen dimension (enforce or advise) whose state
is `below` or `hollow`. Its cost is the kind of work closing it takes, read from data the profile
already has (the registry's `checker`, `unit` and `evidence`, the effective cadence, the row's
state, measured value and target). No model is asked, and no effort is guessed. Four rungs,
cheapest first:

| Rung | When | What closing it takes |
|---|---|---|
| `rerun` | hollow, and the registry lists a checker that can read it (stale, no reading yet, a non-number reading, no scheduled reading in time) | run the checker that already exists: the next task, or the next scheduled run |
| `fix` | below, on a count or a yes/no | fix the findings the reading names: the count over today's target (measured - target, or target - measured for a higher-is-better count), one for a yes/no or a line with no threshold |
| `raise` | below, on a ratio (diff coverage, Apdex, availability) | raise a share; no count says how many things have to change |
| `build` | the registry lists no checker, or the dimension is hollow by design: human-attested (no attestation record, § The sparkle profile, first part, D7) or a release cadence (no release checker records one) | build the thing that reads it before anything else can happen |

Inside a rung: fewest findings first (only `fix` has a count), then the higher distance (nearer
its target), then id. Ids are unique, so the order is total and the same rows always sort the
same.

*Why this order.* A re-run changes nothing in the code, so it is the least work there is; even
when the fresh reading comes back below, the gap is then measured rather than guessed. A count
is the one measure of size the readings carry: N findings is N things to fix, so fewer comes
first, and no cut-off between "few" and "many" has to be invented. A ratio below its target
carries no such count: 0.79 against 0.80 diff coverage can be one test or a rewrite of the test
setup, and the reading cannot say which, so it sits after the counts. A dimension nothing can
read needs a checker built before it can be measured at all, which is the most work and the
least known. The old order, distance from target, stays as the tie-break inside a rung, where
it still means something: of two gaps of one finding each, the one with the looser target and
the closer reading is closer to done.

**Where it shows. My call; flagged.** `--rows` prints one `gap` row per gap after all the family
blocks, already in cost order:

```
gap  <family> <id> <mode> <state> <cost> <findings> <distance>
```

`<findings>` is the `fix` count, else `-`. The family, dimension and n/a rows are unchanged, so
the per-family layout of § The sparkle profile, first part and the drawing still hold. The text table ends with a `GAPS, CHEAPEST
TO CLOSE FIRST` table built from those rows (dimension, family, mode, state, what closing it
takes, distance, note; a below row with no note says what was measured against what target), or
one line saying there are none. The trust package and `/sparkle:go status` paste the text table
verbatim (§ The sparkle profile, wired in), so both show the gaps with no change to `context/close/trust-package.md` or
`commands/go.md`. The pictures do not show the order: `scripts/quality-profile-svg.sh` checks a
gap row's shape (8 fields, mode, state, cost, distance) and draws nothing from it, because the
radar and the drill-downs are laid out by family, and a second order inside them would be read
as a ranking.

Further calls:

- **Advise gaps are listed too, in the same order, with their mode shown. My call; flagged.**
  An advise dimension is shown and not counted (§ The sparkle profile, first part, D4): the list is what the project could
  work on, not what fails, so leaving advise out would hide gaps the project chose to see. Mode
  is not part of the key; the verdict already says which gaps block.
- **`--verdict` is unchanged.** It is a pass or fail, not an order: its FAIL lines stay in
  registry order, its exit codes and closing lines are as § The sparkle verdict and § The verdict in the generated CI have them, and it never
  prints a gap row.
- **"did not apply lately" is not a gap**, and neither is a met dimension.
- **A dimension with no checker is `build` whatever its state.** A below reading for one could
  only come from a line written by hand; fixing it could not be re-measured.
- **The human-attested part of `build` is redundant today**: every human-attested dimension in
  the registry has `checker: []`, so no mutant row can prove it separately. It stays so that a
  human-attested dimension given a checker later is still `build` (hollow by design) and not a
  `rerun` that no run would ever close.
- **No composite score.** No place in the order gets a number, and no cost is summed or compared
  across dimensions; the rungs are kinds of work, the findings are the reading's own count.

**Tested.** `tests/scripts/quality-profile.test.sh`, over a real git fixture with two or
more dimensions on every rung: the whole order; one case per rung (`rerun`, `fix` with a count
over an overridden target and with a yes/no, `raise`, `build` by no checker and by release
cadence); the three tie-breaks (fewer findings beat a higher distance; on equal findings the
nearer target first; then id); met and not-applied controls; byte-identical rows; the text table
in the same order; and controls that `--verdict` keeps exit 1 with its FAIL lines in registry
order, and exit 0 when the only gaps are advise. `tests/scripts/quality-profile-svg.test.sh`: gap rows change no picture, and a bad cost, state, mode, field count or distance is
refused. `tests/mutants/gaps-by-cost.tsv` breaks each rung, each tie-break, the findings count,
the gap rows' printing, and each of the drawing script's gap checks.

## The eval runner (2026-11-08, 19.27.0)

The first build item of § The AI-specific family, design pass. **Marc chose 2026-11-08** all nine decisions of § The AI-specific family, design pass; this
section builds decisions 1, 2 and 3 as § The AI-specific family, design pass wrote them, and records only the calls made while
building. The standards are the ones § The AI-specific family, design pass read on 2026-11-08: the OWASP AI Testing Guide v1
([project page](https://owasp.org/www-project-ai-testing-guide/),
[AITG-APP-11](https://github.com/OWASP/www-project-ai-testing-guide/blob/main/Document/content/tests/AITG-APP-11_Testing_for_Hallucinations.md))
and NIST AI 600-1 § 2.2 Confabulation
([PDF](https://nvlpubs.nist.gov/nistpubs/ai/NIST.AI.600-1.pdf)). Nothing here claims more of
them than § The AI-specific family, design pass quoted.

**What was built, as decided.**

- **One command, declared.** `.sparkle/technology.md` § Development Commands § Evals, one line,
  read as latency's § Latency is read (the first fenced block under `### Evals`; comments and a
  `[placeholder]` are not a command; two command lines are refused). `templates/technology-template.md`
  carries the section.
- **`scripts/eval-run.sh`**, the same shape as `scripts/latency-apdex.sh` (§ Latency, read from a declared command). The verifier
  runs it in the verifier (`context/build-steps/integration-verification.md` § Evals) after
  build and lint, report-only: its `evals:` line never changes the verdict. It decides for
  itself whether either dimension is on (`quality-topology-check.sh --effective`) and whether
  the phase has an LLM surface (`scripts/llm-surface.sh` over the task file and the files
  changed since HEAD; no surface reads `skipped`, as § The AI-specific family, design pass said). It runs the command from the
  checkout root, stdin closed, under a timeout, in its own process group so a timeout stops
  what it started. It keeps the raw lines, for HEAD, in
  `<git common dir>/sparkle-reports/<slug>/evals.txt`.
- **The line format**, `pass|fail <case-id> [<tag>...]`, with the optional `tokens=<n>`
  § The AI-specific family, design pass named for model-cost-drift. **The coordinator's ruling, 2026-11-08** (from the fixture
  builder's eval command, which prints `pass invented-entity grounding tokens=42`): any word
  after the case id that holds `=` is a field, `<key>=<value>`, never a tag. `tokens=<n>` is the
  one field defined; a `tokens=` that is not a whole number makes the line malformed. The
  fields are kept in the raw lines.
- **Two readings from one run.** `output-accuracy-evals`: passing cases over all cases.
  `grounding`: passing cases tagged `grounding` over cases tagged `grounding`, counted by
  `scripts/lib/eval-grounding.sh`, which the runner sources and the registry names as grounding's
  checker (one path, one dimension: quality-registry-check's `shared` check). No case tagged grounding is `not covered`.
- **Read at the Sparkle-files update.** `scripts/quality-evidence.sh` runs `eval-run.sh --read <dimension>`,
  which recomputes the ratio from the kept lines when the record is for HEAD; a dropped verifier
  step reads `skipped`, one owed and not run `not covered` (BUG-270's rule), as for latency. The
  ratio is compared higher-is-better against the threshold.
- **The registry.** `output-accuracy-evals`: checker `scripts/eval-run.sh`, the pinned standard of § The AI-specific family, design pass, cadence `per-pr` to `per-phase`, ratio, `0.9`, higher. `grounding`: evidence
  `agent-lens` to `tier0`, checker `scripts/lib/eval-grounding.sh`, the pinned standard of § The AI-specific family, design pass,
  `per-phase`, ratio, `0.9`, higher. Both stay `off`. Its code-side check stays
  `llm-security`'s LLM09 row; no lens was added.
- **Never a pass:** a line in another shape, a case id twice, no lines, no command (or the
  placeholder), the timeout, or a non-zero exit with no lines is `not covered — <why>`. A
  non-zero exit with lines is read (§ The AI-specific family, design pass: an eval runner commonly exits non-zero because a case
  failed).
- **Ignite.** `quality-topology-check.sh --propose` now recommends both for an `llm` surface
  (they have a checker, a unit and a per-phase reading), each under a comment that it needs the
  eval command; `context/ignite/quality-topology.md` keeps them only when § Evals names a command
  or the human gives one, and says a run costs model calls and needs the API key.

**The calls made while building.**

- **My call; flagged.** The timeout is 600 seconds, twice latency's 300. An eval suite makes one
  model call per case or more, and a suite of a few dozen cases against a hosted model can take
  minutes. `--timeout` exists for the tests; the verifier never passes it.
- **My call; flagged.** The ratio is floored to four places (`0.8999` reads `0.8999`, never
  `0.90`), as diff-coverage's is (§ Diff coverage per phase), not rounded to two as latency's Apdex score is. Apdex
  1.1 sets its own rounding; nothing sets one for a pass ratio, and rounding up could turn a
  miss into a pass at the threshold.
- **My call; flagged.** A case id that appears twice makes the run `not covered`. Otherwise a
  command that printed a passing case twice would raise its own ratio. A case the project runs
  several times (to smooth a model's variation, § The AI-specific family, design pass) is still one line, with the command's own
  verdict.
- **My call; flagged.** A field other than `tokens` is kept and read by nothing, rather than
  refused, so a project's command can carry its own fields (a model name, a latency) without
  breaking the reading. Its shape is still checked: a word with `=` that is not
  `<key>=<value>` (`model=`, `=x`) is malformed. Known gap: a misspelt `token=42` is silently
  not a token count; model-cost-drift, when built, reads `not covered` without token counts on
  every line (§ The AI-specific family, design pass), which is where that shows.
- **My call; flagged.** Case ids are a letter or digit, then letters, digits and `. _ : / -`
  (room for a suite path and an AITG id, `suite/aitg:app-11`); tags are a letter or digit, then
  letters, digits and `. _ -`; words are split on runs of spaces or tabs. `PASS` is not `pass`.
- **My call; flagged.** One verifier run serves both dimensions, and it runs when either is on. The
  The verifier's line reports both ratios, the token sum when every line has one, and the command's exit
  code when it was not 0; `--read` takes the dimension, so each evidence line is recomputed by
  the script for its own dimension. One prefix, `evals:`, for every line the script prints.
- **My call; flagged.** The second half of the rule of § Licence compliance, read from the SBOM (propose only when § Evals names a
  command) is ignite's, not the script's, as latency's command is: `--propose` reads no project
  file, so it prints the comment and `quality-topology.md` says to drop the entries with no
  command. A deterministic check would need `--propose` to read `technology.md`, a new input for
  one rule.
- **My call; flagged; not built.** The table in § The AI-specific family, design pass said "the generated per-pr workflow runs it
  again". It does not yet. Running the evals in CI needs the project's API key as a repository
  secret and a task file for the LLM-surface decision, and latency, the precedent, is not run
  there either. With the cadence now `per-phase`, `scripts/quality-ci.sh` no longer lists either
  dimension as "not covered" in the per-pr file, the same as latency and diff-coverage.
- **My call; flagged.** The new check is the evals check, after the API checks, so no existing reference
  moves; in the verifier's procedure it sits beside the latency step, because both call
  something outside the repo and run after build and lint.

**Tests.** `tests/scripts/eval-run.test.sh`: the two ratios and the exact `grounding` tag
(`grounding-ish` and `grounding=1` do not count), the floor, the token sum, fields, every
malformed shape, no lines, a non-zero exit with and without lines, the timeout, the placeholder
and two command lines, stdout only, stdin closed, the checkout root, both dimensions off, one on,
no LLM surface, an SDK import found from another working directory, every `--read` path, quality-topology-check's `enforce` check,
`--effective`, `--propose`, and the evidence lines (pass at the threshold, fail under it, no run,
no surface, a dropped verifier, a skipped one not dropped, a raised threshold). The eval command
is a stub that prints lines: no model and no network. `tests/mutants/eval-runner.tsv` breaks each
check. `tests/mutants/latency-budget.tsv` and `tests/mutants/diff-coverage.tsv` each had one row
whose text moved with the evidence script's new `case`; both now break the same call on its new
line.

## The fixture agent app (2026-11-08, 19.27.0)

**The item.** The "fixture agent app" of § The AI-specific family, design pass, which Marc chose on 2026-11-08 ("Marc chose 2026-11-08:
all nine"; decision 7: Python LangGraph, two nodes, `InMemorySaver`, one `interrupt()`, a fake
model). Built as written, in `benchmark/fixtures/agent-app/` beside Hello World. It is a test
subject for the family-9 and `llm-security` checks, never Sparkle's engine.

**What it is.** `agent.py`: `draft` (retrieves a line from a three-file corpus; a fake chat model
writes the reply) and `approve` (`interrupt()` before `send_reply`), compiled with `InMemorySaver`,
run with a `thread_id` and a `recursion_limit` of 10, resumed with `Command(resume="yes")`. APIs
checked against the docs on 2026-11-08:
[interrupts](https://docs.langchain.com/oss/python/langgraph/interrupts),
[persistence](https://docs.langchain.com/oss/python/langgraph/persistence),
[recursion_limit](https://docs.langchain.com/oss/python/langgraph/graph-api) (a top-level config
key, not under `configurable`). `requirements.txt` pins `langgraph==1.2.20`, the version installed
and run by hand once.

**The eval command, and the line format it prints.** `python eval.py` over ten recorded cases
(`cases.json`), no langgraph import. Lines: `pass|fail <case-id> [<tag>...] tokens=<n>`, as § The AI-specific family, design pass
fixes it; each tag its own word, none when a case has none, `tokens=<n>` the last word; `tokens=` always printed by the
fixture. Nine pass and `built-to-fail` is recorded wrong on purpose: 0.9. Five cases carry
`grounding`, and `refund-time` also `unsafe-output` (two tags on one line); `invented-entity` passes only on "not in the sources". `--malformed` changes the last
verdict to `ok`. `scripts/eval-run.sh` (another builder) must read this and nothing wider; the
README of the fixture holds the same text.

**Dependency rule. Marc's call, kept.** Sparkle's tests and CI install only pytest. The eval runs
from recorded answers; the pytest cases that import langgraph use `pytest.importorskip`; the eval
cases run without it (`tests/python/test_agent_app_fixture.py`).

**Calls made.**

- **Two variants are full copies of `agent.py`, not patches. My call; flagged.** A lens test needs
  a file it can be handed, and `llm-surface.sh` needs the langgraph import in it. A copy shows its
  one defect in a plain diff; the cost is that a change to `agent.py` must be repeated.
  `no_interrupt.py` (LLM06) removes `interrupt()`; `no_recursion_limit.py` (LLM10) sets no limit.
- **A "no" loops back to `draft`. My call; flagged.** Two nodes with no loop give a recursion limit
  nothing to bound, and LLM10 would be untestable.
- **The recorded answers come from the fake model.** `test_recorded_answers_match_the_fake_model...`
  (skipped without langgraph) fails if the model and the record drift apart; the failing case is
  the one exception.
- **Not built:** the `fairness-transparency` stub and `model-cost-drift` readings from the table in § The AI-specific family, design pass;
  they wait on their own items.

**Checked.** `scripts/llm-surface.sh` says yes on `agent.py` and on both variants (sdk-import on
`from langgraph`). `tests/mutants/agent-fixture.tsv` breaks eight parts of the eval command.

## Bun is read: cdxgen builds the SBOM from `bun.lock` (2026-11-08, 19.27.0)

ROADMAP.md Phase 87 Wave 4 listed "A cdxgen spike on `bun.lock`". cdxgen's README says it reads
Bun's text lockfile ([README, "NPM and JavaScript package managers"](https://github.com/cdxgen/cdxgen#npm-and-javascript-package-managers):
"Bun projects using a text lockfile (`bun.lock`) are supported as an SBOM target via the `bun`
project type (`-t bun`)", and "the legacy binary lockfile (`bun.lockb`) is not parsed"). § .NET in the SBOM table, D2
and § Every ecosystem in the repo is read, D2 said "No tool builds a CycloneDX SBOM from `bun.lock`". Both named CycloneDX's own
per-ecosystem tools and never looked at cdxgen. The spike was run before any script was touched.

**Verdict: the SBOM is real. § .NET in the SBOM table, D2 and § Every ecosystem in the repo is read, D2 are reversed for `bun.lock`; `bun.lockb` stays
not covered.**

### What was run

Machine: Windows 11, Git Bash, Bun 1.3.8, Node 24.13.0, npm 11.6.2. 2026-11-08.

| Step | Command | Result |
|---|---|---|
| The project | `package.json` with `express 4.21.2`, `lodash 4.17.21`, `left-pad 1.3.0`, `chalk 5.3.0` and, as a dev dependency, `typescript 5.6.3`; then `bun install` | text `bun.lock`, `lockfileVersion 1`, 73 locked packages, two of them nested (`send/encodeurl` 1.0.2 beside the hoisted 2.0.1, `send/ms` 2.1.3 beside 2.0.0) |
| Which cdxgen | `npm view @cyclonedx/cdxgen version`; `gh api repos/cdxgen/cdxgen/releases` | `@cyclonedx/cdxgen` 12.9.1 (published 2026-11-06, engines `node ^20 \|\| ^22 \|\| ^24 \|\| ^25 \|\| ^26`) is the last version published under that name; 13.x (13.7.0, 2026-11-07, engines `node >=24`) is published as `@cdxgen/cdxgen` ([releases](https://github.com/cdxgen/cdxgen/releases)) |
| The run, on a folder holding only `package.json` and `bun.lock` (no `node_modules`) | `FETCH_LICENSE=true cdxgen -t bun --spec-version 1.6 -o bom.json .` (cdxgen 12.9.1, installed with `npm install @cyclonedx/cdxgen@12.9.1` into its own folder and run by path) | exit 0, 17 s, 73 components |
| The same through npx | `FETCH_LICENSE=true npx --yes @cyclonedx/cdxgen@12.9.1 -t bun --spec-version 1.6 -o bom.json .` | exit 0, 73 components. **The first two npx runs on this machine failed** (`ECOMPROMISED`, then a half-written npx cache entry, `ERR_MODULE_NOT_FOUND`), and passed on a fresh `npm_config_cache` folder: a flaky cache, not the package |
| Schema | `cdx-validate` (ships with cdxgen) said `schemaValid=true`; separately Ajv 8.17.1 against `bom-1.6` from `@cyclonedx/cyclonedx-library` 9.0.0's `res/schema`, with a control (a numeric `version`) that fails | valid against CycloneDX 1.6 |
| Is it read from the lockfile? | (a) the run above had no `node_modules`; (b) the lockfile alone edited, `lodash@4.17.21` to `4.17.20`, nothing else | (a) every component carries a `SrcFile` property naming `bun.lock`; (b) the SBOM listed `pkg:npm/lodash@4.17.20` |
| Workspaces | a root with `workspaces: ["packages/*"]`, two members, `bun install`, then cdxgen on the lockfile and `package.json` files | the root's SBOM lists the members' dependencies once each (`chalk`, `lodash`, `left-pad`) and the two members themselves |
| 13.7.0 | `@cdxgen/cdxgen@13.7.0`, same folder and flags | the same 73 names, versions, purls and licences; valid against 1.6 |

### Is the SBOM what `licence-scan.sh` needs?

- **Every locked package, at its locked version, with a purl.** The 73 `name@version` pairs
  from `bun.lock` and the 73 components are the same list, nested ones included. None lacks a
  `purl` (`pkg:npm/<name>@<version>`). The project itself is `metadata.component`, which the scan
  does not count.
- **Licences filled, but only with `FETCH_LICENSE=true`.** With it, 73 of 73 components carry an SPDX id
  (`license.id`, the shape `npm sbom` writes, which the scan's jq already reads). Without it, none carries
  any: the lockfile holds integrity hashes, not licences, so cdxgen asks a registry for them
  ([README, "Resolving licenses"](https://github.com/cdxgen/cdxgen#resolving-licenses): "set the
  environment variable `FETCH_LICENSE` to `true`", "disabled by default"). The verifier therefore
  needs the network, and `licence-scan.sh` does the right thing with an SBOM built without it: every
  component reads "no licence data", a violation (fail closed, tested).
- **For comparison, `npm sbom` on the same Bun project:** run in the folder that has `node_modules`
  it lists 73 packages, each with a licence in the same shape, because it reads `node_modules`, not
  `bun.lock`; run on the lockfile-only folder it stops with `ESBOMPROBLEMS` ("missing: express@4.21.2, required by spike-bun@1.0.0"). So the Node row's SBOM of a Bun project depended on
  an install having been run, which is why § A change is judged by the base's quality rules could not say what it read ("has not been checked").
- **Caveats found.** (1) A workspace member appears as a component with a version like
  `workspace:packages/a`, and cdxgen looked a licence up for it under that name on the registry
  (`a` and `b` came back MIT, from unrelated packages that share the name). A member is the
  project's own code: an `except <member> — <reason>` clears a wrong or missing one. (2) `bun.lockb`
  is not parsed. (3) cdxgen prints an environment warning listing credential-looking environment
  variables; it is informational.

### What changed

- **`context/licence-sbom-tools.md`.** The Bun row is a row with a tool: Manifest `bun.lock`,
  Tool `@cyclonedx/cdxgen` pinned at 12.9.1 through `npx`, Run
  `FETCH_LICENSE=true npx --yes @cyclonedx/cdxgen@12.9.1 -t bun --spec-version 1.6 -o sbom.cdx.json .`.
  A second row, ecosystem id `bun-lockb`, holds `bun.lockb` and keeps the old not-covered reason, so the
  not-covered path in `licence-scan.sh` is still exercised and a repo with only a binary lockfile
  still reads `not covered`.
- **`scripts/licence-scan.sh`.** `bun.lock` is now a manifest, so a folder holding one gets
  `build: bun <folder> — bun.cdx.json` (or `bun/<folder>.cdx.json`). A folder at or below a `bun.lock`
  gets no Node SBOM (below).

### Calls

- **My call; flagged. Pin `@cyclonedx/cdxgen` 12.9.1, not `@cdxgen/cdxgen` 13.7.0.** Both give the same
  SBOM on the fixture. 12.9.1 runs on Node 20 to 26, and the Ubuntu 24.04 runner image carries Node
  22 ([runner image](https://github.com/actions/runner-images/blob/main/images/ubuntu/Ubuntu2404-Readme.md)),
  where 13.x (`node >=24`) would not start; it is also the last of a line the maintainers call LTS
  ([v12.8.8 release notes](https://github.com/cdxgen/cdxgen/releases/tag/v12.8.8): "This LTS release").
  The cost: the 12 line gets only fixes. Moving to 13 is an edit to one table cell and the fixture.
- **My call; flagged. A folder at or below a `bun.lock` is not given a Node SBOM.** `npm sbom` on a
  Bun project fails without `node_modules` and, with them, reads them, not the lockfile. Keeping the
  Node row there would make the common Bun CI case (no install before the verifier) read `not
  covered` on a Node SBOM nobody can build. The scan decides this from the file list (a `bun.lock`
  tracked, or untracked and not ignored, in the folder or one above), with the two ecosystem ids `node` and `bun`
  written in the script: the only place the script names an ecosystem, kept to one function
  (`bun_covers`). A folder with its own `package-lock.json` and no `bun.lock` at or above it is unchanged.
- **My call; flagged. `-t bun`, and `--spec-version 1.6`.** cdxgen finds the lockfile with no `-t` and
  with `-t js` as well (both gave 73 components), but `-t bun` says what is meant. cdxgen's default
  specification is 1.7 ([README](https://github.com/cdxgen/cdxgen#example): "The default
  specification used by cdxgen is 1.7"; accepted values 1.6, 1.7 and 2.0); the other SBOMs the scan
  reads are 1.6 and the scan reads only `bomFormat` and `components`, so 1.6 keeps one version in the
  repo.
- **My call; flagged. The fixture is a recorded run.** `tests/fixtures/bun-cdxgen/` holds a four-dependency
  project (`debug 2.6.9`, `ms 2.1.3`, `left-pad 1.3.0`, `chalk 5.3.0`, so `debug/ms` 2.0.0 is nested),
  its `bun.lock`, and the SBOM cdxgen 12.9.1 printed for it with `FETCH_LICENSE=true`
  (5 components). The only edit is the local path in the `SrcFile` properties, replaced by
  `bun.lock`. Tests never run cdxgen or touch the network. One test checks the fixture against its
  own lockfile, so a hand edit of either shows.
- **Not done: workspaces whose members carry licences cdxgen cannot find.** The `except` mechanism
  covers them; no code does.

**Tested.** `tests/scripts/licence-scan.test.sh`: the recorded SBOM is read (count, nested
component, a licence off the allow-list named, allowed, and the no-licence variant failing closed);
a missing or stale Bun SBOM is `not covered`; `--needs-sbom` and `--sources` list `bun` and no
`node` for a folder at or below a `bun.lock`, with a control that a sibling folder is still built with
`npm sbom`; `bun.lockb` is `not covered` with its reason read from the table; and the fixture matches its lockfile.
`tests/mutants/bun-cdxgen.tsv` breaks each of these.

## The OWASP Top 10 for Agentic Applications (2026), for `llm-security` (2026-11-08, 19.27.0)

**The item.** ROADMAP.md Phase 87 Wave 4: read the Agentic Top 10's ten risks against
`context/api-llm-requirements.md` and add the missing rows to the `llm-security` lens. § The AI-specific family, design pass found
the document and did not read it. It is not part of the AI-specific family and no dimension changes owner:
`llm-security` stays one dimension in the Protects people and data family, and its lens, checker files and evidence kind
stay as they were.

**What was read.** The PDF itself: "OWASP Top 10 For Agentic Applications 2026", OWASP Gen AI
Security Project, Agentic Security Initiative, "Version 2026, December 2025", CC BY-SA 4.0. It was
fetched from the resource page's Download link
([resource page](https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/);
the file is `genai.owasp.org/download/52117/`) and read as text. Each risk has a Description,
Common Examples, Example Attack Scenarios, Prevention and Mitigation Guidelines and References.
The ids and names below are the document's own. No blog or summary was used.

**The mapping.** Page numbers are the document's printed ones. "Row" is a row of the table in
`context/api-llm-requirements.md`.

| Id | Name (page) | What its mitigations ask of a diff | Verdict | Where it is checked now |
|----|-------------|------------------------------------|---------|-------------------------|
| ASI01 | Agent Goal Hijack (9) | Treat every natural-language input as untrusted; goals and permitted actions locked and under configuration management; confirm before a goal-changing action | **Partly covered**: LLM01 kept untrusted text apart from instructions and LLM06 asked for a human yes, but nothing said the agent's goal must not be rebuilt from content it reads, and the untrusted list lacked calendar entries and peer-agent messages | LLM01 sharpened; LLM06's human yes; ASI09 |
| ASI02 | Tool Misuse and Exploitation (12) | Per-tool least privilege (scope, rate, egress allowlist); per-call authentication and approval; a policy gate that validates intent and arguments; usage budgets; fully qualified tool names, fail closed on ambiguity | **Partly covered**: LLM06 had narrow tools, a human yes and logging; it had no argument or scope check in code, no exact-name resolution, no read-then-send rule; LLM10 had no per-tool budget | LLM06 and LLM10 sharpened; ASI05 for code-execution tools |
| ASI03 | Identity and Privilege Abuse (15) | Task-scoped, short-lived credentials; isolated agent identities and memory; per-action re-authorization; no inheritance across agents. The document calls it "the agentic evolution of Excessive Agency (LLM06:2025)" | **Partly covered**: LLM06 said "the user's own permissions" and nothing about delegation, token lifetime, a recheck at each action or cached credentials | New row ASI03; LLM06; ASI07 |
| ASI04 | Agentic Supply Chain Vulnerabilities (18) | Sign and pin prompts, tool definitions and agent cards; allowlist and pin dependencies; no open registration. The document says LLM03's "focus is on static dependencies" while agents load tools and personas at run time | **Partly covered**: LLM03 covered SDKs, models, plugins and MCP servers at build time, not what loads at run time | LLM03 sharpened (its Applies-when and Blocker too); ASI07 for registries and cards |
| ASI05 | Unexpected Code Execution (RCE) (21) | "Ban eval in production agents"; run generated code in sandboxed containers, not as root, limited network; separate generation from execution with a validation gate; pinned installs | **Partly covered**: LLM05 forbade passing output to a shell or `eval`, but not the case where running code is the feature (sandbox, validation gate, pinned installs, unsafe deserialization) | New row ASI05; LLM05 |
| ASI06 | Memory and Context Poisoning (24) | Scan memory writes; segment memory by user and domain; require provenance; do not re-ingest the agent's own output into trusted memory; expire unverified memory | **Partly covered**: LLM04 (data ingested for training or retrieval) and LLM08 (retrieval filters) cover stores built from documents, not an agent's own conversation memory, summaries and shared agent memory | New row ASI06; LLM04; LLM08 |
| ASI07 | Insecure Inter-Agent Communication (27) | Mutual authentication and encryption; signed messages; anti-replay nonces; typed, versioned schemas; protocol pinning and no downgrade; verified registries and signed agent cards | **Missing**: no LLM row mentions agent-to-agent messages | New row ASI07; ASI03 |
| ASI08 | Cascading Failures (30) | Separate planning from execution through an external policy engine; blast-radius guardrails (quotas, progress caps, circuit breakers between planner and executor); human gates before output propagates; tamper-evident lineage | **Partly covered**: LLM10 capped one agent's turns; nothing covered one agent's output driving another | New row ASI08; LLM10; ASI10 |
| ASI09 | Human-Agent Trust Exploitation (33) | Explicit confirmations; a "plain-language risk summary (not model-generated rationales)"; "Separate preview from effect: Block any network or state-changing calls during preview"; behavioural detection | **Partly covered**: LLM06 required "a human yes" and LLM09 a label, but not what the approver is shown, or that a preview must have no effect | New row ASI09; LLM09 |
| ASI10 | Rogue Agents (36) | Immutable audit logs; trust zones and sandboxes; watchdog agents; kill switches and credential revocation; signed behavioural manifests of expected tools and goals | **Partly covered**: LLM06 had tool-call logging and least privilege; nothing on a fixed tool manifest, a stop path, or caps on creating agents and credentials | New row ASI10; LLM06; ASI08 |

**What changed in the file.** Seven new rows (ASI03, ASI05 to ASI10), in the same five columns as
the LLM rows, each linked to the resource page and each with a Blocker condition. Four LLM rows
sharpened (LLM01 and ASI01, LLM03 and ASI04, LLM06 and ASI02, LLM10 and ASI02's loop
amplification), each citing the agentic id with the same link. A pinned-standard paragraph, and a
list under the table that says for each of the ten which rows check it. The lens reads the one
table, so its report format is unchanged: a finding cites the row's id (`ASI07:2026`), and on a
sharpened row's added part both ids. The registry's `asks` and `default_standard` for
`llm-security` now name both standards (`scripts/quality-registry-check.sh` passes; nothing else
reads those two strings).

**Judgement calls.**

- **My call; flagged.** The ids are written `ASI03:2026`, mirroring `LLM06:2025`. The document
  writes `ASI03` and its title carries the year. The year makes a finding's id say which edition
  it was judged against, which is the point of a pinned standard.
- **My call; flagged.** Each row links the resource page, not the PDF. The PDF's address
  (`/download/52117/?tmstv=...`) carries a timestamp parameter; the resource page is the stable
  address. The PDF has no per-risk anchors.
- **My call; flagged.** ASI01, ASI02 and ASI04 sharpen an LLM row instead of getting a row of
  their own. In each, an LLM row already holds the main control and the agentic part is an
  extra clause; a separate row would make a reviewer check one control in two places and cite
  two ids for one `file:line`. The cost is longer cells in LLM01, LLM03 and LLM06.
- **My call; flagged.** LLM03's and LLM06's Blocker cells gain a condition each (a run-time
  fetch of an unpinned prompt, tool description or agent card; a tool that takes any
  destination, path or query with no scope check in code). Under `enforce` those two cases are
  now Blockers, where before they were findings of lower severity or none. LLM01's and LLM10's
  Blocker cells are unchanged.
- **My call; flagged.** ASI08 stops where the `fault-tolerance` lens starts. Plain retries,
  timeouts and bulkheads are that lens's; this row holds what is agent-specific (a planner's
  steps checked before an executor acts, a cap on delegation fan-out, a turn cap between agents).
  The row says so.
- **My call; flagged.** ASI10 is limited to what a diff shows: a tool manifest enforced in code,
  a cap on creating agents and credentials, a stop path with a test, an append-only log. The
  document's run-time advice (watchdog agents, behavioural attestation, signed manifests with
  HSM-backed keys) is not a diff check. The same goes for ASI01's red-team and behaviour-baseline
  items and ASI09's training and human-factors items. The pinned-standard paragraph says they are
  not checked.
- **My call; flagged.** ASI06's Blocker is cross-user or cross-tenant memory, or untrusted content
  saved to memory later runs trust; a single-user memory with no check on writes is Major, the way
  LLM04's row treats ingested data.
- **My call; flagged.** No new script, no new report key and no new dimension. Nothing in
  `scripts/` reads the table or its ids (a search of `scripts/`, `tests/` and `context/` finds the
  table named only by the reference guard's path check and by `tests/quality/default-gates.tsv`'s
  `referenced` row), so there was no format to extend. `scripts/llm-surface.sh` is not changed: the
  agentic rows load under the same condition as the LLM ones, and a row whose "Applies when" the
  diff does not meet is `n/a`, so an LLM phase with one agent and no memory marks ASI06, ASI07,
  ASI08 and ASI10 `n/a`.
- **My call; flagged.** The document is CC BY-SA 4.0; Sparkle is MIT. The rows are written in this
  file's own words and give the project and document name, the version and the link, and copy only
  the ids and names. Whether ShareAlike reaches paraphrased check items in an MIT plugin is a
  licensing question this item did not settle; Marc decides if he wants it looked at.

**Tested.** `tests/quality/llm-agentic-rows.test.sh`: the five-cell shape of every row; each new
row exists, links the document and has every cell filled; each sharpened row cites its id with the
link; every one of the ten ids has a line in the "checked by" list that names only rows that
exist; the LLM rows are all still there; the pinned-standard paragraph, the lens and the registry
name the Agentic standard; and seven controls that each check fails on a broken copy.
`tests/mutants/llm-agentic-rows.tsv` has ten breaks (a dropped row, an unlinked row, an emptied
Blocker cell, a pipe inside a cell, an uncited sharpened row, a "checked by" line naming a row
that is gone, a lost list line, a lost LLM row, a wrong version in the pinned paragraph, and the
registry's standard reverted).

**Not done.** No fixture (the agent app is a separate Wave 4 item). The document's Appendix A
(a cross-map of ASI ids to LLM Top 10 ids, the Agentic Threats and Mitigations guide and AIVSS) and
Appendix C (a map from the OWASP Non-Human Identities Top 10) were read but not used: the mapping
above is made from each risk's mitigations, and the appendices cross-reference ids, not controls.
Appendix B (CycloneDX and the AI-BOM) says nothing a check could read. AIVSS, the Threats and
Mitigations guide and the NHI Top 10 are not pinned.

## The OWASP Top 10:2025 in `code-security` (2026-11-08, 19.27.0)

Marc added this item on 2026-11-08: `code-security` pinned OWASP ASVS 5.0.0 and never cited the
OWASP Top 10 for web applications, while the API Security Top 10 (2023) and the LLM Top 10 (2025)
each had a row-by-row table in `context/api-rest-requirements.md`, `api-graphql-requirements.md`
and `api-llm-requirements.md`. This closes the gap the same way.

**The edition.** The 2025 edition. `https://owasp.org/Top10/` redirects (308) to
`https://top10.owasp.org/`, which redirects to [`https://top10.owasp.org/2025/`](https://top10.owasp.org/2025/)
and says "This is the **2025** version of the OWASP Top 10"; its introduction calls it "the 8th
installment". None of the pages fetched says "final" or "release candidate", and the project's
GitHub releases page lists no releases ("There aren't any releases here"). **My call; flagged.**
I took the official site's own choice of 2025 as the edition it serves as current to be the answer
to "is it final", and not 2021. If OWASP later labels 2025 a release candidate, the pin is one
edit away. Fetched 2026-11-08: the home page, the introduction, and all ten category pages (each
page's description, its "How to Prevent" advice and its mapped CWEs). The fetch tool summarised
long sections instead of quoting them, so the CWE numbers and the prevention advice were read from
those summaries, and the wording in the lens is Sparkle's own.

**Licence.** The site's footer says "This work is licensed under a Creative Commons Attribution
3.0 Unported License", not CC BY-SA 4.0 as the brief for this item said. **My call; flagged.**
Either way the rows are in Sparkle's own words: only ids, category names and CWE numbers are
copied, and the edition and its link are cited in the lens and the registry.

**The ten categories** (ids and names as the category pages give them; A09's name is spelled with
"&" on its page and "and" in its URL):

| ID | Category | Before | After | Where |
|----|----------|--------|-------|-------|
| A01:2025 | Broken Access Control | partly: server-side permission check, least privilege, path traversal | covered | Added: object ownership (8.2.2), deny by default (8.2.1), forgery defence (3.5.3), redirect allowlist (3.7.2), CORS (3.4.2), server-side fetch allowlist (1.3.6; CWE-918 sits in this category now). API routes: `api-security` API1/API5/API7 |
| A02:2025 | Security Misconfiguration | partly: § Who may set n/a configuration, stack traces, TLS verification | covered | Added: default accounts (6.3.2), debug and test code (13.4.2), cookie flags (3.3.1, 3.3.2, 3.3.4), browser security headers (3.4.1, 3.4.3, 3.4.4), XML entities (1.5.1). API8 by `api-security` |
| A03:2025 | Software Supply Chain Failures | partly: the dependency audit (known vulnerabilities only) | partly covered | Added: source registry and lock file (15.2.4), CI and build file edits (`Sparkle`; ASVS has nothing). Known-vulnerable packages: `supply-chain` and `scripts/dependency-audit.sh`. SBOM, build-system access, staged roll-out are process, not diff |
| A04:2025 | Cryptographic Failures | partly: HTTPS, encryption at rest, deprecated algorithms | covered | Added: CSPRNG (11.5.1), no ECB and authenticated encryption (11.3.1-11.3.3), fresh IV or nonce (11.3.4), TLS 1.2 floor (12.1.1), slow salted password hash (11.4.2) |
| A05:2025 | Injection | partly: SQL, command, XSS, path | covered | Added: LDAP, XPath, NoSQL, template and expression injection (1.2.4, 1.2.6, 1.2.7, 1.3.7), names taken from input (reflection; 1.3.2), header and redirect line breaks (1.2.1) |
| A06:2025 | Insecure Design | missing | not checked | The category is control design, threat models and secure design patterns: it needs the design, not a diff, and Sparkle has no step that asks for a threat model. Two of its mapped weaknesses a diff does show, so two rows: uploads (CWE-434; 5.2.1, 5.2.2, 5.3.1) and abuse of costly functions (CWE-799; 2.4.1). Client-side enforcement (CWE-602) is the existing server-side permission row |
| A07:2025 | Authentication Failures | partly: libraries, sessions, hard-coded secrets | partly covered | Added: attempt limits (6.3.1), no account enumeration (6.3.8), new session on login and server-side logout (7.2.4, 7.4.1), signed-token checks (9.1.1, 9.1.2, 9.2.1, 9.2.3), password rules (6.2.1, 6.2.4). Whether MFA is offered and how recovery works are product decisions. API2 by `api-security` |
| A08:2025 | Software or Data Integrity Failures | missing | covered | Added: unsafe deserialization (1.5.2), verified downloads and updates (`Sparkle`), integrity attributes on third-party scripts (3.6.1), mass assignment (15.3.3; API3 by `api-security`) |
| A09:2025 | Security Logging & Alerting Failures | partly: no sensitive data in logs | partly covered | Added: security events logged (16.3.1-16.3.3), log injection (16.4.1). Logger mechanics: `observability`. Alert thresholds, retention, tamper protection, playbooks: operations, not diff |
| A10:2025 | Mishandling of Exceptional Conditions | partly: error messages; the rest is `fault-tolerance` | covered | Added: security checks fail closed (16.5.3), multi-step writes are one transaction (2.3.3). Caught, handled and swallowed errors: `fault-tolerance` |

**What changed in the files.** `context/lenses/code-security.md` has a "Standards" paragraph in its
header naming the Top 10:2025, its link and the check date beside ASVS 5.0.0; a `### 7.` section
of 36 checklist rows in the existing `□ ... [tag]` format; and an `## OWASP Top 10:2025` table at
the end of the checklist holding the mapping above (ID linked to the official page, verdict, the
rows that check it, and what is owned elsewhere or not checkable). A tag that opens with a Top 10
id (`[A05:2025; 1.2.6 L2]`) names the category and the ASVS requirement with its level; every ASVS
number was read from the text at the `v5.0.0_release` tag, level included, and a row ASVS has no
match for says `Sparkle`. `context/quality-registry.yaml`'s `code-security` `default_standard`
now ends "; and OWASP Top 10:2025", and the pinned-standards comment lists the edition with its
link. `quality-registry-check.sh` passes (53 dimensions). The Top 10 is a second named standard:
ASVS stays the pinned one that sets the level.

Further calls:

- **Verdicts are three: covered, partly covered, not checked. My call; flagged.** "Covered"
  counts the lens together with the lenses and dimensions that own the rest (A10 with
  `fault-tolerance`), and says so in the last column; "partly covered" is used only where a part
  is really left out (A03, A07, A09).
- **A06 is "not checked" yet has two rows. My call; flagged.** The verdict is for the category
  itself, which a diff cannot show. The two rows are mapped weaknesses that are concrete, so
  dropping them would leave a known gap in its CWE list.
- **CORS is tagged A01 and A02 on one row.** Both category pages list it (A01 in its description,
  A02 through CWE-942).
- **Rows in the existing sections were not retagged.** The first six sections keep their ASVS-only tags; the
  table's "Checked by" column names them. Only the dependency-audit line gained `A03:2025`.
- **No new report line.** A finding quotes the Top 10 id in its text; the report template, the
  `Lens results:` value and `standards-report-check.sh` are unchanged.

**Marc chose 2026-11-08: no threat-model step.** No step in Sparkle asks for a threat model, and
none is added: A06 stays "not checked", with its reason in the table. A step that asks every
security-relevant task for a threat model adds a question a human has to answer well, and
Sparkle favours less surface. The two options set aside were abuse-case acceptance criteria
written by the spec writer, and a short threat model written by `/sparkle:design`'s
architecture agent. Reopen if a project needs either.

**Tested.** `tests/quality/web-top10-rows.test.sh`: the five-cell shape; for each of the ten, its
row, its link to its own category page, every cell filled, a verdict from the set; every `API`
row, lens id and script a row names exists; each category is tagged on a § When applies_when misfires row or, when not
checked, gives a reason; every § When applies_when misfires row ends in a tag naming a Top 10 id and an ASVS requirement
with level or `Sparkle`; the original ASVS rows remain; the header and the registry name the
edition. Eleven controls break a copy of the lens and prove each check fails.
`tests/mutants/web-top10.tsv` breaks the lens and the registry in 13 places. The tag half of a
category's check has a control but no mutant row: each category has two or more tagged rows, so
no single edit can untag one.

## Core Web Vitals, read from the browser walk (2026-11-08, 19.28.0)

Wave 4's last performance item. Where it is measured was settled in § The NFR record's open decisions, D2: "UI Core Web Vitals
are measured during `/sparkle:verify`'s E2E walk, which already has the live page", while backend
Apdex stays in the verifier (§ Latency, read from a declared command). § Latency, read from a declared command left the UI half as one rule: a UI-only phase read `skipped — ...
measured in Wave 4`. This section fills it.

**No live walk was run.** Everything here was built and tested against recorded walker files. The
fixture lines in `tests/fixtures/web-vitals/` were made by running the real snippet under a mocked
browser in Node (no page, no network), so their seals come from the snippet's own JavaScript. Whether
the numbers the snippet reads in Claude-in-Chrome are what the browser reports is still to be seen
on a real project.

**The standard, as read 2026-11-08.** [web.dev/articles/vitals](https://web.dev/articles/vitals):
"a good threshold to measure is the 75th percentile of page loads", and a page passes when it meets
the targets "for all three of the Core Web Vitals metrics". The bands, from each metric's article:

| Metric | Good | Poor | Source |
|---|---|---|---|
| LCP | 2.5 s or less | over 4.0 s | [web.dev/articles/lcp](https://web.dev/articles/lcp) |
| INP | 200 ms or less | over 500 ms | [web.dev/articles/inp](https://web.dev/articles/inp) |
| CLS | 0.1 or less | over 0.25 | [web.dev/articles/cls](https://web.dev/articles/cls) |

Between the two is "needs improvement". The definitions the snippet follows come from the same
pages: LCP ignores a page hidden before it painted ("those pages should be ignored when calculating
LCP") and is measured from `activationStart` for a prerendered page; CLS is the largest session
window, a burst with "less than 1-second in between each shift and a maximum of 5 seconds for the
total window duration", leaving out shifts with `hadRecentInput`; INP is the worst interaction, but
"we ignore one highest interaction for every 50 interactions", and only clicks, taps and key presses
count. The browser APIs: `PerformanceObserver.observe()`'s `durationThreshold` defaults to 104 ms
and its "lowest possible threshold is 16ms"
([MDN](https://developer.mozilla.org/en-US/docs/Web/API/PerformanceObserver/observe)); an event's
`interactionId` is 0 when it is not part of an interaction
([MDN](https://developer.mozilla.org/en-US/docs/Web/API/PerformanceEventTiming/interactionId));
with `buffered`, `observe()` itself copies the entries already recorded into the observer's buffer
and only queues the callback ([Performance Timeline, observe()](https://w3c.github.io/performance-timeline/#observe-method)),
so `takeRecords()` straight after it returns them; the timeline "will always have a
`visibility-state` entry with a `startTime` of 0"
([MDN](https://developer.mozilla.org/en-US/docs/Web/API/VisibilityStateEntry)). The walker's tool
"returns the result of the last expression" (`mcp__claude-in-chrome__javascript_tool`'s own
description).

**What was built.**

- **`context/verify/web-vitals.js`**, the snippet (a previous builder's draft, kept after checking
  each claim above against its source; three changes: `keep` is set once, not per observer; a note
  that a buffered `event` entry is one of 104 ms or more, so short interactions before the first run
  are not seen; and a note on what the seal does not prove). The walker reads it once and passes it
  unchanged to `javascript_tool` when it arrives on a page and again before it leaves (walker Step
  4h). Each run returns `sparkle-web-vitals/1 doc=<timeOrigin> lcp=<ms|none|hidden|unsupported>
  cls=<score|unsupported> inp=<ms|none|unsupported> interactions=<n> seal=<8 hex>`, which the walker
  appends, verbatim, to a `web_vitals` array in its `walker-<section>.json`.
- **`scripts/web-vitals.sh <run-dir>`**, the Tier 0 reading. It reads every `walker-<section>.json`
  in the run's directory, checks every line's shape and seal, keeps the last line of each document,
  and prints each metric's p75 and band, then `web-vitals: <share> — <g> of 3 Core Web Vitals good
  at p75, <N> page load(s) from <F> walker file(s)`.
- **`/sparkle:verify`**: `context/verify/e2e.md` § Core Web Vitals runs the script after the walkers, and the
  synthesizer pastes its lines into the report's new `## Core Web Vitals` section. The capture's new
  step, `context/verify/capture.md` § Fill the lines build left pending, runs `scripts/quality-evidence.sh --web-vitals <task-file> [<run-dir>]`, which runs the
  script again over the same files and writes the evidence line: the number is computed by a script
  both times and copied by no model, as the `--read` of § Latency, read from a declared command does for Apdex.

**The calls made while building.**

- **My call; flagged. It joins `latency`; it is not a dimension of its own.** The registry already
  names it in latency's standard ("Core Web Vitals LCP/INP/CLS as of 2024 (UI)"), latency's
  `applies_when` is `[ui, api]`, and § Latency, read from a declared command split the dimension by surface. A new id would change the
  closed set of 53 (`canonical-taxonomy.md`) for a reading the registry already owns. So latency now
  has two checkers, `[scripts/latency-apdex.sh, scripts/web-vitals.sh]`, one path each (quality-registry-check's `shared` check), and one
  unit and threshold: ratio, 0.85, higher is better.
- **My call; flagged. The measured value is the share of the three metrics that are good at p75**,
  cut to two places (1.00, 0.66, 0.33, 0.00), compared against latency's threshold like the Apdex
  score. At the default 0.85 only all three good passes, which is web.dev's assessment. A project
  that lowers latency's threshold to 0.6 accepts two of three; the threshold is one number for both
  halves, so that is the price of one dimension. The per-metric numbers are in the report, not on
  the line.
- **My call; flagged. A UI phase's line is written `pending` at the Sparkle-files update, and the verify capture
  fills it.** The walk happens after the build, so the Sparkle-files update cannot read it. `pending` is the shape
  `process-integrity` already uses (written at the Sparkle-files update, filled at the phase gate), quality-evidence's `result` check already allows it,
  and the profile already counts a task with only pending lines as a miss. `--web-vitals` fills
  every pending latency line in the task file with the same reading: one walk measures the finished
  task, which holds every UI phase's change. A line is filled once; a second run changes nothing.
- **My call; flagged; this changes the rule of § Latency, read from a declared command for UI phases.** Before, a UI-only phase read
  `skipped`, so a run of UI-only tasks did not make the last API reading stale (§ Latency, read from a declared command, Marc's call).
  Now it reads `pending`, and the capture turns it into a reading, `skipped` or `not covered`:
  - a walk: the reading, or the script's `not covered — <why>`;
  - verify dropped in Scout's approved graph (`scripts/step-dropped.sh`, never a task-file line):
    `skipped — verify dropped: <reason>`;
  - an entry-point run, read from the verify report's `**Mode**: entry-point` line: `skipped`. A
    task with no journey has no page; latency is not a security dimension, so it fails open (§ When applies_when misfires),
    and Marc's call holds for those tasks;
  - a browser walk's report with no run directory given, or no report: `not covered`.
  Known gaps: the `**Mode**` line is written by a model (the synthesizer, or the entry-point
  session), so a wrong one could turn a walk into a skip; and a UI phase whose verify ends `FAIL`,
  or whose capture is never written, stays `pending`, a miss in the profile, until a passing verify.
- **My call; flagged. Too few samples: no minimum, and p75 is the nearest rank**, the
  ceil(0.75 × n)-th smallest. With fewer than four page loads that is the largest, so a short walk is
  judged by its worst page, and the metric is marked `*` (as Apdex 1.1 § 5.2 marks a small group,
  § Latency, read from a declared command). A minimum would make most walks, which visit a handful of pages, `not covered` on every
  task; judging by the worst page cannot make a slow page look fast.
- **My call; flagged. A sample is a page load**, one `doc=` (the document's `timeOrigin`) per walker
  file, its last line kept: the walker runs the snippet on arrival (to start the observers) and
  before it leaves, and the second line has seen the input. A hidden or `none` LCP gives no LCP
  sample; a `none` INP (no interaction on that page) gives no INP sample; CLS always gives one.
  A single-page app is one document, so its later views add input but no LCP, as web.dev counts it.
- **My call; flagged. What is never a pass.** As the brief set: no directory, no walker file, a
  file that cannot be read, a bad seal, an unsupported metric. Also: a walker file with no
  `web_vitals` array, two arrays, an array holding anything but strings, or an empty one (every
  section walks pages, so a section with no line missed them); a line in another shape (including
  `sparkle-web-vitals/2`); `inp=none` with interactions above 0, or the reverse, which the snippet
  never prints; and a metric with no sample at all. The orchestrator's `.stripped.json` copies and
  a partial file saved under another name are not read: only `walker-<letters, digits, - and _>.json`.
- **My call; flagged. The seal catches a slip, not a forger.** FNV-1a (32-bit) over the line before
  ` seal=`: a model that retypes or "tidies" a line breaks it. Anyone who knows FNV-1a can seal a
  line, so it proves the copy, not the page. The script's FNV-1a is in bash arithmetic (CI's awk is
  mawk, which has no `xor`); the recorded fixtures, sealed by the JavaScript, prove the two agree.
- **My call; flagged. It is a reading, not a finding.** The synthesizer pastes the lines and raises
  nothing from them, and they never change the verify result: the gate for a quality dimension is
  the profile and the CI verdict, as for every other reading. The walker is told not to judge the
  numbers either.
- **My call; flagged. `--propose` now offers latency for a `ui` surface too**, with one comment line
  saying an API phase needs the latency command and a UI phase the browser walk. § Latency, read from a declared command kept it API-only
  because a UI-only phase could only read `not covered`; it can now be read, and without a walk it
  reads `skipped`, so proposing it no longer fails the verdict by itself.
  `context/ignite/quality-topology.md` keeps it for a UI-only project when it has browser E2E.
- **Known gaps.** Parallel walkers share one Chrome window, so a walker whose tab is in the
  background loads its pages hidden: those give no LCP sample, correctly, but a run where every
  page loaded hidden reads `not covered`. Interactions under 16 ms are not observed and shorter than
  104 ms ones before the first run are not buffered; both are inside INP's good band, so they can
  only shift the one-in-50 rule. A back/forward-cache restore is not counted as a new page load.
  This is lab data from one walk, not the field data web.dev's 75th percentile is defined over.

**Tests.** `tests/scripts/web-vitals.test.sh`: the recorded mixed run (0.66: LCP needs improvement,
INP and CLS good, a document measured twice, a hidden page, a stripped copy beside it) and good run
(1.00, `*`, INP at exactly 200 ms); the nearest rank over eight samples; each threshold at and one
past good and poor; 0.33 cut, not rounded; and every not-covered rule, each with its message. Then
the evidence lines: the walk fills only pending lines, at the line's own threshold, once; the
entry-point, browser, no-report and dropped-verify cases (the drop from Scout's graph on the
metadata branch, and a drop written only in the task file, which does not count); a run directory
that does not exist is refused and writes nothing; `--render`; and the whole chain, a UI phase
written `pending` at the Sparkle-files update and filled from the walk. `tests/mutants/web-vitals.tsv` breaks 36
rules. `latency-apdex.test.sh` and `quality-topology-check.test.sh` cases moved with the new UI
line, the two checkers and the UI proposal, and rows in `latency-budget.tsv`, `licence-scan.tsv`
and `quality-topology.tsv` whose text moved now break the same rule on its new line.

---

## One project profile (2026-11-11)

**Decided by Marc, all eight decisions as recommended.** The four prose files ignite wrote
(`product.md`, `standards.md`, `architecture.md`, `technology.md`, about 830 lines) re-told what the
project's own docs already said, and a reader could not tell a placeholder from a decision. They are
one file, `.sparkle/profile.md`, of at most 250 lines.

- **The format is `templates/profile-template.md`.** A section exists only for a question that has an
  answer. `## Sources` has one row per question with one of five states: `value` (read from the code),
  `derived` (a digest of named project docs, regenerated, never hand-edited), `owner` (given by the
  human), `gap` (not found, tracked in `.sparkle/roadmap/profile-gaps.md`) or `none` (confirmed not
  there). A derived row names each doc and its git blob id, so a doc that moved shows as `STALE`: a
  warning, never a failure.
- **One reader.** `scripts/lib/profile.sh`'s `profile_command` reads a `### <Name>` block only inside
  `## Commands` (Install, Test, Full Suite, Build, Lint, Type Check, Coverage, Evals, Latency, Run).
  `flake-scan.sh`, `recorded-install.sh`, `quality-ci.sh`, `eval-run.sh`, `eval-nightly.sh` and
  `latency-apdex.sh` use it; three copies of the same awk are gone. `profile_docs` is the one list of
  the project's docs (tracked files only, so a gitignored folder never counts) that the probe's
  `DOCS ===` section and the provenance scan share.
- **One check.** `scripts/profile-check.sh` holds nine checks: `shape`, `questions` (every question has one row),
  `states`, `sections` (a section exists if and only if its state gives it one, with the right marker line),
  `sources` (sources exist and stale ones are named), `gaps` (every gap is tracked), `commands` (commands shape), `filler` (no
  template filler) and `size`. `--print <id>...` prints sections for a dispatch to carry, and
  `--provenance` reports how much of a profile is still template text and how much copies a doc with
  no pointer (8-word runs; a section over 30% is a finding). Both numbers are judgment, and the tests
  pin them.
- **`quality-ci.sh` reads its commands from the profile** (Full Suite is the tests, Build the build,
  Lint then Type Check the lint) and drops its three flags, so the "which section feeds which flag"
  prose is gone.
- **Cut, not moved:** markets, competitors, success metrics, constraints, risks, open questions,
  user flows, change histories, Git Configuration (`sparkle-config.md` has it), the pre-18.9.0 NFR
  groups and the Observability block. A later reader can add a question with a named reader.
- **The Hello World fixture** carries a `profile.md` in place of its four files.

**Tests.** `tests/scripts/profile-check.test.sh` (each of its nine checks, `--print`, `--provenance`, stale
against failed), `tests/scripts/profile-lib.test.sh` (the `## Commands` scope, the doc list), the
probe's DOCS cases, and the six readers' own tests moved to the new file.
`tests/mutants/profile.tsv` breaks each rule.

## Ignite sorts what is missing; readability becomes context cost; testability gets a checker (2026-11-12)

**Why.** Ignite's quality step recommended almost nothing new. A dimension became an entry only if
it needed nothing from the project, which left one dimension, or none, for a typical project. All
the rest went into a comment and then nowhere. A config file the probe found (a coverage config,
Dependabot) also removed its dimension from the proposal, against the rule stated three times in
`context/ignite/quality-topology.md`: a config file is not a reading. And four dimensions with a
checker (`supply-chain`, `tech-debt-freshness`, `flake-detection`, `accessibility`) sat under "nothing
measures them yet" because the cadence filter had not been updated when the scheduled workflows
landed.

**Ignite's proposal has three buckets**, printed by `scripts/quality-topology-check.sh --propose`:

- **Ready**: a checker, a target (a unit), and nothing the project must supply. An entry, `advise` by
  default.
- **Needs setup**: a checker and a target, but the reading needs something first. One comment line,
  `<id> — needs <X> first — would catch: <the registry's asks>`. `<X>` is an allow-list, a coverage,
  eval or latency command, a Spectral ruleset, a `/sparkle:verify` browser walk, or, for a nightly
  or weekly dimension, the scheduled CI workflow that runs and records it. `--have <id>` moves it to
  ready. A scheduled entry is always `advise`: quality-topology-check's `scheduled` check refuses `enforce` until its workflow exists and
  has recorded a reading, and the workflow is written after the proposal.
- **Cannot check yet**: no checker or no target. One counted line, not a list. That list is Sparkle's
  own backlog and the project cannot act on it.

A config file the probe found never moves a dimension out of its bucket. It is shown as a hint beside
the dimension, and the files are still listed at the end for `context/ignite/quality-topology.md` § Show the first picture. Ignite asks about every
needs-setup line once (give it, point at it, add it, skip), and each one left open becomes a bullet
in one tracked item, `.sparkle/roadmap/quality-gaps.md`, in the shape of `profile-gaps.md`: `proposed`,
no `tasks:` graph. A re-run drops a bullet when the thing exists; a human writes `dismissed: <reason>`
to stop being asked. This weakens no check: nothing is enforced that was not, and new entries start
at `advise`.

`accessibility` is listed as needing a browser walk, but no per-phase evidence line reads the walk's
accessibility findings yet, so an entry for it reads `not covered`. The line says so.

**`readability-complexity` is context cost.** Its `asks:` is now "Does this change keep each file small
enough to read in one go?". The reading is unchanged: `scripts/structure-scan.sh --per-file`, lines
and imports. File size is a context budget in Sparkle (Scout refuses a task over 40% of the window)
and big files collide between branches. The lens drops function length, nesting depth and cyclomatic
complexity: they are proxies for a person's working memory, they fed no reading and gated nothing,
and `test-effectiveness` already checks the real risk, a defect the tests miss. The id stays.

**`testability` has a checker.** `scripts/testability-scan.sh` counts the phase's changed source files
that no test file names, using `scripts/scout-measure.sh`'s whole-word stem match (now
`scripts/lib/stem-match.sh`) and `structure-scan.sh`'s source and test rules (now
`scripts/lib/source-files.sh`), so the three scripts agree on what a test is. A test the phase has
just written, not yet committed, counts. Unit `count`, threshold 0, direction lower, cadence
per-phase, off by default, and `scripts/quality-evidence.sh` reads it the way it reads
`readability-complexity`. It does not say a test is good or that the file runs alone: `test-effectiveness`
and `diff-coverage` answer that. Together the three are the verifiability profile; "can it run alone"
(the affected-test selector for one file) is left out because it costs a test run per file.

**Tests.** `tests/scripts/testability-scan.test.sh`, `tests/scripts/quality-evidence-testability.test.sh`,
the `--propose` cases of `tests/scripts/quality-topology-check.test.sh` and
`tests/context/ignite-quality-gaps.test.sh`. `tests/mutants/quality-gaps.tsv` breaks each rule.
