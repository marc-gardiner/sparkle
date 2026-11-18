#!/bin/bash
# PostToolUse and PostToolUseFailure hook on Bash: record every test run, so
# scripts/commit-guard.sh's tests-proven can show a phase's tests failed and then passed (RED, then GREEN)
# from what ran, not from a line the TDD agent printed.
#
# One line per test run, appended to <git common dir>/sparkle-test-runs.log:
#   <epoch> TAB <agent> TAB <slug> TAB pass|fail TAB <code hash> TAB <command>
# It records, it never runs a test and never blocks (context/affected-test-selection.md says why
# no hook runs tests). Failing to write is silent, as in hooks/dispatch-record.sh: commit-guard's tests-proven is the side
# that fails closed when the record is missing.
#
# PASS OR FAIL. Claude Code sends PostToolUse when a Bash command succeeds and
# PostToolUseFailure when it fails; for a command that ran and exited non-zero, the failure's
# `error` starts with `Exit code N` (https://code.claude.com/docs/en/hooks#posttoolusefailure).
# PostToolUse's Bash tool_response carries no exit code, so the event is the verdict. A failure
# whose error does not start that way (the command did not run), an interrupted run
# (is_interrupt, or tool_response.interrupted) and a run_in_background call (its PostToolUse
# fires before the tests finish) are not recorded.
#
# WHOSE EXIT CODE. The event judges the whole command, so a run is recorded only when the test
# command's own exit code is the command's: the test command is the last simple command, and
# every command before it is joined by `&&` (`cd <worktree> && npm test`). A pipe, `;`, `||` or a
# background `&` anywhere means the exit code may be another command's (`npm test | tail` exits
# 0 when the tests fail), so nothing is recorded. A failing `cd` before the tests is recorded as a
# failing run; it cannot make a passing one.
#
# IS IT A TEST RUN. A simple command is a test run when, after any `NAME=value` words and the
# wrappers npx, bunx, uvx, pipx, env, timeout <n>, `uv|poetry|pipenv|hatch|pdm run`,
# `pnpm|yarn exec|dlx` and `python|python3|py -m`, it is:
#   - pytest, py.test, jest, vitest or mocha, or `playwright test`;
#   - npm, pnpm, yarn, bun, dotnet, deno, go or cargo with a later word `test` (npm also `t`), or
#     `run`/`run-script` followed by a word starting with `test`;
#   - or it starts with the leading words of a command .sparkle/profile.md § Commands records
#     under Test, Full Suite or Coverage (scripts/lib/profile.sh): every word up to the first
#     placeholder (`<files>`, `[path]`), leading `NAME=value` words and a trailing `--` left out.
#     Option words are kept: `pnpm --filter web test` is the whole prefix, so `pnpm install` is
#     no test run (BUG-301). A prefix made only of program and wrapper words (`python -m`,
#     `npm run`, a bare `node` or `make`) is not used at all: it would make every command of
#     that program a test run. The profile is the nearest .sparkle/profile.md above the
#     payload's cwd.
# Not a test run either, though the runner matches: a command with a word that makes the runner
# print instead of run tests -- `--version`, `--help`, pytest's `--collect-only`/`--co`
# (https://docs.pytest.org/en/stable/reference/reference.html#command-line-flags), jest's
# `--listTests` (https://jestjs.io/docs/cli#--listtests), dotnet test's `--list-tests`
# (https://learn.microsoft.com/en-us/dotnet/core/tools/dotnet-test-vstest#options).
# NO TEST RAN. pytest exits 4 on a usage error (a test path that does not exist yet) and 5 when
# it collected no test (https://docs.pytest.org/en/stable/reference/exit-codes.html). Neither is a
# failing test, so neither is recorded: a RED from a test that was never written would let tests-proven
# pass a phase whose new test never failed (BUG-302). Other runners do not tell "no test ran"
# apart from "a test failed" by exit code, only by their output, which this hook does not read:
# for them every non-zero exit is a failing run.
# Missed: a runner neither list names (`make check` with no profile entry), a test script the
# profile does not record, and a test filter that matches no test and exits 0 (dotnet test's
# --filter does; affected-test-selection.md says to check the count), which is recorded as a pass.
#
# WHICH TASK. The branch of the work tree the tests ran in, when it is a task branch,
# `<type>/<slug>` (scripts/lib/task-branch.sh). That work tree is the one a `cd` before the test
# command moved to, else the one the first absolute path among its words lies in (a worktree path
# passed to the runner: `npm --prefix <worktree> test`, `pytest <worktree>/tests`), else the
# payload's cwd. A run on `sparkle/bug-hunt-<date>` is recorded too, under the slug
# `bug-hunt-<date>` (scripts/bug-hunt-guard.sh reads it: the session's gate-on run, with a leading
# `<PROJECT>_BUGHUNT=1` word kept in the command, and its gate-off run). A run on any other branch,
# a docs-review branch included, is not recorded.
#
# WHICH AGENT. The payload's agent_type, which Claude Code sets when the hook fires inside a
# subagent (https://code.claude.com/docs/en/hooks#common-input-fields; plugin hooks run inside
# subagents too, #hook-locations), with the `sparkle:` prefix removed; `main` when it is absent,
# the session itself. tests-proven accepts a run from either, so the TDD agent's RED and a run by the
# session itself count alike.
#
# THE CODE HASH. scripts/lib/code-hash.sh's hash of that work tree as `git add -A` would stage it,
# `.sparkle/` left out: tests-proven compares it with the commit's own.

