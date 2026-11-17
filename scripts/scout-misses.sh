#!/usr/bin/env bash
# Did a task's context use miss its budget or Scout's estimate? (ROADMAP.md Phase 89)
#
# It reads numbers already recorded and adds no telemetry path: the usage lines
# scripts/closeout-usage.sh put in a close-out's ## Metadata, the task's `model` in Scout's
# graph, and context_budget_<model> in the sparkle-config.md on origin/HEAD, read as
# scripts/scout-graph-check.sh's `budget` check reads it (docs/quality-programme-design.md § Scout's context budget comes from origin/HEAD). No model
# decides anything here.
#
# Two modes, one decision:
#
#   scout-misses.sh [--root <dir>] [--ref <ref>] --closeout <file>
#     The warning. /sparkle:close runs it on the close-out it just wrote and copies the lines
#     into its report. It warns and carries on. The hard stop is Phase 43's.
#
#   scout-misses.sh [--root <dir>] [--ref <ref>]
#     The scouting report. context/scout.md § Trace adds its output to the Scout agent's prompt. It
#     prints nothing when there is nothing to report, so the prompt is then what it always was.
#     The instructions travel with the data, in the first lines of the output.
#
#     --root <dir>  the repository (default: git top level of the current directory)
#     --ref <ref>   where close-outs and graphs are read from (default: HEAD). Callers pass
#                   the metadata branch. The working tree is not read. The budgets are not
#                   read from it either: they come from origin/HEAD, as in the gate, so the
#                   warning and the graph gate's `budget` check cannot disagree about a task's budget (BUG-202).
#
# What counts as a miss. The 2x, the 100000 and the budget's "over, not at" are judgment, set
# before any real task ran:
#   over-budget     peak context is above the budget (exactly on it is within, as in the graph gate's `budget` check)
#   under-estimate  peak context is at least 2x the estimate, and at least 100000 tokens away
#   over-estimate   peak context is at most 0.5x the estimate, and at least 100000 tokens away
# The gap floor is there because a session's start-up cost is not in a small task's estimate,
# so a small task would double its estimate with nothing wrong. 100000 is a quarter of the
# default budget.
#
# What cannot be judged is said, and is neither a miss nor a pass:
#   - Peak context `unknown`, absent, or anything but a whole number.
#   - An over-estimate when Tokens source does not say `not found: none`: a session's
#     transcript is missing, so the peak may be too low. High peaks are still believed.
#
# What the numbers do not support (closeout-usage.sh's header has the full list): they count one
# clone's sessions, and a session shared with another task counts in full for both, so an
# under-estimate or an over-budget can belong partly to the other task.
#
# Only whole numbers and [a-z0-9-] names are ever printed, and only from ## Metadata lines of
# exactly the shape closeout-usage.sh writes. A close-out is model-written and may hold pasted
# output, so none of its prose may reach Scout's prompt.
#
# The report's bound, enforced below by MAX_SHOWN and MAX_READ: the newest 5 misses among the
# newest 30 task close-outs, newest first by the commit that added the file. A close-out counts
# when its `- Feature:` graph lists its task, which leaves out phase close-outs and tasks a
# re-scout removed. It is context for Scout's estimate: not a rule, a gate, or a change to
# `model`, `effort` or context/model-map.md (docs/guiding-principles.md § Label).
#
# A session that ran more than one Sparkle command. The peak is the largest context any agent
# reached, so a session that ran this task's close after other commands has a peak that holds
# their context too, and "3x the estimate" would blame the estimate for it. hooks/session-notice.sh
# records each Sparkle command with its session in <git common dir>/sparkle-sessions.log. When
# a session that ran this task also ran another command, the warning's under-estimate line says
# the peak is not comparable instead of giving a multiple, and the re-plan advice and the
# "within limits" line wait for a clean reading. Over budget is still said: the context really
# was that large. With no log (the hook was not installed) nothing changes. The scouting report
# keeps its rows as they are: it reads close-outs from other clones, which have no log here.
#
# Exit 0 = answered, including every miss. 2 = usage error.

set -uo pipefail

die() { printf 'scout-misses: %s\n' "$1" >&2; exit 2; }

