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
if [ "${SPARKLE_SESSION_LOGS:-}" != "1" ]; then
    cat >/dev/null
    exit 0
fi

# Directory where this script (and its sibling Python scripts) live.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Find a Python 3 interpreter.
if command -v python3 &> /dev/null; then
    PYTHON=python3
elif command -v python &> /dev/null && python --version 2>&1 | grep -q "Python 3"; then
    PYTHON=python
else
    echo "ERROR: Python 3 not found — skipping session-end hooks" >&2
    exit 0   # never break the hook chain
fi

# The hook JSON arrives on stdin and can only be read once — capture it, then
# feed each consumer a copy.
INPUT="$(cat)"

printf '%s' "$INPUT" | "$PYTHON" "$SCRIPT_DIR/claude_transcript_to_md.py" || true
printf '%s' "$INPUT" | "$PYTHON" "$SCRIPT_DIR/claude_telemetry.py" || true

exit 0
