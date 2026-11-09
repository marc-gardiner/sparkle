#!/usr/bin/env bash
# Sparkle test runner.
#
#   bash tests/run.sh              # everything
#   bash tests/run.sh commit-guard # only files whose path matches the filter
#
# Discovers tests/**/*.test.sh, runs each in its own process, and exits
# non-zero if any case failed. Bash and git only for the shell suite — no
# framework to install, which is why this is also exactly what CI runs. A
# second step then runs tests/python/ under pytest (ROADMAP.md Phase 13),
# gated behind the same FILTER.
#
# SPARKLE_FAIL_FAST=1 stops at the first failing case and the first failing
# file (and passes -x to pytest). Only tests/mutants.sh sets it; unset, the
# runner behaves exactly as it always has.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
FILTER="${1:-}"

# Overridable so the runner's own tests can point it at a fixture tree. Not
# for general use — CI and humans both take the default.
TESTS_DIR="${SPARKLE_TESTS_DIR:-$ROOT/tests}"

export GUARD="$ROOT/scripts/commit-guard.sh"
export WORKTREE_SETUP="$ROOT/scripts/worktree-setup.sh"
export WORKTREE_ROOT_SH="$ROOT/scripts/worktree-root.sh"
export PR_GUARD="$ROOT/scripts/pr-body-guard.sh"
export RULES_GUARD="$ROOT/scripts/rules-safety-guard.sh"
export CPG="$ROOT/scripts/critique-paste-guard.sh"
export PLACEHOLDER_SCAN="$ROOT/scripts/placeholder-scan.sh"
export INVESTIGATION_GUARD="$ROOT/scripts/investigation-guard.sh"
export PHASE_APPROVAL_CHECK="$ROOT/scripts/phase-approval-check.sh"
export ADVERSARIAL_GUARD="$ROOT/scripts/adversarial-guard.sh"
export TAXONOMY_LINT="$ROOT/scripts/taxonomy-lint.sh"
export GLOSSARY_LINT="$ROOT/scripts/glossary-lint.sh"
export GLOSSARY_HASH="$ROOT/scripts/glossary-hash.sh"
export SPEC_GATE="$ROOT/scripts/spec-gate.sh"
export HOOK="$ROOT/hooks/protected-branch-guard.sh"
export SECRETS_HOOK="$ROOT/hooks/secrets-scan-guard.sh"
export DISPATCH_HOOK="$ROOT/hooks/dispatch-record.sh"
export PROBE="$ROOT/templates/sparkle-probe.sh"
export AUTO_APPROVE_HOOK="$ROOT/hooks/auto-approve-plugin-reads.sh"
export SESSION_END_HOOK="$ROOT/templates/claude_hook_session_end.sh"
export CSL_STATUS_HELPER="$ROOT/tools/context-status-line/status-helper.sh"
export CSL_CONTEXT_POLLER="$ROOT/tools/context-status-line/context-poller.sh"
export CSL_INSTALL="$ROOT/tools/context-status-line/install.sh"
export TRANSCRIPT_TO_MD_PY="$ROOT/templates/claude_transcript_to_md.py"
export TELEMETRY_PY="$ROOT/templates/claude_telemetry.py"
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

  # Opt-in, for tests/mutants.sh: one red file is the whole answer it needs.
  [ "${SPARKLE_FAIL_FAST:-}" = 1 ] && [ "$total_fail" -gt 0 ] && break
done <<EOF
$(find "$TESTS_DIR" -name '*.test.sh' -type f | sort)
EOF

# Step 2: tests/python/ under pytest (ROADMAP.md Phase 13). Same FILTER
# convention as the shell loop above — skip entirely if the filter doesn't
# touch the python tree, rather than let `pytest -k` fail on zero collected.
py_ran=0
py_dir="$TESTS_DIR/python"
run_py=1
if [ -n "$FILTER" ]; then
  # shellcheck disable=SC2194  # the constant is the point: does the filter match "python"?
  case "python" in *"$FILTER"*) ;; *) run_py=0 ;; esac
fi
py_args=""
if [ "${SPARKLE_FAIL_FAST:-}" = 1 ]; then
  [ "$total_fail" -gt 0 ] && run_py=0
  py_args="-x"
fi
if [ "$run_py" -eq 1 ] && [ -d "$py_dir" ] && find "$py_dir" -name 'test_*.py' -type f | grep -q .; then
  if command -v pytest >/dev/null 2>&1; then
    PYTEST_BIN="pytest"
  elif python3 -c 'import pytest' >/dev/null 2>&1; then
    PYTEST_BIN="python3 -m pytest"
  else
    PYTEST_BIN=""
  fi

  if [ -z "$PYTEST_BIN" ]; then
    echo "tests/python: FAIL  <pytest not installed — run: pip install pytest>"
    total_fail=$((total_fail + 1))
    py_ran=1
  else
    py_output=$($PYTEST_BIN "$py_dir" -q $py_args 2>&1)
    py_status=$?
    echo "$py_output"
    py_ran=1
    py_pass=$(printf '%s\n' "$py_output" | grep -oE '[0-9]+ passed' | grep -oE '[0-9]+' | tail -1)
    py_fail=$(printf '%s\n' "$py_output" | grep -oE '[0-9]+ failed' | grep -oE '[0-9]+' | tail -1)
    total_pass=$((total_pass + ${py_pass:-0}))
    if [ "$py_status" -ne 0 ]; then
      total_fail=$((total_fail + ${py_fail:-1}))
      failed_files="$failed_files tests/python"
    fi
  fi
fi

echo
if [ "$files_run" -eq 0 ] && [ "$py_ran" -eq 0 ]; then
  echo "no test files matched${FILTER:+ filter '$FILTER'}"
  exit 1
fi

if [ "$total_fail" -gt 0 ]; then
  printf '%s failed, %s passed (%s files)\n' "$total_fail" "$total_pass" "$files_run"
  printf 'failing files:%s\n' "$failed_files"
  exit 1
fi

printf 'all %s passed (%s files)\n' "$total_pass" "$files_run"
