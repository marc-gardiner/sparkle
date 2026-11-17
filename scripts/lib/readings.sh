# shellcheck shell=bash
# Scheduled readings: where they live, what one line holds, and how old one may be (ROADMAP.md
# Phase 87 Wave 3b item 1b; docs/quality-programme-design.md § Scheduled readings get a home). Sourced, not run.
# scripts/readings-record.sh writes the lines, scripts/quality-profile.sh reads them, and
# scripts/quality-registry-check.sh (its `stale` check) checks the stale_after block, so all three agree on
# one format and one set of limits.
#
# The branch. Readings live on READINGS_BRANCH, an orphan branch that is never protected and
# never merged anywhere, one file per dimension: READINGS_DIR/<id>.tsv. A fixed name, not a
# config key.
#
# One line per run, appended, never edited, tab-separated:
#   <date> TAB <run> TAB <commit> TAB <id> | <mode> | <checker> | <measured> | <threshold> | <result> [TAB <counts>]
#     date    the run's UTC date, YYYY-MM-DD
#     run     the run id (the GitHub Actions run id, or any name a person recording by hand
#             gives: letters, digits, dot, dash, underscore)
#     commit  the full commit id of the project the run measured
#     the evidence line  the one the checker printed, in the shape docs/quality-programme-design.md § Evidence lines gives, word for word
#     counts  optional (docs/quality-programme-design.md § The tech-debt trend, nightly): the raw numbers behind the
#             reading, for a later run to compare against, as the checker printed them on its
#             `<id> counts: ...` line. `<key>=<n>` pairs one space apart, each key once; a key is
#             lowercase letters, digits and dashes, starting with a letter; n is a whole number
#             of at most 9 digits with no leading zero. A line without counts reads as before.
#
# How old a reading may be: the `stale_after:` block at the end of context/quality-registry.yaml,
# one row per scheduled cadence (nightly and weekly in days, release in releases). A verify reading
# is not scheduled: it lives in the task file, so it has no row.

# shellcheck disable=SC2034  # READINGS_BRANCH and READINGS_DIR are read by the scripts that source this
READINGS_BRANCH="sparkle-readings"
# shellcheck disable=SC2034
READINGS_DIR="readings"

# readings_date_ok <date> -- 0 when <date> is a real calendar date written YYYY-MM-DD.
readings_date_ok() {
  local y m d dim
  [[ "$1" =~ ^([0-9]{4})-([0-9]{2})-([0-9]{2})$ ]] || return 1
  y=$((10#${BASH_REMATCH[1]})) m=$((10#${BASH_REMATCH[2]})) d=$((10#${BASH_REMATCH[3]}))
  [ "$m" -ge 1 ] && [ "$m" -le 12 ] && [ "$d" -ge 1 ] || return 1
  case "$m" in
    2) if (( (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 )); then dim=29; else dim=28; fi ;;
    4|6|9|11) dim=30 ;;
    *) dim=31 ;;
  esac
  [ "$d" -le "$dim" ]
}

