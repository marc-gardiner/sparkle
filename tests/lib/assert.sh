# shellcheck shell=bash
# Assertions and git fixtures for the Sparkle test suite.
#
# Sourced by every tests/**/*.test.sh. Deliberately dependency-free: bash and
# git only, so the suite runs on a clean checkout with nothing installed.
#
# Shape of a test:
#
#   t "clean-tree: a modified tracked file fails"
#     repo=$(mk_repo)
#     commit_files "$repo" README.md
#     write_file "$repo" README.md "modified after the commit"
#     run_guard "$repo"
#     expect_exit 1
#     expect_out "clean-tree"
#
# t() names the case; expect_* record a pass or a failure against that name.

_pass=0
_fail=0
_current="(unnamed)"
_stopped=0

# Per-run scratch root. mk_repo carves fixtures out of this so cleanup is one
# rm -rf — mk_repo runs in a $(...) subshell and cannot append to a parent list.
TEST_TMP=$(mktemp -d "${TMPDIR:-/tmp}/sparkle-tests.XXXXXX")

_finish() {
  # FIRST statement: the status the file was dying with. bash executes a script
  # incrementally, so a syntax error halfway down still runs this trap — and
  # without this, a file that blew up after 3 of 50 cases reported "3 passed,
  # 0 failed" and the run went green. A crash must not look like a clean file.
  local rc=$?
  # A fail-fast stop (see _no) is a deliberate exit, not a crash: report it
  # clean so the runner counts the failure rather than calling the file aborted.
  [ "$_stopped" = 1 ] && rc=0
  rm -rf "$TEST_TMP"
  # The runner reads counts from here; stdout is for humans.
  [ -n "${RESULT_FILE:-}" ] && printf '%s %s %s\n' "$_pass" "$_fail" "$rc" > "$RESULT_FILE"
  [ "$_fail" -gt 0 ] && exit 1
  exit "$rc"
}
trap _finish EXIT

# --- assertions ------------------------------------------------------------

t() { _current="$1"; }

_ok() {
  _pass=$((_pass + 1))
  printf '  ok    %s\n' "$_current"
}

# _no <message> [output] — records a failure; the optional second argument is
# printed under it as the "--- output ---" block.
#
# SPARKLE_FAIL_FAST=1 stops the file right here, after the failure is counted
# and printed. tests/mutants.sh sets it for its breaks, where one red case is
# all the proof needed. Off by default, and CI never sets it.
_no() {
  _fail=$((_fail + 1))
  printf '  FAIL  %s\n' "$_current"
  printf '        %s\n' "$1"
  [ "$#" -ge 2 ] && printf '        --- output ---\n%s\n' "$2" | sed 's/^/        /'
  if [ "${SPARKLE_FAIL_FAST:-}" = 1 ]; then _stopped=1; exit 1; fi
  return 0
}

expect_exit() {
  if [ "$STATUS" = "$1" ]; then
    _ok
  else
    _no "expected exit $1, got $STATUS" "$OUTPUT"
  fi
}

# Substring, not regex — the strings under test contain regex metacharacters.
expect_out() {
  case "$OUTPUT" in
    *"$1"*) _ok ;;
    *) _no "expected output to contain: $1" "$OUTPUT" ;;
  esac
}

expect_no_out() {
  case "$OUTPUT" in
    *"$1"*) _no "expected output NOT to contain: $1" "$OUTPUT" ;;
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
#
# mk_repo [dir-infix] — the infix goes into the repo's PATH, so a case can put
# "push", a space or a non-ASCII byte in the path itself. mktemp keeps two
# calls with the same infix from colliding.
mk_repo() {
  local d
  d=$(mktemp -d "$TEST_TMP/${1:-repo}.XXXXXX")
  _init_repo "$d"
  _baseline_commit "$d" || return 1
  printf '%s' "$d"
}

# _baseline_commit <dir> -- the baseline commit of a fixture. `git commit -q` still prints its
# status ("nothing to commit") on stdout when the add staged nothing, and a caller's $(mk_repo)
# would take that text for the start of the repo's path (CR-540). So nothing it prints reaches
# stdout, and a failed commit fails the helper.
_baseline_commit() {
  : > "$1/.baseline"
  git -C "$1" add -A >/dev/null
  git -C "$1" commit -qm "baseline" >/dev/null || { echo "mk_repo: the baseline commit failed in $1" >&2; return 1; }
}

