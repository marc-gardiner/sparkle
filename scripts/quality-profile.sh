#!/usr/bin/env bash
# The sparkle profile, as rows, a text table and a verdict (ROADMAP.md Phase 87, Wave 3c items
# 1a and 2a, and Wave 4's gaps by cost; docs/quality-programme-design.md § The sparkle profile, first part; § The sparkle verdict and § Gaps ordered by cost to close).
#
# A project sparkles when it meets its target on every dimension it chose. This script works
# out, from git, where it stands: for each dimension the project chose (enforce or advise in
# the effective topology), the latest reading, its distance from target, and whether that
# reading is still fresh; for each of the nine families, its weakest counted dimension. The
# table shows in the trust package and in /sparkle:go. A script computes every number; a model
# computes none.
#
# Where readings come from (docs/quality-programme-design.md § The sparkle profile, first part). Every task file on <ref> (the metadata branch), under
# .sparkle/tasks/, ordered by the last commit on <ref> that touched it (commit order, read with
# --topo-order, never commit dates); files touched by the same commit are ordered by path.
# Inside a task, its `phase: -` Trust Ledger block (a task that drops spec) comes first, then its
# phases in number order.
# --task lays a working copy over the branch's copy of the same slug, as the newest task.
# Every task's evidence lines are first checked by `scripts/quality-evidence.sh --render`
# (the evidence-line checks); one bad line fails the profile.
#
# Which reading counts (docs/quality-programme-design.md § The sparkle profile, first part). A reading is a line whose result is pass or fail. Inside a
# task the last such line wins. Across tasks, walking back from the newest: a task whose lines
# for the dimension are all `skipped` is passed over (the dimension did not apply to it), and so
# is a task with no evidence line for any dimension (it never built: a Scout design task); a task
# with lines but none for the dimension, or only `not covered` / `pending` lines, is a miss. The first task with a
# reading supplies it; two or more misses after it make it stale. No reading at all, with only
# skips behind it, is `not-applied` ("did not apply lately") and is not counted; with any miss,
# it is hollow. A human-attested one is hollow until an attestation record exists (docs/quality-programme-design.md § The sparkle profile, first part).
#
# A verify reading is not a scheduled one. A dimension whose effective cadence is verify (latency,
# read at /sparkle:verify on the running app) is judged exactly as a per-phase one: its line is in
# the task file, filled at verify's capture, and counted by the rules above. It has no
# stale_after row and no sparkle-readings file, and it does not need --as-of.
#
# Scheduled readings (Wave 3b item 1b, docs/quality-programme-design.md § Scheduled readings get a home). A dimension whose effective cadence is nightly or
# weekly is read from the sparkle-readings branch instead, with plain git like the task files:
# readings/<id>.tsv on origin/sparkle-readings (or the local branch when there is no origin
# copy), in scripts/lib/readings.sh's format. Lines dated after --as-of are left out, so a past
# verdict can be replayed; of the rest, the last whose result is pass or fail is the reading.
# It is stale, and hollow, when it is older than the registry's stale_after limit for its
# cadence, counted in days back from --as-of (nightly 2, weekly 14). No branch, no file, or no
# pass or fail line is hollow. A release dimension is hollow: release readings are counted in
# releases, and no release checker records one yet. --as-of is required whenever the topology
# chooses a nightly or weekly dimension, and the script never reads a clock, so the same
# inputs give the same bytes.
#
# Distance (docs/quality-programme-design.md § The sparkle profile, first part), from the reading's measured value and TODAY's effective threshold:
#   yes/no                       1 when measured equals the target, else 0
#   lower is better              1 when measured <= target, else target / measured (0 when 0)
#   higher is better             1 when measured >= target, else measured / target
#   no threshold                 the line's own result: pass 1, fail 0
# capped at 1, and cut (never rounded) to two places, so 1.00 always means met.
#
# Usage (from the project root, like scripts/quality-topology-check.sh):
#   quality-profile.sh --ref <metadata_branch> [--quality <quality.md>] [--task <task-file>] [--as-of <YYYY-MM-DD>] [--rows | --verdict]
#     --as-of    the UTC date scheduled readings are judged against, passed by the caller (the
#                CI verdict step passes the run's date; /sparkle:go and the trust package pass
#                today's). Printed in the text table's first line and the verdict's last line.
#                Required when a chosen dimension is nightly or weekly; without one the script
#                exits 2 rather than read a clock
#     --rows    the machine rows below, for item 1b's drawing (stable; docs/quality-programme-design.md § The sparkle profile, first part says what each is)
#     --verdict  does the project sparkle? (docs/quality-programme-design.md § The sparkle verdict) Exit 0 when every counted dimension is met;
#                exit 1 otherwise, with one line per counted dimension that is below or hollow:
#                  FAIL <family> <id> <state> <distance> <note>   (tab-separated)
#                Counted = enforce, and not "did not apply lately". Advise is never counted
#                (docs/quality-programme-design.md § The sparkle profile, first part); a dimension hollow by design (human-attested, scheduled) fails like
#                any other hollow one. A below dimension with no note says what was measured
#                against what target. No count of dimensions, no score. Usable as a CI step.
#                Nothing measured yet (docs/quality-programme-design.md § The verdict in the generated CI): when neither <ref> nor --task holds an evidence
#                line, of any result, and sparkle-readings holds no line up to --as-of for a
#                chosen scheduled dimension, it prints only `quality-profile: nothing measured yet —
#                verdict not applied` and exits 0, whatever the dimensions say.
#     default    the text table for the trust package and /sparkle:go (the same data), ending
#                with the gaps, cheapest to close first (the gap rows below, in words)
#
# Rows, tab-separated, per family in registry order: its family row, its dimension rows, its na
# rows (dimensions in registry order); then the gap rows, in the order below:
#   family     <family> <state> <distance> <decided-by>
#              state: met | below | hollow | advise-only | not-applied | none-chosen
#   dimension  <family> <id> <mode> <state> <distance> <measured> <threshold> <flags> <from> <note>
#              state: met | below | hollow | not-applied; flags: comma list of advise,
#              human-attested, overridden:<registry default>, threshold-was:<line's threshold>
#              (or -); from: <slug>:phase-<n> | <slug>:task | readings:<date>:<run> | -
#   na         <family> <id> <reason>
#   gap        <family> <id> <mode> <state> <cost> <findings> <distance>
#              one per chosen dimension that is below or hollow (advise too; not-applied is not
#              a gap). cost: rerun | fix | raise | build; findings: for fix, how many the count
#              is over its target (1 for a yes/no), else -.
# Gaps, cheapest to close first (docs/quality-programme-design.md § Gaps ordered by cost to close; the order is by kind of work, so it never needs a model's
# guess at effort):
#   1 rerun  hollow, and the registry lists a checker that can read it: re-run it
#   2 fix    below on a count or a yes/no: fix the findings the reading names
#   3 raise  below on a ratio (diff coverage, Apdex): no count says how much work that is
#   4 build  nothing can read it: no checker in the registry, or hollow by design (human-attested,
#            or a release cadence no checker records)
# Inside a rung: fewest findings first, then nearest its target (the higher distance), then id.
# --verdict is unchanged by this order: its FAIL lines stay in registry order.
# An empty value is `-`. No row counts, averages or scores anything: there is no composite
# score. The gap rows are an order of work, not a rank: no place in it gets a number, and no
# cost is summed across dimensions.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = printed (with --verdict: it sparkles), 1 = FAIL (a task file's evidence lines, or the
# topology, fail their check, and nothing is printed but the failure; with --verdict, also: it
# does not sparkle), 2 = usage/error, including a shallow clone: the task order needs the
# metadata branch's full history (git fetch --unshallow; in CI, fetch-depth: 0). Without --verdict a project that does not sparkle still
# exits 0: item 1c reads exit 1 as bad evidence.

