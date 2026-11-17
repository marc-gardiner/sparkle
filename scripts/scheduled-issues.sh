#!/usr/bin/env bash
# The issue step: one GitHub issue per dimension a scheduled run failed (ROADMAP.md Phase 87
# Wave 3b item 1d; docs/quality-programme-design.md § The CI generator and § A failed scheduled run opens an issue).
#
# A nightly or weekly run that fails goes red on the default branch, where nobody looks, so docs/quality-programme-design.md § The CI generator
# decided a failed scheduled run reports in an issue: one per failing dimension, a repeat failure
# adds to the open issue rather than opening a new one, and the next passing run closes it. The
# generated scheduled workflow (scripts/quality-ci.sh) runs this as its last step, after
# scripts/readings-record.sh, from the same pinned Sparkle checkout, over the same checker output.
#
# Which readings open an issue: the ones that turn the run red. An enforce reading that is `fail`
# or `not covered — ...`, and any id whose evidence line is missing from the output or not in
# the shape docs/quality-programme-design.md § Evidence lines gives (readings-record.sh refuses those, so the run is red too). An advise reading never
# opens one, as it never turns the run red (docs/quality-programme-design.md § Does advise ever block), and a skipped reading neither.
# A `pass` reading closes every open issue for its dimension. Anything else leaves an open issue
# as it is.
#
# How an issue is found again: by its title, exactly, among the repository's open issues:
#   sparkle quality: <id> failing on its scheduled run
# No label: a label must exist before an issue can carry it, and this never changes the
# repository beyond the issues it opens. The cadence is in the body, not the title, so a
# dimension moved from nightly to weekly still finds its issue.
#
# What it calls, with the gh CLI (GH_TOKEN and GH_REPO from the workflow step's env):
#   gh issue list --state open --limit 1000 --json number,title --jq <number TAB title per line>
#     once, before anything else
#   gh issue create --title <title> --body <body>        a failure with no open issue
#   gh issue comment <number> --body <body>              a failure with one open: the oldest
#   gh issue close <number> --comment <body>             a pass: each open one
# The body names the reading (the evidence line, or why there is none), the run's link, its date,
# its cadence and the commit measured (HEAD of the current checkout).
#
# Usage, from the project root:
#   scheduled-issues.sh --cadence <nightly|weekly> --date <YYYY-MM-DD> --run <run-id> --url <run-url>
#                       --from <file> [--from <file>...] <id>...
#     --cadence the scheduled file's cadence, written in the body
#     --date    the run's UTC date, passed in, never read from a clock (as readings-record.sh)
#     --run     the run id, as readings-record.sh takes it
#     --url     the run's page, https://...
#     --from    a file holding the checker's output; more than one is read as one. A file that
#               does not exist is read as empty (the step that writes it did not run), so each
#               of its ids has no evidence line and is a failure
#     <id>      a dimension the run measured
#
# Output: one line per id, in the order given:
#   opened    <id>: <the new issue's URL, as gh prints it>
#   commented <id>: #<n> (still failing)
#   closed    <id>: #<n> (passing again)
#   no issue  <id>: <result> (<why nothing was done>)
#   gh failed <id>: <gh's first error line>     (on stderr)
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = every gh call it needed worked, whatever the readings say: readings-record.sh, not this
# step, decides whether the readings turn the run red. 1 = a gh call failed: the list (nothing
# else is tried, so no duplicate is opened blind) or a create, comment or close (every other id is
# still tried). The step then fails, so a broken issue channel shows as a red run. 2 = usage error,
# nothing called.

set -uo pipefail
export LC_ALL=C

