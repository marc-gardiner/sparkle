#!/usr/bin/env bash
# Flake detection: the project's whole test suite run 5 times, and its exit codes compared
# (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md § Flake detection, nightly). flake-detection is
# `nightly` in context/quality-registry.yaml, so nothing runs this per phase: the nightly workflow
# scripts/quality-ci.sh generates runs it, and scripts/readings-record.sh stores its evidence line
# on the sparkle-readings branch (docs/quality-programme-design.md § Scheduled readings get a home). It prints; it writes nothing.
#
# The command is the Full Suite command /sparkle:verify runs (build's verifier runs it only in the last
# phase of a task that drops verify): the first fenced block under
# the `### Full Suite` heading of .sparkle/profile.md § Commands, in the repo
# being read, by lib/profile.sh's profile_command. Its lines that are blank, a # comment or
# a [placeholder] (a `[` with no space after it, so a `[ -f x ]` test is kept) are left out; the
# rest run as one script, `bash -e -c`, from the repo root with no input, so a failing line fails the run
# as it does in the generated per-pr job's run step (GitHub's default shell on Linux is
# `bash -e {0}`, https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax).
# There is no fallback: the verifier's discovery from package.json and the like is a session's
# judgement, and a script does not guess a command.
#
# The install (docs/quality-programme-design.md § One recorded install). A scheduled run starts on a fresh runner, so a suite that needs its
# dependencies installed (npm test, bun test, pytest; dotnet test restores its own) fails every
# run there unless something installs them first. The nightly workflow runs
# scripts/recorded-install.sh before this script, and passes its output as --install. Its last
# line decides: `install: ok` goes on; `install: none — ...` (no Install command recorded) goes
# on, and the red-suite line says nothing was installed; anything else (a failed install, or a
# file missing or with no result line) is not covered, and no run is made. Without --install (a
# hand run, on a machine already set up) nothing is installed, and the red-suite line says so.
#
# The reading (Marc chose 2026-11-08): run the command 5 times; exit code 0 is a pass and any
# other a fail. The measured value is how many runs disagreed with the rest, the smaller of the
# pass and fail counts: 5/0 and 0/5 are 0, 4/1 and 1/4 are 1, 3/2 and 2/3 are 2. Unit count,
# threshold 0 (the effective one), lower is better.
#   - It does not name which test flaked: it compares the suite's exit codes, not its tests.
#   - Five failures are not a flake: they read 0, with a line saying the suite is red. A red
#     suite is the per-pr job's to report (and the verifier's), not this dimension's.
#
# Not covered, never a pass or a flake (exit 2):
#   - a run that does not finish within the timeout, which is then stopped with whatever it
#     started (its process group); no further run is made
#   - a run that exits 126 or 127, the shell's "cannot execute" and "command not found": the
#     command could not be run, which is the runner's problem, not the suite's
#   - no .sparkle/profile.md, or no Full Suite command in it (absent, None, or still the placeholder)
#   - --install given, and its file does not end in `install: ok` or `install: none — ...`
#   - an effective threshold that is not a whole number
# Off reads `not covered — off ...` and n/a `skipped — <reason>`, and nothing runs.
#
# Usage:
#   flake-scan.sh [--quality <quality.md>] [--timeout <seconds>] [--install <file>] <repo>
#       --quality is the project's quality.md, as scripts/quality-evidence.sh takes it (left out:
#       the topology check's own default, .sparkle/quality.md in the current directory).
#       --timeout is per run, 1800 seconds by default (FLAKE_TIMEOUT below): five runs at the
#       limit fit in the 6 hours a GitHub-hosted job may run
#       (https://docs.github.com/en/actions/reference/limits).
#       --install is scripts/recorded-install.sh's output, as above.
#       Prints, in this order:
#         run <n> of 5: exit <code> (pass|fail)        one per run made
#         run <n> of 5: last line: <text>              after a failed run, its last output line
#         run <n> of 5: exit 126|127 — <its last line>  a run that could not run (then not covered)
#         flake: <m> of 5 run(s) disagreed with the rest (<p> passed, <f> failed)
#         flake: every run failed: the suite is red, not flaky ... (...; <install>)   only when f is 5;
#                <install> says the recorded Install command ran first, that none is recorded
#                so nothing was installed, or that the run had no --install
#         flake: not covered — <why>                  instead of the two lines above
#       then the evidence line (docs/quality-programme-design.md § Evidence lines), the last line:
#         flake-detection | <mode> | scripts/flake-scan.sh | <measured> | <threshold> | <result>
#       The suite's own output is never printed whole, so no line it prints can pass for the
#       evidence line readings-record.sh looks for.
#       Exit 0 when the reading passes (or it is off or n/a), 1 when it fails, 2 when it is on and
#       not covered, or on a usage error.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.