command -v jq >/dev/null 2>&1 || { cat >/dev/null; exit 0; }

HERE="$(dirname "$0")"
# shellcheck source=lib/hook-common.sh
. "$HERE/lib/hook-common.sh"
hook_read_input

[ "$HOOK_TOOL" = Bash ] || exit 0
[ -z "$HOOK_BACKGROUND" ] && [ -z "$HOOK_INTERRUPT" ] || exit 0
case "$HOOK_EVENT" in
  PostToolUse) result=pass ;;
  PostToolUseFailure)
    case "$HOOK_ERROR" in "Exit code "[1-9]*) result=fail ;; *) exit 0 ;; esac ;;
  *) exit 0 ;;
esac
[ -n "$HOOK_COMMAND" ] || exit 0

# The exit code is the test command's only when nothing but `&&` joins the commands
# (WHOSE EXIT CODE). Redirections (`2>&1`, `&>`) are not separators.
shape=$(hook_unquoted "$HOOK_COMMAND")
shape=${shape//&&/}; shape=${shape//>&/}; shape=${shape//&>/}
case "$shape" in *'|'*|*';'*|*'&'*|*$'\n'*) exit 0 ;; esac

# trr_skip_opts -- move TRR_I past option words (`-x`, `--yes`) in HOOK_WORDS.
trr_skip_opts() {
  while [ "$TRR_I" -lt "${#HOOK_WORDS[@]}" ]; do
    case ${HOOK_WORDS[$TRR_I]} in -*) TRR_I=$((TRR_I + 1)) ;; *) return 0 ;; esac
  done
}

# trr_cmd_word <word> -- the program name of <word>: its last path part, `.exe`/`.cmd` removed.
trr_cmd_word() { local c=${1##*/}; c=${c##*\\}; c=${c%.exe}; c=${c%.cmd}; printf '%s' "$c"; }

# trr_builtin -- 0 when HOOK_WORDS (one simple command) runs a known test runner. Sets TRR_RUNNER
# to the runner's name when it is one of the direct runners (pytest, jest, ...).
TRR_RUNNER=""
trr_builtin() {
  local n=${#HOOK_WORDS[@]} c next j w
  TRR_I=0
  while [ "$TRR_I" -lt "$n" ] && [[ ${HOOK_WORDS[$TRR_I]} =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; do TRR_I=$((TRR_I + 1)); done
  while [ "$TRR_I" -lt "$n" ]; do
    c=$(trr_cmd_word "${HOOK_WORDS[$TRR_I]}"); next=${HOOK_WORDS[$((TRR_I + 1))]-}
    case $c in
      env) TRR_I=$((TRR_I + 1)); trr_skip_opts
           while [ "$TRR_I" -lt "$n" ] && [[ ${HOOK_WORDS[$TRR_I]} =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; do TRR_I=$((TRR_I + 1)); done ;;
      npx|bunx|uvx|pipx) TRR_I=$((TRR_I + 1)); trr_skip_opts ;;
      timeout) TRR_I=$((TRR_I + 1)); trr_skip_opts; TRR_I=$((TRR_I + 1)) ;;
      uv|poetry|pipenv|hatch|pdm) [ "$next" = run ] || break; TRR_I=$((TRR_I + 2)); trr_skip_opts ;;
      pnpm|yarn) case $next in exec|dlx) TRR_I=$((TRR_I + 2)); trr_skip_opts ;; *) break ;; esac ;;
      python|python3|python3.*|py) [ "$next" = -m ] || break; TRR_I=$((TRR_I + 2)) ;;
      *) break ;;
    esac
  done
  [ "$TRR_I" -lt "$n" ] || return 1
  c=$(trr_cmd_word "${HOOK_WORDS[$TRR_I]}")
  case $c in
    pytest|py.test|jest|vitest|mocha) TRR_RUNNER=$c; return 0 ;;
    playwright) [ "${HOOK_WORDS[$((TRR_I + 1))]-}" = test ]; return ;;
    npm|pnpm|yarn|bun|dotnet|deno|go|cargo) ;;
    *) return 1 ;;
  esac
  j=$((TRR_I + 1))
  while [ "$j" -lt "$n" ]; do
    w=${HOOK_WORDS[$j]}
    case $w in
      test) return 0 ;;
      t) [ "$c" = npm ] && return 0 ;;
      run|run-script) case ${HOOK_WORDS[$((j + 1))]-} in test*) return 0 ;; esac ;;
    esac
    j=$((j + 1))
  done
  return 1
}

