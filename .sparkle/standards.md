# Engineering Standards

How code is written and how tests are written and run in this project. The single home for
guiding principles, code organization conventions, and everything about testing — agents
validate their work against it.

## Guiding Principles

Sourced from `docs/guiding-principles.md` (the five Lenses), `CLAUDE.md`,
`context/model-selection-strategy.md`, and the determinism ladder in `ROADMAP.md`
(§ The organizing principle). Deviations require explicit justification in a
`creative/`-architecture decision document referencing the specific principle overridden.

| Principle | Description |
|---|---|
| Replace a judgment with a check | The governing move of the whole plugin. If two competent reviewers would always agree on the answer, it is not judgment — it is a check nobody has written yet. Push it down the determinism ladder to code. |
| The determinism ladder (Tier 0–3) | **Tier 0** = shell script, exit 0/1, no model (facts about files/git/structure); **Tier 1** = graph query, no model (facts about the spec); **Tier 2** = model proposes, script verifies (output checkable though not derivable); **Tier 3** = model judgment, logged (genuinely needs taste). Judgment is spent only where it cannot be checked. |
| Hard gates are code, not judgments | A quality-critical invariant is enforced by a deterministic script, never by a prose instruction asking the model to notice and self-report. Written after a model was observed rubber-stamping a boolean gate. |
| The no-override rule | No Tier 0/2 gate ships with a skip or override flag. "A gate the caller can self-waive is not a gate" (`scripts/commit-guard.sh:13`), written after an orchestrator bypassed a failing phase with `--test-optional`. Remediation is human escalation only. Gates reject malformed args (exit 2) rather than degrading. |
| What must stay Tier 3 | Explicitly protected from erosion: INVEST's Negotiable, the SPIDR slice that was cut to *take*, code-review judgment, creative/architecture decisions, whether a root cause is the *deepest* root cause. |
| Lens 1 — Context Economy: Reduce, Offload, Isolate | **Reduce**: every terseness convention is actually followed; no file restates content within itself; a behavioral fact has exactly one canonical source others reference. **Offload**: state lives on disk/git and is re-read on demand, not threaded through the conversation; a subagent returns a summary, its detail goes to an artifact. **Isolate**: a subagent exists only when it removes more parent turns than it adds — justified by measurement, not inspection. |
| Lens 2 — Agent-Security Posture | Seven standing questions: (1) domain routing is deterministic or explicitly not attempted; (2) every agent's tool grant matches its job (prose "read-only" is not a restriction); (3) tool interfaces are safe by construction — computed values supplied, not requested; (4) checks a script can answer run as a script, fail-closed, no override; (5) severity drives urgency — a severe finding reaches a human immediately, not behind a retry budget; (6) a capability ships only as broadly as it has been shown reliable; (7) human-in-the-loop cadence matches run length and blast radius. |
| Lens 3 — Vendor Neutrality: Isolate, Route, Declare | **Isolate**: each host-specific dependency lives behind one named seam doc that every other file points to. **Route**: a vendor literal (`sonnet`/`opus`/`haiku`, `${CLAUDE_PLUGIN_ROOT}`, hook event names) has one canonical lookup, not many inline copies. **Declare**: a deliberate portability-for-performance trade is written down as a decision next to the code that makes it. |
| Lens 4 — Reviewer Load: Route, Prove, Bound | Rations the human's attention (scarcer than the model's context). **Route**: spend the agent's recall telling the reader where to look; reading order is computed from the diff, not asserted. **Prove**: settle any script-answerable claim before the artifact reaches a person; state the command and its result, not the conclusion; name what the work does *not* prove. **Bound**: every human-facing artifact declares a size and something enforces it; empty sections are omitted, never filled with "N/A". |
| Lens 5 — Agent-Facing Prose Craft | (1) A context pointer is judged by its wording — front-load the trigger word, one branch per case. (2) Information hierarchy: in-file step / in-file reference / disclosed reference — the test for pushing behind a pointer is *branching*, not length. (3) The no-op test: if a sentence does not change the model's behavior versus its default, delete it. (4) The negation pitfall: state the positive target ("do Y"), not the prohibition ("don't do X"). (5) Leading words: reuse one pretrained token (`tight`, `phase gate`, `test seam`) everywhere a behavior recurs, defined once. |
| One prologue, not fifteen | Every command runs the same entry sequence (context line, discovery, clean-tree gate, slug, sync, checkout, phase gate, rules index) authored once in `context/entry-lane.md` as the graph's `entry.*` lane. Each guard declares a `skip_when`; a redundant guard records the skip rather than silently omitting it — "an unrecorded skip is an omission, not an optimisation." |
| Progressive context disclosure | No command or agent loads `context/` wholesale. Inline what every invocation needs; push behind a `Read:` pointer what only some branches reach. The test is *branching*, not length. |
| Dogfooded, but governed by CLAUDE.md | As of 2026-08-27 this repo has its own `.sparkle/` Memory and the `/sparkle:*` workflow is available for work here. `CLAUDE.md` and `docs/guiding-principles.md` still govern non-trivial changes to `commands/`, `agents/`, `context/`, and the Git Workflow / PR conventions in `CLAUDE.md` are unchanged. |

