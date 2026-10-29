#!/usr/bin/env bash
# The gate on Scout's graph (ROADMAP.md Phase 89).
#
# Scout writes a feature's tasks as a `tasks:` list in the roadmap feature file's
# frontmatter. A human reviews and edits that list, approves it, and later
# sessions read their task from it. This script is what makes the list safe to
# approve: every field present and legal, every task under its context budget,
# the measured numbers really measured, and the graph free of loops.
#
# Usage:
#   scout-graph-check.sh [--root <dir>] [--config <file>] <graph-file>
#   scout-graph-check.sh [--root <dir>] --drift <slug> <graph-file>
#
#     --root <dir>     the repository the task files live in (default: the git
#                      top level of the current directory). Needed because the
#                      graph file may be a copy materialized from a branch tip
#                      (`git show <metadata_branch>:.sparkle/roadmap/<feat>.md`).
#     --config <file>  read the context budgets from this file instead of
#                      <root>/.sparkle/sparkle-config.md
#     --drift <slug>   MODE SELECTION, not an override: re-measure one task and
#                      report how far its files have moved since Scout measured
#                      them. Report-only, always exit 0 — Phase 89 sets the
#                      tolerance from calibration data before anything acts on it.
#
# ERROR checks (any one fails the gate):
#   G1 tasks         the frontmatter has a non-empty `tasks:` list
#   G2 shape         every line of the list is `  - key: value` or `    key: value`
#   G3 fields        every task has every field in taxonomy://SCOUT_TASK_FIELDS,
#                    no other field, and no field twice
#   G4 values        route, model and effort are in their closed sets; slug
#                    follows context/slug-rules.md; the numeric fields are
#                    whole numbers; blocked_by and files are inline [lists]
#                    and files is not empty
#   G5 slugs         no two tasks share a slug
#   G6 blocked-by    every blocked_by entry names another task in this file
#   G7 loop          no task is blocked, directly or indirectly, by itself
#   G8 budget        est_context_tokens is at or under the model's budget:
#                    `context_budget_<model>` in sparkle-config.md, default
#                    400000 (40% of the 1M window every 5.5 model has —
#                    https://platform.claude.com/docs/en/about-claude/models/overview)
#   G9 floor         est_context_tokens is at least measured_tokens; a session
#                    that must read its files cannot use less than their size
#   G10 measured     measured_tokens, dependents and covering_tests equal what
#                    scripts/scout-measure.sh reports for the task's files NOW.
#                    This is what makes the numbers measured rather than typed.
#                    Run the gate when Scout writes the graph; once a task has
#                    started, earlier tasks will have moved its files, so later
#                    checks use --drift.
#
# There is deliberately NO override flag: a gate the caller can self-waive is not
# a gate. An over-budget task is split by Scout, not waved through.
#
# Exit 0 = PASS, 1 = FAIL, 2 = usage/error.

set -uo pipefail

die() { printf 'scout-graph-check: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TAXONOMY="$SCRIPT_DIR/../context/canonical-taxonomy.md"
MEASURE="$SCRIPT_DIR/scout-measure.sh"
DEFAULT_BUDGET=400000

ROOT=""; CONFIG=""; DRIFT=""; GRAPH=""
while [ $# -gt 0 ]; do
  case "$1" in
    --root)   [ $# -ge 2 ] || die "--root requires a directory"; ROOT="$2"; shift 2 ;;
    --config) [ $# -ge 2 ] || die "--config requires a file"; CONFIG="$2"; shift 2 ;;
    --drift)  [ $# -ge 2 ] || die "--drift requires a task slug"; DRIFT="$2"; shift 2 ;;
    --*) die "unknown flag '$1' — the flags are --root, --config and --drift, and this gate has no override flags" ;;
    *) [ -z "$GRAPH" ] || die "one graph file only (got '$GRAPH' and '$1')"; GRAPH="$1"; shift ;;
  esac
done

[ -n "$GRAPH" ] || die "usage: scout-graph-check.sh [--root <dir>] [--config <file>] [--drift <slug>] <graph-file>"
[ -f "$GRAPH" ] || die "graph file not found: $GRAPH"
if [ -z "$ROOT" ]; then
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository; pass --root"
fi
[ -d "$ROOT" ] || die "--root is not a directory: $ROOT"
if [ -n "$CONFIG" ]; then
  [ -f "$CONFIG" ] || die "--config file does not exist: $CONFIG"
