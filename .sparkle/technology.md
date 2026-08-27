# Technology

Technology stack, infrastructure, external services, and the commands that check and release
this project.

> Test commands and how tests are written live in `.sparkle/standards.md` § Testing Patterns
> and § Test Execution Strategy. Component paths and languages live in
> `.sparkle/architecture.md` § Component Structure. This file is the home for the stack, the
> external services, and the lint/validate/release commands.

## Technology Stack

Sparkle is a **Claude Code plugin**, not a conventional application: no compiled code, no
server, no runtime dependencies, no database, no build step, no `package.json` / `Makefile` /
`pyproject.toml` / lockfiles. It ships once through the Claude Code plugin marketplace and
executes inside the host `claude` CLI in every consuming project.

### Languages & Roles

| Language | ~Files | Role |
|---|---|---|
| **Markdown** | ~187 | The product itself — command definitions (`commands/`), subagent methodologies (`agents/`), progressive-context files (`context/`), Memory templates (`templates/`), docs (`docs/`), `README.md`, `CLAUDE.md`, `ROADMAP.md`, `CHANGELOG.md` |
| **Bash / POSIX sh** | ~58 | Tier 0 deterministic gates (`scripts/`), Claude Code hooks (`hooks/`), the custom shell test harness (`tests/`), opt-in shell tooling (`tools/context-status-line/`), distributed session-end wrapper + env probe (`templates/*.sh`). `set -uo pipefail`; exit codes only; no override flags. bash 4.0 features (`mapfile`, `declare -A`) permitted |
| **AWK** | 5 | `scripts/lib/*.awk` — strict-subset parsers for the workflow graph and the provenance ledger (`graph-parse`, `graph-validate`, `ledger-parse`, `position`, `provenance-validate`) |
| **Python 3** | ~13 | (a) session-logging hooks shipped to consumers — `templates/claude_transcript_to_md.py` (`SCHEMA_VERSION = 3`), `templates/claude_telemetry.py`; (b) the cost/quality benchmark harness — `benchmark/harness.py`, `metrics.py`, `compare.py`, `smoke.py`; (c) pytest suites — `tests/python/`. **Stdlib only, zero third-party imports** — `templates/` must stay dependency-free because `/sparkle:init` copies it verbatim into consumer repos |
| **YAML** | 1 + 2 | `graph/workflow-graph.yaml` (strict subset — top-level keys at col 0, node fields indented exactly 4 spaces, inline lists, no `: ` in values); + 2 GitHub Actions workflows |
| **JSON** | 3 | `.claude-plugin/plugin.json`, `hooks/hooks.json`, `benchmark/*.json` |
| **JavaScript** | 1 | `vendor/axe.min.js` only (vendored, not authored) |

### Data Layer — no database, state lives in git

`docs/technical-guide.md` §1: *"There is no database and no server-side session. Everything
Sparkle 'remembers' … is a file in `.sparkle/`, committed to git."*

- **No mutable registry files.** Task list = `git ls-tree <metadata_branch> .sparkle/tasks/`.
  In-flight work = `feature/*` / `task/*` / `chore/*` branch tips. Progress timeline =
  `git log` on the metadata branch. Learning timeline =
  `git log -- .sparkle/agent-rules/_learned/`.
- **Workflow position** = a node id on `graph/workflow-graph.yaml`, recorded as an
  append-only ledger in each task's `.sparkle/tasks/<slug>.md` § Workflow Provenance,
  committed to that task's branch.
- `.sparkle/.local/` — gitignored advisory cache, never a truth source.

### Development Tools

- **Linters / formatters: none configured.** No shellcheck / ruff / black / mypy / eslint /
  prettier config anywhere. Shell scripts carry `# shellcheck` directives (run manually if
  desired: `shellcheck scripts/*.sh hooks/*.sh tests/**/*.sh`). The real "lint" of this repo
  is its own gate scripts (see § Validate below).
- **`.gitattributes`** forces `*.sh` and `*.py` to `eol=lf` — a Windows clone with
  `core.autocrlf=true` would otherwise break shebangs and heredocs.
- **`.gitignore`** covers: `.untracked/`, Python bytecode, the benchmark run/config scratch
  dirs, generated metrics files, and `.sparkle/.local/`.

### External Services

