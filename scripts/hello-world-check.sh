#!/usr/bin/env bash
# Local pre-PR mechanical check (ROADMAP.md Phase 14): drives the Hello
# World fixture through /sparkle:task -> /sparkle:verify ->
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

REPO_ROOT="$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)"

if ! command -v claude >/dev/null 2>&1; then
  echo "hello-world-check.sh: 'claude' CLI not found on PATH" >&2
  exit 2
fi

python3 "${REPO_ROOT}/benchmark/smoke.py"