# readings_days <date> -- the date as a day number (days since 1970-01-01), by arithmetic alone:
# no `date` command, whose flags differ between GNU and BSD, and no clock. <date> must pass
# readings_date_ok. The civil-to-days formula is Howard Hinnant's days_from_civil.
readings_days() {
  local y m d era yoe doy doe mp
  y=$((10#${1:0:4})) m=$((10#${1:5:2})) d=$((10#${1:8:2}))
  [ "$m" -le 2 ] && y=$((y - 1))
  era=$(( (y >= 0 ? y : y - 399) / 400 ))
  yoe=$(( y - era * 400 ))
  if [ "$m" -gt 2 ]; then mp=$((m - 3)); else mp=$((m + 9)); fi
  doy=$(( (153 * mp + 2) / 5 + d - 1 ))
  doe=$(( yoe * 365 + yoe / 4 - yoe / 100 + doy ))
  printf '%s\n' "$(( era * 146097 + doe - 719468 ))"
}

# readings_split <line> -- splits one stored line. Sets RL_DATE RL_RUN RL_COMMIT RL_EV (the
# evidence part), RL_COUNTS (empty when the line has none) and RL_ID RL_MODE RL_CHK RL_MEAS
# RL_THR RL_RES, and returns 0; or sets RL_WHY and returns 1 when the line is not in the format
# above.
readings_split() {
  local line="${1%$'\r'}" rest
  RL_DATE="" RL_RUN="" RL_COMMIT="" RL_EV="" RL_COUNTS="" RL_WHY=""
  IFS=$'\t' read -r RL_DATE RL_RUN RL_COMMIT RL_EV RL_COUNTS rest <<< "$line"
  if [ -n "$rest" ] || [ -z "$RL_EV" ]; then RL_WHY="expected four tab-separated fields: date, run, commit, evidence line (and a fifth, counts, when the checker printed them)"; return 1; fi
  if [ -n "$RL_COUNTS" ] && ! readings_counts_ok "$RL_COUNTS"; then
    RL_WHY="counts '$RL_COUNTS' are not <key>=<n> pairs, one space apart, each key once"; return 1
  fi
  readings_date_ok "$RL_DATE" || { RL_WHY="date '$RL_DATE' is not a real YYYY-MM-DD date"; return 1; }
  readings_run_ok "$RL_RUN" || { RL_WHY="run '$RL_RUN' is not a run id (letters, digits, '.', '-', '_')"; return 1; }
  [[ "$RL_COMMIT" =~ ^[0-9a-f]{40}([0-9a-f]{24})?$ ]] || { RL_WHY="commit '$RL_COMMIT' is not a full commit id"; return 1; }
  readings_evidence_split "$RL_EV" || return 1
}

# readings_run_ok <run> -- 0 when <run> is a run id: 1 to 64 letters, digits, '.', '-' or '_'.
readings_run_ok() { [[ "$1" =~ ^[A-Za-z0-9._-]{1,64}$ ]]; }

# readings_counts_ok <counts> -- 0 when <counts> has the counts field's shape (above).
readings_counts_ok() {
  local t seen=" "
  [[ "$1" =~ ^[a-z][a-z0-9-]*=(0|[1-9][0-9]{0,8})(\ [a-z][a-z0-9-]*=(0|[1-9][0-9]{0,8}))*$ ]] || return 1
  # shellcheck disable=SC2086  # split on the single spaces the pattern above allows
  for t in $1; do
    case "$seen" in *" ${t%%=*} "*) return 1 ;; esac
    seen="$seen${t%%=*} "
  done
  return 0
}

# readings_count <counts> <key> -- prints <key>'s number from a counts field that passed
# readings_counts_ok; returns 1 when the field has no such key.
readings_count() {
  local t
  # shellcheck disable=SC2086  # split on the single spaces readings_counts_ok allows
  for t in $1; do
    if [ "${t%%=*}" = "$2" ]; then printf '%s\n' "${t#*=}"; return 0; fi
  done
  return 1
}

# readings_evidence_split <evidence line> -- sets RL_ID RL_MODE RL_CHK RL_MEAS RL_THR RL_RES from
# `<id> | <mode> | <checker> | <measured> | <threshold> | <result>` (docs/quality-programme-design.md § Evidence lines) and returns 0; or sets
# RL_WHY and returns 1. The mode is enforce, advise, off or n/a; the result pass, fail,
# `not covered — <why>` or `skipped — <why>` (pending is a per-phase or verify state, never a run's).
readings_evidence_split() {
  local s="$1" f=() p
  RL_WHY=""
  while [[ "$s" == *" | "* ]]; do p="${s%% | *}"; f+=("$p"); s="${s#* | }"; done
  f+=("$s")
  if [ "${#f[@]}" -ne 6 ]; then RL_WHY="'$1' is not six ' | '-separated fields: id | mode | checker | measured | threshold | result"; return 1; fi
  RL_ID="${f[0]}" RL_MODE="${f[1]}" RL_CHK="${f[2]}" RL_MEAS="${f[3]}" RL_THR="${f[4]}" RL_RES="${f[5]}"
  [[ "$RL_ID" =~ ^[a-z][a-z0-9-]*$ ]] || { RL_WHY="'$RL_ID' is not a dimension id"; return 1; }
  case "$RL_MODE" in enforce|advise|off|n/a) ;; *) RL_WHY="$RL_ID: mode '$RL_MODE' is not enforce, advise, off or n/a"; return 1 ;; esac
  case "$RL_RES" in
    pass|fail|"not covered — "?*|"skipped — "?*) ;;
    *) RL_WHY="$RL_ID: result '$RL_RES' is not pass, fail, 'not covered — <why>' or 'skipped — <why>'"; return 1 ;;
  esac
  [ -n "$RL_MEAS" ] && [ -n "$RL_THR" ] && [ -n "$RL_CHK" ] || { RL_WHY="$RL_ID: an empty field (write '-' for none)"; return 1; }
  return 0
}

# readings_stale_rows <registry> -- the registry's `stale_after:` block, one row per line in it:
#   S TAB <line> TAB <cadence> TAB <value>   a `  <cadence>: <value>` line
#   BAD TAB <line> TAB <text>                any other line inside the block
#   NONE                                     no `stale_after:` block at all
# Blank lines and `#` comment lines are skipped; the block ends at the next column-0 line.
readings_stale_rows() {
  awk '
    { sub(/\r$/, "") }
    /^[[:space:]]*$/ || /^[[:space:]]*#/ { next }
    /^stale_after:[[:space:]]*$/ { on = 1; seen = 1; next }
    /^[^[:space:]]/ { on = 0; next }
    !on { next }
    match($0, /^  [a-z-]+:[[:space:]]*/) {
      k = $0; sub(/^  /, "", k); sub(/:.*/, "", k)
      v = $0; sub(/^  [a-z-]+:[[:space:]]*/, "", v); sub(/[[:space:]]+$/, "", v)
      printf "S\t%d\t%s\t%s\n", NR, k, v; next
    }
    { printf "BAD\t%d\t%s\n", NR, $0 }
    END { if (!seen) print "NONE" }
  ' "$1"
}

# readings_stale_after <registry> <cadence> -- prints how old a <cadence> reading may be, as
# `<n> TAB <unit>` (days or releases), from the block above; exits 1 when the block has no
# well-formed row for it. The registry check's `stale` rule holds the block's shape, so a reader can rely on it.
readings_stale_after() {
  local kind _l k v
  while IFS=$'\t' read -r kind _l k v; do
    [ "$kind" = S ] && [ "$k" = "$2" ] || continue
    if [[ "$v" =~ ^([1-9][0-9]{0,3})\ (days|releases)$ ]]; then
      printf '%s\t%s\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"; return 0
    fi
    return 1
  done < <(readings_stale_rows "$1")
  return 1
}
