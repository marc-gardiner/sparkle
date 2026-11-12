#!/usr/bin/env bash
#
# Shell wrapper for Claude Code SessionEnd hook.
# Runs BOTH session-end consumers from the single hook-JSON stdin:
#   1. claude_transcript_to_md.py  — human-readable Markdown session log
#   2. claude_telemetry.py          — token/turn/latency telemetry (.untracked/agent-logs/telemetry.jsonl)
# Each is guarded so one failing never breaks the other or the hook chain.
#

set -uo pipefail

# Opt-in: session logs and telemetry are written only when SPARKLE_SESSION_LOGS=1
# (e.g. via "env" in settings.json). /sparkle:reflect reads these logs; nothing
# else does, so the default is to write nothing.
#
# Off means off at once, before stdin is read. Claude Code gives every SessionEnd hook one shared
# 1.5 second budget and cancels a hook still running at its end, discarding its output
# (https://code.claude.com/docs/en/hooks#sessionend), so a hook that does nothing must not wait for
# anything. It used to `cat` stdin first, which blocks until the writer closes the pipe, so a hook
# doing no work could still be cancelled while it waited.
if [ "${SPARKLE_SESSION_LOGS:-}" != "1" ]; then
    exit 0
fi

# Directory where this script (and its sibling Python scripts) live.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# The first interpreter that runs as Python 3. `command -v python3` alone picked the
# Windows Store alias, which prints "Python was not found" and exits 9009, so no log
# and no telemetry were ever written (bug hunt 2026-11-06, BUG-256; the same loop as
# scripts/closeout-usage.sh's BUG-204 fix). </dev/null: stdin is the hook payload,
# read once below.
PYTHON=""
for c in python3 python; do
    "$c" -c 'import sys; assert sys.version_info[0] == 3' </dev/null >/dev/null 2>&1 && { PYTHON=$c; break; }
done
if [ -z "$PYTHON" ]; then
    echo "ERROR: Python 3 not found (tried python3, python) — skipping session-end hooks" >&2
    exit 0   # never break the hook chain
fi

# The hook JSON arrives on stdin and can only be read once — capture it, then
# feed each consumer a copy.
INPUT="$(cat)"

printf '%s' "$INPUT" | "$PYTHON" "$SCRIPT_DIR/claude_transcript_to_md.py" || true
printf '%s' "$INPUT" | "$PYTHON" "$SCRIPT_DIR/claude_telemetry.py" || true

exit 0
