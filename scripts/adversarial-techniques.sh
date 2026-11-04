#!/usr/bin/env bash
# Which attack techniques the adversarial verifier runs on a phase
# (ROADMAP.md Phase 87 Wave 1a; docs/adversarial-technique-gating-design.md § 6).
#
# A fact about the diff, not the agent's call: the session that dispatches
# build-adversarial-verifier-agent runs this first and pastes the result into the
# prompt as TECHNIQUES (context/build-steps/step8b-adversarial-verification.md).
# The agent reads the list; it never decides it.
#
#   mutation, edge-case   always
#   fault-injection       a changed production line carries an error-handling
#                         keyword (try/catch/except/raise/throw, retry, backoff,
#                         timeout, fallback, circuit breaker, `err != nil`, ...)
#
# "Changed" is everything between <base-ref> and the working tree: committed,
# uncommitted and untracked, added lines and removed ones. Build Step 8b runs
# before the phase commit and the no-spec path commits nothing before its quality
# steps, so a diff of commits alone would see neither.
# "Production" leaves out test files and prose (.md .txt .rst ...): a test that
# expects an exception, or a README that says "retries", adds no seam to attack.
#
# It is a keyword heuristic, deliberately (Phase 87 Wave 0 D1). So every decision is
# printed with its reason, fired or not, and the session copies those lines into the
# phase's Trust Ledger, where a wrong call is visible and can be corrected.
#
# Usage: adversarial-techniques.sh <repo> <base-ref>
# Output:
#   TECHNIQUES: mutation, edge-case[, fault-injection]
#   why: mutation, edge-case: always
#   why: fault-injection: <file> ("<keyword>": <line>)[; ...][; and N more file(s)]
#     or  why: fault-injection: not run — no changed production line handles an error
# Exit 0 = resolved, 2 = usage/error. No flags.

set -uo pipefail

die() { printf 'adversarial-techniques: %s\n' "$1" >&2; exit 2; }

case "${1:-}" in
  -*) die "unknown flag '$1' — this script has no flags" ;;
esac
[ $# -eq 2 ] || die "usage: adversarial-techniques.sh <repo> <base-ref>"
REPO=$1
BASE=$2
git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1 || die "not a git repository: $REPO"
git -C "$REPO" rev-parse --verify --quiet "$BASE^{commit}" >/dev/null || die "base ref not found: $BASE"

# Read at the top level, so a failed git call stops the script rather than looking
# like a diff with nothing in it.
DIFF=$(git -C "$REPO" -c core.quotePath=false diff --no-color --no-ext-diff --no-renames -U0 "$BASE" --) \
  || die "git diff failed against $BASE"
UNTRACKED=$(git -C "$REPO" -c core.quotePath=false ls-files --others --exclude-standard) \
  || die "git ls-files failed"

# Every changed line as "<path><TAB><line>". The awk walks the diff's own structure:
# a file's header runs from `diff --git` to its first `@@`, and only lines after
# that are content — so a removed line reading `--x` or an added `++i` is content,
# and a hunk header's function context (`@@ ... @@ def retry_fetch():`) is not.

changed_lines() {
  printf '%s\n' "$DIFF" \
    | awk '
        /^diff --git / { header = 1; path = ""; next }
        header && /^\+\+\+ / { p = substr($0, 5); sub(/\t$/, "", p); if (p != "/dev/null") path = substr(p, 3); next }
        header && /^--- / { p = substr($0, 5); sub(/\t$/, "", p); if (path == "" && p != "/dev/null") path = substr(p, 3); next }
        /^@@/ { header = 0; next }
        !header && path != "" && /^[-+]/ { print path "\t" substr($0, 2) }
      '
  local f
  while IFS= read -r f; do
    [ -n "$f" ] && [ -f "$REPO/$f" ] || continue
    grep -Iq . "$REPO/$f" 2>/dev/null || continue   # binary or empty
    awk -v p="$f" '{ print p "\t" $0 }' "$REPO/$f"
  done <<< "$UNTRACKED"
}

# The match. mawk (Ubuntu's awk) has no \b or \y, so a short keyword's word
# boundary is spelled out as "not a letter, digit or underscore" — `entry` and
# `country` do not hold a `try`. The longer keywords match anywhere in a word, so
# `withRetry` and `requestTimeout` do.
FIRED=$(changed_lines | awk -F '\t' '
  function production(p,   b) {
    if (p ~ /\.(md|markdown|rst|txt|adoc)$/) return 0
    if (p ~ /(^|\/)(test|tests|__tests__|spec|specs)\//) return 0
    b = p; sub(/.*\//, "", b)
    if (b ~ /^test_/ || b ~ /_test\.[^.]+$/ || b ~ /\.(test|spec)\./) return 0
    return 1
  }
  BEGIN {
    W = "(^|[^a-z0-9_])(try|catch|except|finally|raise|throws?|rescue|recover)([^a-z0-9_]|$)"
    L = "retr(y|ies|ying)|backoff|timeout|timed_?out|fallback|circuit_?breaker|on_?error|err != nil"
  }
  {
    path = $1; line = substr($0, length($1) + 2); sub(/\r$/, "", line)
    if (path in seen || !production(path)) next
    low = tolower(line)
    if (match(low, W) || match(low, L)) {
      kw = substr(low, RSTART, RLENGTH); gsub(/^[^a-z]+|[^a-z]+$/, "", kw)
      gsub(/^[ \t]+|[ \t]+$/, "", line)
      if (length(line) > 60) line = substr(line, 1, 57) "..."
      seen[path] = 1; n++
      if (n <= 3) out = out (out == "" ? "" : "; ") path " (\"" kw "\": " line ")"
    }
  }
  END {
    if (n > 3) out = out "; and " (n - 3) " more file(s)"
    print out
  }')

if [ -n "$FIRED" ]; then
  printf 'TECHNIQUES: mutation, edge-case, fault-injection\n'
  printf 'why: mutation, edge-case: always\n'
  printf 'why: fault-injection: %s\n' "$FIRED"
else
  printf 'TECHNIQUES: mutation, edge-case\n'
  printf 'why: mutation, edge-case: always\n'
  printf 'why: fault-injection: not run — no changed production line handles an error\n'
fi
exit 0
