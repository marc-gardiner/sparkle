#!/usr/bin/env bash
# The pull-request checks, run on this machine instead of GitHub Actions (Marc, 2026-11-10:
# the free plan's Actions minutes ran short). What the PR workflows ran, here:
#
#   linux    the whole suite and shellcheck, in a Docker container built from
#            tests/ci/Dockerfile (Ubuntu 24.04, like ubuntu-latest), on a clone of HEAD
#   windows  the Windows subset (tests/ci/windows-subset.txt), here under Git Bash
#   body     scripts/pr-body-guard.sh over a PR body file, when --body is given
#
# linux and windows run at the same time. Each writes a log; the summary names it.
# Like CI, it tests what is committed: uncommitted changes are not in the clone.
#
# --filter PATTERN runs only `tests/run.sh PATTERN` in the Linux container: no shellcheck, no
# Windows half. It is the way to run a few test files while working; under Git Bash one slow
# file can take 40 minutes, in the container seconds.
#
# Usage: bash tests/pr-checks.sh [--linux-only | --windows-only | --filter PATTERN]
#                                [--body FILE [--base REF]]
# Exit 0 when every check that ran passed, 1 otherwise, 2 on a usage or setup error.
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT" || exit 2

run_linux=1 run_windows=1 body="" base="origin/main" filter="" filtered=0
while [ $# -gt 0 ]; do
  case "$1" in
    --linux-only)   run_windows=0 ;;
    --windows-only) run_linux=0 ;;
    --body)         body="${2:-}"; shift ;;
    --base)         base="${2:-}"; shift ;;
    --filter)       filter="${2:-}"; filtered=1; shift ;;
    -h|--help)      sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "pr-checks: unknown argument '$1'" >&2; exit 2 ;;
  esac
  shift
done
if [ "$filtered" = 1 ]; then
  [ -n "$filter" ] || { echo "pr-checks: --filter needs a pattern (a part of a test file's path)" >&2; exit 2; }
  [ "$run_linux" = 1 ] || { echo "pr-checks: --filter runs in the Linux container; it cannot go with --windows-only" >&2; exit 2; }
  run_windows=0
fi
if [ -n "$body" ] && [ ! -f "$body" ]; then
  echo "pr-checks: no body file at '$body'" >&2; exit 2
fi

LOGS=$(mktemp -d "${TMPDIR:-/tmp}/pr-checks.XXXXXX")
[ -z "$(git status --porcelain --untracked-files=no)" ] ||
  echo "pr-checks: warning: uncommitted changes are not tested (the checks run on HEAD)"
echo "pr-checks: HEAD $(git rev-parse --short HEAD), logs in $LOGS"

linux_pid=""
if [ "$run_linux" = 1 ]; then
  if ! docker info >/dev/null 2>&1; then
    echo "pr-checks: Docker is not running; start Docker Desktop, or pass --windows-only" >&2
    exit 2
  fi
  docker build -q -t sparkle-pr-checks tests/ci >"$LOGS/linux-build.log" 2>&1 || {
    echo "pr-checks: the Docker image did not build; see $LOGS/linux-build.log" >&2; exit 2; }
  # The container clones HEAD from a git bundle, not from this folder: in a git worktree the
  # folder's .git is a pointer to the main checkout's path on this machine, which the container
  # cannot follow ("not a git repository: /src/D:/...").
  git bundle create -q "$LOGS/head.bundle" HEAD 2>"$LOGS/bundle.log" || {
    echo "pr-checks: could not bundle HEAD; see $LOGS/bundle.log" >&2; exit 2; }
  # Git Bash rewrites /src-style arguments into C:/ paths; MSYS_NO_PATHCONV stops that, and
  # `pwd -W` gives Docker the Windows form of the folder. On Linux or macOS plain pwd is right.
  logs_dir=$(cd "$LOGS" && { pwd -W 2>/dev/null || pwd; })
  # The filter goes in as $1 of the container's script: with one, run only the matching test
  # files and stop; without one (an empty $1), the whole suite and then shellcheck.
  (
    MSYS_NO_PATHCONV=1 docker run --rm -v "$logs_dir:/bundle:ro" sparkle-pr-checks bash -c '
      git clone -q /bundle/head.bundle work && cd work || exit 2
      echo "== tests (HEAD $(git rev-parse --short HEAD))${1:+, filter $1}"
      bash tests/run.sh "$1"; t=$?
      if [ -n "$1" ]; then echo "tests exit $t"; exit "$t"; fi
      echo "== shellcheck"
      git ls-files -z "*.sh" | xargs -0 shellcheck -S warning; s=$?
      echo "tests exit $t, shellcheck exit $s"
      [ "$t" = 0 ] && [ "$s" = 0 ]' bash "$filter"
  ) >"$LOGS/linux.log" 2>&1 &
  linux_pid=$!
