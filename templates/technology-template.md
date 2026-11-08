# Technology

This file documents the technology stack, infrastructure, external services, and the commands that build and check this project. It serves as a reference for understanding technical decisions and helps maintain consistency across development phases.

> Test commands do **not** live here — their single home is `.sparkle/standards.md` § Test
> Execution Strategy, alongside how tests are written (see `context/sparkle-manifest.md`). The
> one exception is § Coverage below, which runs only when the `diff-coverage` dimension is on.
> Component paths and languages live in `.sparkle/architecture.md` § Component Structure.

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
- [Code Quality]: [Linters, formatters]
<!-- Test frameworks live in standards.md § Testing Patterns, not here. -->

### External Services
- [Service Name]: [Integration details, credentials location]

## Development Commands

`/sparkle:build` Step 7 reads this section before falling back to discovering commands from
`package.json` / `pyproject.toml` / `Makefile`, so a command recorded here is the one that runs.
Leave a subsection at its placeholder and discovery owns the question.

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

### Latency
Read only when `.sparkle/quality.md` turns `latency` on (enforce or advise). `/sparkle:build`
Step 7 runs this one command, with a 300-second timeout, on a phase that touches an API, and
scores what it prints by Apdex (`scripts/latency-apdex.sh`; the target `T` is latency's
`standard:` in `quality.md`, e.g. `"Apdex T=300ms"`). The command starts the service, sends
its requests, stops the service, and prints one response time in milliseconds per line on
stdout; anything else goes to stderr. A line that is not a number, no lines, a non-zero exit or
the timeout is `not covered`, never a pass.
```bash
# One command; prints one response time in ms per line
[Your command, e.g., ./scripts/latency-sample.sh]
```

### Evals
Read only when `.sparkle/quality.md` turns `output-accuracy-evals` or `grounding` on (enforce or
advise). `/sparkle:build` Step 7 runs this one command, from the repo root with stdin closed and a
600-second timeout, on a phase that touches an LLM (`scripts/eval-run.sh`). It runs the project's
own eval suite, with any framework, against the model it chooses, so it needs the API key where
Step 7 and CI run. It prints one line per case on stdout, anything else on stderr:
`pass <case-id> [<tag>...]` or `fail <case-id> [<tag>...]`, with optional `<key>=<value>` fields
(`tokens=<n>`, a whole number, is the one Sparkle reads, for later). Tag a case `grounding` to
count it for `grounding` too (OWASP AI Testing Guide v1 AITG-APP-11: a question about something
the sources do not hold passes only on "not in the sources"). A line in another shape, a case id
twice, no lines, the timeout, or a non-zero exit with no lines is `not covered`, never a pass.
```bash
# One command; prints one pass|fail <case-id> [<tag>...] line per case
[Your command, e.g., python -m evals --sparkle-lines]
```

### Coverage
Read only when `.sparkle/quality.md` turns `diff-coverage` on (enforce or advise). `/sparkle:build`
Step 7 then runs this in place of the test command, so it must run the whole suite. It writes
an LCOV tracefile or a Cobertura XML report to the `Report:` path (from the repo root), which
`scripts/diff-coverage.sh` reads for the share of this phase's changed lines a test ran. A
failed run, or no report, is `not covered`, never a pass. Left at the placeholder, Step 7 runs
the plain test command and the reading is `not covered`.
```bash
# Run the whole suite with coverage, writing an LCOV or Cobertura XML report
[Your command, e.g., pytest --cov --cov-report=xml:coverage.xml, npx jest --coverage --coverageReporters=lcov]
```
Report: `[path, e.g., coverage.xml, coverage/lcov.info]`

### Running
`/sparkle:verify` reads this section to run the project the way a user would, when there is
no browser journey to walk. Record the command a user types, or the request they send, and
anything that must be running first. Leave it at the placeholder and verify looks for a
command in `package.json`, `pyproject.toml`, a `Makefile` or the main file, and says what it
found before it runs it.
```bash
# How a user starts or calls this project
[Your command, e.g., mytool --help, python -m myapp, npm start]

# For a server: start it, then a sample request
[e.g., npm start &  then  curl -s localhost:3000/health]
```

<!-- AUTO-MANAGED: c4-references-start -->
## C4 References

<!--
  This section is auto-managed by /sparkle:c4. Run /sparkle:c4 to populate or refresh.
  Until /sparkle:c4 has been run for the first time, this section is a placeholder.
  Do not hand-edit between the AUTO-MANAGED markers — edits will be overwritten.
-->

C4 architecture documentation has not been generated for this project yet.

After `/sparkle:c4` runs, this section will contain pointers to the Container-level diagram and per-container detail docs (the C4 model places technology details at the Container level). This file (`technology.md`) will remain the canonical source for tech versions and build/lint commands; the C4 docs reference but do not duplicate them.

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
- Update Development Commands when build, lint, or type-check commands change
