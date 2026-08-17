# Engineering Standards

## Guiding Principles

- Keep it to one file plus one test file. This fixture's value is being
  small and fast to build, not being realistic.
- TDD: a change to `hello.py` needs a failing test in `test_hello.py` first.

## Code Organization Patterns

### Source Language & Default Extensions
Python, `.py`.

### File Extension by Directory / Role
Everything lives at the repo root — no subdirectories.

### Module Structure
Single module, `hello.py`.

## Testing Patterns

### Test Organization
`test_hello.py`, flat, alongside `hello.py`.

### Test Grouping
One test function per behavior.

### Test Framework & Style
pytest, plain `assert` statements.

### Test Scope Preferences
Unit tests only — there is nothing to integration-test.

## Test Execution Strategy

### Test Commands

#### Unit Tests
```bash
pytest
```

#### Integration Tests
N/A.

#### Full Suite (run once at each phase boundary)
```bash
pytest
```

### Test Running Strategy
Run the full suite — it takes well under a second.

### Test Discovery
Default pytest discovery (`test_*.py`).

### Test Isolation
No shared state; each test is independent.

### Environment Variables for Testing
None required.

## Notes

This file intentionally stays short. If it grows, the fixture has stopped
being "hello world."
