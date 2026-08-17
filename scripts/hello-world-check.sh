#!/usr/bin/env bash
# Local pre-PR mechanical check (ROADMAP.md Phase 14): drives the Hello
# World fixture through /sparkle:task -> /sparkle:auto-build ->
# /sparkle:archive via a real, non-interactive `claude` session, and fails
# if any handoff doesn't reach its expected terminal state.
#
# NOT wired into CI by default — it spends real API budget and needs the
# `claude` CLI authenticated locally. Run it by hand before a PR that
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
