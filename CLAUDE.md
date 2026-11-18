# Sparkle

A Claude Code plugin that turns good engineering habits into checks an agent cannot skip: Scout
splits a request into session-sized tasks, each task is built test-first, every quality step leaves
a record a script checks, and what a task teaches is proposed as rules on its own pull request.

**This repo is not built with Sparkle.** It has no `.sparkle/` of its own; this file governs how
work here happens. New here? Read [`docs/technical-guide.md`](docs/technical-guide.md) first (the
diagrams: task lifecycle, agent tiers, where writes land). Read
[`docs/guiding-principles.md`](docs/guiding-principles.md) before a non-trivial change to
`commands/`, `agents/` or `context/`, or before any audit of the plugin itself.

## Install

Users install from the private marketplace ([user guide](docs/user-guide.md#installing-sparkle),
with the SSH/HTTPS pitfall). `claude --plugin-dir /path/to/sparkle` loads your working copy for one
session ([docs](https://code.claude.com/docs/en/plugins/cli-reference#flags-that-load-a-plugin-for-one-session)).

## Plugin Structure

```
sparkle/
├── .claude-plugin/plugin.json   # the manifest; `version` is what installed copies compare
├── commands/        # the twelve slash commands, one file each (table below)
├── agents/          # the 19 subagents (capability-shapes.md and model-selection-strategy.md list them)
├── context/         # loaded on demand, never all at once
│   ├── preflight.md            # the prologue every command runs, written once
│   ├── scout.md                # Scout: trace, measure, gate, approve the task graph
│   ├── branch-routing.md       # which branch and PR each write lands on (task, admin, learning)
│   ├── learning.md             # the learning step close and reflect share
│   ├── sweep-findings.md       # the finding rules bug-hunt and docs-review share
│   ├── quality-registry.yaml   # the 53 quality dimensions
│   ├── canonical-taxonomy.md   # the closed sets the linters enforce
│   ├── pr-conventions.md       # PR bodies, titles, labels
│   ├── capability-shapes.md, model-selection-strategy.md, model-map.md   # agents: shape, tier, effort
│   └── build-steps/ close/ ignite/ spec/ verify/ c4-steps/ lenses/ phase-gates/ stages/ iron-law/ bug-hunt/ docs-review/
├── scripts/         # Tier 0 gates: exit codes, no override flags; shared helpers in scripts/lib/
├── hooks/           # hooks.json + the guards Claude Code runs on tool calls
├── templates/       # files ignite writes into a project; CLAUDE-template.md stays 25 lines or fewer
├── tools/           # opt-in developer tooling (the context status line)
├── vendor/          # axe-core, bundled (vendor/README.md)
├── benchmark/       # cost/quality harness (benchmark/README.md)
├── tests/           # the suite, the PR checks, the mutant tables (tests/README.md)
└── docs/            # user guide, technical guide, guiding principles, writing guide, design records
```

Scripts a contributor meets first:

| Script | What it holds |
|---|---|
| `commit-guard.sh` | The commit gate: `workers-dispatched` each kept quality step's agent ran, `lenses-delivered` the standards dispatch carried every lens, `report-agrees` its report agrees with itself, `rules-delivered` the TDD and standards dispatches carried every selected rule, `tests-proven` a failing test run before a passing one, the last on the committed code. `--pending` judges a commit not yet made |
| `scout-graph-check.sh` / `scout-ready.sh` | Scout's graph gate (one named check per rule) / the plan view read from git |
| `scout-structure.sh` | Scout's structure report: files the futures ledger and proposed roadmap items mark as strained, for the agent's prompt (mode A) and per task (mode B). A reading, never a gate; prints nothing with no ledger |
| `bug-hunt-guard.sh` | The bug hunt's gate on its record: `verified-proof`, `code-read-apart`, `not-swept`, `counts`, `decision-measured`, `tests-only`. No override flag |
| `docs-review-scan.sh` | The docs review's measuring half: doc sizes, files loaded every session, shared 14-word runs, status marks, stated counts, snapshots, broken references; `--coverage <report>` works out the not-checked list. A reading, never a gate |
| `reference-guard.sh`, `command-table-check.sh`, `agent-registry-guard.sh`, `model-tier-lint.sh` | Paths and section citations resolve; command tables match frontmatter; agents match dispatch sites; tiers match the table |
| `prompt-emphasis-lint.sh`, `history-ref-guard.sh` | No shouting, no roadmap-phase history, and no numbered step, section or c4/research phase in `commands/`, `agents/`, `context/`, `templates/` |
| `docs-style-check.sh` | `README.md` and `docs/` against the writing guide; filler and command-example block |
| `quality-topology-check.sh`, `quality-evidence.sh`, `quality-ci.sh` | The quality topology, its evidence lines, the generated CI |
| `pr-body-guard.sh`, `pr-title-scopes.sh` | PR bodies against `context/pr-conventions.md` § Universal rules; `learned-review`: learned rules need `REVIEW: learned rules` / the scopes the project's own commits used, for a PR title |
| `show-at.sh` | a safe `git show <ref>:<path>`: prints nothing and exits non-zero on a miss |

Hooks (`hooks/hooks.json`; every PreToolUse guard sets `onFailure: "block"`, and without `jq`
they block `git commit` and `git push` with an install hint):

| Hook | Does |
|---|---|
| `protected-branch-guard.sh` | blocks a commit on a protected branch, a force-push to a rolling branch |
| `secrets-scan-guard.sh` | blocks a commit or push carrying a credential-shaped string |
| `learned-rules-guard.sh` | blocks a commit while a learned rule fails `rules-safety-guard.sh` |
| `task-commit-guard.sh` | runs `commit-guard.sh --pending` before a code commit on a task branch |
| `powershell-git-guard.sh` | blocks a `git commit` or `git push` through the PowerShell tool: use Bash |
| `dispatch-fill.sh` | before a standards dispatch: puts the lens and rules text in place of a one-line `=== FILL LENSES` / `=== FILL RULES` placeholder; denies a placeholder it cannot fill; a crash lets the call through and commit-guard's `lenses-delivered` refuses the commit |
| `dispatch-record.sh`, `test-run-record.sh` | record each dispatch (at its `SubagentStop` for a background agent) and each test run (a `sparkle/bug-hunt-<date>` branch too); commit-guard's `workers-dispatched`, `lenses-delivered`, `rules-delivered` and `tests-proven` read them; never block |
| `session-notice.sh` | on `UserPromptSubmit` and `PostModelSwitch`: one line when a Sparkle command starts in a session that already ran one, or on a model other than the recommended one; never blocks |
| `auto-approve-plugin-reads.sh` | approves reads of the plugin's own files |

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
| `/sparkle:bug-hunt` | Hunt the whole repo for bugs and prove each with a failing test. Writes the fix plan, never the fix | - |
| `/sparkle:docs-review` | Check the docs against the code and each other, then fix them one decision at a time | - |
| `/sparkle:ignite` | Set up Sparkle in this project — its files, git config, optional CI | - |
| `/sparkle:doctor` | Check git and config health, with a one-line fix for each problem found | - |

Purpose is a copy of each command's `description:` frontmatter, which the slash menu shows. Change
the frontmatter first, then this table and `README.md`'s; `scripts/command-table-check.sh` fails
when they differ. `ignite`, `c4`, `doctor`, `bug-hunt` and `docs-review` carry `disable-model-invocation: true`: only a person
starts them, so their descriptions stay out of the skill listing the model sees
([docs](https://code.claude.com/docs/en/skills#control-who-invokes-a-skill); probed on Claude Code
2.1.322). The other seven stay invocable because `/sparkle:go` runs the next step's command itself
(`tests/context/model-invocation.test.sh`). Each hint shows the usual call; the full list is the command's
`Flags:` line, and a `--` flag not on it stops the command with a usage message
(`context/preflight.md`).

## How a task runs

Every request goes through **Scout** (`context/scout.md`): `scout-agent` traces it and proposes a
split, `scripts/scout-measure.sh` measures each task's files, `scripts/scout-graph-check.sh` gates
the graph (every task under its context budget, 40% of the window by default; every success
criterion covered, the `criteria` check). A human approves the graph, unless it is one task that drops no quality
step and keeps `verify` (`approval  silent`). It is saved as `tasks:` in
`.sparkle/roadmap/<feat-slug>.md`, beside `max_parallel` (the `parallel` check; absent = 1): how many tasks may be in
flight (in progress ones count; `scripts/scout-ready.sh` lists `together` only what is left). Above 1, approval is always asked. Each task has a `type` (`feat`, `fix`, …), which names its branch
`<type>/<slug>`, and lists the steps it keeps and drops, each drop with a reason. The steps are
`spec`, `build`, `verify`, `close` and build's quality steps `tests-first`, `verifier`, `standards`,
`adversarial`.

Before it splits, Scout reads `scripts/scout-structure.sh`: the files close-outs already marked as
strained. For each one a task changes, the agent cuts a make-room task ahead of it or says in one line
why not, and the approval shows a STRUCTURE block. It is a reading: no graph field, no gate, and a
project with no futures ledger sees nothing new.

| The task | Typically | Workflow |
|----------|-----------|----------|
| **drops `spec`** | No open design question, and at most 3 files or a test that fails today named in `repro:` (the `repro` check) | `/sparkle:build <slug>` (one pass) -> `/sparkle:verify` -> `/sparkle:close` |
| **keeps `spec`** | Anything else | `/sparkle:spec <slug>` -> `/sparkle:build` (one phase at a time) -> `/sparkle:verify` -> `/sparkle:close` |

An open design question becomes its own task (`spec` and `close` only), ahead of the tasks that need
its answer. A task is done when `.sparkle/completed/<slug>-closeout.md` is on the metadata branch;
`scripts/scout-ready.sh` reads that from git (done, `closed` with its PR open, in progress, ready,
blocked, and which ready tasks can run `together`). Nothing records progress by hand.

**Build** runs each phase's steps in the session and hands the work to agents: the TDD agent (RED,
then GREEN), the verifier (the one test run after it), the standards agent and the
adversarial verifier, then the phase commit. **Proof, not claims:** the dispatch and
test-run hooks record what ran, and `commit-guard.sh` refuses a commit when a kept step has no
record or the tests did not go red before green. A task that drops `spec` builds in one pass
(`context/build-steps/spec-dropped.md`). **Verify** runs the full suite and the work as a user would
(the E2E runner in a browser, or the real entry point). **Close** writes the close-out, opens the
task PR, and proposes what the task taught on the rolling `sparkle/learning` PR; a learned
rule takes effect when that PR merges.

**Two commands sweep the whole repo, not one task.** Both run with no `.sparkle/`, a person starts each
(`disable-model-invocation: true`), and each ends in one PR from its own branch
(`sparkle/bug-hunt-<date>`, `sparkle/docs-review-<date>`; `sparkle` is not a task type, so no task gate
fires on them). Both load `context/sweep-findings.md`.

- **`/sparkle:bug-hunt`** splits the repo into areas that fit one session, dispatches one `bug-hunt-agent`
  per area, and has the session run the merged tests twice: gate on (they must fail), gate off (the
  suite must pass). `scripts/bug-hunt-guard.sh` reads that record and the branch: it changes tests and
  the remediation document only. The hunt never fixes; fixing is `/sparkle:build "<the document>"`. The
  document is committed under `.sparkle/bug-hunt/` where the project has `.sparkle/`.
- **`/sparkle:docs-review`** runs `scripts/docs-review-scan.sh`, carries in the mismatches close saved in
  `doc-drift.md`, has a read-only `docs-review-agent` check each claim against the file that decides it,
  then asks one decision per turn and commits each on its own. The review report is a working file in the
  git common dir, never committed.

## Agents

19 agents, each with a `model` and `effort` in its frontmatter; every dispatch description starts
with their letters (`SM · …`, `agent-registry-guard.sh`'s `dispatch-letters` check). Dispatches run in the background;
`dispatch-record.sh` records each one when it finishes (`context/subagent-dispatch.md`). The tiers and reasons are in `context/model-selection-strategy.md`.

| Stage | Agents |
|---|---|
| Plan | `scout-agent`, `spec-writer-agent` |
| Build | `build-tdd-agent`, `build-verifier-agent`, `build-standards-agent`, `build-adversarial-verifier-agent` |
| Research (`/sparkle:spec`) | `research-lane-agent` (one lane, or a deep probe at high effort), `research-synthesis-agent`, `research-challenge-agent`; the codebase lane is the built-in `Explore` |
| Verify | `e2e-runner-agent` (also drafts `ux-patterns.md` on a first browser run), `e2e-synthesizer-agent` |
| C4 | `c4-code-agent`, `c4-component-agent`, `c4-container-agent`, `c4-glossary-aggregator-agent`, `c4-backlink-agent`, `c4-verifier-agent` |
| Sweeps | `bug-hunt-agent` (`/sparkle:bug-hunt`, one per area; writes test files and nothing else), `docs-review-agent` (`/sparkle:docs-review`, one per group of docs; read-only) |

Design decisions, framing, reflection and the c4 context level are done by the command's own
session, from lens files under `context/`, not by agents.

## Sparkle Structure

What `/sparkle:ignite` sets up in a project:

```
.sparkle/
├── tasks/<slug>.md        # one task: plan, Trust Ledger, build state
├── roadmap/<feat-slug>.md # a feature: success criteria and Scout's graph (+ profile-gaps, doc-drift, quality-gaps items)
├── sparkle-config.md      # machine config: version stamp, git keys, E2E defaults, universe_path, budgets
├── profile.md             # the project profile, with where each answer came from
├── quality.md             # optional: per dimension enforce / advise / off / n/a
├── e2e-config.md, ux-patterns.md   # optional: written on verify's first browser run
├── agent-rules/ (+ _learned/)      # your rules; learned ones arrive through the learning PR
├── agent-rules-index.md   # generated by scripts/rules-index.sh
├── c4/ design/ research/ reflection/ completed/
├── bug-hunt/              # optional: one hunt's remediation document and record, written by the first hunt
├── futures-ledger.md      # one structural reading per closed task
└── .local/                # gitignored cache, never a source of truth
```

There are no registry files: git is the state. Work in progress lives on `<type>/<slug>` and
`sparkle/*` branch tips, finished state on `metadata_branch`, and every write reaches a protected
branch by PR only (`context/branch-routing.md`; `hooks/protected-branch-guard.sh` backs it up).

## Rules that hold everywhere

- **Quality is proven by scripts.** No change weakens a check that proves a step ran.
- **Quality dimensions you choose.** `context/quality-registry.yaml` lists 53 dimensions; a project
  picks per dimension in `.sparkle/quality.md` (absent = 14 enforced, 4 advised), and every reader
  goes through `scripts/quality-topology-check.sh --effective`. Readings land in the Trust Ledger by
  each dimension's cadence; scheduled ones run in the generated nightly/weekly workflows. A config
  file is never a reading. Design record: `docs/quality-programme-design.md`.
- **One prologue.** Every command runs `context/preflight.md`; a command file carries only what is
  true of it alone.
- **Plain prompts.** No MUST/NEVER shouting and no "Phase N" history in run-time files; the two
  lints in `tests/context/prompt-hygiene.test.sh` hold it.

### Story Complete Spec Gate (opt-in)

A project that sets `universe_path` in `.sparkle/sparkle-config.md` has its Story Complete universe
checked by `nsm-validate` through `scripts/spec-gate.sh`: at build entry (`--presence`), in the verifier's
spec check of every phase (`context/build-steps/spec-check.md`), and before the one-pass commit. `nsm-validate` exit 1 and 2 map to `FAIL` and
`ERROR`; an empty universe is refused. No key, no change. `/sparkle:ignite` offers the key when it
finds a universes folder. It proves the universe is present and valid, not that tests follow it.

### Claude Code Coupling (the vendor seam)

Three mechanics are Claude Code's own (`docs/guiding-principles.md § Vendor Neutrality`):

- **`${CLAUDE_PLUGIN_ROOT}`**, the installed plugin's directory
  ([docs](https://code.claude.com/docs/en/plugins/loading#find-plugins-on-disk)), used 507 times in
  86 files of `commands/`, `agents/`, `context/` (2026-11-12).
- **`hooks/hooks.json`**: the `PreToolUse`, `PostToolUse`, `PostToolUseFailure` and
  `PermissionRequest` events ([docs](https://code.claude.com/docs/en/hooks#hook-lifecycle)).
- **The marketplace install** and `.claude-plugin/plugin.json`: Claude Code's packaging.

## Development

Markdown is the product; Bash gates it (`scripts/`, `hooks/`, the test runner); Python runs
`benchmark/` and `templates/claude_telemetry.py`; pytest is the one installed dependency.

### Running the Tests

The PR checks run on this machine, not on GitHub. Commit first (they test a clone of HEAD), with
Docker Desktop running:

```bash
bash tests/pr-checks.sh --filter <pattern>        # a few test files in the Linux container, while working
bash tests/pr-checks.sh --body <the PR body file> # before a PR: Linux suite + shellcheck, the Windows subset, the body
```

`--linux-only` / `--windows-only` run one half. Exit 0 = every check passed, 1 = one failed, 2 =
usage or setup error. Never run the whole suite under Git Bash: it takes hours. The Windows half
runs `tests/ci/windows-subset.txt`; a Windows-only break outside it stays hidden until a full run
(`gh workflow run tests-windows.yml -f full=true`). Conventions and portability rules:
[`tests/README.md`](tests/README.md).

**A regression test is evidence only if it goes red without the fix.** Each row of a table in
`tests/mutants/` is one break; `bash tests/mutants.sh <table>` applies each in a throwaway copy of
HEAD and requires its tests to fail. Add rows for every new check or fix to a check, and prove them
red. Every row's old text occurs exactly once in its file.

**Touching `commands/`, `agents/` or `context/`?** `bash scripts/hello-world-check.sh` drives the
Hello World fixture through spec → build → build → verify → close in a real `claude` session (on
the plan, never the metered API) and checks each handoff.

### Adding things

- **Context:** a file under `context/`, loaded by the commands that need it.
- **A command:** a file in `commands/` with `description:`; its row here and in `README.md`; start it
  with "Run the preflight per `${CLAUDE_PLUGIN_ROOT}/context/preflight.md`" and keep in it only what
  is true of that command.
- **An agent:** a file in `agents/` with `model:` and `effort:`; dispatched from its command; a row
  in `context/capability-shapes.md` (`agent-registry-guard.sh`'s `no-shape-row` check) and in `context/model-selection-strategy.md` (`model-tier-lint.sh`'s `table-row` check).
- New prompt text follows the plain-prompt rule above. User docs follow
  [`docs/writing-guide.md`](docs/writing-guide.md); [`docs/not-doing.md`](docs/not-doing.md) lists
  ideas already turned down.

### Citing External Documentation

A claim about how an outside system behaves (Claude Code's plugins, hooks, skills; a language's
tooling; a third-party API) gets a link to its official docs next to it, a link you opened and that
says it. A fabricated or stale link is worse than none. Claims about Sparkle's own code need none.

### Updating the Plugin

Installed copies compare `version` in `.claude-plugin/plugin.json`, not commits
([docs](https://code.claude.com/docs/en/plugins/loading#versions-and-updates)). **A PR meant to
reach users bumps it** (SemVer) and adds a dated `## [x.y.z] - YYYY-MM-DD` section to
`CHANGELOG.md`; draft it with `bash .github/scripts/release-notes.sh <previous tag> <ref> <x.y.z>`.
The bump moves every "Covers … Sparkle x.y.z" stamp too (`scripts/version-stamp-check.sh`), the cue
to re-read those docs. A release that changes `.sparkle/` files raises the format floor in
`context/preflight.md` to its own major. Every release is tagged `v<version>` on merge (`release-tag.yml`).

### PRs opened against this repo

Use the body in [`context/pr-conventions.md`](context/pr-conventions.md) § The PR body: `Intent` → `Story`
→ `Verification`, checked by `bash scripts/pr-body-guard.sh <body file>`. The title takes a
Conventional Commits prefix matching the lead commit; `Related` names the `ROADMAP.md` item, since
this repo has no task slugs. After publishing, read the body back from the API and compare it to the
file.

`ROADMAP.md` holds only open work; finished work moves to `CHANGELOG.md`.