## Code Organization Patterns

Resolve "what extension / where does this go?" **categorically** (dominant convention of the
target directory or role), never **spatially** (whichever file happens to sit next to it).

### Primary "source" types

| Concern | Language | Where |
|---|---|---|
| Command definitions, subagent methodologies, context/knowledge files, docs, memory templates | Markdown | `commands/`, `agents/`, `context/`, `docs/`, `templates/` |
| Tier 0 deterministic gates, hook backstops, hook orchestration, distributed helpers | Bash (bash 4.0 features OK — `mapfile`, `declare -A`) | `scripts/`, `hooks/`, `tools/`, some `templates/*.sh` |
| Strict-subset parsers for the graph and the ledger (called by the bash gates) | awk | `scripts/lib/*.awk` |
| Session-logging hooks, transcript conversion, benchmark tooling, Python test suite | Python 3 (plain scripts, no package; dependency-free in `templates/`) | `templates/*.py`, `benchmark/*.py`, `tests/python/` |
| The workflow graph itself | YAML (strict subset — top-level keys at col 0, node fields indented exactly 4 spaces, inline lists, no `: ` in values) | `graph/workflow-graph.yaml` |
| Plugin manifest, hook config, benchmark config | JSON | `.claude-plugin/plugin.json`, `hooks/hooks.json`, `benchmark/*.json` |

### File extension by directory / role (binding for NEW files)

Modal extension per `git ls-files <dir>`:

| Directory | Dominant ext | Responsibility |
|---|---|---|
| `commands/` | `.md` | One slash command per file. `init`/`verify` carry subcommands. |
| `agents/` | `.md` | Subagent methodology files; each file *is* the agent's system prompt, framework-loaded on dispatch as `sparkle:<name>`. Named `<category>-<role>-agent.md` (build / c4 / design / research / uat / reflection / spec). |
| `context/` | `.md` | Progressive context, loaded on demand. Root files are cross-command contracts (`entry-lane.md`, `workflow-graph.md`, `iron-law.md`, `branch-routing.md`, `subagent-dispatch.md`, `cacheable-prompt-layout.md`, `canonical-taxonomy.md`, …). |
| `context/build-steps/` | `.md` | Per-step detail for the build pipeline (`step3-tdd.md` … `step11-git-completion.md`). Disclosed-reference tier for `build-orchestrator-agent.md`. |
| `context/levels/` | `.md` | Level 1–4 planning / implementation / reflection / archive context (`level<N>-<phase>.md`; `level12-archive.md` shared). |
| `context/init/`, `context/verify/`, `context/archive/` | `.md` | init sub-flows; verify sub-flows; superseded-but-kept context. |
| `templates/` | `.md` (+ 2 `.sh`, 2 `.py`) | Memory-doc starter templates scaffolded by `/sparkle:init`, plus distributed scripts. Placeholders in `[BRACKETS]`; section headers stay parseable. Tests must NOT live here (copied into consumer projects). |
| `scripts/` | `.sh` | Tier 0 gates — exit codes, header comment on every file, no override flags. |
| `scripts/lib/` | `.awk` (+ `taxonomy-sets.sh`) | Shared strict-subset parsers + the single closed-set reader shared by `taxonomy-lint.sh` and `critique-paste-guard.sh` so they cannot drift. |
| `graph/` | `.yaml` | `workflow-graph.yaml` — the single lifecycle spine. |
| `hooks/` | `.sh` (+ `hooks.json`) | `PreToolUse` / `PermissionRequest` / `SessionEnd` backstop scripts. |
| `tests/` | `.sh` | Mirrors source paths. `run.sh` runner + `lib/assert.sh` harness. |
| `tests/scripts/` | `.sh` | `<script>.test.sh` — one file per `scripts/*.sh` gate. |
| `tests/python/` | `.py` | `test_*.py` under pytest — for `templates/*.py` and `benchmark/*.py` real logic. |
| `benchmark/` | `.md` by count; `.py` is the executable surface | Cost/quality harness + `fixtures/hello-world/` SUT + `baselines/`. |
| `docs/` | `.md` | Technical guide, user guide, guiding principles, design records. |
| `vendor/` | — | `axe.min.js` (axe-core 4.10.2, MPL-2.0); `README.md` is the refresh procedure. |

