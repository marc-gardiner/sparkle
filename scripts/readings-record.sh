#!/usr/bin/env bash
# The record step: appends one scheduled run's readings to the sparkle-readings branch and
# pushes it (ROADMAP.md Phase 87 Wave 3b item 1b; docs/quality-programme-design.md § Scheduled readings get a home).
#
# A nightly or weekly run has no task file to hold its reading, so its readings go on their own
# branch, sparkle-readings: an orphan branch, never protected and never merged anywhere, one
# file per dimension, readings/<id>.tsv. The generated scheduled workflow
# (scripts/quality-ci.sh) runs each checker, then this, once, at the end of the run.
# scripts/quality-profile.sh reads the branch with plain git. The line format and the branch
# name are scripts/lib/readings.sh's.
#
# For each <id> given, it takes the one evidence line for <id> that the checker printed into a
# --from file (the shape docs/quality-programme-design.md § Evidence lines gives: `<id> | <mode> | <checker> | <measured> | <threshold> | <result>`), puts
# the run's date, its run id and the commit it measured (HEAD of the current checkout) in front,
# and appends it to readings/<id>.tsv. Every line it was given is recorded, `not covered` ones
# too: the profile counts only pass and fail as readings, and a missing night shows as stale.
# When the checker also printed a `<id> counts: <key>=<n> ...` line (at most one per id), its
# counts go on the end of the stored line, after a tab: the raw numbers a later run compares
# against (tech-debt-freshness's debt count, docs/quality-programme-design.md § The tech-debt trend, nightly).
#
# How it writes. Without touching the working tree or the current branch: it fetches the
# branch's tip from origin, builds the new commit on top of it with a temporary index (git
# read-tree, update-index, write-tree, commit-tree), and pushes that commit to
# refs/heads/sparkle-readings. Never a force push. When the push is refused because another run
# pushed first, it fetches the new tip and appends again on top of it: the same as a rebase of
# an append, and it cannot conflict, since it only adds lines at the end of a file. It tries 5
# times. It never pushes any other ref, so it never touches a protected branch (context/branch-routing.md); a project that protects every branch with a wildcard rule
# refuses the push, and this fails loudly.
#
# Usage, from the project root:
#   readings-record.sh --date <YYYY-MM-DD> --run <run-id> --from <file> [--from <file>...] <id>...
#     --date  the run's UTC date. Passed in, never read from a clock: the caller decides it
#             (the generated workflow passes `date -u +%Y-%m-%d`), so a test can replay a day.
#     --run   the run id: the workflow passes github.run_id; by hand, any name made of letters,
#             digits, '.', '-' and '_'
#     --from  a file holding the checker's output; more than one is read as one
#     <id>    a dimension to record; its line must appear exactly once across the --from files
#
# Refusals (exit 2, nothing pushed): a usage error; an id not in taxonomy://QUALITY_DIMENSIONS;
# no line, or two lines, for an id; a line not in the shape docs/quality-programme-design.md § Evidence lines gives; two counts lines for an id, or
# one that is not <key>=<n> pairs (lib/readings.sh's shape); a date earlier than the last line
# already in that dimension's file (the file stays in date order); no `origin` remote; and a push
# still refused after 5 tries.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = recorded, every enforced reading passed. 1 = recorded, and an enforced reading failed
# or was not covered (so the scheduled run shows red; an advise reading never does). 2 = nothing
# recorded.

set -uo pipefail
export LC_ALL=C

die() { printf 'readings-record: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/readings.sh
. "$SCRIPT_DIR/lib/readings.sh"
# shellcheck source=lib/taxonomy-sets.sh
. "$SCRIPT_DIR/lib/taxonomy-sets.sh"
taxonomy_load_quality "$SCRIPT_DIR/../context/canonical-taxonomy.md" "readings-record" || exit 2

USAGE="usage: readings-record.sh --date <YYYY-MM-DD> --run <run-id> --from <file> [--from <file>...] <id>..."
DATE="" RUN="" FROMS=() IDS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --date|--run|--from)
      [ $# -ge 2 ] && [ -n "$2" ] || die "$1 takes a value. $USAGE"
      case "$1" in --date) DATE="$2" ;; --run) RUN="$2" ;; --from) FROMS+=("$2") ;; esac
      shift 2 ;;
    -*) die "unknown flag '$1' — the flags are --date, --run and --from; there is no override. $USAGE" ;;
    *) IDS+=("$1"); shift ;;
  esac
