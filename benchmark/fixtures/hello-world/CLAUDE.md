# CLAUDE.md

This project uses the Sparkle plugin for structured, TDD-enforced development.

## Memory

Project context lives in `.sparkle/`:
- `profile.md` — what this is and why (a benchmark-harness fixture, not a real product), its layout, testing and commands
- `sparkle-config.md` — git/branching keys, team roster

### Git Rules (v2)

`main` is protected. Sparkle never commits to it directly — all memory and
code changes reach it via PR. See `.sparkle/sparkle-config.md`.

### Workflow

This fixture only ever runs requests that Scout splits into one task that drops `spec`
(`/sparkle:build "<request>"`) — it exists to stay small, so anything needing `/sparkle:spec`
belongs in a different, heavier fixture, not here.

### Commands

Standard Sparkle commands apply: `/sparkle:build`, `/sparkle:verify`,
`/sparkle:close`, `/sparkle:doctor`. See the Sparkle plugin's own
`CLAUDE.md` for the full command/agent roster.