set -uo pipefail

FLAKE_RUNS=5
FLAKE_TIMEOUT=1800
ID=flake-detection

die() { printf 'flake-scan: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOPO="$SCRIPT_DIR/quality-topology-check.sh"
# shellcheck source=lib/profile.sh
. "$SCRIPT_DIR/lib/profile.sh"

USAGE="usage: flake-scan.sh [--quality <quality.md>] [--timeout <seconds>] [--install <file>] <repo>"
QUALITY="" ROOT="" TIMEOUT="$FLAKE_TIMEOUT" INSTALL=""
while [ $# -gt 0 ]; do
  case "$1" in
    --quality) [ $# -ge 2 ] && [ -n "$2" ] || die "--quality takes a file"; QUALITY="$2"; shift 2 ;;
    --timeout)
      [ $# -ge 2 ] && [[ "$2" =~ ^[1-9][0-9]*$ ]] || die "--timeout takes a whole number of seconds above 0"
      TIMEOUT="$2"; shift 2 ;;
    --install) [ $# -ge 2 ] && [ -n "$2" ] || die "--install takes a file"; INSTALL="$2"; shift 2 ;;
    -*) die "unknown flag '$1' — the flags are --quality, --timeout and --install; there is no override" ;;
    *) [ -z "$ROOT" ] || die "one repo only — $USAGE"; ROOT="$1"; shift ;;
  esac
done
[ -n "$ROOT" ] || die "$USAGE"
[ -d "$ROOT" ] || die "not a directory: $ROOT"
[ -z "$QUALITY" ] || [ -f "$QUALITY" ] || die "quality.md not found: $QUALITY"
ROOT=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || die "not a git repository: $ROOT"

eff=$(bash "$TOPO" --effective ${QUALITY:+"$QUALITY"} 2>&1 < /dev/null); rc=$?
[ "$rc" -eq 0 ] || die "the project's quality.md fails scripts/quality-topology-check.sh (exit $rc) — run it for the reasons"
row=$(printf '%s\n' "$eff" | tr -d '\r' | awk -F'\t' -v id="$ID" '$1 == id')
[ -n "$row" ] || die "$ID is not in the registry's effective topology"
IFS=$'\t' read -r _ MODE src THR chk _ <<< "$row"
CHK="${chk%%,*}"

# evidence <measured> <result> <exit> -- the last line, then exit.
evidence() { printf '%s | %s | %s | %s | %s | %s\n' "$ID" "$MODE" "$CHK" "$1" "$THR" "$2"; exit "$3"; }
uncovered() { printf 'flake: not covered — %s\n' "$1"; evidence - "not covered — $1" 2; }

case "$MODE" in
  off)
    if [ "$src" = named ]; then why="off in quality.md"; else why="off by default"; fi
    evidence - "not covered — $why" 0 ;;
  "n/a"*) why="${MODE#n/a — }"; MODE=n/a THR=-; evidence - "skipped — $why" 0 ;;
esac

[[ "$THR" =~ ^[0-9]+$ ]] || uncovered "the effective threshold '$THR' is not a whole number of runs"

# --- the command --------------------------------------------------------------------------
STD="$ROOT/.sparkle/profile.md"
[ -f "$STD" ] || uncovered "no .sparkle/profile.md, so no Full Suite command is recorded (§ Commands)"
cmds=$(profile_command "$STD" "Full Suite")
[ -n "$cmds" ] || uncovered "no Full Suite command in .sparkle/profile.md § Commands (absent, None, or still its placeholder)"

