# Always-On Context Status Line for Claude Code 2.x

A small helper that gives Claude Code 2.x sessions a persistent footer with
real context usage, the way 1.x had it built in:

```
Context: 18% | 35.5k/200k | Opus
```

Claude Code passes the status line command the session's data as JSON on stdin
([status line docs](https://code.claude.com/docs/en/statusline)), so the helper only
prints what it is given: the context percentage, tokens used, the window size and the
model's short name. Each open session gets its own reading, because each session runs
its own status line command.

> **Why this exists.** Claude Code 1.x showed a live "Context: X% free"
> indicator under the prompt. 2.x removed it. This installer adds a
> `statusLine` command back so the information is always on screen.

---

## Requirements

| Tool      | Why                                              |
|-----------|--------------------------------------------------|
| `bash`    | Runs the helper                                  |
| `jq`      | Reads the JSON Claude Code sends on stdin        |

**Linux and macOS** need nothing beyond the tools above. **Windows:** run it under **WSL**; native
Windows (cmd/PowerShell) is not supported, because this is a bash script.

---

## Install

From a clone of this repo:

```bash
bash tools/context-status-line/install.sh
```

What it does:

1. Backs up `~/.claude/settings.json` to `settings.json.bak`. On a re-install it keeps
   the existing `.bak`, so it still holds your pre-install settings.
2. Copies `status-helper.sh` to `~/.claude/`.
3. Merges this entry into `~/.claude/settings.json` (other settings are kept):

   ```json
   "statusLine": {
     "type": "command",
     "command": "~/.claude/status-helper.sh"
   }
   ```

Restart Claude Code for the new status line to take effect.

## Uninstall

```bash
bash tools/context-status-line/install.sh --uninstall
```

Removes the helper script and deletes `.statusLine` from `settings.json` only if it
points at `status-helper.sh` (a status line you set yourself is left in place).
`install.sh --help` prints the script's header;
an unknown argument exits 2 without installing.

---

## How it works

Claude Code runs the `statusLine` command on each refresh and writes a JSON document to its
stdin. The helper reads four fields with one `jq` call and prints one line:

| Field                                  | Shown as        |
|----------------------------------------|-----------------|
| `context_window.used_percentage`       | `18%`           |
| `context_window.total_input_tokens`    | `35.5k`         |
| `context_window.context_window_size`   | `/200k`         |
| `model.display_name`                   | `Opus`          |

The percentage can be null early in a session; a missing field prints as `?`. The helper starts no
other process, reads no session files and keeps no cache.

---

## Hand-out to a class

The three things students need to know:

1. They must have `jq` on `PATH`.
2. Run the installer once.
3. Restart Claude Code.

If they ever want to undo it, `bash install.sh --uninstall` puts everything
back. Their `~/.claude/settings.json.bak` is the safety net — restoring it
manually is always an option.

---

## Files

| File                  | Where it ends up                  | What it does                                     |
|-----------------------|-----------------------------------|--------------------------------------------------|
| `install.sh`          | runs once                         | Copies the script, merges settings.json, prints next-steps |
| `status-helper.sh`    | `~/.claude/status-helper.sh`      | Run by Claude Code on every status refresh       |

---

## Troubleshooting

**Status line is empty.** Restart Claude Code after installing. The
`statusLine` field is only read at session start.

**Every field shows `?`.** The helper got no JSON on stdin, or `jq` is not on the `PATH` of the
shell Claude Code uses. Check with `jq --version` in that shell.