done
[ -n "$DATE" ] && [ -n "$RUN" ] && [ "${#FROMS[@]}" -gt 0 ] && [ "${#IDS[@]}" -gt 0 ] || die "$USAGE"
readings_date_ok "$DATE" || die "--date '$DATE' is not a real date written YYYY-MM-DD"
readings_run_ok "$RUN" || die "--run '$RUN' is not a run id (1 to 64 letters, digits, '.', '-' or '_')"
for f in "${FROMS[@]}"; do [ -f "$f" ] || die "--from file not found: $f"; done
declare -A WANT=()
for id in "${IDS[@]}"; do
  taxonomy_in_list "$id" QUALITY_IDS || die "unknown dimension '$id' — the ids are taxonomy://QUALITY_DIMENSIONS"
  [ -z "${WANT[$id]+x}" ] || die "$id is named twice"
  WANT[$id]=1
done
git rev-parse --is-inside-work-tree > /dev/null 2>&1 || die "not a git checkout — run from the project root"
COMMIT=$(git rev-parse --verify --quiet 'HEAD^{commit}') || die "the checkout has no commit to say what was measured"
git remote get-url origin > /dev/null 2>&1 || die "no origin remote: the readings branch is pushed to origin"

# --- the lines: one per id, in the evidence-line shape ------------------------------------------------
declare -A LINE_OF=() COUNTS_OF=()
while IFS= read -r l || [ -n "$l" ]; do
  l="${l%$'\r'}"
  if [[ "$l" =~ ^([a-z][a-z0-9-]*)\ counts:\ (.*)$ ]]; then
    first="${BASH_REMATCH[1]}" counts="${BASH_REMATCH[2]}"
    [ -n "${WANT[$first]+x}" ] || continue
    readings_counts_ok "$counts" || die "the counts line for $first cannot be recorded: '$counts' is not <key>=<n> pairs, one space apart, each key once"
    [ -z "${COUNTS_OF[$first]+x}" ] || die "two counts lines for $first in the --from output — a run records one reading per dimension"
    COUNTS_OF[$first]="$counts"
    continue
  fi
  [[ "$l" == *" | "* ]] || continue
  # BUG-312: the stored line is tab-separated, so a tab copied from a tool's output (a
  # `not covered — <why>` that quotes it) would make an extra column that no later run can read.
  l="${l//$'\t'/ }"
  first="${l%% | *}"
  [ -n "${WANT[$first]+x}" ] || continue
  readings_evidence_split "$l" || die "the line for $first cannot be recorded: $RL_WHY"
  [ -z "${LINE_OF[$first]+x}" ] || die "two lines for $first in the --from output — a run records one reading per dimension"
  LINE_OF[$first]="$l"
done < <(cat "${FROMS[@]}")
for id in "${IDS[@]}"; do
  [ -n "${LINE_OF[$id]+x}" ] || die "no evidence line for $id in the --from output — the checker did not report it, so nothing is recorded"
done

# --- the append, then the push, retried on a race -----------------------------------------
REF="refs/heads/$READINGS_BRANCH"
TMP=$(mktemp -d "${TMPDIR:-/tmp}/readings-record.XXXXXX") || die "cannot make a temporary folder"
trap 'rm -f "$TMP"/index "$TMP"/blob "$TMP"/push.err; rmdir "$TMP" 2>/dev/null' EXIT
NAME=$(git config user.name 2>/dev/null) || NAME=""
EMAIL=$(git config user.email 2>/dev/null) || EMAIL=""
export GIT_AUTHOR_NAME="${NAME:-Sparkle readings}" GIT_COMMITTER_NAME="${NAME:-Sparkle readings}"
export GIT_AUTHOR_EMAIL="${EMAIL:-sparkle-readings@localhost}" GIT_COMMITTER_EMAIL="${EMAIL:-sparkle-readings@localhost}"