else
  CONFIG="$ROOT/.sparkle/sparkle-config.md"
fi

# shellcheck source=lib/taxonomy-sets.sh
. "$SCRIPT_DIR/lib/taxonomy-sets.sh"
taxonomy_load "$TAXONOMY" "scout-graph-check" SCOUT_FIELDS SCOUT_ROUTES SCOUT_MODELS SCOUT_EFFORTS || exit 2

# --- parse ------------------------------------------------------------------
#
# A strict subset of YAML, read by awk so the gate needs nothing installed. The
# list lives in the frontmatter (between the first two `---` lines) under a
# column-0 `tasks:` key. It emits:
#   F <TAB> task-index <TAB> line <TAB> key <TAB> value
#   BAD <TAB> line <TAB> text           a line inside the list it cannot read
#   NOFM                                no frontmatter at all
parse() {
  awk '
    function unquote(v) {
      if (v ~ /^".*"$/ || v ~ /^\047.*\047$/) v = substr(v, 2, length(v) - 2)
      return v
    }
    NR == 1 { if ($0 != "---") { print "NOFM"; exit } ; next }
    $0 == "---" { exit }
    /^tasks:[[:space:]]*$/ { in_tasks = 1; next }
    !in_tasks { next }
    /^[^[:space:]]/ { in_tasks = 0; next }           # the next top-level key
    /^[[:space:]]*$/ || /^[[:space:]]*#/ { next }
    match($0, /^  - [a-z_]+:/) {
      n++
      line = substr($0, 5)
    }
    !match($0, /^  - [a-z_]+:/) && match($0, /^    [a-z_]+:/) {
      if (n == 0) { printf "BAD\t%d\t%s\n", NR, $0; next }
      line = substr($0, 5)
    }
    !match($0, /^  - [a-z_]+:/) && !match($0, /^    [a-z_]+:/) { printf "BAD\t%d\t%s\n", NR, $0; next }
    {
      key = line; sub(/:.*/, "", key)
      val = line; sub(/^[a-z_]+:[[:space:]]*/, "", val); sub(/[[:space:]]+$/, "", val)
      printf "F\t%d\t%d\t%s\t%s\n", n, NR, key, unquote(val)
    }
  ' "$GRAPH"
}

declare -A VAL LINE_OF
FAILS=()
fail() { FAILS+=("$1"); }
N=0
NOFM=0

while IFS=$'\t' read -r kind a b c d; do
  case "$kind" in
    NOFM) NOFM=1 ;;
    BAD)  fail "G2 shape      line $a: cannot read '$b' (expected '  - key: value' or '    key: value')" ;;
    F)
      [ "$a" -gt "$N" ] && N="$a"
      if [ -n "${LINE_OF[$a:$c]+x}" ]; then
        fail "G3 fields     task $a: '$c' appears twice (lines ${LINE_OF[$a:$c]} and $b)"
      else
        VAL[$a:$c]="$d"; LINE_OF[$a:$c]="$b"
      fi ;;
  esac
done < <(parse)

[ "$NOFM" = 1 ] && fail "G1 tasks      no frontmatter: the file must open with a '---' line"
[ "$N" -gt 0 ] || [ "$NOFM" = 1 ] || fail "G1 tasks      no tasks: the frontmatter has no non-empty 'tasks:' list"

# list_items <inline-list> — one item per line; nothing for []. Returns 1 when
# the value is not an inline list at all.
list_items() {
  local v="$1"
  [[ "$v" == \[*\] ]] || return 1
  v="${v#[}"; v="${v%]}"
  printf '%s' "$v" | tr ',' '\n' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' | grep -v '^$' || true
  return 0
}

is_int() { [[ "$1" =~ ^[0-9]+$ ]]; }

slug_of() { printf '%s' "${VAL[$1:slug]:-task $1}"; }

# config_budget <model> — context_budget_<model> from the config, accepting the
# template's `- **key**: value` and a plain `key: value`. Default when absent.
config_budget() {
  local v=""
  if [ -f "$CONFIG" ]; then
    v=$(grep -E "^[[:space:]]*(-[[:space:]]*)?(\*\*)?context_budget_$1(\*\*)?[[:space:]]*:" "$CONFIG" \
      | head -n 1 | sed -E 's/^[^:]*:[[:space:]]*//; s/[[:space:]#].*$//')
  fi
  if [ -n "$v" ] && is_int "$v"; then printf '%s' "$v"; else printf '%s' "$DEFAULT_BUDGET"; fi
}