# The profile's test commands, each cut to its leading words (IS IT A TEST RUN), read once.
TRR_PREFIXES=""
trr_profile_prefixes() {
  local d="${HOOK_CWD:-.}" p="" name line w
  d=${d//\\//}
  while :; do
    [ -f "$d/.sparkle/profile.md" ] && { p="$d/.sparkle/profile.md"; break; }
    case $d in */*) d=${d%/*} ;; *) break ;; esac
    [ -n "$d" ] || break
  done
  [ -n "$p" ] || return 0
  # shellcheck source=../scripts/lib/profile.sh
  . "$HERE/../scripts/lib/profile.sh"
  for name in Test "Full Suite" Coverage; do
    while IFS= read -r line; do
      line=${line##*&&}; line=${line##*;}; line=${line%%|*}
      hook_words "$line"
      local -a keep=()
      # BUG-301: cut at the first placeholder only. Cutting at the first option word too made
      # `python -m pytest` the prefix `python`, so `python manage.py check` was a test run.
      for w in "${HOOK_WORDS[@]}"; do
        case $w in "<"*|*"<"*|"["*) break ;; esac
        [ "${#keep[@]}" -eq 0 ] && [[ $w =~ ^[A-Za-z_][A-Za-z0-9_]*= ]] && continue
        keep+=("$w")
      done
      while [ "${#keep[@]}" -gt 0 ] && [ "${keep[$((${#keep[@]} - 1))]}" = -- ]; do
        unset "keep[$((${#keep[@]} - 1))]"
      done
      [ "${#keep[@]}" -gt 0 ] || continue
      trr_bare_prefix "${keep[@]}" && continue
      TRR_PREFIXES+="${keep[*]}"$'\n'
    done < <(profile_command "$p" "$name")
  done
}

# trr_bare_prefix <word>... -- 0 when every word is a program or wrapper word, so the prefix
# names no test command: `python`, `python -m`, `npm run`, `uv run`, `make`. Matching on it would
# make every command of that program a test run (BUG-301).
trr_bare_prefix() {
  local w
  for w in "$@"; do
    case $(trr_cmd_word "$w") in
      python|python3|python3.*|py|-m|node|npm|pnpm|yarn|bun|deno|dotnet|go|cargo|bash|sh|\
      npx|bunx|uv|uvx|pipx|poetry|pipenv|hatch|pdm|env|timeout|make|bundle|mvn|mvnw|gradle|gradlew|\
      run|run-script|exec|dlx) ;;
      *) return 1 ;;
    esac
  done
  return 0
}

# trr_profile_match -- 0 when HOOK_WORDS start with one of the profile's prefixes.
trr_profile_match() {
  local pre i=0 cmd
  while [ "$i" -lt "${#HOOK_WORDS[@]}" ] && [[ ${HOOK_WORDS[$i]} =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; do i=$((i + 1)); done
  cmd="${HOOK_WORDS[*]:$i}"
  while IFS= read -r pre; do
    [ -n "$pre" ] || continue
    case "$cmd " in "$pre "*) return 0 ;; esac
  done <<< "$TRR_PREFIXES"
  return 1
}

# The last simple command, and the directory a `cd` before it moved to (a `( ... )` subshell's cd
# ends with it), as hooks/lib/hook-common.sh's hook_each_git_segment tracks it.
base="${HOOK_CWD:-.}"; base=${base//\\//}
last=""; last_base=""
declare -a stack=()
while IFS= read -r seg; do
  case $seg in
    "(") stack+=("$base"); continue ;;
    ")") k=${#stack[@]}
         if [ "$k" -gt 0 ]; then k=$((k - 1)); base=${stack[$k]}; unset "stack[$k]"; fi
         continue ;;
  esac
  c=""
  case $seg in *cd*|*pushd*) c=$(hook_cd_target "$seg") ;; esac
  if [ -n "$c" ]; then
    c=${c//\\//}
    case $c in /*|[A-Za-z]:/*) base=$c ;; *) base="${base%/}/$c" ;; esac
    last=""; continue
  fi
  last=$seg; last_base=$base
done < <(hook_segments "$HOOK_COMMAND")
[ -n "$last" ] || exit 0

hook_words "$last"
if ! trr_builtin; then
  hook_words "$last"
  trr_profile_prefixes
  [ -n "$TRR_PREFIXES" ] || exit 0
  hook_words "$last"
  trr_profile_match || exit 0
fi

hook_words "$last"
# A runner asked to print instead of run tests (IS IT A TEST RUN, CR-1).
for w in "${HOOK_WORDS[@]}"; do
  case $w in --version|--help|--collect-only|--co|--listTests|--list-tests) exit 0 ;; esac
done
# pytest's "no test ran" exits (NO TEST RAN, BUG-302).
if [ "$result" = fail ]; then
  case $TRR_RUNNER in
    pytest|py.test)
      code=${HOOK_ERROR#Exit code }; code=${code%%[!0-9]*}
      case $code in 4|5) exit 0 ;; esac ;;
  esac
fi

# WHICH TASK: the work tree of a `cd`, else of the first absolute path word that lies in one.
top=""
for w in "${HOOK_WORDS[@]}"; do
  w=${w#--*=}; w=${w//\\//}
  case $w in /*|[A-Za-z]:/*) ;; *) continue ;; esac
  [ -e "$w" ] || continue
  [ -d "$w" ] || w=${w%/*}
  top=$(git -C "$w" rev-parse --show-toplevel 2>/dev/null) && break
  top=""
done
[ -n "$top" ] || top=$(git -C "$last_base" rev-parse --show-toplevel 2>/dev/null) || exit 0
[ -n "$top" ] || exit 0

# shellcheck source=../scripts/lib/task-branch.sh
. "$HERE/../scripts/lib/task-branch.sh"
tb_load 2>/dev/null || exit 0
branch=$(git -C "$top" branch --show-current 2>/dev/null)
[ -n "$branch" ] || exit 0
case "$branch" in
  sparkle/bug-hunt-*) slug=${branch#sparkle/} ;;
  *) slug=$(tb_slug_of "$branch" 2>/dev/null) || exit 0 ;;
esac
case "$slug" in ""|*[!a-z0-9-]*) exit 0 ;; esac

# shellcheck source=../scripts/lib/code-hash.sh
. "$HERE/../scripts/lib/code-hash.sh"
hash=$(code_hash_worktree "$top") || exit 0

agent="${HOOK_AGENT_TYPE#sparkle:}"
[ -n "$agent" ] || agent=main
case "$agent" in *[!A-Za-z0-9_.:-]*) agent=unknown ;; esac

common=$(git -C "$top" rev-parse --git-common-dir 2>/dev/null) || exit 0
case "$common" in /*|[A-Za-z]:*) ;; *) common="$top/$common" ;; esac

cmd=${HOOK_COMMAND//$'\t'/ }; cmd=${cmd//$'\n'/ }; cmd=${cmd//$'\r'/ }
printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date +%s)" "$agent" "$slug" "$result" "$hash" "${cmd:0:300}" \
  >> "$common/sparkle-test-runs.log" 2>/dev/null
exit 0
