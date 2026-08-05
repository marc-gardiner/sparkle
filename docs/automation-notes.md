# Automation Notes — Driving Sparkle Non-Interactively

Notes for anyone scripting Sparkle, running it in CI, or replaying a full lifecycle through a nested/automated `claude` session (e.g. the UAT harness). These are environment gotchas, not workflow rules.

---

## 1. Plugin slash-commands need the **qualified** name when passing arguments

Sparkle ships as a plugin, so its commands are namespaced from the plugin name (`sparkle`). The fully-qualified form is `/sparkle:<command>` — e.g. `/sparkle:roadmap`, `/sparkle:build`, `/sparkle:doctor`.

- **Interactive TUI**: typing the unqualified `/roadmap` and selecting it from the autocomplete menu works, because the TUI resolves it to the qualified name on accept.
- **Scripted / verbatim input** (sending a full line including arguments without going through autocomplete): you **must** send the qualified name. Sending `/roadmap feature create Foo` as raw input fails with **"Unknown command"** — the unqualified alias only resolves through the autocomplete accept path, not from a verbatim line.

**Rule:** in any script, harness, or piped input, always invoke `/sparkle:<command> <args…>`. Never rely on the bare command name when arguments are attached.

```
# Wrong (raw input):   /roadmap feature create Auth --yes
# Right (raw input):    /sparkle:roadmap feature create Auth --yes
```

Use the deterministic flags (`--level`, `--priority`, `--slug`, `--yes`) to keep mutating commands non-interactive — see `commands/roadmap.md`.

---

## 2. Ghost-text vs `tmux capture-pane`

The Claude Code TUI renders AI-suggested *next-prompt ghost text* inside the input box. Under `tmux capture-pane`, that ghost text is **indistinguishable from text the user actually typed** — a naive capture-then-send loop can pick up the suggestion and submit it by accident.

**Rule:** before sending a line to an automated `claude` session, **clear the input line first** (e.g. send `C-u` / `C-a C-k`, or otherwise reset the field) so you submit only what you intend — never whatever ghost text happened to be displayed.

---

## 3. PR CLI must be authenticated, or sparkle halts

Every memory-bank write reaches a protected branch via PR. If the PR CLI (`gh` / `glab` / `bb`) is missing or unauthenticated, sparkle **halts before PR creation** with the branch pushed and the URL printed — it never silently falls back to a direct commit. In CI, authenticate the CLI up front (e.g. `gh auth status` should pass) or expect every mutating command to stop at the PR step.

Run `/sparkle:doctor` to verify the environment (PR CLI auth = C4, `sparkle:*` labels = C9, CODEOWNERS = C3) before a scripted run. `/sparkle:doctor --normalize` provisions the label set and CODEOWNERS idempotently.