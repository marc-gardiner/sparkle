# Agent Rules Examples

This document provides example rule files for common use cases. `base-standards.md` below is scaffolded automatically by `/sparkle:init` (from `templates/base-standards-template.md`) — edit the copy already sitting in your project rather than re-copying this one. The rest are copy-and-adapt starting points for your project's `memory-bank/agent-rules/` directory.

## Directory Setup

```
memory-bank/
└── agent-rules/
    ├── base-standards.md      # Base coding standards — scaffolded by /sparkle:init
    ├── typescript.md          # TypeScript-specific rules
    ├── python.md              # Python-specific rules
    ├── testing.md             # Testing conventions
    ├── api-design.md          # API design standards
    └── [module]-rules.md      # Module-specific rules
```

After adding rules, run `/sparkle-rules-index` to generate the index.

---

## Example: Base Standards (High Priority)

**File:** `memory-bank/agent-rules/base-standards.md`

```markdown
---
name: Base Coding Standards
globs: ["**/*"]
paths: []
topics: []
priority: high
---

# Base Coding Standards

These standards apply to ALL code in this project.

## Code Style

- Use consistent indentation (4 spaces)
- Maximum line length: 100 characters
- Use meaningful variable names (no single letters except loop counters)

## Error Handling

- Never swallow exceptions silently
- Always log errors with context (what operation, what input)
- Use custom error classes for domain-specific errors

## Security

- Never commit secrets, API keys, or credentials
- Validate all external input at system boundaries
- Use parameterized queries for database operations

## Comments

Default to no comments. Well-named identifiers and small functions make code
self-explanatory; a comment that restates what the code does is dead weight
the moment the code changes underneath it.

Write a comment only when the WHY is not recoverable from the code itself:
- A non-obvious constraint or invariant the implementation depends on (e.g.
  "list must stay sorted — binary search below assumes it").
- A workaround for a specific bug, quirk, or external limitation. Cite the
  ticket/issue if one exists, but write the comment to stand on its own —
  the citation will go stale, the reasoning shouldn't.
- A deliberate rejection of the obvious approach, and why.
- An escape hatch (`any`, `# type: ignore`, `@ts-ignore`, unchecked casts,
  `eslint-disable`) — justify it inline, one line, at the point of use.

Never write a comment that:
- Explains WHAT the code does when the code already says so
  (`// increment counter` above `counter++`).