set -uo pipefail
export LC_ALL=C

die() { printf 'quality-profile: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REGISTRY="$SCRIPT_DIR/../context/quality-registry.yaml"
PARSE_AWK="$SCRIPT_DIR/lib/quality-registry-parse.awk"
LINES_AWK="$SCRIPT_DIR/lib/evidence-lines.awk"
TOPO="$SCRIPT_DIR/quality-topology-check.sh"
EVID="$SCRIPT_DIR/quality-evidence.sh"
# shellcheck source=lib/readings.sh
. "$SCRIPT_DIR/lib/readings.sh"
# shellcheck source=lib/metadata-branch.sh
. "$SCRIPT_DIR/lib/metadata-branch.sh"

USAGE="usage: quality-profile.sh --ref <metadata_branch> [--quality <quality.md>] [--task <task-file>] [--as-of <YYYY-MM-DD>] [--rows | --verdict]"
REF="" QUALITY="" TASKF="" ROWS=0 VERDICT=0 AS_OF=""
while [ $# -gt 0 ]; do
  case "$1" in
    --ref) [ $# -ge 2 ] || die "--ref takes a branch"; REF="$2"; shift 2 ;;
    --quality) [ $# -ge 2 ] || die "--quality takes a file"; QUALITY="$2"; shift 2 ;;
    --task) [ $# -ge 2 ] || die "--task takes a task file"; TASKF="$2"; shift 2 ;;
    --rows) ROWS=1; shift ;;
    --verdict) VERDICT=1; shift ;;
    --as-of) [ $# -ge 2 ] || die "--as-of takes a date, YYYY-MM-DD"; AS_OF="$2"; shift 2 ;;
    *) die "unknown argument '$1' — the flags are --ref, --quality, --task, --as-of, --rows and --verdict; there is no override. $USAGE" ;;
  esac
