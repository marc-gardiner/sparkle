---
description: Run linting, tests, and verification on code changes
---

# VERIFY - Code Verification & Testing

Verify code changes by detecting modified components, running linting, type checking, building, and testing. Ensure all changes are properly tested before integration.

## Context Line (always first)

Before any other output, print the one-line context header per
`${CLAUDE_PLUGIN_ROOT}/context/context-line.md`:

```
[<repo> · <branch>[ (Phase X/Y)] · → <promotion chain> · <N> in-flight by team]
```

Computing the line must never block the command — on any error, print the
short form `[<repo> · <branch>]` and continue.

---

## Prerequisites

Before using this command, ensure the memory bank documents:
- `architecture.md` — project component structure and directory patterns
- `standards.md` — test commands (unit and integration) and the environment variables testing needs
- `technology.md` — build and linting commands

## Discovery (read-only fetch policy)

`/sparkle:verify` is a read-only command: it never writes memory-bank state. Per
`${CLAUDE_PLUGIN_ROOT}/context/discovery.md` §Fetch Policy, display cached
discovery results immediately and fetch in the background (no synchronous fetch
tax). `--offline` skips the background fetch with a `WARNING: cached refs only`
banner. Verify works on both v1 and v2 memory-bank structures — no v1 guard.

## When to Use

Use `/verify` to:
- Verify changes before committing
- Run linting and type checking
- Ensure test coverage for changed files
- Run unit and integration tests

## Workflow

### Step 0: Determine Working Directory

**Arguments provided**: `$ARGUMENTS`

```
IF $ARGUMENTS contains "--taxonomy":
    EXTRACT slug from $ARGUMENTS (may be present as "--taxonomy <slug>" or "--taxonomy" alone)
    GOTO Step 0-taxonomy: Taxonomy-only mode
    (Do NOT run Steps 1-5 — taxonomy mode is a spec-gate, not a code verification)

IF $ARGUMENTS contains a task slug:
    EXTRACT slug from $ARGUMENTS
    READ the Worktree path from the task file header: git show <task-branch>:memory-bank/tasks/<slug>.md
    (task-branch = feature/<slug> or task/<slug>, from discovery)
    IF Worktree path exists AND is not "N/A":
        SET working_directory = [worktree_path]
        Log: "Running verification in worktree: [worktree_path]"
    ELSE:
        SET working_directory = [project root]
        Log: "No active worktree for <slug>, running in project root"
ELSE:
    SET working_directory = [project root]
    Log: "Running verification in project root"
```

All git commands below run from the `working_directory`.

---

### Step 0-taxonomy: Taxonomy-Only Mode (`--taxonomy`)

> **When invoked:** `/sparkle:verify --taxonomy [<slug>]` or `/sparkle:verify --taxonomy` (against current task context)

This mode runs the taxonomy linter against a task file and reports violations. It is a **spec gate** — it does not run code verification. It is also registered as a **hard phase gate before `/sparkle:build`** (see `context/phase-gates.md`).

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/taxonomy-linter.md`

**Determine target file:**
```
IF a slug is provided:
    target = memory-bank/tasks/<slug>.md (read from the task branch tip in a v2 project;
             the active feature-branch checkout copy is equivalent post sync)
ELSE IF current working context has a task (e.g. from prior /sparkle:plan):
    target = that task's file
ELSE:
    STOP with: "Usage: /sparkle:verify --taxonomy <slug>"
```

**Run linter:** Apply all rules from `taxonomy-linter.md` against the target file.

**Output the full violation report** (structured format from `taxonomy-linter.md` §Violation Output Schema).

**Exit conditions:**

| Linter result | Output | Action |
|---|---|---|
| CLEAN | `TAXONOMY LINT CLEAN — <slug> is ready for /sparkle:build` | Done |
| PASS WITH WARNINGS | Full report with warnings | Done (build not blocked) |
| FAIL (errors) | Full violation report | **HARD BLOCK** — print: "TAXONOMY GATE FAILED: fix ERRORs before running /sparkle:build." |

After reporting, return. Do not run Steps 1–5.

---

### Step 0.1: Phase Gate (MANDATORY - only when a task slug argument is provided)

**Load**: `${CLAUDE_PLUGIN_ROOT}/context/phase-gates.md` — execute the **Phase Gate: /sparkle:verify** section.

This is a **hard block**. If a task slug was provided and the check fails, STOP and display the error. Do not proceed. Skip this step if no task argument was provided.

---

### Step 1: Detect Changed Components

Use git to identify which components have been modified:

```bash
# Check staged changes
git diff --cached --name-only

# Check unstaged changes
git diff --name-only