MAX_SHOWN=5
MAX_READ=30
MIN_GAP=100000
DEFAULT_BUDGET=400000

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT=""; REF_ARG="HEAD"; CLOSEOUT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --root)     [ $# -ge 2 ] || die "--root requires a directory"; ROOT="$2"; shift 2 ;;
    --ref)      [ $# -ge 2 ] || die "--ref requires a git ref"; REF_ARG="$2"; shift 2 ;;
    --closeout) [ $# -ge 2 ] || die "--closeout requires a file"; CLOSEOUT="$2"; shift 2 ;;
    *) die "unknown argument '$1' — the flags are --root, --ref and --closeout" ;;
  esac
done
if [ -z "$ROOT" ]; then
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository; pass --root"
fi
# A commit id, because Git Bash rewrites an argument like `fix/x:path` before git sees it.
REF=$(git -C "$ROOT" rev-parse --verify --quiet "$REF_ARG^{commit}" 2>/dev/null) \
  || die "not a commit in $ROOT: $REF_ARG"
# shellcheck disable=SC2034  # read by lib/approved-graph.sh, sourced below
WT="$ROOT"
# Callers pass the metadata branch as --ref, so its own tree is where the graph is.
# shellcheck disable=SC2034  # read by lib/approved-graph.sh, sourced below
AG_REF_IS_METADATA=1
# shellcheck source=lib/approved-graph.sh
. "$SCRIPT_DIR/lib/approved-graph.sh"

show_at() {
  local oid
  oid=$(git -C "$ROOT" ls-tree "$REF" -- "$1" 2>/dev/null | awk '$2 == "blob" { print $3 }')
  [ -n "$oid" ] && git -C "$ROOT" cat-file blob "$oid"
}

# The budget is lib/metadata-branch.sh's mb_budget: the reader scripts/scout-graph-check.sh's `budget` check
# uses, from origin/HEAD's config. tests/scripts/scout-misses.test.sh pins the two together.

# read_metadata — stdin: a close-out. Prints, tab-separated: feature, peak, estimate, measured,
# complete. peak is a number, `unknown`, `none` (no such line) or `bad`; feature, estimate and
# measured are - unless well formed; complete is 1 when no session was reported missing.
# The first line of each kind in ## Metadata wins, and nothing outside that section is read.
read_metadata() {
  awk '
    function num(v) { return v ~ /^(0|[1-9][0-9]*)$/ && length(v) <= 12 }
    { sub(/\r$/, "") }
    /^## / { meta = ($0 ~ /^## +Metadata[[:space:]]*$/); next }
    !meta { next }
    /^- Feature: / && feature == "" {
      v = substr($0, 12); feature = (v ~ /^[a-z0-9-]+$/) ? v : "-"
    }
    /^- Peak context: / && peak == "" {
      v = substr($0, 17); peak = num(v) ? v : (v == "unknown" ? "unknown" : "bad")
    }
    /^- Scout estimate: / && est == "" {
      v = substr($0, 19); sub(/ \(peak context [0-9.]+x the estimate\)$/, "", v)
      est = num(v) ? v : "-"
    }
    /^- Scout measured: / && measured == "" {
      v = substr($0, 19); measured = num(v) ? v : "-"
    }
    /^- Tokens source: / && complete == "" {
      complete = index($0, "; not found: none. ") ? 1 : 0
    }
    END {
      printf "%s\t%s\t%s\t%s\t%s\n", (feature == "" ? "-" : feature), (peak == "" ? "none" : peak),
        (est == "" ? "-" : est), (measured == "" ? "-" : measured), (complete == "" ? 0 : complete)
    }'
}

# classify <peak> <estimate or -> <budget or -> <complete>. Sets MISS, a comma-separated list of
# the kinds above or empty, and UNJUDGED=1 when the only thing stopping an over-estimate is a
# session reported missing.
classify() {
  local p="$1" e="$2" b="$3" complete="$4" gap
  MISS=""; UNJUDGED=0
  if [ "$b" != "-" ] && [ "$p" -gt "$b" ]; then MISS="over-budget"; fi
  case "$e" in -|0) return 0 ;; esac
  gap=$((p > e ? p - e : e - p))
  [ "$gap" -ge "$MIN_GAP" ] || return 0
  if [ "$p" -ge "$((e * 2))" ]; then
    MISS="${MISS:+$MISS,}under-estimate"
  elif [ "$((p * 2))" -le "$e" ]; then
    if [ "$complete" = 1 ]; then MISS="${MISS:+$MISS,}over-estimate"; else UNJUDGED=1; fi
  fi
}