die() { printf 'scheduled-issues: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/readings.sh
. "$SCRIPT_DIR/lib/readings.sh"
# shellcheck source=lib/taxonomy-sets.sh
. "$SCRIPT_DIR/lib/taxonomy-sets.sh"
taxonomy_load_quality "$SCRIPT_DIR/../context/canonical-taxonomy.md" "scheduled-issues" || exit 2

USAGE="usage: scheduled-issues.sh --cadence <nightly|weekly> --date <YYYY-MM-DD> --run <run-id> --url <run-url> --from <file> [--from <file>...] <id>..."
CADENCE="" DATE="" RUN="" URL="" FROMS=() IDS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --cadence|--date|--run|--url|--from)
      [ $# -ge 2 ] && [ -n "$2" ] || die "$1 takes a value. $USAGE"
      case "$1" in
        --cadence) CADENCE="$2" ;; --date) DATE="$2" ;; --run) RUN="$2" ;; --url) URL="$2" ;;
        --from) FROMS+=("$2") ;;
      esac
      shift 2 ;;
    -*) die "unknown flag '$1' — the flags are --cadence, --date, --run, --url and --from; there is no override. $USAGE" ;;
    *) IDS+=("$1"); shift ;;
  esac
done
[ -n "$CADENCE" ] && [ -n "$DATE" ] && [ -n "$RUN" ] && [ -n "$URL" ] && [ "${#FROMS[@]}" -gt 0 ] && [ "${#IDS[@]}" -gt 0 ] || die "$USAGE"
case "$CADENCE" in nightly|weekly) ;; *) die "--cadence '$CADENCE' is not nightly or weekly" ;; esac
readings_date_ok "$DATE" || die "--date '$DATE' is not a real date written YYYY-MM-DD"
readings_run_ok "$RUN" || die "--run '$RUN' is not a run id (1 to 64 letters, digits, '.', '-' or '_')"
[[ "$URL" =~ ^https://[^[:space:]]+$ ]] || die "--url '$URL' is not an https:// address"
declare -A WANT=()
for id in "${IDS[@]}"; do
  taxonomy_in_list "$id" QUALITY_IDS || die "unknown dimension '$id' — the ids are taxonomy://QUALITY_DIMENSIONS"
  [ -z "${WANT[$id]+x}" ] || die "$id is named twice"
  WANT[$id]=1
done
git rev-parse --is-inside-work-tree > /dev/null 2>&1 || die "not a git checkout — run from the project root"
COMMIT=$(git rev-parse --verify --quiet 'HEAD^{commit}') || die "the checkout has no commit to say what was measured"

# --- the readings: one per id, or why there is none --------------------------------------
MISSING=()
for f in "${FROMS[@]}"; do [ -f "$f" ] || MISSING+=("$f"); done
declare -A LINE_OF=() BAD_OF=()
while IFS= read -r l || [ -n "$l" ]; do
  l="${l%$'\r'}"
  [[ "$l" == *" | "* ]] || continue
  first="${l%% | *}"
  [ -n "${WANT[$first]+x}" ] || continue
  if [ -n "${LINE_OF[$first]+x}" ] || [ -n "${BAD_OF[$first]+x}" ]; then
    unset 'LINE_OF[$first]'
    BAD_OF[$first]="two evidence lines for $first in the checker's output, so no reading was recorded"
    continue
  fi
  if readings_evidence_split "$l"; then LINE_OF[$first]="$l"
  else BAD_OF[$first]="the evidence line for $first cannot be read ($RL_WHY), so no reading was recorded"; fi
done < <(for f in "${FROMS[@]}"; do [ ! -f "$f" ] || cat "$f"; done)

# --- the open issues, listed once ----------------------------------------------------------
ERR=$(mktemp "${TMPDIR:-/tmp}/scheduled-issues.XXXXXX") || die "cannot make a temporary file"
trap 'rm -f "$ERR"' EXIT
first_err() { tr -d '\r' < "$ERR" | grep -v '^[[:space:]]*$' | head -n 1; }

# shellcheck disable=SC2016  # a jq program, not a shell expansion
if ! OPEN=$(gh issue list --state open --limit 1000 --json number,title --jq '.[] | "\(.number)\t\(.title)"' < /dev/null 2> "$ERR"); then
  printf 'gh failed: cannot list the open issues (%s) — no issue was opened, commented on or closed\n' "$(first_err)" >&2
  exit 1
fi

title_of() { printf 'sparkle quality: %s failing on its scheduled run' "$1"; }

# open_for <id> -- the numbers of the open issues titled for <id>, oldest (lowest) first.
open_for() {
  local t n rest
  t=$(title_of "$1")
  while IFS=$'\t' read -r n rest; do
    [[ "$n" =~ ^[0-9]+$ ]] && [ "$rest" = "$t" ] && printf '%s\n' "$n"
  done <<< "$OPEN" | sort -n
}

facts() {
  printf -- '- reading: %s\n- run: %s (%s, run %s)\n- date: %s\n- commit: `%s`\n' "$1" "$URL" "$CADENCE" "$RUN" "$DATE" "$COMMIT"
}

ex=0
for id in "${IDS[@]}"; do
  reading="" failing=""
  if [ -n "${LINE_OF[$id]+x}" ]; then
    readings_evidence_split "${LINE_OF[$id]}"
    reading="\`${LINE_OF[$id]}\`"
    if [ "$RL_MODE" = enforce ]; then
      case "$RL_RES" in fail|"not covered — "*) failing=1 ;; esac
    fi
    result="$RL_RES"
  else
    why="no evidence line for $id in the checker's output: the checker printed none, or the step that runs it did not run"
    [ "${#MISSING[@]}" -eq 0 ] || why="$why (not written: ${MISSING[*]})"
    [ -z "${BAD_OF[$id]+x}" ] || why="${BAD_OF[$id]}"
    reading="none — $why"
    failing=1 result="no reading"
  fi
  nums=$(open_for "$id")

  if [ -n "$failing" ]; then
    if [ -n "$nums" ]; then
      n=$(printf '%s\n' "$nums" | head -n 1)
      body=$(printf 'Still failing: the %s run on %s.\n\n%s\n' "$CADENCE" "$DATE" "$(facts "$reading")")
      if gh issue comment "$n" --body "$body" < /dev/null > /dev/null 2> "$ERR"; then
        printf 'commented %s: #%s (still failing)\n' "$id" "$n"
      else
        printf 'gh failed %s: cannot comment on #%s (%s)\n' "$id" "$n" "$(first_err)" >&2; ex=1
      fi
    else
      body=$(printf "The %s run on %s did not meet \`%s\`.\n\n%s\n\nSparkle's scheduled workflow opened this issue (Sparkle's docs/quality-programme-design.md § A failed scheduled run opens an issue). Each later run that still fails adds a comment here, and the next run where %s passes closes it. The readings themselves are on the \`%s\` branch.\n" \
        "$CADENCE" "$DATE" "$id" "$(facts "$reading")" "$id" "$READINGS_BRANCH")
      if made=$(gh issue create --title "$(title_of "$id")" --body "$body" < /dev/null 2> "$ERR"); then
        printf 'opened    %s: %s\n' "$id" "$(printf '%s\n' "$made" | tr -d '\r' | grep -v '^[[:space:]]*$' | tail -n 1)"
      else
        printf 'gh failed %s: cannot open an issue (%s)\n' "$id" "$(first_err)" >&2; ex=1
      fi
    fi
  elif [ "$result" = pass ]; then
    if [ -z "$nums" ]; then
      printf 'no issue  %s: pass (none open)\n' "$id"
      continue
    fi
    body=$(printf 'Passing again: the %s run on %s.\n\n%s\n' "$CADENCE" "$DATE" "$(facts "$reading")")
    while IFS= read -r n; do
      if gh issue close "$n" --comment "$body" < /dev/null > /dev/null 2> "$ERR"; then
        printf 'closed    %s: #%s (passing again)\n' "$id" "$n"
      else
        printf 'gh failed %s: cannot close #%s (%s)\n' "$id" "$n" "$(first_err)" >&2; ex=1
      fi
    done <<< "$nums"
  else
    printf 'no issue  %s: %s (%s reading: only an enforced failure opens an issue, only a pass closes one)\n' "$id" "$result" "$RL_MODE"
  fi
done
exit "$ex"
