# Environment & Configuration Management

Single source of truth for 12-Factor App environment handling across all agents.

## The Core Rule

```
┌─────────────────────────────────────────────────────────────────┐
│ Do not overwrite .env files                                      │
│                                                                   │
│ The .env file contains developer credentials, API keys, and      │
│ local configuration that no agent modifies or replaces.          │
│                                                                   │
│ Overwriting .env = destroying working credentials = blocking     │
│ developer workflow.                                              │
└─────────────────────────────────────────────────────────────────┘
```

### Forbidden Actions

```
❌ Do not:
- cp .env.example .env           # Overwrites developer credentials
- echo "..." > .env              # Destroys existing config
- Modify .env directly           # Contains secrets not in git
- Delete .env                    # Loses local configuration
- Commit .env to git             # Exposes secrets
```

### Required Actions

```
✅ Do:
- Use .env.test or .env.local.test for test configuration
- Use environment variables in test commands (inline)
- Check if .env exists before any env file operations
- Document required variables in .env.example (committed)
- Back up .env before any environment changes
```

## Environment File Hierarchy

```
.env.example     → Template with placeholder values (COMMITTED to git)
.env             → Developer's local config (not committed, not overwritten)
.env.test        → Test-specific overrides (optional, gitignored)
.env.local       → Local overrides (optional, gitignored)
.env.development → Development defaults (optional)
.env.production  → Production template (no real secrets)
```

## Test Environment Setup

### Correct Patterns

**Option 1: Inline Environment Variables (Preferred)**
```bash
# Set test-specific vars inline, inherits .env for the rest
DATABASE_URL="postgresql://test:test@localhost:5432/test_db" npm test

# Multiple overrides
NODE_ENV=test LOG_LEVEL=error API_URL=http://localhost:3001 npm test
```

**Option 2: Dedicated Test Environment File**
```bash
# Create .env.test (NOT .env)
cp .env.example .env.test
# Edit .env.test with test-specific values

# Run tests with test env
NODE_ENV=test dotenv -e .env.test npm test
# Or configure test framework to load .env.test
```

**Option 3: Test Framework Configuration**
```javascript
// jest.config.js or vitest.config.ts
export default {
  setupFiles: ['dotenv/config'],  // Loads .env
  setupFilesAfterEnv: ['./test/setup.ts'],
};

// test/setup.ts - Override specific values for tests
process.env.DATABASE_URL = process.env.TEST_DATABASE_URL || 'postgresql://test@localhost/test';
process.env.LOG_LEVEL = 'error';
```

### Incorrect Patterns

```bash
# ❌ WRONG - Destroys developer's .env
cp .env.example .env

# ❌ WRONG - Overwrites .env
cat > .env << EOF
DATABASE_URL=test
EOF

# ❌ WRONG - Modifies .env in place
sed -i 's/prod/test/' .env
```

## When Tests Need Different Config

If tests require different configuration from development:

1. **Check for existing test config:**
   ```bash
   # Look for existing patterns
   ls -la .env* 2>/dev/null
   cat package.json | grep -A5 '"test"'
   ```

2. **Use the project's existing pattern.** If the project already has:
   - `.env.test` → Use it
   - `test:` script with inline vars → Follow that pattern
   - `jest.setup.js` with env overrides → Add there

3. **If no pattern exists, create .env.test:**
   ```bash
   # Safe: creates new file, doesn't touch .env
   cp .env.example .env.test
   # Then edit .env.test with test values
   ```

4. **For CI/CD, use environment variables directly:**
   ```yaml
   # GitHub Actions example
   env:
     DATABASE_URL: ${{ secrets.TEST_DATABASE_URL }}
     NODE_ENV: test
   ```

## Agent-Specific Guidance

### TDD Agent
- Do not modify .env to make tests pass, including in the fix loop: it holds the developer's real credentials
- Use inline environment variables for test commands
- If tests need specific config, create .env.test (not .env)
- Check `package.json` scripts for existing test env patterns
- Read config from environment variables with sensible defaults
- Document required variables in .env.example
- Never hardcode environment-specific values
- Validate required config at startup (fail fast)

### Standards Agent
- Flag any code that modifies .env files
- Verify config is externalized (no hardcoded URLs, keys, etc.)
- Check that .env.example documents all required variables
- Ensure secrets are not logged or committed

## Quick Reference

| Scenario | Correct Approach |
|----------|------------------|
| Tests need different DB | `DATABASE_URL=... npm test` (inline) |
| Tests need many overrides | Create `.env.test`, load it explicitly |
| New env var needed | Add to `.env.example` with placeholder |
| Check if env is configured | `process.env.VAR ?? 'default'` |
| Validate required config | Fail fast at startup if missing |
| CI/CD environment | Use platform's secret management |
