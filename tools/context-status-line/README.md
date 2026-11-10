# Always-On Context Status Line for Claude Code 2.x

A small helper that gives Claude Code 2.x sessions a persistent footer with
real context usage, the way 1.x had it built in:

```
Context: 18% | 35.5k/200k | Sonnet 4 🎯
```

The model name comes from `model` in `~/.claude/settings.json`, not from the
running session. Sonnet 4.6, Sonnet 4, Opus and Haiku ids get a short name
(`Sonnet 4.6`, `Sonnet 4`, `Opus`, `Haiku`); others are shown as written.

The status line refreshes about every 30 seconds and updates per-terminal —
each open Claude Code session gets its own reading, even when several are
running at once.

> **Why this exists.** Claude Code 1.x showed a live "Context: X% free"
> indicator under the prompt. 2.x removed it. This installer adds a
> `statusLine` command back so the information is always on screen.

---

## Requirements

| Tool      | Why                                              |
|-----------|--------------------------------------------------|
| `bash`    | Runs the helpers                                 |
| `jq`      | Reads `~/.claude/settings.json` and writes cache |
| `claude`  | Used to query real context via `--fork-session`  |

**Linux and macOS** are both fully supported with nothing beyond the tools
above — `/context` is parsed with POSIX `sed`, and temp paths honor `$TMPDIR`.

**Windows:** run this under **WSL**. Native Windows (cmd/PowerShell) is not
supported — these are bash scripts relying on `ps`, `find`, and `$TMPDIR`. Note
that even under WSL, per-terminal detection can be unreliable: the PIDs WSL's
`ps` reports may not match the Windows-host PIDs Claude Code writes into
`~/.claude/sessions/*.json`. If the indicator shows ⏱️ and never flips to 🎯,
that mismatch is the cause.

---

## Install

From a clone of this repo:

```bash
bash tools/context-status-line/install.sh
```

What it does:

1. Backs up `~/.claude/settings.json` to `settings.json.bak`. On a re-install it keeps
   the existing `.bak`, so it still holds your pre-install settings.
2. Copies `status-helper.sh` and `context-poller.sh` to `~/.claude/`.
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

Removes the two helper scripts, deletes `.statusLine` from `settings.json` only if it
points at `status-helper.sh` (a status line you set yourself is left in place), and
cleans up the `claude-ctx-*.json` caches, `claude-session-*` files and the poller lock
under `$TMPDIR` (default `/tmp`). `install.sh --help` prints the script's header;
an unknown argument exits 2 without installing.

---

## What the indicator means

| Glyph | Meaning                                            |
|-------|----------------------------------------------------|
| 🎯    | Fresh data from your session (under 45 s old)      |
| 📍    | Slightly stale data (under 90 s old), or a reading that did not come from your session |
| ⏱️    | Older than 90 s, or a time-based estimate (no cached reading yet or older than 5 min) |

You'll see ⏱️ for the first few seconds of a new session. Once the poller
finishes its first `/context` call, it flips to 🎯.

---

## How it works

1. **Per-terminal identity.** When Claude Code 2.x starts a session it writes
   `~/.claude/sessions/{PID}.json` keyed by the Claude process PID. The
   status helper walks up its own parent process tree (`$PPID`, then
   `ps -p $WALK -o ppid=`), matches the first PID it finds against those
   session files, and reads the `.sessionId` field. That's how each open
   terminal gets its own correct reading.

2. **Cheap reads, fresh data.** The status helper itself never calls the
   `claude` CLI. It reads a per-session cache at
   `$TMPDIR/claude-ctx-<SESSION_ID>.json` (`$TMPDIR` defaults to `/tmp`). If
   the cache is older than ~30 s and no poller holds the lock,
   it spawns `context-poller.sh` in the background. The poller calls
   `echo "/context" | claude --resume <SESSION_ID> --fork-session --print`,
   which forks a throwaway copy of the session to read context without
   touching the live one, then parses the `Tokens: …` line and writes the
   cache. If the fork returns nothing, it falls back to a plain `claude --print`
   and marks the reading `approximate`, which never shows 🎯.

3. **Cross-terminal safety.** A single `$TMPDIR/claude-context-poller.lock`
   prevents more than one poller running at a time. Each session has its
   own cache file, so opening five terminals does not cause five concurrent
   `claude` invocations. The status helper checks the lock age on every
   refresh and removes a lock older than 25 s before spawning a new poller, so a
   killed poller cannot freeze future updates.

4. **Self-cleanup.** Every poller pass deletes `claude-ctx-*` and
   `claude-context-*` files (under `$TMPDIR`) older than two hours, and
   `claude-session-*` files (the estimate's start time) older than 24 hours. Both
   the helper and the poller recover stale `claude-context-poller.lock` files.

---

## Hand-out to a class

The three things students need to know:

1. They must have `jq` and the `claude` CLI on `PATH`.
2. Run the installer once.
3. Restart Claude Code.

If they ever want to undo it, `bash install.sh --uninstall` puts everything
back. Their `~/.claude/settings.json.bak` is the safety net — restoring it
manually is always an option.

---

## Files

| File                  | Where it ends up                  | What it does                                     |
|-----------------------|-----------------------------------|--------------------------------------------------|
| `install.sh`          | runs once                         | Copies the scripts, merges settings.json, prints next-steps |
| `status-helper.sh`    | `~/.claude/status-helper.sh`      | Invoked by Claude Code on every status refresh   |
| `context-poller.sh`   | `~/.claude/context-poller.sh`     | Background refresher that updates the cache     |

---

## Troubleshooting

**Status line is empty.** Restart Claude Code after installing. The
`statusLine` field is only read at session start.

**Status line shows ⏱️ forever.** The poller never finished a real read.
Most common cause: `claude` is not on `PATH` for the non-interactive
subshell that the status line runs in. Test by hand:

```bash
SESSION_ID=$(ls -t ~/.claude/sessions/ | head -1 | sed 's/.json//')
bash ~/.claude/context-poller.sh "$SESSION_ID"
cat "${TMPDIR:-/tmp}/claude-ctx-$SESSION_ID.json"
```

If that succeeds, restart Claude Code and the indicator should switch to 🎯.

**Wrong terminal shows the other session's number.** Check that
`~/.claude/sessions/` contains one JSON file per running Claude Code
process. If you see stale entries, delete them — Claude Code rewrites
them on the next session start.