# measure_total <task-index> — "tokens dependents tests" from scout-measure.sh.
measure_total() {
  local files=()
  mapfile -t files < <(list_items "${VAL[$1:files]}")
  bash "$MEASURE" --root "$ROOT" "${files[@]}" | awk -F '\t' '$1 == "total" { print $2, $3, $4 }'
}

# --- drift mode ---------------------------------------------------------------

if [ -n "$DRIFT" ]; then
  [ "${#FAILS[@]}" -eq 0 ] || { printf '%s\n' "${FAILS[@]}" >&2; die "the graph does not parse; run without --drift first"; }
  idx=""
  for ((i = 1; i <= N; i++)); do [ "${VAL[$i:slug]:-}" = "$DRIFT" ] && idx=$i; done
  [ -n "$idx" ] || die "no task with slug '$DRIFT' in $GRAPH"
  read -r now_t now_d now_c < <(measure_total "$idx")
  rec_t="${VAL[$idx:measured_tokens]:-0}"
  is_int "$rec_t" || rec_t=0
  if [ "$rec_t" -gt 0 ]; then pct=$(( (now_t - rec_t) * 100 / rec_t )); else pct="n/a"; fi
  printf 'drift: %s\n' "$DRIFT"
  printf '  measured_tokens  recorded %s  now %s  change %s%%\n' "$rec_t" "$now_t" "$pct"
  printf '  dependents       recorded %s  now %s\n' "${VAL[$idx:dependents]:-?}" "$now_d"
  printf '  covering_tests   recorded %s  now %s\n' "${VAL[$idx:covering_tests]:-?}" "$now_c"
  printf 'report only: no tolerance is set until calibration has ten tasks of data\n'
  exit 0
fi

# --- per-task checks ----------------------------------------------------------

