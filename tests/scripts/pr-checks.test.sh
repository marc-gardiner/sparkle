#!/usr/bin/env bash
# Tests for tests/pr-checks.sh's --filter flag: run a few test files in the Linux container while
# working, instead of under Git Bash.
#
# Nothing here starts Docker. `docker` is a stub first on PATH: `info` and `build` succeed, and
# `run` logs its arguments to DOCKER_LOG, then runs the container's own script (the argument after
# `-c`, with the arguments after it) for real (after logging which commit the mounted bundle holds), in a scratch folder whose PATH puts stub `git` and
# `shellcheck` first. Stub git's `clone` makes work/tests/run.sh, which prints the filter it was
# given and the result line RUN_OUT (default a pass), exiting RUN_RC. Stub shellcheck says it ran.
# So each case checks what the container would do, not just how the flags parse.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
PRC="$REPO_ROOT/tests/pr-checks.sh"

STUB=$(mktemp -d "$TEST_TMP/dockerstub.XXXXXX")
INNER=$(mktemp -d "$TEST_TMP/innerstub.XXXXXX")
export DOCKER_LOG="$TEST_TMP/docker.log" INNER
cat > "$STUB/docker" <<'STUBEOF'
#!/usr/bin/env bash
case "$1" in
  info|build) exit 0 ;;
  run)
    printf '%s\n' "$*" >> "$DOCKER_LOG"
    # The mount must hold a bundle of HEAD: record the commit it carries.
    for a in "$@"; do
      case "$a" in *:/bundle:ro)
        git bundle list-heads "${a%:/bundle:ro}/head.bundle" 2>/dev/null | awk '{print "bundle " $1}' >> "$DOCKER_LOG" ;;
      esac
    done
    while [ $# -gt 0 ] && [ "$1" != "-c" ]; do shift; done
    shift; script="$1"; shift
    box=$(mktemp -d "$INNER/box.XXXXXX")
    cd "$box" && PATH="$INNER:$PATH" bash -c "$script" "$@" ;;
  *) exit 3 ;;
esac
STUBEOF
cat > "$INNER/git" <<'STUBEOF'
#!/usr/bin/env bash
case "$1" in
  clone)
    mkdir -p work/tests
    cat > work/tests/run.sh <<'RUN'
echo "run.sh filter=[${1:-}]"
echo "${RUN_OUT:-all 4 passed (1 files)}"
exit "${RUN_RC:-0}"
RUN
    ;;
  rev-parse) echo abc1234 ;;
  ls-files) printf 'a.sh\0' ;;
esac
STUBEOF
printf '#!/usr/bin/env bash\necho "shellcheck ran"\n' > "$INNER/shellcheck"
chmod +x "$STUB/docker" "$INNER/git" "$INNER/shellcheck"

# The stub, not a real Docker, must be what runs: prove it before any case.
export PATH="$STUB:$PATH" TMPDIR="$TEST_TMP"
if [ "$(command -v docker)" != "$STUB/docker" ]; then
  echo "pr-checks.test: docker is not the stub ($(command -v docker)); refusing to run" >&2
  exit 1
fi

# run_prc <args>... -- runs pr-checks.sh; LOG is then the container's log of that run.
run_prc() {
  : > "$DOCKER_LOG"
  run_cmd bash "$PRC" "$@"
  LOG="$(printf '%s
' "$OUTPUT" | sed -n 's/.*logs in //p')/linux.log"
}
# log_has <text> -- does this run's container log contain <text>?
log_has() { grep -qF -- "$1" "$LOG" 2>/dev/null; }

t "--filter runs only the matching test files in the container, and passes"
  run_prc --filter commit-guard
  expect_exit 0
  if log_has "run.sh filter=[commit-guard]"; then _ok; else _no "run.sh was not given the filter" "$(cat "$LOG" 2>&1)"; fi
  expect_out "ok    linux: tests matching 'commit-guard' (all 4 passed (1 files))"
  expect_out "VERDICT: PASS"

t "the container is handed a git bundle of HEAD, not this folder (a worktree's .git cannot be followed)"
  run_prc --filter commit-guard
  head=$(git -C "$REPO_ROOT" rev-parse HEAD)
  if grep -qx "bundle $head" "$DOCKER_LOG"; then _ok; else _no "no bundle of HEAD ($head) was mounted" "$(cat "$DOCKER_LOG")"; fi
  if grep -q ":/src" "$DOCKER_LOG"; then _no "the checkout folder is still mounted"; else _ok; fi