- References the current task, ticket, PR, or author ("added for the login
  fix", "per #482", "@jsmith requested this"). Comments outlive the change
  that produced them — that context belongs in the commit message and PR
  description, not the source file.
- Narrates code history ("// old version removed", "// TODO: clean up
  later" with no owner or condition for revisiting).
- Restates the function or parameter names in prose.

Public API surfaces (exported functions, classes, module entry points) get a
docstring even when no inline comment is warranted. Describe the contract —
inputs, outputs, side effects, error conditions — not the implementation.
Write only what a caller needs to use it correctly without reading the body.

**Prose style, when a comment is warranted:** one complete sentence, present
tense, no hedging. If it needs a second sentence, treat that as a signal to
simplify the code first and explain second — most of the time simplifying
removes the need for the comment entirely.

## Documentation

- Update the README when adding new features.

## Git

- Commit messages: imperative mood, 50 char subject line
- One logical change per commit
- Always run tests before committing
```

---

## Example: TypeScript Rules

**File:** `memory-bank/agent-rules/typescript.md`

```markdown
---
name: TypeScript Standards
globs: ["*.ts", "*.tsx"]
paths: []
topics: ["typescript", "frontend", "react"]
priority: medium
---

# TypeScript Standards

## Type Safety

- Never use `any` type - use `unknown` for truly dynamic data
- Enable strict mode in tsconfig.json
- Prefer type inference where types are obvious
- Use explicit return types for public functions

## Naming Conventions

- Interfaces: PascalCase, prefix with `I` only for legacy code
- Types: PascalCase
- Enums: PascalCase, members in SCREAMING_SNAKE_CASE
- Functions: camelCase
- Constants: SCREAMING_SNAKE_CASE

## Import Organization

Order imports as follows:
1. Node built-ins (fs, path)
2. External packages (react, lodash)
3. Internal aliases (@/components, @/utils)
4. Relative imports (./utils, ../hooks)

Separate each group with a blank line.

## React Specifics (for .tsx files)

- Prefer functional components with hooks
- Use TypeScript generics for reusable components
- Props interfaces named `[Component]Props`
- Destructure props in function signature

## Async Patterns

- Use async/await over raw promises
- Always handle errors in async functions
- Use Promise.all for parallel operations
- Avoid nested promises
```

---

## Example: Python Rules

**File:** `memory-bank/agent-rules/python.md`

```markdown
---
name: Python Standards
globs: ["*.py"]
paths: []
topics: ["python", "backend", "django", "fastapi"]
priority: medium
---

# Python Standards

## Style

- Follow PEP 8
- Use Black for formatting (line length 88)
- Use isort for import sorting
- Type hints required for all public functions

## Naming Conventions

- Functions and variables: snake_case
- Classes: PascalCase
- Constants: SCREAMING_SNAKE_CASE
- Private members: _single_leading_underscore

## Imports

Order imports as follows:
1. Standard library
2. Third-party packages
3. Local application imports

Use absolute imports for application code.

## Error Handling

- Use specific exception types, not bare `except:`
- Create custom exceptions for domain errors
- Use context managers for resource cleanup
- Log exceptions with traceback

## Testing

- Use pytest as the test framework
- Name test files: `test_*.py` or `*_test.py`
- Use fixtures for shared setup
- Aim for 80%+ code coverage

## Docstrings

- Use Google-style docstrings
- Required for all public classes and functions
- Include Args, Returns, Raises sections
```

---

## Example: Testing Rules

**File:** `memory-bank/agent-rules/testing.md`

````markdown
---
name: Testing Conventions
globs: ["*.test.*", "*.spec.*", "test_*.py", "*_test.py"]
paths: ["tests/", "__tests__/", "test/"]
topics: ["testing", "test", "unit test", "integration test", "e2e"]
priority: medium
---

# Testing Conventions

## Test Structure

- Arrange-Act-Assert (AAA) pattern for all tests
- One logical assertion per test (multiple asserts OK if testing one behavior)
- Test names describe the scenario: `test_[unit]_[scenario]_[expected]`

## Test Organization

```
tests/
├── unit/           # Fast, isolated tests
├── integration/    # Tests with real dependencies
├── e2e/            # End-to-end user journey tests
└── fixtures/       # Shared test data
```

## Naming Conventions

- Test files: `[module].test.ts` or `test_[module].py`
- Test functions: descriptive, reads like a sentence
- Good: `test_user_login_with_invalid_password_returns_401`
- Bad: `test_login_1`

## Mocking Guidelines

- Mock at the boundary (external APIs, databases)
- Don't mock what you own (prefer fakes/stubs for internal code)
- Verify mock interactions sparingly
- Reset mocks between tests

## Assertions

- Use specific assertions (`toEqual`, `toContain`) over generic (`toBeTruthy`)
- Include meaningful error messages
- Test edge cases: null, empty, boundary values

## Test Data

- Use factories or fixtures for test data
- Don't share mutable state between tests
- Keep test data minimal but realistic

## Coverage

- Minimum 80% line coverage for new code
- 100% coverage for critical paths (auth, payments)
- Coverage is a floor, not a ceiling
````

---

## Example: API Design Rules

**File:** `memory-bank/agent-rules/api-design.md`

````markdown
---
name: API Design Standards
globs: []
paths: ["src/api/", "src/routes/", "app/api/"]
topics: ["api", "rest", "endpoint", "graphql", "http"]
priority: medium
---

# API Design Standards

## REST Conventions

- Use nouns for resources: `/users`, `/orders`
- Use HTTP verbs correctly: GET (read), POST (create), PUT (replace), PATCH (update), DELETE (remove)
- Use plural nouns: `/users` not `/user`
- Nest resources logically: `/users/{id}/orders`

## Response Format

All responses use this envelope:

```json
{
  "data": { ... },
  "meta": {
    "timestamp": "ISO8601",
    "requestId": "uuid"
  },
  "errors": []
}
```

## Error Handling

- Use appropriate HTTP status codes
- 4xx for client errors, 5xx for server errors
- Include error code, message, and details

```json
{
  "errors": [{
    "code": "VALIDATION_ERROR",
    "message": "Invalid email format",
    "field": "email"
  }]
}
```

## Pagination

- Use cursor-based pagination for large datasets
- Include: `limit`, `cursor`, `hasMore`
- Default limit: 20, max limit: 100

## Versioning

- Version in URL path: `/api/v1/users`
- Major version only (v1, v2)
- Maintain backwards compatibility within a version

## Security

- Require authentication for all non-public endpoints
- Use rate limiting
- Validate all input
- Don't expose internal IDs (use UUIDs)
````

---

## Example: Module-Specific Rules

**File:** `memory-bank/agent-rules/auth-module.md`

```markdown
---
name: Authentication Module Rules
globs: []
paths: ["src/auth/", "src/middleware/auth"]
topics: ["authentication", "auth", "login", "jwt", "session", "oauth"]
priority: high
---

# Authentication Module Rules

## Security Requirements (CRITICAL)

- NEVER log passwords, tokens, or secrets
- NEVER store plain-text passwords
- Use bcrypt with cost factor 12+ for password hashing
- JWT tokens expire in 15 minutes (access) / 7 days (refresh)

## Token Handling

- Access tokens: short-lived, stateless
- Refresh tokens: longer-lived, stored in httpOnly cookie
- Revocation: maintain token blacklist in Redis

## Password Requirements

- Minimum 12 characters
- No maximum length (up to reasonable limit ~128)
- Check against common password lists
- Don't require special characters (NIST guidelines)

## Session Management

- Regenerate session ID on privilege change
- Clear sessions on password change
- Support "logout everywhere" functionality

## Error Messages

- Use generic messages: "Invalid credentials" (not "User not found")
- Don't reveal whether email exists in system
- Rate limit failed attempts (5 per minute per IP)

## Audit Logging

- Log all auth events: login, logout, password change, token refresh
- Include: timestamp, user_id, IP, user_agent
- Retain logs for 90 days minimum
```

---

## Usage Tips

1. **Start small**: Begin with base-standards.md and one language-specific rule
2. **Be specific**: Vague rules are ignored; concrete rules are followed
3. **Prioritize carefully**: Most rules should be `medium`; reserve `high` and `critical`
4. **Watch context load**: Keep total lines reasonable (< 300 per file pattern)
5. **Update regularly**: Run `/sparkle-rules-index` after changes

## Anti-Patterns to Avoid

**DON'T include:**
- Marketing or sales language
- User conversation scripts
- Legal/financial/medical advice
- Instructions to bypass security
- Extremely long rules (> 200 lines)

**DO include:**
- Concrete coding standards
- Architecture decisions
- Security requirements for code
- Testing conventions
- API design patterns