### New-artifact shape

- **New command**: `commands/<name>.md`; open with an `## Entry` that runs
  `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md` then lists only this command's deltas (never
  hand-roll a "Step 0: Check Prerequisites"); number the command's own remaining steps;
  reference context with `Read: ${CLAUDE_PLUGIN_ROOT}/context/<file>.md`; if it advances a
  work item, add nodes to `graph/workflow-graph.yaml` and validate with
  `bash scripts/graph-validator.sh`; update `templates/CLAUDE-template.md`.
- **New agent**: `agents/<category>-<role>-agent.md` with full methodology (not just a
  prompt); frontmatter `name` == filename and an explicit `tools:` list; wire into the
  orchestrating command; add a row to `context/model-selection-strategy.md` — the `model:`
  frontmatter must trace to that table, not to a sibling agent it was copied from.
- **New context file**: right subdirectory; start with a purpose statement; tables for
  reference data; keep under ~500 lines; update the commands/agents that load it; document
  in `templates/CLAUDE-template.md`. New file vs inline is decided by *branching*, not length.
- **New Tier 0 script**: `scripts/<name>.sh` with a header comment stating what it checks and
  why; exit 0/1 (2 for usage); no skip/override flag; source shared parsers from
  `scripts/lib/`; add `tests/scripts/<name>.test.sh`; wire into `tests/run.sh` and CI and/or
  the command step that invokes it.
- **`${CLAUDE_PLUGIN_ROOT}`**: an env var populated by Claude Code's plugin loader at
  dispatch time. Every intra-plugin path reference in `commands/`, `agents/`, `context/`
  uses it (~455 references / 87 files). `scripts/reference-guard.sh` enforces these resolve.
  No documented fallback for a host without that loader.

## Testing Patterns

### Test Organization

- **Test location**: a dedicated top-level `tests/` directory, mirroring source paths
  (`scripts/commit-guard.sh` → `tests/scripts/commit-guard.test.sh`; same for `tests/hooks/`,
  `tests/lib/`, `tests/templates/`, `tests/tools/`). `templates/*.py` and `benchmark/*.py` →
  `tests/python/`. Tests must **not** live under `templates/` or `hooks/` — those are copied
  into consumer projects by `/sparkle:init`.
- **File mapping**: one test file per executable script (per-script, not per-rule-set).
  `taxonomy-lint.sh` (rule sets T-001…T-010) has a single `tests/scripts/taxonomy-lint.test.sh`
  covering all rules. Python: one `test_<module>.py` per module under test.
- **Naming convention**: `*.test.sh` for shell (the runner discovers by suffix — nothing
  registered by hand); `test_*.py` for Python (pytest default discovery).

### Test Grouping

- **Within-file structure**: flat list of cases. `t "<name>"` names a case; every `expect_*`
  after it records a pass/fail against that name. Cases are prefixed with the rule/scenario id
  they exercise (`t "C1: a modified tracked file fails"`, `t "T-002: ..."`).
- **Nesting depth**: shallow. `tests/<mirror-of-source-dir>/<name>.test.sh`; no nested
  `describe` blocks — the file is the group.
- **Setup sharing**: all shell tests source `tests/lib/assert.sh` via `$ASSERT` (exported by
  `run.sh`). Fixtures: `mk_repo` (throwaway git repo + one baseline commit), `mk_empty_repo`
  (no commits — root-commit cases), `mk_repo_spacey` (path with a space — the Windows case),
  `commit_files`, `write_file`, `run_guard` / `run_cmd` (set `$STATUS` + `$OUTPUT`). One
  per-run temp dir, `rm -rf` on exit including after a crash. Python:
  `tests/python/conftest.py` puts `templates/` and `benchmark/` on `sys.path`.
  `tools/context-status-line` tests use a **stub `claude` on a pinned `PATH`** plus
  session/`HOME` fixtures rather than a live session.
