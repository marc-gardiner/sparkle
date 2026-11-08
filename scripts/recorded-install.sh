#!/usr/bin/env bash
# The recorded install, run once at the start of a scheduled workflow
# (docs/quality-programme-design.md § 53).
#
# A scheduled run starts on a fresh runner with nothing installed, so a test suite that needs its
# dependencies (npm test, bun test, pytest; dotnet test restores its own) fails every run there.
# This runs the Install command the project records in .sparkle/standards.md § Test Execution
# Strategy: the first fenced block under its `#### Install` heading, read by
# lib/test-commands.sh's standards_block, the reader flake-scan.sh uses for the Full Suite block.
# scripts/quality-ci.sh writes the same block, read the same way, into the per-pr workflow's
# install step. It prints; it writes nothing but what the command itself writes.
#
# The two workflows must not install different things. When the checkout has the generated
# .github/workflows/sparkle-quality-per-pr.yml and its install step (lib/test-commands.sh's
# perpr_install_lines) is not the recorded block, the per-pr file is stale: this refuses to run
# either and reads failed, so the scheduled readings that need the install read not covered
# until scripts/quality-ci.sh is run again. No per-pr file: the recorded block alone decides.
#
# The command runs as one `bash -e -c` script from the repo root with no input, as flake-scan.sh
# runs the suite (GitHub's default shell on Linux is `bash -e {0}`,
# https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax). A run that
# does not finish within the timeout is stopped with whatever it started (its own process group,
# as flake-scan.sh and latency-apdex.sh do).
#
# Usage:
#   recorded-install.sh [--timeout <seconds>] <repo>
#       --timeout is 1800 seconds by default (INSTALL_TIMEOUT below).
#       Prints the command's own output, each line prefixed `  | ` so that no line of it can pass
#       for the result line, then exactly one result line, the last:
#         install: ok
#         install: none — <why>      no Install command is recorded (no standards.md, no block,
#                                    or still its placeholder); nothing runs
#         install: failed — <why>    the command exited non-zero, did not finish within the
#                                    timeout, or the per-pr file installs something else
#       scripts/flake-scan.sh --install reads that line: ok and none go on, anything else makes
#       its reading not covered.
#       Exit 0 for ok or none, 1 for failed, 2 on a usage error.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.

set -uo pipefail

INSTALL_TIMEOUT=1800
PERPR=".github/workflows/sparkle-quality-per-pr.yml"

die() { printf 'recorded-install: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/test-commands.sh
. "$SCRIPT_DIR/lib/test-commands.sh"

USAGE="usage: recorded-install.sh [--timeout <seconds>] <repo>"
ROOT="" TIMEOUT="$INSTALL_TIMEOUT"
while [ $# -gt 0 ]; do
  case "$1" in
    --timeout)
      [ $# -ge 2 ] && [[ "$2" =~ ^[1-9][0-9]*$ ]] || die "--timeout takes a whole number of seconds above 0"
      TIMEOUT="$2"; shift 2 ;;
    -*) die "unknown flag '$1' — the one flag is --timeout; there is no override" ;;
    *) [ -z "$ROOT" ] || die "one repo only — $USAGE"; ROOT="$1"; shift ;;
  esac
done
[ -n "$ROOT" ] || die "$USAGE"
[ -d "$ROOT" ] || die "not a directory: $ROOT"
ROOT=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || die "not a git repository: $ROOT"

failed() { printf 'install: failed — %s\n' "$1"; exit 1; }

cmds=$(standards_block "$ROOT/.sparkle/standards.md" Install)
if [ -f "$ROOT/$PERPR" ] && [ "$(perpr_install_lines < "$ROOT/$PERPR")" != "$cmds" ]; then
  failed "$PERPR installs something other than the Install block .sparkle/standards.md records, so the two workflows would install different things; run scripts/quality-ci.sh again"
fi
if [ -z "$cmds" ]; then
  printf 'install: none — no Install command in .sparkle/standards.md § Test Execution Strategy (absent, or still its placeholder)\n'
  exit 0
fi

out=$(mktemp "${TMPDIR:-/tmp}/install-out.XXXXXX") || die "cannot make a temp file"
flag=$(mktemp -u "${TMPDIR:-/tmp}/install-timedout.XXXXXX")
trap 'rm -f "$out" "$flag"' EXIT

# The command and the watchdog each get a process group of their own (set -m), so a timeout
# stops what the command started too, and stopping the watchdog stops its sleep.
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

tr -d '\r' < "$out" | sed 's/^/  | /'
[ ! -e "$flag" ] || failed "did not finish within ${TIMEOUT}s and was stopped"
[ "$RC" -eq 0 ] || failed "exit $RC"
printf 'install: ok\n'