t "--filter skips shellcheck and the Windows half"
  run_prc --filter commit-guard
  expect_no_out "windows subset"
  if log_has "shellcheck ran"; then _no "shellcheck ran in a filtered run"; else _ok; fi

t "control: without --filter, the container runs the whole suite and then shellcheck"
  run_prc --linux-only
  expect_exit 0
  expect_out "ok    linux: tests + shellcheck"
  if log_has "run.sh filter=[]" && log_has "shellcheck ran"; then _ok
  else _no "the full run did not run the whole suite and shellcheck" "$(cat "$LOG" 2>&1)"; fi

t "a failing filtered run fails, and prints the failing cases"
  RUN_OUT='  FAIL  clean-tree: something broke
1 failed, 3 passed (1 files)' RUN_RC=1 run_prc --filter commit-guard
  expect_exit 1
  expect_out "  FAIL  clean-tree: something broke"
  expect_out "FAIL  linux: tests matching 'commit-guard'"
  expect_out "VERDICT: FAIL"

t "a filter that matches no test file fails"
  RUN_OUT="no test files matched filter 'nope'" RUN_RC=1 run_prc --filter nope
  expect_exit 1
  expect_out "no test files matched filter 'nope'"

t "--filter with no pattern is a usage error, before Docker is touched"
  run_prc --filter
  expect_exit 2
  expect_out "--filter needs a pattern"
  [ -s "$DOCKER_LOG" ] && _no "docker ran" || _ok

t "--filter '' is a usage error too"
  run_prc --filter ""
  expect_exit 2
  expect_out "--filter needs a pattern"

t "--filter with --windows-only is a usage error"
  run_prc --windows-only --filter commit-guard
  expect_exit 2
  expect_out "cannot go with --windows-only"

t "--help describes --filter"
  run_prc --help
  expect_exit 0
  expect_out "--filter PATTERN runs only"

# The Windows half runs the subset's files side by side. It runs in its own checkout (the
# script's parent folder), so these cases copy pr-checks.sh into a scratch repo whose
# tests/run.sh is a stub. Stub files "a" and "b" each mark that they started, then wait for the
# other's mark: they can both finish only if they ran at the same time. "fail" exits 1.
WIN=$(mk_repo winhalf)
mkdir -p "$WIN/tests/ci" "$WIN/marks"
cp "$PRC" "$WIN/tests/pr-checks.sh"
cat > "$WIN/tests/run.sh" <<'RUNEOF'
#!/usr/bin/env bash
f="$1"; other=""
case "$f" in a) other=b ;; b) other=a ;; esac
echo "start $f"
: > "marks/$f"
if [ -n "$other" ]; then
  for _ in $(seq 1 100); do [ -e "marks/$other" ] && break; sleep 0.1; done
  [ -e "marks/$other" ] || { echo "$f: $other never started"; exit 1; }
fi
echo "end $f"
[ "$f" = fail ] && exit 1
exit 0
RUNEOF
git -C "$WIN" add -A >/dev/null 2>&1 && git -C "$WIN" commit -qm stub >/dev/null 2>&1
# run_win <subset lines>... -- writes the subset, runs the Windows half, sets WLOG to its log.
run_win() {
  rm -f "$WIN"/marks/*
  printf '%s\n' "# a comment" "$@" > "$WIN/tests/ci/windows-subset.txt"
  run_cmd bash "$WIN/tests/pr-checks.sh" --windows-only
  WLOG="$(printf '%s\n' "$OUTPUT" | sed -n 's/.*logs in //p')/windows.log"
}

t "windows half: the subset's files run side by side, and the half passes"
  run_win a b
  expect_exit 0
  expect_out "ok    windows subset"
  if grep -q "never started" "$WLOG"; then _no "a and b did not run at the same time" "$(cat "$WLOG")"; else _ok; fi

t "windows half: the log joins each file's output in the subset's order"
  run_win a b
  if [ "$(grep -E '^(start|end) ' "$WLOG" | tr '\n' ' ')" = "start a end a start b end b " ]; then _ok
  else _no "the log is not in the subset's order, one file's output whole" "$(cat "$WLOG")"; fi

t "windows half: a failing file fails the half and is named, the passing ones are not"
  run_win a fail b
  expect_exit 1
  expect_out "FAIL  windows subset"
  grep -qx "FAILED: fail" "$WLOG" && _ok || _no "the failing file is not named" "$(cat "$WLOG")"
  grep -q "FAILED: a\|FAILED: b" "$WLOG" && _no "a passing file is named as failed" || _ok