done
[ -n "$REF" ] || die "$USAGE"
[ "$ROWS" = 0 ] || [ "$VERDICT" = 0 ] || die "--verdict and --rows are two different questions; ask one. $USAGE"
# BUG-521: `git show feat/x:path` is rewritten as a path list under Git Bash on Windows, so the task
# files below are read through the commit id (`<id>:<path>` passes through untouched).
REF_ID=$(git rev-parse --verify -q "$REF^{commit}" 2>/dev/null) || die "ref '$REF' not found in this repository — run from the project root, and name the metadata branch"
# The task order below is read from the history of $REF. A shallow clone has cut that history
# (actions/checkout's default fetch-depth is 1), so every task would look equally new and the
# path would decide which reading counts: refuse instead (BUG-152).
[ "$(git rev-parse --is-shallow-repository 2>/dev/null)" != true ] \
  || die "this clone is shallow, so the order of the task files on '$REF' cannot be read: the profile needs the full history of the metadata branch. Fetch it with git fetch --unshallow (in CI, actions/checkout with fetch-depth: 0)"
[ -z "$TASKF" ] || [ -f "$TASKF" ] || die "task file not found: $TASKF"
[ -z "$AS_OF" ] || readings_date_ok "$AS_OF" || die "--as-of '$AS_OF' is not a real date written YYYY-MM-DD"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/quality-profile.XXXXXX") || die "cannot make a temporary folder"
trap 'rm -rf "$TMP"' EXIT

# --- the registry: family, evidence, unit, default threshold, direction ---------------------
declare -A FAM=() EVI=() UNIT=() DEFT=() DIR=() CHK=()
IDS=() FAMS=()
while IFS=$'\t' read -r kind n _ key val; do
  [ "$kind" = F ] || continue
  case "$key" in
    id) IDS+=("$val"); cur="$val" ;;
    family) FAM[$cur]="$val"; case " ${FAMS[*]-} " in *" $val "*) ;; *) FAMS+=("$val") ;; esac ;;
    evidence) EVI[$cur]="$val" ;;
    unit) UNIT[$cur]="$val" ;;
    threshold) DEFT[$cur]="$val" ;;
    direction) DIR[$cur]="$val" ;;
    checker) CHK[$cur]="${val// /}" ;;
  esac
  : "$n"
done < <(awk -f "$PARSE_AWK" "$REGISTRY" | tr -d '\r')
[ "${#IDS[@]}" -gt 0 ] || die "could not read the registry: $REGISTRY"

# --- the effective topology: mode, threshold, cadence ---------------------------------------
eff=$(bash "$TOPO" --effective ${QUALITY:+"$QUALITY"} 2>&1 < /dev/null); rc=$?
if [ "$rc" -ne 0 ]; then
  printf '%s\n' "$eff"
  printf 'quality-profile: FAIL — the quality topology does not pass scripts/quality-topology-check.sh\n'
  [ "$rc" -eq 1 ] && exit 1
  exit 2
fi
declare -A MODE=() THR=() CAD=()
while IFS=$'\t' read -r id mode _ thr _ _ cad; do
  [ -n "$id" ] || continue
  MODE[$id]="$mode"; THR[$id]="$thr"; CAD[$id]="$cad"
done <<< "$(printf '%s\n' "$eff" | tr -d '\r')"

# --- scheduled readings, from the sparkle-readings branch (docs/quality-programme-design.md § Scheduled readings get a home) ----------------------------
# SREAL[id] = "<measured>\x1f<line threshold>\x1f<result>\x1f<from>\x1f<date>" (the last pass or
# fail line dated on or before --as-of); SNOTE[id] = why there is none.
declare -A SREAL=() SNOTE=()
SCHED=()
for id in "${IDS[@]}"; do
  case "${MODE[$id]:-off}" in enforce|advise) ;; *) continue ;; esac
  [ "${EVI[$id]}" != human-attested ] || continue
  case "${CAD[$id]:-per-phase}" in nightly|weekly) SCHED+=("$id") ;; esac
