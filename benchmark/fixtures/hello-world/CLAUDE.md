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

This fixture has one feature, `hello-world-greeting`, with Scout's graph already approved in
`.sparkle/roadmap/hello-world-greeting.md`. Its one task, `hello-world-greeting-arg`, keeps every
step, `spec` included, and asks for two phases, so the harness drives `/sparkle:spec
hello-world-greeting-arg`, then `/sparkle:build` once per phase, `/sparkle:verify` and
`/sparkle:close`. It stays small on purpose: anything bigger (several tasks, a UI) belongs in a
different, heavier fixture, not here.

### Commands

Standard Sparkle commands apply: `/sparkle:build`, `/sparkle:verify`,
`/sparkle:close`, `/sparkle:doctor`. See the Sparkle plugin's own
`CLAUDE.md` for the full command/agent roster.