| Service | Integration |
|---|---|
| **Claude Code CLI** | Host runtime; plugin loader supplies `${CLAUDE_PLUGIN_ROOT}`, hook events, marketplace distribution |
| **Claude models** | Haiku / Sonnet / Opus, tier-routed per `context/model-selection-strategy.md` |
| **GitHub** | Remote state store (branches, `git log`, `git ls-tree`), Pull Requests, Actions CI. `gh` CLI required |
| **Claude-in-Chrome MCP server** | Real-Chromium browser automation for `/sparkle:verify uat` |
| **axe-core 4.10.2** | Vendored `vendor/axe.min.js`, MPL-2.0; injected into the browser for deterministic a11y checks. Bundled at package time (no runtime download). Refresh procedure in `vendor/README.md` |
| **Anthropic API** | Explicitly *not* supported — the benchmark harness refuses to run under `ANTHROPIC_API_KEY` / `ANTHROPIC_AUTH_TOKEN`. `benchmark/metrics.py` uses published token rates only as a modeled comparison yardstick |

### API & Communication

No network API of its own. Communication is: (1) slash-command invocation from the Claude Code
CLI; (2) subagent dispatch via the `Task` tool (synchronous, no polling —
`context/subagent-dispatch.md`); (3) hook events as JSON on stdin from Claude Code, parsed
with `jq` (hooks) / Python (`SessionEnd`); (4) MCP tool calls to Claude-in-Chrome for UAT;
(5) `git` and `gh` subprocess calls for all state and PRs. The benchmark harness drives
headless `claude -p --output-format json` / `--resume` / `--plugin-dir` / `--session-id`.

### Infrastructure & Deployment

**Distribution**: `github`-source Claude Code plugin via the `marc-gardiner-plugins`
marketplace (repo `marc-gardiner/claude-marketplace`). Manifest: `.claude-plugin/plugin.json`.

**Versioning**: SemVer in `plugin.json` `version` (currently **6.0.1**). Claude Code's update
check diffs this field, not commits — a merge to `main` is invisible until it moves. Any PR
meant to reach an installed copy must bump `version` and move its `CHANGELOG.md` entry from
`[Unreleased]` into a dated `## [x.y.z] - YYYY-MM-DD` section, in the same PR.

**CI** (`.github/workflows/` — exactly two workflows; no lint/release/deploy workflow):

| Workflow | Triggers | What it does |
|---|---|---|
| `tests.yml` ("tests") | `push` to `main`; every `pull_request` | `ubuntu-latest`: `actions/checkout@v4` → `pip install pytest` → `bash tests/run.sh` (full shell suite + `tests/python/` pytest). `graph-validator.sh` and `reference-guard.sh` run inside `run.sh` via their `.test.sh` wrappers |
| `pr-body.yml` ("pr-body") | `pull_request` `[opened, edited, synchronize, reopened]` | `ubuntu-latest`, `fetch-depth: 0`: writes the PR body to a file via an `env:` var (never interpolated into the shell) → `bash scripts/pr-body-guard.sh <file> origin/$GITHUB_BASE_REF`. No `continue-on-error`, no `if:` escape hatch, no skip flag |

`.claude/settings.json` sets `attribution.sessionUrl: false` and
`attribution.pr: "🤖 Generated by Claude Code"` — session links are also blocked by
`commit-guard.sh` C5 / `pr-body-guard.sh` B2.

## Development Commands

> Test-suite invocation is in `.sparkle/standards.md` § Test Execution Strategy.

### Validate (Tier 0 gates — exit 0 = PASS, 1 = FAIL, 2 = usage; no override flags)

```bash
bash scripts/graph-validator.sh                              # validate graph/workflow-graph.yaml
bash scripts/reference-guard.sh                              # every prose path reference resolves
bash scripts/agent-registry-guard.sh                        # agents/*.md frontmatter <-> dispatch sites
bash scripts/taxonomy-lint.sh .sparkle/tasks/<slug>.md       # task-file taxonomy (T-001..T-010)
bash scripts/provenance-validator.sh <task-file> --can-enter <node-id>
bash scripts/workflow-position.sh <task-file> --mode report
bash scripts/commit-guard.sh <worktree> [ref] [--expect <manifest>]
bash scripts/rules-safety-guard.sh <rule-file>
bash scripts/placeholder-scan.sh <memory-file>              # advisory — never blocks
```

### Pre-PR body gate (run before publishing / after any body edit)