done
SANY=0 # 1 once a chosen scheduled dimension has any line on the branch up to --as-of (docs/quality-programme-design.md § The verdict in the generated CI)
if [ "${#SCHED[@]}" -gt 0 ]; then
  [ -n "$AS_OF" ] || die "--as-of <YYYY-MM-DD> is needed: ${SCHED[*]} run(s) on a schedule, and a scheduled reading is judged by its age, counted back from a date the caller gives. The profile never reads a clock: pass the run's UTC date in CI, or today's (date -u +%Y-%m-%d) by hand"
  AS_DAY=$(readings_days "$AS_OF")
  RID=$(mb_commit . "$READINGS_BRANCH") || RID=""
  for id in "${SCHED[@]}"; do
    if [ -z "$RID" ]; then SNOTE[$id]="no $READINGS_BRANCH branch"; continue; fi
    if ! body=$(git show "$RID:$READINGS_DIR/$id.tsv" 2>/dev/null); then
      SNOTE[$id]="no reading on $READINGS_BRANCH"; continue
    fi
    n=0
    while IFS= read -r l; do
      n=$((n + 1))
      l="${l%$'\r'}"
      [ -n "$l" ] || continue
      if ! readings_split "$l"; then
        printf 'FAIL  %s:%s/%s.tsv line %s: %s\n' "$READINGS_BRANCH" "$READINGS_DIR" "$id" "$n" "$RL_WHY"
        printf 'quality-profile: FAIL — a line on the %s branch cannot be read\n' "$READINGS_BRANCH"
        exit 1
      fi
      if [ "$RL_ID" != "$id" ]; then
        printf 'FAIL  %s:%s/%s.tsv line %s: the line is for %s\n' "$READINGS_BRANCH" "$READINGS_DIR" "$id" "$n" "$RL_ID"
        printf 'quality-profile: FAIL — a line on the %s branch cannot be read\n' "$READINGS_BRANCH"
        exit 1
      fi
      [[ "$RL_DATE" > "$AS_OF" ]] && continue
      SANY=1
      case "$RL_RES" in
        pass|fail) SREAL[$id]="$RL_MEAS"$'\x1f'"$RL_THR"$'\x1f'"$RL_RES"$'\x1f'"readings:$RL_DATE:$RL_RUN"$'\x1f'"$RL_DATE" ;;
      esac
    done <<< "$body"
    [ -n "${SREAL[$id]+x}" ] || SNOTE[$id]="no reading on $READINGS_BRANCH as of $AS_OF"
  done
fi

# --- the tasks, oldest first ----------------------------------------------------------------
declare -A RANK=()
idx=0
while IFS= read -r l; do
  if [ "$l" = $'\001' ]; then idx=$((idx + 1)); continue; fi
  [ -n "$l" ] || continue
  [ -n "${RANK[$l]+x}" ] || RANK[$l]=$idx
done < <(git log --topo-order --no-renames --format='%x01' --name-only "$REF" -- .sparkle/tasks/ 2>/dev/null | tr -d '\r')
# Rank 1 is the newest commit. A file the log does not show gets the oldest rank, idx + 1, so a
# task whose history cannot be read never decides a reading (BUG-152).

overlay_slug=""
[ -z "$TASKF" ] || { overlay_slug=$(basename "$TASKF"); overlay_slug="${overlay_slug%.md}"; }
SLUGS=() FILES=()
nbranch=0
while IFS=$'\t' read -r _ p; do
  s=$(basename "$p"); s="${s%.md}"
  [ "$s" = "$overlay_slug" ] && continue
  git show "$REF_ID:$p" > "$TMP/$s.md" 2>/dev/null || die "cannot read $p from $REF"
  SLUGS+=("$s"); FILES+=("$TMP/$s.md"); nbranch=$((nbranch + 1))
done < <(git ls-tree --name-only "$REF" .sparkle/tasks/ 2>/dev/null | tr -d '\r' | grep '^\.sparkle/tasks/[^/]*\.md$' \
           | while IFS= read -r p; do printf '%s\t%s\n' "${RANK[$p]:-$((idx + 1))}" "$p"; done | sort -t$'\t' -k1,1nr -k2,2)
if [ -n "$TASKF" ]; then SLUGS+=("$overlay_slug"); FILES+=("$TASKF"); fi

# --- each task's lines: checked, then folded to one status per dimension --------------------
# TREAL[t:id] = "<measured>\x1f<line threshold>\x1f<result>\x1f<from>" (its last reading)
# TSEEN[t:id] = 1 when the task has any line for id; TMISS[t:id] = 1 when one is not skipped
# TANY[t] = 1 when the task has any evidence line at all
declare -A TREAL=() TSEEN=() TMISS=() TKEY=() TANY=()
nt="${#FILES[@]}"
ANY_LINE=0 # 1 once any task, on the branch or --task, holds an evidence line of any result (docs/quality-programme-design.md § The verdict in the generated CI)
for ((t = 0; t < nt; t++)); do
  f="${FILES[$t]}" s="${SLUGS[$t]}"
  out=$(bash "$EVID" --render "$f" 2>&1 < /dev/null); rc=$?
  if [ "$rc" -ne 0 ]; then
    if [ "$t" -lt "$nbranch" ]; then where=".sparkle/tasks/$s.md on $REF"; else where="$TASKF"; fi
    printf '%s\n' "$out" | grep '^FAIL'
    printf 'quality-profile: FAIL — the evidence lines in %s do not pass scripts/quality-evidence.sh --render\n' "$where"
    exit 1
  fi
  while IFS=$'\t' read -r kind ph rest; do
    [ "$kind" = Q ] || continue
    IFS=$'\x1f' read -r id _ _ m thr res <<< "${rest// | /$'\x1f'}"
    TSEEN[$t:$id]=1
    TANY[$t]=1
    ANY_LINE=1
    case "$res" in
      pass|fail)
        if [ "$ph" = - ]; then key=-1 from="$s:task"; else key="$ph" from="$s:phase-$ph"; fi
        if [ -z "${TKEY[$t:$id]+x}" ] || [ "$key" -ge "${TKEY[$t:$id]}" ]; then
          TKEY[$t:$id]="$key"; TREAL[$t:$id]="$m"$'\x1f'"$thr"$'\x1f'"$res"$'\x1f'"$from"
        fi ;;
      "skipped — "*) ;;
      *) TMISS[$t:$id]=1 ;;
    esac
  done < <(awk -f "$LINES_AWK" "$f")
