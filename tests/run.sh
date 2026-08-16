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

# Overridable so the runner's own tests can point it at a fixture tree. Not
# for general use — CI and humans both take the default.
TESTS_DIR="${SPARKLE_TESTS_DIR:-$ROOT/tests}"

export GUARD="$ROOT/scripts/commit-guard.sh"
export WORKTREE_SETUP="$ROOT/scripts/worktree-setup.sh"
export PR_GUARD="$ROOT/scripts/pr-body-guard.sh"
export RULES_GUARD="$ROOT/scripts/rules-safety-guard.sh"
export CPG="$ROOT/scripts/critique-paste-guard.sh"
export PLACEHOLDER_SCAN="$ROOT/scripts/placeholder-scan.sh"
export INVESTIGATION_GUARD="$ROOT/scripts/investigation-guard.sh"
export TAXONOMY_LINT="$ROOT/scripts/taxonomy-lint.sh"
export HOOK="$ROOT/hooks/protected-branch-guard.sh"
export SECRETS_HOOK="$ROOT/hooks/secrets-scan-guard.sh"
export PROBE="$ROOT/templates/sparkle-probe.sh"
export GRAPH_VALIDATOR="$ROOT/scripts/graph-validator.sh"
export PROVENANCE_VALIDATOR="$ROOT/scripts/provenance-validator.sh"
export WORKFLOW_POSITION="$ROOT/scripts/workflow-position.sh"
export TRANSITION_HOOK="$ROOT/hooks/workflow-transition-guard.sh"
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

  # </dev/null: the child must not inherit this loop's stdin, or a test that
  # reads stdin swallows the remaining file list and those files never run.
  RESULT_FILE="$results" bash "$f" </dev/null
  status=$?

  aborted=""
  if [ -s "$results" ]; then
    read -r p n rc < "$results"
    total_pass=$((total_pass + p))
    total_fail=$((total_fail + n))
    : > "$results"

    # A file must run at least one assertion and reach its end. bash executes
    # scripts incrementally, so a file that sources the helpers and THEN hits a
    # syntax error still fires the EXIT trap and reports clean counts — which
    # is how a crashed file used to pass as an empty one.
    if [ "${rc:-0}" -ne 0 ]; then
      aborted="file aborted mid-run (exit $rc) after $p assertion(s)"
    elif [ "$p" -eq 0 ] && [ "$n" -eq 0 ]; then
      aborted="file ran no assertions at all"
    fi
  else
    # Died before the trap could report — killed, or failed to source.
    aborted="file exited $status without reporting"
  fi

  if [ -n "$aborted" ]; then
    printf '  FAIL  <%s>\n' "$aborted"
    total_fail=$((total_fail + 1))
    status=1
  fi

  [ "$status" -ne 0 ] && failed_files="$failed_files $rel"
done <<EOF
$(find "$TESTS_DIR" -name '*.test.sh' -type f | sort)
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
