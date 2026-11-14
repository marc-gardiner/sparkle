#!/usr/bin/env bash
# The numbers half of a task's capture (ROADMAP.md Phase 101).
#
# /sparkle:verify ends by writing a short capture of how the task went
# (context/verify/capture.md). The facts in it should not be what the model
# remembers about its own work, so this prints them, read from records that already
# exist: the task file's Trust Ledger and Guard & Recovery Log, the fix loops'
# iteration logs, and the usage lines closeout-usage.sh reads from the transcripts.
# The model writes only the judgment around them.
#
# It prints markdown bullets, one fact per line, for the capture's `## Numbers`:
#
#   - Phases built: <n>; gates approved: <a>/<n>
#   - Verifier: <passing>/<tests>, summed over phases
#   - Mutation: <killed>/<total> killed; <n> not killed; <s> survivor(s) listed in the Trust Ledger
#   - Adversarial tests kept: <n>
#   - Rule violations fixed in-loop: <n>
#   - Guard & Recovery Log: <n> entries
#   - Fix loops: <files> iteration log(s), <n> with a fix applied
#   - Models / Tokens used / Peak context / Scout estimate / Scout measured / Tokens source
#
# "Not killed" is total minus killed: it counts every mutant that lived, equivalent ones and
# duplicates included. "Listed" is the `file:line` entries under the ledger's `survivors:`
# keys, which is what the adversarial verifier judged a real gap. The two differ, and reading
# the first as survivors overstated them (RUN-LOG item 28: 6 not killed, 2 real).
#
# A line whose source is absent says so ("none recorded") rather than printing 0, so
# "nothing happened" and "nothing was looked at" do not read alike.
#
# Usage:
#   capture-facts.sh [--root <dir>] [--graph <file>] <slug> <task-file>
#     --root <dir>    the task's worktree or checkout; where .sparkle/.test-logs is
#                     (default: git top level of the current directory)
#     --graph <file>  the feature's roadmap file holding Scout's tasks: graph, for the
#                     usage lines. Without it they print as "not measured".
#
# Exit 0 = printed, 2 = usage error. There is nothing to fail: it reports.

set -uo pipefail

die() { printf 'capture-facts: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT=""; GRAPH=""; SLUG=""; TASK=""
while [ $# -gt 0 ]; do
  case "$1" in
    --root)  [ $# -ge 2 ] || die "--root requires a directory"; ROOT="$2"; shift 2 ;;
    --graph) [ $# -ge 2 ] || die "--graph requires a file"; GRAPH="$2"; shift 2 ;;
    --*) die "unknown flag '$1' — the flags are --root and --graph" ;;
    *) if [ -z "$SLUG" ]; then SLUG="$1"; elif [ -z "$TASK" ]; then TASK="$1"; else die "too many arguments"; fi; shift ;;
  esac
done
[ -n "$SLUG" ] && [ -n "$TASK" ] || die "usage: capture-facts.sh [--root <dir>] [--graph <file>] <slug> <task-file>"
[ -f "$TASK" ] || die "task file not found: $TASK"
if [ -z "$ROOT" ]; then ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd); fi

# The readers are scripts/lib/task-records.sh's, shared with scripts/sparkle-findings.sh.
# shellcheck source=lib/task-records.sh
. "$SCRIPT_DIR/lib/task-records.sh"

# --- Trust Ledger ------------------------------------------------------------------------
ledger=$(tr_ledger "$TASK")
read -r phases ok cr vers pass tot muts kill mt kept stds fixed <<< "$ledger"

if [ "$phases" -eq 0 ]; then
  printf -- '- Phases built: none recorded (no Trust Ledger block; a task that skipped /sparkle:build has none)\n'
else
  extra=""; [ "$cr" -gt 0 ] && extra="; $cr returned changes-requested"
  printf -- '- Phases built: %s; gates approved: %s/%s%s\n' "$phases" "$ok" "$phases" "$extra"
  if [ "$vers" -gt 0 ]; then printf -- '- Verifier: %s/%s tests passing, summed over phases\n' "$pass" "$tot"
  else printf -- '- Verifier: none recorded\n'; fi
  if [ "$muts" -gt 0 ]; then
    listed=$(tr -d '\r' < "$TASK" | awk '
      BEGIN { re = "[A-Za-z0-9_./-]+:[0-9]+" }
      /^## / { sec = $0; sub(/^## +/, "", sec); sub(/[[:space:]]+$/, "", sec); inl = 0; next }
      sec != "Trust Ledger" { next }
      {
        if ($0 ~ /^[[:space:]]*survivors:/) { inl = 1 }
        else if (!(inl && $0 ~ /^[[:space:]]+-[[:space:]]/ && $0 !~ /^[[:space:]]*-[[:space:]]+phase:/)) { inl = 0; next }
        line = $0; n += gsub(re, "&", line)
      }
      END { print n + 0 }')
    printf -- '- Mutation: %s/%s killed; %s not killed; %s survivor(s) listed in the Trust Ledger\n' "$kill" "$mt" "$((mt - kill))" "$listed"
  else printf -- '- Mutation: none recorded\n'; fi
  printf -- '- Adversarial tests kept: %s\n' "$kept"
  if [ "$stds" -gt 0 ]; then printf -- '- Rule violations fixed in-loop: %s\n' "$fixed"
  else printf -- '- Rule violations fixed in-loop: none recorded\n'; fi
fi

# --- Guard & Recovery Log: one line per commit-guard FAIL (commands/build.md) ---
guard=$(tr_guard_entries "$TASK" | wc -l | tr -d ' ')
if [ "$guard" -eq 0 ]; then
  printf -- '- Guard & Recovery Log: no entries (the commit guard passed every phase first try)\n'
elif [ "$guard" -eq 1 ]; then
  printf -- '- Guard & Recovery Log: 1 entry (read it; each is a miss to root-cause)\n'
else
  printf -- '- Guard & Recovery Log: %s entries (read them; each is a miss to root-cause)\n' "$guard"
fi

# --- Fix loops: the iteration logs in the task's worktree ------------------------------
nlogs=0; nfix=0
while IFS=$'\t' read -r _ fix _; do
  nlogs=$((nlogs + 1))
  [ "$fix" = yes ] && nfix=$((nfix + 1))
done < <(tr_fix_logs "$ROOT")
if [ "$nlogs" -eq 0 ]; then
  printf -- '- Fix loops: no iteration logs found in .sparkle/.test-logs\n'
else
  printf -- '- Fix loops: %s iteration log(s), %s with a fix applied\n' "$nlogs" "$nfix"
fi

# --- Usage: closeout-usage.sh's six lines, unchanged ------------------------------------
if [ -n "$GRAPH" ] && [ -f "$GRAPH" ]; then
  bash "$SCRIPT_DIR/closeout-usage.sh" --root "$ROOT" "$SLUG" "$GRAPH" 2>/dev/null \
    || printf -- '- Tokens used: unknown (closeout-usage.sh could not read %s for %s)\n' "$GRAPH" "$SLUG"
else
  printf -- '- Tokens used: not measured (no Scout graph given for this task)\n'
fi
exit 0