done

# distance <measured> <threshold> <unit> <direction> <line result> -> 1.00, 0.xx, or ERR
distance() {
  # A ratio the `threshold` check accepts may be written `.8`: read as a number, not ERR (bug hunt 2026-11-13,
  # BUG-462: a met target read as "the reading is not a number").
  awk -v m="$1" -v t="$2" -v u="$3" -v d="$4" -v r="$5" 'BEGIN {
    num = "^([0-9]+([.][0-9]*)?|[.][0-9]+)$"
    if (t == "-" || t == "") { print (r == "pass") ? "1.00" : "0.00"; exit }
    if (u == "yes/no") { print (m == t) ? "1.00" : "0.00"; exit }
    if (m !~ num || t !~ num) { print "ERR"; exit }
    m += 0; t += 0
    if (d == "higher") { if (m >= t) { print "1.00"; exit }; x = (t == 0) ? 1 : m / t }
    else { if (m <= t) { print "1.00"; exit }; x = (t == 0) ? 0 : t / m }
    printf "%.2f\n", int(x * 100 + 1e-9) / 100
  }'
}

# looser <effective> <default> <unit> <direction> -- 0 when the project's target is looser
looser() {
  awk -v e="$1" -v f="$2" -v u="$3" -v d="$4" 'BEGIN {
    if (e == "-" || e == "" || f == "") exit 1
    if (u == "yes/no") exit (e != f) ? 0 : 1
    if (d == "higher") exit (e + 0 < f + 0) ? 0 : 1
    exit (e + 0 > f + 0) ? 0 : 1
  }'
}

# sched_state <id> -- state, dist, meas, from and note (and a threshold-was flag) for a nightly
# or weekly dimension, from its reading on the sparkle-readings branch, judged as of --as-of.
# Sets the caller's variables, as the per-phase branch below does.
sched_state() {
  local id="$1" rthr rres date age lim
  if [ -z "${SREAL[$id]+x}" ]; then state=hollow note="${SNOTE[$id]}"; return; fi
  IFS=$'\x1f' read -r meas rthr rres from date <<< "${SREAL[$id]}"
  [ "$rthr" = "$thr" ] || flags+=("threshold-was:$rthr")
  lim=$(readings_stale_after "$REGISTRY" "${CAD[$id]}") \
    || die "the registry's stale_after block has no ${CAD[$id]} row — run scripts/quality-registry-check.sh"
  lim="${lim%%$'\t'*}"
  age=$(( AS_DAY - $(readings_days "$date") ))
  if [ "$age" -gt "$lim" ]; then
    state=hollow note="stale: read $date, $age day(s) before $AS_OF; a ${CAD[$id]} reading counts for $lim"
    return
  fi
  dist=$(distance "$meas" "$thr" "$unit" "$dir" "$rres")
  if [ "$dist" = ERR ]; then dist=- state=hollow note="the reading '$meas' is not a number"
  elif [ "$dist" = 1.00 ]; then state=met
  else state=below; fi
}

# --- the gaps, cheapest to close first (docs/quality-programme-design.md § Gaps ordered by cost to close) -----------------------------------------------
# over <measured> <threshold> <unit> <direction> -- how many findings a below count is over its
# target (measured - target, or target - measured when higher is better); 1 for anything that
# is not a count, which is one check failing (yes/no, or no threshold).
over() {
  awk -v m="$1" -v t="$2" -v u="$3" -v d="$4" 'BEGIN {
    num = "^[0-9]+([.][0-9]+)?$"
    if (u != "count" || m !~ num || t !~ num) { print 1; exit }
    printf "%.6g\n", (d == "higher") ? t - m : m - t
  }'
}

