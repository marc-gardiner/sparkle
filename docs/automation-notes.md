# Automation Notes — Driving Sparkle Non-Interactively

Notes for anyone scripting Sparkle, running it in CI, or replaying a full lifecycle through a nested or automated `claude` session (the benchmark harness does this). These are environment gotchas, not workflow rules. Other docs cite sections 1 and 3 by number, so the numbering stays.

---

## 1. Use the qualified command name

Sparkle ships as a plugin, so Claude Code namespaces its commands with the plugin name: a command file `commands/roadmap.md` in the `sparkle` plugin is `/sparkle:roadmap` ([Claude Code: plugin commands](https://code.claude.com/docs/en/plugins/components#commands)).

**Rule:** in any script, harness or piped input, always send `/sparkle:<command> <args…>`. Do not rely on the bare command name.

```
# Wrong:  /roadmap feature create Auth --yes
# Right:  /sparkle:roadmap feature create Auth --yes
```

In headless mode (`claude -p`), a user-invoked command works when you put `/<name>` in the prompt string; Claude Code expands it before it runs ([Claude Code: run programmatically](https://code.claude.com/docs/en/headless#create-a-commit), the note on command support in `-p` mode). A plugin is only loaded if it is installed, or passed with `--plugin-dir`, and `--bare` skips installed plugins (same page, "Start faster with bare mode"). So in CI, either install Sparkle first or pass `--plugin-dir`, and leave `--bare` off.

Use each command's flags to keep a mutating command from stopping to ask. `/sparkle:roadmap feature create` takes `--slug`, `--priority` and `--yes` (see `commands/roadmap.md`). `--yes` accepts the inferred defaults; it does **not** skip Scout's approval of a task graph, because a graph is never approved by a flag.

---

## 2. Ghost text vs `tmux capture-pane`

When a session opens, Claude Code shows a grayed-out suggestion in the prompt box, and later shows a suggested next prompt there ([Claude Code: prompt suggestions](https://code.claude.com/docs/en/interactive-mode#prompt-suggestions)). `tmux capture-pane -p` prints the pane as plain text, and only includes text and background attributes when you pass `-e` ([tmux manual, `capture-pane`](https://man.openbsd.org/tmux.1)). Without `-e`, the gray suggestion reads exactly like text a person typed, so a script that reads the pane to see what is in the input box can be fooled by it.

**Rule:** before sending a line to an automated `claude` session, clear the input line first, so what you submit is only what you meant to. `Ctrl+U` deletes from the cursor to the start of the line, and `Ctrl+K` deletes to the end ([Claude Code: keyboard shortcuts](https://code.claude.com/docs/en/interactive-mode#keyboard-shortcuts)); send both, or capture with `-e` and check for the gray styling.

Better still, avoid the problem: the benchmark harness runs `claude -p` headless, with no input box at all (`benchmark/README.md`).

---

## 3. PR CLI must be authenticated, or Sparkle halts

Every Sparkle write reaches a protected branch via PR. If the PR CLI (`gh`) is missing or not signed in, Sparkle **halts before PR creation**, with the branch pushed and the URL printed. It never silently falls back to a direct commit. In CI, authenticate the CLI up front (`gh auth status` should pass), or expect every mutating command to stop at the PR step.

Run `/sparkle:doctor` before a scripted run. It checks PR CLI sign-in (C4), the `sparkle:*` labels (C9) and CODEOWNERS (C3). `/sparkle:doctor --normalize` creates the label set and, for a repo with more than one contributor, offers the CODEOWNERS starter; it can be re-run safely.