# ratio <peak> <estimate> — peak/estimate rounded to two places, as closeout-usage.sh prints it.
ratio() {
  local r=$(( ($1 * 200 + $2) / ($2 * 2) ))
  printf '%d.%02d' "$((r / 100))" "$((r % 100))"
}

# budget_for <slug> <feature> — sets MODEL and BUDGET from the task's graph entry, or returns 1.
# A budget that could not be read (set but not a whole number, or origin/HEAD not set while an
# origin remote is) leaves BUDGET at - and sets BUDGET_BAD=1 and BUDGET_WHY to mb_budget's reason.
# It is never the default then: the `budget` check refuses the same graph, so the warning says it did not check.
budget_for() {
  MODEL=""; BUDGET="-"; BUDGET_BAD=0; BUDGET_WHY=""
  [ "$2" != "-" ] || return 1
  MODEL=$(ag_approved_field "$1" "$2" model 2>/dev/null) || { MODEL=""; return 1; }
  case "$MODEL" in ""|*[!a-z0-9-]*) MODEL=""; return 1 ;; esac
  if mb_budget "$ROOT" "$MODEL" "$DEFAULT_BUDGET"; then BUDGET=$MB_BUDGET; else BUDGET_BAD=1; BUDGET_WHY=$MB_WHY; fi
}

# shared_session <slug> -- 0 when a session that ran a Sparkle command for <slug> ran more than one
# Sparkle command, by hooks/session-notice.sh's record. Silent and 1 when there is no record.
shared_session() {
  local common log
  common=$(git -C "$ROOT" rev-parse --git-common-dir 2>/dev/null) || return 1
  case "$common" in /*|[A-Za-z]:*) ;; *) common="$ROOT/$common" ;; esac
  log="$common/sparkle-sessions.log"
  [ -f "$log" ] || return 1
  awk -F'	' -v slug="$1" '
    $3 == "command" { n[$2]++; if ($5 == slug) mine[$2] = 1 }
    END { for (s in mine) if (n[s] > 1) exit 0; exit 1 }' "$log"
}

LIMITS="Limits: peak context counts this clone's sessions only, and a session shared with another task counts in full for both."

# --- the warning: one close-out -------------------------------------------------------------

if [ -n "$CLOSEOUT" ]; then
  [ -f "$CLOSEOUT" ] || die "close-out not found: $CLOSEOUT"
  name="${CLOSEOUT##*/}"; slug="${name%-closeout.md}"
  case "$name" in *-closeout.md) ;; *) die "not a close-out file name: $name" ;; esac
  case "$slug" in ""|*[!a-z0-9-]*) die "not a task slug: $slug" ;; esac

  IFS=$'\t' read -r feature peak est measured complete < <(read_metadata < "$CLOSEOUT")
  case "$peak" in
    unknown) printf 'Overrun check: %s could not be read: Peak context is unknown. No verdict, neither a miss nor a pass.\n' "$slug"; exit 0 ;;
    none)    printf 'Overrun check: %s could not be read: its ## Metadata has no Peak context line. No verdict, neither a miss nor a pass.\n' "$slug"; exit 0 ;;
    bad)     printf 'Overrun check: %s could not be read: its Peak context is not a whole number. No verdict, neither a miss nor a pass.\n' "$slug"; exit 0 ;;
  esac

  budget_for "$slug" "$feature" || true
  classify "$peak" "$est" "$BUDGET" "$complete"

  NOTCOMP=0
  case ",$MISS," in *,under-estimate,*)
    if shared_session "$slug"; then
      NOTCOMP=1
      MISS=$(printf '%s' ",$MISS," | sed 's/,under-estimate,/,/; s/^,//; s/,$//')
    fi ;;
  esac

  case ",$MISS," in *,over-budget,*)
    printf 'Overrun check: %s went over budget: peak context %s is %s over the %s budget for %s.\n' \
      "$slug" "$peak" "$((peak - BUDGET))" "$BUDGET" "$MODEL" ;;
  esac
  [ "$NOTCOMP" = 0 ] || printf 'Overrun check: %s peak context %s is above the estimate of %s, but its session ran more than one Sparkle command, so the peak is not comparable to the estimate.