# gap_add -- the dimension in hand is below or hollow: file its gap row under its sort key,
# rung, then findings (fewest first), then distance (nearest first, as 100 - hundredths), then id.
#   1 rerun  hollow, and a checker exists that can read it: re-run it
#   2 fix    below, on a count or a yes/no: fix the findings the reading names
#   3 raise  below, on a ratio: raise it to the target (no count says how much work that is)
#   4 build  nothing can read it today: the registry lists no checker, it is hollow by design
#            (human-attested, or a release cadence no checker records), or it is read per task
#            and scripts/quality-evidence.sh has no row for it (--reads); build that first
GAPKEYS=()
# The dimensions quality-evidence.sh reads per task. A per-task dimension outside them, such as
# accessibility, has a checker but no reading a re-run could record (bug hunt 2026-11-13, CR-460).
EVID_READS=" $(bash "$EVID" --reads 2>/dev/null | tr -d '\r' | tr '\n' ' ') "
[ "$EVID_READS" != "  " ] || die "scripts/quality-evidence.sh --reads gave no dimensions"
gap_add() {
  local rung size=- k cost readable=1
  case "${CAD[$id]:-per-phase}" in
    nightly|weekly) ;;
    *) case "$EVID_READS" in *" $id "*) ;; *) readable=0 ;; esac ;;
  esac
  if [ "${CHK[$id]:-[]}" = "[]" ] || [ "$design" = 1 ] || [ "$readable" = 0 ]; then rung=4 cost=build
  elif [ "$state" = hollow ]; then rung=1 cost=rerun
  elif [ "$unit" = ratio ]; then rung=3 cost=raise
  else rung=2 cost=fix size=$(over "$meas" "$thr" "$unit" "$dir"); fi
  if [ "$dist" = - ]; then k=100; else k=$((100 - 10#${dist/./})); fi
  GAPKEYS+=("$rung"$'\t'"${size/#-/0}"$'\t'"$k"$'\t'"$id"$'\t'"gap"$'\t'"$fam"$'\t'"$id"$'\t'"$mode"$'\t'"$state"$'\t'"$cost"$'\t'"$size"$'\t'"$dist")
}

# --- one row per chosen dimension, per family -----------------------------------------------
OUTROWS=()
for fam in "${FAMS[@]}"; do
  drows=() narows=()
  chosen=0 counted=0 advise=0 fresh_min="" fresh_by="" hollow_by=""
  for id in "${IDS[@]}"; do
    [ "${FAM[$id]}" = "$fam" ] || continue
    mode="${MODE[$id]:-off}"
    case "$mode" in
      "n/a — "*) narows+=("na"$'\t'"$fam"$'\t'"$id"$'\t'"${mode#n/a — }"); continue ;;
      enforce|advise) ;;
      *) continue ;;
    esac
    chosen=1
    thr="${THR[$id]:--}" unit="${UNIT[$id]:-}" dir="${DIR[$id]:-}"
    flags=() state="" dist=- meas=- from=- note=- design=0
    [ "$mode" = advise ] && flags+=(advise)
    [ "${EVI[$id]}" = human-attested ] && flags+=(human-attested)
    if [ "$thr" != "${DEFT[$id]:-}" ] && looser "$thr" "${DEFT[$id]:-}" "$unit" "$dir"; then flags+=("overridden:${DEFT[$id]}"); fi
    if [ "${EVI[$id]}" = human-attested ]; then
      state=hollow note="no attestation record yet" design=1
    else
      case "${CAD[$id]:-per-phase}" in
        release) state=hollow note="no release reading: release readings are counted in releases, and no release checker records one yet" design=1 ;;
        nightly|weekly) sched_state "$id" ;;
      esac
    fi
    if [ -z "$state" ]; then
      misses=0 found=""
      for ((t = nt - 1; t >= 0; t--)); do
        if [ -n "${TREAL[$t:$id]+x}" ]; then found="${TREAL[$t:$id]}"; break; fi
        # A task with no evidence line at all never built: a Scout design task (`steps: [spec,
        # close]`), or a task file put on the branch before its build. It is passed over, as an
        # all-skipped one is, not counted a miss for every dimension (bug hunt 2026-11-13,
        # BUG-461). A task with lines, but none for this dimension, is still a miss.
        [ -n "${TANY[$t]+x}" ] || continue
        if [ -z "${TSEEN[$t:$id]+x}" ] || [ -n "${TMISS[$t:$id]+x}" ]; then misses=$((misses + 1)); fi
      done
      if [ -n "$found" ]; then
        IFS=$'\x1f' read -r meas lthr lres from <<< "$found"
        [ "$lthr" = "$thr" ] || flags+=("threshold-was:$lthr")
        if [ "$misses" -ge 2 ]; then
          state=hollow note="stale: $misses later task(s) recorded no reading"
        else
          dist=$(distance "$meas" "$thr" "$unit" "$dir" "$lres")
          if [ "$dist" = ERR ]; then dist=- state=hollow note="the reading '$meas' is not a number"
          elif [ "$dist" = 1.00 ]; then state=met
          else state=below; fi
        fi
      elif [ "$nt" -gt 0 ] && [ "$misses" -eq 0 ]; then
        state=not-applied note="did not apply lately"
      else
        state=hollow note="no reading"
      fi
    fi
    fl=-; [ "${#flags[@]}" -eq 0 ] || fl=$(IFS=,; printf '%s' "${flags[*]}")
    drows+=("dimension"$'\t'"$fam"$'\t'"$id"$'\t'"$mode"$'\t'"$state"$'\t'"$dist"$'\t'"$meas"$'\t'"$thr"$'\t'"$fl"$'\t'"$from"$'\t'"$note")
    case "$state" in below|hollow) gap_add ;; esac
    # The family: its weakest counted (enforce, applied) dimension; a hollow one decides it.
    if [ "$mode" = advise ]; then
      [ "$state" = not-applied ] || advise=1
    elif [ "$state" != not-applied ]; then
      counted=1
      if [ "$state" = hollow ]; then [ -n "$hollow_by" ] || hollow_by="$id"
      elif [ -z "$fresh_min" ] || (( 10#${dist/./} < 10#${fresh_min/./} )); then fresh_min="$dist" fresh_by="$id"; fi
    fi
  done
  if [ "$chosen" = 0 ]; then frow="none-chosen"$'\t'"-"$'\t'"-"
  elif [ "$counted" = 0 ]; then
    if [ "$advise" = 1 ]; then frow="advise-only"$'\t'"-"$'\t'"-"; else frow="not-applied"$'\t'"-"$'\t'"-"; fi
  elif [ -n "$hollow_by" ]; then frow="hollow"$'\t'"${fresh_min:--}"$'\t'"$hollow_by"
  elif [ "$fresh_min" = 1.00 ]; then frow="met"$'\t'"1.00"$'\t'"$fresh_by"
  else frow="below"$'\t'"$fresh_min"$'\t'"$fresh_by"; fi
  OUTROWS+=("family"$'\t'"$fam"$'\t'"$frow" "${drows[@]+"${drows[@]}"}" "${narows[@]+"${narows[@]}"}")
done

# The gap rows, in the order closing them costs (gap_add's key; ids are unique, so it is total).
GAPROWS=()
if [ "${#GAPKEYS[@]}" -gt 0 ]; then
  while IFS= read -r g; do GAPROWS+=("${g#*$'\t'*$'\t'*$'\t'*$'\t'}"); done \
    < <(printf '%s\n' "${GAPKEYS[@]}" | sort -t$'\t' -k1,1n -k2,2n -k3,3n -k4,4)
fi

if [ "$ROWS" = 1 ]; then
  printf '%s\n' "${OUTROWS[@]}" "${GAPROWS[@]+"${GAPROWS[@]}"}"
  exit 0
fi

# --- the verdict: does the project sparkle? (docs/quality-programme-design.md § The sparkle verdict) ------------------------------------------
# Only its own lines are printed: one FAIL line per counted dimension that is not met, then one
# closing line. Nothing is counted or scored; one failing dimension is never hidden by others.
ASOF_NOTE=""; [ -z "$AS_OF" ] || ASOF_NOTE=" (as of $AS_OF)"
if [ "$VERDICT" = 1 ]; then
  # Nothing measured yet (docs/quality-programme-design.md § The verdict in the generated CI): no evidence line anywhere, so the verdict is not applied.
  # Not "nothing was counted" below, which is a project with lines but no enforced dimension
  # that applies. A CI step would otherwise fail every pull request until the first task closed.
  if [ "$ANY_LINE" = 0 ] && [ "$SANY" = 0 ]; then
    printf 'quality-profile: nothing measured yet — verdict not applied%s\n' "$ASOF_NOTE"; exit 0
  fi
  vcounted=0 vfailed=0
  for r in "${OUTROWS[@]}"; do
    IFS=$'\t' read -r kind fam id mode state dist meas thr _ _ note <<< "$r"
    [ "$kind" = dimension ] || continue
    [ "$mode" = enforce ] || continue
    [ "$state" != not-applied ] || continue
    vcounted=1
    [ "$state" != met ] || continue
    [ "$note" != - ] || note="measured $meas, target $thr"
    printf 'FAIL\t%s\t%s\t%s\t%s\t%s\n' "$fam" "$id" "$state" "$dist" "$note"
    vfailed=1
  done
  if [ "$vfailed" = 1 ]; then
    printf 'quality-profile: does not sparkle — each FAIL line is an enforced dimension below its target or with no fresh reading%s\n' "$ASOF_NOTE"; exit 1
  fi
  if [ "$vcounted" = 0 ]; then
    printf 'quality-profile: sparkles — no enforced dimension applies, so nothing was counted%s\n' "$ASOF_NOTE"
  else
    printf 'quality-profile: sparkles — every enforced dimension is at its target, and fresh%s\n' "$ASOF_NOTE"
  fi
  exit 0
fi

# --- the text table: the same rows, in words ------------------------------------------------
cell() { local v="${1//|/\\|}"; printf '%s' "${v:--}"; }
words() { case "$1" in none-chosen) printf 'none chosen' ;; advise-only) printf 'advise only' ;; not-applied) printf 'not applied' ;; *) printf '%s' "$1" ;; esac; }
from_words() { case "$1" in -) printf -- '-' ;; readings:*) local r="${1#readings:}"; printf '%s run %s' "${r%%:*}" "${r#*:}" ;; *:task) printf '%s task' "${1%:task}" ;; *) printf '%s phase %s' "${1%:phase-*}" "${1##*:phase-}" ;; esac; }