# --- the install (docs/quality-programme-design.md § One recorded install) ---------------------------------------------------------------------
# INST: ok (the recorded Install command ran first), none (none is recorded), or unrun (no
# --install: a hand run). Only the red-suite line reads it.
if [ -n "$INSTALL" ]; then
  il=$(tr -d '\r' < "$INSTALL" 2>/dev/null | grep -av '^[[:space:]]*$' | tail -n 1)
  case "$il" in
    "install: ok") INST=ok ;;
    "install: none — "*) INST=none ;;
    "install: failed — "*) uncovered "the recorded Install command did not succeed (${il#install: failed — }), so the suite was not run" ;;
    *) uncovered "no install result in $INSTALL (scripts/recorded-install.sh's last line), so the suite was not run" ;;
  esac
elif [ -z "$(profile_command "$STD" Install)" ]; then INST=none
else INST=unrun
fi
case "$INST" in
  ok) NOTE="the recorded Install command ran first" ;;
  none) NOTE="no Install command is recorded in .sparkle/profile.md § Commands, so nothing was installed first, and on a fresh runner a suite that needs its dependencies fails every run" ;;
  *) NOTE="run without --install, so the recorded Install command was not run first" ;;
esac

out=$(mktemp "${TMPDIR:-/tmp}/flake-out.XXXXXX") || die "cannot make a temp file"
flag=$(mktemp -u "${TMPDIR:-/tmp}/flake-timedout.XXXXXX")
trap 'rm -f "$out" "$flag"' EXIT

# run_once -- one run of the command; sets RC, and leaves $flag behind when it timed out. The
# command and the watchdog each get a process group of their own (set -m), so a timeout stops
# what the command started too, and stopping the watchdog stops its sleep (as latency-apdex.sh).
run_once() {
  local pid wd
  rm -f "$flag"
  set -m
  (cd "$ROOT" && exec bash -e -c "$cmds") > "$out" 2>&1 < /dev/null &
  pid=$!
  ( sleep "$TIMEOUT"; : > "$flag"; kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null
    sleep 2; kill -KILL -- "-$pid" 2>/dev/null ) > /dev/null 2>&1 &
  wd=$!
  set +m
  wait "$pid"; RC=$?
  kill -TERM -- "-$wd" 2>/dev/null || kill -TERM "$wd" 2>/dev/null
  wait "$wd" 2>/dev/null
}

# last_line -- the run's last line that is not blank.
last_line() { tr -d '\r' < "$out" | grep -av '^[[:space:]]*$' | tail -n 1; }

PASS=0 FAIL=0
for ((i = 1; i <= FLAKE_RUNS; i++)); do
  run_once
  [ ! -e "$flag" ] || uncovered "run $i of $FLAKE_RUNS did not finish within ${TIMEOUT}s and was stopped: a hung run is neither a pass nor a flake"
  case "$RC" in
    126|127)
      printf 'run %d of %d: exit %d — %s\n' "$i" "$FLAKE_RUNS" "$RC" "$(last_line)"
      uncovered "the Full Suite command could not be run (exit $RC on run $i: the shell could not find or execute it)" ;;
  esac
  if [ "$RC" -eq 0 ]; then
    PASS=$((PASS + 1)); printf 'run %d of %d: exit 0 (pass)\n' "$i" "$FLAKE_RUNS"
  else
    FAIL=$((FAIL + 1)); printf 'run %d of %d: exit %d (fail)\n' "$i" "$FLAKE_RUNS" "$RC"
    l=$(last_line); [ -z "$l" ] || printf 'run %d of %d: last line: %s\n' "$i" "$FLAKE_RUNS" "$l"
  fi
done

M=$PASS; [ "$FAIL" -ge "$PASS" ] || M=$FAIL
printf 'flake: %d of %d run(s) disagreed with the rest (%d passed, %d failed)\n' "$M" "$FLAKE_RUNS" "$PASS" "$FAIL"
[ "$FAIL" -ne "$FLAKE_RUNS" ] \
  || printf 'flake: every run failed: the suite is red, not flaky, so this reads 0 (a red suite is the per-pr job'"'"'s to report; %s)\n' "$NOTE"
if [ "$M" -le "$THR" ]; then evidence "$M" pass 0; else evidence "$M" fail 1; fi