# If no changes, compare against main/master
git diff $(git symbolic-ref refs/remotes/origin/HEAD | sed 's@^refs/remotes/origin/@@') --name-only
```

Map changed files to affected components using the project structure defined in `memory-bank/architecture.md`.

**Read architecture.md** to understand:
- Component directory patterns (e.g., `apps/*/`, `packages/*/`, `src/modules/*/`)
- Component naming conventions
- Shared/common code locations

### Step 2: For Each Changed Component

Consult `memory-bank/technology.md` (build/lint) and `memory-bank/standards.md` (tests) for component-specific commands. Run these steps in sequence:

#### a. Linting
1. Run auto-fix first using the command from technology.md
2. Then verify using the lint check command
3. If lint check fails, report non-auto-fixable errors
4. Ensure lint passes before proceeding

**Common patterns:**
- Node.js monorepo: `npm run lint:fix --workspace <component>`
- Python: `ruff check --fix` or `pylint <component>`
- Go: `golangci-lint run --fix`
- Rust: `cargo clippy --fix`

#### b. Type Checking & Build
1. Run build command from technology.md (typically includes type checking)
2. If no build step exists, run type checker directly
3. Fix any type errors before proceeding

**Common patterns:**
- TypeScript: `tsc --noEmit` or `npm run build`
- Python: `mypy <component>` or `pyright`
- Go: `go build` or `go vet`
- Rust: `cargo check` or `cargo build`

#### c. Unit Test Coverage Check
1. Identify changed source files in the component
2. For each changed file, verify corresponding unit test exists
3. Consult standards.md for test file naming conventions
4. If test is missing or insufficient:
   - Analyze the changed code
   - Create unit tests covering:
     - Main functionality
     - Edge cases
     - Error handling
   - Follow existing test patterns in the codebase

**Common test file patterns:**
- JavaScript/TypeScript: `*.test.ts`, `*.spec.ts`, `__tests__/*.ts`
- Python: `test_*.py`, `*_test.py`, `tests/`
- Go: `*_test.go` (same directory as source)
- Rust: `tests/` directory or `#[cfg(test)]` modules
- Java: `src/test/java/`

#### d. Run Unit Tests
- Use the unit test command from standards.md
- Ensure all tests pass across all components
- Fix any failing tests
- Ensure all tests pass before proceeding to integration tests

**Common patterns:**
- Node.js: `npm test` or `npm run test:unit`
- Python: `pytest` or `python -m pytest`
- Go: `go test ./...`
- Rust: `cargo test`
- Java/Maven: `mvn test`

### Step 3: Integration Tests

After all unit tests pass:
- Use the integration test command from standards.md
- The command should set up test environment (databases, services, etc.)
- Check standards.md for environment variables needed (e.g., skipping slow tests)
- Fix any integration test failures
- Ensure all integration tests pass

### Step 4: Summary Report

Report:
- Which components were verified
- Linting results
- Type checking results
- Unit test results
- Integration test results
- Any tests that were added

## Reading Project Configuration

**CRITICAL**: Always consult the memory bank for project-specific commands rather than guessing.

### `architecture.md` § Component Structure
- Directory patterns for components
- Naming conventions
- Test directory locations

### `technology.md` § Development Commands
- Lint commands (with and without auto-fix)
- Build commands
- Type check commands (if separate from build)

### `standards.md` § Test Execution Strategy
- Unit and integration test commands
- Whether to run tests per-component or project-wide
- Any environment variables needed
- Test exclusion patterns (e.g., slow tests, external service tests)

### Example Tech Stack Patterns

The following are common patterns across different ecosystems. Your project's specific commands should be in technology.md (build/lint) and standards.md (tests):

**Node.js Monorepo (npm workspaces):**
```bash
# Lint
npm run lint:fix --workspace <component>
npm run lint --workspace <component>

# Build
npm run build --workspace <component>

# Test
npm run test:unit              # All components
npm run test:integration       # Integration tests
```

**Python Monorepo:**
```bash
# Lint
ruff check --fix <component>
pylint <component>

# Type check
mypy <component>

# Test
pytest tests/<component>       # Component tests
pytest tests/integration       # Integration tests
```

**Go Monorepo:**
```bash
# Lint
golangci-lint run --fix ./...

# Build
go build ./...

# Test
go test ./...                  # All tests
go test -tags=integration ./... # Integration tests
```

**Rust Workspace:**
```bash
# Lint
cargo clippy --fix

# Build
cargo build

# Test
cargo test                     # All tests
cargo test --test integration  # Integration tests
```

## Test Creation Guidelines

When creating unit tests:
1. **Discover patterns**: Read existing tests in the codebase
2. **Follow conventions**: Use the test framework documented in standards.md
3. **Cover thoroughly**:
   - Happy paths
   - Error cases
   - Edge cases
   - Boundary conditions
4. **Write clearly**: Use descriptive test names
5. **Isolate**: Mock external dependencies appropriately
6. **Independence**: Ensure tests can run in any order

**Test naming patterns by language:**
- JavaScript/TypeScript: `describe('Component', () => { it('should behave correctly', ...) })`
- Python: `class TestComponent: def test_should_behave_correctly(self): ...`
- Go: `func TestComponent_Behavior(t *testing.T) { ... }`
- Rust: `#[test] fn test_component_behavior() { ... }`

## Error Handling

- **Linting errors**: Auto-fix when possible, report non-fixable errors
- **Type errors**: Fix all type errors before proceeding
- **Missing tests**: Create tests before running test suite
- **Failing tests**: Fix implementation or tests
- **Integration test failures**: Investigate and fix root cause

## Usage

```
/sparkle:verify              # Verify in project root
/sparkle:verify <slug>       # Verify in task's worktree (if active)
```

The command will:
1. Determine working directory (project root or task worktree if a slug is provided)
2. Read project configuration from `memory-bank/technology.md` and `memory-bank/standards.md`
3. Detect which components have changes using git
4. Run linting, type checking, and unit tests for each changed component
5. Add missing unit tests if needed
6. Run integration tests with appropriate environment configuration
7. Report results and fix any issues found

## Notes

- Always run this before committing changes
- Ensures code quality and test coverage across all modified components
- Integration tests run after all unit tests pass
- Consult standards.md for project-specific test exclusions
- Auto-fixes linting issues when possible
- Follow the test execution strategy documented in standards.md