```bash
gh pr view <n> --json body -q .body > /tmp/body.md
bash scripts/pr-body-guard.sh /tmp/body.md
# then read the published body back from the API and diff it against your file
```

### Local pre-PR mechanical check (real `claude` session; spends plan budget; NOT in CI)

```bash
bash scripts/hello-world-check.sh    # drives task -> reflect -> ship on the Hello World fixture
```

Run before a PR touching `commands/`, `agents/`, or `context/`. Also run the bundle:
`bash scripts/agent-registry-guard.sh && bash scripts/reference-guard.sh && bash tests/run.sh`.

### Benchmark cost comparison (dev-only)

```bash
cp benchmark/config.example.json benchmark/config.json      # edit plugin_dir -> build under test
python benchmark/harness.py --config benchmark/config.json
python benchmark/metrics.py --run-dir benchmark/.runs/<label> --label <label> \
  --cwd benchmark/.runs/<label>/sut --out runs/<label>.metrics.json
python benchmark/compare.py benchmark/baselines/<baseline>.json runs/<label>.metrics.json \
  --quality-gate --sut-dir benchmark/.runs/<label>/sut
```

`harness.py` refuses to run if `ANTHROPIC_API_KEY` / `ANTHROPIC_AUTH_TOKEN` is set. Also
available as the `sparkle:benchmark-compare` skill.

### Local plugin development install

```bash
claude --plugin-dir /path/to/sparkle     # README writes it as `cc --plugin-dir ...`
# then /sparkle:init in a scratch project to exercise it
```

## Environment Setup

| Tool | Needed for |
|---|---|
| `bash` | every script, hook, test; `tests/run.sh` |
| `git` | test fixtures, all guards, discovery |
| `awk` | graph / provenance / position parsers (`scripts/lib/*.awk`) |
| `python3` | `benchmark/`, `templates/*.py`, `scripts/hello-world-check.sh`, Python tests |
| `pytest` (`pip install pytest`) | `tests/python/` stage of `tests/run.sh` — the suite's only external dependency; the shell suite needs bash + git only |
| `sha256sum` (coreutils) | `scripts/glossary-hash.sh` |
| `gh` CLI (authenticated) | reading PR bodies back for `pr-body-guard.sh`; PR ops |
| `claude` CLI (authenticated, subscription OAuth) | `scripts/hello-world-check.sh`, `benchmark/harness.py` — `ANTHROPIC_API_KEY` / `ANTHROPIC_AUTH_TOKEN` must be UNSET |
| Chrome + Claude-in-Chrome MCP | `/sparkle:verify uat` |
| `shellcheck` (optional) | manual shell linting — not enforced |

- No `.env`, no dotenv anywhere.
- `${CLAUDE_PLUGIN_ROOT}` is injected by Claude Code's plugin loader — no fallback for a
  non-Claude-Code host.
- `CLAUDE_CODE_PLUGIN_PREFER_HTTPS=1` in `~/.claude/settings.json` if plugin install fails
  with `Permission denied (publickey)` (github-source plugins clone over SSH by default).
- Install for use: `claude plugin marketplace add marc-gardiner/claude-marketplace` →
  `claude plugin install sparkle@marc-gardiner-plugins` →
  `claude plugin enable sparkle@marc-gardiner-plugins` → restart → `/sparkle:init`.

<!-- AUTO-MANAGED: c4-references-start -->
## C4 References

<!--
  This section is auto-managed by /sparkle:c4. Run /sparkle:c4 to populate or refresh.
  Do not hand-edit between the AUTO-MANAGED markers — edits will be overwritten.
-->

C4 architecture documentation has not been generated for this project yet. Run `/sparkle:c4`
to populate it.

<!-- AUTO-MANAGED: c4-references-end -->

## Recent Technology Changes

### 2026-08-27 - Repo initialized with Sparkle
- **What Changed**: `.sparkle/` Memory created; session-logging hooks installed; this file
  authored from brownfield exploration.
- **Reason**: begin dogfooding Sparkle on its own repo (a step toward ROADMAP Phase 15).
- **Impact**: `/sparkle:*` commands are now usable here; `CLAUDE.md` and
  `docs/guiding-principles.md` still govern.

## Notes

- Keep this file current during BUILD when new technologies are introduced.
- Document the "why" behind technology choices, not just the "what".
