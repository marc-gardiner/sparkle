#!/usr/bin/env bash
# What a task says about Sparkle itself: a findings file written from records, for Sparkle's
# own roadmap (ROADMAP.md Phase 55, "Sparkle finds its own inefficiencies and workarounds").
#
# Every lesson a task teaches lands in the project (agent-rules/_learned/). This is the one that
# is about Sparkle: a step re-run, a fix loop, a guard that failed, a Scout estimate that missed,
# a kept step with no agent on record. /sparkle:close runs it on every task and commits what it
# prints on the rolling learning PR (context/learning.md § The Sparkle findings file). Nothing is sent anywhere; a human decides whether it reaches the
# Sparkle repo. No model writes or rates a line: every finding is read from a record a script
# or a hook wrote, through the readers the other scripts already use.
#
# Each finding is one line: `- sparkle <version> | <step or file it is about> | <kind> | <fact>`.
# The version is the running plugin's .claude-plugin/plugin.json, so a finding can be matched
# to the Sparkle that produced it after it has been collected.
#
#   kind          read from                                         with
#   guard-fail    the task file's ## Guard & Recovery Log           lib/task-records.sh
#   fix-loop      .sparkle/.test-logs/<loop>-iter-<N>.md            lib/task-records.sh
#   re-dispatch   <git common dir>/sparkle-dispatches.log           (the hook's own format)
#   step-skipped  Scout's approved graph + the dispatch log         lib/approved-graph.sh
#   scout-miss    the close-out's usage lines                       scripts/scout-misses.sh
#   check-fail    <git common dir>/sparkle-check-failures.log       lib/task-records.sh
#
# What each kind counts:
#   guard-fail    each Log entry (commands/build.md: one per commit-guard FAIL or recovery-ladder
#                 firing). Only the phase number, the commit-guard check names after `FAIL` and the
#                 ladder rung are read from it; the rest is model-written and is not copied.
#   fix-loop      each loop with at least one `Fix Applied: yes` log, and the step its
#                 `Trigger:` lines name.
#   re-dispatch   an agent dispatched for the task more often than it is expected to be: the four
#                 build workers once per phase built (the Trust Ledger's phases; a task with no
#                 ledger ran them once), spec-writer-agent once. Agents that
#                 fan out (design, research, E2E, C4) have no expected count and are not judged.
#                 Why it ran again (a fix loop, the standards report check, a lost file) is not
#                 recorded, so no line says why.
#   step-skipped  a quality step Scout's graph keeps whose agent has no dispatch for the task.
#   scout-miss    scout-misses.sh's over-budget, under-estimate and over-estimate lines, as printed.
#   check-fail    each of standards-report-check.sh, investigation-guard.sh and adversarial-guard.sh
#                 that failed for the task: how many runs failed and the rule names (readable, root-cause, kept-clean)
#                 they named. The checks write the log themselves when they exit 1; only the names
#                 are kept, since the rest of their output is free text.
#
# Not read, because nothing records them today: per-agent tokens (closeout-usage.sh prints totals
# only), a check that failed in a clone other than this one, and a step dropped late (the graph
# is not dated against the task's start).
#
# Usage:
#   sparkle-findings.sh [--root <dir>] [--ref <ref>] [--closeout <file>] <slug> <task-file>
#     --root <dir>       the task's worktree or checkout: .sparkle/.test-logs, and the repository
#                        whose dispatch log is read (default: git top level of the current dir)
#     --ref <ref>        the metadata branch, for scout-misses.sh (default: HEAD)
#     --closeout <file>  the close-out just written. Without it, Scout's misses are not checked.
#     <task-file>        the task file, materialized from the task branch (git show ... > file)
#
# Prints the findings file on stdout and `sparkle-findings: <n> finding(s) ...` on stderr, for the
# close's report. A task with no findings still gets the file, with a `- none` line, so a collector
# can tell "nothing found" from "never run".
#
# Exit 0 = printed. 2 = usage error. There is nothing to fail: it reports.

set -uo pipefail

die() { printf 'sparkle-findings: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT=""; REF_ARG="HEAD"; CLOSEOUT=""; SLUG=""; TASK=""
while [ $# -gt 0 ]; do
  case "$1" in
    --root)     [ $# -ge 2 ] || die "--root requires a directory"; ROOT="$2"; shift 2 ;;
    --ref)      [ $# -ge 2 ] || die "--ref requires a git ref"; REF_ARG="$2"; shift 2 ;;
    --closeout) [ $# -ge 2 ] || die "--closeout requires a file"; CLOSEOUT="$2"; shift 2 ;;
    --*) die "unknown flag '$1' — the flags are --root, --ref and --closeout" ;;
    *) if [ -z "$SLUG" ]; then SLUG="$1"; elif [ -z "$TASK" ]; then TASK="$1"; else die "too many arguments"; fi; shift ;;
  esac
