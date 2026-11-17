# shellcheck shell=bash
# tech-debt-freshness's second checker: is known debt shrinking? (ROADMAP.md Phase 87 Wave 3a;
# docs/quality-programme-design.md § The tech-debt trend, nightly). Sourced by scripts/dependency-audit.sh, which runs it
# beside the first half (scripts/lib/deps-dev.sh: are dependencies current); never run on its
# own. Needs scripts/lib/readings.sh sourced first. The registry names this file as a checker
# because one checker path belongs to one dimension (scripts/quality-registry-check.sh's `shared` check), and
# scripts/structure-scan.sh, which does the counting, is readability-complexity's.
#
# The debt count is scripts/structure-scan.sh's own two numbers from a snapshot of the repo:
# TODO_MARKERS (lines holding TODO, FIXME, HACK or XXX in tracked source files) plus LARGE_FILES
# (tracked non-test source files over its SOURCE_LINE_LIMIT, 500 lines by default). Nothing here
# counts a second way.
#
# "Shrinking" (Marc chose 2026-11-08): the count is no higher than it was about 30 days ago. The
# reading it is compared with is the stored tech-debt-freshness line on the sparkle-readings
# branch whose date is the latest one on or before <as-of> minus DT_WINDOW days (the later line
# when two share that date), among the lines that carry a `debt=` count, whatever their result:
# a `not covered` night still counted the debt. No such line is no reading, never a pass.
#
#   dt_now <repo>                     DT_DEBT DT_TODO DT_LARGE DT_LIMIT, from structure-scan.sh;
#                                     returns 1 with DT_WHY when it cannot measure
#   dt_branch <repo>                  DT_REF, the commit to read the readings branch at: with an
#                                     origin remote, its sparkle-readings tip, fetched (a CI
#                                     checkout fetches one commit of one branch, so the branch is
#                                     not there until fetched); with none, the local branch.
#                                     Returns 1 with DT_WHY when there is none or it cannot be read
#   dt_then <repo> <commit> <as-of>   DT_THEN DT_THEN_DATE DT_THEN_RUN DT_THEN_AGE, the reading to
#                                     compare with; returns 1 with DT_WHY when there is none, or a
#                                     line on the branch cannot be read

DT_WINDOW=30
DT_ID="tech-debt-freshness"
DT_SCAN="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/structure-scan.sh"

# shellcheck disable=SC2034  # DT_* are read by the script that sources this
dt_now() {
  local out rc
  DT_DEBT="" DT_TODO="" DT_LARGE="" DT_LIMIT="" DT_WHY=""
  out=$(bash "$DT_SCAN" "$1" 2>&1 < /dev/null); rc=$?
  out=$(printf '%s\n' "$out" | tr -d '\r')
  if [ "$rc" -ne 0 ]; then
    DT_WHY="scripts/structure-scan.sh could not count the debt (exit $rc): $(printf '%s\n' "$out" | grep -v '^[[:space:]]*$' | tail -n 1)"
    return 1
  fi
  DT_TODO=$(printf '%s\n' "$out" | sed -n 's/^TODO_MARKERS=//p' | head -n 1)
  DT_LARGE=$(printf '%s\n' "$out" | sed -n 's/^LARGE_FILES=//p' | head -n 1)
  DT_LIMIT=$(printf '%s\n' "$out" | sed -n 's/^SOURCE_LINE_LIMIT=//p' | head -n 1)
  if ! [[ "$DT_TODO" =~ ^[0-9]+$ && "$DT_LARGE" =~ ^[0-9]+$ && "$DT_LIMIT" =~ ^[0-9]+$ ]]; then
    DT_WHY="scripts/structure-scan.sh printed no TODO_MARKERS, LARGE_FILES or SOURCE_LINE_LIMIT number"
    return 1
  fi
  DT_DEBT=$((10#$DT_TODO + 10#$DT_LARGE))
}

# shellcheck disable=SC2034
dt_branch() {
  local ref="refs/heads/$READINGS_BRANCH" out rc
  DT_REF="" DT_WHY=""
  if git -C "$1" remote get-url origin > /dev/null 2>&1; then
    out=$(git -C "$1" ls-remote --exit-code origin "$ref" 2>/dev/null < /dev/null); rc=$?
    case "$rc" in
      0) ;;
      2) DT_WHY="origin has no $READINGS_BRANCH branch yet, so there is no stored reading to compare with"; return 1 ;;
      *) DT_WHY="cannot reach origin to read $READINGS_BRANCH (git ls-remote exit $rc)"; return 1 ;;
    esac
    if ! git -C "$1" fetch --quiet --no-tags origin "+$ref:refs/remotes/origin/$READINGS_BRANCH" > /dev/null 2>&1 < /dev/null; then
      DT_WHY="cannot fetch $READINGS_BRANCH from origin"; return 1
    fi
    DT_REF="${out%%[[:space:]]*}"
  else
    DT_REF=$(git -C "$1" rev-parse --verify --quiet "$ref^{commit}" 2>/dev/null) \
      || { DT_REF=""; DT_WHY="no $READINGS_BRANCH branch (and no origin remote), so there is no stored reading to compare with"; return 1; }
  fi
  git -C "$1" cat-file -e "$DT_REF^{commit}" 2>/dev/null || { DT_WHY="$READINGS_BRANCH's tip $DT_REF cannot be read"; DT_REF=""; return 1; }
}

# shellcheck disable=SC2034
dt_then() {
  local body l n=0 as cut day best=-1 v path="$READINGS_DIR/$DT_ID.tsv"
  DT_THEN="" DT_THEN_DATE="" DT_THEN_RUN="" DT_THEN_AGE="" DT_WHY=""
  body=$(git -C "$1" show "$2:$path" 2>/dev/null) \
    || { DT_WHY="no $DT_ID reading on $READINGS_BRANCH yet, so there is no stored reading to compare with"; return 1; }
  as=$(readings_days "$3"); cut=$((as - DT_WINDOW))
  while IFS= read -r l; do
    n=$((n + 1))
    l="${l%$'\r'}"
    [ -n "$l" ] || continue
    readings_split "$l" || { DT_WHY="$READINGS_BRANCH:$path line $n cannot be read: $RL_WHY"; return 1; }
    [ "$RL_ID" = "$DT_ID" ] || { DT_WHY="$READINGS_BRANCH:$path line $n is for $RL_ID"; return 1; }
    day=$(readings_days "$RL_DATE")
    [ "$day" -le "$cut" ] && [ "$day" -ge "$best" ] || continue
    v=$(readings_count "$RL_COUNTS" debt) || continue
    best=$day DT_THEN=$v DT_THEN_DATE=$RL_DATE DT_THEN_RUN=$RL_RUN
  done <<< "$body"
  if [ -z "$DT_THEN" ]; then
    DT_WHY="no stored reading with a debt count from $DT_WINDOW or more days before $3, so there is nothing to compare with yet"
    return 1
  fi
  DT_THEN_AGE=$((as - best))
}
