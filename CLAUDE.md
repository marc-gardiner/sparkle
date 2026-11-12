# Sparkle

A Claude Code plugin implementing an agentic build workflow with structured task management, TDD enforcement, and progressive context loading.

## Overview

This plugin provides a complete development workflow system for Claude Code with:
- **Slash commands** for task lifecycle management (one `/sparkle:go` entrypoint, one `/sparkle:spec` front door for shaping work; `/sparkle:ignite` takes no arguments)
- **Scout** — splits a request into a human-approved graph of session-sized tasks, each with a measured token budget and the steps it keeps or drops
- **Subagent delegation** — each command's session runs the steps and hands each step's work to a specialized agent, to prevent context window overflow
- **TDD enforcement**, then one run of the affected tests
- **Progressive context loading** to minimize token usage
- **A plan view** — which tasks are done, in progress (and by whom), ready or blocked, read from git
- **Continuous learning** — verify writes a short capture of each task; close (and reflect, from its reflection) proposes reusable agent rules on a rolling learning PR, and a rule takes effect when that PR merges
- **Spec Writer Agent** — generates feature specifications from the project profile and codebase

## Installation

### From GitHub (Recommended)

```bash
# Step 1: Add the marketplace (one-time setup)
claude plugin marketplace add marc-gardiner/claude-marketplace

# Step 2: Install the plugin
claude plugin install sparkle@marc-gardiner-plugins

# Step 3: Enable it (if the install already did, this prints "already enabled" -- that is fine)
claude plugin enable sparkle@marc-gardiner-plugins
```

