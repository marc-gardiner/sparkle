#!/usr/bin/env bash
# Local pre-PR mechanical check (ROADMAP.md Phase 14): drives the Hello
# World fixture through /sparkle:spec -> /sparkle:build -> /sparkle:verify ->
# /sparkle:close via a real, non-interactive `claude` session, and fails
# if any handoff doesn't reach its expected terminal state.
#
# NOT wired into CI by default — it needs the `claude` CLI logged in locally,
# and it runs on that Claude subscription, never the metered API: the harness
# refuses to start if ANTHROPIC_API_KEY or ANTHROPIC_AUTH_TOKEN is set. A run
# costs no money, only usage from the plan's 5-hour/weekly limits, like an
# interactive session. The `$` figures it prints are an API-rate estimate,
# not a charge. Run it by hand before a PR that
# touches commands/, agents/, or context/ (the surfaces most likely to
# break a handoff silently). See benchmark/README.md.
#
# Usage: bash scripts/hello-world-check.sh

set -euo pipefail

# From the script's own place, not git: tests/mutants.sh runs it in an unpacked copy with no .git.
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if ! command -v claude >/dev/null 2>&1; then
  echo "hello-world-check.sh: 'claude' CLI not found on PATH" >&2
  exit 2
fi

# The first interpreter that runs as Python 3: on Windows `python3` may be the Store alias,
# which prints "Python was not found" (bug hunt 2026-11-06, BUG-212).
PY=""
for c in python3 python; do
  "$c" -c 'import sys; assert sys.version_info[0] == 3' </dev/null >/dev/null 2>&1 && { PY=$c; break; }
done
if [ -z "$PY" ]; then
  echo "hello-world-check.sh: Python 3 not found (tried python3, python)" >&2
  exit 2
fi

"$PY" "${REPO_ROOT}/benchmark/smoke.py"