# tip -- the branch's commit on origin now, fetched; empty when origin has no such branch yet.
tip() {
  local out rc
  out=$(git ls-remote --exit-code origin "$REF" 2>/dev/null); rc=$?
  case "$rc" in
    0) git fetch --quiet --no-tags origin "+$REF:refs/remotes/origin/$READINGS_BRANCH" 2>/dev/null \
         || die "cannot fetch $READINGS_BRANCH from origin"
       printf '%s\n' "${out%%[[:space:]]*}" ;;
    2) printf '\n' ;;
    *) die "cannot reach origin to read $READINGS_BRANCH (git ls-remote exit $rc)" ;;
  esac
}

# build <parent or empty> -- the commit that appends every line to its file; prints its id.
build() {
  local parent="$1" id path old last tree cnt
  rm -f "$TMP/index"
  if [ -n "$parent" ]; then GIT_INDEX_FILE="$TMP/index" git read-tree "$parent" || die "cannot read $parent"
  else GIT_INDEX_FILE="$TMP/index" git read-tree --empty || die "cannot start an empty index"; fi
  for id in "${IDS[@]}"; do
    path="$READINGS_DIR/$id.tsv"
    old=""
    [ -z "$parent" ] || old=$(git show "$parent:$path" 2>/dev/null | tr -d '\r')
    if [ -n "$old" ]; then
      last=$(printf '%s\n' "$old" | tail -n 1)
      readings_split "$last" || die "the last line of $path on $READINGS_BRANCH cannot be read: $RL_WHY"
      [[ ! "$DATE" < "$RL_DATE" ]] \
        || die "$path's last reading is dated $RL_DATE, after --date $DATE: a file stays in date order"
    fi
    { [ -z "$old" ] || printf '%s\n' "$old"
      cnt=""; [ -z "${COUNTS_OF[$id]+x}" ] || cnt=$'\t'"${COUNTS_OF[$id]}"
      printf '%s\t%s\t%s\t%s%s\n' "$DATE" "$RUN" "$COMMIT" "${LINE_OF[$id]}" "$cnt"
    } > "$TMP/blob"
    blob=$(git hash-object -w --no-filters "$TMP/blob") || die "cannot write $path"
    GIT_INDEX_FILE="$TMP/index" git update-index --add --cacheinfo "100644,$blob,$path" || die "cannot stage $path"
  done
  tree=$(GIT_INDEX_FILE="$TMP/index" git write-tree) || die "cannot write the tree"
  if [ -n "$parent" ]; then
    git commit-tree "$tree" -p "$parent" -m "readings: ${IDS[*]} on $DATE, run $RUN" || die "cannot commit"
  else
    git commit-tree "$tree" -m "readings: ${IDS[*]} on $DATE, run $RUN" || die "cannot commit"
  fi
}

tries=0 pushed=""
while [ "$tries" -lt 5 ]; do
  tries=$((tries + 1))
  parent=$(tip) || exit 2
  new=$(build "$parent") || exit 2
  if git push --quiet origin "$new:$REF" 2> "$TMP/push.err"; then pushed="$new"; break; fi
  printf 'readings-record: push %s of 5 refused (%s) — fetching %s again and appending on top\n' \
    "$tries" "$(tr -d '\r' < "$TMP/push.err" | grep -v '^[[:space:]]*$' | head -n 1)" "$READINGS_BRANCH" >&2
done
[ -n "$pushed" ] || die "$READINGS_BRANCH was not pushed after 5 tries: $(tr -d '\r' < "$TMP/push.err" | grep -v '^[[:space:]]*$' | tail -n 1)"

ex=0
for id in "${IDS[@]}"; do
  readings_evidence_split "${LINE_OF[$id]}"
  printf 'recorded  %s %s run %s: %s\n' "$id" "$DATE" "$RUN" "$RL_RES"
  if [ "$RL_MODE" = enforce ]; then
    case "$RL_RES" in fail|"not covered — "*) ex=1 ;; esac
  fi
done
printf 'readings-record: %s reading(s) appended to %s at %s\n' "${#IDS[@]}" "$READINGS_BRANCH" "$pushed"
exit "$ex"
