#!/usr/bin/env bash
# The sparkle profile, as rows, a text table and a verdict (ROADMAP.md Phase 87, Wave 3c items
# 1a and 2a; docs/quality-programme-design.md §§ 22 and 25).
#
# A project sparkles when it meets its target on every dimension it chose. This script works
# out, from git, where it stands: for each dimension the project chose (enforce or advise in
# the effective topology), the latest reading, its distance from target, and whether that
# reading is still fresh; for each of the nine families, its weakest counted dimension. Item 1b
# (scripts/quality-profile-svg.sh) draws the radar from these rows, and item 1c shows the
# table in the trust package and in /sparkle:go. A script computes every number; a model
# computes none.
#
# Where readings come from (§ 22 D1). Every task file on <ref> (the metadata branch), under
# .sparkle/tasks/, ordered by the last commit on <ref> that touched it (commit order, read with
# --topo-order, never commit dates); files touched by the same commit are ordered by path.
# Inside a task, its ## Quality Steps block comes first, then its phases in number order.
# --task lays a working copy over the branch's copy of the same slug, as the newest task.
# Every task's evidence lines are first checked by `scripts/quality-evidence.sh --render`
# (QE1-QE5); one bad line fails the profile.
#
# Which reading counts (§ 22 D2). A reading is a line whose result is pass or fail. Inside a
# task the last such line wins. Across tasks, walking back from the newest: a task whose lines
# for the dimension are all `skipped` is passed over (the dimension did not apply to it); a task
# with no line, or only `not covered` / `pending` lines, is a miss. The first task with a
# reading supplies it; two or more misses after it make it stale. No reading at all, with only
# skips behind it, is `not-applied` ("did not apply lately") and is not counted; with any miss,
# it is hollow. A dimension whose cadence is nightly, weekly or release is hollow until a
# scheduled readings file exists (Wave 3b item 1b). A human-attested one is hollow until an
# attestation record exists (§ 22 D7).
#
# Distance (§ 22 D3), from the reading's measured value and TODAY's effective threshold (D6):
#   yes/no                       1 when measured equals the target, else 0
#   lower is better              1 when measured <= target, else target / measured (0 when 0)
#   higher is better             1 when measured >= target, else measured / target
#   no threshold                 the line's own result: pass 1, fail 0
# capped at 1, and cut (never rounded) to two places, so 1.00 always means met.
#
# Usage (from the project root, like scripts/quality-topology-check.sh):
#   quality-profile.sh --ref <metadata_branch> [--quality <quality.md>] [--task <task-file>] [--rows | --verdict]
#     --rows     the machine rows below, for item 1b's drawing (stable; § 22 says what each is)
#     --verdict  does the project sparkle? (§ 25) Exit 0 when every counted dimension is met;
#                exit 1 otherwise, with one line per counted dimension that is below or hollow:
#                  FAIL <family> <id> <state> <distance> <note>   (tab-separated)
#                Counted = enforce, and not "did not apply lately". Advise is never counted
#                (§ 22 D4); a dimension hollow by design (human-attested, scheduled) fails like
#                any other hollow one. A below dimension with no note says what was measured
#                against what target. No count of dimensions, no score. Usable as a CI step.
#                Nothing measured yet (§ 30): when neither <ref> nor --task holds an evidence
#                line, of any result, it prints only `quality-profile: nothing measured yet —
#                verdict not applied` and exits 0, whatever the dimensions say.
#     default    the text table for the trust package and /sparkle:go (the same data)
#
# Rows, tab-separated, per family in registry order: its family row, its dimension rows, its na
# rows (dimensions in registry order):
#   family     <family> <state> <distance> <decided-by>
#              state: met | below | hollow | advise-only | not-applied | none-chosen
#   dimension  <family> <id> <mode> <state> <distance> <measured> <threshold> <flags> <from> <note>
#              state: met | below | hollow | not-applied; flags: comma list of advise,
#              human-attested, overridden:<registry default>, threshold-was:<line's threshold>
#              (or -); from: <slug>:phase-<n> | <slug>:no-spec | -
#   na         <family> <id> <reason>
# An empty value is `-`. No row counts, ranks or averages anything: there is no composite score.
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

USAGE="usage: quality-profile.sh --ref <metadata_branch> [--quality <quality.md>] [--task <task-file>] [--rows | --verdict]"
REF="" QUALITY="" TASKF="" ROWS=0 VERDICT=0
while [ $# -gt 0 ]; do
  case "$1" in
    --ref) [ $# -ge 2 ] || die "--ref takes a branch"; REF="$2"; shift 2 ;;
    --quality) [ $# -ge 2 ] || die "--quality takes a file"; QUALITY="$2"; shift 2 ;;
    --task) [ $# -ge 2 ] || die "--task takes a task file"; TASKF="$2"; shift 2 ;;
    --rows) ROWS=1; shift ;;
    --verdict) VERDICT=1; shift ;;
    *) die "unknown argument '$1' — the flags are --ref, --quality, --task, --rows and --verdict; there is no override. $USAGE" ;;
  esac
done
[ -n "$REF" ] || die "$USAGE"
[ "$ROWS" = 0 ] || [ "$VERDICT" = 0 ] || die "--verdict and --rows are two different questions; ask one. $USAGE"
git rev-parse --verify -q "$REF^{commit}" > /dev/null 2>&1 || die "ref '$REF' not found in this repository — run from the project root, and name the metadata branch"
# The task order below is read from the history of $REF. A shallow clone has cut that history
# (actions/checkout's default fetch-depth is 1), so every task would look equally new and the
# path would decide which reading counts: refuse instead (BUG-152).
[ "$(git rev-parse --is-shallow-repository 2>/dev/null)" != true ] \
  || die "this clone is shallow, so the order of the task files on '$REF' cannot be read: the profile needs the full history of the metadata branch. Fetch it with git fetch --unshallow (in CI, actions/checkout with fetch-depth: 0)"
