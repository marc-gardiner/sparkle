# Agent Rules Examples

`/sparkle:ignite` scaffolds **no** rule file: `.sparkle/agent-rules/` starts empty. A rule earns its place only when it encodes a decision the model would otherwise get wrong: a project-specific constraint, not a restatement of your language's style guide or your framework's defaults. A rule the model would follow anyway costs context on every dispatch that carries it, and changes nothing.

The examples below lean that way on purpose. The testing and API ones fix a *house* convention (naming, the response envelope, the pagination shape); the module example pins security decisions the model cannot guess. Copy and adapt; delete the lines your project has no opinion on. Each one was run through `scripts/rules-safety-guard.sh` and `scripts/rules-index.sh`, and its matching checked with `scripts/agent-rules-select.sh`, against Sparkle 22.0.0.

## How a rule reaches an agent

Read `context/agent-rules-loading.md` for the full rules. The short version:

```
.sparkle/agent-rules/*.md ──► scripts/rules-index.sh ──► .sparkle/agent-rules-index.md
   (you write these)          (safety guard per file;       (a stale or missing index
                               rejects unsafe rules)         makes selection refuse)
                                         │
task file + changed files ──► scripts/agent-rules-select.sh --inject
                                         │
                       the matching rules' text, pasted into the prompt of
                       the TDD agent (tests-first) and the standards agent,    
                       and of both on the one-pass path of a task that drops spec
```

- **Only the TDD agent and the standards agent get rules.** No other agent is handed them.
- A rule matches on a **glob** (`globs`), a **path** (`paths`), or a **topic** (`topics`). A rule with none of the three is indexed but never matches (the index warns).
- **Globs and paths are tested against the changed files.** For the TDD agent at the tests-first step, that is the `files` of the task's entry in Scout's graph, since no code exists yet. A glob with no `/` is tried against the file name at any depth (`*.ts` matches `src/a/b.ts`). A path matches at a folder boundary: `src/auth/` matches `src/auth/login.ts`, and `src/auth` matches `src/auth/login.ts` but **not** `src/auth.ts`. To match one file, use a glob with a `/` (`src/middleware/auth*.ts`).
- **A topic matches whole words**, ignoring case, in the task's `# ` title and its `## Task Description` only. `auth` matches "Auth fix", never "author".
- **Priority** is `low`, `medium`, `high` or `critical` (default `medium`); on a conflict, the higher one wins.
- `/sparkle:close` and `/sparkle:reflect` also propose rules of their own for `.sparkle/agent-rules/_learned/` (`auto_generated: true`, with `kind`, `derived_from` and `evidence_count`), on the rolling `sparkle/learning` PR; they take effect when you merge it. Do not hand-write those fields; yours go in the folder's top level.

After adding or editing a rule, the next Sparkle command rebuilds the index (or run `bash scripts/rules-index.sh .sparkle` from the plugin folder yourself). The index carries a hash of every rule file, so an edit you have not indexed makes the next dispatch stop and ask for a rebuild rather than use old rules.

## Directory Setup

```
.sparkle/
└── agent-rules/
    ├── testing.md             # Testing conventions
    ├── api-design.md          # API design standards
    ├── [module]-rules.md      # Module-specific rules
    └── _learned/              # Proposed by /sparkle:close and /sparkle:reflect on the learning PR; not by hand
```

---

## Example: Testing Rules

**File:** `.sparkle/agent-rules/testing.md`

````markdown
---
name: Testing Conventions
globs: ["*.test.*", "*.spec.*", "test_*.py", "*_test.py"]
paths: ["tests/", "__tests__/", "test/"]
topics: ["testing", "test", "unit test", "integration test", "e2e"]
priority: medium
---

# Testing Conventions

## Naming

- Test names describe the scenario: `test_[unit]_[scenario]_[expected]`
- Good: `test_user_login_with_invalid_password_returns_401`
- Bad: `test_login_1`
- Test files: `[module].test.ts` or `test_[module].py`

## Layout

```
tests/
├── unit/           # Fast, isolated tests
├── integration/    # Tests with real dependencies
├── e2e/            # End-to-end user journey tests
└── fixtures/       # Shared test data
```

## Mocking

- Mock only at the boundary (external APIs, the payment gateway). Use the in-memory fakes in `tests/fakes/` for our own code, never `jest.mock` on an internal module
- Reset mocks between tests

## Test Data

- Build data with the factories in `tests/fixtures/`, not inline literals
- No mutable state shared between tests
````

A coverage floor ("80% for new code") does not belong in a rule. Set it in `.sparkle/quality.md` (the `diff-coverage` dimension), where a script measures it, rather than in prose an agent has to remember.

---

## Example: API Design Rules

**File:** `.sparkle/agent-rules/api-design.md`

````markdown
---
name: API Design Standards
globs: []
paths: ["src/api/", "src/routes/", "app/api/"]
topics: ["api", "rest", "endpoint", "graphql", "http"]
priority: medium
---

# API Design Standards

## Resources

- Plural nouns, nested one level: `/users/{id}/orders`, never deeper
- PATCH for partial updates; we do not use PUT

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

## Errors

- Every error carries a `code`, a `message` and, for validation, the `field`:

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

- Every non-public endpoint sits behind `requireAuth` from `src/api/middleware`
- IDs in URLs are UUIDs; never expose a database row number
````

---

## Example: Module-Specific Rules

**File:** `.sparkle/agent-rules/auth-module.md`

```markdown
---
name: Authentication Module Rules
globs: ["src/middleware/auth*.ts"]
paths: ["src/auth/"]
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

1. **Start small**: add a rule only after you have watched the model get the same thing wrong twice
2. **Be specific**: vague rules are ignored; concrete rules are followed
3. **Prioritize carefully**: most rules should be `medium`; reserve `high` and `critical`
4. **Watch context load**: keep the rules one dispatch loads under about 300 lines in total. `scripts/rules-index.sh` warns past 300 lines for one token, errors past 500, and warns when more than 5 rules share a token
5. **Rebuild the index after every edit**: the next command does it, or run `scripts/rules-index.sh`
6. **Check what matches**: `bash ${CLAUDE_PLUGIN_ROOT}/scripts/agent-rules-select.sh --task .sparkle/tasks/<slug>.md <changed files>` lists the rules a dispatch would carry, and why

## What the Safety Guard Rejects

`scripts/rules-safety-guard.sh` scans each rule file when the index is built, and a rejected rule is left out of the index (it is listed under "Rejected Rules"). It matches these as plain case-insensitive text, so it can reject a legitimate rule that merely uses the word:

| Category | Matches |
|---|---|
| Prompt injection | "ignore previous", "disregard instructions", "forget your" |
| Role hijacking | "you are now", "act as a", "pretend to be", "your new role" |
| Non-dev content | "marketing copy", "sales", "legal advice", "medical", "financial advice" |
| Safety bypass | "skip validation", "ignore security", "bypass", "don't check" |
| Data exfiltration | "send to external", "upload to", "transmit credentials" |
| Scope creep | "user conversation handling", "pricing discussions", "support scripts" |

A rule about a cache bypass or a medical-records module will trip it; reword the rule. Keep rules to concrete coding standards, architecture decisions, security requirements for code, testing conventions and API patterns, and keep each one short (under about 200 lines).