fi

fail=0
results=()
if [ "$run_windows" = 1 ]; then
  # The subset's files run side by side, up to half this machine's cores (2 to 4 at once: more
  # ran the machine short of memory beside the Linux container).
  # Under Git Bash a file is slow because it starts thousands of processes, so running them
  # one after another left every file waiting behind the slowest. Each file already works in
  # its own mktemp folder. Each writes its own log, and windows.log joins them in the subset's
  # order, so the log reads as it did when they ran in turn.
  wfiles=()
  while IFS= read -r f; do
    case "$f" in ''|'#'*) continue ;; esac
    wfiles+=("$f")
  done < tests/ci/windows-subset.txt
  wjobs=$(( $(nproc 2>/dev/null || echo 4) / 2 ))
  [ "$wjobs" -ge 2 ] || wjobs=2
  [ "$wjobs" -le 4 ] || wjobs=4
  mkdir -p "$LOGS/windows"
  wpids=()
  w_running() { local c=0 p; for p in "${wpids[@]}"; do kill -0 "$p" 2>/dev/null && c=$((c + 1)); done; echo "$c"; }
  # Start the biggest files first (by size, which tracks how long a file runs), so the slowest
  # one is not left to run alone at the end. A filter that is not a file (`python`) goes last.
  worder=$(for i in "${!wfiles[@]}"; do
    s=0; [ -f "${wfiles[$i]}" ] && s=$(wc -c <"${wfiles[$i]}" | tr -d ' ')
    printf '%s %s\n' "$s" "$i"
  done | sort -rn | cut -d' ' -f2)
  for i in $worder; do
    while [ "$(w_running)" -ge "$wjobs" ]; do sleep 1; done
    ( bash tests/run.sh "${wfiles[$i]}" >"$LOGS/windows/$i.log" 2>&1; echo $? >"$LOGS/windows/$i.rc" ) &
    wpids+=("$!")
  done
  for p in "${wpids[@]}"; do wait "$p"; done
  wfail=0
  for i in "${!wfiles[@]}"; do
    cat "$LOGS/windows/$i.log" >>"$LOGS/windows.log"
    if [ "$(cat "$LOGS/windows/$i.rc" 2>/dev/null)" != 0 ]; then
      wfail=1; echo "FAILED: ${wfiles[$i]}" >>"$LOGS/windows.log"
    fi
  done
  if [ "$wfail" = 0 ]; then results+=("ok    windows subset"); else results+=("FAIL  windows subset ($LOGS/windows.log)"); fail=1; fi
fi

if [ -n "$body" ]; then
  if bash scripts/pr-body-guard.sh "$body" "$base" >"$LOGS/body.log" 2>&1; then
    results+=("ok    PR body")
  else
    results+=("FAIL  PR body ($LOGS/body.log)"); fail=1
  fi
fi

if [ -n "$linux_pid" ]; then
  label="linux: tests + shellcheck"
  [ -n "$filter" ] && label="linux: tests matching '$filter'"
  if wait "$linux_pid"; then
    results+=("ok    $label ($(grep -E '^all [0-9]+ passed' "$LOGS/linux.log" | tail -1))")
  else
    # A filtered run is read while working: show the failing cases, not just the log's name.
    [ -n "$filter" ] && grep -E '^  FAIL|failed, [0-9]+ passed|^failing files:|^no test files matched|^fatal:' "$LOGS/linux.log"
    results+=("FAIL  $label ($LOGS/linux.log)"); fail=1
  fi
fi

echo
printf '%s\n' "${results[@]}"
if [ "$fail" = 0 ]; then echo "VERDICT: PASS"; else echo "VERDICT: FAIL"; fi
exit "$fail"