declare -A SLUG_AT
for ((i = 1; i <= N; i++)); do
  s=$(slug_of "$i")

  # G3: every required field present, nothing else.
  for f in "${SCOUT_FIELDS[@]}"; do
    [ -n "${LINE_OF[$i:$f]+x}" ] || fail "G3 fields     $s: missing '$f'"
  done
  for k in "${!LINE_OF[@]}"; do
    [ "${k%%:*}" = "$i" ] || continue
    f="${k#*:}"
    taxonomy_in_list "$f" SCOUT_FIELDS || fail "G3 fields     $s: unknown field '$f' (line ${LINE_OF[$k]}) — expected one of: $(taxonomy_join SCOUT_FIELDS)"
  done

  # G4: values.
  v="${VAL[$i:slug]:-}"
  if [ -n "$v" ] && ! [[ "$v" =~ ^[a-z0-9-]+$ && ${#v} -le 60 ]]; then
    fail "G4 values     task $i: slug '$v' must be [a-z0-9-], at most 60 characters (context/slug-rules.md)"
  fi
  for pair in "route:SCOUT_ROUTES" "model:SCOUT_MODELS" "effort:SCOUT_EFFORTS"; do
    f="${pair%%:*}"; set_name="${pair#*:}"
    [ -n "${LINE_OF[$i:$f]+x}" ] || continue
    taxonomy_in_list "${VAL[$i:$f]}" "$set_name" \
      || fail "G4 values     $s: $f '${VAL[$i:$f]}' is not one of: $(taxonomy_join "$set_name")"
  done
  for f in est_context_tokens measured_tokens dependents covering_tests design_questions; do
    [ -n "${LINE_OF[$i:$f]+x}" ] || continue
    is_int "${VAL[$i:$f]}" || fail "G4 values     $s: $f '${VAL[$i:$f]}' is not a whole number"
  done
  for f in blocked_by files; do
    [ -n "${LINE_OF[$i:$f]+x}" ] || continue
    list_items "${VAL[$i:$f]}" >/dev/null || fail "G4 values     $s: $f must be an inline list like [a, b] (got '${VAL[$i:$f]}')"
  done
  if [ -n "${LINE_OF[$i:files]+x}" ] && [ -z "$(list_items "${VAL[$i:files]}" 2>/dev/null)" ]; then
    fail "G4 values     $s: files is empty — Scout measures a task by its files"
  fi

  # G5: unique slugs.
  if [ -n "$v" ]; then
    if [ -n "${SLUG_AT[$v]+x}" ]; then
      fail "G5 slugs      '$v' is used by task ${SLUG_AT[$v]} and task $i"
    else
      SLUG_AT[$v]=$i
    fi
  fi

  # G8 / G9: budget and floor.
  est="${VAL[$i:est_context_tokens]:-}"
  if is_int "$est" && taxonomy_in_list "${VAL[$i:model]:-}" SCOUT_MODELS; then
    budget=$(config_budget "${VAL[$i:model]}")
    [ "$est" -le "$budget" ] \
      || fail "G8 budget     $s: est_context_tokens $est is over the ${VAL[$i:model]} budget of $budget — split the task"
  fi
  mt="${VAL[$i:measured_tokens]:-}"
  if is_int "$est" && is_int "$mt" && [ "$est" -lt "$mt" ]; then
    fail "G9 floor      $s: est_context_tokens $est is under measured_tokens $mt — the session must at least read its files"
  fi
done

# G6: every blocked_by names another task. Edges feed the loop check.
EDGES=""
for ((i = 1; i <= N; i++)); do
  s=$(slug_of "$i")
  [ -n "${LINE_OF[$i:blocked_by]+x}" ] || continue
  while IFS= read -r dep; do
    [ -n "$dep" ] || continue
    if [ "$dep" = "${VAL[$i:slug]:-}" ]; then
      fail "G7 loop       $s: blocked by itself"
    elif [ -z "${SLUG_AT[$dep]+x}" ]; then
      fail "G6 blocked-by $s: blocked_by names '$dep', which is not a task in this file"
    else
      EDGES+="$dep $s"$'\n'
    fi
  done < <(list_items "${VAL[$i:blocked_by]}" 2>/dev/null)
done

# G7: Kahn's algorithm — whatever cannot be ordered sits on a loop.
if [ -n "$EDGES" ]; then
  stuck=$(printf '%s' "$EDGES" | awk '
    NF == 2 { node[$1]; node[$2]; indeg[$2]++; out[$1] = out[$1] " " $2 }
    END {
      for (n in node) if (!(n in indeg)) queue[++q] = n
      while (h < q) {
        n = queue[++h]; done[n]
        k = split(out[n], next_, " ")
        for (j = 1; j <= k; j++) if (next_[j] != "" && --indeg[next_[j]] == 0) queue[++q] = next_[j]
      }
      for (n in node) if (!(n in done)) printf "%s ", n
    }')
  [ -z "$stuck" ] || fail "G7 loop       these tasks block each other in a loop: ${stuck% }"
fi

# G10: the measured fields were measured. Only worth asking of a task whose
# fields already parse; a broken entry has already failed above.
for ((i = 1; i <= N; i++)); do
  s=$(slug_of "$i")
  is_int "${VAL[$i:measured_tokens]:-x}" && is_int "${VAL[$i:dependents]:-x}" \
    && is_int "${VAL[$i:covering_tests]:-x}" || continue
  [ -n "$(list_items "${VAL[$i:files]:-}" 2>/dev/null)" ] || continue
  read -r now_t now_d now_c < <(measure_total "$i")
  for pair in "measured_tokens:$now_t" "dependents:$now_d" "covering_tests:$now_c"; do
    f="${pair%%:*}"; now="${pair#*:}"
    [ "${VAL[$i:$f]}" = "$now" ] \
      || fail "G10 measured  $s: $f is ${VAL[$i:$f]}, but scout-measure.sh reports $now — copy the script's numbers, do not type them"
  done
done

# --- report -----------------------------------------------------------------

if [ "${#FAILS[@]}" -eq 0 ]; then
  printf 'ok    %s task(s): fields, budgets, blocked_by and measurements all check\n' "$N"
  printf '\nVERDICT: PASS\n'
  exit 0
fi
for m in "${FAILS[@]}"; do printf 'FAIL  %s\n' "$m"; done
printf '\nVERDICT: FAIL (%s problem(s))\n' "${#FAILS[@]}"
exit 1