Start a new Claude Code session afterwards, or run `/reload-plugins` — a shell install loads at
the next start ([docs](https://code.claude.com/docs/en/plugins/install#install-from-your-shell)). Verify with
`claude plugin list` rather than trusting the `enable` output: on Claude Code 2.1.317,
`enable` reported success for a plugin that was never installed.

**Notes:** use the full `sparkle@marc-gardiner-plugins` form. A bare `sparkle` has failed with
*"not found in any editable settings scope"*; on 2.1.317 it worked once Sparkle was already
enabled. The full name works either way. Both repositories are private, and access
uses your existing git credentials — but for a GitHub `owner/repo` source, Claude Code
**clones over SSH whenever your SSH key authenticates to github.com**, and over HTTPS
otherwise. If the install fails with `Permission denied (publickey)` while your `gh` CLI is
authenticated over HTTPS, set `{ "env": { "CLAUDE_CODE_PLUGIN_PREFER_HTTPS": "1" } }` in
`~/.claude/settings.json` and re-run ([docs](https://code.claude.com/docs/en/plugins/install#add-a-private-marketplace)).

### Manual Installation (Development)

```bash
claude --plugin-dir /path/to/sparkle
```

`--plugin-dir` loads the plugin for one session only
([docs](https://code.claude.com/docs/en/plugins/cli-reference#flags-that-load-a-plugin-for-one-session)).

After installation, run `/sparkle:ignite` to set up Sparkle in your project.

## Plugin Structure

```
sparkle/
├── .claude-plugin/
│   └── plugin.json         # Plugin manifest
├── commands/               # slash commands
│   ├── build.md           # TDD implementation; takes a slug or a request Scout sizes first
│   ├── c4.md              # C4 architecture documentation
│   ├── close.md           # Close out the finished task + open the pull request (last stage)
│   ├── doctor.md          # Git/config health check (on-demand)
│   ├── go.md              # Single entrypoint (inference, status)
│   ├── ignite.md          # Sparkle setup (one flow, no arguments)
│   ├── reflect.md         # Task reflection
│   ├── roadmap.md         # Product roadmap management
│   ├── spec.md            # The front door for shaping work: a feature spec (free text), research, or one task's spec (a slug)
│   └── verify.md          # Run the finished work the way a user would (the one verify job)
├── agents/                 # Subagent methodologies
│   ├── build-tdd-agent.md            # fused test-writer + coding (RED→GREEN); Iron Law on fix-loop re-entry
│   ├── build-verifier-agent.md       # Step 7 integration verify (test/build/lint), plus the CI parity report
│   ├── build-standards-agent.md            # Step 8a: the diff against agent-rules/ and the lenses pasted into its prompt (one per quality dimension)
│   ├── build-adversarial-verifier-agent.md # Step 8b: attacks the code — mutation and edge-case tests, plus fault-injection, contract and characterization tests when the diff calls for them; evidence, not opinion
│   ├── c4-backlink-agent.md
│   ├── c4-code-agent.md
│   ├── c4-component-agent.md
│   ├── c4-container-agent.md
│   ├── c4-glossary-aggregator-agent.md
│   ├── c4-verifier-agent.md
│   ├── scout-agent.md                # Scout's model half: read-only trace of a request, proposes the task split (Phase 89)
│   ├── research-challenge-agent.md   # refutes one high-stakes ADOPT, or audits the assumptions under the whole surface
│   ├── research-lane-agent.md        # one web lane per dispatch (academic, OSS/production, practitioner, docs), or a deep probe
│   ├── research-synthesis-agent.md
│   ├── spec-writer-agent.md
│   ├── e2e-synthesizer-agent.md
│   └── e2e-runner-agent.md
├── context/                # Progressive context files (loaded on demand, never all at once)
│   ├── stages/                  # One file per stage document: spec, close-out, and the optional reflection
│   ├── build-steps/             # Per-step detail for /sparkle:build (step3-tdd, spec-dropped (the quality steps of a task that drops spec, and the commit check after them), step8a-standards-check, step8b-adversarial-verification … step11-git-completion)
│   ├── ignite/                  # /sparkle:ignite sub-flows (default flow, brownfield, Sparkle refresh, quality-topology, secrets-deny)
│   ├── verify/                  # /sparkle:verify's two modes (e2e browser run, entry-point run), the first-run setup it runs itself (e2e-init: the E2E config interview; ux-ingest: drafting ux-patterns.md), and the capture that ends both; web-vitals.js, the fixed Core Web Vitals snippet the runer runs on each page
│   ├── c4-steps/                # Per-step detail for /sparkle:c4 (step5-container, step6-context: the context level, written by the c4 session)
│   ├── close/                   # /sparkle:close's sub-flows (merge-and-pr, trust-package, worktree + orphan cleanup, and the two advisory steps: ux-patterns freshness, structural observations)
│   ├── lenses/                  # One standards-agent lens per quality dimension it checks (14 files); scripts/quality-lenses.sh says which load (Phase 87)
│   ├── phase-gates/             # The two largest phase-gate sections, split out (e2e-gate, reference-integrity); the other 5 stay in phase-gates.md
│   ├── iron-law/                # iron-law.md phase 1's disclosed reference (reproduction-catalog: loop menu, flaky + perf routes)
│   ├── preflight.md             # THE prologue every command runs — authored once, not restated
│   ├── glossary-loader.md       # THE glossary-excerpt procedure commands run before dispatch
│   ├── iron-law.md              # THE debugging discipline every fix loop runs (+ its record)
│   ├── ci-repair.md             # Repairing a failing pull-request check: Step 7's fix loop on the failing CI log, three attempts per PR (Phase 93)
│   ├── branch-routing.md        # v2 branch routing, auto-branching, rolling admin PR
│   ├── learning.md              # The learning step close and reflect run: learnings → proposed _learned/ rules (each with globs, paths or topics), the rules index and the Sparkle findings file, on the rolling chore/sparkle-learning PR
│   ├── pr-conventions.md        # PR titles, bodies, labels
│   ├── git-operations.md        # provider and default-branch detection, worktrees, commit and PR calls
│   ├── discovery.md             # In-flight work index from git refs
│   ├── sparkle-manifest.md      # Canonical Sparkle structure + drift classification (doctor C8/--normalize, ignite)
│   ├── slug-rules.md            # Canonical slug IDs (generation, collisions, immutability)
│   ├── context-line.md          # Persistent context line (printed by every command)
│   ├── scout.md                 # Scout: trace, measure, assign, gate, approve, commit the task graph
│   ├── canonical-taxonomy.md    # Task-type vocabulary the linter enforces, and the 53 quality dimension ids
│   ├── quality-registry.yaml    # One entry per quality dimension: what it asks, its checkers, its default mode (Phase 87)
│   ├── licence-sbom-tools.md    # The one table of dependency files, ecosystems and SBOM tools licence-compliance reads (scripts/lib/licence.sh)
│   ├── capability-shapes.md     # The six capability shapes + every agent's; read by agent-registry-guard --map
│   ├── taxonomy-linter.md       # Contract for scripts/taxonomy-lint.sh (rules T-001…T-010)
│   ├── acceptance-criteria-requirements.md  # What a testable AC must contain
│   ├── phase-gates.md           # The gate each build phase must clear
│   ├── model-selection-strategy.md          # Which tier + effort each agent runs at
│   ├── model-map.md             # Scout's numbers → a task's model + effort (read by scripts/task-model.sh)
│   ├── subagent-dispatch.md     # Synchronous dispatch discipline (no polling, no agent IDs)
│   ├── batched-context-loading.md           # Use the context blocks the dispatch carries; what the build session injects
│   ├── cacheable-prompt-layout.md           # Stable-prefix-first dispatch prompts
│   ├── output-token-discipline.md           # Terse mechanical output, delta state-tracking
│   ├── affected-test-selection.md           # Run the tests a change can affect, not the suite
│   ├── agent-rules-loading.md   # How agent-rules/ + agent-rules-index.md reach a subagent
│   ├── process-management.md    # Long-running process handling
│   ├── spec/                    # /sparkle:spec's stages, each loaded only when picked: feature-spec (an idea into purpose, success criteria, design), research (graded outside evidence), design-options (the options for a task's open decision, run in the spec session from one lens file per kind in design-lenses/)
│   ├── evidence-brief-contract.md   # Evidence brief shape
│   ├── critique-paste-guard.md  # Handling user-pasted external critique
│   ├── observability-checklist.md   # What a service change is checked against (standards, architecture)
│   ├── observability-requirements.md # The full requirements and patterns behind the checklist
│   ├── api-rest-requirements.md
│   ├── api-graphql-requirements.md
│   ├── api-llm-requirements.md  # OWASP LLM Top 10 (2025) checklist; loaded when scripts/llm-surface.sh says yes
│   ├── wcag-criteria.md         # axe-core tag → WCAG 2.2 success criterion, for the E2E report's accessibility findings
│   ├── environment-management.md
│   ├── tool-usage-conventions.md    # Tool-choice conventions handed to build subagents
│   ├── c4-term-extraction.md    # Per-language term extraction for c4-code
│   ├── c4-entity-extraction.md  # Per-language domain-entity extraction for c4-code
│   ├── c4-external-integrations.md          # External-integration discovery + approval gate
│   └── c4-iac-adapters.md       # IaC → container inventory adapters
├── templates/              # Sparkle document templates + distributed scripts
│   ├── CLAUDE-template.md
│   ├── c4-code-template.md
│   ├── c4-component-master-template.md
│   ├── c4-component-relationships-template.md
│   ├── c4-component-template.md
│   ├── c4-container-master-template.md
│   ├── c4-container-relationships-template.md
│   ├── c4-container-template.md
│   ├── c4-context-template.md
│   ├── c4-glossary-template.md
│   ├── c4-index-template.md
│   ├── c4-manifest-template.md
│   ├── journey-template.md
│   ├── profile-template.md           # .sparkle/profile.md: the one project profile, its format (Phase 69)
│   ├── quality-template.md           # .sparkle/quality.md: the project's quality topology (Phase 87)
│   ├── spectral-template.yaml        # .spectral.yaml: spectral:oas plus the API design rules; /sparkle:ignite writes it, the project owns it (Phase 91)
│   ├── sparkle-config-template.md
│   ├── options-analysis-template.md
│   ├── deep-research-pasteback-template.md
│   ├── deep-research-probe-prompt-template.md
│   ├── task-template.md
│   ├── e2e-config-template.md
│   ├── e2e-report-template.md
│   ├── ux-patterns-template.md
│   ├── claude_telemetry.py               # `--usage <slug>`: the close-out's token sums, read from Claude Code's own session and subagent transcripts
│   └── sparkle-probe.sh                  # Consolidated read-only env probe (run once, in place, by /sparkle:ignite discovery; never copied into a project); its DOCS section lists the project's own docs (tracked files, with a blob id each) and its QUALITY section lists config files that already cover a dimension
├── scripts/                # Tier 0 gates (exit codes, no override flags)
│   ├── taxonomy-lint.sh         # T-001…T-010 over a task file; gates spec and build
│   ├── glossary-lint.sh         # glossary drift against a project's c4-glossary.md; quality-evidence.sh runs it for naming-glossary's reading
│   ├── glossary-hash.sh         # THE canonical terms_input_hash the glossary pair agrees on
│   ├── profile-check.sh         # the one check of .sparkle/profile.md: P1…P9, `--print <id>` for the sections a dispatch carries, `--provenance` for copies and template text (Phase 69)
│   ├── line-cite-check.sh       # every `path:N` line citation in lasting docs (READMEs, docs/, the lasting .sparkle/ files, or the paths named): name the function, heading or section instead; advisory, doctor C19 (Phase 82)
│   ├── prompt-emphasis-lint.sh  # capitalised MUST / NEVER / MANDATORY / CRITICAL / IMPORTANT / ALWAYS, and the HARD GATE and NON-NEGOTIABLE banners, in prompt files (`commands/`, `agents/`, `context/`, `templates/`); code, quoted strings and priority values are skipped; `file:line: WORD`, exit 1 on any
│   ├── history-ref-guard.sh     # roadmap "Phase N" / "Wave N" references in prompt files: a wave, a number of 10 or more, or a phase beside a ROADMAP, CHANGELOG or design-record pointer; a procedure's own phases pass; `file:line: Phase 89`, exit 1 on any
│   ├── docs-style-check.sh     # the human-facing docs against docs/writing-guide.md: sentence length, unexplained jargon (docs/style-jargon.txt), filler words, command usage examples, walls of text, Title Case headings; advisory, counted against docs/style-baseline.tsv
│   ├── investigation-guard.sh   # I1…I9 over a fix loop's iteration logs (I9: fix ceiling per loop); gates build Steps 7, 8a, 8b
│   ├── phase-approval-check.sh  # every built phase has its Trust Ledger evidence and an approved gate; gates build and reflect
│   ├── adversarial-guard.sh     # AV1…AV6: every test the adversarial verifier keeps carries its clean-pass/variant-fail proof (build Step 8b)
│   ├── adversarial-techniques.sh # which attacks Step 8b runs (mutation, edge-case, fault-injection, contract, characterization), from the diff and task file, with the reason for each
│   ├── spec-gate.sh             # opt-in Story Complete gate: nsm-validate over sparkle-config's universe_path (build entry, Step 7.4, and build's inline check when the verifier is dropped)
│   ├── scout-measure.sh         # Scout's script half: tokens, dependents and covering tests for a task's files (Phase 89)
│   ├── scout-graph-check.sh     # G1…G17 over Scout's task graph: fields, budgets, blocked_by, no loops, measurements real, every step kept or dropped with a reason, origin/HEAD's quality.md passing its own check, every success criterion covered by a task
│   ├── scout-ready.sh           # the plan view: each task done (model, tokens; with --outcomes, what git recorded after it merged) / closed, PR open / in progress (owner, step) / ready (a `together` line names the ready tasks that share no file) / blocked, read from git
│   ├── closeout-usage.sh        # a close-out's usage lines: models, tokens used, Scout's estimate beside them (Phase 97)
│   ├── scout-misses.sh          # did a task miss its budget or estimate: /sparkle:close's warning, and the numbers-only report Scout reads
│   ├── outcome-git.sh           # the git outcome questions: was a closed task reverted, or its files fixed again, within --days N of its merge, judged --as-of <date>; scout-ready.sh --outcomes shows it (Phase 22)
│   ├── capture-facts.sh         # the numbers half of verify's capture: Trust Ledger, guard log, fix loops, usage (Phase 101)
│   ├── sparkle-findings.sh      # what a task says about Sparkle itself, from records, stamped with the version; close commits it on the learning PR, sends nothing (Phase 55)
│   ├── learned-rules-ratio.sh   # the learning step's learned-rules line: rules by kind, checks landed, rules retired for a check (Phase 88)
│   ├── commit-guard.sh          # commit-integrity gate for /sparkle:build Step 11 and the one-pass build of a task that drops spec; C6 each kept quality step's agent ran, C7 the standards dispatch carried every lens, C8 its kept report agrees with itself, C9 the TDD and standards dispatches carried every selected agent rule, C10 where the task keeps tests-first, a recorded failing test run before a passing one and the last run passed on the code committed; `--pending` judges a commit not yet made (hooks/task-commit-guard.sh)
│   ├── standards-report-check.sh # does the standards report agree with itself: each lens's Lens results value against its tagged findings, by mode; tags, keys, headings; naming against glossary-lint (Step 8a, commit-guard C8)
│   ├── step-dropped.sh          # did Scout's approved graph drop a step, and why; /sparkle:close and /sparkle:verify ask it about verify
│   ├── api-surface.sh           # does the phase touch an API (the task file's REST/GraphQL flag, or a changed interface schema)? The loader loads the api-security lens on yes
│   ├── llm-surface.sh           # does the phase touch an LLM or agent (SDK import, LLM endpoint, tool loop, or declared)? The loader loads the llm-security lens on yes
│   ├── worktree-setup.sh        # worktree creation, as a gate rather than an agent's free-hand git
│   ├── worktree-root.sh         # THE worktree root: .sparkle/.local/worktree_root (one person's override), then sparkle-config.md's worktree_root, then ~/sparkle-wt/<repo-slug>/; every command that needs it asks this
│   ├── pr-body-guard.sh         # PR bodies against pr-conventions.md § 1, and B5: any learned-rule change in the diff, a new rule too, needs the `REVIEW: learned rules` line (the learning PR); also run by `tests/pr-checks.sh --body`
│   ├── rules-safety-guard.sh    # safety scan over user-supplied agent-rule files
│   ├── rules-index.sh           # builds agent-rules-index.md — run by every preflight and by the learning step; exits 1 on a learned rule with no globs, paths or topics
│   ├── agent-rules-select.sh    # which agent rules a dispatch carries, by glob, path and the task's topics, from agent-rules-index.md (refuses a stale one); --inject prints them hashed for the dispatch; the TDD and standards dispatches paste it, and commit-guard C9 runs it again
│   ├── critique-paste-guard.sh  # non-canonical-token scan over pasted external critique
│   ├── agent-registry-guard.sh  # agents/*.md frontmatter vs. their dispatch sites, no agent .md in a subfolder, and A4: each dispatch description starts with its model + effort letters (`SM · …`); --map prints the capability map
│   ├── model-tier-lint.sh       # an agent's frontmatter tier vs. its table row, its dispatch literals and the model map's start; every agent has an `effort`, a built-in dispatch (Explore) names model + effort, ignite and c4 carry `model:`/`effort:` frontmatter
│   ├── command-table-check.sh   # the command tables in CLAUDE.md and README.md vs. commands/*.md: a row per command, Purpose equal to its description:
│   ├── version-stamp-check.sh   # a doc's "Covers ... Sparkle x.y.z" stamp vs. plugin.json's version (Phase 94)
│   ├── task-model.sh            # the task's model and effort from Scout's graph, and a warning when a user setting overrides them
│   ├── reference-guard.sh       # every path the plugin's prose points at actually exists
│   ├── quality-registry-check.sh # Q1…Q10 over context/quality-registry.yaml: closed sets, checkers exist, one owner each, one fallback; Q10 the stale_after block
│   ├── quality-topology-check.sh # QT1…QT11 over a project's .sparkle/quality.md against the registry (QT9: licence-compliance's allow-list; QT10: latency's Apdex T; QT11: a nightly, weekly or release dimension is enforced only when a generated scheduled workflow runs it and records its reading; release has none, so never); --propose for ignite (sorts every off-by-default dimension that fits into ready, needs setup, or cannot check yet: a count), --covered to show what the probe found covered as a hint, never to drop a dimension; --effective for quality-evidence.sh, taxonomy-lint.sh and quality-ci.sh; --standard for licence-scan.sh and latency-apdex.sh; doctor C17
│   ├── dependency-audit.sh      # supply-chain and tech-debt-freshness (both nightly, run by the generated nightly workflow): one run of the pinned OSV-Scanner (lib/pins.sh) over the lockfiles, counting vulnerabilities at or above the standard's min-severity, and npm/NuGet packages a major version behind deps.dev's default plus the debt added since the reading 30 days before --as-of (tech-debt-freshness's two halves, one line); prints evidence lines and a counts line, stores nothing
│   ├── mutation-sweep.sh        # test-effectiveness's weekly second checker (run by the generated weekly workflow when .sparkle/mutation.md exists): one suspect module, the most fix: commits in 28 days, mutation-tested by StrykerJS, Stryker.NET or mutmut; prints survivors, a score per file and an always-advise evidence line; --report writes the CI artifact
│   ├── flake-scan.sh            # flake-detection (nightly, run by the generated nightly workflow): the Full Suite command from profile.md run 5 times; the reading is how many runs' exit codes disagreed with the rest; a hung run or a command that cannot run is not covered; prints an evidence line, stores nothing
│   ├── recorded-install.sh      # the scheduled workflow's install: runs the Install block of profile.md once (timeout 1800s) before flake-scan.sh, refusing while the per-pr file installs something else; its last line is install: ok / none / failed, which flake-scan.sh --install reads (§ 53)
│   ├── latency-apdex.sh         # latency's reading: runs the command profile.md § Latency declares (300s timeout) and scores its response times by Apdex 1.1; latency's cadence is `verify`, so `--verify` runs it once for the whole task at /sparkle:verify (build runs no latency check) and quality-evidence.sh reads its record with `--verify --read`
│   ├── web-vitals.sh            # latency's UI half: Core Web Vitals (LCP, INP, CLS) at p75 against web.dev's good thresholds, from the sealed lines the E2E runner kept from context/verify/web-vitals.js; a bad seal, an unsupported metric or no sample is not covered; quality-evidence.sh --verify fills the task's pending latency lines from it at the verify capture
│   ├── eval-run.sh              # output-accuracy-evals' reading: runs the eval command profile.md § Evals declares (600s timeout) on an LLM phase and reads its `pass|fail <case-id> [tags] [key=value]` lines, the pass ratio; the verifier runs it at Step 7 with `--tag phase` (only the cases tagged `phase`; the full set when none is), quality-evidence.sh reads its record with --read <dimension>
│   ├── eval-nightly.sh          # the nightly full eval run for output-accuracy-evals and grounding (every case, not just `phase`-tagged ones): the generated nightly workflow runs it when either is enforced or advised, then readings-record.sh stores its lines; it needs no task file and keeps a copy of eval-run.sh's case parser, so the two change together
│   ├── doc-accuracy.sh          # documentation-accuracy's reading: paths, links, anchors and package scripts a project's README, CONTRIBUTING and docs/ name that the change leaves unresolved; quality-evidence.sh runs it; URLs are not fetched
│   ├── api-spec-lint.sh         # interoperability's reading: Spectral's error count over the project's OpenAPI documents, against its own .spectral.yaml, on an API phase; the verifier runs it at Step 7, quality-evidence.sh again at Step 10 (Phase 91)
│   ├── api-breaking.sh          # api-compatibility's reading: oasdiff's breaking changes (ERR) between HEAD's OpenAPI documents and the phase's; run like api-spec-lint.sh
│   ├── quality-ci.sh            # writes .github/workflows/sparkle-quality-per-pr.yml from the topology (profile.md's Full Suite, Build, Lint and Type Check, after the Install block it records; CI dimensions it cannot run listed not covered; the sparkle-verdict job, Sparkle pinned at its release tag), and sparkle-quality-nightly.yml / -weekly.yml for each scheduled dimension a script can run (a read-only `readings` job runs the scripts and hands their output on; a `record` job, the only one with write rights, runs readings-record.sh, then scheduled-issues.sh); every action pinned by commit SHA (`lib/pins.sh`); --check is QC1…QC13, run by doctor C18
│   ├── quality-ci-verdict.sh    # the generated CI's verdict step, run from the pinned Sparkle checkout: the PR's task file, then quality-profile.sh --verdict --as-of <the run's UTC date>
│   ├── readings-record.sh       # a scheduled run's record step: appends each dimension's evidence line, with the date, run id and commit, to readings/<id>.tsv on the orphan sparkle-readings branch and pushes, retrying a refused push (Wave 3b item 1b)
│   ├── scheduled-issues.sh      # a scheduled run's issue step: one GitHub issue per enforced dimension that failed or was not read, found again by its exact title, commented on while it fails, closed on the next pass; gh, no labels (Wave 3b item 1d)
│   ├── ci-repair-gate.sh        # may a failing PR check be repaired: the cap of 3 counted from `Sparkle-CI-Repair:` commit trailers, outside-repo and red-on-base blocks, the failing log fetched with `gh run view --log-failed`; `--after <sha>` checks the repair commit is a plain push (Phase 93)
│   ├── ci-parity.sh             # the run: commands in a project's .github/workflows/ that build Step 7 did not run; report-only, the verifier's ci: line
│   ├── quality-lenses.sh        # which context/lenses/ files the standards agent is handed, from the effective topology, the surface checks and a lens's own condition (a journey design, API work); --inject prints their text for the dispatch
│   ├── licence-scan.sh          # licence-compliance's reading: how many dependencies carry a licence the allow-list (QT9) does not allow, from CycloneDX SBOMs the verifier builds, one per folder of each ecosystem; `--needs-sbom` says whether one must be built; an ecosystem or folder it cannot read is `not covered`
│   ├── quality-evidence.sh      # one evidence line per quality dimension per phase, into the Trust Ledger (one block with `phase: -` for a task that drops spec), written by each dimension's cadence (per-phase, per-pr and per-push read at build; verify `pending`; nightly, weekly and release `skipped — runs <cadence>, not per phase`); `--verify` fills the `pending` lines at /sparkle:verify's capture; the lens dimensions from the kept standards report, once standards-report-check.sh passes it; naming-glossary from its own glossary-lint.sh run, readability-complexity from its own structure-scan.sh --per-file run, testability from its own testability-scan.sh run, latency from latency-apdex.sh --read, output-accuracy-evals and grounding from eval-run.sh --read, diff-coverage from diff-coverage.sh --kept; --render for the trust package (QE1…QE5)
│   ├── diff-coverage.sh         # diff coverage: an LCOV or Cobertura report against the phase's changed lines; --run is Step 7's coverage run (and keeps the reading), --kept is what the evidence line reads
│   ├── quality-profile.sh       # the sparkle profile: per family and chosen dimension, the latest reading's distance from target, fresh or hollow, from the metadata branch's task files and, for a nightly or weekly one, the sparkle-readings branch, judged against --as-of <date>; --rows for the radar; --verdict exits 1, naming each enforced dimension below target or hollow (Wave 3c)
│   ├── release-rollup.sh        # the release rollup: for one version, per quality dimension how many of its closed tasks met, missed, skipped or did not cover it, and which missed, as a markdown table from the metadata branch's evidence lines; read-only, stores nothing; /sparkle:roadmap view and version release print it (Wave 4)
│   ├── structure-scan.sh        # structural measurement of a repo — Tier 0 half of the futures ledger; --per-file: the phase's files it took over the line or import limit
│   ├── testability-scan.sh      # testability's reading: the phase's changed source files that no test file names (scout-measure's stem match); quality-evidence.sh reads its UNTESTED_FILES
│   ├── futures-ledger.sh        # appends one structural reading per closed task, reports trends
│   ├── hello-world-check.sh     # pre-PR mechanical smoke over the Hello World benchmark fixture
│   ├── lib/taxonomy-sets.sh     # shared reader for canonical-taxonomy.md's closed sets
│   ├── lib/api-patterns.sh      # the API flag and schema patterns api-surface.sh and adversarial-techniques.sh share
│   ├── lib/api-spec.sh          # finds OpenAPI documents by their root field (the probe's pattern), the ruleset, and the pinned Spectral and oasdiff versions; the two API scripts and quality-ci.sh share it
│   ├── lib/pins.sh              # the commit SHAs the generated workflows pin their actions to, and the pinned OSV-Scanner version; quality-ci.sh and dependency-audit.sh share it (QC13 refuses a tag pin)
│   ├── lib/licence.sh           # context/licence-sbom-tools.md's table of dependency files and their ecosystems, and the allow-list parser; licence-scan.sh and quality-topology-check.sh (QT9) share it
│   ├── lib/source-files.sh      # what is a source file and what is a test (is_source, is_test); structure-scan.sh and testability-scan.sh share it
│   ├── lib/stem-match.sh        # the name-stem match: which files name a file, and which of those are tests; scout-measure.sh and testability-scan.sh share it
│   ├── lib/apdex.sh             # reads Apdex's T (`T=<n>ms`) from latency's standard; latency-apdex.sh and quality-topology-check.sh (QT10) share it
│   ├── lib/eval-grounding.sh    # grounding's checker: the eval run's cases tagged grounding, passed over total; eval-run.sh sources it
│   ├── lib/readings.sh          # the sparkle-readings line format (and its optional counts field), a date's day number, and the registry's stale_after block; readings-record.sh, quality-profile.sh and quality-registry-check.sh (Q10) share it
│   ├── lib/deps-dev.sh          # tech-debt-freshness's checker: deps.dev v3 GetPackage's default version, and the major-version comparison; dependency-audit.sh sources it
│   ├── lib/debt-trend.sh        # tech-debt-freshness's second checker: structure-scan.sh's TODO markers plus files over the line limit, against the sparkle-readings reading from 30 or more days before --as-of (fetched from origin); dependency-audit.sh sources it
│   ├── lib/profile.sh           # the one reader of profile.md § Commands (profile_command), the doc list the probe and the provenance scan share (profile_docs), and the per-pr file's install step; flake-scan.sh, recorded-install.sh, quality-ci.sh, eval-run.sh, eval-nightly.sh and latency-apdex.sh share it
│   ├── lib/lens-block.sh        # the lens block format and hash shared by quality-lenses.sh, dispatch-record.sh, commit-guard C7, quality-evidence.sh and standards-report-check.sh
│   ├── lib/rules-block.sh       # the rules block format and record, on lens-block.sh's hash; agent-rules-select.sh and dispatch-record.sh share it
│   ├── lib/approved-graph.sh    # where Scout's approved graph is (tree, metadata branch, admin tip) and a task's fields in it; C6, step-dropped.sh and task-model.sh share it
│   ├── lib/task-branch.sh       # which branches are task branches, <type>/<slug>: the TYPE VALUES of taxonomy://SCOUT_TASK_FIELDS, the two reserved admin branches, a task's branch found locally or on origin, the tasks whose branches hold a commit; commit-guard, scout-graph-check, scout-ready, worktree-setup and dispatch-record share it
│   ├── lib/code-hash.sh         # one hash of the code a commit or the work tree holds, `.sparkle/` left out; test-run-record.sh writes it beside each test run, commit-guard C10 compares it
│   ├── lib/task-records.sh      # a task's Trust Ledger, Guard & Recovery Log and fix-loop logs; capture-facts.sh and sparkle-findings.sh share it
│   ├── lib/rule-frontmatter.sh  # a rule file's frontmatter fields; rules-index.sh and learned-rules-ratio.sh share it
│   ├── lib/rules-freshness.sh   # the agent-rules index's Freshness line: hashes of the rule files, the indexer and the index's text; rules-index.sh writes it, agent-rules-select.sh and rules-index.sh --check recompute it
│   ├── lib/metadata-branch.sh   # the metadata branch: its name in HEAD's sparkle-config.md, the commit to read it from, a config key; approved-graph.sh and quality-evidence.sh share it
│   └── lib/*.awk                # shared strict-subset parsers: Scout's graph, a task file's phases, its evidence lines, the quality registry; citations.awk, THE `path:N` / `path:N-M` citation grammar
├── hooks/                  # PreToolUse / PostToolUse / PostToolUseFailure / PermissionRequest hooks
│   ├── hooks.json                    # which script runs on which event and tool matcher; every PreToolUse guard sets onFailure block
│   ├── lib/hook-common.sh            # shared payload read (one jq; without jq it blocks git commit/push) + per-segment git-command walker
│   ├── protected-branch-guard.sh     # blocks a commit on a protected branch (invariant 5)
│   ├── secrets-scan-guard.sh         # blocks a commit/push carrying a credential-shaped string
│   ├── learned-rules-guard.sh        # blocks a commit while a learned rule fails rules-safety-guard.sh, on the learning branch or anywhere (Phase 22)
│   ├── task-commit-guard.sh          # runs scripts/commit-guard.sh --pending on a git commit of code to a task branch, before it is made; blocks on a FAIL
│   ├── test-run-record.sh            # logs each test run (agent, pass/fail, code hash) to .git/sparkle-test-runs.log on PostToolUse/PostToolUseFailure; commit-guard C10 reads it; never runs a test, never blocks
│   ├── dispatch-record.sh            # logs each subagent dispatch that ran and the lenses and rules it carried (C6, C7, C9 read it); keeps the standards report under .git/sparkle-reports/ (C8 checks it)
│   └── auto-approve-plugin-reads.sh  # suppresses permission prompts for the plugin's own files
├── tools/                  # Opt-in developer tooling (context-status-line)
├── vendor/                 # Vendored third-party assets (axe-core — see vendor/README.md)
├── benchmark/              # Cost/quality harness — `python benchmark/harness.py` (see benchmark/README.md); the repo's own `.claude/skills/benchmark-compare/` skill drives it and is not shipped
├── tests/                  # `bash tests/run.sh` — shell suite + a pytest step; `tests/pr-checks.sh` — the PR checks, run locally (Linux suite in Docker from `tests/ci/`, the Windows subset); `tests/mutants.sh` breaks each check to prove its test goes red (see tests/README.md)
├── docs/                   # User guide (with the Story Complete section), technical guide, guiding principles, writing-guide.md (how to write them), not-doing.md (ideas turned down), design records, network-calls.md (every outbound call)
└── README.md
```

## Commands

| Command | Purpose | Tasks |
|---------|---------|------------|
| `/sparkle:go` | Start here. Works out where your work stands and what to run next. | All |
| `/sparkle:roadmap` | Track what you're building and when — features, versions, releases | All |
| `/sparkle:spec` | Shape work before it is built: an idea into a feature spec, a question into graded evidence, or one task into its spec | keep spec |
| `/sparkle:build` | Write the failing tests, then the code that passes them. Takes a task slug, or a request that Scout sizes first | All |
| `/sparkle:verify` | Run the finished work the way a user would — a browser for a web app, the real command for anything else | All |
| `/sparkle:reflect` | Look back at finished work and record what the next task should do differently | All |
| `/sparkle:close` | Close out the finished task, promote what it taught, and open the PR | All |
| `/sparkle:c4` | Map the codebase as C4 architecture docs, built up from the code. Safe to re-run. | - |
| `/sparkle:ignite` | Set up Sparkle in this project — its files, git config, optional CI | - |
| `/sparkle:doctor` | Check git and config health, with a one-line fix for each problem found | - |

**Purpose mirrors each command's own `description:` frontmatter, which is what the slash
menu actually renders — this table is a copy, and copies drift.** It had already lost
`c4` entirely before v6.0.1 restored it. Change the frontmatter
first, then this table and `README.md`'s.
`scripts/command-table-check.sh` fails (and the PR checks run it, through
`tests/scripts/command-table-check.test.sh`) when a command file has no row in either,
a row names no command file, or a Purpose differs from its `description:` (backticks aside). A
subcommand row (a command's own subcommand, none today) needs only its command's file. The Tasks column has no
home in the frontmatter and is not checked.

`ignite`, `c4` and `doctor` carry `disable-model-invocation: true`: only a person starts them, so
their descriptions stay out of the skill listing the model sees and the model cannot run them on
its own ([docs](https://code.claude.com/docs/en/skills#control-who-invokes-a-skill); probed on
Claude Code 2.1.322 with a throwaway plugin, and typing the command still runs it). The other seven
stay invocable because `/sparkle:go` runs the next step's command itself.
`tests/context/model-invocation.test.sh` holds that line.

## Scout and Steps

There are no complexity levels (removed in v10.0.0, ROADMAP.md Phase 89). Every request
goes through **Scout** (`context/scout.md`): `scout-agent` traces it through the code and
proposes a split, `scripts/scout-measure.sh` measures each task's files, and
`scripts/scout-graph-check.sh` gates the graph — fields, no loops, every task under its
context budget (40% of the window by default). A human approves the graph, unless it is one task
that drops no quality step and keeps `verify`: the gate prints `approval  silent` for that, and it is
saved without a question and shown. It is saved as `tasks:` in `.sparkle/roadmap/<feat-slug>.md`. Each task has a `type`, the kind of change (`feat`, `fix`, `refactor`, `perf`, `docs`, `test`, `build`, `ci`, `chore`), which names its branch `<type>/<slug>` and its PR title (`scripts/lib/task-branch.sh` reads the set). Each task also lists the steps it
keeps (`steps`) and the steps it drops, each with a one-line reason (`dropped`); the closed set is
`spec`, `build`, `verify`, `close` and build's quality steps (`tests-first`, `verifier`,
`standards`, `adversarial`). A dropped quality step, or a dropped `verify`, is shown to the human in its
own marked row. There is no `design` step: an open design question becomes its own task that
keeps only `spec` and `close`, and `/sparkle:spec` runs its options stage. Success criteria sit in
the feature file's `success_criteria:` (`SC-<n>` ids), each task names the ones it delivers in
`covers`, and gate rule G17 refuses a criterion no task covers (the gate's rules are G1…G17).
A task file's old "Success Criteria" section is now "Done when".
There is no route field (removed in v15.0.0, ROADMAP.md Phase 100). The steps a task keeps say
which command starts it:

| The task | Typically | Workflow |
|----------|-----------|----------|
| **drops `spec`** | At most 3 files, no open design question | `/sparkle:build <slug>` (one pass) -> `/sparkle:verify` -> `/sparkle:close` |
| **keeps `spec`** | Anything else | `/sparkle:spec <slug>` (its options stage when a decision is open) -> `/sparkle:build` -> `/sparkle:verify` -> `/sparkle:close` |

An open design question becomes its own task, ahead of the tasks that need its answer.
A task is done when `.sparkle/completed/<slug>-closeout.md` is on the metadata branch;
`scripts/scout-ready.sh` reads that from git, so nothing records it by hand.

**A task that drops spec builds in one pass, inside `/sparkle:build`.** `/sparkle:build "<request>"`
runs Scout first; when the graph is one task that drops spec and the gate printed `approval  silent`,
build carries straight on. `/sparkle:build <slug>` does the same for a saved task. Either way build
loads `context/build-steps/spec-dropped.md`: no phases and no phase approval, just the quality steps
the task keeps (the TDD agent and one affected-test run, then the verifier, standards and adversarial
agents), then the commit and `scripts/commit-guard.sh`, whose C6 refuses the commit if a kept step has
no dispatch on record (it reads `dropped` from the approved graph). Its Trust Ledger is one block
with `phase: -`. `/sparkle:verify` and `/sparkle:close` are required: verify's capture is what close
needs, and close's close-out document is what unblocks the next task. `/sparkle:reflect` is
an optional deeper look.

## Subagents

The plugin spawns specialized subagents for complex work:

### Build Agents
The `/sparkle:build` session runs one phase's pipeline (Steps 0.4–12) itself and dispatches these; no agent dispatches another (v16.4.0 folded the build orchestrator agent into the command).
- **TDD Agent** - Writes tests (RED) then implements (GREEN) in one warm context; on fix-loop re-entry it investigates to a root cause before editing. Its agent rules are pasted into its prompt (`scripts/agent-rules-select.sh --inject`); it opens no rule file itself
- **Verifier** - Step 7 integration verification (the tests the phase affects + build + lint; the full suite only in the last phase of a task that drops `verify`; plus `scripts/spec-gate.sh` when the project set a Story Complete `universe_path`), returns a structured verdict, and a `ci:` line from `scripts/ci-parity.sh` naming CI commands it did not run (a report, never a gate); when licence-compliance is on and a dependency file changed, it builds the CycloneDX SBOMs `scripts/licence-scan.sh` reads, one per folder of each ecosystem (`sbom:` line); when output-accuracy-evals or grounding is on and the phase has an LLM surface, an `evals:` line from `scripts/eval-run.sh --tag phase`, the pass ratio of the `phase`-tagged cases of the eval command `profile.md` § Commands declares and of those tagged grounding (also a report); on an API phase, `api-lint:` and `api-break:` lines from `scripts/api-spec-lint.sh` and `scripts/api-breaking.sh` (reports too). Latency is not read here: its cadence is `verify`
- **Standards Agent** - Step 8a: checks the phase diff against the agent rules `scripts/agent-rules-select.sh --inject` and the lenses `scripts/quality-lenses.sh --inject` paste into its prompt: the security checklists (code, API, LLM), the architecture, error handling, complexity and smells, performance, 12-factor/observability, API docs, journey compliance, the glossary, and change scope. It reads no lens or rule file itself; commit-guard C7 refuses the commit if a lens was not sent, and C8 if its report contradicts itself (`scripts/standards-report-check.sh`, which Step 8a also runs when it returns)
- **Adversarial Verifier** - Step 8b: attacks the finished phase — mutation-tests the diff, writes edge-case tests it must prove kill a variant, and adds fault-injection, contract or characterization tests when `scripts/adversarial-techniques.sh` says the diff calls for them; a real defect blocks, a survived mutant is logged to the Trust Ledger. Home of the per-phase mutation check

### Design Work (no agents)
`/sparkle:spec`'s options stage (`context/spec/design-options.md`) runs the design itself, in the spec session. It reads one lens file from `context/spec/design-lenses/` for each kind of decision the task lists: architecture, user journey, UI/UX or algorithm.

### Research Agents
Dispatched by `/sparkle:spec`'s research stage (`context/spec/research.md`).
- **Research Lane Agent** - One web lane per dispatch (academic, OSS/production, practitioner discourse, official docs), or one deep-research probe at high effort; retrieves and grades, assigns no verdicts
- **Codebase lane** - The built-in `Explore` agent (Sonnet, medium); read-only, so the session writes its card
- **Research Synthesis Agent** - Assigns ADOPT / BORROW / TRAP / DEFER verdicts and builds the decision surface
- **Research Challenge Agent** - Challenges high-stakes ADOPTs one at a time, then audits the assumptions under the whole surface

The session does the framing itself (ambiguity profile, lanes, probes), then shows it at the first human gate.

On option A, `/sparkle:spec`'s research stage (Step 7c of `context/spec/research.md`) writes the short handoff itself; no agent.
`/sparkle:spec <slug>` pastes it into the Spec Writer's prompt when the slugs match.

### C4 Agents
Dispatched by `/sparkle:c4`, bottom-up: code → component → container; the session then writes the context level itself (`context/c4-steps/step6-context.md`).
- **C4 Code / Component / Container** - One level each; the code agent walks a single source directory, the rest synthesize upward
- **Glossary Aggregator** - Mechanical merge of extracted terms across code-level docs
- **Backlink** - Writes the parent/child cross-references between docs, inside AUTO-MANAGED blocks
- **C4 Verifier** - Independent re-walk: coverage, manifest-vs-disk drift, IaC re-discovery

### E2E Agents
- **E2E Runner** - Runs one journey section against the live app in a browser; on a project's first browser run it also drafts `ux-patterns.md` from what it observed (draft mode)
- **E2E Synthesizer** - Dedupes findings, classifies severity, runs the UX-conformance pass, writes the report

### Other Agents
- **Scout** - Traces a request through the code and proposes its split into session-sized tasks, for `/sparkle:spec`, `/sparkle:build` and `/sparkle:roadmap` (read-only; the scripts measure and gate)
- **Spec Writer** - Authors the `## Specification` for `/sparkle:spec` — the single owner of the spec standard

## Sparkle Structure

When initialized, the plugin creates:

```
.sparkle/
├── tasks/                # Per-task files (plan + live execution state)
│   └── <slug>.md         # Slug IS the task ID; full plan, roadmap, and build state
├── roadmap/              # Per-feature roadmap files
│   ├── <feat-slug>.md    # Frontmatter: version, status, and Scout's tasks: graph (profile-gaps.md: ignite's one item for unanswered profile questions; doc-drift.md: its one item for docs that disagree with the code; quality-gaps.md: its one item for quality checks that fit the project but need something first)
│   └── versions/         # One file per version, listing feature slugs
├── sparkle-config.md      # Machine-config only: version stamp + v2 git keys (metadata_branch, protected_branches, pr_target, close_strategy, worktree_root), plus the optional E2E defaults, `universe_path` and Scout's per-model context budgets
├── profile.md            # The one project profile: purpose, personas, principles, architecture, layout, testing, stack, external systems, commands, known failures, and a Sources table (where each answer came from; a derived one carries its doc's blob id). Written by /sparkle:ignite from the project's own docs (two explorers) and its code; checked by scripts/profile-check.sh
├── quality.md            # Optional quality topology: per dimension enforce / advise / off / n/a — <reason>, with its standard; absent = the registry's defaults
├── e2e-config.md         # Optional: /sparkle:verify's E2E configuration, written on its first browser run
├── ux-patterns.md        # Optional: component-usage and behavioral-UI rules, drafted on that first run
├── futures-ledger.md     # Generated: one structural reading per closed task, written by /sparkle:close
├── agent-rules-index.md  # Generated by scripts/rules-index.sh from agent-rules/
├── agent-rules/          # Your rule files (<topic>.md); _learned/ below holds the auto-learned ones
├── agent-rules/_learned/ # Auto-learned rules (frontmatter: derived_from, evidence_count, last_validated, superseded_by, kind: checkable | judgment, and globs, paths or topics); proposed on the rolling chore/sparkle-learning PR, in effect once it merges
├── c4/                   # C4 docs + c4-manifest.md, written by /sparkle:c4 (C4 projects only)
├── design/               # Design decision documents (<slug>-feature-type.md), written by `/sparkle:spec`'s options stage
├── research/             # `/sparkle:spec` research options analyses (<work-slug>-*)
├── reflection/           # Captures (<slug>-capture.md, from verify) and reflections (<slug>-reflection.md)
├── completed/            # Completed task close-out docs (<slug>-*.md), and each task's <slug>-sparkle-findings.md (that one via the learning PR)
└── .local/               # Gitignored advisory cache (never a truth source): worktree_root override
```

There are **no mutable registry files** — git carries that state: the task registry is `git ls-tree <metadata_branch> .sparkle/tasks/`, the progress timeline is `git log` on the metadata branch, and the learning timeline is `git log -- .sparkle/agent-rules/_learned/`. In-flight work lives on `<type>/*`/`chore/*` branch tips; completed/baseline state lives on `metadata_branch`. All Sparkle writes reach protected branches via PR only (see `context/branch-routing.md`).

## Key Features

### Progressive Context Loading
Commands load only the context files needed for the current task, minimizing token usage.

### TDD Enforcement
Tests are written before implementation. The build workflow enforces:
1. TDD Agent writes tests first and confirms they fail (RED), then implements to pass them (GREEN) — RED gates GREEN inside the agent. The proof is not the agent's word: `hooks/test-run-record.sh` records every test run's pass or fail, and `scripts/commit-guard.sh` C10 refuses the commit unless a failing run came before a passing one and the last run passed on the code committed. `hooks/task-commit-guard.sh` runs the guard before the commit is made
2. One run of the affected tests each phase; a failure goes back to the TDD Agent's fix loop, inside Step 7's ceiling. The full suite runs once, at `/sparkle:verify` before it starts the app (or in build's last phase when the task drops `verify`)
3. Standards Agent (Step 8a) checks conformance and security; Adversarial Verifier (Step 8b) attacks the tests — mutation, edge cases, and the other techniques the diff calls for — before commit

### Quality Dimensions You Choose
`context/quality-registry.yaml` lists 53 quality dimensions in nine families, each with what it
asks, the files that check it, its pinned standard and its default mode
(`scripts/quality-registry-check.sh`, Q1…Q10, holds it to the repo). A project picks its own in an
optional `.sparkle/quality.md`: per dimension `enforce`, `advise`, `off` or `n/a — <reason>`. With
no file, the registry's defaults apply (14 enforced, 3 advised). `scripts/quality-topology-check.sh`
checks the file and merges it with the defaults (`--effective`), and every reader goes through it:

```
registry + quality.md ─► quality-topology-check.sh --effective
  ├─ plan    taxonomy-lint.sh T-005 (a spec AC per raised dimension), scout-graph-check.sh G16 (G17: every success criterion is covered by a task)
  ├─ build   quality-lenses.sh --inject ─► the standards agent's prompt (Step 8a); commit-guard C7, and C8 on its report
  ├─ record  quality-evidence.sh ─► one evidence line per dimension per phase (Step 10), by its cadence:
  │          per-phase, per-pr, per-push read at build; verify `pending`, filled by quality-evidence.sh --verify
  │          at /sparkle:verify (latency); nightly, weekly, release `skipped — runs <cadence>, not per phase`
  ├─ CI      quality-ci.sh ─► .github/workflows/sparkle-quality-per-pr.yml (ignite offers it; doctor C18):
  │          Step 7's commands, and the verdict (quality-ci-verdict.sh, Sparkle pinned at its tag)
  │          └─► sparkle-quality-nightly.yml / -weekly.yml: the scheduled checker, then
  │              readings-record.sh ─► readings/<id>.tsv on the orphan sparkle-readings branch,
  │              then scheduled-issues.sh ─► a GitHub issue per failing dimension, closed on a pass
  └─ report  quality-profile.sh --as-of <date> ─► the sparkle profile in the trust package and
             /sparkle:go status, task files plus sparkle-readings, stale per the registry's stale_after
             --verdict exits 1 if an enforced dimension is below target or has no fresh reading
```

`advise` never blocks, and `--verdict` counts only `enforce` dimensions; until the project has a
single evidence line it exits 0, "nothing measured yet — verdict not applied". The generated workflow
runs it on every pull request, from a second checkout of Sparkle pinned at the release tag of the
version that wrote the file, which needs the project's `SPARKLE_TOKEN` secret (design record § 34).
Every release is tagged `v<version>` on its merge to main (`.github/workflows/release-tag.yml`). `/sparkle:ignite` proposes `quality.md` from what the
project is and writes it only on yes: it recommends, as `advise` unless the human picks `enforce`, every dimension that is off by default, has a
checker and a target, fits the project and can be read now (it applies to every project, or to a surface ignite found: a UI, an
API, a model call, a data store, package dependencies). Each one that fits and has a checker but needs something first (a command, an
allow-list, a ruleset, a browser run, a scheduled workflow) is asked about once, and one the human skips becomes a bullet in
`.sparkle/roadmap/quality-gaps.md`; the ones with no checker are only counted. A config file the probe found (a coverage config,
Dependabot, a linter) never removes a dimension from the proposal; ignite shows it as a hint, then shows the first
profile with that covered list beside it. licence-compliance is recommended with an empty
allow-list the human fills in (QT9 refuses it empty); `scripts/licence-scan.sh` then reads each
phase's dependency licences from CycloneDX SBOMs, one per folder of each ecosystem; a Bun project's comes from cdxgen reading `bun.lock` (§ 66); an ecosystem it cannot read (Bun's
binary `bun.lockb`, a missing SBOM for any folder) makes the reading `not covered`, never a pass. A config file is never a reading: it marks nothing as met. Design record: `docs/quality-programme-design.md`.

### Story Complete Spec Gate (opt-in)
A project that sets `universe_path` in `.sparkle/sparkle-config.md` gets its Story Complete universe validated by `nsm-validate` through one Tier 0 script, `scripts/spec-gate.sh`: at `/sparkle:build` entry (`--presence` — refuse to build without a universe), at Step 7.4 of every phase (the verifier reports a `spec:` line; the build session decides), and in the one-pass build of a task that drops spec before it commits (an instruction there, not enforced — Phase 18b's Continuity check is the intended cover). `nsm-validate` exit 1 (the spec has a problem) and exit 2 (run wrong / nothing to validate) map to `FAIL` and `ERROR`, never one result; the script also refuses an empty universe itself, because Story Complete releases before its BUG-A03 fix report PASS over one. No key, no change. `/sparkle:ignite` offers to set the key when it finds a universes folder (`nsm-context root`, `.story-complete.toml` or `universes/`). It proves the universe is present and internally valid — linking tests to the spec is Test Continuity, ROADMAP.md Phase 18b.

### One Prologue, Not Eleven

Every command runs the same preflight before it does anything — context line,
discovery, version check, clean-tree gate, slug resolution, branch sync, checkout, phase gate,
agent-rules index. It is authored once in `context/preflight.md`; a command's own file
carries only what is true of that command and not the others. A step whose condition does
not apply (a read-only command needs no clean-tree check) is simply not run.

### The Plan Is the Tracker
Sparkle keeps no record of where a half-finished task stopped (removed in ROADMAP.md Phase
97). What a user tracks is Scout's plan: `scripts/scout-ready.sh` reads from git which tasks
are done (a close-out on the metadata branch), in progress (a `<type>/<slug>` branch, with its owner and step), ready, or blocked. Order between tasks is
Scout's `blocked_by`; order inside a task is `/sparkle:build`'s step sequence, and a
phase starts only once the previous one is approved (`scripts/phase-approval-check.sh`). A
command that dies is run again, or the session is picked up with Claude Code's `/resume`.

### Protected-Branch Hygiene (v2)
Sparkle never commits or merges locally into a protected branch (invariant 5), backed by `hooks/protected-branch-guard.sh` as a local defense-in-depth backstop — not a replacement for GitHub branch protection, which a given consumer repo may or may not have configured. Every command runs discovery (fetch + in-flight branch index) first, refuses to operate over uncommitted Sparkle edits, reads Sparkle state via `git show <branch>:...`, and routes writes per `context/branch-routing.md` — feature work on `<type>/<slug>`, admin operations on the rolling `chore/sparkle-admin` PR.

### Model Selection Strategy
Different models are used for different tasks:
- **Haiku** - Simple routing, structured tasks
- **Sonnet** - General coding, review
- **Opus** - Complex planning, architecture, hard debugging

Every agent states its `effort` as well as its `model` in its frontmatter, and every dispatch description starts with two letters for what it runs at (model O/S/H, effort L/M/H, e.g. `SM · …`; `scripts/agent-registry-guard.sh` A4, `scripts/model-tier-lint.sh` L4–L6). `/sparkle:ignite` and `/sparkle:c4` pin Sonnet at medium effort for their own session through `model:` and `effort:` frontmatter ([Skills, frontmatter reference](https://code.claude.com/docs/en/skills)); ignite's explorers run there too. The tier table and its reasons are in `context/model-selection-strategy.md`.

### Claude Code Coupling (the vendor seam)
Three mechanics below are Claude Code's own, not neutral plumbing — see
`docs/guiding-principles.md` Lens 3 (Isolate/Route/Declare) for the standard this
follows, and `ROADMAP.md` Phase 34 for the audit that named them.

- **`${CLAUDE_PLUGIN_ROOT}`** — a path Claude Code sets to the installed plugin's
  directory ([docs](https://code.claude.com/docs/en/plugins/loading#find-plugins-on-disk)).
  Used as a path-resolution primitive throughout `commands/`, `agents/`, and
  `context/` (526 references across 97 files, per a 2026-11-10 `git grep -o '${CLAUDE_PLUGIN_ROOT}' -- commands agents context`); there is no
  documented fallback or equivalent for a host without that loader convention.
- **`hooks/hooks.json`** — the `PreToolUse`, `PostToolUse`, `PostToolUseFailure` and
  `PermissionRequest` events are Claude Code's own hook system
  ([docs](https://code.claude.com/docs/en/hooks#hook-lifecycle)). No other harness is known to expose an
  equivalent contract.
- **The marketplace install flow** (`claude plugin marketplace add` / `install` /
  `enable`, see Installation above) and `.claude-plugin/plugin.json` — Claude Code's
  packaging and distribution mechanism. A port to another harness needs its own
  distribution story, not a drop-in replacement for this one.

See also `context/subagent-dispatch.md` for the dispatch-scheduling seam (the
largest single one), `context/cacheable-prompt-layout.md` for the deliberate
prompt-caching trade, and `vendor/README.md` for the same class of coupling one
layer down — axe-core is bundled at package time (not fetched at runtime) as a
Claude-Code-plugin-distribution trade, not a dispatch-layer one.

## Development

**This repo is not built using Sparkle.** It has no `.sparkle/` directory of its own and isn't dogfooded on itself, so `CLAUDE.md` — not a `/sparkle:*` workflow — is what governs how work on this codebase actually happens. New to the codebase? [`docs/technical-guide.md`](docs/technical-guide.md) is a diagram-first orientation to the task lifecycle, subagent tiering, and where Sparkle writes land and branch routing — read it before this file's Plugin Structure tree if you want the "why" before the "where." Read [`docs/guiding-principles.md`](docs/guiding-principles.md) before making non-trivial changes to `commands/`, `agents/`, or `context/`, and before any audit/analysis pass over the plugin itself (context-economy or agent-security review, a `/futures`-style structural pass, etc.). It documents the lenses used to find the issues tracked in `ROADMAP.md` (its **Related** line maps each of its six lenses to its `ROADMAP.md` phases), written so they can be re-applied rather than re-derived each time.

### Project Tech Stack
- **Markdown** — every command, agent, and context file. This is the product; the code exists to gate it
- **Bash** — the Tier 0 gates in `scripts/`, the `hooks/` backstops, and the test runner
- **Python** — the `benchmark/` harness and the usage tooling in `templates/`
- **pytest** — the one installed dependency, and only for `tests/python/`

### Running the Tests

```bash
bash tests/run.sh                 # everything — shell suite, then a pytest step
bash tests/run.sh commit-guard    # only files whose path matches the filter
```

**The PR checks run on this machine, not on GitHub** (since 2026-11-10: the free plan's Actions
minutes ran short). Before opening or updating a PR, commit, then run:

```bash
bash tests/pr-checks.sh --body <the PR body file>   # Linux suite + shellcheck in Docker, the Windows subset, the body
```

Its flags: `--linux-only` or `--windows-only` runs one half; `--base <ref>` sets what the body is diffed against (default: origin/HEAD, then main). It exits 0 when every check passed, 1 when one failed, 2 on a usage or setup error.

**While working, run a few test files in the container too:** `bash tests/pr-checks.sh --filter <pattern>`
runs `tests/run.sh <pattern>` there, on a clone of HEAD (commit first), with no shellcheck and no
Windows half. Use it instead of `bash tests/run.sh <pattern>` under Git Bash, where one slow file
(`agent-registry-guard`) took 40 minutes; in the container it took under 2.5 minutes, building the image included (2026-11-12).

It needs Docker Desktop running. The Linux half runs the whole suite and `shellcheck -S warning`
in a container built from `tests/ci/Dockerfile` (Ubuntu 24.04, a non-root user, like
`ubuntu-latest`), on a clone of HEAD, so uncommitted changes are not tested. The Windows half
runs the subset in `tests/ci/windows-subset.txt` (the harness, every hook test file, and the files
that broke on Windows before) under Git Bash. Both run at once; put the result in the PR's
Verification. The GitHub workflows still exist but run only when started by hand:
`gh workflow run tests.yml`, `gh workflow run tests-windows.yml` (`-f full=true` for the whole
Windows suite), `gh workflow run pr-body.yml -f pr=<n>`. `release-tag.yml` still runs on every
merge to main, since it tags the release. A Windows-only break outside the subset stays invisible
until a full Windows run — that is how 25 failures once accumulated unnoticed (`ROADMAP.md`
Phase 54). The whole suite under Git Bash takes hours; while iterating, use `--filter` in the container.
Conventions, helpers, and the portability rules that came out of Phase 54 are in
[`tests/README.md`](tests/README.md); how to fix or mark a shellcheck finding is in its § shellcheck.

Cases from past bug hunts sit beside their siblings in `tests/hooks/`, `tests/scripts/`
and `tests/tools/`, each with its BUG-id and a control. Every one is fixed, so they run as
ordinary regression tests.

A fix's regression test is only evidence if it goes red when the fix is taken away.
`tests/mutants.sh` checks that: each row of a table in `tests/mutants/` is one break (a
one-line edit, or a whole file reverted to before the fix), applied in a throwaway copy
of the tree, and the tests named on the row must fail.

```bash
bash tests/mutants.sh tests/mutants/scout-misses.tsv            # 4 workers
bash tests/mutants.sh tests/mutants/phase86.tsv --base 7696000^1 BUG-57
```

**Whenever a new check, or a fix to a check, lands, add rows for it to a table and run
it.** Commit first: it copies HEAD, not the working tree. Only `killed` is proof; a run
that dies, times out or matches no test is reported as such and fails the tool. Format,
verdicts and the OS caveat are in [`tests/README.md`](tests/README.md). It is not a
`*.test.sh`: it runs test files many times over, so it is run by hand.

Touching `commands/`, `agents/`, or `context/`? Those are the surfaces most likely to
break a handoff silently and the shell suite cannot see them. `bash scripts/hello-world-check.sh`
drives the Hello World fixture through `/sparkle:spec` → `/sparkle:build` → `/sparkle:verify` → `/sparkle:close` in a real, non-interactive `claude` session and checks that each handoff reaches its expected end state (the fixture ships Scout's approved graph, one task that keeps `spec` and asks for two phases, so `/sparkle:build` runs twice). It needs the `claude` CLI logged in, and runs on the plan, never the metered API.

### Adding Commands
1. Create new `.md` file in `commands/`, with a `description:` frontmatter line
2. Add its row to the `## Commands` table above, and to `README.md`'s, Purpose equal to that `description:` — `scripts/command-table-check.sh` fails otherwise
3. Start it with "Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`". The command's own
   file carries only what is true of that command and not the others: which preflight steps do
   not apply to it and why (when the reason is not preflight's own table), its argument shape and
   usage error, which `phase-gates.md` section or sidecar its phase gate runs, and the work it does
   after that. A fetch sequence, a clean-tree check or a rebase ladder belongs in the preflight.
4. Reference context files using `${CLAUDE_PLUGIN_ROOT}/context/...`

### Adding Context
1. Add to appropriate subdirectory in `context/`
2. Update commands that should load the context
3. Add it to the Plugin Structure tree above; `templates/CLAUDE-template.md` is the block ignite pastes into every project's `CLAUDE.md`, read every session and held to 25 lines or fewer: do not add to it

### Adding Agents
1. Create methodology file in `agents/`
2. Dispatch it from the command that uses it (e.g., `/sparkle:build`)
3. Add its row to `context/capability-shapes.md` — `scripts/agent-registry-guard.sh` fails (M1) on an agent with no shape
4. Add its row to the tier table in `context/model-selection-strategy.md` — `scripts/model-tier-lint.sh` checks the agent's `model:` frontmatter against it and fails an agent with no `effort:`; start each dispatch description with its model and effort letters (`SM · …`, `agent-registry-guard.sh` A4)
5. Add it to the Plugin Structure tree above

### Writing the docs

`README.md` and `docs/` follow [`docs/writing-guide.md`](docs/writing-guide.md): "you", active voice, sentences of 25 words or fewer, a worked example per command. `bash scripts/docs-style-check.sh` reports where they do not, against the counts in `docs/style-baseline.tsv`; it never fails the build. Ideas already turned down are in [`docs/not-doing.md`](docs/not-doing.md).

### Citing External Documentation

When a claim in `commands/`, `agents/`, `context/`, `docs/`, or `ROADMAP.md` rests on how an external system behaves — Claude Code's own plugin/agent/hook/skill mechanics, a language's tooling, a third-party API or spec — link the authoritative online documentation next to the claim rather than stating it from memory alone. Verify the URL actually resolves to that claim before including it; a fabricated or stale link is worse than no citation. Skip this for claims that are purely about Sparkle's own code, config, or roadmap history — those are verifiable in-repo and don't need an external source.

### Updating the Plugin

Sparkle is distributed as a `github`-source plugin (`marc-gardiner/claude-marketplace`, see Installation above). Claude Code's native update check compares the `version` field in `.claude-plugin/plugin.json` against what's installed — it does **not** diff commits ([docs](https://code.claude.com/docs/en/plugins/loading#versions-and-updates)). A merge to `main` is invisible to every installed copy until that field moves.

**Any PR meant to reach an installed copy must bump `version` in `.claude-plugin/plugin.json`**, following SemVer (patch = fix, minor = feature, major = breaking) — and add a dated `## [x.y.z] - YYYY-MM-DD` section to `CHANGELOG.md` in the same PR. Draft the section with `bash .github/scripts/release-notes.sh <previous tag> <ref> <x.y.z>`, which lists the merged PRs between the two refs and prints each one's `## Intent` paragraph under Added, Changed or Fixed by its title's Conventional Commits prefix (anything it cannot place sits under "To sort"; Removed is added by hand), then edit it. It is a tool for developing Sparkle, kept beside `release-tag.sh` and run by hand; it needs `gh` logged in. Purely internal changes (docs, roadmap bookkeeping with no shipped behavior change) don't need a bump. Users then pick it up with `claude plugin marketplace update marc-gardiner-plugins` followed by `claude plugin update sparkle@marc-gardiner-plugins` ([docs](https://code.claude.com/docs/en/plugins/cli-reference#plugin-marketplace-update), [docs](https://code.claude.com/docs/en/plugins/cli-reference#plugin-update)).

**A version bump moves the docs' version stamps too.** A doc that says it covers a Sparkle version (`**Covers:** Sparkle` and the number, or the field guide's footer) must name the version `plugin.json` ships; `scripts/version-stamp-check.sh` fails otherwise, in the PR checks through `tests/scripts/version-stamp-check.test.sh`. It runs on every PR, and only a PR that moves the version or writes a stamp can make it fail. Moving the number is the cue to re-read that doc against the release, which the check cannot do for you.

### PRs opened against this repo

**Use the body shape in [`context/pr-conventions.md`](context/pr-conventions.md) § 1** — `Intent` → `Story` → `Verification`. Run the gate before publishing:

```bash
gh pr view <n> --json body -q .body > /tmp/body.md   # or the file you are about to publish
bash scripts/pr-body-guard.sh /tmp/body.md
```

Two adaptations, because no sparkle command opens a PR here:

- **Title** — follow `context/pr-conventions.md` § 2.3: this repo uses Conventional Commits, so use a prefix matching the lead commit (`refactor:`, `feat:`, `fix:`).
- **`Related` names the `ROADMAP.md` phase**, not a task slug — this repo has no task slugs.

**Verify what you published, don't assume it.** Read the body back from the API and compare it to the file you meant to publish. A PR description has already been published from the wrong file once; the "verification" was a character count, which a stale file passes just as easily as the right one.

## Templates

The `templates/` directory contains starter templates for Sparkle files. These are used by `/sparkle:ignite` when setting up new projects.

The `CLAUDE-template.md` is the main template that should be copied to a project's `CLAUDE.md` after initialization - it provides guidance to Claude Code for projects using this workflow.