src="$nbranch task file(s) on $REF"
[ -z "$TASKF" ] || src+=", and the working copy of $TASKF"
[ -z "$AS_OF" ] || src+=", and the $READINGS_BRANCH branch, as of $AS_OF"
printf 'SPARKLE PROFILE\n'
printf 'Readings from %s. A distance of 1.00 means the target is met; hollow means no fresh reading, which counts as not met. Advise dimensions are shown, not counted.\n\n' "$src"
printf '| Family | State | Distance | Decided by |\n|---|---|---|---|\n'
for r in "${OUTROWS[@]}"; do
  IFS=$'\t' read -r kind a b c d <<< "$r"
  [ "$kind" = family ] && printf '| %s | %s | %s | %s |\n' "$a" "$(words "$b")" "$c" "$d"
done
printf '\n| Dimension | Family | Mode | Reading | Target | Distance | State | From | Note |\n|---|---|---|---|---|---|---|---|---|\n'
NA=()
for r in "${OUTROWS[@]}"; do
  IFS=$'\t' read -r kind fam id mode state dist meas thr fl from note <<< "$r"
  case "$kind" in
    na) NA+=("- \`$id\` — $mode"); continue ;;
    dimension) ;;
    *) continue ;;
  esac
  parts=()
  IFS=, read -ra fs <<< "$fl"
  for x in "${fs[@]}"; do
    case "$x" in
      advise) parts+=("advise: shown, not counted") ;;
      human-attested) parts+=("human-attested") ;;
      overridden:*) parts+=("overridden: target $thr is looser than the registry's ${x#overridden:}") ;;
      threshold-was:*) parts+=("target was ${x#threshold-was:} when measured") ;;
    esac
  done
  [ "$note" = - ] || parts+=("$note")
  nw=-; [ "${#parts[@]}" -eq 0 ] || { nw="${parts[0]}"; for x in "${parts[@]:1}"; do nw+="; $x"; done; }
  printf '| %s | %s | %s | %s | %s | %s | %s | %s | %s |\n' "$id" "$fam" "$mode" "$(cell "$meas")" "$(cell "$thr")" \
    "$dist" "$(words "$state")" "$(from_words "$from")" "$(cell "$nw")"