' "$slug" "$peak" "$est"
  case ",$MISS," in *,under-estimate,*)
    printf 'Overrun check: %s used more than Scout estimated: peak context %s is %sx the estimate of %s.\n' \
      "$slug" "$peak" "$(ratio "$peak" "$est")" "$est" ;;
  esac
  case ",$MISS," in *,over-estimate,*)
    printf 'Overrun check: %s used less than Scout estimated: peak context %s is %sx the estimate of %s, so a split may have been wasted.\n' \
      "$slug" "$peak" "$(ratio "$peak" "$est")" "$est" ;;
  esac
  if [ "$BUDGET_BAD" = 1 ]; then
    printf 'Overrun check: %s budget not checked: %s.\n' "$slug" "$BUDGET_WHY"
  elif [ "$BUDGET" = "-" ]; then
    printf 'Overrun check: %s budget not checked: no graph lists this task under the feature its close-out names.\n' "$slug"
  fi
  [ "$UNJUDGED" = 0 ] || printf 'Overrun check: %s over-estimate not judged: peak context %s is low against the estimate of %s, but a session was not found, so the peak may be too low.\n' "$slug" "$peak" "$est"

  if [ -n "$MISS" ]; then
    target="<feat-slug>"; [ "$feature" = "-" ] || target="$feature"
    printf 'Overrun check: a re-plan or a re-scout may be needed for the tasks still open (/sparkle:roadmap feature scout %s). The close carries on.\n' "$target"
    printf 'Overrun check: %s\n' "$LIMITS"
  elif [ "$BUDGET" != "-" ] && [ "$UNJUDGED" = 0 ] && [ "$NOTCOMP" = 0 ]; then
    printf 'Overrun check: %s within limits: peak context %s, estimate %s, budget %s.\n' "$slug" "$peak" "$est" "$BUDGET"
  fi
  exit 0
fi

# --- the scouting report: the newest close-outs on REF ----------------------------------------

read_count=0; within=0; missed=0; unreadable=0
rows=()
while IFS= read -r path; do
  [ "$read_count" -lt "$MAX_READ" ] || break
  name="${path##*/}"; slug="${name%-closeout.md}"
  text=$(show_at "$path") || continue
  IFS=$'\t' read -r feature peak est measured complete < <(printf '%s\n' "$text" | read_metadata)
  budget_for "$slug" "$feature" || continue
  read_count=$((read_count + 1))
  case "$peak" in unknown|none|bad) unreadable=$((unreadable + 1)); continue ;; esac
  classify "$peak" "$est" "$BUDGET" "$complete"
  if [ -n "$MISS" ]; then
    missed=$((missed + 1))
    if [ "${#rows[@]}" -lt "$MAX_SHOWN" ]; then
      r="-"; case "$est" in -|0) ;; *) r=$(ratio "$peak" "$est") ;; esac
      rows+=("slug=$slug miss=$MISS peak=$peak estimate=$est ratio=$r measured=$measured budget=$BUDGET")
    fi
  elif [ "$UNJUDGED" = 1 ]; then
    unreadable=$((unreadable + 1))
  else
    within=$((within + 1))
  fi
done < <(git -C "$ROOT" log --format= --name-only --diff-filter=A "$REF" -- .sparkle/completed/ 2>/dev/null \
  | awk '/^\.sparkle\/completed\/[a-z0-9-]+-closeout\.md$/ && !seen[$0]++')

[ "$missed" -gt 0 ] || exit 0

printf 'SCOUTING REPORT: earlier tasks in this repository whose peak context missed their budget or the estimate. Numbers from close-outs, written by scripts/scout-misses.sh.\n'
printf 'Weigh it when you estimate each task'\''s context use. It is context for the estimate: your number still comes from tracing this request, and it says nothing about model or effort.\n'
printf '%s\n' "$LIMITS"
printf 'Close-outs read %s: within limits %s, missed %s, could not be judged %s. Newest %s misses:\n' \
  "$read_count" "$within" "$missed" "$unreadable" "${#rows[@]}"
printf '%s\n' "${rows[@]}"
exit 0
