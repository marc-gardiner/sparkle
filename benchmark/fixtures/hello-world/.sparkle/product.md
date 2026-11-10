# Product Brief

## Project Foundation

`hello-world` is a fixture project: a one-function greeting CLI, used only to
drive Sparkle's own build harness (`benchmark/`) end to end. It has no real
users. Anything not needed to exercise plan → build → archive mechanics is
deliberately left thin below.

## Product Overview

A CLI that prints `Hello, <name>!` for an optional name argument, defaulting
to `Hello, World!`.

## Key Functionality

- Print a default greeting with no arguments.
- Print a named greeting given one argument.

## Markets Serviced

N/A — fixture project, not a real product.

## Competitive Landscape

N/A.

## Key Personas

### Primary Users
The Sparkle benchmark harness (`benchmark/harness.py`), driving real
`/sparkle:*` commands against this project non-interactively.

### Secondary Users
A Sparkle maintainer running `scripts/hello-world-check.sh` locally before a
PR against the Sparkle repo.

### Administrators/Operators
N/A.

## User Flows

1. Harness stages a clean copy of this fixture.
2. Harness issues `/sparkle:build`, `/sparkle:verify`, `/sparkle:close`.
3. Harness/smoke-check asserts each reached its expected terminal state.

## Success Metrics & KPIs

### Business Metrics
N/A.

### Product Metrics
N/A.

### Technical Metrics
- Task lifecycle completes without a HALT.
- `pytest` passes after each build.

## Non-Functional Requirements

### Performance
Not a concern — the whole point is that this project is small and cheap to
build repeatedly.

### Scalability
N/A — single-file fixture.

### Security
N/A — no user input beyond a CLI arg, no network, no secrets.

### Availability & Reliability
N/A.

### Data & Privacy
No data is collected or stored.

### Accessibility
N/A — CLI only.

### Internationalization (i18n)
N/A.

### Browser/Platform Support
Any Python 3.9+ runtime.

## Integration Points

### External Systems
None.

### APIs Consumed
None.

### APIs Provided
None.

### Data Sources
None.

## Constraints & Assumptions

### Business Constraints
None.

### Technical Constraints
Must stay small — new features that grow this fixture beyond one task that drops `spec`
defeat its purpose (cheap, fast, repeatable runs).

### Assumptions
Sparkle is being driven non-interactively via `claude -p` per
`docs/automation-notes.md`.

## Risks

Fixture drift: if this file's content grows to look like a real product
brief, benchmark runs stop being cheap. Keep additions minimal.

## Open Questions

None.

## Document History

- Created alongside `benchmark/` (ROADMAP.md Phase 14) as the pinned base
  commit for the Hello World fixture.

## Last Refreshed

See git history of this file — it should rarely change.
