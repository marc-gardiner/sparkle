# Technology Context

This file documents the technology stack, infrastructure, and tooling used in this project. It serves as a reference for understanding technical decisions and helps maintain consistency across development phases.

## Component Structure

### Components/Modules
List your project's components with their directory paths:

```
Component Name: [e.g., API Server, Web Frontend, Database Service]
- Path: [e.g., apps/api, src/frontend, services/db]
- Language: [e.g., TypeScript, Python, Go]
- Source extensions: [e.g., .ts / .tsx (React) — NEW files use these; .js/.jsx NOT permitted]
- Test Directory: [e.g., apps/api/__tests__, tests/api]
- Test Framework: [e.g., Jest, Pytest, Go testing]
```

Example:
```
API Server:
- Path: apps/api
- Language: TypeScript
- Source extensions: .ts (no JSX); .js NOT permitted for new files
- Test Directory: apps/api/src/__tests__
- Test Framework: Jest

Frontend:
- Path: apps/web
- Language: TypeScript (React)
- Source extensions: .tsx for components, .ts for hooks/utils/schemas; .js/.jsx NOT permitted for new files
- Test Directory: apps/web/src/__tests__
- Test Framework: Vitest
```

### Shared/Common Code
Document any shared libraries or common code:
- Location: [e.g., packages/common, lib/shared]
- Purpose: [e.g., Shared utilities, Type definitions]

## Development Commands

### Linting
```bash
# Auto-fix linting issues
[Your command, e.g., npm run lint:fix, ruff check --fix]

# Check linting
[Your command, e.g., npm run lint, pylint src/]

# Component-specific (if applicable)
[e.g., npm run lint --workspace api]
```

### Type Checking (if applicable)
```bash
# Type check all code
[Your command, e.g., tsc --noEmit, mypy src/]

# Component-specific
[e.g., mypy apps/api]
```

### Building
```bash
# Build all components
[Your command, e.g., npm run build, cargo build --release]

# Component-specific
[e.g., npm run build --workspace api]
```

### Testing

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

# Environment variables needed
[e.g., SKIP_SLOW_TESTS=1, TEST_ENV=local]

# Prerequisites (if any)
[e.g., Docker services must be running, Database must be seeded]
```

### Test Execution Strategy
Document how tests should be run:
- [ ] Run all tests from project root
- [ ] Run tests per component
- [ ] Integration tests require special setup
- [ ] Some tests should be skipped in CI (document which and why)

Environment variables for testing:
```bash
# Example
SKIP_SLOW_TESTS=1       # Skip tests that take >30s
SKIP_EXTERNAL_TESTS=1   # Skip tests requiring external services
TEST_DATABASE_URL=...   # Test database connection
```

## Test Execution Strategy

The single home for how this project's tests run (formerly duplicated in `projectConfig.md`).

### Test Running Strategy
- [ ] Always run from project root
- [ ] Can run per-component safely
- [ ] Integration tests require special environment setup

### Test Discovery
- [ ] Tests are automatically discovered
- [ ] Tests must match specific patterns: [list patterns]

### Test Isolation
- [ ] Tests can run in parallel
- [ ] Tests must run sequentially
- [ ] Some tests have dependencies: [explain]

## Technology Stack

### Runtime Environment
- [Runtime]: [Version] - [Purpose/Notes]
- [Container Platform]: [Version] - [Usage]

### Languages & Frameworks
- [Language]: [Version] - [Usage context]
- [Framework]: [Version] - [Purpose]

### Data Layer
- [Database]: [Version] - [Schema, migrations, ORM]
- [Cache]: [Version] - [Usage patterns]
- [Storage]: [Type] - [Purpose]

### API & Communication
- [API Type]: [Technology] - [Endpoints, schema location]
- [Protocol]: [Implementation] - [Usage]

### Infrastructure & Deployment
- [IaC Tool]: [Details]
- [Container Orchestration]: [Configuration]
- [CI/CD]: [Pipeline details]

### Development Tools
- [Build Tool]: [Configuration]
- [Testing Frameworks]: [Unit, integration, e2e]
- [Code Quality]: [Linters, formatters]

### External Services
- [Service Name]: [Integration details, credentials location]

<!-- AUTO-MANAGED: c4-references-start -->
## C4 References

<!--
  This section is auto-managed by /sparkle:c4. Run /sparkle:c4 to populate or refresh.
  Until /sparkle:c4 has been run for the first time, this section is a placeholder.
  Do not hand-edit between the AUTO-MANAGED markers — edits will be overwritten.
-->

C4 architecture documentation has not been generated for this project yet.

After `/sparkle:c4` runs, this section will contain pointers to the Container-level diagram and per-container detail docs (the C4 model places technology details at the Container level). This file (`techContext.md`) will remain the canonical source for tech versions, component file paths, and development commands; the C4 docs reference but do not duplicate them.

<!-- AUTO-MANAGED: c4-references-end -->

## Recent Technology Changes

### [Date] - [Change Description]
- **What Changed**: [Brief description]
- **Reason**: [Why this technology was chosen]
- **Impact**: [What this affects]
- **Migration Notes**: [If applicable]

---

## Notes

- Keep this file updated during the BUILD phase when new technologies are introduced
- Document the "why" behind technology choices, not just the "what"
- Include version numbers and configuration locations for maintainability
- Update Component Structure section when adding new modules or services
- Update Development Commands section when commands change