[ -z "$TASKF" ] || [ -f "$TASKF" ] || die "task file not found: $TASKF"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/quality-profile.XXXXXX") || die "cannot make a temporary folder"
trap 'rm -rf "$TMP"' EXIT

# --- the registry: family, evidence, unit, default threshold, direction ---------------------
declare -A FAM=() EVI=() UNIT=() DEFT=() DIR=()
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
  git show "$REF:$p" > "$TMP/$s.md" 2>/dev/null || die "cannot read $p from $REF"
  SLUGS+=("$s"); FILES+=("$TMP/$s.md"); nbranch=$((nbranch + 1))
done < <(git ls-tree --name-only "$REF" .sparkle/tasks/ 2>/dev/null | tr -d '\r' | grep '^\.sparkle/tasks/[^/]*\.md$' \
           | while IFS= read -r p; do printf '%s\t%s\n' "${RANK[$p]:-$((idx + 1))}" "$p"; done | sort -t$'\t' -k1,1nr -k2,2)
if [ -n "$TASKF" ]; then SLUGS+=("$overlay_slug"); FILES+=("$TASKF"); fi

# --- each task's lines: checked, then folded to one status per dimension --------------------
# TREAL[t:id] = "<measured>\x1f<line threshold>\x1f<result>\x1f<from>" (its last reading)
# TSEEN[t:id] = 1 when the task has any line for id; TMISS[t:id] = 1 when one is not skipped
declare -A TREAL=() TSEEN=() TMISS=() TKEY=()
nt="${#FILES[@]}"
ANY_LINE=0 # 1 once any task, on the branch or --task, holds an evidence line of any result (§ 30)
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
    ANY_LINE=1
    case "$res" in
      pass|fail)
        if [ "$ph" = - ]; then key=-1 from="$s:no-spec"; else key="$ph" from="$s:phase-$ph"; fi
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
  awk -v m="$1" -v t="$2" -v u="$3" -v d="$4" -v r="$5" 'BEGIN {
    num = "^[0-9]+([.][0-9]+)?$"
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
    flags=() state="" dist=- meas=- from=- note=-
    [ "$mode" = advise ] && flags+=(advise)
    [ "${EVI[$id]}" = human-attested ] && flags+=(human-attested)
    if [ "$thr" != "${DEFT[$id]:-}" ] && looser "$thr" "${DEFT[$id]:-}" "$unit" "$dir"; then flags+=("overridden:${DEFT[$id]}"); fi
    if [ "${EVI[$id]}" = human-attested ]; then
      state=hollow note="no attestation record yet"
    else
      case "${CAD[$id]:-per-phase}" in
        nightly|weekly|release) state=hollow note="no scheduled readings file yet" ;;
      esac
    fi
    if [ -z "$state" ]; then
      misses=0 found=""
      for ((t = nt - 1; t >= 0; t--)); do
        if [ -n "${TREAL[$t:$id]+x}" ]; then found="${TREAL[$t:$id]}"; break; fi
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

if [ "$ROWS" = 1 ]; then
  printf '%s\n' "${OUTROWS[@]}"
  exit 0
fi

# --- the verdict: does the project sparkle? (§ 25) ------------------------------------------
# Only its own lines are printed: one FAIL line per counted dimension that is not met, then one
# closing line. Nothing is counted or scored; one failing dimension is never hidden by others.
if [ "$VERDICT" = 1 ]; then
  # Nothing measured yet (§ 30 D1): no evidence line anywhere, so the verdict is not applied.
  # Not "nothing was counted" below, which is a project with lines but no enforced dimension
  # that applies. A CI step would otherwise fail every pull request until the first task closed.
  if [ "$ANY_LINE" = 0 ]; then
    printf 'quality-profile: nothing measured yet — verdict not applied\n'; exit 0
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
    printf 'quality-profile: does not sparkle — each FAIL line is an enforced dimension below its target or with no fresh reading\n'; exit 1
  fi
  if [ "$vcounted" = 0 ]; then
    printf 'quality-profile: sparkles — no enforced dimension applies, so nothing was counted\n'
  else
    printf 'quality-profile: sparkles — every enforced dimension is at its target, and fresh\n'
  fi
  exit 0
fi

# --- the text table: the same rows, in words ------------------------------------------------
cell() { local v="${1//|/\\|}"; printf '%s' "${v:--}"; }
words() { case "$1" in none-chosen) printf 'none chosen' ;; advise-only) printf 'advise only' ;; not-applied) printf 'not applied' ;; *) printf '%s' "$1" ;; esac; }
from_words() { case "$1" in -) printf -- '-' ;; *:no-spec) printf '%s no-spec' "${1%:no-spec}" ;; *) printf '%s phase %s' "${1%:phase-*}" "${1##*:phase-}" ;; esac; }

src="$nbranch task file(s) on $REF"
[ -z "$TASKF" ] || src+=", and the working copy of $TASKF"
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
if [ "${#NA[@]}" -gt 0 ]; then
  printf '\nDOES NOT APPLY (n/a)\n'
  printf '%s\n' "${NA[@]}"
fi
exit 0
