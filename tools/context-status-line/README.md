# Context Status Line for Claude Code

A status line for Claude Code that keeps what you need to pace a session on screen:

```
sparkle (feat/batch-4) | Opus 5.5 (high) | 42% ctx | session: 31% (at 3:45 PM) | weekly: 20% (+9%)
```

Claude Code passes the status line command the session's data as JSON on stdin
([status line docs](https://code.claude.com/docs/en/statusline)), so the helper only prints what
it is given, plus the folder's git branch. Each open session gets its own line, because each
session runs its own status line command.

---

## Requirements

| Tool      | Why                                              |
|-----------|--------------------------------------------------|
| `sh` or `bash` | Runs the helper                             |
| `jq`      | Reads the JSON Claude Code sends on stdin        |
| `git`     | Optional: the branch after the folder name       |

**Linux and macOS** need nothing beyond the tools above. **Windows:** with Git for Windows, point the
command at Git Bash's `bash` and the script's full path, for example
`"command": "bash C:/Users/<you>/.claude/status-helper.sh"`; this is how it runs on the machine it
was written on. The installer writes the `~/.claude/status-helper.sh` form, so on Windows edit the
command after installing, or run the installer under WSL.

-----------|--------------------------------------------------|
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
stdin. The helper reads these fields with `jq` and joins the ones present with ` | `:

| Field                                         | Shown as                         |
|-----------------------------------------------|----------------------------------|
| `workspace.current_dir` (or `cwd`)            | `sparkle (feat/batch-4)`: the folder, and its git branch |
| `model.display_name`, `effort.level`          | `Opus 5.5 (high)`                |
| `context_window.used_percentage`              | `42% ctx`: green, amber from 70%, red from 90% |
| `rate_limits.five_hour.used_percentage` and `resets_at` | `session: 31% (at 3:45 PM)`: the reset's clock time when it is under 5 hours away, else a duration like `(2h 11m)` |
| `rate_limits.seven_day.used_percentage` and `resets_at` | `weekly: 20% (+9%)`: the pace against an even 1/7 a day, credited as each day ends. `+` (green) is under budget, `-` (red) over, `0%` (blue) on budget |

A field that is missing leaves its segment out. Claude Code sends `rate_limits` only to claude.ai
Pro, Max and Ultra subscribers (or behind a gateway that sets a spend limit), and only after the
session's first response; `used_percentage` can be null early in a session
([status line docs](https://code.claude.com/docs/en/statusline), "Available data"). It runs only small shell tools (`jq`, `git`, `date`, `sed`, `awk`), reads no session files and
keeps no cache.

----------------------------------------|-----------------|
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

**Still empty after a restart.** The helper got no JSON on stdin, or `jq` is not on the `PATH`
of the shell Claude Code uses. Check with `jq --version` in that shell.

**No `session:` or `weekly:` segment.** Claude Code sends rate limits only on a Pro, Max or
Ultra plan, and only after the session's first response.