done
# The gaps, in their rows' order: what closing each takes, cheapest first (docs/quality-programme-design.md § Gaps ordered by cost to close).
declare -A DNOTE=() DMEAS=() DTHR=()
for r in "${OUTROWS[@]}"; do
  IFS=$'\t' read -r kind _ id _ _ _ meas thr _ _ note <<< "$r"
  [ "$kind" = dimension ] || continue
  DNOTE[$id]="$note" DMEAS[$id]="$meas" DTHR[$id]="$thr"
done
printf '\nGAPS, CHEAPEST TO CLOSE FIRST\n'
if [ "${#GAPROWS[@]}" -eq 0 ]; then
  printf 'No gaps: every chosen dimension that applies is at its target, with a fresh reading.\n'
else
  printf 'Each chosen dimension below its target or with no fresh reading, advise ones too, in the order closing it costs: re-run a checker that exists; then fix the findings a count names, fewest first; then raise a ratio, nearest first; then build a checker where none can read it. Ties go to the one nearer its target, then by id.\n\n'
  printf '| Dimension | Family | Mode | State | To close it | Distance | Note |\n|---|---|---|---|---|---|---|\n'
  for g in "${GAPROWS[@]}"; do
    IFS=$'\t' read -r _ fam id mode state cost size dist <<< "$g"
    case "$cost" in
      rerun) cw="re-run its checker" ;;
      fix) if [ "${UNIT[$id]:-}" = count ]; then cw="fix $size finding(s) over the target"; else cw="fix the one failing check"; fi ;;
      raise) cw="raise it to the target" ;;
      *) cw="build a checker: nothing reads it yet" ;;
    esac
    nw="${DNOTE[$id]}"; [ "$nw" != - ] || nw="measured ${DMEAS[$id]}, target ${DTHR[$id]}"
    printf '| %s | %s | %s | %s | %s | %s | %s |\n' "$id" "$fam" "$mode" "$(words "$state")" "$cw" "$dist" "$(cell "$nw")"
  done
fi
if [ "${#NA[@]}" -gt 0 ]; then
  printf '\nDOES NOT APPLY (n/a)\n'
  printf '%s\n' "${NA[@]}"
fi
exit 0
