#!/usr/bin/env bash
# Deterministic terms_input_hash for c4-glossary.md (ROADMAP.md Phase 16 item 4).
#
# The single canonical definition of the hash, so the two things that need
# it — agents/c4-glossary-aggregator-agent.md (Step 7, when it writes the
# hash) and commands/doctor.md (C14, when it checks staleness) — cannot
# silently drift into two different algorithms. One script, two callers.
#
# Usage: glossary-hash.sh <repo-root>
#   Prints the sha-256 hex digest of every c4-code-*.md "## Terms" section
#   and every c4-component-*.md "## Glossary (Bounded Context)" section,
#   sorted by path, code docs first (the same order the aggregator's own
#   Step 1 reads them in). Reads via `git ls-files` (tracked files only, so
#   an untracked scratch doc never perturbs the hash) at <repo-root>.
#
# Prints an empty line (empty-string hash input -> the sha-256 of nothing)
# when no c4-code-*.md docs are tracked yet at all. That is c4 having never
# run — a different problem doctor's C8 already covers, not a staleness
# question this script answers.

set -uo pipefail

ROOT="${1:-}"
if [ -z "$ROOT" ]; then
  echo "glossary-hash: usage: glossary-hash.sh <repo-root>" >&2
  exit 2
fi
[ -d "$ROOT" ] || { echo "glossary-hash: not a directory: $ROOT" >&2; exit 2; }

extract_section() {  # extract_section <file> <exact-heading-line>
  awk -v h="$2" '
    $0 == h { capture = 1; next }
    capture && /^## / { exit }
    capture { print }
  ' "$1"
}

{
  git -C "$ROOT" ls-files -- '.sparkle/c4/code/c4-code-*.md' 2>/dev/null | LC_ALL=C sort | while IFS= read -r f; do
    extract_section "$ROOT/$f" '## Terms'
  done
  git -C "$ROOT" ls-files -- '.sparkle/c4/components/c4-component-*.md' 2>/dev/null | LC_ALL=C sort | while IFS= read -r f; do
    extract_section "$ROOT/$f" '## Glossary (Bounded Context)'
  done
} | sha256sum | cut -d' ' -f1