# set_origin_head <repo> <branch> -- points refs/remotes/origin/HEAD at the LOCAL <branch>, so
# it follows every commit a case makes there. The scripts read the metadata branch's name from
# the sparkle-config.md on origin/HEAD (docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD). A real clone's
# origin/HEAD points at refs/remotes/origin/<branch> instead; the scripts resolve both the same
# way, to a commit id. No remote and no fetch, so it costs one git call.
set_origin_head() {
  git -C "$1" symbolic-ref refs/remotes/origin/HEAD "refs/heads/$2"
}

# A repo with NO commits at all, for the root-commit cases.
mk_empty_repo() {
  local d
  d=$(mktemp -d "$TEST_TMP/repo.XXXXXX")
  _init_repo "$d"
  printf '%s' "$d"
}

# A baselined repo whose PATH contains a space — the common Windows case
# ("C:\Users\me\My Documents\..."), where an unquoted "$WT" would split.
mk_repo_spacey() {
  local d
  d=$(mktemp -d "$TEST_TMP/repo with space.XXXXXX")
  _init_repo "$d"
  _baseline_commit "$d" || return 1
  printf '%s' "$d"
}

_init_repo() {
  git -C "$1" init -q
  git -C "$1" config user.email "test@example.invalid"
  git -C "$1" config user.name "Sparkle Test"
  git -C "$1" config commit.gpgsign false
  # Fixtures assert on paths and exit codes, never on file content, so line
  # endings are irrelevant — and on Windows the autocrlf warnings would drown
  # the test output.
  git -C "$1" config core.autocrlf false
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

# write_commands_profile <dir> [<full suite command>] -- <dir>/.sparkle/profile.md holding just a
# `## Commands` section with that Full Suite block (default `npm test`): the file
# scripts/quality-ci.sh reads its commands from. Overwrites; commits nothing.
write_commands_profile() {
  mkdir -p "$1/.sparkle"
  printf '# Project profile\n\n## Commands\n### Full Suite\n```bash\n%s\n```\n' "${2:-npm test}" > "$1/.sparkle/profile.md"
}

# write_file <repo> <path> [content] — writes without committing (for the clean-tree check).
write_file() {
  local repo="$1" p="$2" content="${3:-changed}"
  mkdir -p "$repo/$(dirname "$p")"
  printf '%s\n' "$content" > "$repo/$p"
}

# bin_dir_of <command> — the directory holding <command>, or nothing if it is
# not on PATH. For tests that pin a deliberately narrow PATH.
#
# A test pins PATH to "<stub dir>:/usr/bin:/bin" so the host's real `claude`
# can never be reached in place of the stub — that part is deliberate and must
# stay. But the pin also assumes every OTHER tool the script shells out to
# lives in /usr/bin. That holds on the Linux runner and not under Git Bash,
# where /bin and /usr/bin are one mount that does not carry `jq`; it sits
# wherever the user installed it. Ten poller cases and nine install
# cases failed on Windows for exactly that reason, every one of them reporting
# `jq: command not found`.
#
# Append the result, never prepend it: the stub directory has to stay first so
# it still wins for `claude`.
bin_dir_of() {
  local p
  p=$(command -v "$1" 2>/dev/null) || return 0
  dirname "$p"
}

# run_cmd <cmd> <args>... — sets STATUS and OUTPUT (stdout+stderr merged).
run_cmd() {
  OUTPUT=$("$@" 2>&1)
  STATUS=$?
}

# run_guard <args>... — sets STATUS and OUTPUT (stdout+stderr merged).
#
# Invoked via `bash` deliberately, because that is how production calls it:
# `bash ${CLAUDE_PLUGIN_ROOT}/scripts/commit-guard.sh ...` (context/build-steps/git-completion.md),
# and every hook in hooks/hooks.json uses the same form. No script in this repo
# carries an exec bit. Calling "$GUARD" directly instead tests an invocation path nobody
# uses, and exits 126 on any filesystem that enforces the mode — which is green on
# Windows and red on every Linux runner.
run_guard() {
  run_cmd bash "$GUARD" "$@"
}