done
[ -n "$SLUG" ] && [ -n "$TASK" ] || die "usage: sparkle-findings.sh [--root <dir>] [--ref <ref>] [--closeout <file>] <slug> <task-file>"
case "$SLUG" in *[!a-z0-9-]*) die "not a task slug: $SLUG" ;; esac
[ -f "$TASK" ] || die "task file not found: $TASK"
[ -z "$CLOSEOUT" ] || [ -f "$CLOSEOUT" ] || die "close-out not found: $CLOSEOUT"
if [ -z "$ROOT" ]; then
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository; pass --root"
fi

# shellcheck source=lib/task-records.sh
. "$SCRIPT_DIR/lib/task-records.sh"
# shellcheck disable=SC2034  # read by lib/approved-graph.sh, sourced below
WT="$ROOT"
# shellcheck disable=SC2034  # read by lib/approved-graph.sh, sourced below
REF=HEAD
# shellcheck source=lib/approved-graph.sh
. "$SCRIPT_DIR/lib/approved-graph.sh"

VERSION=$(sed -nE 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"([0-9][0-9A-Za-z.+-]*)".*/\1/p' \
  "$SCRIPT_DIR/../.claude-plugin/plugin.json" 2>/dev/null | head -1)
[ -n "$VERSION" ] || VERSION=unknown

FINDINGS=(); UNCHECKED=()
finding() { FINDINGS+=("- sparkle $VERSION | $1 | $2 | $3"); }
unchecked() { UNCHECKED+=("- $1"); }

# --- guard-fail: the Guard & Recovery Log ----------------------------------------------------
while IFS= read -r entry; do
  phase=$(printf '%s' "$entry" | grep -oE '[Pp]hase[[:space:]]+[0-9]+' | head -1 | grep -oE '[0-9]+')
  checks=$(printf '%s' "$entry" | grep -oE 'FAIL[[:space:]]+(clean-tree|reported-present|no-session-link|workers-dispatched|lenses-delivered|report-agrees|rules-delivered|tests-proven)' | sed -E 's/FAIL[[:space:]]+//' | sort -u | paste -sd, - | sed 's/,/, /g')
  rung=$(printf '%s' "$entry" | sed -nE 's/.*rung[[:space:]]+([1-3]).*/\1/p' | head -1)
  where="phase ${phase:-?}"
  if [ -n "$checks" ]; then
    finding "scripts/commit-guard.sh $checks" guard-fail "$where: commit-guard $checks failed${rung:+, recovery ladder rung $rung}"
  elif [ -n "$rung" ]; then
    finding "commands/build.md § Recovery Ladder" guard-fail "$where: recovery ladder rung $rung fired"
  else
    finding "task file § Guard & Recovery Log" guard-fail "$where: an entry in a shape this script does not read (its text is not copied)"
  fi
done < <(tr_guard_entries "$TASK")

# --- fix-loop: the iteration logs ------------------------------------------------------------
if [ -d "$ROOT/.sparkle/.test-logs" ]; then
  while IFS=$'\t' read -r loop iters fixes steps; do
    [ "$fixes" -gt 0 ] || continue
    case "$steps" in
      "") about="a fix loop (context/iron-law.md)" ;;
      *)  about="build $steps fix loop (context/iron-law.md)" ;;
    esac
    finding "$about" fix-loop "loop $loop: $iters iteration log(s), $fixes with a fix applied"
  done < <(tr_fix_logs "$ROOT" | awk -F'\t' '
    { n[$1]++; if ($2 == "yes") f[$1]++; if ($3 != "-" && !seen[$1, $3]++) s[$1] = s[$1] (s[$1] == "" ? "" : " and ") $3
      if (!($1 in order)) { order[$1] = ++k; name[k] = $1 } }
    END { for (i = 1; i <= k; i++) { l = name[i]; printf "%s\t%d\t%d\t%s\n", l, n[l], f[l] + 0, s[l] } }')
else
  unchecked "fix loops: no .sparkle/.test-logs folder (no loop wrote one, or --root is not the task's worktree)"
fi

# --- re-dispatch and step-skipped: the dispatch log --------------------------------------------
read -r phases _ <<< "$(tr_ledger "$TASK")"
per_task=$(( phases > 0 ? phases : 1 ))

common=$(git -C "$ROOT" rev-parse --git-common-dir 2>/dev/null) || common=""
case "$common" in ""|/*|[A-Za-z]:*) ;; *) common="$ROOT/$common" ;; esac
LOG="${common:+$common/sparkle-dispatches.log}"

# count <agent> -- dispatches of <agent> logged for this task.
count() { awk -F'\t' -v a="$1" -v s="$SLUG" '$2 == a && $3 == s { n++ } END { print n + 0 }' "$LOG"; }

# step_of <agent> -- the step or command an agent belongs to, with its file.
step_of() {
  case "$1" in
    build-tdd-agent)                  printf 'build tests-first (agents/build-tdd-agent.md)' ;;
    build-verifier-agent)             printf 'build verifier (agents/build-verifier-agent.md)' ;;
    build-standards-agent)            printf 'build standards (agents/build-standards-agent.md)' ;;
    build-adversarial-verifier-agent) printf 'build adversarial (agents/build-adversarial-verifier-agent.md)' ;;
    spec-writer-agent)                printf '/sparkle:spec (agents/spec-writer-agent.md)' ;;
  esac
}

if [ -z "$LOG" ] || [ ! -f "$LOG" ]; then
  unchecked "re-dispatches and skipped steps: no dispatch log (the plugin's hooks record it; they need jq)"
else
  for agent in build-tdd-agent build-verifier-agent build-standards-agent build-adversarial-verifier-agent; do
    n=$(count "$agent")
    [ "$n" -gt "$per_task" ] || continue
    finding "$(step_of "$agent")" re-dispatch "$agent dispatched $n times for $per_task phase(s): $((n - per_task)) more than once per phase"
  done
  agent=spec-writer-agent
  n=$(count "$agent")
  if [ "$n" -gt 1 ]; then
    finding "$(step_of "$agent")" re-dispatch "$agent dispatched $n times: $((n - 1)) more than once per task"
  fi

  # step-skipped: which quality steps the task keeps, read as commit-guard's `workers-dispatched` check reads them -- Scout's
  # approved graph first, the task file's own `dropped:` copy only when no graph has the entry.
  feature=$(tr -d '\r' < "$TASK" | ag_frontmatter_value feature)
  case "$feature" in *[!a-z0-9-]*) feature="" ;; esac
  rc=1; dropped=""
  if [ -n "$feature" ]; then
    dropped=$(ag_approved_field "$SLUG" "$feature" dropped 2>/dev/null); rc=$?
  fi
  if [ "$rc" -eq 2 ]; then
    unchecked "skipped steps: Scout's graph was not read: $(mb_why "$ROOT")"
  else
    [ "$rc" -eq 0 ] || dropped=$(tr -d '\r' < "$TASK" | ag_frontmatter_value dropped)
    excused=" $(printf '%s' "$dropped" | ag_excused_steps | tr '\n' ' ') "
    case "$excused" in
      *" build "*) ;;
      *)
        for pair in tests-first:build-tdd-agent verifier:build-verifier-agent \
                    standards:build-standards-agent adversarial:build-adversarial-verifier-agent; do
          step="${pair%%:*}"; agent="${pair#*:}"
          case "$excused" in *" $step "*) continue ;; esac
          [ "$(count "$agent")" -eq 0 ] || continue
          finding "$(step_of "$agent")" step-skipped "the task keeps $step, and no dispatch of $agent is recorded for it"
        done ;;
    esac
  fi
fi

# --- scout-miss: scout-misses.sh on the close-out ----------------------------------------------
if [ -z "$CLOSEOUT" ]; then
  unchecked "Scout's estimate and budget: no close-out given (--closeout)"
else
  while IFS= read -r line; do
    line="${line#Overrun check: }"
    case "$line" in
      *" went over budget: "*|*" used more than Scout estimated: "*|*" used less than Scout estimated: "*)
        finding "Scout's estimate (context/scout.md)" scout-miss "$line" ;;
    esac
  done < <(bash "$SCRIPT_DIR/scout-misses.sh" --root "$ROOT" --ref "$REF_ARG" --closeout "$CLOSEOUT" 2>/dev/null)
fi

# --- check-fail: the three checks' own failure log ------------------------------------------------
while IFS=$'\t' read -r check n ids; do
  [ -n "$check" ] || continue
  finding "scripts/$check.sh" check-fail "failed $n run(s) for this task${ids:+: $ids}"
done < <(tr_check_failures "$ROOT" "$SLUG" | awk -F'\t' '
  { n[$1]++; if ($2 != "-") { n2 = split($2, a, ","); for (i = 1; i <= n2; i++) if (!seen[$1, a[i]]++) ids[$1] = ids[$1] (ids[$1] == "" ? "" : ", ") a[i] }
    if (!($1 in order)) { order[$1] = ++k; name[k] = $1 } }
  END { for (i = 1; i <= k; i++) { c = name[i]; printf "%s\t%d\t%s\n", c, n[c], ids[c] } }')

# --- the file ----------------------------------------------------------------------------------
printf '# Sparkle findings: %s\n\n' "$SLUG"
printf 'Sparkle %s. Written by scripts/sparkle-findings.sh on %s from records on disk; no model wrote or rated a line.\n' \
  "$VERSION" "$(date -u +%Y-%m-%d)"
printf 'Nothing here was sent anywhere. Dispatches and fix-loop logs are this clone'"'"'s only, and why a step ran again is not recorded.\n\n'
printf '## Findings\n\n'
if [ "${#FINDINGS[@]}" -eq 0 ]; then
  printf -- '- none: no guard failure, check failure, fix, re-dispatch, skipped step or Scout miss is on record for %s.\n' "$SLUG"
else
  printf '%s\n' "${FINDINGS[@]}"
fi
if [ "${#UNCHECKED[@]}" -gt 0 ]; then
  printf '\n## Not checked\n\n'
  printf '%s\n' "${UNCHECKED[@]}"
fi
printf 'sparkle-findings: %s finding(s) for %s, %s source(s) not checked\n' \
  "${#FINDINGS[@]}" "$SLUG" "${#UNCHECKED[@]}" >&2
exit 0
