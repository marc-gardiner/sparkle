#!/usr/bin/env bash
# Did every doc mismatch a task found reach .sparkle/roadmap/doc-drift.md?
#
# /sparkle:close keeps the TDD agent's `DOC MISMATCH:` lines in that file so they outlive the
# task (commands/close.md § Keep Doc Mismatches). The step is model work with no script, so a
# mismatch could be dropped and nothing would say so (RUN-LOG item 35). This reads the task
# file's Trust Ledger, one `doc_mismatch: [...]` line per phase, and checks each line's text
# is in the doc-drift file. A bullet a human marked `dismissed:` still holds its text, so it
# counts as kept. The comparison ignores line breaks and runs of spaces.
#
# Usage:
#   doc-drift-check.sh <task-file> <doc-drift-file>
#     <task-file>       the task file, materialized from the task branch (git show ... > file)
#     <doc-drift-file>  .sparkle/roadmap/doc-drift.md as close wrote it; may be missing
#
# Exit 0 = every line is there (or the task found none). 1 = at least one is missing (each is
# printed as `MISSING: <text>`). 2 = usage error. A line of `[]` is none. A ledger with no
# `doc_mismatch:` key is none, never a missing file.
#
# There is deliberately NO override flag, as in scripts/commit-guard.sh.

set -uo pipefail

die() { printf 'doc-drift-check: %s\n' "$1" >&2; exit 2; }

[ $# -eq 2 ] || die "usage: doc-drift-check.sh <task-file> <doc-drift-file>"
case "$1" in -*) die "unknown flag $1 -- this check has no flags" ;; esac
case "$2" in -*) die "unknown flag $2 -- this check has no flags" ;; esac
TASK="$1"; DRIFT="$2"
[ -f "$TASK" ] || die "task file not found: $TASK"

# Each non-empty doc_mismatch value in the Trust Ledger, brackets off, whitespace squeezed.
lines=$(tr -d '\r' < "$TASK" | awk '
  /^## / { sec = $0; sub(/^## +/, "", sec); sub(/[[:space:]]+$/, "", sec); next }
  sec != "Trust Ledger" { next }
  /^[[:space:]]*doc_mismatch:/ {
    v = $0; sub(/^[[:space:]]*doc_mismatch:[[:space:]]*/, "", v)
    sub(/^\[/, "", v); sub(/\][[:space:]]*(#.*)?$/, "", v)
    gsub(/[[:space:]]+/, " ", v); sub(/^ /, "", v); sub(/ $/, "", v)
    if (v != "") print v
  }')

if [ -z "$lines" ]; then
  echo "doc-drift-check: no doc_mismatch lines in the Trust Ledger; nothing to keep"
  exit 0
fi

have=""
[ -f "$DRIFT" ] && have=$(tr -d '\r' < "$DRIFT" | tr '\n' ' ' | tr -s '[:space:]' ' ')

total=0; missing=0
while IFS= read -r line; do
  [ -n "$line" ] || continue
  total=$((total + 1))
  case "$have" in
    *"$line"*) ;;
    *) missing=$((missing + 1)); printf 'MISSING: %s\n' "$line" ;;
  esac
done <<EOF
$lines
EOF

if [ "$missing" -gt 0 ]; then
  printf 'doc-drift-check: FAIL (%s of %s doc_mismatch line(s) are not in %s)\n' "$missing" "$total" "$DRIFT"
  exit 1
fi
printf 'doc-drift-check: PASS (%s doc_mismatch line(s), all in %s)\n' "$total" "$DRIFT"
exit 0
