---
description: Check the work holds up — tests, build and lint; add e2e to walk the journey in a browser
argument-hint: [e2e] [slug] [--taxonomy] [--sections csv] [--skip-ux-check]
---

# VERIFY - Code Verification & Testing

Prove the work actually works. Three modes share this command because they are the
same question asked at three altitudes: does the spec hold (`--taxonomy`), does the
code hold (default), does the journey hold for a real user (`e2e`).

## Entry

**Classify the subcommand first.** Read the first token of `$ARGUMENTS` and pick the
branch in Step 0.1 before running anything else. Which sub-flow you load — and which
graph node you enter — depends on it, and classification is pure argument parsing:
it costs no bash and no tool call.

**Then run the entry lane per `${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md`.**
Two deltas are shared by every branch:

- `entry.slug-check`, `entry.sync-check` and `entry.branch-check` **skip** when the
  invocation names no work item — `skip_when: invocation_names_no_work_item`.
- `--offline` on any branch skips the fetch with a `WARNING: cached refs only` banner.

The rest differ by branch, and the difference is real rather than cosmetic: the
default and `--taxonomy` branches write nothing, `e2e` writes a report and a ledger
entry.

| Branch | Node | Entry-lane delta |
|---|---|---|
| *(none)* / `--taxonomy` | `verify.verify-gate` with a task slug; no node at all without one | `entry.discovery-check` fetches in the **background** — these branches read far more than they write, so they display cached results immediately rather than paying the fetch tax (`discovery.md` § Fetch Policy, read-only commands). `entry.clean-tree-check` **skips** (`skip_when: command_writes_no_memory`) — neither branch writes Sparkle state, so uncommitted Sparkle edits cannot corrupt anything they do. `entry.phase-gate` executes **Phase Gate: /sparkle:verify** in `phase-gates.md`, and only when a slug was provided. |
| `e2e` | `verify.e2e-gate` | A mutating invocation, so `entry.discovery-check` follows the mutating-command policy (cache-eligible, `--fresh` forces a fetch) and `entry.clean-tree-check` runs for real. `entry.slug-check` accepts **either** a task slug or a journey id, and the resolution order is command-specific — see § Step 0 of `context/verify/e2e.md`. `entry.phase-gate` executes the gate in `${CLAUDE_PLUGIN_ROOT}/context/phase-gates/e2e-gate.md`. In `journey` mode there is no work item, so `entry.slug-check`, `entry.sync-check` and `entry.branch-check` all skip and nothing is recorded. |

Verify works on both v1 and v2 Sparkle structures — no v1 guard.

## When to Use

Use `/sparkle:verify` to:
- Verify changes before committing
- Run linting and type checking
- Ensure test coverage for changed files
- Run unit and integration tests
- Lint a task file against the canonical taxonomy before `/sparkle:build` (`--taxonomy`)
- Walk a documented user journey in a real browser (`e2e`)

---

## Step 0.1: Check Arguments

**Arguments provided**: `$ARGUMENTS`

### Dispatch

| First token / flag | Branch | Load and execute in full |
|---|---|---|
| `e2e` | browser-based E2E | `${CLAUDE_PLUGIN_ROOT}/context/verify/e2e.md` |
| `--taxonomy` anywhere in `$ARGUMENTS` | taxonomy spec gate | § Step 0-taxonomy below — stays inline, it is short and other commands cite it by name |
| anything else (including empty) | code verification | `${CLAUDE_PLUGIN_ROOT}/context/verify/code-verification.md` |

**Load exactly one of those.** They are mutually exclusive branches, not chapters of
one document — loading a sub-flow you are not running is the whole cost this dispatch
exists to avoid. Everything after the load is that file's own step numbering; pass it
the remaining arguments (the subcommand token is consumed here).

`e2e` wins over `--taxonomy` if somebody passes both: `/sparkle:verify e2e --taxonomy`
is an E2E run with an argument E2E ignores, not a taxonomy lint.

---

### Step 0-taxonomy: Taxonomy-Only Mode (`--taxonomy`)

> **When invoked:** `/sparkle:verify --taxonomy [<slug>]` or `/sparkle:verify --taxonomy` (against current task context)

This mode runs the taxonomy linter against a task file and reports violations. It is a **spec gate** — it does not run code verification. It is also registered as a **hard phase gate before `/sparkle:build`** (see `context/phase-gates.md`).

**Contract**: `${CLAUDE_PLUGIN_ROOT}/context/taxonomy-linter.md`

**Determine target file:**
```
IF a slug is provided:
    target = .sparkle/tasks/<slug>.md (read from the task branch tip in a v2 project;
             the active feature-branch checkout copy is equivalent post sync)
ELSE IF current working context has a task (e.g. from prior /sparkle:plan):
    target = that task's file
ELSE:
    STOP with: "Usage: /sparkle:verify --taxonomy <slug>"
```

**Run linter:**

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/taxonomy-lint.sh <target-file>
```

**Output the script's report verbatim.** Do not re-derive, summarize, or second-guess it —
the verdict is the exit code.

**Exit conditions:**

| Exit | Output | Action |
|---|---|---|
| `0`, report CLEAN | The report, plus `<slug> is ready for /sparkle:build` | Done |
| `0`, report PASS WITH WARNINGS | The full report | Done (build not blocked) |
| `1` | The full violation report | **HARD BLOCK** — print: "TAXONOMY GATE FAILED: fix ERRORs before running /sparkle:build." |
| `2` | The script's stderr | **HARD BLOCK** — the allow-lists could not be read, which is not a pass |

After reporting, return. Do not load the code-verification sub-flow.

---

## Usage

```
/sparkle:verify                      # Verify code in project root
/sparkle:verify <slug>               # Verify code in the task's worktree (if active)
/sparkle:verify --taxonomy <slug>    # Lint the task file against the canonical taxonomy
/sparkle:verify e2e <slug>           # Walk the task's journey in a browser
/sparkle:verify e2e <journey-id>     # Walk a journey directly, with no work item
```

Each branch is documented in full in the file it loads. The short version of the
default branch: determine the working directory, read project configuration from
`.sparkle/technology.md` and `.sparkle/standards.md`, detect changed components via
git, lint / type check / test each one, add missing unit tests, then run integration
tests and report.

## Notes

- Always run this before committing changes
- Ensures code quality and test coverage across all modified components
- Integration tests run after all unit tests pass
- Consult standards.md for project-specific test exclusions
- Auto-fixes linting issues when possible
- Follow the test execution strategy documented in standards.md
- `e2e` is advisory, not a hard gate — `/sparkle:ship` proceeds regardless of E2E status
