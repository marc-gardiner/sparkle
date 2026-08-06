# shellcheck shell=bash
# Assertions and git fixtures for the Sparkle test suite.
#
# Sourced by every tests/**/*.test.sh. Deliberately dependency-free: bash and
# git only, so the suite runs on a clean checkout with nothing installed.
#
# Shape of a test:
#
#   t "C2: a production file with no test file fails"
#     repo=$(mk_repo)
#     commit_files "$repo" src/a.py
#     run_guard "$repo"
#     expect_exit 1
#     expect_out "C2 TDD-invariant"
#
# t() names the case; expect_* record a pass or a failure against that name.

_pass=0
_fail=0
_current="(unnamed)"

# Per-run scratch root. mk_repo carves fixtures out of this so cleanup is one
# rm -rf — mk_repo runs in a $(...) subshell and cannot append to a parent list.
TEST_TMP=$(mktemp -d "${TMPDIR:-/tmp}/sparkle-tests.XXXXXX")

_finish() {
  rm -rf "$TEST_TMP"
  # The runner reads counts from here; stdout is for humans.
  [ -n "${RESULT_FILE:-}" ] && printf '%s %s\n' "$_pass" "$_fail" > "$RESULT_FILE"
  [ "$_fail" -gt 0 ] && exit 1
  exit 0
}
trap _finish EXIT

# --- assertions ------------------------------------------------------------

t() { _current="$1"; }

_ok() {
  _pass=$((_pass + 1))
  printf '  ok    %s\n' "$_current"
}

_no() {
  _fail=$((_fail + 1))
  printf '  FAIL  %s\n' "$_current"
  printf '        %s\n' "$1"
}

expect_exit() {
  if [ "$STATUS" = "$1" ]; then
    _ok
  else
    _no "expected exit $1, got $STATUS"
    printf '        --- output ---\n%s\n' "$OUTPUT" | sed 's/^/        /'
  fi
}

# Substring, not regex — the strings under test contain regex metacharacters.
expect_out() {
  case "$OUTPUT" in
    *"$1"*) _ok ;;
    *) _no "expected output to contain: $1"
       printf '        --- output ---\n%s\n' "$OUTPUT" | sed 's/^/        /' ;;
  esac
}

expect_no_out() {
  case "$OUTPUT" in
    *"$1"*) _no "expected output NOT to contain: $1"
            printf '        --- output ---\n%s\n' "$OUTPUT" | sed 's/^/        /' ;;
    *) _ok ;;
  esac
}

# --- fixtures --------------------------------------------------------------

# A throwaway git repo with one baseline commit already in it.
#
# The baseline is load-bearing, not tidiness: `git diff-tree` reports NO files
# for a root commit (it has no parent to diff against), so a fixture that puts
# the files under test in the first commit measures nothing. Every fixture
# therefore commits on top of a baseline — which is also what a real phase
# commit is.
mk_repo() {
  local d
  d=$(mktemp -d "$TEST_TMP/repo.XXXXXX")
  git -C "$d" init -q
  git -C "$d" config user.email "test@example.invalid"
  git -C "$d" config user.name "Sparkle Test"
  git -C "$d" config commit.gpgsign false
  # Fixtures assert on paths and exit codes, never on file content, so line
  # endings are irrelevant — and on Windows the autocrlf warnings would drown
  # the test output.
  git -C "$d" config core.autocrlf false
  : > "$d/.baseline"
  git -C "$d" add -A
  git -C "$d" commit -qm "baseline"
  printf '%s' "$d"
}

# A repo with NO commits at all, for the root-commit cases.
mk_empty_repo() {
  local d
  d=$(mktemp -d "$TEST_TMP/repo.XXXXXX")
  git -C "$d" init -q
  git -C "$d" config user.email "test@example.invalid"
  git -C "$d" config user.name "Sparkle Test"
  git -C "$d" config commit.gpgsign false
  git -C "$d" config core.autocrlf false
  printf '%s' "$d"
}

# commit_files <repo> <path>... — writes each path and commits them together.
commit_files() {
  local repo="$1"; shift
  local p
  for p in "$@"; do
    mkdir -p "$repo/$(dirname "$p")"
    printf 'content\n' > "$repo/$p"
  done
  git -C "$repo" add -A
  git -C "$repo" commit -qm "phase commit"
}

# write_file <repo> <path> [content] — writes without committing (for C1).
write_file() {
  local repo="$1" p="$2" content="${3:-changed}"
  mkdir -p "$repo/$(dirname "$p")"
  printf '%s\n' "$content" > "$repo/$p"
}

# run_guard <args>... — sets STATUS and OUTPUT (stdout+stderr merged).
run_guard() {
  OUTPUT=$("$GUARD" "$@" 2>&1)
  STATUS=$?
}
