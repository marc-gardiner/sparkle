#!/usr/bin/env bash
# Sparkle test runner.
#
#   bash tests/run.sh              # everything
#   bash tests/run.sh commit-guard # only files whose path matches the filter
#
# Discovers tests/**/*.test.sh, runs each in its own process, and exits
# non-zero if any case failed. Bash and git only — no framework to install,
# which is why this is also exactly what CI runs.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
FILTER="${1:-}"

export GUARD="$ROOT/scripts/commit-guard.sh"
export ASSERT="$ROOT/tests/lib/assert.sh"

total_pass=0
total_fail=0
files_run=0
failed_files=""

results=$(mktemp "${TMPDIR:-/tmp}/sparkle-run.XXXXXX")
trap 'rm -f "$results"' EXIT

while IFS= read -r f; do
  [ -z "$f" ] && continue
  rel="${f#"$ROOT"/}"
  [ -n "$FILTER" ] && case "$rel" in *"$FILTER"*) ;; *) continue ;; esac

  printf '%s\n' "$rel"
  files_run=$((files_run + 1))

  RESULT_FILE="$results" bash "$f"
  status=$?

  if [ -s "$results" ]; then
    read -r p n < "$results"
    total_pass=$((total_pass + p))
    total_fail=$((total_fail + n))
    : > "$results"
  else
    # The file died before its EXIT trap could report — a crash, not a failed
    # assertion. Count it as one failure so it cannot pass silently.
    printf '  FAIL  <file exited %s without reporting>\n' "$status"
    total_fail=$((total_fail + 1))
  fi

  [ "$status" -ne 0 ] && failed_files="$failed_files $rel"
done <<EOF
$(find "$ROOT/tests" -name '*.test.sh' -type f | sort)
EOF

echo
if [ "$files_run" -eq 0 ]; then
  echo "no test files matched${FILTER:+ filter '$FILTER'}"
  exit 1
fi

if [ "$total_fail" -gt 0 ]; then
  printf '%s failed, %s passed (%s files)\n' "$total_fail" "$total_pass" "$files_run"
  printf 'failing files:%s\n' "$failed_files"
  exit 1
fi

printf 'all %s passed (%s files)\n' "$total_pass" "$files_run"
