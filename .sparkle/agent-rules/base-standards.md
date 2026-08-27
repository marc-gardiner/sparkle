---
name: Base Coding Standards
globs: ["**/*"]
paths: []
topics: []
priority: high
---

# Base Coding Standards

These standards apply to ALL code in this project. Edit freely — this file is
yours after `/sparkle:init` scaffolds it; Sparkle never overwrites it on a
re-run.

## Code Style

- Use consistent indentation (4 spaces)
- Maximum line length: 100 characters
- Use meaningful variable names (no single letters except loop counters)

## Error Handling

- Handle every exception explicitly — log it with context or re-raise it; never let one disappear silently
- Always log errors with context (what operation, what input)
- Use custom error classes for domain-specific errors

## Security

- Store secrets, API keys, and credentials in environment variables or a secrets manager — never commit them to the repository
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
