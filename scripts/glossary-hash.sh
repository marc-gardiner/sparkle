#!/usr/bin/env bash
# Deterministic terms_input_hash for c4-glossary.md (ROADMAP.md Phase 16 item 4).
#
# The single canonical definition of the hash, so the two things that need
# it — agents/c4-glossary-aggregator-agent.md § Compute Summary Metrics (when it writes the
# hash) and commands/doctor.md (its glossary-staleness check, when it checks staleness) — cannot
# silently drift into two different algorithms. One script, two callers.
#
# Usage: glossary-hash.sh <repo-root>
#   Prints the sha-256 hex digest of every c4-code-*.md "## Terms" section
#   and every c4-component-*.md "## Glossary (Bounded Context)" section,
#   sorted by path, code docs first (the same order the aggregator's own
#   "Read All Term Sources" reads them in). Reads via `git ls-files` (tracked files only, so
#   an untracked scratch doc never perturbs the hash) at <repo-root>.
#
# Prints an empty line (empty-string hash input -> the sha-256 of nothing)
# when no c4-code-*.md docs are tracked yet at all. That is c4 having never
# run — a different problem doctor's naming-drift check already covers, not a staleness
# question this script answers.

set -uo pipefail

ROOT="${1:-}"
if [ -z "$ROOT" ]; then
  echo "glossary-hash: usage: glossary-hash.sh <repo-root>" >&2
  exit 2
fi
[ -d "$ROOT" ] || { echo "glossary-hash: not a directory: $ROOT" >&2; exit 2; }

# sha256 <stdin> — the hex digest, from whichever tool this host has.
# `sha256sum` is GNU coreutils; macOS ships `shasum` (perl) and `openssl`
# instead. With `sha256sum` hard-coded, a macOS run printed NOTHING and exited
# 127 — so the aggregator wrote an empty terms_input_hash, doctor's glossary-staleness check computed
# the same empty string, and a stale glossary read as fresh forever (bug hunt
# 2026-09-27, BUG-74). No hasher at all is an error, never an empty digest.
if command -v sha256sum >/dev/null 2>&1; then
  sha256() { sha256sum | cut -d' ' -f1; }
elif command -v shasum >/dev/null 2>&1; then
  sha256() { shasum -a 256 | cut -d' ' -f1; }
elif command -v openssl >/dev/null 2>&1; then
  sha256() { openssl dgst -sha256 -r | cut -d' ' -f1; }
else
  echo "glossary-hash: no sha256 tool found (tried sha256sum, shasum, openssl)" >&2
  exit 2
fi

# CR is stripped first: a CRLF doc's "## Terms\r" never equalled the heading on Linux, so it
# added nothing to the digest and a stale glossary read fresh (bug hunt 2026-11-06, BUG-211;
# glossary-lint.sh's pair, BUG-73). Git Bash's gawk strips CR as it reads, so Windows is unchanged.
extract_section() {  # extract_section <file> <exact-heading-line>
  awk -v h="$2" '
    { sub(/\r$/, "") }
    $0 == h { capture = 1; next }
    capture && /^## / { exit }
    capture { print }
  ' "$1"
}

# `-z`, and no sort.
#
# git C-QUOTES any path carrying a non-ASCII byte — c4-code-café.md comes back as the
# literal string "c4-code-caf\303\251.md", the surrounding double quotes included. That
# string was handed straight to awk as a filename; awk cannot open it, the error was
# discarded, and the document contributed NOTHING to the digest. doctor's glossary-staleness check reads this
# hash as its staleness signal, so a genuinely stale glossary reported fresh — the check
# disappearing rather than failing. `-z` emits raw NUL-terminated names, which also
# survives a path containing a newline (legal on POSIX); `core.quotepath=false` alone
# fixes the first and not the second, so it is belt-and-braces here, not the fix.
#
# The `LC_ALL=C sort` that used to sit here is gone rather than becoming `sort -z`.
# `ls-files` already emits index order, and the git index is stored sorted by path in
# byte order (https://git-scm.com/docs/index-format — "Index entries are sorted in
# ascending order on the name field, interpreted as a string of unsigned bytes (i.e.
# memcmp() order ...)"), so the sort was a no-op on the raw names. Keeping
# it would have meant `sort -z`, which is a GNU extension absent from BSD/macOS sort —
# the same portability seam that ruled out `realpath` in Phase 54's PR2. A determinism
# guarantee git already gives us is not worth a platform dependency.
{
  git -C "$ROOT" -c core.quotepath=false ls-files -z -- '.sparkle/c4/code/c4-code-*.md' 2>/dev/null | while IFS= read -r -d '' f; do
    extract_section "$ROOT/$f" '## Terms'
  done
  git -C "$ROOT" -c core.quotepath=false ls-files -z -- '.sparkle/c4/components/c4-component-*.md' 2>/dev/null | while IFS= read -r -d '' f; do
    extract_section "$ROOT/$f" '## Glossary (Bounded Context)'
  done
} | sha256
