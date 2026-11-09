# Engineering Standards

This file documents how code is written and how tests are written and run in this project. It is the single home for guiding principles, code organization conventions, and everything about testing — agents validate their work against it.

## Guiding Principles

<!--
  These principles govern ALL architectural and implementation decisions.
  Agents MUST validate their work against these principles.
  Deviations require explicit justification in a design decision document
  with a trade-off analysis referencing the specific principle being overridden.
-->

| Principle | Description |
|-----------|-------------|
| [e.g., Hub-and-Spoke Networking] | [e.g., All cross-account traffic flows through centralized transit VPCs; no local VPC endpoints] |
| [e.g., Compliance: HIPAA/SOC2] | [e.g., All data encrypted at rest and in transit; audit logging on all data access] |
| [e.g., API-First Design] | [e.g., All service interfaces defined as versioned APIs before implementation begins] |

## Code Organization Patterns

<!--
  This section records SOURCE-file conventions so an agent never has to *infer*
  a new file's language or extension at build time. It is the authoritative
  anchor: when a new file is created, its extension is resolved from the table
  below, NOT from whichever file happens to sit next to it.
  Resolve "what extension?" CATEGORICALLY (dominant extension of the target
  directory / file role), never SPATIALLY (an adjacent file of a different role).
-->

### Source Language & Default Extensions
- **Primary language**: [e.g., TypeScript — `.ts` for logic, `.tsx` for React components]
- **`.js`/`.jsx` permitted?**: [e.g., No — TS-only; or: legacy `.js` exists but new files MUST be `.ts`/`.tsx`]
- **Type-checking enforced**: [e.g., `tsc --noEmit` in CI — untyped files fail the gate]

### File Extension by Directory / Role
<!-- One row per source directory or file role. The extension here is binding for NEW files. -->

| Directory / Role | Extension | Notes |
|------------------|-----------|-------|
| [e.g., `src/hooks/`] | [e.g., `.ts`] | [e.g., React Query hooks — untyped is a convention violation] |
| [e.g., React components] | [e.g., `.tsx`] | [e.g., any file rendering JSX] |
| [e.g., `src/lib/`, schemas, utils] | [e.g., `.ts`] | [e.g., no JSX → `.ts`] |

> If a directory has a mixed history, the binding extension is the **dominant
> extension of that directory** (`git ls-files <dir> | extension-mode`), regardless
> of any single adjacent file. Pin new files explicitly in the plan/design
> file-tree so this is never a build-time guess.

### Module Structure
- **New feature module shape**: [e.g., flat `lib/<feature>.ts` | module dir `<feature>/{service.ts,types.ts}` — match the dominant pattern]
- **Where new hooks/utilities/types live**: [e.g., hooks → `src/hooks/`, types → `src/types/` or co-located]

## Testing Patterns

### Test Organization
- **Test location**: [co-located with source (`*.test.ts` next to `*.ts`) | separate directory (`tests/`, `__tests__/`) | both]
- **File mapping**: [one test file per module/component | one test file per source file | feature-based test files]
- **Naming convention**: [e.g., `*.test.ts`, `*.spec.ts`, `*Tests.cs`, `test_*.py`, `*_test.go`]

### Test Grouping
- **Within-file structure**: [group by behavior/scenario | group by method/function | flat list]
- **Describe/context nesting**: [shallow (1 level) | deep (nested describes) | none]
- **Setup sharing**: [shared fixtures | per-test setup | factory functions]

### Test Framework & Style
- **Framework**: [Vitest | Jest | bun test | xUnit | pytest | Go testing | etc.]
- **Assertion style**: [expect/toBe | assert | should | etc.]
- **Mocking approach**: [jest.mock | dependency injection | test doubles | etc.]

### Test Scope Preferences
- **Emphasis**: [unit-heavy | integration-heavy | balanced | E2E-first]
- **Typical test-to-source ratio**: [e.g., ~1:1 files, ~3-8 tests per function]
- **What is NOT typically tested**: [e.g., pure type definitions, framework boilerplate, simple getters/setters]

## Test Execution Strategy

The single home for how this project's tests run — the commands, the strategy, and the
environment they need. `/sparkle:build` Step 7 reads this section before falling back to
discovering commands from `package.json` / `pyproject.toml`, so a command recorded here is
the one that runs.

### Test Commands

#### Install (what a fresh checkout needs before any test runs)
```bash
# Both generated CI workflows run this first, on a fresh runner; leave the placeholder if nothing needs installing
[Your command, e.g., npm ci, bun install --frozen-lockfile, pip install -e ".[test]" (dotnet test restores its own)]
```

#### Unit Tests
```bash
# Run all unit tests
[Your command, e.g., npm run test:unit, pytest tests/unit]

# Run tests for specific component
[e.g., npm run test --workspace api, pytest tests/unit/api]

# Run tests with coverage
[e.g., npm run test:coverage, pytest --cov]
```

#### Integration Tests
```bash
# Run all integration tests
[Your command, e.g., npm run test:integration, pytest tests/integration]

# Prerequisites (if any)
[e.g., Docker services must be running, Database must be seeded]
```

#### Full Suite (run once at each phase boundary)
```bash
# The single authoritative full run
[Your command, e.g., npm run test, bun test, dotnet test, pytest, go test ./..., cargo test]
```

### Test Running Strategy
- [ ] Always run from project root
- [ ] Can run per-component safely
- [ ] Integration tests require special environment setup
- [ ] Some tests should be skipped in CI (document which and why)

### Test Discovery
- [ ] Tests are automatically discovered
- [ ] Tests must match specific patterns: [list patterns]

### Test Isolation
- [ ] Tests can run in parallel
- [ ] Tests must run sequentially
- [ ] Some tests have dependencies: [explain]

### Environment Variables for Testing
```bash
# Example
SKIP_SLOW_TESTS=1       # Skip tests that take >30s
SKIP_EXTERNAL_TESTS=1   # Skip tests requiring external services
TEST_DATABASE_URL=...   # Test database connection
```

### Mutation Testing

A sweep breaks the code on purpose and counts how many breaks the tests catch. It is an
occasional check on a suspect module, not a gate: `/sparkle:build` already mutation-tests each
phase's own diff without any of this. Record the setup here once a sweep has run;
`/sparkle:doctor` (C16) reports what it finds.

- **Tool**: [e.g., mutmut, Stryker, PIT, cargo-mutants]
- **Config path**: [e.g., pyproject.toml [tool.mutmut], stryker.config.json, .cargo/mutants.toml]
- **Baseline set**: [YYYY-MM-DD of the first full sweep, or "not yet"]

```bash
# Run a sweep over one module
[Your command, e.g., mutmut run, npx stryker run, cargo mutants]
```

## Known Failures

Tests that already fail on the target branch, so a failing run is not read as news. Leave the
table empty when there are none. `/sparkle:ignite` offers to add a row when a test fails on the
target branch too; the build verifier reads this section and reports a listed failure as
`known`, not new. A test not listed here that fails is still a failure. When a listed test
passes again, the verifier says so: delete its row.

| Test id | What fails | Since / branch | Why it is known |
|---------|-----------|----------------|-----------------|
| | | | |

---

## Notes

- Keep this file updated during the BUILD phase when conventions change
- Keep Guiding Principles current — add new principles when foundational patterns emerge
- When a new pattern appears to contradict an existing Guiding Principle, flag this explicitly
- Everything about tests belongs here — how they are written and how they are run are the
  same subject; splitting them across files is what this structure replaced