- **Known-wrong behavior** is pinned with a `KNOWN GAP` or `CHARACTERIZATION` label in the
  case name plus the roadmap item that will flip it.

### Test Framework & Style

- **Shell**: a custom dependency-free harness — `tests/run.sh` finds `tests/**/*.test.sh`,
  runs each in its own `bash` process with stdin from `/dev/null`, reads
  `<pass> <fail> <exit-rc>` back from a `$RESULT_FILE` the EXIT trap in `assert.sh` writes. A
  file that runs zero assertions, or aborts mid-run, is itself counted as a failure. Scripts
  are always invoked as `bash "$GUARD" ...` (no exec bit — matches production). Assertions
  (`expect_exit`, `expect_out` [substring, not regex], `expect_no_out`) record and continue;
  they never abort the file. Chosen over bats-core because the repo has no
  `package.json`/`Makefile` and the thing under test is bash.
- **Python**: **pytest**, run as a second `run.sh` step gated behind the same filter argument.
  `pip install pytest` is the one suite dependency. No `pytest.ini`/`pyproject.toml` — only
  `tests/python/conftest.py`.
- **Mocking**: minimal. Real throwaway git repos instead of mocked git; real script
  invocation and exit-code/stdout assertions. The only external-command mock is the stub
  `claude` binary on `PATH` for the status-line tests. No mocking framework.

### Test Scope Preferences

- **Emphasis**: overwhelmingly **unit / behavioral tests of the deterministic surface** —
  each Tier 0 script and hook against crafted git/file fixtures. The Python benchmark tests
  are closer to integration but still run offline against fixtures. True end-to-end
  (`/sparkle:*` driving real Claude) is the benchmark harness's job (`benchmark/`, ROADMAP
  Phase 14/15), not `tests/`.
- **Typical test-to-source ratio**: ~1.9:1 by lines for a representative gate
  (`taxonomy-lint.sh` 381 lines / `taxonomy-lint.test.sh` 719 lines, 73 cases). Comparable:
  `provenance-validator` 55 cases, `commit-guard` 43, `investigation-guard` 39;
  `claude_transcript_to_md.py` ≈ 505 lines / 45 pytest cases.
- **What is NOT tested**: the Markdown bodies themselves — the command definitions in
  `commands/`, the agent methodologies in `agents/`, the context files in `context/` — have
  no automated tests. There is no test that a command's prose produces a given behavior when
  run by a model; that surface is governed by human review against
  `docs/guiding-principles.md`. `templates/claude_telemetry.py` is the one executable file
  left deliberately uncovered (deferred to pair with the OTEL work). Prose *references* are
  checked mechanically (`scripts/reference-guard.sh`), but not prose *meaning*.

## Test Execution Strategy

### Test Commands

```bash
pip install pytest                 # one-time; the suite's only external dependency
bash tests/run.sh                  # full suite: shell *.test.sh + tests/python/ under pytest — what CI runs
bash tests/run.sh commit-guard     # filter: only test files whose path contains the substring
bash tests/run.sh python           # only the Python stage
pytest tests/python -q             # Python tests directly
python3 -m pytest tests/python -q  # fallback the runner also accepts
```

### Test Running Strategy

- [x] Always run from project root.
- [x] Can run a filtered subset safely (path-substring `FILTER` argument to `run.sh`).
- [x] The shell suite needs **bash + git only**; the Python stage needs `pytest`.
- [x] `run.sh` skips the Python stage if a FILTER is given that doesn't contain `python`; a
  missing `pytest` when it *should* run is a suite failure.
- [x] `scripts/hello-world-check.sh` and `benchmark/harness.py` are **not** in CI — they need
  an authenticated `claude` CLI and spend real plan budget. Run `hello-world-check.sh` by
  hand before a PR touching `commands/`, `agents/`, or `context/`.

### Test Discovery

- [x] Shell tests are discovered automatically by the `*.test.sh` suffix under `tests/`.
- [x] Python tests are discovered by pytest under `tests/python/` (`test_*.py`).

### Test Isolation

- [x] Tests run in their own process each (shell) and are independent.
- [x] Each shell test builds its own throwaway git repo in a per-run temp dir.

### Environment Variables for Testing

```bash
SPARKLE_TESTS_DIR=...   # test-runner self-test only — overrides where run.sh looks for tests
```

---

## Notes

- Keep this file updated during BUILD when conventions change.
- When a new pattern appears to contradict a Guiding Principle, flag it explicitly.
- Everything about tests belongs here — how they are written and how they are run are the
  same subject.
